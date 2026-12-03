extends RefCounted

# ── 畑の野菜(描画を持たない) ──────────────────────────────────
# Land の菜園の区画 1 つに、野菜を 1 種類まく(3m 四方 = 9m²)。
# まける季節は現実どおり、育つ日数は数日〜1 週間に縮める(2026-11-03 とむの方針)。
# 日数は暦で数える。水をやった日は 1 日ぶん、やらなかった日は半日ぶん育つ。
# 文言は Main、値段は Market、見た目は view/ が決める
const SaveRead = preload("res://logic/SaveRead.gd")
const Forest = preload("res://logic/Forest.gd")
const Land = preload("res://logic/Land.gd")

signal changed  # 見た目に関わる状態が変わった
signal dirty    # セーブに入る状態が変わった

const DRY_GROWTH := 0.5  # 水をやらなかった日の育ち(1 日あたり)
const SEEDLING_HEAD_START := 2.0  # 苗から植えると、これだけ育った状態から始まる(日)
const NEW_PLOTS_PER_DAY := 2  # 1 日に新しく耕せる区画の数(手で耕すのは重労働。区画はお金がかからないので、ここで増え方を決める)
# ── 畑を守る(2026-11-15。数字は仮) ──
# 雑草: まいてから(抜いてから)WEED_FREE_DAYS 日たつと生えはじめ、生えている 1 日ごとに収量が WEED_LOSS ずつ減る(WEED_MAX_LOSS まで)。
# 枯れはしない。E で抜く。わらを敷いた区画は、収穫まで生えない。わらは穀物を収穫すると取れ、市場でも買える
const WEED_FREE_DAYS := 3
const WEED_LOSS := 0.1
const WEED_MAX_LOSS := 0.5
const STRAW_PER_GRAIN := 2  # 穀物 1 区画の収穫で取れるわら(束。1 束で 1 区画に敷ける)
# 食害(logic/Pests.gd): かじられた区画は、1 回ごとに収量が BITE_YIELD 倍になり、BITES_TO_LOSE 回で食べ尽くされる
const BITE_YIELD := 0.5
const BITES_TO_LOSE := 3
# 荒らされて空いた区画の跡(2026-12-03): 食べ尽くされた茎・掘り返された土が、この日数だけ残る。種をまくと消える
const SCAR_DAYS := 3
# 堆肥(2026-12-03。logic/Compost.gd): 雑草を抜くと抜いた草が GRASS_PER_WEEDING かごたまる。堆肥を入れた区画は収量が COMPOST_YIELD 倍
const GRASS_PER_WEEDING := 1
const COMPOST_YIELD := 1.25

