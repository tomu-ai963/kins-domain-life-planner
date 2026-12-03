extends RefCounted

# ── 原木シイタケ: 0 でほだ木を置く・E で採る・そばの 1 行・日記の行の文言(2026-11-26) ──────────
# Main が 1 つ持ち(Main.shiitake_work)、main を通して world・HUD を使う。ルールは logic/Shiitake.gd
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Shiitake = preload("res://logic/Shiitake.gd")

# 置けないときの文言(Shiitake.place の結果)。木を植えられない場所の理由は SPOT_NAMES で「…の近くには置けない」にする
const PLACE_MESSAGES := {
	"too_many": "ほだ木は%d本まで",
	"no_log": "コナラかクヌギの丸太がいる(自分で育てた木を Z で伐る。市場の丸太や、ほかの木の丸太は原木にならない)",
	"no_spawn": "シイタケの種駒がない(市場で買える。1袋で原木1本)",
	"preview": "未来のプレビュー中は置けない",
	"no_shade": "日なたには置けない(育った木の枝の下の、日陰に置く)",
	"trunk": "幹に近すぎる(少し離れた、枝の下に置く)",
	"near_log": "ほかのほだ木に近すぎる",
	"outside": "一族の土地の外には置けない",
	"plot": "菜園の区画には置けない",
	"pond": "池の近くには置けない",
}
const SPOT_NAMES := {"cabin": "小屋", "hive": "巣箱", "feeder": "餌台", "well": "井戸", "mill": "石臼", "compost": "堆肥場", "tent": "テント", "yard": "小屋の東の庭"}

const CLEAR_CONFIRM_SECONDS := 4.0  # ほだ木のそばで 0 を押したら、この時間内にもう一度押すと片付く(木を伐るときと同じ)

var main: MainScript
var _clear_pending := {}   # 0 を 1 回押して確認中のほだ木(Shiitake.logs の要素)
var _clear_deadline := 0.0 # いつまでにもう一度押せば片付くか(秒)
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

# 0: 足元にほだ木を置く(コナラ・クヌギの丸太 1 本に種駒 1 袋を打ち込む)。
# すぐそば(Shiitake.CLEAR_REACH)にほだ木があれば、そのほだ木を片付ける(2026-12-03)
func place() -> void:
	var s := world.shiitake
	var pos: Vector2 = main.player_pos()
	var near: Dictionary = s.log_near(pos, s.CLEAR_REACH)
	if not near.is_empty():
		clear(near, pos)
		return
	var result: String = s.place(pos)
	if result == "placed":
		main._act("build", pos)
		hud.show_message("コナラ・クヌギの丸太に種駒を打ち込んで、林の日陰に置いた(ほだ木 %d/%d本)。菌が回るまで %d日。そのあと春と秋、雨の翌日に生えやすい" % [s.logs.size(), s.MAX_LOGS, s.SPAWN_DAYS], 7.0)
		return
	hud.show_message(place_message(result))

# ほだ木を片付ける。間違えて押さないように、1 回目は確認の文言だけ出す
func clear(l: Dictionary, pos: Vector2) -> void:
	var s := world.shiitake
	if world.forest.time_offset_years > 0.0:
		hud.show_message("未来のプレビュー中は片付けられない")
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if not (is_same(l, _clear_pending) and now <= _clear_deadline):
		_clear_pending = l
		_clear_deadline = now + CLEAR_CONFIRM_SECONDS
		hud.show_message("もう一度 0 でほだ木を片付ける(%s。丸太と種駒は戻らない)" % clear_note(l), CLEAR_CONFIRM_SECONDS)
		return
	_clear_pending = {}
	var at: Vector2 = l.pos
	if s.clear(pos) != "cleared":
		return
	main._act("pull", at)
	var picked := "。生えていたシイタケを%d個採った" % s.last_caps if s.last_caps > 0 else ""
	hud.show_message("ほだ木を片付けて、林の土に還した%s(ほだ木 %d/%d本)" % [picked, s.logs.size(), s.MAX_LOGS], 5.0)

# 片付ける前の確認に添える、そのほだ木の様子
func clear_note(l: Dictionary) -> String:
	var s := world.shiitake
	if s.is_ready(l):
		return "生えているシイタケ %d個は採ってから片付ける" % int(l.caps)
	if not s.is_colonized(l):
		return "菌が回るまで、あと %d日" % s.days_to_colonize(l)
	return "このほだ木から、あと %d回採れる" % (s.FLUSHES - int(l.flushes))

static func place_message(result: String) -> String:
	if result == "too_many":
		return PLACE_MESSAGES.too_many % Shiitake.MAX_LOGS
	if PLACE_MESSAGES.has(result):
		return PLACE_MESSAGES[result]
	return "%sの近くには置けない" % SPOT_NAMES.get(result, "ほかの物")

