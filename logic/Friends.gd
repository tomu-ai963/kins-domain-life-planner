extends RefCounted

# ── 生き物と仲良くなったときの良いこと(描画を持たない。2026-12-03 とむ「仲良くなったときの良いこと」) ──────
# 仲良し度(logic/Pests.gd)が Pests.FRIEND_SAFE 以上のあいだ:
# - 畑を荒らさない(Pests。前から)
# - 近づいても逃げない(見た目。view/3d/WildlifeView3D.gd が is_tame を見る。渡り鳥は通りすがりなので逃げる)
# - 木の実を埋める: 秋と冬、リス・エゾリス・ヤマガラが、土地のどんぐりの木(と杉)の実を土に埋める。
#   埋めた実の一部は春に芽を出す(現実でも、食べ忘れた実から林が広がる)。仲良くなる前に埋めた実も春には出る
# - 贈り物: 朝、餌台のそばに、来ている生き物の置いていった物がある。歩いて近づくと拾える。
#   リスは木の実(木の種になる)、小鳥は羽、カラスはきれいな小石(羽と小石は記念品として持ち物に残る)
# 日付と場所で決まる(開き直しても同じ)。数字はすべて仮。文言は Main、見た目は view/ が決める。座標の単位は m
const SaveRead = preload("res://logic/SaveRead.gd")
const Forest = preload("res://logic/Forest.gd")

signal changed  # 見た目に関わる状態が変わった
signal dirty    # セーブに入る状態が変わった

# 実を埋める木(Forest.SPECIES の id)。どんぐりの木・ブナ・シベリア杉(ホシガラスやリスが実を埋めて林が広がる)
const CACHE_TREES := ["konara", "kunugi", "mizunara", "shirakashi", "sudajii", "buna", "cedar"]
const HOARDERS := ["squirrel", "ezo_squirrel", "yamagara"]  # 実を埋める生き物(Wildlife.SPECIES の id)
const CACHE_SEASONS := ["autumn", "winter"]
const CACHE_CHANCE := 0.35   # 一晩で実を埋める見込み
const MAX_CACHES := 8        # 埋めておける数(春を待っているもの)
const CACHE_NEAR := 3.0      # 埋める場所: 実をとった木から 3〜10m
const CACHE_FAR := 10.0
const SPROUT_SEASON := "spring"
const MIN_SPROUT := 0.5      # 芽が出る見込みの下限(その木の発芽率と比べて大きいほう)
const TREE_GAP := 2.0        # ほかの木の幹からこれより近くには生えない
const PLOT_GAP := 1.0        # 区画の端からこれより近くには生えない

# 贈り物を置いていく生き物と、置いていく物。seed: 木の種 / feather: 羽 / pebble: きれいな小石
const GIVERS := {
	"squirrel": "seed", "ezo_squirrel": "seed",
	"sparrow": "feather", "tit": "feather", "yamagara": "feather", "bullfinch": "feather", "mejiro": "feather", "starling": "feather",
	"crow": "pebble",
}
const GIFT_CHANCE := 0.4     # 朝、餌台 1 つに贈り物がある見込み
const GIFT_SEEDS := 2        # 木の実の贈り物の粒数
const GIFT_OFFSET := 0.9     # 餌台の柱からの距離(m)
const PICK_RADIUS := 1.2     # これより近づくと拾う
const KEEPSAKES := ["feather", "pebble"]

var forest: Forest     # GameWorld が設定する
var pests = null       # GameWorld が設定する(仲良し度)
var wildlife = null    # GameWorld が設定する(来ている生き物)
var feeders = null     # GameWorld が設定する(贈り物を置く餌台)
var spot_ok := Callable()  # GameWorld が設定する: (pos) -> bool。木がひとりでに生えてよい場所か(小屋・区画・池などから離れている)