# seasons: まける季節(苗を植えられる季節) / grow_days: 毎日水をやったときの日数(現実の日数から縮めたもの)
# yield_kg: 1 区画(9m²)の収量。現実の 1m² あたりの目安 × 9
# seedling_only: 苗からしか育てない(小屋で苗にする) / hardy: 霜で枯れない
# keep_days: 収穫できるようになってから傷むまでの日数。すぎると収量が半分になる(現実の持ちの目安)
# group: 選ぶキーの組(GROUPS。4〜9 を押すたびに、その組のうちこの土地で育つ次の野菜)
# warm: 暑さを好む(霜の降りない土地でも、冬にはまけない)
# zones: 育つ気候区分(Region.ZONES。なければどこでも) / regional: 県を選んでから育てられる野菜(選ぶ前の今までのルールには出てこない)
const CROPS := {
	"tomato": {"name": "トマト", "seed_name": "トマトの種", "seasons": ["spring", "summer"], "grow_days": 7, "yield_kg": 30, "keep_days": 4, "seedling_only": true, "group": "fruit"},  # 現実 定植から約 60 日
	"radish": {"name": "ラディッシュ", "seed_name": "ラディッシュの種", "seasons": ["spring", "autumn"], "grow_days": 3, "yield_kg": 6, "keep_days": 3, "group": "root"},  # 現実 約 25 日
	"carrot": {"name": "にんじん", "seed_name": "にんじんの種", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 20, "keep_days": 7, "group": "root"},     # 現実 約 90 日
	"cucumber": {"name": "きゅうり", "seed_name": "きゅうりの種", "seasons": ["spring", "summer"], "grow_days": 5, "yield_kg": 18, "keep_days": 3, "group": "fruit"},  # 現実 約 55 日
	"potato": {"name": "じゃがいも", "seed_name": "じゃがいもの種いも", "seasons": ["spring"], "grow_days": 7, "yield_kg": 25, "keep_days": 10, "group": "imo"},       # 現実 約 90 日
	"garlic": {"name": "ニンニク", "seed_name": "ニンニクの種球", "seasons": ["autumn"], "grow_days": 7, "yield_kg": 5, "keep_days": 10, "hardy": true, "group": "aroma"},  # 現実 約 9 か月(秋に植えて翌夏)
	# ── 県を選ぶようにして足した野菜(2026-11-11 とむの選択。日数は現実を今の野菜と同じく 3〜7 日に縮めた。収量・値段は仮の数字) ──
	"daikon": {"name": "ダイコン", "seed_name": "ダイコンの種", "seasons": ["spring", "autumn"], "grow_days": 6, "yield_kg": 30, "keep_days": 7, "group": "root", "regional": true},  # 現実 約 60〜90 日
	"kabu": {"name": "カブ", "seed_name": "カブの種", "seasons": ["spring", "autumn"], "grow_days": 4, "yield_kg": 15, "keep_days": 4, "group": "root", "regional": true},  # 現実 約 45 日
	"sweet_potato": {"name": "サツマイモ", "seed_name": "サツマイモの苗(つる)", "seasons": ["spring", "summer"], "grow_days": 7, "yield_kg": 18, "keep_days": 14, "group": "imo", "regional": true, "warm": true,
		"zones": ["tohoku", "snowy", "highland", "pacific", "setouchi", "south", "nansei"]},  # 現実 約 120 日。暖かいところの作物で、北海道ではほとんど作らない
	"taro": {"name": "サトイモ", "seed_name": "サトイモの種いも", "seasons": ["spring"], "grow_days": 7, "yield_kg": 15, "keep_days": 10, "group": "imo", "regional": true, "warm": true,
		"zones": ["tohoku", "snowy", "highland", "pacific", "setouchi", "south", "nansei"]},  # 現実 約 150〜180 日
	"eggplant": {"name": "ナス", "seed_name": "ナスの苗", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 18, "keep_days": 3, "group": "fruit", "regional": true},  # 現実 定植から約 60 日。苗を買って植える
	"pepper": {"name": "ピーマン", "seed_name": "ピーマンの苗", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 12, "keep_days": 5, "group": "fruit", "regional": true},  # 現実 定植から約 60 日
	"pumpkin": {"name": "カボチャ", "seed_name": "カボチャの種", "seasons": ["spring"], "grow_days": 7, "yield_kg": 15, "keep_days": 20, "group": "fruit", "regional": true},  # 現実 約 100 日。何か月も持つ
	"goya": {"name": "ゴーヤ", "seed_name": "ゴーヤの種", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 12, "keep_days": 3, "group": "fruit", "regional": true, "warm": true,
		"zones": ["pacific", "setouchi", "south", "nansei"]},  # 現実 約 80 日。暑いところの野菜
	"cabbage": {"name": "キャベツ", "seed_name": "キャベツの種", "seasons": ["spring", "autumn"], "grow_days": 7, "yield_kg": 25, "keep_days": 7, "group": "leaf", "regional": true},  # 現実 約 90 日
	"hakusai": {"name": "ハクサイ", "seed_name": "ハクサイの種", "seasons": ["autumn"], "grow_days": 7, "yield_kg": 35, "keep_days": 7, "hardy": true, "group": "leaf", "regional": true},  # 現実 約 80 日。霜に当たると甘くなる
	"spinach": {"name": "ホウレンソウ", "seed_name": "ホウレンソウの種", "seasons": ["spring", "autumn"], "grow_days": 3, "yield_kg": 5, "keep_days": 3, "hardy": true, "group": "leaf", "regional": true},  # 現実 約 40 日。寒さに強い
	"komatsuna": {"name": "コマツナ", "seed_name": "コマツナの種", "seasons": ["spring", "summer", "autumn"], "grow_days": 3, "yield_kg": 7, "keep_days": 3, "hardy": true, "group": "leaf", "regional": true},  # 現実 約 30 日
	"edamame": {"name": "エダマメ", "seed_name": "エダマメの種", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 6, "keep_days": 2, "group": "bean", "regional": true},  # 現実 約 80 日。採りどきが短い
	"corn": {"name": "トウモロコシ", "seed_name": "トウモロコシの種", "seasons": ["spring"], "grow_days": 7, "yield_kg": 9, "keep_days": 2, "group": "bean", "regional": true},  # 現実 約 90 日。採ってすぐ甘みが落ちる
	# ── 穀物(2026-11-14。石臼で挽くと粉になる。Mill.FLOURS)。grain: 穀物。日数は今の野菜と同じく 3〜7 日に縮めた。収量は現実の 1m² あたりの目安 × 9 ──
	"wheat": {"name": "小麦", "seed_name": "小麦の種もみ", "seasons": ["spring", "autumn"], "grow_days": 7, "yield_kg": 4, "keep_days": 10, "hardy": true, "group": "bean", "grain": true, "regional": true,
		"zones": ["hokkaido", "tohoku", "snowy", "highland", "pacific", "setouchi", "south"]},  # 現実 秋まきで約 8 か月・春まきで約 4 か月。1m² で約 0.4〜0.5kg。沖縄ではほとんど作らない
	"rye": {"name": "ライ麦", "seed_name": "ライ麦の種", "seasons": ["autumn"], "grow_days": 7, "yield_kg": 3, "keep_days": 10, "hardy": true, "group": "bean", "grain": true, "regional": true,
		"zones": ["hokkaido", "tohoku", "snowy", "highland", "pacific"]},  # 現実 秋まきで約 9 か月。寒さに強く、ロシアの黒パンの麦。1m² で約 0.3kg
	"soba": {"name": "ソバ", "seed_name": "ソバの種", "seasons": ["spring", "summer"], "grow_days": 5, "yield_kg": 2, "keep_days": 7, "group": "bean", "grain": true, "regional": true,
		"zones": ["hokkaido", "tohoku", "snowy", "highland", "pacific", "setouchi", "south"]},  # 現実 約 75 日。やせた涼しい土地向き(北海道・長野)。1m² で約 0.1〜0.2kg
	"kibi": {"name": "キビ", "seed_name": "キビの種", "seasons": ["spring", "summer"], "grow_days": 6, "yield_kg": 2, "keep_days": 10, "group": "bean", "grain": true, "regional": true, "warm": true},  # 現実 約 100 日。どこでも育つ雑穀。1m² で約 0.2kg
	# ── 米(2026-11-15 川と一緒に足した)。paddy: 田んぼでしか育たない(川か池から水が引ける区画。GameWorld が paddy_ok を設定する) /
	# dry_growth: 水をやらなかった日の育ち(田んぼは水を切らすとほとんど育たない)。苗を買って田植えする。収穫すると稲わらが取れる ──
	"rice": {"name": "米", "seed_name": "稲の苗", "seasons": ["spring", "summer"], "grow_days": 7, "yield_kg": 5, "keep_days": 10, "group": "bean", "grain": true, "regional": true, "warm": true,
		"paddy": true, "dry_growth": 0.2},  # 現実 田植えから約 120 日。1m² で玄米約 0.5kg。北海道から沖縄まで作る
	"onion": {"name": "タマネギ", "seed_name": "タマネギの苗", "seasons": ["autumn"], "grow_days": 7, "yield_kg": 30, "keep_days": 20, "hardy": true, "group": "aroma", "regional": true},  # 現実 秋に植えて翌初夏(約 7 か月)
	"negi": {"name": "ネギ", "seed_name": "ネギの種", "seasons": ["spring", "autumn"], "grow_days": 7, "yield_kg": 15, "keep_days": 10, "hardy": true, "group": "aroma", "regional": true},  # 現実 約 4 か月以上
}
# 選ぶキーの組(4〜9 の順)
const GROUPS := ["root", "imo", "fruit", "leaf", "bean", "aroma"]
const SPOILED_YIELD := 0.5  # 傷んだ野菜の収量の割合