# E: そばのほだ木のシイタケを採る。ほだ木がなければ false(ほかの収穫へ)。
# まだ生えていなくて、そばに実った果樹があれば、果樹のほうを採る(false)
func try_harvest(pos: Vector2) -> bool:
	var s := world.shiitake
	var l: Dictionary = s.log_near(pos)
	if l.is_empty():
		return false
	if not s.is_ready(l):
		var f := world.forest
		var i: int = f.nearest_fruit_index(pos, main.REACH)
		if i >= 0 and f.shows_fruit(f.trees[i]):
			return false
		hud.show_message("ほだ木: " + state_text(l))
		return true
	s.harvest(pos)
	main._act("pick", l.pos)
	var after := "。このほだ木は採りきって、朽ちて土に還った" if s.last_rotted > 0 else "(このほだ木から、あと %d回採れる)" % (s.FLUSHES - int(l.flushes))
	hud.show_message("シイタケを%d個採った%s。市場で1個 %d₽。ストーブで干し椎茸にもできる" % [s.last_caps, after, world.market.SELL_PRICES.shiitake], 6.0)
	return true

# ほだ木の今の様子
func state_text(l: Dictionary) -> String:
	var s := world.shiitake
	if s.is_ready(l):
		return "シイタケが %d個生えている(E で採る)" % int(l.caps)
	if not s.is_colonized(l):
		return "菌が回るまで、あと %d日" % s.days_to_colonize(l)
	if not s.is_shaded(l.pos):
		return "日陰の木がなくなって乾いている(そばに木が育つと、また生える)"
	var left := "あと %d回採れる" % (s.FLUSHES - int(l.flushes))
	if not (world.forest.season in s.SEASONS):
		return "春と秋に生える(%s)" % left
	return "春と秋、雨の翌日に生えやすい(%s)" % left

# 左上に出す、ほだ木のそば・置ける日陰の 1 行。どちらでもなければ ""
func line() -> String:
	var s := world.shiitake
	var pos: Vector2 = main.player_pos()
	var l: Dictionary = s.log_near(pos)
	if not l.is_empty():
		# すぐそばなら片付けられることも出す。採れるときは E の案内だけ(体のそばの札が「(E で採る)」で決まるため)
		var clear_hint := "・0 で片付ける" if not s.is_ready(l) and l.pos.distance_to(pos) <= s.CLEAR_REACH else ""
		return "ほだ木: " + state_text(l) + clear_hint
	# 置ける日陰: コナラ・クヌギの丸太を持っているときだけ出す(持っていなければ、日陰のたびに出てうるさい)
	if s.logs.size() >= s.MAX_LOGS or world.cabin.oak_log_count() <= 0 or s.spot_problem(pos) != "":
		return ""
	if s.spawn <= 0:
		return "日陰: 市場でシイタケの種駒を買うと、0 でコナラ・クヌギの丸太を原木にして置ける"
	return "日陰: 0 で原木を置ける(コナラ・クヌギの丸太 %d本・種駒 %d袋)" % [world.cabin.oak_log_count(), s.spawn]

# 体のそばの札(Main.near_action)。なければ []
func near_action() -> Array:
	var text := line()
	if text.contains("(E で採る)"):
		return [KEY_E, "シイタケ"]
	if text.begins_with("日陰: 0 で"):
		return [KEY_0, "原木を置く"]
	return []

# 日記の「今日」の行
func diary_today() -> PackedStringArray:
	var lines := PackedStringArray()
	var n: int = world.shiitake.ready_count()
	if n > 0:
		lines.append("シイタケが生えているほだ木が %d本ある" % n)
	return lines

# 日記の「明日」の行: 今日が雨なら、明日は生えやすい
func diary_tomorrow() -> PackedStringArray:
	var lines := PackedStringArray()
	if world.forest.is_raining() and world.shiitake.may_sprout_tomorrow() > 0:
		lines.append("雨の翌日なので、シイタケが生えやすい(ほだ木 %d本)" % world.shiitake.may_sprout_tomorrow())
	return lines

# 朝の知らせ(日付が変わったとき)
func morning_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if world.shiitake.last_sprouted > 0:
		lines.append("ほだ木にシイタケが生えた(%d本。E で採る)" % world.shiitake.last_sprouted)
	return lines

# 持ち物の道具の行に足す: 「種駒 2袋  原木にできる丸太 1本」
func stock_text() -> String:
	var parts := PackedStringArray()
	if world.shiitake.spawn > 0:
		parts.append("種駒 %d袋" % world.shiitake.spawn)
	if world.cabin.oak_log_count() > 0:
		parts.append("原木にできる丸太 %d本" % world.cabin.oak_log_count())
	return ("  " + "  ".join(parts)) if not parts.is_empty() else ""
