extends SceneTree

# 生き物と仲良くなったときの良いこと(2026-12-03)のロジックテスト。本物のセーブには触れない。
# 実行: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/test_friends.gd
# 標準出力に結果を出し、失敗があれば終了コード 1 で終わる。座標の単位は m

const GameWorld = preload("res://logic/GameWorld.gd")
const Friends = preload("res://logic/Friends.gd")
const Pests = preload("res://logic/Pests.gd")
const Forest = preload("res://logic/Forest.gd")

const TEST_SAVE := "user://test_friends.json"
const OAKS := [Vector2(10, 10), Vector2(16, 10), Vector2(22, 10)]  # 実をつける樹齢のコナラ(リスが来る育った木 3 本)
const FEEDER_AT := Vector2(-20, -20)

var _failed := 0
var _passed := 0

func _initialize() -> void:
	_test_caching()
	_test_sprouting()
	_test_gifts()
	_test_save()
	_remove_save()
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  ok   ", label)
	else:
		_failed += 1
		print("  FAIL ", label)

func _remove_save() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

# 東京の秋。育ったコナラ 3 本
func _world(date := "2026-10-01", oaks := true) -> GameWorld:
	_remove_save()
	var w := GameWorld.new()
	w.save_path = TEST_SAVE
	w.time.set_today(date)
	w.choose_region("tokyo")
	w.refresh_season()
	w.forest.last_day = w.forest.today()
	w.forest.today_event = "birds"
	w.pests.last_day = w.forest.today()
	if oaks:
		for p in OAKS:
			w.forest.trees.append({"pos": p, "species": "konara", "form": "sapling", "planted_at": w.forest._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0, "id": w.forest._take_id()})
	return w

# 日付を進める(日替わりの確認もする)。tame なら毎晩、仲良し度を仲良しのままにしておく
func _next_day(w: GameWorld, days := 1, tame := true) -> void:
	for i in range(days):
		w.pests.friendship = Pests.FRIEND_SAFE + 10 if tame else 0
		w.time.shift_days(1)
		w.refresh_season()
		w.check_new_day()

func _near_oak(pos: Vector2) -> bool:
	return OAKS.any(func(o): return o.distance_to(pos) >= Friends.CACHE_NEAR - 0.01 and o.distance_to(pos) <= Friends.CACHE_FAR + 0.01)

func _test_caching() -> void:
	print("木の実を埋める")
	var w := _world()
	var fr := w.friends
	_check(fr.hoarder() == "squirrel" and fr.source_trees().size() == 3, "東京ではリスが来ていて、実をつけるコナラが 3 本")
	# 仲良しでなければ埋めない
	_next_day(w, 20, false)
	_check(fr.caches.is_empty(), "仲良しでなければ、20 晩たっても埋めない")
	# 仲良しなら、秋の夜にときどき埋める
	var mornings := 0
	for i in range(30):
		_next_day(w)
		if not fr.last_cached.is_empty():
			mornings += 1
	_check(fr.caches.size() > 0 and fr.caches.size() <= Friends.MAX_CACHES, "仲良しなら、秋に何晩かで埋める(%d 個・%d 晩)" % [fr.caches.size(), mornings])
	_check(fr.caches.all(func(c): return c.species == "konara" and c.by == "squirrel"), "土地のコナラの実を、リスが埋める")
	_check(fr.caches.all(func(c): return _near_oak(c.pos) and w.wild_tree_ok(c.pos)), "実をとった木から %d〜%dm の、木が生えてよい場所に埋める" % [int(Friends.CACHE_NEAR), int(Friends.CACHE_FAR)])
	var spaced := true
	for c in fr.caches:
		for t in w.forest.trees:
			if t.pos.distance_to(c.pos) < Friends.TREE_GAP:
				spaced = false
	_check(spaced, "ほかの木から %dm 以上離れている" % int(Friends.TREE_GAP))
	_next_day(w, 60)
	_check(fr.caches.size() <= Friends.MAX_CACHES, "埋めておけるのは %d 個まで(%d)" % [Friends.MAX_CACHES, fr.caches.size()])
	# 同じ日付なら同じ結果
	var a := _world()
	var b := _world()
	_next_day(a, 20)
	_next_day(b, 20)
	_check(a.friends.caches.size() == b.friends.caches.size() and (a.friends.caches.is_empty() or a.friends.caches[0].pos == b.friends.caches[0].pos), "埋めるかどうかと場所は日付で決まる")
	# 夏は埋めない・実をつける木がなければ埋めない
	var summer := _world("2026-07-01")
	_next_day(summer, 30)
	_check(summer.friends.caches.is_empty(), "夏は埋めない")
	var bare := _world("2026-10-01", false)
	_next_day(bare, 30)
	_check(bare.friends.caches.is_empty(), "どんぐりの木がなければ埋めない")
	# 区画のそばには埋めない
	w.land.toggle_plot(Vector2(13, 16))
	var plot_c: Vector2 = w.land.plot_center(Vector2(13, 16))
	_check(not w.wild_tree_ok(plot_c) and not w.wild_tree_ok(plot_c + Vector2(w.land.PLOT_SIZE * 0.5 + 0.5, 0)), "区画の上と、区画の端から %dm には生えない" % int(Friends.PLOT_GAP))