var caches := []       # 埋めた実 [{pos: Vector2, species, day: int, by}]
var gifts := []        # 餌台のそばの贈り物 [{pos: Vector2, kind: seed/feather/pebble, species(seed のとき), amount, by}]
var keepsakes := {"feather": 0, "pebble": 0}
var last_cached := {}  # 今朝埋めた実(知らせる用・保存しない)
var last_sprouted := []  # 今朝芽を出した木 [{species, by}](知らせる用・保存しない)
var last_gifts := 0    # 今朝置いてあった贈り物の数(知らせる用・保存しない)

func is_tame() -> bool:
	return pests != null and pests.is_safe()

# 今この土地に来ていて、実を埋める生き物の id(HOARDERS の順)。いなければ ""
func hoarder() -> String:
	if wildlife == null:
		return ""
	for id in HOARDERS:
		if wildlife.would_come(id):
			return id
	return ""

# 実を埋める元になる木(根付いていて、実をつける樹齢の CACHE_TREES)
func source_trees() -> Array:
	return forest.trees.filter(func(t): return str(t.species) in CACHE_TREES and forest.is_established(t) \
		and forest.real_age_years(t) >= float(Forest.SPECIES[t.species].seed_age))

# 日付が変わったときに呼ぶ(GameWorld.check_new_day)。春なら埋めた実が芽を出し、仲良しなら実を埋めて贈り物を置く
func new_day() -> void:
	last_cached = {}
	last_sprouted = []
	last_gifts = 0
	if forest.time_offset_years > 0.0:
		return
	var day: int = forest.day_number()
	if forest.season == SPROUT_SEASON:
		_sprout(day)
	if is_tame():
		if forest.season in CACHE_SEASONS:
			_cache(day)
		_leave_gifts(day)
	dirty.emit()
	changed.emit()

