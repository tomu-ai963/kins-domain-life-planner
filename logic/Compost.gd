extends RefCounted

# ── 堆肥場(描画を持たない。2026-12-03 とむ「抜いた草を堆肥にする」。堆肥場を置く・効き目は野菜の収量) ──────────
# 雑草を抜くと、抜いた草が持ち物にたまる(Garden.grass)。丸太で囲った堆肥場を 1 つ置き(-。マイナスのキー)、そばで - を押すと
# 抜いた草を全部積み、できあがった堆肥を取り出す(Garden.compost)。積んだ草は DAYS 日で堆肥になり、草 GRASS_PER_COMPOST かごで堆肥 1 かご。
# 堆肥は育っている区画に E で入れる(Garden.compost_at。収量が増える)。数字は仮。文言は Main、見た目は view/ が決める。座標の単位は m
const SaveRead = preload("res://logic/SaveRead.gd")
const Forest = preload("res://logic/Forest.gd")
const Garden = preload("res://logic/Garden.gd")

signal changed  # 見た目に関わる状態が変わった
signal dirty    # セーブに入る状態が変わった

const LOG_COST := 2          # 堆肥場の囲いに使う丸太
const RADIUS := 0.6          # 囲いの半分の幅(1.2m 四方)
const REACH := 2.0           # 囲いからこの距離までなら作業できる
const DAYS := 7              # 積んでから堆肥になるまでの日数(現実の数か月を縮めた)
const GRASS_PER_COMPOST := 2 # 抜いた草 2 かごで堆肥 1 かご(積むと嵩が減る)
const MAX_HEAP := 40         # 積んでおける草(かご)

var forest: Forest   # GameWorld が設定する
var garden: Garden   # GameWorld が設定する(抜いた草と堆肥の持ち物は Garden にある)
var cabin = null     # GameWorld が設定する(丸太)
var is_blocked := Callable()  # GameWorld が設定する(区画・小屋・池・木・巣箱・餌台などのそばと土地の端には置けない)

var site = null      # 堆肥場の場所 Vector2。置く前は null
var batches := []    # 積んだ草 [{grass: int, day: int(積んだ日)}]
var last_stacked := 0  # 直前に積んだ草(かご。文言用)
var last_taken := 0    # 直前に取り出した堆肥(かご。文言用)

func _commit() -> void:
	dirty.emit()
	changed.emit()

func is_placed() -> bool:
	return site != null

func is_near(pos: Vector2) -> bool:
	return is_placed() and pos.distance_to(site) <= RADIUS + REACH

# 積んである草の合計(かご)
func heap_grass() -> int:
	var n := 0
	for b in batches:
		n += int(b.grass)
	return n

func _is_ready(b: Dictionary) -> bool:
	return forest.day_number() - int(b.day) >= DAYS

# 積んだ草のうち、もう堆肥になった分(かご。草の量で数える)
func ready_grass() -> int:
	var n := 0
	for b in batches:
		if _is_ready(b):
			n += int(b.grass)
	return n

# 堆肥になっていて、取り出せる量(かご)
func ready_compost() -> int:
	var n := 0
	for b in batches:
		if _is_ready(b):
			n += ceili(float(b.grass) / GRASS_PER_COMPOST)
	return n

# まだ堆肥になっていない草のうち、いちばん早くできるまでの日数(なければ -1)
func days_to_ready() -> int:
	var best := -1
	for b in batches:
		if not _is_ready(b):
			var left: int = DAYS - (forest.day_number() - int(b.day))
			best = left if best < 0 else mini(best, left)
	return best

# -: 堆肥場がなければ front に置く。あれば、そばで抜いた草を積み、できた堆肥を取り出す。
# 結果: placed / blocked / no_wood / preview(置くとき)、worked / far / nothing(そばで)
func act(pos: Vector2, front: Vector2) -> String:
	last_stacked = 0
	last_taken = 0
	if forest.time_offset_years > 0.0:
		return "preview"
	if not is_placed():
		if is_blocked.is_valid() and is_blocked.call(front):
			return "blocked"
		if int(cabin.materials.log) < LOG_COST:
			return "no_wood"
		cabin.materials.log = int(cabin.materials.log) - LOG_COST
		cabin.clamp_own_logs()
		site = front
		_commit()
		return "placed"
	if not is_near(pos):
		return "far"
	# できた堆肥を取り出す
	var keep := []
	for b in batches:
		if _is_ready(b):
			last_taken += ceili(float(b.grass) / GRASS_PER_COMPOST)
		else:
			keep.append(b)
	batches = keep
	garden.compost += last_taken
	# 抜いた草を積む(積める分だけ)
	last_stacked = mini(int(garden.grass), MAX_HEAP - heap_grass())
	if last_stacked > 0:
		garden.grass -= last_stacked
		batches.append({"grass": last_stacked, "day": forest.day_number()})
	if last_stacked == 0 and last_taken == 0:
		return "nothing"
	_commit()
	garden.changed.emit()
	return "worked"

# その場所に堆肥場がかかるか(radius は調べる範囲)。区画や木を置くときに見る
func covers(pos: Vector2, radius := 0.6) -> bool:
	return is_placed() and absf(pos.x - site.x) < radius + RADIUS and absf(pos.y - site.y) < radius + RADIUS

# 区画(中心 c・半分の幅 half)が堆肥場にかかるか
func blocks_plot(c: Vector2, half: float) -> bool:
	return is_placed() and absf(site.x - c.x) <= half + RADIUS and absf(site.y - c.y) <= half + RADIUS

# ── セーブ用(ファイルの読み書きは GameWorld) ───────────────────────
func to_save() -> Dictionary:
	var list := []
	for b in batches:
		list.append({"grass": b.grass, "day": b.day})
	var d := {"batches": list}
	if site != null:
		d["site"] = [site.x, site.y]
	return d

# 堆肥場の記録がないセーブ(2026-12-03 より前)は、堆肥場なしから
func from_save(d: Dictionary) -> void:
	site = SaveRead.pair(d.get("site"))
	batches.clear()
	for item in SaveRead.list(d.get("batches")):
		var b := SaveRead.dict(item)
		if not SaveRead.is_num(b.get("day")) or SaveRead.count(b, "grass") <= 0:
			continue
		batches.append({"grass": mini(SaveRead.count(b, "grass"), MAX_HEAP), "day": SaveRead.whole(b, "day")})
	changed.emit()
