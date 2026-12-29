extends RefCounted

# ── 木の作業: 植える(SPACE)・果樹の剪定(X)・伐る(Z) ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.tree_work)、main を通して world・HUD を使う。
# Z は野菜を抜く・小屋や井戸や池の場所を取り消すのも兼ねる。ルールは logic/Forest.gd・Cabin.gd・Tools.gd と GameWorld
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Msg = preload("res://view/main/Messages.gd")

const FELL_CONFIRM_SECONDS := 4.0  # 根付いた木は、この時間内にもう一度 Z を押すと伐れる
const TREE_FALL_SOUND_DELAY := 0.45  # 斧を振ってから、木が倒れる音を出すまで(秒)。木が倒れきる時に「どさっ」が合う

var main: MainScript
var _fell_pending := {}      # Z を 1 回押して確認中の木(Forest.trees の要素)
var _fell_deadline := 0.0    # いつまでにもう一度押せば伐れるか(秒)
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

# SPACE: 足元に、選んでいる種か苗木を植える(菜園の区画の上では野菜をまく)
func plant(pos: Vector2) -> void:
	if hud.is_shop_open() or hud.is_diary_open() or hud.is_picker_open():
		return
	var problem: String = world.tree_spot_problem(pos)
	if problem == "outside":
		hud.show_message(Msg.TREE_SPOT_MESSAGES.outside)
		return
	# 菜園の区画の上では、木ではなく野菜をまく
	if world.land.plot_at(pos) != null:
		main.field_work.sow(pos)
		return
	if problem != "":
		hud.show_message(Msg.TREE_SPOT_MESSAGES[problem])
		return
	if main.selected_form == "seed" and main.selected_species in world.forest.SAPLING_ONLY:
		hud.show_message("%sは苗木から育てる(V で苗木に切り替える。市場で買える)" % world.forest.SPECIES[main.selected_species].name, 5.0)
		return
	match world.forest.plant_problem(main.selected_species, main.selected_form):
		"not_here":
			hud.show_message("%sは%sでは育たない(1・2・3 で、この土地で育つ木を選べる)" % [world.forest.SPECIES[main.selected_species].name, world.region.pref_name()], 5.0)
			return
		"frozen":
			hud.show_message("冬は地面が凍っていて植えられない(白樺の種だけは雪の上にまける)", 5.0)
			return
	if not world.forest.add_tree(pos, main.selected_species, main.selected_form):
		hud.show_message("%sの%sがない(市場で買える)" % [world.forest.SPECIES[main.selected_species].name, Msg.FORM_NAMES[main.selected_form]])
		return
	main._act("plant", pos)
	if main.selected_form == "seed":
		hud.show_message("種をまいた。芽が出るかは明日分かる")
	main._check_quests()

# X: 足元の果樹を剪定する
func prune() -> void:
	var f := world.forest
	var pos := main.player_pos()
	var result: String = world.prune(pos, main.REACH)
	var fruit_name: String = f.SPECIES[f.last_prune_item].name if f.last_prune_item != "" else ""
	match result:
		"pruned":
			main._act("prune", f.trees[f.nearest_fruit_index(pos, main.REACH)].pos)
			hud.show_message("%sを剪定した。次の収穫が増える。切った枝は薪にした(薪 +%d回分)" % [fruit_name, world.PRUNE_FIRES], 6.0)
		"none":
			hud.show_message("近くに果樹がない(剪定できるのはリンゴ・サクランボ・スモモ・ナシ)")
		"preview":
			hud.show_message("未来のプレビュー中は剪定できない")
		"not_season":
			hud.show_message("剪定は、葉の落ちた冬にする")
		"young":
			hud.show_message("%sはまだ若いので、切らなくてよい(実りはじめてから)" % fruit_name)
		"done":
			hud.show_message("%sはこの冬もう剪定した" % fruit_name)

