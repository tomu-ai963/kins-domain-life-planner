extends RefCounted

# ── 右の画面の見出しと行: 市場・台所・腰掛け・揺り椅子・訪問者・家族のうち、今開いている画面の中身を選ぶ ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.side_panel)、どの画面かは Main._panel が持つ。
# 行の中身は KitchenPanel.gd・MarketPanel.gd・VisitorTalk.gd・FamilyTalk.gd。開く・閉じるは Main
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

# 右の画面の見出し
func title() -> String:
	if main._panel == "family":
		var m: Dictionary = world.family.member(main.family_talk._family_talk.get("id", ""))
		return "%s(%s)" % [m.get("name", ""), m.get("relation", "")]
	if main._panel == "visitor":
		var v := world.visitors
		return "%s(%s)" % [v.name_of(v.who()), v.LEVEL_NAMES[v.level_of(v.who())]]
	if main._panel == "table":
		return "腰掛け(クリックか 矢印キー + Enter で選ぶ)"
	if main._panel == "chair":
		return "揺り椅子"
	if main._panel == "kitchen":
		return "%s(クリックか 矢印キー + Enter で選ぶ)" % main.kitchen_panel.POT_PLACES[world.kitchen.active]
	return "市場(クリックか 矢印キー + Enter で選ぶ)"

# 右の画面の 2 行目
func header() -> String:
	if main._panel == "family":
		return main.family_talk._family_talk.get("text", "")
	if main._panel == "visitor":
		return main.visitor_talk.visitor_text()
	if main._panel == "chair":
		return "ゆらゆら揺れながら、窓の外を眺めている"
	if main._panel == "table":
		var k := world.kitchen
		if k.eaten_today().is_empty():
			return "食べたもので調子が変わる(同じものは1日1つ、%d種類まで)" % k.MEAL_KINDS
		return "今日は %d/%d種類 食べた: %s" % [k.eaten_today().size(), k.MEAL_KINDS, main.kitchen_panel._effects_text()]
	if main._panel == "kitchen":
		return "薪: %d回分   丸太: %d本(丸太1本で%d回分)" % [world.kitchen.firewood, int(world.cabin.materials.log), world.kitchen.LOG_FIRES]
	return "所持金: %s₽" % hud._money_text(world.market.money)

# 右の画面に並べる行 [{id, text, column}]。市場は column 0 = 買う列、1 = 売る列
func rows() -> Array:
	if main._panel == "kitchen":
		return main.kitchen_panel.kitchen_rows()
	if main._panel == "table":
		return main.kitchen_panel.table_rows()
	if main._panel == "visitor":
		return main.visitor_talk.visitor_rows()
	if main._panel == "family":
		return main.family_talk.family_rows()
	if main._panel == "chair":
		return [{"id": "close", "text": "立つ(H / Esc)", "column": 0}]
	return main.market_panel.market_rows()

# 右の画面を描き直すとき、フォーカスを移す行の id(1 回だけ。なければ "")。市場で売る数を選ぶ行に変わったとき
func take_focus() -> String:
	return main.market_panel.take_focus() if main._panel == "market" else ""

# 右の画面に今出す行。市場は、今のページの品とページを送る行(ほかの画面は全部)
func visible_rows() -> Array:
	var left: int = main.kitchen_panel._cook_page if main._panel == "kitchen" or main._panel == "table" else main.market_panel._buy_page
	return rows().filter(func(r): return not r.has("page") or r.page == (left if r.column == 0 else main.market_panel._sell_page))