var land: Land      # GameWorld が設定する
var forest: Forest  # 季節・日付・雨・先送りプレビューは Forest が持っている

var crops := []    # [{pos: Vector2(区画の中心), kind, sown_day: int, water_days: int, last_watered, head,
                   #   weeded_day: int(最後に草を抜いた日。はじめはまいた日), weed_days: int(抜く前に生えていた日数の合計), mulched: bool, bites: int}]
var scars := []    # 荒らされて空いた区画の跡 [{pos: Vector2(区画の中心), day: int(荒らされた日), dug: bool(掘り返された), by: String(Wildlife の id)}]
var straw := 0     # わら(束)
var grass := 0     # 抜いた草(かご。堆肥場に積むと堆肥になる)
var compost := 0   # 堆肥(かご。育っている区画に E で入れる)
var seeds := {}    # 野菜ごとの種の数(1 つで 1 区画ぶん)
var produce := {}  # 野菜ごとの収穫物(kg)。市場で売る
var last_harvest_kg := 0  # 直前の収穫の量(文言用)
var last_harvest_spoiled := false  # 直前の収穫が傷んでいたか(文言用)
var last_meal_extra := 0  # 直前の収穫のうち、食べたもので増えた量(文言用)
var last_weed_loss := 0   # 直前の収穫で、雑草で減った割合(%。文言用)
var last_bitten := false  # 直前の収穫が、かじられていたか(文言用)
var last_compost_extra := 0  # 直前の収穫で、堆肥で増えた量(kg。文言用)
var last_straw := 0       # 直前の収穫で取れたわら(束。文言用)
var paddy_ok := Callable()  # (区画の中心: Vector2) -> bool。GameWorld が設定する(川か池から水が引けるか)
var harvest_rate := Callable()  # () -> float。GameWorld が Kitchen.harvest_rate を設定する(台所は畑を持つので、互いに持つと解放されない)
var last_frost := {}      # 今日の確認で霜で枯れた区画の数 {kind: 数}(知らせる用・保存しない)
var tilled_day := ""      # 最後に区画を耕した日(YYYY-MM-DD)
var tilled_count := 0     # その日に耕した区画の数