# 足元の野菜を抜く。なければ 2m 以内の木を伐る(育った木は丸太になる。種は戻らない。
# 達成済みのクエストは戻らない)。木もなければ、作業を始める前の小屋・池の場所を取り消す
func remove() -> void:
	var g := world.garden
	var pos := main.player_pos()
	var c: Dictionary = g.crop_at(pos)
	if g.remove_at(pos):
		main._act("pull", c.pos)
		hud.show_message("%sを抜いた(種は戻らない)" % g.CROPS[c.kind].name)
		return
	if _needs_fell_confirm(pos):
		return
	# 消える前に、倒れる形を作る(幹のある木だけ。苗木や種は抜く動き)
	var nearest: int = world.forest.nearest_index(pos, main.REACH, "")
	var felled: Dictionary = world.forest.trees[nearest] if nearest >= 0 else {}
	if world.axe_tired_for(pos, main.REACH):
		var saw := "(チェーンソーはガソリンがなくて動かない)" if world.tools.has("chainsaw") else "(チェーンソーなら何本でも伐れる。市場で買える)"
		hud.show_message("今日はもう斧で%d本伐って、腕が上がらない。続きは明日%s" % [world.tools.AXE_PER_DAY, saw], 5.0)
		return
	var falls: bool = not felled.is_empty() and main.get_node("Trees").has_method("start_fall") and main.get_node("Trees").start_fall(felled, pos)
	var had_box: bool = not felled.is_empty() and not world.nest_boxes.box_on(felled.pos).is_empty()
	var oak: bool = not felled.is_empty() and str(felled.species) in world.cabin.OAK_SPECIES
	var logs: int = world.fell(pos, main.REACH)
	world.nest_boxes.drop_missing()  # 伐った木に掛けていた巣箱もなくなる
	var sawed: bool = world.tools.last_machine == "chainsaw"
	if not felled.is_empty():
		main._act(("saw" if sawed else "chop") if falls else "pull", felled.pos)
	if falls and main.get_node("Audio").has_method("play_after"):
		main.get_node("Audio").play_after("tree_fall", TREE_FALL_SOUND_DELAY)
	if logs > 0:
		var hodagi := "。コナラ・クヌギの丸太は、0 で林の日陰に置くとシイタケの原木になる(種駒は市場)" if oak else ""
		hud.show_message("木を伐った(丸太 +%d本・%s)%s%s" % [logs, cutter_text(), "。掛けていたムクドリの巣箱も外れた" if had_box else "", hodagi], 6.0 if oak else 3.0)
	elif logs == 0:
		hud.show_message("木を抜いた(細くて丸太にはならない)")
	elif world.cabin.cancel(pos):
		hud.show_message("小屋の場所を取り消した")
	elif world.well.cancel(pos):
		hud.show_message("井戸の場所を取り消した")
	elif world.pond.cancel(pos):
		hud.show_message("池の場所を取り消した")

# 根付いた木を間違えて伐らないように、1 回目は確認の文言だけ出す。確認を出したら true
func _needs_fell_confirm(pos: Vector2) -> bool:
	var f := world.forest
	var i: int = f.nearest_index(pos, main.REACH, "")
	if i < 0 or not f.is_established(f.trees[i]):
		return false
	var tree: Dictionary = f.trees[i]
	var now: float = Time.get_ticks_msec() / 1000.0
	if is_same(tree, _fell_pending) and now <= _fell_deadline:
		_fell_pending = {}
		return false
	_fell_pending = tree
	_fell_deadline = now + FELL_CONFIRM_SECONDS
	var logs: int = f.wood_yield(tree)
	var wood := "丸太%d本" % logs if logs > 0 else "細くて丸太にはならない"
	hud.show_message("もう一度 Z で伐る: %s%s 樹齢%d年(%s)" % [main.tree_memorials.fell_prefix(tree), f.SPECIES[tree.species].name, int(f.real_age_years(tree)), wood], FELL_CONFIRM_SECONDS)
	return true

# 直前に伐った道具の文言
func cutter_text() -> String:
	var t := world.tools
	if t.last_machine == "chainsaw":
		return "チェーンソー。ガソリン -%s・残り %s" % [main.words.gas_text(t.gas_needed("chainsaw")), main.words.gas_text(t.gas)]
	return "斧。今日あと%d本" % t.axe_left()
