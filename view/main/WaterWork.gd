extends RefCounted

# ── 水の作業: 水やり・汲む・ポンプ・井戸と池を掘る ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.water_work)、main を通して world・HUD を使う。ルールは logic/Tools.gd・Well.gd・Pond.gd と GameWorld
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Msg = preload("res://view/main/Messages.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

# Q: 井戸か池のそばなら、エンジンポンプでまとめて水をやるか、ジョウロに汲む。
# そうでなければ、足元の区画の野菜か 2m 以内の木に、ジョウロで水をやる(1L で 1 か所)
func water() -> void:
	var f := world.forest
	var g := world.garden
	var t := world.tools
	var pos := main.player_pos()
	var source: String = world.water_source(pos)
	var pump_result := ""
	if source != "":
		pump_result = world.pump(pos)
		if pump_result == "pumped":
			var n: Array = world.last_pumped
			var place := main.words.source_name(source)
			var left := "池の水 %d%%・" % world.pond.water if source == "pond" else ""
			main._act("machine", source_spot(source, pos), "pump")
			hud.show_message("エンジンポンプで%sの水をまいた(区画 %d・木 %d に水やり。%sガソリン -%s・残り %s)" % [place, n[0], n[1], left, main.words.gas_text(t.gas_needed("pump")), main.words.gas_text(t.gas)], 5.0)
			return
		var fill: String = world.fill_can(pos)
		if fill == "filled":
			main._act("draw", source_spot(source, pos))
			var note := "。ポンプはガソリンがなくて動かない" if pump_result == "no_gas" else ""
			hud.show_message("%sの水をジョウロに汲んだ(%d/%dL)%s" % [main.words.source_name(source), t.can_water, t.can_size(), note])
			return
		if Msg.FILL_MESSAGES.has(fill) and g.crop_at(pos).is_empty() and f.nearest_index(pos, main.REACH, "") < 0:
			hud.show_message(Msg.PUMP_MESSAGES.get(pump_result, Msg.FILL_MESSAGES[fill]))
			return
	# 足元の区画の野菜を先に。今日もう水をあげていれば、近くの木を見る
	var crop: String = world.water_plot(pos)
	if crop == "watered":
		main._act("water", g.crop_at(pos).pos)
		hud.show_message("%sに水をあげた(ジョウロ 残り %d/%dL。水をやった日は1日ぶん、やらない日は半日ぶん育つ)" % [g.CROPS[g.crop_at(pos).kind].name, t.can_water, t.can_size()])
		return
	if crop == "can_empty":
		hud.show_message(can_empty_text(), 5.0)
		return
	# 足元 2m 以内の木に水をあげる
	var result: String = world.water_tree(pos, main.REACH)
	if crop != "none" and result != "watered":
		hud.show_message("もう収穫できる(E)" if crop == "ripe" else "この区画には今日もう水をあげた")
		return
	if result == "can_empty":
		hud.show_message(can_empty_text(), 5.0)
		return
	# 足元に何もない井戸か池のそば: なぜ何もしなかったかを知らせる
	if result == "none" and source != "":
		if pump_result == "nothing" or (pump_result == "no_pump" and t.can_full()):
			hud.show_message("まわりに水のいる木や区画がない(ジョウロは満杯 %dL)" % t.can_size() if t.can_full() else "まわりに水のいる木や区画がない")
			return
		if pump_result == "no_gas":
			hud.show_message("エンジンポンプのガソリンがない(市場で買える)。ジョウロは満杯(%dL)" % t.can_size())
			return
		if Msg.PUMP_MESSAGES.has(pump_result):
			hud.show_message(Msg.PUMP_MESSAGES[pump_result])
			return
	var msg: String = Msg.WATER_MESSAGES[result]
	if result == "watered":
		var i: int = f.nearest_index(pos, main.REACH, "")
		msg = msg % [f.SPECIES[f.trees[i].species].name, f.WATER_BONUS_YEARS, t.can_water, t.can_size()]
		main._act("water", f.trees[i].pos)
	hud.show_message(msg)

# ジョウロが空のときの文言(汲める場所を添える)
func can_empty_text() -> String:
	var where := "井戸か池" if world.well.is_dug() and world.pond.is_dug() else ("井戸" if world.well.is_dug() else ("池" if world.pond.is_dug() else ""))
	if world.river.exists():
		where = "川" if where == "" else where + "か川"
	if where == "":
		return "ジョウロが空(I で井戸を掘ると汲める。雨の日は畑にも木にも降る)"
	return "ジョウロが空(%sのそばで Q を押して汲む)" % where

# 水の出どころへ向く場所(人物の動き用)。川は足元の近くの川の中
func source_spot(source: String, pos: Vector2) -> Vector2:
	match source:
		"well":
			return world.well.site
		"river":
			return Vector2(pos.x, world.river.center_y(pos.x))
	return world.land.pond

# I: 井戸の場所を決める / 掘る
func well() -> void:
	var front: Vector2 = main.player_pos() + main.get_node("Player").facing() * main.HIVE_FRONT if main.get_node("Player").has_method("facing") else main.player_pos()
	var result: String = world.well_action(main.player_pos(), front)
	var msg: String = Msg.WELL_MESSAGES[result]
	if result == "placed":
		msg = msg % world.well.DIG_DAYS
	hud.show_message(msg, 5.0)
	if result == "dug" or result == "finished":
		main._act("dig", world.well.site)

# P: 池の場所を決める / 掘る
func pond() -> void:
	var result: String = world.pond_action(main.player_pos())
	hud.show_message(Msg.POND_MESSAGES[result], 5.0)
	if result == "dug" or result == "finished":
		main._act("dig", world.land.pond)
	if result == "placed" or result == "finished":
		world.save_game()
		main._check_quests(Msg.POND_MESSAGES[result])