func _rng(tag: String, day: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s:%d" % [tag, day]).hash()
	return rng

# 実を 1 つ埋める(一晩に 1 つまで)
func _cache(day: int) -> void:
	if caches.size() >= MAX_CACHES:
		return
	var by := hoarder()
	var sources := source_trees()
	if by == "" or sources.is_empty():
		return
	var rng := _rng("cache", day)
	if rng.randf() >= CACHE_CHANCE:
		return
	var tree: Dictionary = sources[rng.randi_range(0, sources.size() - 1)]
	for i in range(8):
		var pos: Vector2 = tree.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(CACHE_NEAR, CACHE_FAR)
		if _can_grow(pos):
			var c := {"pos": pos, "species": str(tree.species), "day": day, "by": by}
			caches.append(c)
			last_cached = c
			return

# 春: 春より前に埋めた実が、芽を出すか土に還る(どちらにしても、埋めた実はなくなる)
func _sprout(day: int) -> void:
	var keep := []
	for c in caches:
		if int(c.day) >= day:
			keep.append(c)
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = ("sprout:%.2f:%.2f:%d" % [c.pos.x, c.pos.y, int(c.day)]).hash()
		var chance: float = maxf(MIN_SPROUT, float(Forest.SPECIES[c.species].germination))
		if rng.randf() < chance and _can_grow(c.pos, false):
			forest.add_wild_tree(c.pos, c.species, c.by)
			last_sprouted.append({"species": c.species, "by": c.by})
	caches = keep

# 木がひとりでに生えてよい場所か(呼ぶ側の決まり + ほかの木から離れている)。
# with_caches: ほかの埋めた実からも離す(埋めるとき。芽を出すときは、埋めた実どうしはもう離れている)
func _can_grow(pos: Vector2, with_caches := true) -> bool:
	if forest.is_outside_land(pos):
		return false
	if spot_ok.is_valid() and not bool(spot_ok.call(pos)):
		return false
	for t in forest.trees:
		if t.pos.distance_to(pos) < TREE_GAP:
			return false
	return not with_caches or not caches.any(func(c): return c.pos.distance_to(pos) < TREE_GAP)

# 朝、餌台のそばに贈り物を置く(餌台 1 つに 1 つまで。拾うまで残る)
func _leave_gifts(day: int) -> void:
	if feeders == null or wildlife == null:
		return
	var here := GIVERS.keys().filter(func(id): return wildlife.would_come(id))
	if here.is_empty():
		return
	for f in feeders.feeders:
		if gifts.any(func(g): return g.pos.distance_to(f.pos) < GIFT_OFFSET * 2.0):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = ("gift:%d:%.1f:%.1f" % [day, f.pos.x, f.pos.y]).hash()
		if rng.randf() >= GIFT_CHANCE:
			continue
		var by: String = here[rng.randi_range(0, here.size() - 1)]
		var kind: String = GIVERS[by]
		var g := {"pos": f.pos + Vector2.from_angle(rng.randf() * TAU) * GIFT_OFFSET, "kind": kind, "species": "", "amount": 1, "by": by}
		if kind == "seed":
			var sources := source_trees()
			g.species = str(sources[rng.randi_range(0, sources.size() - 1)].species) if not sources.is_empty() else forest.nut_seed()
			g.amount = GIFT_SEEDS
		gifts.append(g)
		last_gifts += 1

# pos のそばの贈り物を拾う。拾ったもの [{kind, species, amount, by}] を返す(木の実は種に、羽と小石は記念品に)
func collect_near(pos: Vector2, radius := PICK_RADIUS) -> Array:
	var got := []
	for i in range(gifts.size() - 1, -1, -1):
		var g: Dictionary = gifts[i]
		if g.pos.distance_to(pos) > radius:
			continue
		if g.kind == "seed":
			forest.seeds[g.species] = int(forest.seeds.get(g.species, 0)) + int(g.amount)
		else:
			keepsakes[g.kind] = int(keepsakes.get(g.kind, 0)) + int(g.amount)
		got.append(g)
		gifts.remove_at(i)
	if not got.is_empty():
		dirty.emit()
		changed.emit()
	return got

# ── セーブ用(ファイルの読み書きは GameWorld) ───────────────────────
func to_save() -> Dictionary:
	var cs := []
	for c in caches:
		cs.append({"x": c.pos.x, "y": c.pos.y, "species": c.species, "day": c.day, "by": c.by})
	var gs := []
	for g in gifts:
		gs.append({"x": g.pos.x, "y": g.pos.y, "kind": g.kind, "species": g.species, "amount": g.amount, "by": g.by})
	return {"caches": cs, "gifts": gs, "keepsakes": keepsakes}

# 記録がないセーブ(2026-12-03 より前)は、埋めた実も贈り物もなしから。読めないものは 1 つずつ飛ばす
func from_save(d: Dictionary) -> void:
	caches.clear()
	for item in SaveRead.list(d.get("caches")):
		var c := SaveRead.dict(item)
		var pos = SaveRead.point(c)
		var species := SaveRead.text(c, "species")
		if pos == null or not (species in Forest.SPECIES) or not SaveRead.is_num(c.get("day")):
			continue
		caches.append({"pos": pos, "species": species, "day": SaveRead.whole(c, "day"), "by": SaveRead.text(c, "by")})
		if caches.size() >= MAX_CACHES:
			break
	gifts.clear()
	for item in SaveRead.list(d.get("gifts")):
		var g := SaveRead.dict(item)
		var pos = SaveRead.point(g)
		var kind := SaveRead.text(g, "kind")
		var species := SaveRead.text(g, "species")
		if pos == null or not (kind in ["seed"] + KEEPSAKES) or (kind == "seed" and not (species in Forest.SPECIES)):
			continue
		gifts.append({"pos": pos, "kind": kind, "species": species, "amount": maxi(1, SaveRead.count(g, "amount")), "by": SaveRead.text(g, "by")})
	var k := SaveRead.dict(d.get("keepsakes"))
	keepsakes = {"feather": SaveRead.count(k, "feather"), "pebble": SaveRead.count(k, "pebble")}
	changed.emit()
