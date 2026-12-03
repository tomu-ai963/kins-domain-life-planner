extends RefCounted

# ── 堆肥場: - を押したときの文言・そばの行・持ち物の文言(2026-12-03 とむ「抜いた草を堆肥にする」) ──────────
# Main が 1 つ持ち(Main.compost_work)、main を通して world・HUD を使う。ルールは logic/Compost.gd、堆肥を入れるのは Garden.compost_at
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")

const MESSAGES := {
	"placed": "丸太 %d本で堆肥場を作った。雑草を E で抜くと、抜いた草がたまる。ここで - を押すと積める(%d日で堆肥になる)",
	"blocked": "ここには堆肥場を作れない(区画・小屋・池・木・巣箱などから 1m 離す。土地の端も不可)",
	"no_wood": "堆肥場の囲いには丸太が %d本いる",
	"preview": "未来のプレビュー中は堆肥場を使えない",
	"far": "堆肥場はひとつまで(今の堆肥場のそばで - を押す)",
}

var main: MainScript
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

func _front() -> Vector2:
	var p: Node = main.get_node("Player")
	return main.player_pos() + p.facing() * main.HIVE_FRONT if p.has_method("facing") else main.player_pos()

# -: 堆肥場を置く / 草を積んで、できた堆肥を取り出す
func act() -> void:
	var c := world.compost
	var g := world.garden
	var result: String = world.compost_action(main.player_pos(), _front())
	match result:
		"placed":
			main._act("build", c.site)
			hud.show_message(MESSAGES.placed % [c.LOG_COST, c.DAYS], 6.0)
		"worked":
			main._act("pull", c.site)
			var parts := PackedStringArray()
			if c.last_taken > 0:
				parts.append("堆肥を %dかご取り出した(持っている %dかご。育っている区画で E で入れると、収量が %d%% 増える)" % [c.last_taken, g.compost, roundi((g.COMPOST_YIELD - 1.0) * 100.0)])
			if c.last_stacked > 0:
				parts.append("抜いた草を %dかご積んだ(%d日で堆肥になる)" % [c.last_stacked, c.DAYS])
			hud.show_message("。".join(parts), 6.0)
		"nothing":
			hud.show_message(nothing_text(), 5.0)
		"no_wood":
			hud.show_message(MESSAGES.no_wood % c.LOG_COST)
		_:
			hud.show_message(MESSAGES.get(result, result))

# 積む草も、取り出す堆肥もないとき
func nothing_text() -> String:
	var c := world.compost
	if c.heap_grass() >= c.MAX_HEAP:
		return "堆肥場はいっぱい(草 %dかごまで)。堆肥になるまで待つ(あと%d日)" % [c.MAX_HEAP, c.days_to_ready()]
	if c.heap_grass() > 0:
		return "積んだ草が堆肥になるまで、あと%d日(抜いた草は持っていない。雑草を E で抜くとたまる)" % c.days_to_ready()
	return "積む草がない(雑草を E で抜くと、抜いた草がたまる)"

# 左上に出す、堆肥場のそばの 1 行。そばになければ ""
func line() -> String:
	var c := world.compost
	if not c.is_near(main.player_pos()):
		return ""
	var g := world.garden
	var parts := PackedStringArray()
	if c.ready_compost() > 0:
		parts.append("堆肥 %dかご できている(- で取り出す)" % c.ready_compost())
	if c.heap_grass() > 0 and c.days_to_ready() > 0:
		parts.append("積んだ草 %dかご(あと%d日で堆肥)" % [c.heap_grass() - c.ready_grass(), c.days_to_ready()])
	if g.grass > 0:
		parts.append("抜いた草 %dかご(- で積む)" % g.grass)
	if parts.is_empty():
		parts.append("空(雑草を E で抜くと草がたまる)")
	return "堆肥場: " + "・".join(parts)

# 体のそばの札: 取り出せる堆肥か、積める草があるときだけ。[キー, 言葉] か []
func near_action() -> Array:
	var c := world.compost
	if not c.is_near(main.player_pos()):
		return []
	if c.ready_compost() > 0:
		return [KEY_MINUS, "堆肥"]
	if world.garden.grass > 0 and c.heap_grass() < c.MAX_HEAP:
		return [KEY_MINUS, "草を積む"]
	return []

# 持ち物の道具の行に足す: 「  抜いた草 3かご  堆肥 2かご」
func stock_text() -> String:
	var g := world.garden
	var text := ""
	if g.grass > 0:
		text += "  抜いた草 %dかご" % g.grass
	if g.compost > 0:
		text += "  堆肥 %dかご" % g.compost
	return text