func _init() -> void:
	seeds = _zero_counts()
	produce = _zero_counts()

static func _zero_counts() -> Dictionary:
	var d := {}
	for k in CROPS:
		d[k] = 0
	return d

# 暦の日の通し番号(日付をまたぐと 1 増える。植えた時刻によらない)
func day_number() -> int:
	return forest.day_number()

# 保存が必要な変更のあと: 保存してから描き直す
func _commit() -> void:
	dirty.emit()
	changed.emit()

# 足元の区画の野菜。なければ空の Dictionary
func crop_at(pos: Vector2) -> Dictionary:
	var c: Vector2 = land.plot_center(pos)
	for crop in crops:
		if crop.pos == c:
			return crop
	return {}

# 足元の区画に種をまく(from_seedling なら苗を植える。種は使わない。苗の数は Seedlings が持つ)
# 結果: sown / no_plot / occupied / not_season / needs_seedling / no_seed
func sow(pos: Vector2, kind: String, from_seedling := false) -> String:
	var c = land.plot_at(pos)
	if c == null:
		return "no_plot"
	if not crop_at(pos).is_empty():
		return "occupied"
	if not can_sow_now(kind):
		return "not_season"
	if CROPS[kind].get("paddy", false) and not is_paddy_spot(c):
		return "needs_paddy"
	if not from_seedling:
		if CROPS[kind].get("seedling_only", false):
			return "needs_seedling"
		if int(seeds.get(kind, 0)) <= 0:
			return "no_seed"
		seeds[kind] -= 1
	crops.append({
		"pos": c, "kind": kind, "sown_day": day_number(), "water_days": 0, "last_watered": "",
		"head": SEEDLING_HEAD_START if from_seedling else 0.0,
		"weeded_day": day_number(), "weed_days": 0, "mulched": false, "bites": 0, "composted": false,
	})
	scars = scars.filter(func(s): return s.pos != c)  # まき直すと、荒らされた跡は消える
	# 雨の日は一日中降っている扱い。あとからまいた区画も水やり済みにする
	if forest.is_raining():
		_water(crops[-1])
	_commit()
	return "sown"

# 区画(中心 c)を田んぼにできるか(川か池から水が引ける)
func is_paddy_spot(c: Vector2) -> bool:
	return paddy_ok.is_valid() and bool(paddy_ok.call(c))

# その野菜の、水をやらなかった日の育ち(1 日あたり)
static func dry_rate(kind: String) -> float:
	return float(CROPS[kind].get("dry_growth", DRY_GROWTH))

# この土地で育てられる野菜か(県を選ぶ前は、今までの野菜だけ)
func grows_here(kind: String) -> bool:
	if not CROPS.has(kind):
		return false
	if forest.region == null:
		return not CROPS[kind].get("regional", false)
	return forest.region.allows(CROPS[kind])

# その組で、この土地で育てられる野菜(CROPS の順)
func crops_in(group: String) -> Array:
	return CROPS.keys().filter(func(k): return CROPS[k].group == group and grows_here(k))

# その季節にまける(苗を植えられる)か。土地の気候で変わる(霜の降りない土地は、春か秋の野菜を冬にもまける)
func can_sow_in(kind: String, season: String) -> bool:
	return grows_here(kind) and forest.climate().can_sow(CROPS[kind], season)

func can_sow_now(kind: String) -> bool:
	return can_sow_in(kind, forest.season)

# 足元の区画に水をあげる。結果: watered / none / done / ripe
func water_at(pos: Vector2) -> String:
	var c := crop_at(pos)
	if c.is_empty():
		return "none"
	if is_ripe(c):
		return "ripe"
	if not _water(c):
		return "done"
	_commit()
	return "watered"

# まだ今日水をあげていない区画すべてに水をあげる(雨の日)。あげた区画の数を返す
func water_all() -> int:
	var n := 0
	for c in crops:
		if not is_ripe(c) and _water(c):  # 収穫できる野菜には水はいらない(傷むまでの日数が数えられなくなる)
			n += 1
	if n > 0:
		_commit()
	return n

