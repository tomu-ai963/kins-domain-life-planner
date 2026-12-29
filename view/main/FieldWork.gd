extends RefCounted

# ── 畑の作業: まく・収穫(果樹も)・草取り・区画・石臼で挽く ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.field_work)、main を通して world・HUD を使う。ルールは logic/Garden.gd・Land.gd・Mill.gd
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

# SPACE(区画の上): 選んでいる野菜をまく。育った苗があれば苗を植える
func sow(pos: Vector2) -> void:
	var g := world.garden
	var crop: Dictionary = g.CROPS[main.selected_crop]
	var planted_by: Dictionary = world.plant_crop(pos, main.selected_crop)  # 育った苗があれば、種より先に苗を使う
	var from_seedling: bool = planted_by.from_seedling
	match planted_by.result:
		"sown":
			main._act("plant", world.land.plot_center(pos))
			var verb := "の苗を植えた" if from_seedling else "をまいた"
			var planted: Dictionary = g.crop_at(pos)
			if g.misses_frost(planted):
				# まくのは止めない。間に合わないことだけ知らせる
				hud.show_message("%s%s。ただ、霜(%s)まであと%d日で、育ちきる(%d日)前に枯れてしまう" % [crop.name, verb, g.frost_date_text(), g.days_to_frost(), g.days_left(planted)], 7.0)
			elif g.CROPS[main.selected_crop].get("paddy", false):
				var text := "%sを田植えした(田んぼに水を張った)。毎日水をやれば%d日で収穫できる。水を切らすとほとんど育たない" % [crop.seed_name, g.days_left(planted)]
				hud.show_message(text + main.family_talk._family_rice(world.land.plot_center(pos)), 6.0)
			else:
				hud.show_message("%s%s(毎日水をやれば%d日で収穫できる)" % [crop.name, verb, g.days_left(planted)], 5.0)
		"needs_seedling":
			hud.show_message("%sは苗から育てる(完成した小屋で H を押して鉢にまく)" % crop.name, 5.0)
		"needs_paddy":
			hud.show_message("田んぼは、川か池から水が引ける区画にだけ作れる(川か、掘った池から %dm 以内)" % int(world.river.PADDY_REACH), 6.0)
		"occupied":
			hud.show_message("この区画にはもう%sが育っている" % g.CROPS[g.crop_at(pos).kind].name)
		"not_season":
			hud.show_message("%sをまけるのは%s(今は%s)" % [crop.name, main.words.crop_seasons(main.selected_crop), Msg.SEASON_NAMES[world.forest.season]])
		"no_seed":
			hud.show_message("%sがない(市場で買える)" % crop.seed_name)

# E: 足元の区画の野菜 → 雑草 → ほだ木のシイタケ → 近くの果樹 → わら → 堆肥 の順に見る
func harvest() -> void:
	var g := world.garden
	var pos := main.player_pos()
	# 足元の区画の野菜を先に。収穫できなければ、近くのリンゴを見る
	var c: Dictionary = g.crop_at(pos)
	var crop: String = g.harvest_at(pos)
	if crop == "harvested":
		var kind: String = c.kind
		main._act("pick", c.pos, kind)
		var spoiled := "傷んでいて半分だけ。" if g.last_harvest_spoiled else ""
		if g.last_weed_loss > 0:
			spoiled += "雑草で -%d%%。" % g.last_weed_loss
		if g.last_bitten:
			spoiled += "かじられていた。"
		if g.last_straw > 0:
			spoiled += "わら +%d束。" % g.last_straw
		if g.last_compost_extra > 0:
			spoiled += "堆肥で +%dkg。" % g.last_compost_extra
		if g.last_meal_extra > 0:
			spoiled += "漬物で +%dkg。" % g.last_meal_extra
		var text := "%sを%dkg収穫した(%s市場で1kg %d₽で売れる)" % [g.CROPS[kind].name, g.last_harvest_kg, spoiled, world.market.SELL_PRICES[kind]]
		hud.show_message(text + main.family_talk._family_harvest(c.pos, pos))
		return
	if crop == "preview":
		hud.show_message(Msg.HARVEST_MESSAGES.preview)
		return
	# 育っている区画に雑草が生えていれば抜く
	if crop == "growing" and g.weed_at(pos) == "weeded":
		main._act("pull", c.pos)
		var lost := "。ここまでで収量 -%d%%" % roundi(g.weed_loss(c) * 100.0) if g.weed_loss(c) > 0.0 else ""
		var tip := "" if g.straw > 0 else "。わらを敷くと生えない(穀物の収穫か市場で)"
		var grass := "。抜いた草 %dかご(%s)" % [g.grass, "堆肥場で - を押すと積める" if world.compost.is_placed() else "- で丸太 %d本の堆肥場を作ると、堆肥にできる" % world.compost.LOG_COST]
		hud.show_message("%sの区画の雑草を抜いた%s。%d日たつとまた生える%s%s" % [g.CROPS[c.kind].name, lost, g.WEED_FREE_DAYS, tip, grass], 5.0)
		return
	# そばのほだ木のシイタケ(2026-11-26。区画の上は野菜が先)
	if c.is_empty() and main.shiitake_work.try_harvest(pos):
		return
	# 足元 2m 以内の果樹を収穫する
	var result: String = world.forest.harvest_nearest(pos, main.REACH)
	if crop == "growing" and result != "harvested":
		# 果樹がなければ、わらを敷く
		if g.mulch_at(pos) == "mulched":
			main._act("plant", c.pos)
			hud.show_message("%sの区画にわらを敷いた(残り %d束)。収穫まで雑草が生えない" % [g.CROPS[c.kind].name, g.straw])
			return
		# わらの次は堆肥(2026-12-03)
		if g.compost_at(pos) == "composted":
			main._act("plant", c.pos)
			hud.show_message("%sの区画に堆肥を入れた(残り %dかご)。収穫が %d%% 増える" % [g.CROPS[c.kind].name, g.compost, roundi((g.COMPOST_YIELD - 1.0) * 100.0)])
			return
		hud.show_message("%sはまだ育っている(あと%d日)" % [g.CROPS[c.kind].name, g.days_left(c)])
		return
	if result == "harvested":
		main._act("pick_high", world.forest.trees[world.forest.nearest_fruit_index(pos, main.REACH)].pos, world.forest.last_harvest_item)
	if result == "done":
		hud.show_message(Msg.HARVEST_MESSAGES.done % world.forest.last_harvest_wait)
		return
	hud.show_message(Msg.HARVEST_MESSAGES[result] if Msg.HARVEST_MESSAGES.has(result) else _fruit_message(result))

