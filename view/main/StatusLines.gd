extends RefCounted

# ── 左上と持ち物に出す行と、体のそばの札: 小屋・池・畑・道具などの今の様子を 1 行の文言にする ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.status_lines)、main を通して world・選んでいる物を読む。
# 文言を返すだけで、ゲームの状態は変えない
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Msg = preload("res://view/main/Messages.gd")
const FriendsWork = preload("res://view/main/FriendsWork.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world

func _init(m: MainScript) -> void:
	main = m

# ── 左上の行 ─────────────────────────────────────────────
# HUD に出す、話せる人の 1 行: 訪問者と話せる距離ならその人、家族のそばなら家族、遠くに訪問者が来ていればその案内
func people_line() -> String:
	var visitor := main.visitor_talk.visitor_line()
	if visitor.ends_with("(C で話す)"):
		return visitor
	var fam := main.family_talk.family_near()
	if fam != "":
		var m: Dictionary = world.family.member(fam)
		return "%s(%s)(C で話す)" % [m.name, m.relation]
	return visitor

# HUD に出す、果樹のそばの 1 行(冬だけ)。そばにいなければ ""
func prune_line() -> String:
	var f := world.forest
	if f.season != "winter" or f.time_offset_years > 0.0:
		return ""
	var i: int = f.nearest_fruit_index(main.player_pos(), main.REACH)
	if i < 0:
		return ""
	var tree: Dictionary = f.trees[i]
	var fruit_name: String = f.SPECIES[tree.species].name
	if f.is_pruned(tree):
		return "%s: この冬は剪定した(次の収穫が増える)" % fruit_name
	if f.real_age_years(tree) < float(f.FRUITS[tree.species].age) or not f.is_established(tree):
		return ""
	return "%s: X で剪定できる" % fruit_name

# HUD に出す、今のヒント。なければ ""
func hint_text() -> String:
	var id: String = world.guide.current
	if id == "":
		return ""
	if id == "winter" and not world.forest.snowy_winter():
		return Msg.MILD_WINTER_TEXT if world.region.has_frost() else Msg.WARM_WINTER_TEXT
	return main.words.local_text(Msg.GUIDE_TEXTS[id])

# HUD に出す、小屋の 1 行
func cabin_line() -> String:
	var c := world.cabin
	if c.site == null:
		return "小屋: H で足元に場所を決める(丸太%d本・%d日)" % [c.total_logs(), c.total_days()]
	if c.ext_building():
		var es: Dictionary = c.ext_current_stage()
		var ext_today := "今日の作業は済んだ" if c.ext_last_worked == world.forest.today() else "西の外から H・丸太%d本" % es.logs_per_day
		return "小屋の増築: %s %d/%d日(%s)" % [Msg.CABIN_STAGE_NAMES[es.id], c.ext_days_done, es.days, ext_today]
	if c.is_complete():
		var sl := world.seedlings
		if sl.pots.is_empty():
			return "小屋: 完成(H で苗づくり)"
		var left: int = sl.days_left()
		var todo := "H で受け取る" if left == 0 else ("H で世話" if sl.needs_care() else "世話は済んだ")
		return "小屋: 苗 %d/%d鉢 あと%d日(%s)" % [sl.pots.size(), sl.max_pots(), left, todo]
	var s: Dictionary = c.current_stage()
	var today := "今日の作業は済んだ" if c.worked_today() else "H で作業・丸太%d本" % s.logs_per_day
	return "小屋: %s %d/%d日(%s)" % [Msg.CABIN_STAGE_NAMES[s.id], c.days_done, s.days, today]

# HUD に出すクエストの 1 行
func quest_line() -> String:
	var q := world.quests
	if q.is_complete():
		return "愛の空間: 図鑑 %d/%d・木の節目 %d/%d%s" % [q.guide_seen().size(), q.guide_ids().size(), q.milestones.size(), q.milestone_total(), _next_goal_text()]
	# まだのうち、いちばん前のものを詳しく。ほかは名前だけ
	var id: String = q.current_id()
	var t: Dictionary = main.words.quest_text(id)
	var p: Array = q.progress(id)
	var count := ""
	if t.unit != "":
		count = " %d/%d%s" % [p[0], p[1], t.unit]
	var others := PackedStringArray()
	for other in q.remaining():
		if other != id:
			others.append(main.words.quest_text(other).short)
	var rest := "・ほかに %s" % "・".join(others) if not others.is_empty() else ""
	return "クエスト %d/%d 済: %s%s(%s)%s" % [q.done.size(), q.QUESTS.size(), t.name, count, t.hint, rest]

# 完成のあとの次の目標: まだ見ていない生き物 1 つと、次の木の節目
func _next_goal_text() -> String:
	var q := world.quests
	var missing: Array = q.guide_missing()
	if not missing.is_empty():
		return "(次: %s・%s)" % [main.words._creature_name(missing[0]), main.words.local_text(Msg.GUIDE_HINTS[missing[0]])]
	var m: Dictionary = q.next_milestone()
	if not m.is_empty():
		return "(次の節目: %s 樹齢%d年まで あと%d日)" % [world.forest.SPECIES[m.species].name, m.age, m.days]
	return ""

# HUD に出す、池の 1 行
func pond_line() -> String:
	var p := world.pond
	if not p.is_placed():
		return "池: P で足元に場所を決める(%d日)" % p.DIG_DAYS
	if not p.is_dug():
		return "池: 掘っている %d/%d日(%s)" % [p.days_dug, p.DIG_DAYS, "今日は済んだ" if p.dug_today() else "P で掘る"]
	var names := PackedStringArray()
	for id in p.present():
		names.append(p.CREATURES[id].name)
	var state := ("氷が張っている(上を歩くと滑る)" if p.is_dug() else "氷が張っている") if p.is_frozen() else "水 %d%%" % p.water
	return "池: %s%s" % [state, "(%s)" % "・".join(names) if not names.is_empty() else ""]

# HUD に出す、井戸か池か川のそばでの案内。そばにいなければ ""
func pond_beside_line() -> String:
	var pos := main.player_pos()
	var source: String = world.water_source(pos)
	if source == "" or source == "pond_frozen" or source == "pond_empty":
		return ""
	var t := world.tools
	var place := main.words.source_name(source)
	var dry: Array = world.dry_around_source(pos)
	if t.can_run("pump") and dry[0] + dry[1] > 0 and (source != "pond" or world.pond.water >= world.pond.WATER_COST):
		var cost := "池の水 -%d%%・" % world.pond.WATER_COST if source == "pond" else ""
		return "%sのそば: Q でポンプ 区画 %d・木 %d にまとめて水やり(%sガソリン -%s)" % [place, dry[0], dry[1], cost, main.words.gas_text(t.gas_needed("pump"))]
	if not t.can_full():
		return "%sのそば: Q でジョウロに汲む(%d/%dL)" % [place, t.can_water, t.can_size()]
	return ""

# HUD に出す、井戸の 1 行(掘っているあいだだけ)
func well_line() -> String:
	var w := world.well
	if not w.is_placed() or w.is_dug():
		return ""
	return "井戸: 掘っている %d/%d日(%s)" % [w.days_dug, w.DIG_DAYS, "今日は済んだ" if w.dug_today() else "I で掘る"]

# HUD に出す、石臼のそばでの案内。そばにいなければ ""
func mill_line() -> String:
	var m := world.mill
	if not m.is_near(main.player_pos()):
		return ""
	if m.total_grain() <= 0:
		return "石臼のそば: 挽く穀物がない"
	var how := "製粉機で全部挽く(ガソリン -%s)" % main.words.gas_text(world.tools.gas_needed("mill")) if world.tools.can_run("mill") else "1kg挽く(手で今日あと%dkg)" % m.hand_left()
	return "石臼のそば: O で%s  穀物 %dkg" % [how, m.total_grain()]

# HUD に出す、道具の 1 行。例: 「ジョウロ 3/5L  ガソリン 4.5L  斧: 今日あと2本」
func tools_line() -> String:
	var t := world.tools
	var parts := PackedStringArray(["ジョウロ %d/%dL" % [t.can_water, t.can_size()]])
	if t.has_machine() or t.gas > 0:
		parts.append("ガソリン %s" % main.words.gas_text(t.gas))
	if t.axe_left() < t.AXE_PER_DAY:
		parts.append("斧: 今日あと%d本" % t.axe_left())
	return "道具: " + "  ".join(parts)

# HUD に出す、巣箱の 1 行。作れもせず巣箱もなければ ""
func hive_line() -> String:
	var b := world.bees
	if b.hives.is_empty():
		if world.cabin.own_log_count() >= b.LOG_COST:
			return "巣箱: J で足元に作れる(自分の丸太 %d本)" % world.cabin.own_log_count()
		return ""
	var near: Dictionary = b.hive_near(main.player_pos())
	if not near.is_empty():
		if not b.is_hollowed(near):
			return "巣箱: くり抜き %d/%d日(%s)" % [near.days_done, b.HOLLOW_DAYS, "今日は済んだ" if near.last_worked == world.forest.today() else "J でくり抜く"]
		if not near.occupied:
			return "巣箱: 蜂を待っている"
		if float(near.comb) >= 1.0:
			return "巣箱: はちみつ %dkg 採れる(J)" % floori(float(near.comb))
		return "巣箱: 蜂がいる・はちみつをためている"
	return "巣箱: %d箱・蜂 %d箱・採れる %d箱" % [b.hives.size(), b.occupied_count(), b.ready_count()]

# HUD に出す、育った木のそばのムクドリの巣箱の 1 行。そばにいなければ ""
func nest_box_line() -> String:
	var nb := world.nest_boxes
	var pos := main.player_pos()
	if not world.feeders.feeder_near(pos).is_empty():
		return ""
	var tree: Dictionary = nb.tree_near(pos)
	if tree.is_empty():
		return ""
	var b: Dictionary = nb.box_on(tree.pos)
	if b.is_empty():
		if nb.boxes.size() >= nb.MAX_BOXES:
			return ""
		return "ムクドリの巣箱: L で作れる(丸太%d本・%d日)" % [nb.LOG_COST, nb.WORK_DAYS]
	if not nb.is_done(b):
		return "ムクドリの巣箱: %d/%d日(%s)" % [b.days_done, nb.WORK_DAYS, "今日は済んだ" if nb.worked_today(b) else "L で続きを作る"]
	if world.forest.season in nb.SEASONS:
		match main.animal_work.starling_time():  # 夜の巣箱の跡(2026-11-26)
			"night":
				if b.get("traced_on", "") == world.forest.today():
					return "ムクドリの巣箱: 今夜は%sを見つけた" % b.trace
				if b.last_worked == world.forest.today():
					return "ムクドリの巣箱: 掛けたばかり(明日の昼に来る)"
				return "ムクドリの巣箱: 夜は巣の中(L で跡を調べる)"
			"dawn":
				return "ムクドリの巣箱: 明るくなると、つがいが出入りする"
			"preview":
				if not world.wildlife.is_daytime():
					return "ムクドリの巣箱: 夜は巣の中"
		return "ムクドリの巣箱: つがいが出入りしている"
	return "ムクドリの巣箱: 春にムクドリが来る"

# HUD に出す、餌台のそばの 1 行。そばにいなければ ""
func feeder_line() -> String:
	var fd := world.feeders
	var near: Dictionary = fd.feeder_near(main.player_pos())
	if near.is_empty():
		return ""
	var friend := "  仲良し度 %d/%d" % [world.pests.friendship, world.pests.FRIEND_MAX]
	if fd.offered_today(near):
		return "餌台: 今日は野菜を置いた" + friend
	if not fd.can_feed_now():
		return "餌台: L で収穫した野菜を%dkg置ける" % fd.OFFER_KG + friend
	var birds := _feeder_birds_text(near)
	if fd.fed_today(near):
		return "餌台: 今日は餌を置いた" + birds + friend
	if fd.is_fed(near):
		return main.words.local_text("餌台: 餌が残っている(L で足す・白樺の種 %d粒)" % fd.FEED_SEEDS) + birds
	return main.words.local_text("餌台: 餌がない(L で白樺の種を %d粒置く)" % fd.FEED_SEEDS)

# 暗くて鳥が見えないときの、昼の様子(餌があるときだけ)。例: 「。昼のあいだにシジュウカラ 2羽が来ていた」
# 冬は 17 時に暗くなるので、夕方からしか開けない人にも餌台の鳥が来ていることを知らせる
func _feeder_birds_text(near: Dictionary) -> String:
	var wl := world.wildlife
	if not world.feeders.is_fed(near) or wl.is_daytime():
		return ""
	var names := PackedStringArray()
	var birds: Dictionary = wl.feeder_birds()
	for id in birds:
		names.append("%s %d羽" % [wl.SPECIES[id].name, birds[id]])
	if names.is_empty():
		return ""
	var who := "・".join(names)
	# 夕方に置いた餌には、まだ来ていない(置いた時刻は持たないので、今日置いた餌は明日の昼に来る言い方にする)
	if wl.is_afternoon() and not world.feeders.fed_today(near):
		return "。昼のあいだに%sが来ていた" % who
	return "。明るくなると%sが来る" % who

# HUD に出す、家具のそばでの案内。そばにいなければ ""
func furniture_line() -> String:
	var c := world.cabin
	var pos := main.player_pos()
	if c.is_at_chop_block(pos):
		return "薪割り台(H で割る・薪 %d回分・丸太 %d本)" % [world.kitchen.firewood, int(c.materials.log)]
	if c.is_at_stool(pos):
		return "腰掛けのそば(H で座って食べる)"
	if c.is_at_stove(pos):
		return "ストーブの前(H で料理)"
	if c.is_at_bed(pos):
		return "ベッドのそば(H で休んで日記を見る)"
	if world.family.is_at_bedroll(pos):
		return "寝袋のそば(H で休んで日記を見る)"
	if world.family.is_in_tent(pos):
		return "テントの中(西のいちばん端が自分の寝袋)"
	return ""

# HUD に出す、足元の区画の様子。区画の上でなければ ""
func plot_line() -> String:
	var g := world.garden
	var pos := main.player_pos()
	if world.land.plot_at(pos) == null:
		return ""
	var c: Dictionary = g.crop_at(pos)
	if c.is_empty():
		# 荒らされて空いた区画は、跡が残っているあいだ、誰に荒らされたかを出す(2026-12-03)
		var scar: Dictionary = g.scar_at(pos)
		if not scar.is_empty():
			var who: String = world.wildlife.SPECIES.get(scar.by, {}).get("name", "生き物")
			return "足元の区画: 空き・%sに%sれた跡(SPACE でまく)" % [who, "掘り返さ" if scar.dug else "食べ尽くさ"]
		return "足元の区画: 空き(SPACE でまく)"
	var crop_name: String = g.CROPS[c.kind].name
	if g.is_spoiled(c):
		return "足元の区画: %s 傷みはじめた(E で収穫・量は半分)" % crop_name
	if g.is_ripe(c):
		return "足元の区画: %s 収穫できる(E・あと%d日で傷む)" % [crop_name, g.days_until_spoiled(c)]
	var water := "水やり済み" if g.watered_today(c) else "Q で水やり"
	if g.CROPS[c.kind].get("paddy", false):
		crop_name = "田んぼの稲"
		if not g.watered_today(c):
			water = "Q で水やり・水を切らすとほとんど育たない"
	if g.has_weeds(c):
		water += "・雑草 E で抜く"
	elif c.get("mulched", false):
		water += "・わら"
	elif g.straw > 0:
		water += "・E でわらを敷く"
	var e_free: bool = not g.has_weeds(c) and (c.get("mulched", false) or g.straw <= 0)
	if c.get("composted", false):
		water += "・堆肥"
	elif g.compost > 0 and e_free:
		water += "・E で堆肥を入れる"
	if int(c.get("bites", 0)) > 0:
		water += "・かじられた"
	return "足元の区画: %s あと%d日(%s)" % [crop_name, g.days_left(c), water]

# HUD に出す、選んでいるものの 1 行(いくつ持っているかも分かるように)
func selection_line() -> String:
	var f := world.forest
	var stock: Dictionary = f.saplings if main.selected_form == "sapling" else f.seeds
	var crop: Dictionary = world.garden.CROPS[main.selected_crop]
	var seedlings := ""
	if main.selected_crop in world.seedlings.SEEDLING_CROPS:
		seedlings = "・苗 %d" % world.seedlings.ready[main.selected_crop]
	return "植える: %s %d   畑にまく: %s 種 %d%s(%sにまける・%d日で育つ)" % [
		main.words.selected_name(), stock[main.selected_species],
		crop.name, world.garden.seeds[main.selected_crop], seedlings, main.words.crop_seasons(main.selected_crop), crop.grow_days,
	]

# タッチの左上に出す短い選択(レビュー M3)。例: 「植える: 白樺の種 270・ラディッシュの種 0」
func selection_short_line() -> String:
	var stock: Dictionary = world.forest.saplings if main.selected_form == "sapling" else world.forest.seeds
	var crop: Dictionary = world.garden.CROPS[main.selected_crop]
	return "植える: %s %d・%sの種 %d" % [main.words.selected_name(), stock[main.selected_species], crop.name, world.garden.seeds[main.selected_crop]]

# ── 体のそばの札 ───────────────────────────────────────────
# 体のそばに出す、今ここでできること 1 つ(レビュー G6)。[キー(KEY_E など), 言葉]。なければ []
# 左上の文字の行(people_line・furniture_line・plot_line など)と同じ判断で、上ほど優先する:
# 話す → 家具 → 市場 → 足元の区画 → 果樹 → 石臼 → 堆肥場 → 水場 → 餌台 → ほだ木 → ムクドリの巣箱 → 蜂の巣箱 → 剪定
func near_action() -> Array:
	var pos := main.player_pos()
	if people_line().ends_with("(C で話す)"):
		return [KEY_C, "話す"]
	var c := world.cabin
	if c.is_at_chop_block(pos):
		return [KEY_H, "薪を割る"]
	if c.is_at_stool(pos):
		return [KEY_H, "食べる"]
	if c.is_at_stove(pos):
		return [KEY_H, "料理"]
	if c.is_at_bed(pos) or world.family.is_at_bedroll(pos):
		return [KEY_H, "日記"]
	if world.market.is_near(pos):
		return [KEY_B, "市場"]
	var g := world.garden
	if world.land.plot_at(pos) != null:
		var crop: Dictionary = g.crop_at(pos)
		if crop.is_empty():
			return [KEY_SPACE, "まく"]
		if g.is_spoiled(crop) or g.is_ripe(crop):
			return [KEY_E, "収穫"]
		if not g.watered_today(crop):
			return [KEY_Q, "水やり"]
		if g.has_weeds(crop):
			return [KEY_E, "草取り"]
		return []
	var f := world.forest
	var fruit: int = f.nearest_fruit_index(pos, main.REACH)
	if fruit >= 0 and f.shows_fruit(f.trees[fruit]):
		return [KEY_E, "収穫"]
	if world.mill.is_near(pos) and world.mill.total_grain() > 0:
		return [KEY_O, "挽く"]
	var heap: Array = main.compost_work.near_action()
	if not heap.is_empty():
		return heap
	var beside := pond_beside_line()
	if beside.contains("Q でジョウロに汲む"):
		return [KEY_Q, "汲む"]
	if beside.contains("Q でポンプ"):
		return [KEY_Q, "まとめて水やり"]
	if feeder_line().contains("L で"):
		return [KEY_L, "餌を置く"]
	var hodagi: Array = main.shiitake_work.near_action()  # ほだ木は育った木の下に置くので、巣箱の案内より先に出す
	if not hodagi.is_empty():
		return hodagi
	if nest_box_line().contains("L で"):
		return [KEY_L, "巣箱を作る"]
	var hive := hive_line()
	if hive.contains("J でくり抜く"):
		return [KEY_J, "くり抜く"]
	if hive.contains("採れる(J)"):
		return [KEY_J, "はちみつ"]
	if prune_line().contains("X で"):
		return [KEY_X, "剪定"]
	return []

# ── 持ち物と操作説明の行 ─────────────────────────────────────
# 持ち物の見出しのあとに出す、自分の名前と性別
func profile_suffix() -> String:
	var p := world.profile
	if not p.chosen:
		return ""
	return "  %s" % p.name if p.sex == "" else "  %s(%s)" % [p.name, p.SEX_NAMES[p.sex]]

# 持ち物の野菜の種: この土地で育つ野菜と、持っている野菜(組の順)
func crop_seeds_line() -> String:
	var parts := PackedStringArray()
	var g := world.garden
	for group in g.GROUPS:
		for kind in g.CROPS:
			if g.CROPS[kind].group == group and (g.grows_here(kind) or int(g.seeds[kind]) > 0):
				parts.append("%s %d" % [g.CROPS[kind].name, g.seeds[kind]])
	return main.words._rows(parts, 4)

# HUD に出す、育った苗の 1 行
func seedlings_line() -> String:
	var ready: Dictionary = world.seedlings.ready
	return "トマト %d鉢  きゅうり %d鉢" % [ready.tomato, ready.cucumber]

# HUD に出す、持っている収穫物(持っているものだけ。苗は seedlings_line、保存食は food_line)
func produce_line() -> String:
	var parts := PackedStringArray()
	for item in world.market.SELL_PRICES:
		var n := main.words.produce_count(item)
		if n > 0 and not item.begins_with("seedling_") and not item.begins_with("seed_") and not world.kitchen.RECIPES.has(item):
			parts.append(main.words._amount_text(item, n))
	return main.words._rows(parts, 4) if not parts.is_empty() else "なし"

# HUD に出す、持っている保存食(名前が長いので 2 つごとに折り返す)
func food_line() -> String:
	var parts := PackedStringArray()
	for id in world.kitchen.RECIPES:
		var n := main.words.produce_count(id)
		if n > 0:
			parts.append(main.words._amount_text(id, n))
	return main.words._rows(parts, 2) if not parts.is_empty() else "なし"

# HUD に出す、見かけた生き物(土地と池)
func creatures_line() -> String:
	var q := world.quests
	var names := PackedStringArray()
	for id in q.guide_seen():
		names.append(main.words._creature_name(id))
	var head := "%d/%d" % [names.size(), q.guide_ids().size()]
	return "%s  %s" % [head, main.words._rows(names, 6)] if not names.is_empty() else "%s  まだ見ていない" % head

# 持ち物に出す、生き物との仲良し度
func friendship_line() -> String:
	var p := world.pests
	var note := FriendsWork.tame_note() if p.is_safe() else "%d で仲良し: %s" % [p.FRIEND_SAFE, FriendsWork.tame_note()]
	return "%d/%d(%s。餌台に餌や野菜を置くと上がり、機械の音で下がる)" % [p.friendship, p.FRIEND_MAX, note] + main.friends_work.stock_text()

# 持ち物に出す、木の節目(樹種ごとに迎えた樹齢)。例: 「白樺 10・25年 / シベリア杉 10年」
func milestones_line() -> String:
	var q := world.quests
	var parts := PackedStringArray()
	for sp in world.forest.SPECIES:
		var ages := PackedStringArray()
		for age in q.MILESTONE_AGES:
			if "%s:%d" % [sp, age] in q.milestones:
				ages.append(str(age))
		if not ages.is_empty():
			parts.append("%s %s年" % [world.forest.SPECIES[sp].name, "・".join(ages)])
	return "%d/%d  %s" % [q.milestones.size(), q.milestone_total(), " / ".join(parts)] if not parts.is_empty() else "まだない"

# 持ち物の道具の並び。例: 「5Lのジョウロ・斧・エンジンポンプ」
func tools_owned_text() -> String:
	var t := world.tools
	var names := PackedStringArray(["%dLのジョウロ" % t.can_size(), "斧"])
	for m in t.MACHINES:
		if t.has(m):
			names.append(Msg.MACHINE_NAMES[m])
	var straw := "  わら %d束" % world.garden.straw if world.garden.straw > 0 else ""
	return "・".join(names) + "  ガソリン %s(%sまで)" % [main.words.gas_text(t.gas), main.words.gas_text(t.MAX_GAS)] + straw + main.compost_work.stock_text() + main.shiitake_work.stock_text()

# 操作説明に出す、キーで選べる木。1 種類ならその名前、2 種類以上なら「広葉樹(白樺/コナラ)」。
# with_group = false なら名前だけを / でつなぐ(果樹の行用)
func group_keys_text(group: String, with_group := true) -> String:
	var names := PackedStringArray()
	for sp in world.forest.plantable_in(group):
		names.append(world.forest.SPECIES[sp].name)
	if names.is_empty():
		return "なし" if with_group else "この土地で育つものはまだない"
	if names.size() == 1 or not with_group:
		return "/".join(names)
	return "%s(%s)" % [Msg.GROUP_NAMES[group], "/".join(names)]

# 操作説明の、野菜の組のキー。例: 「[4]根菜 [5]いも …」
func crop_keys_text() -> String:
	var parts := PackedStringArray()
	var keys := ["[4]", "[5]", "[6]", "[7]", "[8]", "[9]"]
	for i in range(world.garden.GROUPS.size()):
		parts.append(keys[i] + Msg.CROP_GROUP_NAMES[world.garden.GROUPS[i]])
	return " ".join(parts) + "(押すたびに次の野菜)"