# center から radius 以内の、水がいる区画の数(収穫できる野菜には水はいらない)
func dry_within(center: Vector2, radius: float) -> int:
	var n := 0
	for c in crops:
		if c.pos.distance_to(center) <= radius and not is_ripe(c) and not watered_today(c):
			n += 1
	return n

# center から radius 以内の区画に、まとめて水をあげる(池から)。あげた区画の数を返す
func water_within(center: Vector2, radius: float) -> int:
	var n := 0
	for c in crops:
		if c.pos.distance_to(center) <= radius and not is_ripe(c) and _water(c):
			n += 1
	if n > 0:
		_commit()
	return n

func _water(c: Dictionary) -> bool:
	if c.last_watered == forest.today():
		return false
	c.last_watered = forest.today()
	c.water_days += 1
	return true

func watered_today(c: Dictionary) -> bool:
	return c.last_watered == forest.today()

# 足元の区画を収穫する。結果: harvested / none / preview / growing
func harvest_at(pos: Vector2) -> String:
	var c := crop_at(pos)
	if c.is_empty():
		return "none"
	# 先送りで収穫できないよう、判定は現実の日数で行い、プレビュー中は収穫させない
	if forest.time_offset_years > 0.0:
		return "preview"
	if not is_ripe(c):
		return "growing"
	last_harvest_spoiled = is_spoiled(c)
	last_weed_loss = roundi(weed_loss(c) * 100.0)
	last_bitten = int(c.get("bites", 0)) > 0
	last_harvest_kg = int(CROPS[c.kind].yield_kg)
	if last_harvest_spoiled:
		last_harvest_kg = ceili(last_harvest_kg * SPOILED_YIELD)
	# 雑草とかじられた分(どちらもない区画は今までと同じ量)
	if last_weed_loss > 0 or last_bitten:
		var kg: float = last_harvest_kg * (1.0 - weed_loss(c)) * pow(BITE_YIELD, int(c.get("bites", 0)))
		last_harvest_kg = maxi(1, ceili(kg - 0.001))
	# 堆肥を入れた区画は増える(2026-12-03)
	last_compost_extra = 0
	if c.get("composted", false):
		var before := last_harvest_kg
		last_harvest_kg = ceili(last_harvest_kg * COMPOST_YIELD - 0.001)
		last_compost_extra = last_harvest_kg - before
	last_straw = STRAW_PER_GRAIN if CROPS[c.kind].get("grain", false) else 0
	straw += last_straw
	var before_meal := last_harvest_kg
	if harvest_rate.is_valid():
		last_harvest_kg = ceili(last_harvest_kg * float(harvest_rate.call()))
	last_meal_extra = last_harvest_kg - before_meal
	produce[c.kind] += last_harvest_kg
	crops.erase(c)
	_commit()
	return "harvested"

# ── 雑草とわら ─────────────────────────────────────────────
# 今生えている雑草の日数(0 なら生えていない)。わらを敷いた区画には生えない
func weeds_now(c: Dictionary) -> int:
	if c.get("mulched", false):
		return 0
	return maxi(0, day_number() - int(c.get("weeded_day", day_number())) - WEED_FREE_DAYS)

func has_weeds(c: Dictionary) -> bool:
	return weeds_now(c) > 0

# 雑草で減る収量の割合(0〜WEED_MAX_LOSS)。抜く前に生えていた日数も数える
func weed_loss(c: Dictionary) -> float:
	return minf(WEED_MAX_LOSS, (int(c.get("weed_days", 0)) + weeds_now(c)) * WEED_LOSS)

# 雑草が生えている区画の数(日記用)
func weedy_count() -> int:
	return crops.filter(func(c): return has_weeds(c)).size()

# 草が生えはじめるまでの日数を、今日から数え直す
func _clear_weeds(c: Dictionary) -> void:
	c.weed_days = int(c.get("weed_days", 0)) + weeds_now(c)
	c.weeded_day = day_number()

# E(育っている区画): 雑草を抜く。結果: weeded / none / no_weeds
func weed_at(pos: Vector2) -> String:
	var c := crop_at(pos)
	if c.is_empty():
		return "none"
	if not has_weeds(c):
		return "no_weeds"
	_clear_weeds(c)
	grass += GRASS_PER_WEEDING  # 抜いた草は堆肥場に積める(2026-12-03)
	_commit()
	return "weeded"

