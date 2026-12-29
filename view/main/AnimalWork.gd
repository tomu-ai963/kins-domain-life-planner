extends RefCounted

# ── 生き物の作業: 蜂の巣箱とはちみつ(J)・鳥の餌台とムクドリの巣箱(L) ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.animal_work)、main を通して world・HUD を使う。
# ルールは logic/Bees.gd・Feeders.gd・NestBoxes.gd。仲良くなったときの良いことは FriendsWork.gd
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const FriendsWork = preload("res://view/main/FriendsWork.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

# J: 足元に巣箱を作る / くり抜く / はちみつを採る
func bee() -> void:
	var b := world.bees
	var pos := main.player_pos()
	var front = pos + main.get_node("Player").facing() * main.HIVE_FRONT if main.get_node("Player").has_method("facing") else null
	var result: String = b.act(pos, front)
	var near: Dictionary = b.hive_near(pos)
	match result:
		"placed":
			main._act("build", near.pos)
			hud.show_message("丸太を立てて巣箱にすることにした(丸太 -%d本)。J で1日1回くり抜く(%d日)" % [b.LOG_COST, b.HOLLOW_DAYS], 6.0)
		"hollowed":
			main._act("build", near.pos)
			hud.show_message("丸太をくり抜いた(%d/%d日)。続きは明日" % [near.days_done, b.HOLLOW_DAYS])
		"finished":
			main._act("build", near.pos)
			hud.show_message("巣箱ができた。春と夏は自然に蜂が入るのを待てる。養蜂家の%sに分けてもらうこともできる" % world.visitors.name_of("fyodor"), 8.0)
		"done_today":
			hud.show_message("今日はもうくり抜いた(1日1回)")
		"no_wood":
			hud.show_message("自分の木を伐った丸太が%d本いる(今 %d本)。市場の丸太は使えない" % [b.LOG_COST, world.cabin.own_log_count()], 5.0)
		"too_many":
			hud.show_message("巣箱は%dつまで" % b.MAX_HIVES)
		"blocked":
			hud.show_message("ここには置けない(区画・小屋・池・木のそばや、土地の端は空ける)", 5.0)
		"empty":
			hud.show_message("この巣箱にはまだ蜂がいない")
		"not_yet":
			hud.show_message("まだ採れるほどたまっていない")
		"harvested":
			main._act("pick", near.pos, "honey")
			hud.show_message("はちみつを%dkg採った(市場で1kg %d₽で売れる)" % [b.last_harvest, world.market.SELL_PRICES.honey], 5.0)

# L: 足元に餌台を立てる / 白樺の種を置く
func feeder() -> void:
	var fd := world.feeders
	var pos := main.player_pos()
	# 餌台のそばでなく、育った木のそばなら、ムクドリの巣箱の作業
	if fd.feeder_near(pos).is_empty() and world.nest_boxes.is_near(pos):
		_nest_box(pos)
		return
	var front = pos + main.get_node("Player").facing() * main.HIVE_FRONT if main.get_node("Player").has_method("facing") else null
	var p := world.pests
	match world.feeder_action(pos, front, main.selected_crop):
		"placed":
			main._act("build", fd.last_fed.pos)
			hud.show_message(main.words.local_text("鳥の餌台を立てた(丸太 -%d本)。L で白樺の種を%d粒置くと鳥が来る(秋と冬)。畑の野菜を置くと、生き物と仲良くなれる" % [fd.LOG_COST, fd.FEED_SEEDS]), 6.0)
		"fed":
			main._act("feed", fd.last_fed.pos)
			hud.show_message(main.words.local_text("餌台に白樺の種を置いた(-%d粒)。少し離れて待つと鳥が来る(餌は翌日まで残る)" % fd.FEED_SEEDS) + _friend_gain_text(), 6.0)
		"offered":
			main._act("feed", fd.last_fed.pos)
			hud.show_message("餌台の根元に%sを%dkg置いた。夜のあいだに生き物が食べに来る" % [world.garden.CROPS[fd.last_offered].name, fd.OFFER_KG] + _friend_gain_text(), 6.0)
		"full":
			hud.show_message("今日はもうこの餌台に餌を置いた(仲良し度 %d/%d)" % [p.friendship, p.FRIEND_MAX])
		"not_season":
			hud.show_message("置く野菜がない(鳥の餌の種を置くのは秋と冬。春と夏は、収穫した野菜を%dkg置ける)" % fd.OFFER_KG, 5.0)
		"no_seed":
			hud.show_message(main.words.local_text("白樺の種が%d粒いる(今 %d粒。白樺の根元に落ちるのを拾うか、市場で買える)。収穫した野菜があれば、それを置ける" % [fd.FEED_SEEDS, int(world.forest.seeds[fd.feed_species()])]), 5.0)
		"no_wood":
			hud.show_message("丸太が%d本いる(市場で買うか、育った木を Z で伐る)" % fd.LOG_COST)
		"too_many":
			hud.show_message("餌台は%dつまで(種を置くときは、餌台のそばで L)" % fd.MAX_FEEDERS, 5.0)
		"blocked":
			hud.show_message("ここには立てられない(区画・小屋・池・木・巣箱のそばや、土地の端は空ける)", 5.0)

# 餌を置いて上がった仲良し度の文言。例: 「。仲良し度 +5(45/100)」
func _friend_gain_text() -> String:
	var p := world.pests
	if p.last_gain <= 0:
		return "(仲良し度 %d/%d)" % [p.friendship, p.FRIEND_MAX]
	var safe := "。仲良し: " + FriendsWork.tame_note() if p.is_safe() else ""
	return "。仲良し度 +%d(%d/%d)%s" % [p.last_gain, p.friendship, p.FRIEND_MAX, safe]

# L(育った木のそば): ムクドリの巣箱を作る / 続きを作る
func _nest_box(pos: Vector2) -> void:
	var nb := world.nest_boxes
	var result: String = nb.act(pos)
	var b: Dictionary = nb.last_box
	match result:
		"started":
			main._act("build", b.pos)
			hud.show_message("丸太でムクドリの巣箱を作りはじめた(丸太 -%d本・1/%d日)。続きは明日。春になると、ムクドリが渡ってくる" % [nb.LOG_COST, nb.WORK_DAYS], 7.0)
		"worked":
			main._act("build", b.pos)
			hud.show_message("巣箱を作った(%d/%d日)。続きは明日" % [b.days_done, nb.WORK_DAYS])
		"finished":
			main._act("build", b.pos)
			var soon := "もうすぐムクドリのつがいが来る" if world.forest.season in nb.SEASONS else "春になると、ムクドリのつがいが来る"
			hud.show_message("ムクドリの巣箱を木に掛けた。%s" % soon, 7.0)
		"done":
			_inspect_nest_box(pos)
		"done_today":
			hud.show_message("今日はもう作った(1日1回)")
		"too_many":
			hud.show_message("ムクドリの巣箱は%dつまで" % nb.MAX_BOXES)
		"no_wood":
			hud.show_message("丸太が%d本いる(市場で買うか、育った木を Z で伐る)" % nb.LOG_COST)

# L(掛け終えた巣箱のそば): 夜なら、昼のあいだに来ていたムクドリの跡を調べる(2026-11-26。Hermes のレビューの案 2)
# 見つけても図鑑には入れない(図鑑は直接見たときだけ)。日記の「今日」に 1 行残る
func _inspect_nest_box(pos: Vector2) -> void:
	var nb := world.nest_boxes
	var result: String = nb.inspect(pos, starling_time(), world.wildlife.lives_here("starling"))
	var b: Dictionary = nb.last_box
	match result:
		"found":
			hud.show_message("巣箱の下を調べた。%sが落ちていた。昼のあいだに、ムクドリのつがいが出入りしていたらしい(日記に残した)" % b.trace, 7.0)
		"found_today":
			hud.show_message("この巣箱は今夜もう調べた(%s)" % b.trace)
		"dawn":
			hud.show_message("まだ夜明け前。ムクドリは明るくなると巣箱に出入りする")
		"new":
			hud.show_message("掛けたばかりの巣箱には、まだ跡がない(ムクドリは明日の昼に来る)")
		"preview":
			hud.show_message("プレビュー中は巣箱を調べられない")
		"day":
			hud.show_message("ムクドリのつがいが巣箱に出入りしている")
		_:
			hud.show_message("この木にはもう巣箱が掛かっている(ムクドリが来るのは春と夏)")

# ムクドリの巣箱を調べるときの時間帯: day / dawn(夜明け前) / night(昼が過ぎて暗い) / preview(N・T・G のプレビュー中)
func starling_time() -> String:
	var wl := world.wildlife
	if wl.clock.is_preview() or world.forest.time_offset_years > 0.0:
		return "preview"
	if wl.is_daytime():
		return "day"
	return "night" if wl.is_afternoon() else "dawn"