# 果樹の収穫の文言(結果が harvested / not_season / young のとき)
func _fruit_message(result: String) -> String:
	var f := world.forest
	var item: String = f.last_harvest_item
	var fruit: Dictionary = f.FRUITS[item]
	var fruit_name: String = f.SPECIES[item].name
	match result:
		"harvested":
			var extra: String = "剪定で +%d%s。" % [f.last_harvest_extra, fruit.unit] if f.last_harvest_extra > 0 else ""
			if f.last_meal_extra > 0:
				extra += "漬物で +%d%s。" % [f.last_meal_extra, fruit.unit]
			return "%sを%d%s収穫した(%s市場で1%s %d₽で売れる)" % [fruit_name, f.last_harvest_count, fruit.unit, extra, fruit.unit, world.market.SELL_PRICES[item]]
		"not_season":
			var seasons := PackedStringArray()
			for s in fruit.seasons:
				seasons.append(Msg.SEASON_NAMES[s])
			return "%sが実るのは%s" % [fruit_name, "・".join(seasons)]
	return "%sはまだ実らない(樹齢%d年から)" % [fruit_name, int(fruit.age)]

# F: 足元に菜園の区画を作る / 草地に戻す
func toggle_plot() -> void:
	var result: String = world.toggle_plot(main.player_pos())
	var msg: String = Msg.PLOT_MESSAGES[result]
	if result == "placed":
		msg = msg % world.land.plots.size()
	elif result == "limit":
		msg = msg % world.garden.NEW_PLOTS_PER_DAY
	hud.show_message(msg)
	if result == "placed" or result == "removed":
		main._act("dig", world.land.plot_center(main.player_pos()))
	_after_land_change(result)

func _after_land_change(result: String) -> void:
	if result == "placed" or result == "removed":
		world.save_game()
		main._check_quests()

# O: 石臼を置く / 挽く。選んでいる野菜が穀物なら、それを先に挽く
func mill() -> void:
	var m := world.mill
	var front: Vector2 = main.player_pos() + main.get_node("Player").facing() * main.HIVE_FRONT if main.get_node("Player").has_method("facing") else main.player_pos()
	var result: String = world.mill_action(main.player_pos(), front, main.selected_crop)
	match result:
		"ground":
			var g: String = m.last_ground.keys()[0]
			main._act("grind", m.site)
			var helper: String = main.get_node("Family").mill_helper() if main.has_node("Family") else ""
			var together := ""
			if helper != "":
				main.get_node("Family").play_action(helper, "grind", m.site)
				together = "。%sと 2 人で回している" % world.family.member(helper).name
			hud.show_message("%sを%dkg挽いた(%s %dkg。手で今日あと%dkg%s)" % [world.garden.CROPS[g].name, int(m.last_ground[g]), m.FLOURS[g].name, int(m.flour[g]), m.hand_left(), together])
		"engine":
			var parts := PackedStringArray()
			for g in m.last_ground:
				parts.append("%s %dkg" % [m.FLOURS[g].name, int(m.last_ground[g])])
			main._act("machine", m.site, "mill")
			hud.show_message("製粉機で挽いた(%s。ガソリン -%s・残り %s)" % ["・".join(parts), main.words.gas_text(world.tools.gas_needed("mill")), main.words.gas_text(world.tools.gas)], 5.0)
		"placed":
			main._act("build", m.site)
			hud.show_message(Msg.MILL_MESSAGES.placed, 5.0)
		"tired":
			hud.show_message(Msg.MILL_MESSAGES.tired % m.hand_limit(), 5.0)
		_:
			hud.show_message(Msg.MILL_MESSAGES[result], 5.0)
