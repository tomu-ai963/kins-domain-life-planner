extends RefCounted

# ── 小屋の作業(H): 建てる・薪割り・窓辺の苗づくり・増築 ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.cabin_work)、main を通して world・HUD を使う。
# ルールは logic/Cabin.gd・Seedlings.gd・Kitchen.gd。台所・テーブル・ベッドの画面は KitchenPanel.gd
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

# H: まだ場所がなければ足元に決める。決まっていれば今日の作業をする。
# 完成していれば、ストーブの前なら台所、ベッドのそばなら日記、ほかは苗づくり
func act() -> void:
	var c := world.cabin
	var pos := main.player_pos()
	if world.family.is_at_bedroll(pos):  # テントの中の自分の寝袋(小屋ができるまで)
		main.kitchen_panel._sleep()
		return
	if c.site == null:
		var taken: String = world.cabin_spot_problem(pos)
		if taken != "":
			hud.show_message("%sにかかる場所には建てられない" % Msg.TAKEN_NAMES[taken])
			return
		hud.show_message(Msg.CABIN_PLACE_MESSAGES[c.place(pos)], 5.0)
		return
	if c.is_complete():
		if c.is_at_chop_block(pos):
			_split_wood()
		elif c.is_at_stool(pos):
			main.kitchen_panel._open_table()
		elif c.is_at_kamado(pos):
			main.kitchen_panel._open_kitchen(1)
		elif c.is_at_stove(pos):
			main.kitchen_panel._open_kitchen(0)
		elif c.is_at_chair(pos):
			main.kitchen_panel._sit_chair()
		elif c.is_at_bed(pos):
			main.kitchen_panel._sleep()
		elif c.is_at_ext_site(pos):
			_extension_work(pos)
		else:
			_seedling_action(pos)
		return
	var s: Dictionary = c.current_stage()
	var result: String = c.work(pos)
	if result in ["worked", "stage_done", "finished"]:
		main._act("build", c.site)
	match result:
		"worked":
			hud.show_message("%sの作業をした(丸太 -%d本)。続きは明日" % [Msg.CABIN_STAGE_NAMES[s.id], s.logs_per_day], 5.0)
		"stage_done":
			hud.show_message("%sができた(丸太 -%d本)。明日から%s" % [Msg.CABIN_STAGE_NAMES[s.id], s.logs_per_day, Msg.CABIN_STAGE_NAMES[c.current_stage().id]], 5.0)
		"finished":
			hud.show_message("小屋が建った。南のドアから入れる。窓辺で苗づくり(トマト か きゅうり [6] を選んで H)、ストーブで料理、ベッドで日記", 8.0)
		"far":
			hud.show_message("小屋の場所まで行って作業する(%.0fm以内)" % c.REACH)
		"inside":
			hud.show_message("建てる場所の外に出て作業する")
		"done_today":
			hud.show_message("今日の作業はもう済んだ(1日1回)")
		"no_wood":
			hud.show_message("丸太が足りない(%d本 必要。市場で買うか、育った木を Z で伐る)" % s.logs_per_day, 5.0)

# 薪割り台で H: 1 回割る
func _split_wood() -> void:
	var k := world.kitchen
	var before: int = k.firewood
	match world.split_wood():
		"split":
			if world.tools.last_machine == "splitter":
				main._act("machine", world.cabin.chop_pos(), "splitter")
				hud.show_message("薪割り機で割った(薪 +%d回分で %d回分。ガソリン -%s・残り %s)" % [k.firewood - before, k.firewood, main.words.gas_text(world.tools.gas_needed("splitter")), main.words.gas_text(world.tools.gas)], 5.0)
				return
			main._act("chop", world.cabin.chop_pos())
			var warm := "。体が温まって、いつもの倍割れる" if k.has_effect("warm") else ""
			var no_gas := "。薪割り機はガソリンがなくて動かない" if world.tools.has("splitter") else ""
			hud.show_message("薪を割った(薪 %d回分)%s%s" % [k.firewood, warm, no_gas])
		"no_log":
			hud.show_message("割る丸太がない(市場で買うか、育った木を Z で伐る)", 5.0)
		"full":
			hud.show_message("薪はもう十分ある(%d回分)" % k.firewood)

# 完成した小屋で H: 育った苗を受け取る → 世話をする → 種をまく
func _seedling_action(pos: Vector2) -> void:
	var sl := world.seedlings
	var crop: Dictionary = world.garden.CROPS[main.selected_crop]
	var sill: Vector2 = world.cabin.site + Vector2(world.cabin.WIDTH * 0.5 - 0.3, 0.2)  # 東の窓辺の鉢
	match sl.act(pos, main.selected_crop):
		"collected":
			main._act("pick", sill, "tomato")
			hud.show_message("苗が%d鉢育った(春に畑へ植えるか、市場で売れる)" % sl.last_count, 5.0)
		"tended":
			main._act("water", sill)
			hud.show_message("苗の世話をした(%d鉢)" % sl.last_count)
		"sown":
			main._act("plant", sill)
			hud.show_message("%sの種を鉢にまいた(%d/%d鉢。毎日世話をすれば%d日で苗になる)" % [crop.name, sl.pots.size(), sl.max_pots(), sl.GROW_DAYS], 5.0)
		"far":
			hud.show_message("小屋まで行って作業する(%.0fm以内)" % world.cabin.REACH)
		"not_seedling":
			hud.show_message("苗にできるのはトマト と きゅうり [6]")
		"full":
			hud.show_message("窓辺はいっぱい(%d鉢)。今日の世話は済んだ" % sl.max_pots())
		"no_seed":
			hud.show_message("%sがない(市場で買える)" % crop.seed_name)

# 西の外で H: 増築の作業をする
func _extension_work(pos: Vector2) -> void:
	var c := world.cabin
	var s: Dictionary = c.ext_current_stage()
	var result: String = c.work_extension(pos)
	if result in ["worked", "stage_done", "finished"]:
		main._act("build", c.ext_rect().get_center())
	match result:
		"worked":
			hud.show_message("増築の%sの作業をした(丸太 -%d本)。続きは明日" % [Msg.CABIN_STAGE_NAMES[s.id], s.logs_per_day], 5.0)
		"stage_done":
			hud.show_message("増築の%sができた(丸太 -%d本)。明日から%s" % [Msg.CABIN_STAGE_NAMES[s.id], s.logs_per_day, Msg.CABIN_STAGE_NAMES[c.ext_current_stage().id]], 5.0)
		"finished":
			hud.show_message("増築ができた。小屋の中から西の部屋に入れる。かまどで2つ目の鍋が使え、西の窓辺にも鉢を置ける(%d鉢まで)。家具は市場で買える" % world.seedlings.max_pots(), 9.0)
		"inside":
			hud.show_message("建てる場所の外に出て作業する")
		"done_today":
			hud.show_message("今日の増築の作業はもう済んだ(1日1回)")
		"no_wood":
			hud.show_message("丸太が足りない(%d本 必要。市場で買うか、育った木を Z で伐る)" % s.logs_per_day, 5.0)

# 増築にかかる日数の合計(市場で頼んだときの知らせに出す)
func ext_total_days() -> int:
	var n := 0
	for s in world.cabin.EXT_STAGES:
		n += int(s.days)
	return n
