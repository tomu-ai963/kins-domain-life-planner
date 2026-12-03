extends SceneTree

# 堆肥場(抜いた草を堆肥にする。2026-12-03)のロジックテスト。本物のセーブには触れない。
# 実行: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/test_compost.gd
# 標準出力に結果を出し、失敗があれば終了コード 1 で終わる。座標の単位は m

const GameWorld = preload("res://logic/GameWorld.gd")
const Garden = preload("res://logic/Garden.gd")
const Compost = preload("res://logic/Compost.gd")
const Pests = preload("res://logic/Pests.gd")

const TEST_SAVE := "user://test_compost.json"
const AT := Vector2(-19.5, -19.5)    # 区画
const HEAP_AT := Vector2(20, 20)     # 堆肥場
const STAND := Vector2(20, 21.5)     # 堆肥場のそばに立つ場所

var _failed := 0
var _passed := 0

func _initialize() -> void:
	_test_grass()
	_test_heap()
	_test_apply()
	_test_blocking()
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

# 東京の春。生き物は仲良し(畑を荒らさない)
func _world() -> GameWorld:
	_remove_save()
	var w := GameWorld.new()
	w.save_path = TEST_SAVE
	w.time.set_today("2026-05-10")
	w.choose_region("tokyo")
	w.refresh_season()
	w.forest.last_day = w.forest.today()
	w.forest.today_event = "birds"
	w.pests.last_day = w.forest.today()
	w.pests.friendship = Pests.FRIEND_SAFE + 10
	return w

func _crop(w: GameWorld, pos: Vector2, kind := "carrot") -> Dictionary:
	w.land.toggle_plot(pos)
	w.garden.seeds[kind] = int(w.garden.seeds.get(kind, 0)) + 1
	w.garden.sow(pos, kind)
	return w.garden.crop_at(pos)

func _next_day(w: GameWorld, days := 1) -> void:
	for i in range(days):
		w.pests.friendship = Pests.FRIEND_SAFE + 10
		w.time.shift_days(1)
		w.check_new_day()

func _place(w: GameWorld) -> String:
	w.cabin.materials.log = 5
	return w.compost_action(HEAP_AT + Vector2(0, 1.2), HEAP_AT)

func _test_grass() -> void:
	print("抜いた草がたまる")
	var w := _world()
	var g := w.garden
	var c := _crop(w, AT)
	_check(g.grass == 0 and g.compost == 0, "はじめは抜いた草も堆肥もない")
	_next_day(w, Garden.WEED_FREE_DAYS + 1)
	_check(g.has_weeds(c), "雑草が生えた")
	_check(g.weed_at(AT) == "weeded" and g.grass == Garden.GRASS_PER_WEEDING, "雑草を抜くと、抜いた草が 1 かごたまる")
	_check(g.weed_at(AT) == "no_weeds" and g.grass == 1, "生えていなければ増えない")

func _test_heap() -> void:
	print("堆肥場")
	var w := _world()
	var g := w.garden
	var k := w.compost
	w.cabin.materials.log = 1
	_check(w.compost_action(HEAP_AT + Vector2(0, 1.2), HEAP_AT) == "no_wood" and not k.is_placed(), "丸太が足りなければ作れない")
	_check(_place(w) == "placed" and k.site == HEAP_AT and int(w.cabin.materials.log) == 5 - Compost.LOG_COST, "丸太 2 本で、体の前に作る")
	_check(w.compost_action(Vector2(-20, -20), Vector2(-20, -21)) == "far", "堆肥場はひとつまで(離れて押すと far)")
	_check(w.compost_action(STAND, STAND) == "nothing", "草がなければ何もしない")
	g.grass = 5
	_check(w.compost_action(STAND, STAND) == "worked" and k.last_stacked == 5 and g.grass == 0 and k.heap_grass() == 5, "抜いた草を全部積む")
	_check(k.ready_compost() == 0 and k.days_to_ready() == Compost.DAYS, "積んだばかりは堆肥になっていない(あと 7 日)")
	_next_day(w, Compost.DAYS - 1)
	_check(k.ready_compost() == 0 and k.days_to_ready() == 1, "6 日目はまだ(あと 1 日)")
	g.grass = 2
	w.compost_action(STAND, STAND)
	_next_day(w)
	_check(k.ready_compost() == 3 and k.ready_grass() == 5 and k.heap_grass() == 7, "7 日たった草 5 かごは堆肥 3 かご(2 かごで 1。端数は 1 かご)、あとから積んだ 2 かごはまだ")
	_check(w.compost_action(STAND, STAND) == "worked" and k.last_taken == 3 and k.last_stacked == 0 and g.compost == 3, "そばで押すと、できた堆肥を取り出す")
	_check(k.heap_grass() == 2 and k.days_to_ready() == Compost.DAYS - 1, "まだの草は残る")
	# いっぱい
	g.grass = 50
	w.compost_action(STAND, STAND)
	_check(k.heap_grass() == Compost.MAX_HEAP and g.grass == 50 - (Compost.MAX_HEAP - 2), "積めるのは 40 かごまで(残りは持ったまま)")
	_check(w.compost_action(STAND, STAND) == "nothing", "いっぱいなら積めない")
	# 先の年のプレビュー中は使えない
	w.forest.advance_years(1.0)
	_check(w.compost_action(STAND, STAND) == "preview", "プレビュー中は使えない")
	w.forest.reset_preview()