func _test_sprouting() -> void:
	print("春に芽を出す")
	var w := _world("2027-02-20")
	var fr := w.friends
	var trees_before: int = w.forest.trees.size()
	var seeds_before: int = int(w.forest.seeds.get("konara", 0))
	fr.caches = [
		{"pos": Vector2(10, 16), "species": "konara", "day": w.forest.day_number() - 30, "by": "squirrel"},
		{"pos": Vector2(16, 4), "species": "konara", "day": w.forest.day_number() - 20, "by": "squirrel"},
		{"pos": Vector2(22, 16), "species": "konara", "day": w.forest.day_number() - 10, "by": "yamagara"},
		{"pos": Vector2(4, 10), "species": "konara", "day": w.forest.day_number() - 5, "by": "squirrel"},
	]
	# 埋めた場所に、春までに区画を作った
	w.land.toggle_plot(Vector2(4, 10))
	_next_day(w, 3, false)  # 冬のあいだは出ない
	_check(fr.caches.size() == 4 and w.forest.trees.size() == trees_before, "冬のあいだは芽を出さない")
	while w.forest.season != "spring":
		_next_day(w, 1, false)
	var sprouted: Array = fr.last_sprouted
	_check(fr.caches.is_empty(), "春になると、春より前に埋めた実はなくなる(芽を出すか土に還る)")
	_check(sprouted.size() >= 1 and w.forest.trees.size() == trees_before + sprouted.size(), "そのうちいくつかが芽を出す(4 個のうち %d 本。仲良しでなくても出る)" % sprouted.size())
	var wild: Array = w.forest.trees.filter(func(t): return str(t.get("wild_by", "")) != "")
	_check(wild.size() == sprouted.size() and wild.all(func(t): return t.species == "konara" and w.forest.is_established(t) and t.pos != w.land.plot_center(Vector2(4, 10))), "芽はもう出ている(根付いた木)。区画を作った場所には生えない")
	_check(wild.all(func(t): return t.wild_by in ["squirrel", "yamagara"]), "埋めた生き物が木に残る")
	_check(int(w.forest.seeds.get("konara", 0)) >= seeds_before, "持っている種の数は減らない(発見で風に飛ばされた種は増える)")
	_next_day(w, 1, false)
	_check(fr.last_sprouted.is_empty(), "次の朝はもう出ない")