# E(育っている区画): 堆肥を 1 かご入れる(1 区画に 1 回。収穫まで効く)。結果: composted / none / already / no_compost / ripe
func compost_at(pos: Vector2) -> String:
	var c := crop_at(pos)
	if c.is_empty():
		return "none"
	if is_ripe(c):
		return "ripe"
	if c.get("composted", false):
		return "already"
	if compost <= 0:
		return "no_compost"
	compost -= 1
	c.composted = true
	_commit()
	return "composted"

# E(育っている区画): わらを 1 束敷く。結果: mulched / none / already / no_straw
func mulch_at(pos: Vector2) -> String:
	var c := crop_at(pos)
	if c.is_empty():
		return "none"
	if c.get("mulched", false):
		return "already"
	if straw <= 0:
		return "no_straw"
	straw -= 1
	_clear_weeds(c)
	c.mulched = true
	_commit()
	return "mulched"

# ── 食害(logic/Pests.gd が呼ぶ) ─────────────────────────────────
# c をかじる。BITES_TO_LOSE 回で食べ尽くされて区画が空く。食べ尽くされたら true
func bite(c: Dictionary, by := "") -> bool:
	c.bites = int(c.get("bites", 0)) + 1
	var gone: bool = c.bites >= BITES_TO_LOSE
	if gone:
		crops.erase(c)
		_add_scar(c.pos, false, by)
	_commit()
	return gone

# c を掘り返す(イノシシ・シカ。区画が空く)
func dig_up(c: Dictionary, by := "") -> void:
	crops.erase(c)
	_add_scar(c.pos, true, by)
	_commit()

func _add_scar(pos: Vector2, dug: bool, by: String) -> void:
	scars = scars.filter(func(s): return s.pos != pos)
	scars.append({"pos": pos, "day": day_number(), "dug": dug, "by": by})

# 足元の区画に残っている、荒らされた跡(SCAR_DAYS 日まで。野菜をまいた区画・区画でなくなった場所にはない)。なければ {}
func scar_at(pos: Vector2) -> Dictionary:
	if land.plot_at(pos) == null:
		return {}
	var c: Vector2 = land.plot_center(pos)
	if not crop_at(c).is_empty():
		return {}
	for s in scars:
		if s.pos == c and _scar_fresh(s):
			return s
	return {}

# 今見えている跡(描く用)
func visible_scars() -> Array:
	return scars.filter(func(s): return _scar_fresh(s) and land.plot_at(s.pos) != null and crop_at(s.pos).is_empty())

func _scar_fresh(s: Dictionary) -> bool:
	var age: int = day_number() - int(s.day)
	return age >= 0 and age < SCAR_DAYS

# 足元の野菜を抜く(種は戻らない)。抜いたら true
func remove_at(pos: Vector2) -> bool:
	var c := crop_at(pos)
	if c.is_empty():
		return false
	crops.erase(c)
	_commit()
	return true

# 足元の 3m マスに区画を置く / 取り消す。野菜が育っている区画は取り消せない
# 結果: placed / removed / outside(Land)、has_crop
# 今日あと何区画耕せるか
func plots_left_today() -> int:
	return NEW_PLOTS_PER_DAY - (tilled_count if tilled_day == forest.today() else 0)

# 結果: Land.toggle_plot の結果か has_crop / limit(今日はもう耕せない)。
# 区画を取り消すと今日の分が 1 つ戻る(置き間違いで損をしないように)
func toggle_plot(pos: Vector2) -> String:
	if not crop_at(pos).is_empty():
		return "has_crop"
	if land.plot_at(pos) == null and plots_left_today() <= 0:
		return "limit"
	var used: int = NEW_PLOTS_PER_DAY - plots_left_today()
	var result: String = land.toggle_plot(pos)
	if result == "placed":
		used += 1
	elif result == "removed":
		used = maxi(0, used - 1)
	else:
		return result
	tilled_day = forest.today()
	tilled_count = used
	return result

# 育った日数の式(畑と小屋の苗で同じ。レビュー C5): まいてからの日数 elapsed のうち、水をやった wet 日は 1 日ぶん、
# やらなかった日は dry 日ぶん育つ
static func grown_days(elapsed: int, wet: int, dry: float) -> float:
	return elapsed * dry + wet * (1.0 - dry)

# 育った日数。今日の分はまだ数えない(今日の水やりは、明日の時点で 1 日ぶんになる)
func growth_days(c: Dictionary) -> float:
	var elapsed: int = day_number() - int(c.sown_day)
	var wet: int = int(c.water_days) - (1 if watered_today(c) else 0)
	return grown_days(elapsed, wet, dry_rate(c.kind)) + float(c.get("head", 0.0))

func is_ripe(c: Dictionary) -> bool:
	return growth_days(c) >= float(CROPS[c.kind].grow_days)