func _test_apply() -> void:
	print("堆肥を入れる")
	var w := _world()
	var g := w.garden
	_check(g.compost_at(AT) == "none", "区画がなければ入れられない")
	var c := _crop(w, AT)
	var plain := _crop(w, AT + Vector2(6, 0))
	_check(g.compost_at(AT) == "no_compost", "堆肥がなければ入れられない")
	g.compost = 2
	_check(g.compost_at(AT) == "composted" and c.composted and g.compost == 1, "育っている区画に 1 かご入れる")
	_check(g.compost_at(AT) == "already" and g.compost == 1, "1 区画に 1 回まで")
	# 雑草が出ないよう、毎日抜く(収量を比べるため)
	for i in range(int(Garden.CROPS.carrot.grow_days) + 1):
		g.water_at(AT)
		g.water_at(AT + Vector2(6, 0))
		_next_day(w)
		g.weed_at(AT)
		g.weed_at(AT + Vector2(6, 0))
	_check(g.is_ripe(c) and g.compost_at(AT + Vector2(6, 0)) == "ripe", "実った区画には入れない(もう効かない)")
	_check(g.harvest_at(AT + Vector2(6, 0)) == "harvested", "入れていない区画を収穫")
	var base: int = g.last_harvest_kg
	_check(g.last_compost_extra == 0, "入れていない区画は増えない")
	_check(g.harvest_at(AT) == "harvested", "入れた区画を収穫")
	_check(g.last_harvest_kg == ceili(base * Garden.COMPOST_YIELD - 0.001) and g.last_compost_extra == g.last_harvest_kg - base and g.last_compost_extra > 0,
		"入れた区画は 1.25 倍(%dkg → %dkg)" % [base, g.last_harvest_kg])
	print("    (にんじん %dkg → %dkg)" % [base, g.last_harvest_kg])
	g.seeds.carrot = 1
	g.sow(AT, "carrot")
	var again := g.crop_at(AT)
	_check(not again.composted, "まき直した区画は、入れていない状態から")

func _test_blocking() -> void:
	print("置き場所")
	var w := _world()
	w.land.toggle_plot(AT)
	w.cabin.materials.log = 5
	_check(w.compost_action(AT + Vector2(0, 1.2), AT) == "blocked" and not w.compost.is_placed(), "区画の上には作れない")
	_check(_place(w) == "placed", "空き地には作れる")
	_check(w.tree_spot_problem(HEAP_AT + Vector2(1.0, 0)) == "compost", "堆肥場のそばには木を植えられない")
	_check(w.toggle_plot(HEAP_AT) == "compost", "堆肥場にかかる区画は作れない")
	_check(w.pond_action(HEAP_AT + Vector2(3, 0)) == "compost", "堆肥場の近くには池を掘れない")
	_check(w.rect_problem(Rect2(HEAP_AT - Vector2(1, 1), Vector2(2, 2))) == "compost", "小屋や増築にもかからない")
	_check(w.bees.is_blocked(HEAP_AT + Vector2(0.8, 0)), "巣箱・餌台・井戸・石臼も重ねて置けない")
	_check(not w.wild_tree_ok(HEAP_AT + Vector2(1.0, 0)), "生き物が埋めた実も、堆肥場のそばには生えない")

func _test_save() -> void:
	print("セーブ")
	var w := _world()
	var g := w.garden
	_place(w)
	g.grass = 4
	w.compost_action(STAND, STAND)
	g.grass = 3
	g.compost = 2
	_crop(w, AT)
	g.compost_at(AT)
	w.save_game()
	var r := GameWorld.new()
	r.save_path = TEST_SAVE
	r.time.set_today(w.forest.today())
	r.load_game()
	_check(r.compost.site == HEAP_AT and r.compost.heap_grass() == 4 and r.compost.batches[0].day == w.compost.batches[0].day, "堆肥場と積んだ草を読み戻す")
	_check(r.garden.grass == 3 and r.garden.compost == 1, "抜いた草と堆肥の持ち物を読み戻す")
	_check(r.garden.crop_at(AT).composted, "堆肥を入れた区画を読み戻す")
	# 記録がない前のセーブ
	var old := Compost.new()
	old.from_save({})
	_check(not old.is_placed() and old.batches.is_empty(), "記録がないセーブは堆肥場なしから")
	old.from_save({"site": [1, 2], "batches": [{"grass": "x", "day": 3}, {"grass": 2}, {"grass": 99, "day": 5}, "bad"]})
	_check(old.site == Vector2(1, 2) and old.batches.size() == 1 and old.batches[0].grass == Compost.MAX_HEAP, "読めない記録は飛ばし、多すぎる草は 40 かごに")
	var og := Garden.new()
	og.forest = w.forest
	og.from_save({})
	_check(og.grass == 0 and og.compost == 0, "前のセーブは抜いた草も堆肥も 0 から")
