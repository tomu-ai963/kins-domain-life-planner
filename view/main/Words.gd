extends RefCounted

# ── 名前と単位: 品・道具・水の出どころ・生き物の呼び名と、文言を整える小さな処理 ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.words)、市場・台所・訪問者・家族の画面と左上の行も使う。
# 決まった名前の表(季節・道具・家具など)は Messages.gd。文言を返すだけで、ゲームの状態は変えない
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Msg = preload("res://view/main/Messages.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world

func _init(m: MainScript) -> void:
	main = m

func produce_name(item: String) -> String:
	if item == world.visitors.FIREWOOD:
		return "薪"
	if item.begins_with("seed_"):
		return world.forest.SPECIES[item.trim_prefix("seed_")].name + "の種"
	if world.forest.FRUITS.has(item):
		return world.forest.SPECIES[item].name
	if item == "honey":
		return "はちみつ"
	if item == "shiitake":
		return "シイタケ"
	if item.begins_with("seedling_"):
		return world.garden.CROPS[item.trim_prefix("seedling_")].name + "の苗"
	if world.kitchen.RECIPES.has(item):
		return world.kitchen.RECIPES[item].name
	if item.begins_with("flour_"):
		return world.mill.FLOURS[item.trim_prefix("flour_")].name
	return world.garden.CROPS[item].name

func produce_unit(item: String) -> String:
	if item == world.visitors.FIREWOOD:
		return "回分"
	if item.begins_with("seed_"):
		return "粒"
	if world.forest.FRUITS.has(item):
		return world.forest.FRUITS[item].unit
	if world.kitchen.RECIPES.has(item):
		return world.kitchen.RECIPES[item].unit
	if item == "shiitake":
		return "個"
	return "鉢" if item.begins_with("seedling_") else "kg"

func produce_count(item: String) -> int:
	if item.begins_with("seed_"):
		return int(world.forest.seeds.get(item.trim_prefix("seed_"), 0))
	if world.forest.FRUITS.has(item):
		return int(world.forest.produce[item])
	if item == "honey":
		return int(world.bees.stock.honey)
	if item == "shiitake":
		return int(world.shiitake.stock.shiitake)
	if item.begins_with("seedling_"):
		return int(world.seedlings.ready[item.trim_prefix("seedling_")])
	if world.kitchen.RECIPES.has(item):
		return int(world.kitchen.stock[item])
	if item.begins_with("flour_"):
		return int(world.mill.flour[item.trim_prefix("flour_")])
	return int(world.garden.produce[item])

# 「トマト 10kg」のような材料の文言
func _amount_text(item: String, n: int) -> String:
	return "%s %d%s" % [produce_name(item), n, produce_unit(item)]

# ガソリンの量の文言(0.1L 単位の整数 → 「4.5L」)
func gas_text(n: int) -> String:
	return "%.1fL" % (n / 10.0)

# 水の出どころ(GameWorld.water_source)の名前
func source_name(source: String) -> String:
	return {"well": "井戸", "river": "川"}.get(source, "池")

# まける季節の文言(土地の気候で変わる)。例: 「春・秋」
func crop_seasons(kind: String) -> String:
	var names := PackedStringArray()
	for s in ["spring", "summer", "autumn", "winter"]:
		if world.garden.can_sow_in(kind, s):
			names.append(Msg.SEASON_NAMES[s])
	return "・".join(names)

# 選んでいる植えるもの(HUD 用)。例: 「白樺の種」
func selected_name() -> String:
	return world.forest.SPECIES[main.selected_species].name + "の" + Msg.FORM_NAMES[main.selected_form]

# 種の注文の並び。例: 「ラディッシュ 3・にんじん 2」
func orders_text(orders: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind in orders:
		parts.append("%s %d" % [world.garden.CROPS[kind].name, int(orders[kind])])
	return "・".join(parts)

# 樹種の名前を「・」でつなぐ。例: 「ブナ・ミズナラ」
func _names_of(species: Array) -> String:
	return "・".join(PackedStringArray(species.map(func(sp): return world.forest.SPECIES[sp].name)))

func _creature_name(id: String) -> String:
	if world.wildlife.SPECIES.has(id):
		return world.wildlife.SPECIES[id].name
	return world.pond.CREATURES[id].name

# その土地のクエストの文言(家族の木は土地で変わる)
func quest_text(id: String) -> Dictionary:
	var t: Dictionary = Msg.QUEST_TEXTS[id].duplicate()
	for k in t:
		t[k] = local_text(t[k])
	return t

# 決まった文言の木の名前を、その土地の木に置き換える(県を選ぶ前は今までの文言のまま)。
# 白樺の種 → 餌台に置く種(その土地の広葉樹)、シベリア杉 → 家族の木、家族の杉 → ガジュマルなら家族の木
func local_text(text: String) -> String:
	var f := world.forest
	var wind: String = f.wind_seed()
	if wind != "birch":
		var sp: Dictionary = f.SPECIES[wind]
		text = text.replace("白樺は樹齢15年から", "%sは樹齢%d年から" % [sp.name, int(sp.wood_age)])
		text = text.replace("白樺の種", sp.name + "の種").replace("白樺の根元", sp.name + "の根元")
	text = text.replace("{養蜂家}", world.visitors.name_of("fyodor"))  # 訪問者の名前は地方で決まる(2026-11-26)
	var family: String = world.quests.family_tree()
	if family != "cedar":
		text = text.replace("シベリア杉", f.SPECIES[family].name)
		if family != "sugi":
			text = text.replace("家族の杉", "家族の木")
	return text

# 言葉の中の呼びかけを置き換える。{呼} は訪問者なら「○○さん、」、配偶者なら「○○、」。{親} は子どもの「お母さん、」「お父さん、」。
# 名前・性別を決めていなければ消す
func with_call(text: String, speaker := "visitor") -> String:
	var p := world.profile
	var address := ""
	if p.chosen:
		address = ("%s、" % p.name) if speaker == "spouse" else ("%sさん、" % p.name)
	var parent: String = p.parent_word() + "、" if p.chosen and p.parent_word() != "" else ""
	return text.replace("{呼}", address).replace("{親}", parent)

# 向きの文言(画面の上が北)
static func compass(to: Vector2) -> String:
	const NAMES := ["東", "南東", "南", "南西", "西", "北西", "北", "北東"]
	var i: int = posmod(roundi(to.angle() / (TAU / NAMES.size())), NAMES.size())
	return NAMES[i]

# n 個ごとに折り返して並べる(市場の画面と重ならない幅にするため)
static func _rows(parts: PackedStringArray, n: int) -> String:
	var rows := PackedStringArray()
	for i in range(0, parts.size(), n):
		rows.append("  ".join(parts.slice(i, i + n)))
	return "\n    ".join(rows)

static func _bullets(items: PackedStringArray, empty_text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for item in items:
		out.append("・" + item)
	if out.is_empty():
		out.append("・" + empty_text)
	return out