# 収穫できるようになってからの日数。そのあとは水をやらないので、育ちは 1 日に dry_rate ずつ増える
func days_since_ripe(c: Dictionary) -> float:
	return maxf(0.0, (growth_days(c) - float(CROPS[c.kind].grow_days)) / dry_rate(c.kind))

func is_spoiled(c: Dictionary) -> bool:
	return is_ripe(c) and days_since_ripe(c) > float(CROPS[c.kind].keep_days)

# 傷むまであと何日か(傷んでいれば 0)
func days_until_spoiled(c: Dictionary) -> int:
	return maxi(0, ceili(float(CROPS[c.kind].keep_days) - days_since_ripe(c)))

# 明日の時点の育った日数(今日までの水やりはすべて数える)
func _growth_tomorrow(c: Dictionary) -> float:
	var elapsed: int = day_number() + 1 - int(c.sown_day)
	return grown_days(elapsed, int(c.water_days), dry_rate(c.kind)) + float(c.get("head", 0.0))

# 明日の畑の見込み(日記用)。ripe: 収穫できる区画(今できているものも含む) / spoiling: 明日傷みはじめる区画 /
# frost: 明日の霜で枯れる区画(この区画は ripe・spoiling に数えない。枯れるかは apply_frost と同じ _frost_kills で決める)
func tomorrow_counts() -> Dictionary:
	var counts := {"ripe": 0, "spoiling": 0, "frost": 0}
	var tomorrow: int = day_number() + 1
	for c in crops:
		if _frost_kills(c, tomorrow, _is_frost_day(tomorrow)):
			counts.frost += 1
			continue
		var over: float = _growth_tomorrow(c) - float(CROPS[c.kind].grow_days)
		if over >= 0.0:
			counts.ripe += 1
			if over / dry_rate(c.kind) > float(CROPS[c.kind].keep_days) and not is_spoiled(c):
				counts.spoiling += 1
	return counts

# 今日の畑の様子(日記用)。ripe: 収穫できる区画 / dry: まだ水をやっていない区画
func today_counts() -> Dictionary:
	var counts := {"ripe": 0, "dry": 0}
	for c in crops:
		if is_ripe(c):
			counts.ripe += 1
		elif not watered_today(c):
			counts.dry += 1
	return counts

# 毎日水をやったとして、収穫まであと何日か
func days_left(c: Dictionary) -> int:
	return maxi(0, ceili(float(CROPS[c.kind].grow_days) - growth_days(c)))

# 表示用の育ち具合 0〜1(プレビューの先送りを含む。1 年の先送り = 1 日)
func growth_ratio(c: Dictionary) -> float:
	return clampf((growth_days(c) + forest.time_offset_years) / float(CROPS[c.kind].grow_days), 0.0, 1.0)

# 霜(日付が変わったときに呼ぶ): 冬を迎えた野菜は枯れる。枯れた数を last_frost に残す。
# 閉じているあいだに冬が来て過ぎた場合も枯れている。ニンニクは霜に強い。霜の降りない土地(南西諸島)では枯れない
func apply_frost() -> void:
	last_frost = {}
	var today: int = day_number()
	for i in range(crops.size() - 1, -1, -1):
		var c: Dictionary = crops[i]
		if _frost_kills(c, today, forest.season == "winter" and forest.climate().has_frost()):
			last_frost[c.kind] = int(last_frost.get(c.kind, 0)) + 1
			crops.remove_at(i)
	if not last_frost.is_empty():
		_commit()

# その日の確認で霜で枯れるか。frost_now: その日が霜の日か(霜に強い野菜は枯れない)。
# まいた日からその日の前の日までに霜の日があっても枯れている(閉じているあいだに冬が過ぎた)
func _frost_kills(c: Dictionary, day: int, frost_now: bool) -> bool:
	if CROPS[c.kind].get("hardy", false):
		return false
	return frost_now or _winter_between(int(c.sown_day), day)

# from から to の前の日までに、霜の降りる日(土地の冬の日。今までのルールでは 12〜2 月)があるか
func _winter_between(from: int, to: int) -> bool:
	for d in range(from, to):
		if _is_frost_day(d):
			return true
	return false

func _is_frost_day(day: int) -> bool:
	return forest.climate().is_frost_month(int(Forest.date_of_day(day).substr(5, 2)))

# 今日から霜の日(土地の冬の最初の日。今までのルールでは 12 月 1 日)までの日数。冬のあいだは 0。霜の降りない土地は 366
func days_to_frost() -> int:
	return _days_to_frost_from(day_number())

func _days_to_frost_from(today: int) -> int:
	for d in range(today, today + 366):
		if _is_frost_day(d):
			return d - today
	return 366