func _test_gifts() -> void:
	print("贈り物")
	var w := _world()
	var fr := w.friends
	w.feeders.feeders.append({"pos": FEEDER_AT, "fed_day": -1, "offered_day": -1})
	_next_day(w, 20, false)
	_check(fr.gifts.is_empty(), "仲良しでなければ贈り物はない")
	var days := 0
	while fr.gifts.is_empty() and days < 30:
		_next_day(w)
		days += 1
	_check(fr.gifts.size() == 1, "仲良しなら、何日かのうちに餌台のそばに贈り物がある(%d 日目)" % days)
	var g: Dictionary = fr.gifts[0]
	_check(absf(g.pos.distance_to(FEEDER_AT) - Friends.GIFT_OFFSET) < 0.01, "餌台から %.1fm のところ" % Friends.GIFT_OFFSET)
	_check(Friends.GIVERS.has(g.by) and g.kind == Friends.GIVERS[g.by], "来ている生き物が、その生き物の物を置く(%s・%s)" % [g.by, g.kind])
	_next_day(w, 10)
	_check(fr.gifts.size() == 1, "拾うまで残り、餌台 1 つに 1 つまで")
	_check(fr.collect_near(FEEDER_AT + Vector2(5, 5)).is_empty() and fr.gifts.size() == 1, "離れていると拾わない")
	var seeds_before: int = int(w.forest.seeds.get("konara", 0))
	var got: Array = fr.collect_near(fr.gifts[0].pos)
	_check(got.size() == 1 and fr.gifts.is_empty(), "近づくと拾う")
	var gk: String = got[0].kind
	if gk == "seed":
		_check(got[0].species == "konara" and w.forest.seeds.konara == seeds_before + Friends.GIFT_SEEDS, "木の実は、土地のどんぐりの木の種になる")
	else:
		_check(fr.keepsakes[gk] == 1, "羽や小石は記念品として残る")
	# リスの木の実・小鳥の羽・カラスの小石
	var w2 := _world()
	w2.feeders.feeders.append({"pos": FEEDER_AT, "fed_day": -1, "offered_day": -1})
	var kinds := {}
	for i in range(80):
		_next_day(w2)
		for x in w2.friends.gifts:
			kinds[x.kind] = true
		for x in w2.friends.collect_near(FEEDER_AT, 2.0):
			pass
	_check(kinds.has("seed") and kinds.has("feather"), "日によって、木の実も羽も置いていく: %s" % [kinds.keys()])
	_check(w2.friends.keepsakes.feather > 0, "拾った羽が記念品に数えられる(%d 枚)" % w2.friends.keepsakes.feather)

func _test_save() -> void:
	print("セーブ")
	var w := _world()
	var fr := w.friends
	fr.caches = [{"pos": Vector2(10, 16), "species": "konara", "day": 100, "by": "squirrel"}]
	fr.gifts = [{"pos": Vector2(-19, -20), "kind": "feather", "species": "", "amount": 1, "by": "tit"}, {"pos": Vector2(19, 20), "kind": "seed", "species": "konara", "amount": 2, "by": "squirrel"}]
	fr.keepsakes = {"feather": 3, "pebble": 1}
	var t: Dictionary = w.forest.add_wild_tree(Vector2(4, 4), "konara", "squirrel")
	w.save_game()
	var r := GameWorld.new()
	r.save_path = TEST_SAVE
	r.time.set_today(w.forest.today())
	r.load_game()
	var rf := r.friends
	_check(rf.caches.size() == 1 and rf.caches[0].pos == Vector2(10, 16) and rf.caches[0].by == "squirrel" and rf.caches[0].day == 100, "埋めた実を読み戻す")
	_check(rf.gifts.size() == 2 and rf.gifts[1].species == "konara" and rf.gifts[1].amount == 2 and rf.gifts[0].kind == "feather", "贈り物を読み戻す")
	_check(rf.keepsakes.feather == 3 and rf.keepsakes.pebble == 1, "記念品を読み戻す")
	var rt: Dictionary = r.forest.tree_by_id(int(t.id))
	_check(not rt.is_empty() and rt.wild_by == "squirrel" and r.forest.is_established(rt), "生き物が埋めた実から生えた木を読み戻す")
	var old := Friends.new()
	old.from_save({})
	_check(old.caches.is_empty() and old.gifts.is_empty() and old.keepsakes.feather == 0, "記録のない古いセーブは、なしから")
	old.from_save({"caches": [{"x": 1, "y": 2, "species": "konara", "day": 5}, {"x": 1, "y": 2, "species": "dragon", "day": 5}, "x"],
		"gifts": [{"x": 1, "y": 1, "kind": "gold"}, {"x": 1, "y": 1, "kind": "seed", "species": "dragon"}, {"x": 1, "y": 1, "kind": "pebble"}],
		"keepsakes": {"feather": -3, "pebble": "a"}})
	_check(old.caches.size() == 1 and old.gifts.size() == 1 and old.gifts[0].kind == "pebble" and old.keepsakes.feather == 0, "読めない記録は飛ばす")