# 霜の降りはじめる日の文言。例: 「12月1日」
func frost_date_text() -> String:
	return "%d月1日" % forest.climate().winter_start_month()

# 毎日水をやっても、育ちきる前に霜で枯れるか(霜に強い野菜は枯れない)。
# 育ちきった日が霜の日なら、その朝に枯れるので間に合わない
func misses_frost(c: Dictionary) -> bool:
	if CROPS[c.kind].get("hardy", false):
		return false
	return days_left(c) >= days_to_frost()

# 霜が近いか(霜の日の 7 日前から前の日まで。今までのルールでは 11 月 24 日から月末まで。霜に弱い野菜が畑にあるときだけ)。date は YYYY-MM-DD
func frost_is_near(date: String) -> bool:
	var left := _days_to_frost_from(int(Time.get_unix_time_from_datetime_string(date) / 86400.0))
	if left < 1 or left > 7:
		return false
	for c in crops:
		if not CROPS[c.kind].get("hardy", false):
			return true
	return false

# ── セーブ用(ファイルの読み書きは GameWorld) ───────────────────────
func to_save() -> Dictionary:
	var list := []
	for c in crops:
		list.append({
			"x": c.pos.x, "y": c.pos.y, "kind": c.kind, "sown_day": c.sown_day,
			"water_days": c.water_days, "last_watered": c.last_watered, "head": c.get("head", 0.0),
			"weeded_day": c.get("weeded_day", day_number()), "weed_days": c.get("weed_days", 0), "mulched": c.get("mulched", false), "bites": c.get("bites", 0),
			"composted": c.get("composted", false),
		})
	var scar_list := []
	for s in scars:
		if _scar_fresh(s):  # 古い跡は保存しない
			scar_list.append({"x": s.pos.x, "y": s.pos.y, "day": s.day, "dug": s.dug, "by": s.by})
	return {"crops": list, "seeds": seeds, "produce": produce, "tilled_day": tilled_day, "tilled_count": tilled_count, "straw": straw, "scars": scar_list, "grass": grass, "compost": compost}

func from_save(d: Dictionary) -> void:
	tilled_day = SaveRead.text(d, "tilled_day")
	tilled_count = SaveRead.count(d, "tilled_count")
	straw = SaveRead.count(d, "straw")
	grass = SaveRead.count(d, "grass")      # 抜いた草と堆肥の記録がないセーブ(2026-12-03 より前)は 0 から
	compost = SaveRead.count(d, "compost")
	seeds = _zero_counts()
	produce = _zero_counts()
	var saved_seeds := SaveRead.dict(d.get("seeds"))
	var saved_produce := SaveRead.dict(d.get("produce"))
	for k in CROPS:
		seeds[k] = SaveRead.count(saved_seeds, k)
		produce[k] = SaveRead.count(saved_produce, k)
	# 1 区画ずつ確かめ、おかしな野菜だけ飛ばす
	crops.clear()
	for item in SaveRead.list(d.get("crops")):
		var c := SaveRead.dict(item)
		var pos = SaveRead.point(c)
		if pos == null or not (SaveRead.text(c, "kind") in CROPS) or not SaveRead.is_num(c.get("sown_day")):
			continue
		crops.append({
			"pos": pos,
			"kind": c.kind,
			"sown_day": SaveRead.whole(c, "sown_day"),
			"water_days": SaveRead.count(c, "water_days"),
			"last_watered": SaveRead.text(c, "last_watered"),
			"head": maxf(0.0, SaveRead.num(c, "head")),
			# 雑草の記録がない古いセーブの区画は、読んだ日から数える(読んだとたんに草だらけにならないように)
			"weeded_day": SaveRead.whole(c, "weeded_day") if SaveRead.is_num(c.get("weeded_day")) else day_number(),
			"weed_days": SaveRead.count(c, "weed_days"),
			"mulched": c.get("mulched", false) == true,
			"bites": mini(BITES_TO_LOSE - 1, SaveRead.count(c, "bites")),
			"composted": c.get("composted", false) == true,  # 堆肥の記録がない区画(2026-12-03 より前)は入れていない
		})
	# 荒らされた跡の記録がないセーブ(2026-12-03 より前)は、跡なしから。読めない跡は 1 つずつ飛ばす
	scars.clear()
	for item in SaveRead.list(d.get("scars")):
		var s := SaveRead.dict(item)
		var pos = SaveRead.point(s)
		if pos == null or not SaveRead.is_num(s.get("day")):
			continue
		scars.append({"pos": pos, "day": SaveRead.whole(s, "day"), "dug": s.get("dug", false) == true, "by": SaveRead.text(s, "by")})
	changed.emit()
