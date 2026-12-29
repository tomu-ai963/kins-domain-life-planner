extends SceneTree

# 3D / 2D のシーンが組み上がり、ロジックの変化に view が付いてくるかのテスト。本物のセーブには触れない。
# 実行: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/test_views.gd
# 標準出力に結果を出し、失敗があれば終了コード 1 で終わる。座標の単位は m

const TEST_SAVE := "user://test_views.json"
const DAY := 86400
const WorldMaterial = preload("res://view/3d/WorldMaterial.gd")
const Look = preload("res://view/3d/Look.gd")
const Family = preload("res://logic/Family.gd")

var _failed := 0
var _passed := 0
var _frame := 0
var _wait_until := 0  # この時刻(ms)まで次へ進まない(当たり判定が物理サーバーに入るのを待つ)
var main  # いま試しているシーン(Main.gd)

func _initialize() -> void:
	_remove_save()
	main = _open("res://Main.tscn")

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() < _wait_until:
		return false
	_frame += 1
	match _frame:
		2:
			_test_3d_build()
			_test_3d_follows_logic()
			_test_3d_quest_marks()
			_test_3d_seasons_and_growth()
			_test_tree_shapes()
			_test_player_figure()
			_test_ground()
			_test_3d_market_and_pickups()
			_test_sell_count()
			_test_market_no_rebuild()
			_test_3d_garden()
			_test_3d_cabin()
			_test_3d_pond()
			_test_3d_well()
			_test_3d_mill()
			_test_fell_confirm()
			_test_tree_memorial_view()
			_test_hud()
			_test_near_action()
			_test_plot_limit()
			_test_toon()
			_test_winter_work()
			_test_nest_box_view()
			_test_shiitake_view()
			_test_friends_view()
			_test_compost_view()
			_test_snow_view()
			_test_winter_sights()
		10:
			_test_3d_cabin_collision()  # 当たり判定が物理サーバーに入るのを待ってから
			_prepare_visitor_collision()
			_prepare_animal_collision()
			_wait_until = Time.get_ticks_msec() + 200
		11:
			_test_visitor_collision()
			_test_animal_collision()
			_test_hive_collision()
			_test_feeder_collision()
			_test_chop_collision()
			_test_tree_collision()
			_test_market_collision()
			_test_extension_view()  # 当たり判定は次のフレームで確かめる
			_wait_until = Time.get_ticks_msec() + 200
		12:
			_test_visitor_collision_off()
			_test_tree_collision_gone()
			_test_extension_collision()
			_test_family_view()  # ほかの当たり判定のテストのあと(家族が歩き回るので)
			_wait_until = Time.get_ticks_msec() + 200
		13:
			_test_family_collision()
			_test_profile_view()
			_test_no_planting_outside()
			_test_cabin_family()
			_test_raincoat()
			_test_visitor_day_change()  # 日付を進めるので、3D のテストのいちばん最後
			main.queue_free()
			_remove_save()
			main = _open("res://Main2D.tscn")
		15:
			_test_2d_still_works()
			main.queue_free()
			_remove_save()
		17:
			print("RESULT: %d passed, %d failed" % [_passed, _failed])
			quit(1 if _failed > 0 else 0)
	return false

func _open(path: String) -> Node:
	var m: Node = load(path).instantiate()
	m.world.save_path = TEST_SAVE  # _ready でセーブを読む前に、テスト用のファイルへ向ける
	root.add_child(m)
	return m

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

func _test_3d_build() -> void:
	print("3D のシーン")
	_check(main is Node3D and main.get_node("Player") is CharacterBody3D, "Main.tscn は 3D(Node3D + CharacterBody3D のプレイヤー)")
	_check(main.get_node("Ground").get_child_count() > 0, "地面ができている")
	var cam: Camera3D = main.get_node("Player/Camera3D")
	_check(cam.current and cam.global_position.y > 5.0, "カメラは上から見下ろしている")
	main.get_node("Player").global_position = Vector3(3, 0, -4)
	_check(main.player_pos() == Vector2(3, -4), "3D の (x, z) がロジックの (x, y) になる")

func _test_3d_follows_logic() -> void:
	print("ロジックの変化に付いてくる")
	var f = main.world.forest
	var trees: Node3D = main.get_node("Trees")
	f.today_event = "birds"  # 雨の日だと植えた木が最初から水やり済みになるので、雨でない日にする
	f.seeds["birch"] = 5
	f.seeds["apple"] = 5
	var before := trees.get_child_count()
	main._on_plant_tree(Vector2(10, 10))
	_check(f.trees.size() == 1 and trees.get_child_count() == before + 2, "植えると木(幹と樹冠)が増える")
	var sprout: MeshInstance3D = trees.get_child(1)  # 植えたばかりは苗木(樹冠の位置に芽)
	_check(is_equal_approx(sprout.position.x, 10.0) and is_equal_approx(sprout.position.z, 10.0), "木はロジックの位置(10, 10)に立つ")
	# 同じ場所でもう一度 SPACE を押しても、2 本目は植わらない(種も減らない。2026-12-07)
	main._on_plant_tree(Vector2(10, 10))
	main._on_plant_tree(Vector2(10.5, 10))
	_check(f.trees.size() == 1 and f.seeds.birch == 4 and main.get_node("HUD")._message.contains("すぐそばに木がある"), "同じ場所・すぐそばには、もう植えられない(種は減らない)")
	main.get_node("Player").global_position = Vector3(10, 0, 10.5)
	main._water()
	_check(trees.get_child_count() == 3, "水やりすると根元に水色の輪が出る")
	f.remove_nearest(Vector2(10, 10), 2.0)
	_check(trees.get_child_count() == 0, "抜くと木が消える")

	var land: Node3D = main.get_node("Land")
	main.get_node("Player").global_position = Vector3(1, 0, 1)
	main._toggle_plot()
	_check(land.bed_count() == 1 and land.furrow_count() == 3, "菜園の区画(土 + 畝 3 本)ができる")
	_check(land.get_child_count() == 2, "区画がいくつあっても、土と畝の 2 つにまとめて描く(レビュー M1)")
	main.get_node("Player").global_position = Vector3(1, 0, 1)
	main._toggle_plot()
	_check(land.bed_count() == 0 and land.furrow_count() == 0, "取り消すと消える")

func _test_3d_quest_marks() -> void:
	print("クエストの目印")
	var w = main.world
	var marks: Node3D = main.get_node("Quests")
	_check(marks.get_child_count() == 81, "生垣の 40 区画のまだの印(輪と杭)と、家族の杉の中心 5m の輪が出ている")
	w.forest.saplings["birch"] = 50
	w.forest.add_tree(w.quests.segment_center(0), "birch", "sapling")  # 根付いた木だけ数える
	_check(marks.get_child_count() == 80, "1 区画埋めると、その印が緑の丸(1 つ)に変わる")
	w.quests.done = ["hedge", "garden", "pond"]
	w.quests.changed.emit()
	_check(marks.get_child_count() == 1, "家族の杉だけ残ると、中心 5m の輪だけ")
	w.quests.done = ["hedge", "garden", "pond", "family_cedar"]
	w.quests.changed.emit()
	_check(marks.get_child_count() == 9, "完成すると光の輪 5 つと金色の縁 4 辺")
	# HUD のクエストの行(どれからでも達成)
	w.quests.done = ["garden", "pond"]
	var line: String = main.quest_line()
	_check(line.begins_with("クエスト 2/4 済: 境界を生垣で囲む") and line.contains("ほかに 家族の杉"), "まだのいちばん前を詳しく、ほかは名前だけ: " + line)
	w.quests.done = ["hedge", "garden", "pond", "family_cedar"]
	line = main.quest_line()
	_check(line.begins_with("愛の空間: 図鑑 ") and line.contains("木の節目 ") and line.contains("(次: "), "完成のあとは図鑑と木の節目と、次に会える生き物: " + line)
	var keep_wild: Array = w.wildlife.seen.duplicate()
	var keep_pond: Array = w.pond.seen.duplicate()
	w.wildlife.seen = w.wildlife.SPECIES.keys()
	w.pond.seen = w.pond.CREATURES.keys()
	_check(main.quest_line().contains("16/16"), "図鑑がそろうと 16/16")
	w.wildlife.seen = keep_wild
	w.pond.seen = keep_pond
	w.quests.changed.emit()
	# 木の節目の知らせは、出ている知らせ(今日の発見など)を消さない
	var hud = main.get_node("HUD")
	hud.show_message("今日の発見: テスト", 10.0)
	w.forest.trees.append({"pos": Vector2(-44, -44), "species": "pear", "form": "sapling", "planted_at": w.forest._now(), "start_age": 11.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0})
	main._check_quests()
	_check(hud._message.begins_with("今日の発見: テスト") and hud._message.contains("ナシが樹齢10年になった"), "節目の知らせは、出ている知らせの後ろに並ぶ: " + hud._message.replace("
", " / "))
	w.forest.trees.pop_back()
	w.forest.changed.emit()

func _test_3d_seasons_and_growth() -> void:
	print("季節と成長")
	var f = main.world.forest
	var trees: Node3D = main.get_node("Trees")
	f.germination_rates = {"birch": 1.0, "apple": 1.0, "cedar": 1.0}  # 種は必ず芽が出る
	f.seeds["apple"] = 1
	f.add_tree(Vector2(-10, 5), "apple")
	f.trees[-1].planted_at = int(Time.get_unix_time_from_system()) - 6 * DAY  # 樹齢 6 年
	f.set_season("summer")
	f.set_season("autumn")  # 季節の変化で作り直す
	var n := trees.get_child_count()
	var crown: MeshInstance3D = trees.get_child(n - 6)  # 幹・樹冠・実 5 つの順
	_check(n >= 7, "秋の樹齢 6 年のリンゴには実が 5 つ付く")
	_check(is_equal_approx(crown.scale.x, 2.0 * f.radius_of(f.trees[-1])), "樹冠の幅は樹齢から決まる半径の 2 倍")
	f.advance_years(10.0)  # changed で作り直されるので、樹冠を取り直す
	crown = trees.get_child(trees.get_child_count() - 6)
	_check(crown.scale.x > 2.0 * 2.0, "時間を先送りすると樹冠が大きくなる")
	f.reset_preview()
	f.seeds["birch"] = 1
	f.add_tree(Vector2(-20, 5), "birch")
	f.trees[-1].planted_at = int(Time.get_unix_time_from_system()) - 3 * DAY
	f.set_season("winter")
	var birch_crown: MeshInstance3D = trees.get_child(trees.get_child_count() - 1)
	_check(trees.is_bare("birch") and birch_crown.material_override == trees.twig_material("birch"), "冬の白樺は葉が落ちて枝だけになる")
	_check(birch_crown.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "冬の枝にも影が落ちる")
	var ground_grass: MeshInstance3D = main.get_node("Ground").get_child(1)
	_check(ground_grass.material_override.albedo_color.b > 0.9, "冬の地面は雪原の色")

# 面の向き(表が外)と、箱に収まっているかを、形ごとに確かめる
func _mesh_faces_outward(mesh: ArrayMesh) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var face := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if face.dot(normals[a] + normals[b] + normals[c]) > 0.0:  # Godot は時計回りが表
			return false
	return indices.size() > 0

func _test_tree_shapes() -> void:
	print("木の形")
	const Shapes = preload("res://view/3d/TreeShapes3D.gd")
	var fits := true
	var outward := true
	var anchored := true
	for species in ["birch", "apple", "cedar"]:
		for v in range(Shapes.VARIANTS):
			var c: Dictionary = Shapes.crown(species, v)
			var box: AABB = c.mesh.get_aabb()
			# かたまりの表面の波打ちの分だけ、はみ出してもよい
			fits = fits and box.position.y > -0.56 and box.end.y < 0.56 and box.position.x > -0.56 and box.end.x < 0.56 and box.position.z > -0.56 and box.end.z < 0.56
			outward = outward and _mesh_faces_outward(c.mesh) and _mesh_faces_outward(Shapes.trunk(species, v))
			if species != "cedar":
				outward = outward and _mesh_faces_outward(Shapes.bare_branches(species, v))
				anchored = anchored and c.anchors.size() >= 5
	_check(fits, "樹冠は幅・高さ 1 の箱に収まる(scale で樹冠の大きさがそのまま決まる)")
	_check(outward, "樹冠・幹・枝の面はすべて外を向いている")
	_check(anchored, "リンゴと白樺の樹冠には、実を付ける場所が 5 つ以上ある")
	_check(_mesh_faces_outward(Shapes.sprout()), "苗木の面も外を向いている")
	var a0: ArrayMesh = Shapes.crown("birch", 0).mesh
	var a1: ArrayMesh = Shapes.crown("birch", 1).mesh
	var a0_again: ArrayMesh = Shapes.crown("birch", 0).mesh
	_check(a0.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != a1.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "種類が違えば形も違う")
	_check(a0.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == a0_again.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "同じ種類は毎回同じ形")

	# 実は樹冠の表面にある(樹冠の外や中に浮かない)
	var f = main.world.forest
	var trees: Node3D = main.get_node("Trees")
	f.seeds["apple"] = 1
	f.add_tree(Vector2(-30, 5), "apple")
	f.trees[-1].planted_at = int(Time.get_unix_time_from_system()) - 6 * DAY
	f.set_season("summer")
	f.set_season("autumn")
	var n := trees.get_child_count()
	var crown: MeshInstance3D = trees.get_child(n - 6)
	var near := true
	for i in range(5):
		var local := crown.basis.inverse() * ((trees.get_child(n - 5 + i) as Node3D).position - crown.position)
		near = near and local.length() > 0.2 and local.length() < 0.6
	_check(near, "リンゴの実は葉のかたまりの表面に付く")
	f.remove_nearest(Vector2(-30, 5), 2.0)

func _test_player_figure() -> void:
	print("プレイヤーの体")
	var player = main.get_node("Player")
	var figure: Node3D = player.get_node("Body/Figure")
	_check(figure.get_node("Hips/Upper/Head/Face") != null and figure.get_node("Hips/LegL") != null \
			and figure.get_node("Hips/Upper/ArmRSpread/ArmR/Hand") != null, "顔と手足がある")
	var eye: Node3D = figure.get_node("Hips/Upper/Head/Eye")
	_check(eye.position.z < 0.0, "目は体の正面(-z)にある")
	figure.moving = false
	figure._process(1.0)
	_check(is_zero_approx(figure.swing_amount()), "立っているとき足は振れない")
	figure.moving = true
	var biggest := 0.0
	for i in range(30):
		figure._process(0.03)
		biggest = maxf(biggest, figure.swing_amount())
	_check(biggest > 0.5, "歩くと足を振る")
	figure.moving = false
	for i in range(60):
		figure._process(0.03)
	_check(figure.swing_amount() < 0.01, "止まると足がそろう")
	var lantern: Node3D = player._lantern
	_check(lantern.get_parent() == figure.right_hand, "ランタンは右手に持っている")
	player.set_night(1.0)
	_check(lantern.visible and figure.holding_lantern, "夜はランタンを手に持ってともす")
	player.set_night(0.0)
	_check(not lantern.visible and not figure.holding_lantern, "昼はしまう")
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player._process(0.016)
	_check(not figure.moving, "市場を開いて止まっている間は歩かない")
	player.set_physics_process(true)

func _test_ground() -> void:
	print("地面の作り込み")
	var ground: Node3D = main.get_node("Ground")
	var player = main.get_node("Player")
	var f = main.world.forest
	var w = main.world

	# 曲がる世界: 中心は下がらず、遠いほど下がる。奥行きのほうが強く曲がる
	_check(WorldMaterial.drop(0, 0) == 0.0, "カメラが見ている場所は下がらない")
	_check(WorldMaterial.drop(0, 40) > WorldMaterial.drop(0, 20) and WorldMaterial.drop(0, 20) > 0.0, "遠いほど下がる")
	_check(WorldMaterial.drop(0, 30) > WorldMaterial.drop(30, 0), "東西より奥行きのほうが強く曲がる")
	_check(WorldMaterial.drop(3, 3) < 0.05, "足元の近くはほとんど曲がらない(小屋や畑の形が崩れない)")
	var opaque := WorldMaterial.new(Color.RED)
	var clear := WorldMaterial.new(Color(1, 0, 0, 0.5))
	_check(opaque.shader != clear.shader and clear.shader.code.contains("ALPHA") and not opaque.shader.code.contains("ALPHA"), "半透明の色だけ半透明のシェーダーになる")
	_check(WorldMaterial.new(Color.BLUE).shader == opaque.shader, "同じ種類の材質はシェーダーを使い回す")
	opaque.albedo_color = Color(1, 0, 0, 0.5)
	_check(opaque.shader == clear.shader, "あとから半透明にしても切り替わる")
	var unlit := WorldMaterial.new(Color.RED, true)
	_check(unlit.shader.code.contains("unshaded") and not unlit.shader.code.contains("diffuse_toon"), "光を受けない材質はトゥーンにしない")

	# 長い帯は頂点があるので曲がる
	var strip := main.get_node("Ground").get_child(2) as MeshInstance3D
	_check((strip.mesh as PlaneMesh).subdivide_width >= 40, "グリッドの長い帯は細かく分かれている(曲がれる)")

	# 起伏は土地の外だけ
	var flat := true
	for p in [Vector2(0, 0), Vector2(49, 49), Vector2(0, 54), Vector2(78, 78), Vector2(-78, 0)]:
		flat = flat and is_equal_approx(ground.height_at(p.x, p.y), -0.02)
	_check(flat, "土地・市場・歩ける範囲は平ら")
	_check(ground.height_at(200, 0) > 5.0 and ground.height_at(0, -200) > 5.0, "外には丘がある")
	_check(ground.height_at(170, 30) != ground.height_at(170, 110), "丘の高さは場所で変わる(起伏がある)")
	_check(player.WALK_LIMIT < ground.HILL_START, "歩ける範囲は丘の手前まで")
	_check(ground.get_child(0).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "丘は土地に影を落とさない")

	# 土地の外の森
	var firs: MultiMesh = ground._firs.multimesh
	var leaves: MultiMesh = ground._broadleaves.multimesh
	_check(firs.instance_count > 200 and leaves.instance_count > 150, "丘に針葉樹と広葉樹が生えている(%d本・%d本)" % [firs.instance_count, leaves.instance_count])
	var inside := 0
	var floating := 0
	for part in [ground._firs, ground._broadleaves]:
		for t in part.get_meta("base"):
			var o: Vector3 = t.origin
			if maxf(absf(o.x), absf(o.z)) <= player.WALK_LIMIT:
				inside += 1
			if absf(o.y - ground.height_at(o.x, o.z)) > 0.5:
				floating += 1
	_check(inside == 0, "歩ける範囲の中には生えていない(%d本)" % inside)
	_check(floating == 0, "丘の地面に立っている(%d本が浮いている)" % floating)
	_check(ground._firs.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "森は土地に影を落とさない")
	var forest_season: String = main.world.forest.season
	main.world.forest.set_season("autumn")
	var autumn_leaf: Color = ground._leaf_mat.albedo_color
	main.world.forest.set_season("summer")
	_check(ground._leaf_mat.albedo_color != autumn_leaf and ground._fir_mat.albedo_color == ground.FIR_COLOR, "広葉樹は季節で色が変わり、針葉樹は変わらない")
	main.world.forest.set_season("winter")
	_check(ground._fir_mat.albedo_color == ground.FIR_COLOR_WINTER and ground.GROUND.winter.grass.r > ground.GROUND.winter.grass.b, "冬は雪の色が暖かめで、針葉樹の色が少し明るい")
	_check(ground._firs.visible and not ground._broadleaves.visible, "冬は広葉樹が葉を落として、針葉樹だけになる")
	main.world.forest.set_season(forest_season)
	_check(ground.get_child(1).layers == Look.GROUND_LAYER, "地面は部屋の明かりを受けないレイヤーにある")

	# 歩ける範囲の外へは出られない
	player.global_position = Vector3(500, 0, -500)
	player._physics_process(0.016)
	_check(player.global_position.x == player.WALK_LIMIT and player.global_position.z == -player.WALK_LIMIT, "歩いて丘へは入れない")
	player.global_position = Vector3.ZERO

	# 草の株と花
	f.set_season("summer")
	_check(ground._tufts.visible and ground._flowers.visible, "夏は草の株と花がある")
	_check(ground._tufts.multimesh.instance_count == ground.TUFT_COUNT, "草の株が土地に散らばっている")
	f.set_season("autumn")
	_check(ground._tufts.visible and not ground._flowers.visible, "秋は花が終わる")
	f.set_season("winter")
	_check(not ground._tufts.visible and not ground._flowers.visible, "冬は雪の下")
	f.set_season("summer")

	# 区画・池・小屋の上には生えない
	var first: Transform3D = ground._tufts.get_meta("base")[0]
	var pos := Vector2(first.origin.x, first.origin.z)
	var plots_before: Array = w.land.plots.duplicate()
	w.land.plots = []
	w.land.changed.emit()
	var before: int = ground.hidden_count()
	_check(ground._tufts.get_meta("hidden")[0] == 0, "はじめは株が見えている")
	w.land.plots.append(w.land.plot_center(pos))
	w.land.changed.emit()
	_check(ground._tufts.get_meta("hidden")[0] == 1 and ground.hidden_count() > before, "区画を置くと、その上の株が隠れる")
	w.land.plots = []
	w.land.changed.emit()
	_check(ground._tufts.get_meta("hidden")[0] == 0 and ground.hidden_count() == before, "区画を取り消すと、また生える")
	w.land.pond = pos
	w.land.changed.emit()
	_check(ground._tufts.get_meta("hidden")[0] == 1, "池の上にも生えない")
	w.land.pond = null
	var c = w.cabin
	var site_before = c.site
	c.site = pos
	c.changed.emit()
	_check(ground._tufts.get_meta("hidden")[0] == 1, "小屋の下にも生えない")
	c.site = site_before
	w.land.plots = plots_before
	c.changed.emit()
	w.land.changed.emit()

func _test_3d_market_and_pickups() -> void:
	print("市場と落ちた種")
	var w = main.world
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	_check(main.get_node("Market").get_child_count() > 0, "南の境界の外に市場の屋台がある")
	player.global_position = Vector3(0, 0, 0)
	main._toggle_shop()
	_check(not hud.is_shop_open(), "市場から遠いと開かない")
	player.global_position = Vector3(0, 0, 54)
	main._toggle_shop()
	_check(hud.is_shop_open() and not player.is_physics_processing(), "市場の前で B を押すと開き、そのあいだは歩かない")
	var money: int = w.market.money
	main._on_shop_action("birch_seed")
	_check(w.market.money == money - 60, "画面から白樺の種を買える")
	w.forest.produce.apple = 4
	main._on_shop_action("sell_apple")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(w.market.money == money - 60 + 60 and w.forest.produce.apple == 0, "画面からリンゴを売れる")
	main._on_shop_action("close")
	_check(not hud.is_shop_open() and player.is_physics_processing(), "閉じるとまた歩ける")

	var pickups: Node3D = main.get_node("Pickups")
	w.forest.pickups.append({"pos": Vector2(5, 5), "species": "birch", "amount": 5})
	w.forest.changed.emit()
	_check(pickups.get_child_count() == 1, "落ちている種が地面に出る")
	var seeds: int = w.forest.seeds.birch
	player.global_position = Vector3(5.5, 0, 5)
	main._collect_pickups()
	_check(pickups.get_child_count() == 0 and w.forest.seeds.birch == seeds + 5, "近づくと拾えて、地面から消える")

func _test_3d_garden() -> void:
	print("畑の野菜")
	var w = main.world
	var g = w.garden
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	var view: Node3D = main.get_node("Garden")
	w.forest.today_event = "birds"
	w.forest.last_day = w.forest.today()
	w.forest.set_season("autumn")
	player.global_position = Vector3(1, 0, 1)
	main._toggle_plot()
	_check(view.part_count() == 0 and main.plot_line() != "", "空きの区画: 野菜はなく、足元の様子が HUD に出る")

	# 区画の上の SPACE は、木を植えずに野菜をまく
	var trees: int = w.forest.trees.size()
	g.seeds.radish = 1
	main._on_plant_tree(main.player_pos())
	_check(g.crops.size() == 1 and w.forest.trees.size() == trees, "区画の上で SPACE を押すと、木ではなく選んだ野菜をまく")
	_check(view.part_count() == 12, "野菜は 3 列 × 4 株で並ぶ")
	_check(view.get_child_count() == 1, "同じ形・同じ色の株は 1 つにまとめて描く(レビュー M1)")
	var small: Vector3 = view.parts()[0].transform.basis.get_scale()
	main._water()
	_check(view.part_count() == 13 and view.parts()[0].what == "wet", "水をあげると土が濡れた色になる")
	w.forest.advance_years(3.0)
	_check(view.part_count() == 1 + 12 + 12, "先送りプレビューで、育った姿(実)が見える")
	w.forest.reset_preview()
	_check(view.part_count() == 13, "プレビューをやめると今日の姿に戻る")

	var c: Dictionary = g.crop_at(main.player_pos())
	c.sown_day -= 3
	c.water_days = 4
	g.changed.emit()
	_check(view.part_count() == 1 + 12 + 12, "収穫できると、株ごとに実が見える")
	_check(view.get_child_count() == 3, "濡れた土・葉・実の 3 つにまとめて描く")
	_check(view.parts()[1].what == "leaf" and view.parts()[1].transform.basis.get_scale().x > small.x, "育つと葉が大きくなる")
	_check(main.plot_line().contains("あと3日で傷む"), "HUD に傷むまでの日数が出る")
	var fruit_before: Color = view.parts()[2].color
	c.sown_day -= 8
	g.changed.emit()
	_check(main.plot_line().contains("傷みはじめた"), "傷むと HUD が変わる")
	_check(view.parts()[2].what == "fruit" and view.parts()[2].color != fruit_before, "傷むと実の色が変わる")
	var fruit_drawn := view.get_children().filter(func(n): return n.multimesh.mesh == view.parts()[2].mesh and n.material_override.albedo_color == view.parts()[2].color)
	_check(fruit_drawn.size() == 1 and fruit_drawn[0].multimesh.instance_count == 12, "傷んだ実は、傷んだ色で 12 個描いている")
	var drawn_before: Node = view.get_child(0)
	w.forest.changed.emit()
	_check(view.get_child(0) == drawn_before and not drawn_before.is_queued_for_deletion(), "木が変わっただけ(forest.changed)では、畑を作り直さない(レビュー M2)")
	w.forest.calendar_changed.emit()
	_check(drawn_before.is_queued_for_deletion() and view.part_count() == 25, "日付・季節が変わると作り直す")
	main._harvest()
	_check(g.produce.radish == 3 and main.get_node("HUD")._message.contains("半分"), "傷んだ野菜は半分だけ採れて、そう知らせる")
	g.produce.radish = 0
	g.seeds.radish = 1
	main._on_plant_tree(main.player_pos())
	main._water()
	c = g.crop_at(main.player_pos())
	c.sown_day -= 3
	c.water_days = 4
	g.changed.emit()
	main._harvest()
	_check(g.produce.radish == 6 and view.part_count() == 0 and view.get_child_count() == 0, "E で収穫でき、区画は空きに戻る")

	# 荒らされた区画の見た目(2026-12-03): かじられた株は茎だけ・食べ尽くされた跡・掘り返された跡
	var whats := func(): return view.parts().map(func(x): return x.what)
	g.seeds.radish = 1
	main._on_plant_tree(main.player_pos())
	c = g.crop_at(main.player_pos())
	g.bite(c, "hare")
	_check(whats.call().count("stub") == 4 and whats.call().count("leaf") == 8, "1 回かじられると 12 株のうち 4 株が茎だけになる")
	var stubs_first: Array = view.bitten_spots(c)
	g.bite(c, "hare")
	_check(whats.call().count("stub") == 8 and view.bitten_spots(c).slice(0, 4) == stubs_first, "2 回目は 8 株(前にかじられた株はそのまま)")
	_check(main.plot_line().contains("かじられた"), "HUD にかじられたことが出る")
	g.bite(c, "hare")
	_check(g.crop_at(main.player_pos()).is_empty() and whats.call().count("stub") == 12 and view.part_count() == 12, "食べ尽くされると、12 株とも茎だけが残る")
	_check(main.plot_line() == "足元の区画: 空き・%sに食べ尽くされた跡(SPACE でまく)" % w.wildlife.SPECIES.hare.name, "HUD に誰に荒らされたかが出る: " + main.plot_line())
	g.seeds.radish = 1
	main._on_plant_tree(main.player_pos())
	_check(whats.call().count("stub") == 0 and whats.call().count("leaf") == 12, "まき直すと跡は消える")
	g.dig_up(g.crop_at(main.player_pos()), "boar")
	var dug: Array = whats.call()
	_check(dug.count("turned") == 1 and dug.count("clod") == view.CLODS and dug.count("scrap") == view.SCRAPS and dug.count("leaf") == 0, "掘り返されると、土がめくれて塊と葉が転がる")
	_check(main.plot_line() == "足元の区画: 空き・%sに掘り返された跡(SPACE でまく)" % w.wildlife.SPECIES.boar.name, "HUD に掘り返されたことが出る: " + main.plot_line())
	var turned_node := view.get_children().filter(func(n): return n.material_override.albedo_color == view.TURNED)
	_check(turned_node.size() == 1 and turned_node[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "めくれた土は影を落とさない平たい板")
	var keep_day: String = w.forest.today()
	w.time.shift_days(g.SCAR_DAYS)
	w.forest.calendar_changed.emit()
	_check(view.part_count() == 0 and main.plot_line() == "足元の区画: 空き(SPACE でまく)", "%d 日たつと跡は消える" % g.SCAR_DAYS)
	w.time.set_today(keep_day)
	g.scars.clear()
	g.changed.emit()

	# 市場の画面の行: 持っている野菜だけ売る行が出る
	var has_row := func(id): return main.shop_rows().any(func(r): return r.id == id)
	_check(has_row.call("sell_radish") and not has_row.call("sell_garlic"), "持っている野菜だけ、売る行が出る")
	player.global_position = Vector3(0, 0, 54)
	main._toggle_shop()
	var money: int = w.market.money
	main._on_shop_action("sell_radish")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(w.market.money == money + 240 and g.produce.radish == 0, "画面から野菜を売れる")
	_check(not has_row.call("sell_radish"), "売り切ると、売る行が消える")
	main._on_shop_action("garlic_seed")
	_check(g.seeds.garlic == 1 and w.market.money == money + 240 - 250, "画面から野菜の種を買える")
	main._on_shop_action("close")

	# Z は足元の野菜を先に抜く。区画を取り消せないこと
	player.global_position = Vector3(1, 0, 1)
	g.seeds.garlic = 1
	main.selected_crop = "garlic"
	main._on_plant_tree(main.player_pos())
	_check(g.crop_at(main.player_pos()).kind == "garlic", "選んだ野菜(ニンニク)をまける")
	main._toggle_plot()
	_check(w.land.plot_at(main.player_pos()) != null, "野菜が育っている区画は F で取り消せない")
	main._remove()
	_check(g.crops.is_empty(), "Z で足元の野菜を抜ける")
	main._toggle_plot()
	_check(w.land.plot_at(main.player_pos()) == null, "空きになれば F で取り消せる")
	_check(hud.is_shop_open() == false, "市場の画面は閉じたまま")

func _test_3d_cabin() -> void:
	print("小屋")
	var c = main.world.cabin
	var player = main.get_node("Player")
	var view: Node3D = main.get_node("Cabin")
	var pieces := func() -> int: return view.get_child(0).get_child_count() if view.get_child_count() > 0 else 0
	_check(view.get_child_count() == 0 and main.cabin_line().contains("H で足元"), "はじめは何も建っていない")
	player.global_position = Vector3(20, 0, 20)
	main._cabin_action()
	_check(c.site == Vector2(20, 20) and pieces.call() == 8, "H で足元に場所を決めると、杭 4 本と縄 4 本が立つ")
	player.global_position = Vector3(20, 0, 22.5)
	main._remove()
	_check(c.site == null and view.get_child_count() == 0, "作業を始める前なら Z で取り消せる")
	player.global_position = Vector3(20, 0, 20)
	main._cabin_action()
	player.global_position = Vector3(20, 0, 22.5)
	c.materials.log = 29

	var counts := []
	for i in range(c.total_days()):
		c.last_worked = ""
		main._cabin_action()
		counts.append(pieces.call())
	print("    作業の日ごとの部品の数: ", counts)
	_check(c.is_complete() and c.materials.log == 0, "7 日作業すると完成し、丸太 29 本を使う")
	_check(counts[0] == 2 and counts[1] == 5, "基礎: 1 日目は長い辺の土台、2 日目で四辺の土台と床")
	_check(counts[2] == 10 and counts[3] == 10, "壁 1〜2 日目: 土台の上に壁 5 枚(ドアの開口を空ける)")
	_check(counts[4] > counts[3], "壁 3 日目: ドアの上の壁とドア・窓が付く")
	_check(counts[5] > counts[4], "屋根 1 日目: 垂木が付く")
	_check(counts[6] < counts[5] and main.cabin_line().contains("完成"), "屋根 2 日目: 垂木が屋根に変わって完成")
	var walls: MeshInstance3D = view.get_child(0).get_child(5)
	_check(walls.scale.y > 2.0, "できあがりの壁は 2m を超える")
	_check(view.get_child(0).has_node("Collider"), "壁ができると当たり判定が付く")
	_check(main.cabin_line().contains("苗づくり"), "完成すると苗づくりの案内が出る")

	# 苗づくりと、窓辺の鉢の見た目
	var sl = main.world.seedlings
	var g = main.world.garden
	var done: int = pieces.call()
	main.selected_crop = "tomato"
	g.seeds.tomato = 1
	main._cabin_action()
	_check(sl.pots.size() == 1 and pieces.call() == done + 3, "H で鉢にまくと、棚と鉢と芽が見える")
	_check(main.cabin_line().contains("あと5日") and main.cabin_line().contains("世話は済んだ"), "HUD に残りの日数が出る")
	sl.pots[0].sown_day -= 5
	sl.pots[0].water_days = 6
	sl.changed.emit()
	_check(main.cabin_line().contains("H で受け取る"), "育つと受け取る案内が出る")
	main._cabin_action()
	_check(sl.ready.tomato == 1 and pieces.call() == done, "H で受け取ると、鉢が片づく")
	main.selected_crop = "radish"

	# 苗を売る行と、畑に植える
	_check(main.shop_rows().any(func(r): return r.id == "sell_seedling_tomato" and r.text.contains("トマトの苗 1鉢")), "育った苗は市場で売れる")
	main.world.forest.set_season("spring")
	player.global_position = Vector3(30, 0, -30)
	main._toggle_plot()
	main.selected_crop = "tomato"
	main._on_plant_tree(main.player_pos())
	_check(sl.ready.tomato == 0 and g.crop_at(main.player_pos()).kind == "tomato", "苗があれば、SPACE で苗を植える")
	_check(g.days_left(g.crop_at(main.player_pos())) == 5, "苗から植えると 2 日早い")
	main._on_plant_tree(main.player_pos())
	g.remove_at(main.player_pos())
	main._on_plant_tree(main.player_pos())
	_check(g.crops.is_empty() and main.get_node("HUD")._message.contains("苗から育てる"), "苗がないとトマトはまけない")
	main._toggle_plot()
	main.selected_crop = "radish"

	# 冬の地面
	main.world.forest.set_season("winter")
	var f = main.world.forest
	f.saplings.birch = 1
	f.seeds.apple = 1
	var trees_before: int = f.trees.size()
	main.selected_form = "sapling"
	main.selected_species = "birch"
	main._on_plant_tree(Vector2(40, -40))
	_check(f.trees.size() == trees_before and main.get_node("HUD")._message.contains("凍って"), "冬は苗木を植えられない")
	main.selected_form = "seed"
	main.selected_species = "apple"
	main._on_plant_tree(Vector2(40, -40))
	_check(f.trees.size() == trees_before and f.seeds.apple == 1, "冬はリンゴの種をまけない")
	f.seeds.birch = 1
	main.selected_species = "birch"
	main._on_plant_tree(Vector2(40, -40))
	_check(f.trees.size() == trees_before + 1, "冬でも白樺の種はまける")
	f.remove_nearest(Vector2(40, -40), 2.0)
	f.set_season("autumn")
	player.global_position = Vector3(20, 0, 20)
	main.world.forest.seeds.birch = 3
	var n: int = main.world.forest.trees.size()
	main._on_plant_tree(main.player_pos())
	_check(main.world.forest.trees.size() == n, "小屋の場所には木を植えられない")
	player.global_position = Vector3(20, 0, 23)

func _test_3d_cabin_collision() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var at_wall := Transform3D(Basis.IDENTITY, Vector3(21.2, 0, 23))
	var at_door := Transform3D(Basis.IDENTITY, Vector3(20, 0, 23))
	var indoors := Transform3D(Basis.IDENTITY, Vector3(20, 0, 20))
	_check(player.test_move(at_wall, Vector3(0, 0, -3)), "南の壁には歩いてぶつかる(通り抜けられない)")
	_check(not player.test_move(at_door, Vector3(5, 0, 0)), "小屋の外は歩ける")
	_check(not player.test_move(at_door, Vector3(0, 0, -2.5)), "南のドアからは中へ入れる")
	_check(not player.test_move(indoors, Vector3(0, 0, 3)), "中からドアを通って外へ出られる")
	_check(player.test_move(indoors, Vector3(3, 0, 0)) and player.test_move(indoors, Vector3(-3, 0, 0)), "中からは東西の壁にぶつかる")
	_check(player.test_move(indoors, Vector3(0, 0, -3)), "中からは北の壁にぶつかる")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(19.1, 0, 20)), Vector3(0, 0, 1)), "ベッドにぶつかる(上に乗れない)")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(22.4, 0, 19.6)), Vector3(0, 0, -1)), "ストーブにぶつかる")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(21.3, 0, 20.2)), Vector3(0, 0, 1)), "テーブルにぶつかる")
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(22.4, 0, 19.4)), Vector3(0, 0, 0.5)), "ストーブの南は空いている")
	_test_cabin_inside()
	_test_furniture()
	_test_chop_view()
	_test_table_view()
	_test_work_motions()
	_test_wildlife_view()
	_test_visitor_view()
	_test_closeness_view()
	_test_hint_panel()
	_test_hive_view()
	_test_fruit_view()
	_test_sound_view()

# 小屋の増築と家具: 市場で頼む → 西の外で H で建てる → 西の部屋・かまど・家具・揺り椅子
func _test_extension_view() -> void:
	print("小屋の増築")
	var w = main.world
	var c = w.cabin
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var view = main.get_node("Cabin")
	var m = w.market
	_check(c.is_complete() and c.site == Vector2(20, 20), "完成した小屋が (20, 20) にある")
	# 西をあけておく(ほかのテストの物がかからないように)
	w.land.plots = w.land.plots.filter(func(p): return not c.ext_rect().grow(2.0).has_point(p))
	w.forest.trees = w.forest.trees.filter(func(t): return not c.ext_rect().grow(1.0).has_point(t.pos))
	m.money = 50000
	main._panel = "market"
	main.market_panel._buy_page = main.market_panel.BUY_PAGES.map(func(p): return p.name).find("小屋")
	var rows: Array = main.visible_shop_rows()
	_check(rows.any(func(r): return r.text.contains("小屋の増築")) and rows.any(func(r): return r.text.contains("揺り椅子")), "市場の「小屋」のページに増築と家具が並ぶ")
	main._on_shop_action("furniture_rug")
	_check(hud._message.contains("増築した部屋に置く"), "増築の前は家具を買えない")
	main._on_shop_action("cabin_extension")
	_check(c.ext_building() and hud._message.contains("西に杭が立った"), "増築を頼む: " + hud._message)
	_check(main.visible_shop_rows().any(func(r): return r.text.begins_with("済: 小屋の増築")), "頼んだら「済」になる")
	var ext: Node3D = view.find_child("Extension", true, false)
	_check(ext != null and ext.get_child_count() == 7, "西に杭 4 本と縄 3 本が立つ")
	c.materials.log = 20
	player.global_position = Vector3(13.0, 0, 20.0)
	_check(main.cabin_line().contains("小屋の増築: 基礎"), "HUD に増築の段階が出る")
	var counts := []
	for i in range(4):
		c.ext_last_worked = ""
		main._cabin_action()
		ext = view.find_child("Extension", true, false)
		counts.append(ext.get_child_count())
	print("    増築の日ごとの部品の数: ", counts)
	_check(c.has_extension() and hud._message.contains("増築ができた"), "西の外で H を 4 日押すと増築ができる")
	_check(counts[1] < counts[2] and view.find_child("ExtRoof", true, false) != null, "壁が建ち、最後に屋根がかかる")
	_check(view.find_child("Kamado", true, false) != null, "西の部屋にかまどがある")
	# 家具を買う
	for id in c.FURNITURE:
		main._on_shop_action("furniture_" + id)
	_check(c.furniture.size() == 5 and m.money == 50000 - 8000 - 11200, "家具を 5 つ買った")
	for name in ["Shelf", "RockingChair", "FloorLamp", "WallClock", "Rug"]:
		_check(view.find_child(name, true, false) != null, "%s が西の部屋に見える" % name)
	var keep_stock: Dictionary = w.kitchen.stock.duplicate()
	for id in w.kitchen.stock:
		w.kitchen.stock[id] = 0
	w.kitchen.stock.jam = 10
	w.kitchen.changed.emit()
	_check(view.find_children("*ShelfJar*", "", true, false).size() == 10, "棚に保存食の瓶が並ぶ(%d)" % view.find_children("*ShelfJar*", "", true, false).size())
	w.kitchen.stock = keep_stock
	w.kitchen.changed.emit()
	# 時計の針は今の時刻
	var t: Dictionary = Time.get_time_dict_from_system()
	var minute_hand: Node3D = view._clock_hands[1]
	_check(absf(wrapf(minute_hand.rotation.z + (float(t.minute) + float(t.second) / 60.0) / 60.0 * TAU, -PI, PI)) < 0.05, "時計の分針が今の時刻を指す")
	# かまど: 2 つ目の鍋
	player.global_position = Vector3(20 + c.KAMADO_OFFSET.x + 0.2, 0, 20 + c.KAMADO_OFFSET.y + 0.7)
	main._cabin_action()
	_check(main._panel == "kitchen" and w.kitchen.active == 1 and main.shop_title().begins_with("かまど"), "かまどの前で H: かまどの鍋の画面")
	main._close_shop()
	# 揺り椅子
	player.global_position = Vector3(20 + c.CHAIR_OFFSET.x + 0.3, 0, 20 + c.CHAIR_OFFSET.y)
	main._cabin_action()
	_check(main._panel == "chair" and player._rocking and view._rocking, "揺り椅子のそばで H: 座って揺れる")
	player._process(0.5)
	view._process(0.5)
	_check(absf(view._chair.rotation.x) > 0.01 and absf(player._body.rotation.x) > 0.01, "椅子と体が揺れる")
	main._close_shop()
	_check(not player._rocking and player._body.rotation.x == 0.0 and view._chair.rotation.x == 0.0, "立つと揺れが止まる")
	player._pose.custom_step(10.0)
	# 鉢が 12 まで
	_check(w.seedlings.max_pots() == 12, "窓辺の鉢は 12 まで")

func _test_extension_collision() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var main_room := Transform3D(Basis.IDENTITY, Vector3(19.5, 0, 19.7))  # 出入り口(z 19.3〜20.1)の正面。大きいベッドと子どものベッドのあいだ
	_check(not player.test_move(main_room, Vector3(-3.0, 0, 0)), "母屋から出入り口を通って西の部屋へ歩ける")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(19.0, 0, 21.0)), Vector3(-3.0, 0, 0)), "出入り口のほかは、母屋の西の壁にぶつかる")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(15.5, 0, 20.0)), Vector3(-3.0, 0, 0)), "西の部屋の西の壁にぶつかる")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(13.0, 0, 20.0)), Vector3(3.0, 0, 0)), "外から西の部屋には入れない")
	_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(14.55, 0, 19.3)), Vector3(0, 0, -1)), "かまどにぶつかる")

func _test_cabin_inside() -> void:
	print("小屋の中")
	var player: CharacterBody3D = main.get_node("Player")
	var view: Node3D = main.get_node("Cabin")
	var c = main.world.cabin
	var spot: Node3D = view.get_child(0)
	var room: Node3D = spot.get_node("Interior")
	var roof: MeshInstance3D = view._cut_pieces.filter(func(n): return n.mesh is PrismMesh)[0]
	var sl = main.world.seedlings
	var shows := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var hides := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_check(room.get_child_count() >= 15, "部屋にベッド・ストーブ・テーブルなどがある(%d 個)" % room.get_child_count())

	# 外: 屋根が見え、部屋の明かりは消えている
	player.global_position = Vector3(20, 0, 30)
	view._process(0.1)
	_check(roof.cast_shadow == shows and view._inside_pieces.all(func(n): return not n.visible), "外にいると屋根が見え、部屋の明かりは消えている")
	view._process(10.0)
	_check(view._door_hinge.rotation.y == 0.0, "離れているとドアは閉まっている")

	# ドアの前に来ると開く
	player.global_position = Vector3(20, 0, 22.5)
	view._process(10.0)
	_check(is_equal_approx(view._door_hinge.rotation.y, view.DOOR_OPEN_ANGLE), "近づくとドアが開く")
	_check(not c.is_inside(player.ground_pos()) and roof.cast_shadow == shows, "ドアの前はまだ外")

	# 中に入る: 屋根と南の壁を見せず、カメラが寄る
	var far_dist: float = player.view_distance()
	player.global_position = Vector3(20, 0, 20)
	view._process(0.1)
	_check(c.is_inside(player.ground_pos()), "ドアを入ると中にいる")
	_check(view._cut_pieces.size() >= 6 and view._cut_pieces.all(func(n): return n.cast_shadow == hides), "中では屋根と南の壁を見せない(影だけ落とす)")
	_check(view._inside_pieces.all(func(n): return n.visible), "中では部屋の明かりと腰の高さの壁を見せる")
	_check(player.view_distance() == player.INDOOR_CAM_DIST and player.view_distance() < far_dist, "中ではカメラが寄る")
	player._process(10.0)
	_check(is_equal_approx(player.get_node("Body").position.y, view.FLOOR_Y), "体が床の高さに上がる")

	# 中でのズームは外の距離を変えない
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	player._unhandled_input(wheel)
	_check(player.view_distance() > player.INDOOR_CAM_DIST and player._cam_dist == far_dist, "中のズームは外の距離を変えない")

	# 中で苗づくりができる。見た目を作り直しても中のまま
	main.selected_crop = "cucumber"
	main.world.garden.seeds.cucumber = 1
	var pots: int = sl.pots.size()
	main._cabin_action()
	_check(sl.pots.size() == pots + 1, "中からも H で苗づくりができる")
	var roof2: MeshInstance3D = view._cut_pieces.filter(func(n): return n.mesh is PrismMesh)[0]
	_check(roof2.cast_shadow == hides and view._inside_pieces.all(func(n): return n.visible), "作り直しても中の見え方のまま")
	sl.pots.clear()
	sl.changed.emit()
	main.selected_crop = "radish"

	# 夜の明かりと一緒に動いても大丈夫
	view.set_night(1.0)
	_check(view._lamp_light.visible, "中にいても夜の軒の明かりはつく")
	view.set_night(0.0)

	# 外へ出ると戻る
	player.global_position = Vector3(20, 0, 23)
	view._process(0.1)
	_check(view._cut_pieces.all(func(n): return n.cast_shadow == shows), "外へ出ると屋根と南の壁が戻る")
	_check(view._inside_pieces.all(func(n): return not n.visible), "外へ出ると部屋の明かりが消える")
	_check(player.view_distance() == far_dist, "外へ出るとカメラが元の距離に戻る")
	player._process(10.0)
	_check(player.get_node("Body").position.y == 0.0, "体が地面の高さに戻る")

# 訪問者を開けた場所で待たせる(当たり判定が物理サーバーに入るのを、次の段階まで待つ)
# たぬきを決まった場所に立たせる(当たり判定が物理サーバーに入るのを待って、次のフレームで確かめる)
const TANUKI_AT := Vector2(-40, -20)
func _prepare_animal_collision() -> void:
	var view = main.get_node("Wildlife")
	view._timer = -1000.0  # 確かめ終わるまで、数を見直して消さないように
	view._spawn("tanuki")
	var a: Dictionary = view._animals.back()
	a.pos = TANUKI_AT
	a.home = TANUKI_AT
	a.mode = "idle"
	a.wait = 9999.0
	view._place_body(a)

func _test_animal_collision() -> void:
	print("生き物の当たり判定")
	var view = main.get_node("Wildlife")
	var player: CharacterBody3D = main.get_node("Player")
	var south := Transform3D(Basis.IDENTITY, Vector3(TANUKI_AT.x, 0, TANUKI_AT.y + 1.5))
	_check(player.test_move(south, Vector3(0, 0, -1.5)), "たぬきに追いついても、すり抜けない")
	_check(not player.test_move(south, Vector3(1.2, 0, 0)), "たぬきの横は歩ける")
	view._remove_one("tanuki")
	view._timer = 0.0

func _prepare_visitor_collision() -> void:
	var w = main.world
	var view: Node3D = main.get_node("Visitor")
	var player: CharacterBody3D = main.get_node("Player")
	w.forest.trees.clear()
	player.global_position = Vector3(-30, 0, -35)
	w.visitors.visit = {"day": w.forest.day_number(), "who": "nina", "kind": "chat", "done": false, "line": 0}
	view.sync_visit()
	_check(view._solid_shape.disabled, "歩いているあいだは当たり判定がない(プレイヤーを押さない)")
	for _i in range(600):
		if view.state() == "wait":
			break
		view.step(0.1)
	_check(view.state() == "wait" and not view._solid_shape.disabled, "待っているあいだは当たり判定がある")
	_prepare_tree_collision()

# 離れた場所に、育った木・幹のない苗木・種を置く(当たり判定が物理サーバーに入るのを、次の段階まで待つ)
func _prepare_tree_collision() -> void:
	var f = main.world.forest
	var view: Node3D = main.get_node("Trees")
	var add := func(at: Vector2, form: String, age: float, sprouts := true) -> void:
		f.trees.append({"pos": at, "species": "birch", "form": form, "planted_at": f._now(), "start_age": age, "sprouts": sprouts, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	add.call(Vector2(30, -30), "sapling", 30.0)
	add.call(Vector2(36, -30), "sapling", 0.2)
	add.call(Vector2(42, -30), "seed", 0.0, true)
	f.changed.emit()
	print("木の当たり判定(準備)")
	_check(not view._items[0].trunk_body.disabled and view._items[0].trunk.visible, "幹のある木には当たり判定がある")
	_check(view._items[1].trunk_body.disabled and not view._items[1].trunk.visible, "幹のない苗木にはない")
	_check(view._items[2].trunk_body.disabled, "種にはない")
	var old_r: float = view._items[0].trunk_body.shape.radius
	f.trees[0].start_age = 3.0
	view._layout()
	var young_r: float = view._items[0].trunk_body.shape.radius
	_check(young_r < old_r and young_r >= view.TRUNK_BODY_MIN, "若い木の当たり判定は細い(%.2fm → %.2fm)" % [young_r, old_r])
	f.trees[0].start_age = 30.0
	view._layout()
	_check(old_r < 0.45, "幹の判定は太すぎない(半径 %.2fm。葉の下は歩ける)" % old_r)
	# 足元にまいた種を G で 10 年先送りすると、幹がプレイヤーの体の中に現れる(2026-11-17 とむが遭遇: 押し込まれて足が地面に沈み、動けなくなった)。
	# 重なっているあいだは当たり判定を付けず、離れたら付ける
	var player: CharacterBody3D = main.get_node("Player")
	var keep: Vector3 = player.global_position
	player.global_position = Vector3(42, 0, -30)  # 種の真上に立つ
	f.advance_years(10.0)  # G
	_check(view._items[2].trunk.visible and view._items[2].trunk_body.disabled, "足元で育った幹は、重なっているあいだ当たり判定を付けない")
	player.global_position = Vector3(42, 0, -27)
	view._layout()
	_check(not view._items[2].trunk_body.disabled, "離れると当たり判定が付く")
	f.reset_preview()  # R
	_check(view._items[2].trunk_body.disabled, "今に戻すと種なので当たり判定はない")
	# 物に押されても、プレイヤーは地面(y = 0)から沈まない
	player.global_position = Vector3(-30, -0.7, -35)
	player._physics_process(1.0 / 60.0)
	_check(player.global_position.y == 0.0, "押し込まれて沈んでも、次の物理の段で地面の高さに戻る")
	player.global_position = keep

func _test_tree_collision() -> void:
	print("木の当たり判定")
	var player: CharacterBody3D = main.get_node("Player")
	var south := Transform3D(Basis.IDENTITY, Vector3(30, 0, -27))
	_check(player.test_move(south, Vector3(0, 0, -6)), "育った木は通り抜けられない")
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(30, 0, -27)), Vector3(1.5, 0, 0)), "木の横は歩ける")
	# 幹の 1m 横を通っても引っかからない(葉の下は歩ける)
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(31.2, 0, -27)), Vector3(0, 0, -6)), "幹の横を通り過ぎられる")
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(36, 0, -27)), Vector3(0, 0, -6)), "幹のない苗木は通り抜けられる")
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(42, 0, -27)), Vector3(0, 0, -6)), "種は通り抜けられる")
	# 伐ると判定も消える(次の段階で確かめる)
	var f = main.world.forest
	f.trees.remove_at(0)
	f.changed.emit()

func _test_market_collision() -> void:
	print("屋台の当たり判定")
	var player: CharacterBody3D = main.get_node("Player")
	var m = main.world.market
	var at := func(x: float, z: float) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(x, 0, z))
	_check(player.test_move(at.call(0.0, 52.0), Vector3(0, 0, 4)), "正面から売り台を通り抜けられない")
	_check(not player.test_move(at.call(0.0, 52.0), Vector3(0, 0, 2.3)), "売り台のすぐ前までは歩ける")
	_check(m.is_near(Vector2(0, 54.3)), "売り台の前に立つと、市場を開ける")
	_check(player.test_move(at.call(1.8, 58.5), Vector3(0, 0, -2)), "後ろの柱は通り抜けられない")
	_check(not player.test_move(at.call(0.0, 58.5), Vector3(0, 0, -2)), "後ろから屋根の下に入れる")
	_check(player.test_move(at.call(0.0, 56.5), Vector3(0, 0, -2)), "屋根の下からも、売り台は通り抜けられない")
	_check(not player.test_move(at.call(3.0, 52.0), Vector3(0, 0, 8)), "屋台の横は通れる")

func _test_tree_collision_gone() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	_check(not player.test_move(Transform3D(Basis.IDENTITY, Vector3(30, 0, -27)), Vector3(0, 0, -6)), "伐ると通れるようになる")

func _test_visitor_collision() -> void:
	print("待っている訪問者の当たり判定")
	var w = main.world
	var view: Node3D = main.get_node("Visitor")
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = view.ground_pos()
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y + 2.0))
	_check(player.test_move(south, Vector3(0, 0, -2.0)), "プレイヤーは待っている訪問者を通り抜けられない")
	_check(not player.test_move(south, Vector3(1.5, 0, 0)), "訪問者の横は歩ける")
	_check(view.can_talk(Vector2(at.x, at.y + 0.7)), "ぶつかるまで近づいても話せる")
	w.visitors.finish_chat()
	view.sync_visit()
	_check(view.state() == "leave" and view._solid_shape.disabled, "帰りはじめると当たり判定が消える")

func _test_visitor_collision_off() -> void:
	var view: Node3D = main.get_node("Visitor")
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = view.ground_pos()
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y + 2.0))
	_check(not player.test_move(south, Vector3(0, 0, -2.0)), "帰っているあいだは通り抜けられる(閉じ込められない)")

func _test_sound_view() -> void:
	print("音")
	var w = main.world
	var f = w.forest
	var audio: Node = main.get_node("Audio")
	var player: CharacterBody3D = main.get_node("Player")
	var figure: Node3D = player.get_node("Body/Figure")
	var saved_trees: Array = f.trees.duplicate()
	var noon := {"month": 10, "day": 15, "hour": 12, "minute": 0, "second": 0}
	f.trees.clear()
	f.set_season("autumn")
	f.today_event = "birds"
	f.last_day = f.today()
	w.clock.fixed_now = noon
	w.kitchen.pot = {}
	player.global_position = Vector3(-40, 0, -40)

	# 今は作業音だけ(2026-11-06 とむ)。自然音・足音・画面の音は止めてある
	_check(not audio.ambient_enabled and not audio.steps_enabled and not audio.ui_enabled, "はじめは作業音だけ")
	_check(audio.LOOPS.all(func(s): return not audio._loops[s].player.playing), "風・葉・川・雨・火は鳴っていない")
	audio.update_ambient()
	audio._process(1.0)
	_check(audio.LOOPS.all(func(s): return not audio._loops[s].player.playing and audio._loops[s].goal == 0.0), "時間がたっても鳴りださない")
	audio.last_played = ""
	audio.play("click")
	audio.play("open")
	audio.play("coin")
	_check(audio.last_played == "", "画面の音は鳴らない")
	audio.play("chop")
	_check(audio.last_played == "chop", "作業音は鳴る")
	audio.play("tree_fall")
	_check(audio.last_played == "tree_fall", "木が倒れる音も鳴る")
	audio.last_played = ""
	audio._process(1.0)
	_check(audio.last_played == "", "足音は鳴らない")

	# ここからは、止めている音も、切り替えれば正しく鳴ることを確かめる(あとで使う)
	audio.set_ambient_enabled(true)
	audio.steps_enabled = true
	audio.ui_enabled = true

	# 流し続ける音
	for sound in audio.LOOPS:
		var l: Dictionary = audio._loops[sound]
		_check(l.player.playing and l.player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s がくり返し鳴る" % sound)
	audio.brook_on = true
	audio.update_ambient()
	var loops: Dictionary = audio._loops
	_check(loops.wind.goal > 0.0, "風はいつも聞こえる")
	_check(loops.brook.goal > 0.0 and loops.brook.goal < loops.wind.goal, "川は遠くの音なので、風より小さい")
	audio.brook_on = false
	audio.update_ambient()
	_check(loops.brook.goal == 0.0, "川はずっとは聞こえない")
	# 聞こえる番と聞こえない番が交代する。聞こえない時間のほうが長い
	var on_time := 0.0
	var off_time := 0.0
	audio.brook_on = false
	audio._brook_timer = 0.0
	for _i in range(200):
		audio._update_brook(0.0)
		if audio.brook_on:
			on_time += audio._brook_timer
		else:
			off_time += audio._brook_timer
		audio._brook_timer = 0.0
	_check(on_time > 0.0 and off_time > on_time * 2.0, "川は聞こえない時間のほうが長い(%.0f 秒 / %.0f 秒)" % [on_time, off_time])
	audio.brook_on = true
	audio.update_ambient()
	audio._ambient_timer = 0.0
	audio._brook_timer = 100.0
	loops.brook.level = 0.0
	audio._process(1.0)
	_check(loops.brook.level > 0.0 and loops.brook.level < loops.brook.goal, "川はゆっくり聞こえてくる(%.3f)" % loops.brook.level)
	audio.brook_on = false
	audio.update_ambient()
	_check(loops.leaves.goal == 0.0, "まわりに木がないと葉の音はしない")
	_check(loops.rain.goal == 0.0 and loops.fire.goal == 0.0, "晴れていれば雨の音はなく、火の音もない")

	# 葉の音はまわりの木で変わる
	var tree := func(age: float, at: Vector2) -> void:
		f.trees.append({"pos": at, "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": age, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	tree.call(0.5, Vector2(-40, -38))
	_check(audio.leafy_trees_near(main.player_pos()) == 0, "小さな苗木は数えない")
	f.trees.clear()
	tree.call(20.0, Vector2(-40, -38))
	audio.update_ambient()
	var one: float = loops.leaves.goal
	_check(one > 0.0, "木のそばで葉の音がする")
	for i in range(5):
		tree.call(20.0, Vector2(-38 + i, -36))
	audio.update_ambient()
	_check(loops.leaves.goal > one, "木が多いと葉の音が大きい")
	var full: float = loops.leaves.goal
	f.trees.append({"pos": Vector2(40, 40), "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	audio.update_ambient()
	_check(loops.leaves.goal == full and audio.leafy_trees_near(Vector2(40, 40)) == 1, "遠くの木は聞こえない")
	f.set_season("winter")
	audio.update_ambient()
	_check(loops.leaves.goal == 0.0, "冬の白樺は葉がないので音がしない")
	var winter_wind: float = loops.wind.goal
	f.trees.append({"pos": Vector2(-40, -38), "species": "cedar", "form": "sapling", "planted_at": f._now(), "start_age": 40.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	audio.update_ambient()
	_check(loops.leaves.goal > 0.0, "冬でも杉の葉は鳴る")
	f.set_season("autumn")
	audio.update_ambient()
	_check(loops.wind.goal < winter_wind, "冬は風が強い")

	# 雨(冬の雪は音がしない)
	f.today_event = "rain"
	audio.update_ambient()
	_check(loops.rain.goal > 0.0, "雨の日は雨の音がする")
	var rainy_leaves: float = loops.leaves.goal
	f.today_event = "birds"
	audio.update_ambient()
	_check(rainy_leaves < loops.leaves.goal, "雨の日は葉の音が小さい")
	f.set_season("winter")
	f.today_event = "rain"
	audio.update_ambient()
	_check(loops.rain.goal == 0.0, "雪は音がしない")
	f.set_season("autumn")
	f.today_event = "birds"

	# 小屋の中
	var c = w.cabin
	player.global_position = Vector3(c.site.x, 0, c.site.y)
	var outdoor_wind: float = 0.16
	audio.update_ambient()
	_check(c.is_inside(main.player_pos()) and loops.wind.goal < outdoor_wind * 0.5, "小屋の中では外の音が小さい")
	_check(loops.fire.goal == 0.0, "鍋が空なら火の音はしない")
	w.kitchen.pot = {"recipe": "pickles", "start_day": f.day_number()}
	audio.update_ambient()
	_check(loops.fire.goal > 0.0, "仕込んでいると、小屋の中で火の音がする")
	player.global_position = Vector3(c.site.x, 0, c.site.y + 6)
	audio.update_ambient()
	_check(loops.fire.goal == 0.0, "小屋の外では火の音はしない")
	w.kitchen.pot = {"recipe": "jam", "start_day": f.day_number() - 1}
	player.global_position = Vector3(c.site.x, 0, c.site.y)
	audio.update_ambient()
	_check(loops.fire.goal == 0.0, "できあがった鍋は火が落ちているので音がしない")
	w.kitchen.pot = {}

	# 強さはゆっくり変わる
	audio._ambient_timer = 0.0  # 見直しで goal が書き換わらないように
	loops.rain.level = 0.0
	loops.rain.goal = 1.0
	audio._process(0.1)
	_check(loops.rain.level > 0.0 and loops.rain.level < 0.1, "急に大きくならない(%.2f)" % loops.rain.level)
	loops.rain.goal = 0.0
	audio._process(5.0)
	_check(loops.rain.level == 0.0, "ゆっくり消える")

	# 足音: 歩く場所で変わる
	var plot: Vector2 = w.land.plots[0] if not w.land.plots.is_empty() else Vector2.ZERO
	_check(audio.surface_at(Vector2(c.site.x, c.site.y)) == "step_wood", "小屋の中は床の音")
	if not w.land.plots.is_empty():
		_check(audio.surface_at(plot) == "step_soil", "区画の上は土の音")
	_check(audio.surface_at(Vector2(-47, -47)) == "step_grass", "ほかは草の音")
	player.global_position = Vector3(-47, 0, -47)
	player.velocity = Vector3.ZERO
	audio.last_played = ""
	audio._update_steps(1.0)
	_check(audio.last_played == "", "止まっているときは足音がしない")

	# 作業音: 道具が当たるときに鳴る
	for kind in ["water", "dig", "chop", "build", "pick", "pick_high", "plant", "pull", "prune", "feed", "shovel"]:
		audio.last_played = ""
		player.act(kind, Vector2(-47, -44))
		_check(audio.last_played == "", "%s: 押した瞬間にはまだ鳴らない" % kind)
		player._effect_tween.custom_step(10.0)
		_check(audio.last_played == audio.ALIASES.get(kind, kind), "%s の音が鳴る" % kind)
		figure._process(10.0)
	audio.play("no_such_sound")
	_check(audio.last_played != "no_such_sound", "知らない音は鳴らさない(止まらない)")
	# たくさん同時に鳴らしても止まらない
	for _i in range(audio.VOICES * 2):
		audio.play("click")
	_check(audio.last_played == "click", "同時に鳴らしすぎても大丈夫")

	# 画面の音
	w.market.money = 5000
	main._panel = "market"
	player.global_position = Vector3(0, 0, 54)
	audio.last_played = ""
	main._toggle_shop()
	_check(audio.last_played == "open", "市場を開く音")
	main._on_shop_action("birch_seed")
	_check(audio.last_played == "coin", "買うとお金の音")
	f.produce.apple = 2
	main._on_shop_action("sell_apple")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(audio.last_played == "coin", "売るとお金の音")
	main._on_shop_action("sell_apple")
	_check(audio.last_played == "click", "売るものがなければ、お金の音はしない")
	w.market.money = 0
	main._on_shop_action("cedar_sapling")
	_check(audio.last_played == "click", "買えなければ、お金の音はしない")
	main._on_shop_action("close")
	_check(audio.last_played == "click", "閉じる音")

	# 音量
	var hud = main.get_node("HUD")
	w.sound_level = 3
	main._apply_sound_level()
	_check(not AudioServer.is_bus_mute(0) and absf(AudioServer.get_bus_volume_db(0)) < 0.01, "はじめは大")
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	main._unhandled_input(key)
	_check(w.sound_level == 2 and hud._message.contains("中") and AudioServer.get_bus_volume_db(0) < -1.0, "M で中")
	main._unhandled_input(key)
	_check(w.sound_level == 1 and hud._message.contains("小"), "M で小")
	main._unhandled_input(key)
	_check(w.sound_level == 0 and AudioServer.is_bus_mute(0) and hud._message.contains("消す"), "M で消す")
	main._unhandled_input(key)
	_check(w.sound_level == 3 and not AudioServer.is_bus_mute(0) and absf(AudioServer.get_bus_volume_db(0)) < 0.01, "M で大に戻る")

	# 音量はセーブに残る
	w.sound_level = 1
	w.save_game()
	var w2 = load("res://logic/GameWorld.gd").new()
	w2.save_path = TEST_SAVE
	w2.load_game()
	_check(w2.sound_level == 1, "音量がセーブに残る")
	w.sound_level = 3
	main._apply_sound_level()
	w.save_game()

	# 木が倒れる音はあとで鳴る
	audio.last_played = ""
	f.trees.clear()
	f.trees.append({"pos": Vector2(-47, -45), "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 30.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	f.changed.emit()
	player.global_position = Vector3(-47, 0, -44)
	main._remove()
	main._remove()
	_check(f.trees.is_empty(), "前提: 木を伐った")
	_check(audio.last_played != "tree_fall", "倒れる音は、斧のあとで鳴る")
	audio.play("tree_fall")
	_check(audio.last_played == "tree_fall", "倒れる音が鳴る")
	figure._process(10.0)
	if player._effect_tween != null:
		player._effect_tween.kill()

	# 元に戻す: 止めると音も止まる
	audio.set_ambient_enabled(false)
	audio.steps_enabled = false
	audio.ui_enabled = false
	_check(audio.LOOPS.all(func(s): return not audio._loops[s].player.playing), "止めると鳴らなくなる")

	f.trees.assign(saved_trees)
	f.changed.emit()
	w.clock.fixed_now = {}
	player.global_position = Vector3(20, 0, 23)

func _test_fruit_view() -> void:
	print("果樹")
	var w = main.world
	var f = w.forest
	var hud = main.get_node("HUD")
	var view: Node3D = main.get_node("Trees")
	var player: CharacterBody3D = main.get_node("Player")
	var figure: Node3D = player.get_node("Body/Figure")
	var saved_trees: Array = f.trees.duplicate()
	f.trees.clear()
	figure._process(10.0)
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	main.selected_species = "birch"
	main.selected_form = "seed"

	# キーで選ぶ
	main._unhandled_input(key)
	_check(main.selected_species == "apple" and main.selected_form == "seed", "2 でリンゴ(種のまま)")
	main._unhandled_input(key)
	_check(main.selected_species == "cherry" and main.selected_form == "sapling", "もう一度でサクランボ(苗木に切り替わる)")
	_check(main.selected_name() == "サクランボの苗木", "HUD の名前: %s" % main.selected_name())
	main._unhandled_input(key)
	main._unhandled_input(key)
	_check(main.selected_species == "pear", "スモモ、ナシと進む")
	main._unhandled_input(key)
	_check(main.selected_species == "apple", "一回りしてリンゴに戻る")

	# 種からは植えられない
	main.selected_species = "plum"
	main.selected_form = "seed"
	player.global_position = Vector3(-15, 0, 42)
	main._on_plant_tree(main.player_pos())
	_check(f.trees.is_empty() and hud._message.contains("苗木から育てる"), "種では植えられないと知らせる")

	# 苗木を買って植える
	main._panel = "market"
	w.market.money = 5000
	_check(main.shop_rows().any(func(r): return r.id == "cherry_sapling" and r.text.contains("サクランボの苗木") and r.text.contains("700₽")), "市場に苗木が並ぶ")
	main._on_shop_action("cherry_sapling")
	_check(f.saplings.cherry == 1 and hud._message.contains("サクランボの苗木"), "市場で買える")
	main.selected_species = "cherry"
	main.selected_form = "sapling"
	main._on_plant_tree(main.player_pos())
	_check(f.trees.size() == 1 and f.trees[0].species == "cherry", "植えられる")
	figure._process(10.0)

	# 見た目: 季節ごと
	var tree: Dictionary = f.trees[0]
	tree.start_age = 30.0
	f.set_season("summer")
	f.changed.emit()
	var item: Dictionary = view._items[0]
	_check(item.fruits.size() == 5, "夏はサクランボに実がなる")
	_check(item.fruits[0].material_override.albedo_color == view.FRUIT_LOOKS.cherry.color, "サクランボの色の実")
	_check(item.fruits[0].scale.x <= 0.3 * view.FRUIT_LOOKS.cherry.scale + 0.001, "サクランボの実はリンゴより小さい")
	f.set_season("autumn")
	_check(view._items[0].fruits.is_empty(), "秋のサクランボに実はない")
	f.set_season("spring")
	var spring_color: Color = view._leaf_color("cherry")
	_check(spring_color.r > 0.8, "春は花の色になる")
	f.set_season("winter")
	_check(view.is_bare("cherry") and view._items[0].crown_mesh != null, "冬は枝だけ")
	f.set_season("summer")
	for id in ["plum", "pear", "apple"]:
		_check(view.KINDS.has(id) and view.FRUIT_LOOKS.has(id) and view.BLOSSOMS.has(id), "%s の見た目がある" % id)
		var shape: Dictionary = view._shape(id, 0)
		_check(shape.crown != null and shape.trunk != null and shape.bare != null and not shape.anchors.is_empty(), "%s の形が作れる" % id)

	# 収穫: 動きと文言
	player.global_position = Vector3(tree.pos.x + 1.0, 0, tree.pos.y)
	main._harvest()
	_check(f.produce.cherry == 3 and hud._message.contains("サクランボを3kg") and hud._message.contains("60₽"), "E で収穫: %s" % hud._message)
	_check(figure.current_action() == "pick_high", "手を上げて採る")
	player._effect_tween.custom_step(10.0)
	_check(player.get_node("WorkEffects")._mats.has(view.FRUIT_LOOKS.cherry.color), "サクランボの色の玉が飛ぶ")
	figure._process(10.0)
	_check(view._items[0].fruits.is_empty(), "採ると、今日は実が消える")
	main._harvest()
	_check(hud._message.contains("次に実るまで、あと3日"), "採ったら次に実るまで 3 日: " + hud._message)
	f.set_season("autumn")
	main._harvest()
	_check(hud._message == "サクランボが実るのは夏", "季節の文言: %s" % hud._message)
	f.set_season("summer")
	tree.start_age = 3.0
	tree.last_harvest = ""
	main._harvest()
	_check(hud._message.contains("樹齢4年から"), "樹齢の文言: %s" % hud._message)

	# 持ち物と料理
	_check(main.produce_line().contains("サクランボ 3kg"), "持ち物に出る")
	_check(main.shop_rows().any(func(r): return r.id == "sell_cherry" and r.text.contains("サクランボ 3kg × 60₽")), "市場に売る行が出る")
	main._on_shop_action("sell_cherry")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(f.produce.cherry == 0, "売れる")
	_check(main.kitchen_panel.kitchen_rows().any(func(r): return r.id == "cook_cherry_jam" and r.text.contains("サクランボ 3kg") and r.text.contains("4瓶")), "ストーブの料理に出る")
	var room: Node3D = main.get_node("Cabin")
	w.kitchen.stock.cherry_jam = 1
	w.kitchen.changed.emit()
	_check(room.FOOD_COLORS.has("cherry_jam") and room.FOOD_COLORS.has("plum_jam") and room.FOOD_COLORS.has("pear_compote"), "保存食の色がある")
	w.kitchen.stock.cherry_jam = 0
	w.kitchen.changed.emit()
	_check(main.kitchen_panel.diary_text().contains("果物を収穫できる木") == (f.fruiting_in(w.season_for_month(int(w.tomorrow_date().substr(5, 2)))) > 0), "日記の果物の行は、明日の季節に合う")
	_check(hud.status_text() != "", "HUD が崩れない")
	hud.inventory_open = true
	_check(hud.status_text().contains("サクランボ") and hud.status_text().contains("ナシ"), "持ち物に苗木の枠が出る")
	hud.inventory_open = false

	f.set_season("autumn")
	f.trees.assign(saved_trees)
	f.changed.emit()
	main.selected_species = "birch"
	main.selected_form = "seed"

func _test_hive_view() -> void:
	print("巣箱")
	var w = main.world
	var b = w.bees
	var view: Node3D = main.get_node("Hives")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var figure: Node3D = player.get_node("Body/Figure")
	var at := Vector2(-40, 40)
	var names := func() -> Array:
		var spot: Node3D = view.get_child(0)
		return spot.get_children().map(func(n): return str(n.name))
	var has_piece := func(prefix: String) -> bool:
		return names.call().any(func(n): return n.contains(prefix))
	figure._process(10.0)
	player.global_position = Vector3(at.x, 0, at.y)
	b.hives.clear()
	b.changed.emit()
	w.cabin.materials.log = 0
	w.cabin.own_logs = 0
	_check(view.get_child_count() == 0 and main.hive_line() == "", "はじめは巣箱がなく、案内も出ない")
	var key := InputEventKey.new()
	key.keycode = KEY_J
	key.pressed = true
	main._unhandled_input(key)
	_check(hud._message.contains("自分の木を伐った丸太"), "丸太がないと、何がいるかを知らせる")
	w.cabin.materials.log = 2
	w.cabin.own_logs = 2
	_check(main.hive_line().contains("J で足元に作れる"), "自分の丸太があると案内する")
	main._unhandled_input(key)
	_check(view.get_child_count() == 1 and not has_piece.call("HiveRoof"), "J で丸太が立つ(まだ屋根はない)")
	_check(is_equal_approx(b.hives[0].pos.distance_to(at), main.HIVE_FRONT), "体の前に立つ(足元に埋まらない)")
	_check(figure.current_action() == "build", "作業の動きをする")
	figure._process(10.0)
	_check(main.hive_line().contains("くり抜き 0/3日") and main.hive_line().contains("J でくり抜く"), "そばではくり抜きの案内が出る: %s" % main.hive_line())
	main._unhandled_input(key)
	_check(hud._message.contains("1/3日") and main.hive_line().contains("今日は済んだ"), "くり抜くと進む")
	main._unhandled_input(key)
	_check(hud._message.contains("1日1回"), "今日はもうくり抜けない")
	figure._process(10.0)
	var h: Dictionary = b.hive_near(at)
	h.days_done = 2
	h.last_worked = ""
	main._unhandled_input(key)
	_check(has_piece.call("HiveRoof") and has_piece.call("HiveDoor"), "できあがると屋根と入口が付く")
	_check(hud._message.contains("望月さん"), "蜂の入れ方を知らせる")
	_check(not has_piece.call("HiveBee"), "まだ蜂はいない")
	figure._process(10.0)
	_check(main.hive_line().contains("蜂を待っている"), "そばで分かる")

	# 望月さんに分けてもらう
	var vs = w.visitors
	vs.visit = {"day": w.forest.day_number(), "who": "fyodor", "kind": "bees", "done": false, "line": 0}
	var visitor: Node3D = main.get_node("Visitor")
	visitor._state = "away"
	visitor.sync_visit()
	for _i in range(600):
		if visitor.state() == "wait":
			break
		visitor.step(0.1)
	_check(visitor._mark.get_child(0).material_override == visitor._request_mat, "蜂を分けてくれる人は橙の印")
	main._talk()
	_check(main.shop_header().contains("蜂を一群れ"), "言葉: %s" % main.shop_header())
	_check(main.visitor_talk.visitor_rows().any(func(r): return r.id == "receive_bees"), "受け取る行が出る")
	main._on_shop_action("receive_bees")
	_check(h.occupied and not vs.is_here() and not hud.is_shop_open(), "分けてもらうと巣箱に蜂が入る")
	_check(has_piece.call("HiveBee"), "蜂が飛ぶ")
	var bee: MeshInstance3D = view._flying[0].node
	var bee_from: Vector3 = bee.position
	view._process(0.4)
	_check(bee.position != bee_from and bee.position.distance_to(Vector3(0, view.LOG_H * 0.7, 0)) < view.BEE_ORBIT * 2.0, "入口のまわりを飛ぶ")
	visitor.sync_visit()
	for _i in range(600):
		if visitor.state() == "away":
			break
		visitor.step(0.1)
	_check(main.hive_line().contains("ためている"), "そばで分かる")
	main._unhandled_input(key)
	_check(hud._message.contains("まだ採れるほど"), "たまるまで採れない")

	# はちみつを採って売る
	h.comb = 3.0
	b.changed.emit()
	_check(has_piece.call("HiveHoney"), "たまると金色になる")
	_check(main.hive_line().contains("3kg 採れる"), "採れる量が分かる: %s" % main.hive_line())
	_check(main.kitchen_panel.diary_text().contains("はちみつが採れる巣箱が 1"), "日記に出る")
	figure._process(10.0)
	main._unhandled_input(key)
	_check(int(b.stock.honey) == 3 and hud._message.contains("3kg") and figure.current_action() == "pick", "J で採る")
	_check(not has_piece.call("HiveHoney"), "採ると金色が消える")
	_check(main.produce_line().contains("はちみつ 3kg"), "持ち物に出る")
	main._panel = "market"
	_check(main.shop_rows().any(func(r): return r.id == "sell_honey" and r.text.contains("はちみつ 3kg × 200₽")), "市場に売る行が出る")
	var money: int = w.market.money
	main._on_shop_action("sell_honey")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(w.market.money == money + 600, "売れる")
	figure._process(10.0)

	# 離れていると全体の様子
	player.global_position = Vector3(0, 0, 0)
	_check(main.hive_line().contains("1箱") and main.hive_line().contains("蜂 1箱"), "離れていると数が出る: %s" % main.hive_line())
	var hive_at: Vector2 = b.hives[0].pos
	player.global_position = Vector3(hive_at.x + 0.5, 0, hive_at.y)
	main._on_plant_tree(main.player_pos())
	_check(hud._message.contains("巣箱の近くには"), "巣箱の近くには木を植えられない")
	# 訪問者は巣箱を回り込む
	_check(visitor._obstacles().any(func(r): return r.has_point(hive_at)), "訪問者は巣箱を回り込む")
	# 当たり判定(物理サーバーに入るのを待って _test_hive_collision で確かめる)
	_check(view.get_child(0).get_node("HiveBody") is StaticBody3D, "巣箱に当たり判定がある")

const NEST_TREE := Vector2(-40, 40)  # ほかのテストの物から離れた場所
const HODAGI_TREE := Vector2(-40, 20)  # 原木シイタケのテストの日陰の木(ほかのテストの物から離れた場所)

# 原木シイタケ(2026-11-26): 0 で日陰に置く・左上の行と札・3D の形・E で採る・日記・タッチの言い換え
func _test_shiitake_view() -> void:
	print("原木シイタケ")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var view = main.get_node("Hodagi")
	var s = w.shiitake
	var c = w.cabin
	var keep := [int(c.materials.log), c.own_logs, c.oak_logs, s.spawn, int(s.stock.shiitake)]
	_check(w.forest.nearest_index(HODAGI_TREE, 4.0, "") < 0 and s.logs.is_empty(), "テストの場所のまわりに木もほだ木もない")
	w.forest.trees.append({"pos": HODAGI_TREE, "species": "konara", "form": "sapling", "planted_at": w.forest._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0, "id": 9001})
	w.forest.changed.emit()
	var under := HODAGI_TREE + Vector2(1.2, 0)
	player.global_position = Vector3(under.x, 0, under.y)
	c.materials.log = 0
	c.own_logs = 0
	c.oak_logs = 0
	s.spawn = 0
	_check(main.shiitake_line() == "", "原木にできる丸太がなければ、日陰でも何も出ない")
	c.materials.log = 1
	c.own_logs = 1
	c.oak_logs = 1
	_check(main.shiitake_line().contains("種駒を買うと、0 で"), "丸太があって種駒がなければ、市場で買うよう出る: " + main.shiitake_line())
	_press(KEY_0)
	_check(s.logs.is_empty() and hud._message.contains("種駒がない"), "種駒がなければ置けない")
	s.spawn = 1
	_check(main.shiitake_line() == "日陰: 0 で原木を置ける(コナラ・クヌギの丸太 1本・種駒 1袋)", "日陰で置けることが出る: " + main.shiitake_line())
	_check(main.near_action() == [KEY_0, "原木を置く"] and hud.action_text() == "0 原木を置く", "体のそばの札")
	hud.touch_mode = true
	# 訪問者が来ている日は、足元の行より訪問者の案内が先に出るので、来ていない日にする
	# (実際の日付で流すと、訪問者の来る 5 日に 2 日は失敗していた。2026-11-30)
	var keep_visit: Dictionary = w.visitors.visit
	w.visitors.visit = {}
	_check(hud._shown(hud._here_line()) == "日陰: メニューの「原木」で原木を置ける(コナラ・クヌギの丸太 1本・種駒 1袋)", "タッチでは 0 がボタンの名前になる: " + hud._shown(hud._here_line()))
	w.visitors.visit = keep_visit
	hud.touch_mode = false
	_press(KEY_0)
	_check(s.logs.size() == 1 and c.oak_log_count() == 0 and s.spawn == 0 and hud._message.contains("種駒を打ち込んで"), "0 で日陰に置く: " + hud._message.left(40))
	_check(view.get_child_count() == 1 and view.get_child(0).get_child_count() >= 3, "ほだ木の形が出る(枕木・丸太・種駒)")
	var pieces: int = view.get_child(0).get_child_count()
	_check(main.shiitake_line().begins_with("ほだ木: 菌が回るまで、あと %d日" % s.SPAWN_DAYS), "菌が回るまでの日数が出る: " + main.shiitake_line())
	_press(KEY_E)
	_check(hud._message.contains("菌が回るまで"), "生える前に E を押すと様子が出る")
	# 生えたら採る
	var l: Dictionary = s.logs[0]
	l.placed_day = int(l.placed_day) - s.SPAWN_DAYS
	l.caps = 9
	s.changed.emit()
	_check(view.get_child(0).get_child_count() == pieces + view.CAP_SHOWN_MAX * 2, "生えたシイタケが見える(9 個のうち %d 個まで。傘とひだ)" % view.CAP_SHOWN_MAX)
	_check(main.shiitake_line() == "ほだ木: シイタケが 9個生えている(E で採る)" and main.near_action() == [KEY_E, "シイタケ"], "採れることが出る")
	_check(main.kitchen_panel.diary_text().contains("シイタケが生えているほだ木が 1本ある"), "日記の「今日」に出る")
	_press(KEY_E)
	_check(int(s.stock.shiitake) == keep[4] + 9 and l.caps == 0 and hud._message.contains("シイタケを9個採った(このほだ木から、あと 5回採れる)"), "E で採る: " + hud._message.left(50))
	_check(main.produce_line().contains("シイタケ"), "持ち物の収穫物に出る")
	_check(main.shop_rows().size() >= 0 and main.market_panel.good_name(w.market.good("shiitake_spawn")).begins_with("シイタケの種駒"), "市場の品の名前")
	_check(main.shiitake_line().contains("雨の翌日に生えやすい") or main.shiitake_line().contains("春と秋に生える"), "採ったあとの様子: " + main.shiitake_line())
	# ほだ木の上には木を植えられない
	_check(w.tree_spot_problem(l.pos) == "hodagi", "ほだ木の上には植えられない")
	# 0 で片付ける(2026-12-03): 1 回目は確認だけ、2 回目で片付く
	_check(main.shiitake_line().ends_with("・0 で片付ける"), "すぐそばでは片付けられることも出る: " + main.shiitake_line())
	_check(main.near_action().is_empty() or main.near_action()[0] != KEY_0, "片付けは体のそばの札にしない(巣箱や剪定の札を隠さないように): %s" % [main.near_action()])
	_press(KEY_0)
	_check(s.logs.size() == 1 and hud._message.begins_with("もう一度 0 でほだ木を片付ける(このほだ木から、あと 5回採れる。丸太と種駒は戻らない)"), "1 回目は確認だけ: " + hud._message)
	hud.touch_mode = true
	_check(hud._shown(hud._message).begins_with("もう一度メニューの「原木」でほだ木を片付ける"), "タッチでは 0 がボタンの名前になる: " + hud._shown(hud._message))
	hud.touch_mode = false
	_press(KEY_0)
	_check(s.logs.is_empty() and hud._message.contains("ほだ木を片付けて") and hud._message.contains("0/%d本" % s.MAX_LOGS), "もう一度 0 で片付く: " + hud._message)
	_check(view.get_child_count() == 0, "片付けたほだ木は見えなくなる")
	_check(int(s.stock.shiitake) == keep[4] + 9 and c.oak_log_count() == 0 and s.spawn == 0, "丸太と種駒は戻らない")
	_check(main.shiitake_line() == "", "片付けたあとは、そばの行が消える(丸太がないので置ける案内も出ない)")
	# 片付け
	s.logs.clear()
	s.changed.emit()
	w.forest.trees = w.forest.trees.filter(func(t): return t.pos != HODAGI_TREE)
	w.forest.changed.emit()
	c.materials.log = keep[0]
	c.own_logs = keep[1]
	c.oak_logs = keep[2]
	s.spawn = keep[3]
	s.stock.shiitake = keep[4]
	_check(view.get_child_count() == 0, "ほだ木がなくなると見えなくなる")

const GIFT_AT := Vector2(-40, -30)   # 贈り物のテストの場所(ほかのテストの物から離れた場所)
const WILD_AT := Vector2(-30, -40)   # 生き物が埋めた実から生えた木のテストの場所

# 生き物と仲良くなったときの良いこと(2026-12-03): 贈り物の形・拾う・持ち物・朝の知らせ・生えた木の行
func _test_friends_view() -> void:
	print("生き物と仲良し")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var view = main.get_node("Gifts")
	var fr = w.friends
	var keep := [w.pests.friendship, fr.keepsakes.duplicate(), int(w.forest.seeds.get("konara", 0))]
	fr.keepsakes = {"feather": 0, "pebble": 0}
	fr.gifts = [
		{"pos": GIFT_AT, "kind": "feather", "species": "", "amount": 1, "by": "tit"},
		{"pos": GIFT_AT + Vector2(3, 0), "kind": "seed", "species": "konara", "amount": 2, "by": "squirrel"},
		{"pos": GIFT_AT + Vector2(6, 0), "kind": "pebble", "species": "", "amount": 1, "by": "crow"},
	]
	fr.changed.emit()
	_check(view.get_child_count() == 3, "贈り物が 3 つ見える")
	var shape := func(i): return view.get_child(i).get_child(0).get_child_count()
	_check(shape.call(0) == 2 and shape.call(1) == 6 and shape.call(2) == 1, "羽(軸と先)・どんぐり 3 つ(帽子つき)・小石の形")
	_check(view.get_children().all(func(n): return n.get_child_count() == 3), "落ちている種と同じ、拾える輪と浮かぶ目印が付く")
	_check(absf(view.get_child(1).position.x - (GIFT_AT.x + 3)) < 0.01, "置いてある場所に出る")
	player.global_position = Vector3(GIFT_AT.x, 0, GIFT_AT.y)
	main._collect_pickups()
	_check(fr.gifts.size() == 2 and fr.keepsakes.feather == 1 and hud._message == "シジュウカラが置いていった羽を拾った(羽 1枚。持ち物に残る)", "歩いて近づくと羽を拾う: " + hud._message)
	_check(view.get_child_count() == 2, "拾うと見えなくなる")
	player.global_position = Vector3(GIFT_AT.x + 3, 0, GIFT_AT.y)
	main._collect_pickups()
	_check(int(w.forest.seeds.konara) == keep[2] + 2 and hud._message == "リスが置いていったコナラのどんぐりを拾った(コナラの種 +2)", "木の実は種になる: " + hud._message)
	player.global_position = Vector3(GIFT_AT.x + 6, 0, GIFT_AT.y)
	main._collect_pickups()
	_check(fr.keepsakes.pebble == 1 and hud._message.begins_with("カラスが置いていったきれいな小石を拾った"), "カラスはきれいな小石: " + hud._message)
	# 持ち物の仲良し度の行
	w.pests.friendship = 30
	_check(main.friendship_line().contains("80 で仲良し: 畑を荒らさない・近づいても逃げない・木の実を埋める・餌台に贈り物"), "仲良くなると何が良いかが出る: " + main.friendship_line())
	_check(main.friendship_line().ends_with("記念品: 羽 1枚・きれいな小石 1個"), "記念品が持ち物に残る: " + main.friendship_line())
	fr.caches = [{"pos": WILD_AT + Vector2(5, 0), "species": "konara", "day": 1, "by": "squirrel"}]
	_check(main.friendship_line().ends_with("埋めた実 1(春に芽を出すかもしれない)"), "埋めた実の数も出る")
	fr.caches = []
	# 朝の知らせ
	fr.last_sprouted = [{"species": "konara", "by": "squirrel"}, {"species": "konara", "by": "squirrel"}, {"species": "cedar", "by": "yamagara"}]
	fr.last_cached = {"pos": WILD_AT, "species": "mizunara", "day": 1, "by": "squirrel"}
	fr.last_gifts = 1
	var lines: PackedStringArray = main.friends_work.morning_lines()
	_check(lines == PackedStringArray(["リスが埋めておいたコナラのどんぐりから、芽が出た(2本)", "ヤマガラが埋めておいたシベリア杉の実から、芽が出た(1本)",
		"リスがミズナラのどんぐりを土に埋めていた(食べ忘れると、春に芽を出すかもしれない)", "餌台のそばに、生き物が何か置いていった(近づくと拾える)"]), "朝の知らせ: " + " / ".join(lines))
	fr.last_sprouted = []
	fr.last_cached = {}
	fr.last_gifts = 0
	# 生き物が埋めた実から生えた木
	w.forest.seeds.konara = int(w.forest.seeds.konara)
	var t: Dictionary = w.forest.add_wild_tree(WILD_AT, "konara", "squirrel")
	player.global_position = Vector3(WILD_AT.x + 0.8, 0, WILD_AT.y)
	_check(main.wild_tree_line() == "コナラ: リスが埋めたコナラのどんぐりから生えた木", "そばに立つと、誰が埋めた実から生えたかが出る: " + main.wild_tree_line())
	_check(main.tree_memorials.tree_info(t).contains("に芽を出した(リスが埋めた実から)"), "名前を付ける画面の木の行: " + main.tree_memorials.tree_info(t))
	_check(w.forest.is_established(t) and main.get_node("Trees").get_child_count() > 0, "芽はもう出ている")
	# 片付け
	w.forest.trees.erase(t)
	w.forest.changed.emit()
	w.pests.friendship = keep[0]
	fr.keepsakes = keep[1]
	w.forest.seeds.konara = keep[2]
	fr.gifts = []
	fr.changed.emit()
	_check(view.get_child_count() == 0 and main.wild_tree_line() == "", "片付けると何も出ない")

const COMPOST_AT := Vector2(-40, 38)   # 堆肥場のテストの場所(ほかのテストの物から離れた場所)

# 堆肥場: - で作る・草を積む・堆肥を取り出す・左上の行・体のそばの札・見た目と当たり判定・区画に入れる
func _test_compost_view() -> void:
	print("堆肥場")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var view = main.get_node("Compost")
	var k = w.compost
	var g = w.garden
	var keep := [int(w.cabin.materials.log), g.grass, g.compost, w.visitors.visit]
	w.visitors.visit = {}
	_check(view.get_child_count() == 0 and main.compost_line() == "", "はじめは堆肥場がない")
	player.global_position = Vector3(COMPOST_AT.x, 0, COMPOST_AT.y)
	w.cabin.materials.log = 5
	main.compost_work.act()
	_check(k.is_placed() and k.site.distance_to(COMPOST_AT) > 1.0 and int(w.cabin.materials.log) == 3, "- で体の前に作る(丸太 2 本)")
	_check(hud._message.begins_with("丸太 2本で堆肥場を作った"), "作った知らせ: " + hud._message)
	var spot: Node3D = view.get_node("CompostHeap")
	_check(spot != null and absf(spot.position.x - k.site.x) < 0.01 and absf(spot.position.z - k.site.y) < 0.01, "置いた場所に囲いが出る")
	_check(spot.get_child_count() == 9 and spot.has_node("CompostBody"), "丸太 8 本の囲いと当たり判定(山はまだない)")
	_check(main.compost_line() == "堆肥場: 空(雑草を E で抜くと草がたまる)", "空の堆肥場の行: " + main.compost_line())
	_check(main.near_action().is_empty() or main.near_action()[0] != KEY_MINUS, "積むものがなければ札は出さない")
	g.grass = 4
	_check(main.compost_line() == "堆肥場: 抜いた草 4かご(- で積む)", "抜いた草を持っていると出る: " + main.compost_line())
	_check(main.near_action() == [KEY_MINUS, "草を積む"] and hud.action_text() == "- 草を積む", "体のそばの札は「- 草を積む」: " + hud.action_text())
	hud.touch_mode = true
	_check(hud._shown(hud._here_line()) == "堆肥場: 抜いた草 4かご(メニューの「堆肥場」で積む)", "タッチでは - がボタンの名前になる: " + hud._shown(hud._here_line()))
	_check(hud.action_text() == "草を積む", "タッチの札は言葉だけ")
	hud.touch_mode = false
	main.compost_work.act()
	_check(g.grass == 0 and k.heap_grass() == 4 and hud._message == "抜いた草を 4かご積んだ(7日で堆肥になる)", "草を積む: " + hud._message)
	_check(spot.get_parent() == null or not is_instance_valid(spot) or view.get_node("CompostHeap").has_node("GrassMound"), "積んだ草の山が出る")
	_check(main.compost_line() == "堆肥場: 積んだ草 4かご(あと7日で堆肥)", "積んだ草の行: " + main.compost_line())
	main.compost_work.act()
	_check(hud._message == "積んだ草が堆肥になるまで、あと7日(抜いた草は持っていない。雑草を E で抜くとたまる)", "積む草がないとき: " + hud._message)
	# 7 日たったことにする
	for b in k.batches:
		b.day = int(b.day) - k.DAYS
	view._process(2.0)
	_check(view.get_node("CompostHeap").has_node("CompostMound") and not view.get_node("CompostHeap").has_node("GrassMound"), "日がたつと、黒い堆肥の山に変わる")
	_check(main.compost_line() == "堆肥場: 堆肥 2かご できている(- で取り出す)" and main.near_action() == [KEY_MINUS, "堆肥"], "できた堆肥の行と札: " + main.compost_line())
	main.compost_work.act()
	_check(g.compost == 2 and hud._message == "堆肥を 2かご取り出した(持っている 2かご。育っている区画で E で入れると、収量が 25% 増える)", "取り出す: " + hud._message)
	_check(main.tools_owned_text().ends_with("堆肥 2かご"), "持ち物に出る: " + main.tools_owned_text())
	# 当たり判定: 囲いの中へは歩いて入れない
	player.global_position = Vector3(k.site.x - 2.0, 0, k.site.y)
	player.velocity = Vector3.ZERO
	for i in range(60):
		player.velocity = Vector3(3, 0, 0)
		player.move_and_slide()
	_check(player.global_position.x < k.site.x - k.RADIUS, "囲いは通り抜けられない(x=%.2f)" % player.global_position.x)
	_check(w.tree_spot_problem(k.site) == "compost" and main.Msg.TREE_SPOT_MESSAGES.compost == "堆肥場の近くには植えられない", "堆肥場の上には植えられない")
	# 区画に入れる(E)
	var at: Vector2 = COMPOST_AT + Vector2(0, -6)
	w.land.toggle_plot(at)
	g.seeds.radish = int(g.seeds.get("radish", 0)) + 1
	var sown: String = g.sow(at, "radish")
	if sown != "sown":
		g.seeds.carrot = int(g.seeds.get("carrot", 0)) + 1
		g.seeds.spinach = int(g.seeds.get("spinach", 0)) + 1
		sown = g.sow(at, "spinach")
	var c: Dictionary = g.crop_at(at)
	_check(not c.is_empty(), "区画にまいた(%s)" % sown)
	if not c.is_empty():
		var straw: int = g.straw
		g.straw = 0
		player.global_position = Vector3(at.x, 0, at.y)
		_check(main.plot_line().contains("E で堆肥を入れる"), "足元の行に出る: " + main.plot_line())
		main._harvest()
		_check(c.composted and g.compost == 1 and hud._message.contains("堆肥を入れた(残り 1かご)。収穫が 25% 増える"), "E で堆肥を入れる: " + hud._message)
		_check(main.plot_line().contains("・堆肥"), "入れた区画の行: " + main.plot_line())
		g.crops.erase(c)
		w.land.toggle_plot(at)
		g.straw = straw
	# 片付け
	k.site = null
	k.batches.clear()
	k.changed.emit()
	w.cabin.materials.log = keep[0]
	g.grass = keep[1]
	g.compost = keep[2]
	w.visitors.visit = keep[3]
	_check(view.get_child_count() == 0 and main.compost_line() == "", "片付けると何も出ない")

# ムクドリの巣箱: L で作る・HUD の行・作っている形と掛けた形・ムクドリの姿
func _test_nest_box_view() -> void:
	print("ムクドリの巣箱")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var view = main.get_node("NestBoxes")
	var nb = w.nest_boxes
	var keep_logs: int = w.cabin.materials.log
	var keep_season: String = w.forest.season
	w.forest.trees.append({"pos": NEST_TREE, "species": "birch", "form": "sapling", "planted_at": w.forest._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0})
	w.forest.changed.emit()
	w.cabin.materials.log = 2
	player.global_position = Vector3(NEST_TREE.x + 1.0, 0, NEST_TREE.y)
	_check(main.nest_box_line().contains("L で作れる"), "育った木のそばで、作れることが出る")
	_check(hud.status_text().contains("ムクドリの巣箱"), "HUD に出る")
	var feeders_before: int = w.feeders.feeders.size()
	_press(KEY_L)
	_check(nb.boxes.size() == 1 and w.feeders.feeders.size() == feeders_before, "L で巣箱を作りはじめる(餌台は立てない)")
	_check(hud._message.contains("ムクドリの巣箱を作りはじめた"), "作りはじめの知らせ")
	_check(view.get_child_count() == 1 and view.get_child(0).position.y < 0.5, "作っているあいだは根元に置いてある")
	_check(main.nest_box_line().contains("1/3日") and main.nest_box_line().contains("今日は済んだ"), "作った日数が出る")
	var b: Dictionary = nb.boxes[0]
	b.days_done = 3
	nb.changed.emit()
	var hung: Node3D = view.get_child(0)
	_check(hung.position.y >= nb.MIN_RADIUS and hung.position.y <= 2.5 and hung.get_child_count() == 4, "掛け終えると幹の高さ %.2fm に掛かる(屋根・穴・止まり木)" % hung.position.y)
	_check(hung.position.z > NEST_TREE.y, "幹のカメラの側(南)に掛かる")
	w.forest.set_season("spring")
	var clock = w.clock
	var at_hour := func(h: int) -> void:
		var today: String = w.forest.today()
		clock.fixed_now = {"month": int(today.substr(5, 2)), "day": int(today.substr(8, 2)), "hour": h, "minute": 0, "second": 0}
	at_hour.call(13)
	_check(main.nest_box_line().contains("つがいが出入りしている"), "春の昼はつがいが出入りしている")
	# 夜の巣箱の跡(2026-11-26): 夜に L で調べると、昼のあいだに来ていた跡が見つかる
	at_hour.call(22)
	_check(main.nest_box_line().contains("掛けたばかり"), "掛けた日の夜は、まだ跡がない: " + main.nest_box_line())
	b.last_worked = "2000-01-01"
	_check(main.nest_box_line() == "ムクドリの巣箱: 夜は巣の中(L で跡を調べる)", "夜は調べられると出る: " + main.nest_box_line())
	var seen_before: Array = w.wildlife.seen.duplicate()
	_press(KEY_L)
	_check(b.traced_on == w.forest.today() and hud._message.contains("巣箱の下を調べた。%sが落ちていた" % b.trace), "L で跡が見つかる: " + hud._message)
	_check(w.wildlife.seen == seen_before, "図鑑には入らない")
	_check(main.nest_box_line() == "ムクドリの巣箱: 今夜は%sを見つけた" % b.trace, "見つけた物が出る")
	_check(main.kitchen_panel.diary_text().contains("巣箱でムクドリの跡を見つけた(%s)" % b.trace), "日記の「今日」に 1 行残る")
	_press(KEY_L)
	_check(hud._message.contains("今夜もう調べた"), "1 日 1 回")
	b.traced_on = ""
	at_hour.call(4)
	_check(main.nest_box_line().contains("明るくなると"), "夜明け前は、まだ来ていない: " + main.nest_box_line())
	_press(KEY_L)
	_check(b.traced_on == "" and hud._message.contains("夜明け前"), "夜明け前に調べても見つからない")
	clock.fixed_now = {}
	var wildlife_view = main.get_node("Wildlife")
	wildlife_view._spawn("starling")
	var birds: Array = wildlife_view._animals.filter(func(a): return a.id == "starling")
	_check(not birds.is_empty() and birds[0].home == NEST_TREE, "ムクドリの姿は巣箱の木のまわりにいる")
	# 片付け
	for a in birds:
		a.node.queue_free()
	wildlife_view._animals = wildlife_view._animals.filter(func(a): return a.id != "starling")
	w.forest.set_season(keep_season)
	nb.boxes.clear()
	nb.changed.emit()
	w.forest.trees = w.forest.trees.filter(func(t): return t.pos != NEST_TREE)
	w.forest.changed.emit()
	w.cabin.materials.log = keep_logs
	_check(view.get_child_count() == 0, "巣箱をなくすと見えなくなる")

const FEEDER_SPOT := Vector2(40, -40)  # ほかのテストの物から離れた場所

# 冬の作業: 餌台の見た目・鳥・剪定の動きと枝の束・キー操作
func _test_winter_work() -> void:
	print("冬の作業")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var figure = player.get_node("Figure") if player.has_node("Figure") else player._figure
	var view = main.get_node("Feeders")
	var wildlife_view = main.get_node("Wildlife")
	var trees_view = main.get_node("Trees")
	var f = w.forest
	var keep_season: String = f.season
	var keep_seeds: int = f.seeds.birch
	var keep_logs: int = w.cabin.materials.log
	var keep_pos: Vector3 = player.global_position
	var press := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)
	f.set_season("winter")
	w.cabin.materials.log = 3
	f.seeds.birch = 10
	player.global_position = Vector3(FEEDER_SPOT.x, 0, FEEDER_SPOT.y)
	_check(main.feeder_line() == "", "餌台がなければ行が出ない")
	press.call(KEY_L)
	_check(w.feeders.feeders.size() == 1 and hud._message.contains("餌台を立てた"), "L で餌台を立てる")
	_check(figure.current_action() == "build", "立てるときは金づちの動き")
	_check(view.get_child_count() == 1 and view.get_child(0).get_node("FeederBody") is StaticBody3D, "餌台が見えて、当たり判定がある")
	_check(view.get_child(0).find_children("FeederGrain*", "", true, false).is_empty(), "はじめは台に種がない")
	var feeder_at: Vector2 = w.feeders.feeders[0].pos
	_check(main.feeder_line().contains("餌がない"), "そばで案内が出る")
	figure._process(10.0)
	press.call(KEY_L)
	_check(hud._message.contains("種を置いた") and figure.current_action() == "feed", "L で種を置く動きをする")
	_check(view.get_child(0).find_children("FeederGrain*", "", true, false).size() == view.GRAINS, "台の上に種が見える")
	_check(main.feeder_line().contains("今日は"), "案内が変わる")
	# 暗いときは、昼の餌台の様子を知らせる(冬は 17 時に暗くなる)
	var clock = w.clock
	var at_hour := func(h: float) -> void:
		clock.preview_hours = fposmod(h - clock.real_hours(), 24.0)
	at_hour.call(13.0)
	_check(not main.feeder_line().contains("羽"), "昼は鳥が見えるので知らせない")
	at_hour.call(21.0)
	_check(main.feeder_line().contains("明るくなるとシジュウカラ 2羽・ウソ 1羽が来る"), "夜に置いた餌には、明るくなると来る: " + main.feeder_line())
	var fed_day: int = w.feeders.feeders[0].fed_day
	w.feeders.feeders[0].fed_day = fed_day - 1
	_check(main.feeder_line().contains("昼のあいだにシジュウカラ 2羽・ウソ 1羽が来ていた"), "前の日の餌が残っていれば、昼のあいだに来ていた: " + main.feeder_line())
	at_hour.call(5.0)
	_check(main.feeder_line().contains("明るくなると"), "夜明け前は、明るくなると来る")
	w.feeders.feeders[0].fed_day = fed_day - 2
	_check(not main.feeder_line().contains("羽"), "餌がなければ知らせない")
	w.feeders.feeders[0].fed_day = fed_day
	f.set_season("autumn")
	at_hour.call(21.0)
	_check(main.feeder_line().contains("シジュウカラ 2羽が") and not main.feeder_line().contains("ウソ"), "秋はシジュウカラだけ")
	f.set_season("winter")
	clock.preview_hours = 0.0
	figure._process(10.0)
	press.call(KEY_L)
	_check(hud._message.contains("今日はもう"), "今日はもう置けない")
	player._effect_tween.custom_step(10.0)

	# 鳥: 昼でも夜でもいるようにして、姿を確かめる(暗さは時計で決まる)
	wildlife_view._spawn("tit")
	wildlife_view._spawn("bullfinch")
	var birds: Array = wildlife_view._animals.filter(func(a): return a.id == "tit" or a.id == "bullfinch")
	_check(birds.size() >= 2 and birds.all(func(a): return a.home == feeder_at), "鳥は餌台を住みかにする")
	player.global_position = Vector3(feeder_at.x + 20, 0, feeder_at.y)  # 離れる
	var bird: Dictionary = birds[0]
	wildlife_view._walk(bird, 0.01, player.ground_pos())
	_check(bird.node.position.y >= w.feeders.TABLE_H - 0.01 and bird.pos.distance_to(feeder_at) < view.TABLE_SIZE * 0.5, "鳥は台の上にとまる(高さ %.2f)" % bird.node.position.y)
	_check(birds[0].slot != birds[1].slot and birds[0].pos.distance_to(birds[1].pos) > 0.15, "鳥は台の上で重ならない(%.2fm 離れている)" % birds[0].pos.distance_to(birds[1].pos))
	var near_player: Vector2 = feeder_at + Vector2(1.5, 0)
	wildlife_view._walk(bird, 0.01, near_player)
	_check(bird.mode == "flee", "近づくと飛び立つ")
	for _i in range(200):
		wildlife_view._walk(bird, 0.05, near_player)
		if bird.mode != "flee":
			break
	_check(bird.pos.distance_to(feeder_at) > 3.0 and bird.node.position.y < 0.5, "離れたところの地面に下りる")
	bird.wait = 0.0
	var far_player: Vector2 = feeder_at + Vector2(30, 0)
	wildlife_view._walk(bird, 0.01, far_player)
	_check(bird.mode == "walk", "しばらくすると戻ってくる")
	wildlife_view._walk(bird, 0.2, far_player)
	var start_dist: float = bird.pos.distance_to(feeder_at)
	_check(not bird.wings.is_empty() and bird.node.position.y > 0.1, "飛んで戻る")
	for _i in range(200):
		wildlife_view._walk(bird, 0.05, far_player)
		if bird.mode != "walk":
			break
	_check(bird.pos.distance_to(feeder_at) < start_dist and bird.node.position.y >= w.feeders.TABLE_H - 0.01, "台の上に戻る")
	for id in ["tit", "bullfinch"]:
		_check(wildlife_view.DISPLAY_SCALE.has(id) and wildlife_view.MOVES.has(id), "%s の形と動きがある" % id)

	# 餌台の近くには物を置けない
	player.global_position = Vector3(feeder_at.x + 0.5, 0, feeder_at.y)
	main._on_plant_tree(main.player_pos())
	_check(hud._message.contains("餌台の近くには"), "餌台の近くには木を植えられない")
	var visitor = main.get_node("Visitor")
	_check(visitor._obstacles().any(func(r): return r.has_point(feeder_at)), "訪問者は餌台を回り込む")

	# 餌が切れると種が消える
	w.feeders.feeders[0].fed_day = f.day_number() - 2
	view._timer = view.CHECK_SECONDS
	view._process(0.0)
	_check(view.get_child(0).find_children("FeederGrain*", "", true, false).is_empty(), "餌が切れると台の種が消える")
	_check(main.world.feeders.hungry_count() == 1, "餌の切れた餌台を数える")
	w.feeders.feeders[0].fed_day = f.day_number()
	view._rebuild()

	# 剪定: X で動いて、枝の束が見えて、木が小さくまとまる
	var at := Vector2(40, -32)
	var keep_apples: int = f.produce.apple
	f.trees.append({"pos": at, "species": "apple", "form": "sapling", "planted_at": f._now(), "start_age": 30.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0})
	f.changed.emit()
	var tree: Dictionary = f.trees[-1]
	player.global_position = Vector3(at.x + 1.0, 0, at.y)
	_check(main.prune_line().contains("X で剪定できる"), "果樹のそばで案内が出る")
	_check(main.kitchen_panel.diary_text().contains("剪定できる果樹が"), "日記に剪定が出る")
	w.feeders.feeders[0].fed_day = f.day_number() - 2
	_check(main.kitchen_panel.diary_text().contains("餌台の餌が切れている"), "日記に餌切れが出る")
	w.feeders.feeders[0].fed_day = f.day_number()
	_check(not main.kitchen_panel.diary_text().contains("餌台の餌が切れている"), "餌があれば日記に出ない")
	var item: Dictionary = trees_view._items[-1]
	var wide: float = item.crown.scale.x
	_check(trees_view.find_children("PrunedBranches*", "", true, false).is_empty(), "はじめは枝の束がない")
	var wood: int = w.kitchen.firewood
	figure._process(10.0)
	main.get_node("Audio").last_played = ""
	press.call(KEY_X)
	_check(f.is_pruned(tree) and hud._message.contains("剪定した") and w.kitchen.firewood == wood + w.PRUNE_FIRES, "X で剪定して、薪が増える")
	_check(figure.current_action() == "prune" and figure.current_tool() == "shears", "はさみを持って切る動きをする")
	_check(main.prune_line().contains("剪定した"), "案内が変わる")
	var pruned_item: Dictionary = trees_view._items[-1]
	_check(pruned_item.crown.scale.x < wide, "切ると枝の広がりが小さくなる")
	_check(trees_view.find_children("PrunedBranches*", "", true, false).size() == 1, "切った枝が根元に束ねてある")
	player._effect_tween.custom_step(10.0)
	_check(main.get_node("Audio").last_played == "pick", "はさみの音が鳴る")
	figure._process(10.0)
	press.call(KEY_X)
	_check(hud._message.contains("もう剪定した"), "ひと冬に 1 回")
	f.set_season("autumn")
	_check(main.prune_line() == "", "秋は剪定の案内が出ない")
	_check(trees_view.find_children("PrunedBranches*", "", true, false).is_empty(), "枝の束は冬のあいだだけ")
	var fruits_item: Dictionary = trees_view._items[-1]
	_check(fruits_item.fruits.size() == trees_view.PRUNED_FRUITS, "剪定した木は実がたくさん見える")
	player.global_position = Vector3(at.x + 1.0, 0, at.y)
	press.call(KEY_E)
	_check(hud._message.contains("剪定で +"), "収穫の文言で剪定の分が分かる")
	figure._process(10.0)

	# 片づけ(餌台は当たり判定を確かめるまで残す。餌はなくして、鳥も帰す)
	f.trees.erase(tree)
	f.seeds.birch = keep_seeds
	f.produce.apple = keep_apples
	w.cabin.materials.log = keep_logs
	w.kitchen.firewood = 0
	w.feeders.feeders[0].fed_day = -1
	view._rebuild()
	for id in ["tit", "bullfinch"]:
		while wildlife_view.count(id) > 0:
			wildlife_view._remove_one(id)
	f.set_season(keep_season)
	f.changed.emit()
	player.global_position = keep_pos

# 雪かき: U を押したまま歩くと道ができて、道の上は速く歩ける
# 冬の見る楽しみ: 雪の上の足跡・アカゲラ・凍った池の上を滑る
func _test_winter_sights() -> void:
	print("冬の見る楽しみ")
	var w = main.world
	var f = w.forest
	var player: CharacterBody3D = main.get_node("Player")
	var fp = main.get_node("Footprints")
	var keep_season: String = f.season
	var keep_pos: Vector3 = player.global_position
	f.set_season("winter")
	var start := Vector2(-30.5, -30.5)
	player.global_position = Vector3(start.x, 0, start.y)
	fp._process(0.1)
	_check(fp.shown_count() == 0, "立っているだけでは足跡は付かない")
	var xs := []
	for i in range(1, 6):
		player.global_position = Vector3(start.x, 0, start.y + i * 0.65)
		fp._process(0.1)
		xs.append(fp._prints[-1].xf.origin.x if not fp._prints.is_empty() else 0.0)
	_check(fp.shown_count() == 5, "歩くと一歩ごとに足跡が残る(%d)" % fp.shown_count())
	_check(xs[0] != xs[1] and is_equal_approx(xs[0], xs[2]), "左右の足が交互に付く")
	var before: int = fp.shown_count()
	player.global_position = Vector3(start.x + 20, 0, start.y)
	fp._process(0.1)
	_check(fp.shown_count() == before, "遠くへ移ったときは足跡をつながない")
	# 雪をどかした道の上には付かない
	var path_spot := Vector2(start.x + 20, start.y + 0.7)
	w.snow.clear_at(path_spot)
	player.global_position = Vector3(path_spot.x, 0, path_spot.y)
	fp._process(0.1)
	_check(fp.shown_count() == before, "雪をどかした道には残らない")
	# ノウサギは前後 2 つずつ
	var n: int = fp._prints.size()
	fp._track("hare_test", Vector2(0, 0), fp.TRACKS.hare)
	fp._track("hare_test", Vector2(0, 1.2), fp.TRACKS.hare)
	_check(fp._prints.size() == n + 2, "ノウサギの足跡は 2 つずつ")
	# しばらくすると消える(生き物の跡は長く残る)
	fp._process(fp.PLAYER_LIFE + 1.0)
	_check(fp.shown_count() == 2, "自分の足跡は %d 秒で消え、ノウサギの跡は残る" % int(fp.PLAYER_LIFE))
	fp._process(fp.ANIMAL_LIFE)
	_check(fp.shown_count() == 0, "生き物の跡もやがて消える")
	# 冬でなければ付かない
	f.set_season("autumn")
	player.global_position = Vector3(start.x, 0, start.y)
	fp._process(0.1)
	player.global_position = Vector3(start.x, 0, start.y + 0.7)
	fp._process(0.1)
	_check(fp.shown_count() == 0 and not fp.visible, "秋は足跡が付かない")
	f.set_season("winter")
	w.snow.cells.clear()
	w.snow.changed.emit()

	# 凍った池の上は滑る
	var p = w.pond
	if w.land.pond != null:
		var keep_dug: int = p.days_dug
		var keep_water: int = p.water
		p.days_dug = p.DIG_DAYS
		p.water = 50
		player.global_position = Vector3(w.land.pond.x, 0, w.land.pond.y)
		main.update_shovel(0.1, false)
		_check(player.slippery, "凍った池の上にいる")
		_check(main.pond_line().contains("滑る"), "HUD に滑ることが出る")
		player.velocity = Vector3.ZERO
		player.move_input = Vector2(1, 0)
		player._physics_process(0.1)
		var icy: float = player.velocity.length()
		player.slippery = false
		player.velocity = Vector3.ZERO
		player._physics_process(0.1)
		var normal: float = player.velocity.length()
		_check(icy < normal * 0.5 and icy > 0.0, "氷の上は動きだしがゆっくり(%.2f → ふだん %.2f m/s)" % [icy, normal])
		player.slippery = true
		player.move_input = Vector2.ZERO
		player._physics_process(0.1)
		_check(player.velocity.length() > normal * 0.5, "手を離してもすぐには止まらない(%.2f m/s)" % player.velocity.length())
		player.move_input = Vector2.ZERO
		player.velocity = Vector3.ZERO
		_check(not fp._track("ice_test", w.land.pond, fp.TRACKS.player) and not fp._track("ice_test", w.land.pond + Vector2(0, 0.7), fp.TRACKS.player), "氷の上には足跡が残らない")
		f.set_season("spring")
		main.update_shovel(0.1, false)
		_check(not player.slippery, "春は滑らない")
		f.set_season("winter")
		p.days_dug = keep_dug
		p.water = keep_water
	else:
		_check(false, "池のテストのあとに池があるはず")

	# アカゲラ: 育った木の幹のカメラの側に、高いところにとまる
	var wildlife_view = main.get_node("Wildlife")
	var tree_at := Vector2(-36, 36)
	f.trees.append({"pos": tree_at, "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0, "pruned_year": 0})
	wildlife_view._spawn("woodpecker")
	var a: Dictionary = wildlife_view._animals[-1]
	a.home = tree_at
	a.pos = wildlife_view._home_spot(tree_at, 0, "woodpecker")
	wildlife_view._place(a, 0.0)
	_check(a.id == "woodpecker" and absf(a.node.position.y - 1.9) < 0.01, "アカゲラは幹の 1.9m の高さにとまる")
	_check(a.pos.distance_to(tree_at) < 0.2 and a.pos.y > tree_at.y, "幹のすぐそばの、カメラの側(南)")
	a.node.queue_free()
	wildlife_view._animals.pop_back()
	f.trees = f.trees.filter(func(t): return t.pos != tree_at)
	f.changed.emit()
	f.set_season(keep_season)
	player.global_position = keep_pos
	player.slippery = false

func _test_snow_view() -> void:
	print("雪かき")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var figure = player._figure
	var view = main.get_node("SnowPath")
	var f = w.forest
	var s = w.snow
	var keep_season: String = f.season
	var keep_pos: Vector3 = player.global_position
	var spot := Vector2(30.5, -44.5)
	f.set_season("winter")
	player.global_position = Vector3(spot.x, 0, spot.y)
	figure._process(10.0)
	main._shovel_wait = 0.0
	main.update_shovel(0.1, false)
	_check(player.speed_scale == 1.0 and view.shown_count() == 0, "雪の上は今までどおりの速さ")
	main.update_shovel(0.1, true)
	_check(s.is_cleared(spot) and view.shown_count() == 1, "U を押していると足元の雪がどく")
	_check(figure.current_action() == "shovel" and figure.current_tool() == "shovel", "シャベルですくう動きをする")
	_check(player.speed_scale == s.SHOVEL_SPEED, "雪かきしながらは、ゆっくり歩く")
	var audio = main.get_node("Audio")
	audio.last_played = ""
	player._effect_tween.custom_step(10.0)
	_check(audio.last_played == "dig", "雪かきの音が鳴る")
	var effects = player.get_node("WorkEffects")
	_check(effects._mats.has(effects.SNOW), "どかした雪が飛ぶ")
	figure._process(10.0)
	main.update_shovel(0.1, false)
	_check(player.speed_scale == s.PATH_SPEED and player.speed_scale > 1.0, "道の上は速く歩ける")
	# 動きが終わる前でも、次のマスはどかせないあいだ待つ
	player.global_position = Vector3(spot.x + 1.6, 0, spot.y)
	main.update_shovel(0.01, true)
	_check(not s.is_cleared(player.ground_pos()), "続けてどかすには少し間がいる")
	main.update_shovel(main.SHOVEL_GAP, true)
	_check(s.is_cleared(player.ground_pos()) and view.shown_count() == 2, "歩いていくと道が伸びる")
	player._effect_tween.custom_step(10.0)
	figure._process(10.0)
	player.global_position = Vector3(spot.x + 6.0, 0, spot.y)
	main.update_shovel(0.1, false)
	_check(player.speed_scale == 1.0, "道から外れると、もとの速さ")
	# 画面を開いているあいだはどかさない
	main._shovel_wait = 0.0
	main._panel = "market"
	hud.open_shop()
	main.update_shovel(0.1, true)
	_check(not s.is_cleared(player.ground_pos()), "市場の画面を開いているあいだは雪かきしない")
	main._close_shop()
	# 冬でなければ何も起きない
	f.set_season("autumn")
	_check(view.shown_count() == 0, "秋には道が見えない")
	main.update_shovel(0.1, true)
	_check(player.speed_scale == 1.0, "秋は雪かきにならない")
	var e := InputEventKey.new()
	e.keycode = KEY_U
	e.pressed = true
	main._unhandled_input(e)
	_check(hud._message.contains("雪かきは冬"), "秋に U を押すと案内する")
	s.cells.clear()
	s.changed.emit()
	player.speed_scale = 1.0
	f.set_season(keep_season)
	player.global_position = keep_pos

# 薪割り: 小屋の東の台で H を押すと割れて、壁際に薪が積まれる
func _test_chop_view() -> void:
	print("薪割り")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var figure = player._figure
	var view = main.get_node("Cabin")
	var c = w.cabin
	var k = w.kitchen
	var keep_pos: Vector3 = player.global_position
	var keep_logs: int = c.materials.log
	var keep_wood: int = k.firewood
	var pieces := func(pattern: String) -> Array:
		return view.find_children(pattern, "", true, false)
	var at: Vector2 = c.chop_pos()
	k.firewood = 0
	k.log_left = 0
	c.materials.log = 2
	k.changed.emit()
	var room_light: OmniLight3D = view.get_child(0).get_node("Interior").find_children("*", "OmniLight3D", false, false)[0]
	_check(room_light.light_cull_mask & Look.GROUND_LAYER == 0, "部屋の明かりは外の地面を照らさない")
	_check(pieces.call("ChopBlock*").size() == 1 and pieces.call("ChopBody*").size() == 1, "完成した小屋の東に薪割り台がある")
	_check(pieces.call("ChopLog*").is_empty() and pieces.call("*Woodpile*").is_empty(), "はじめは丸太も薪の山もない")
	player.global_position = Vector3(at.x + 0.9, 0, at.y)
	_check(main.furniture_line().contains("薪割り台"), "そばで案内が出る")
	figure._process(10.0)
	main._cabin_action()
	_check(k.firewood == k.SPLIT_FIRES and c.materials.log == 1 and hud._message.contains("薪を割った"), "H で 1 回割る")
	_check(figure.current_action() == "chop" and figure.current_tool() == "axe", "斧を振る動きをする")
	_check(pieces.call("ChopLog*").size() == 1 and pieces.call("*Woodpile*").size() == 1, "台に丸太がのり、壁際に薪が積まれる")
	var wide: float = pieces.call("ChopLog*")[0].scale.x
	figure._process(10.0)
	main._cabin_action()
	_check(pieces.call("ChopLog*")[0].scale.x < wide, "割っていくと丸太が細くなる")
	_check(pieces.call("*Woodpile*").size() == 2, "薪の山が増える")
	for _i in range(3):
		main._cabin_action()
	_check(k.firewood == k.LOG_FIRES and pieces.call("ChopLog*").is_empty(), "割り終えると台が空く")
	c.materials.log = 0
	figure._process(10.0)
	main._cabin_action()
	_check(hud._message.contains("割る丸太がない") and not figure.is_acting(), "丸太がなければ割れず、動かない")
	k.firewood = k.MAX_FIREWOOD
	k.changed.emit()
	var all: Array = pieces.call("*Woodpile*")
	_check(all.size() == ceili(k.MAX_FIREWOOD / float(view.FIRES_PER_PIECE)), "薪の山は積める量まで見える")
	var tallest := 0.0
	for p in all:
		tallest = maxf(tallest, p.position.y)
	_check(tallest < view.WALL_H, "薪の山は壁より低い(%.2fm)" % tallest)
	main._cabin_action()
	_check(hud._message.contains("十分ある"), "いっぱいなら割らない")
	# 庭には物を置けない
	var yard: Vector2 = c.site + Vector2(3.0, 0.0)
	_check(c.in_yard(yard) and c.blocks_plot(w.land.plot_center(yard)), "東の庭には区画を作れない")
	player.global_position = Vector3(yard.x, 0, yard.y)
	main._on_plant_tree(main.player_pos())
	_check(hud._message.contains("東の庭には") , "東の庭には木を植えられない")
	# 台から離れれば、今までどおり苗づくり
	player.global_position = Vector3(c.site.x + 3.2, 0, c.site.y - 1.9)
	_check(not c.is_at_chop_block(main.player_pos()), "台から離れると薪割りにならない")
	k.firewood = keep_wood
	k.log_left = 0
	c.materials.log = keep_logs
	k.changed.emit()
	player.global_position = keep_pos

# 腰掛け: 座ってテーブルの保存食を食べると、その日は少し速く歩ける
func _test_table_view() -> void:
	print("テーブルと腰掛け")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var figure = player._figure
	var view = main.get_node("Cabin")
	var c = w.cabin
	var k = w.kitchen
	var keep_pos: Vector3 = player.global_position
	var keep_basis: Basis = player._body.basis
	var stool: Vector2 = c.site + c.STOOL_OFFSET
	var press := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)
	k.ate_day = -1
	k.stock.sauce = 3
	k.changed.emit()
	player.global_position = Vector3(stool.x + 0.3, 0, stool.y)
	view._process(0.0)  # 中に入った
	_check(_room_pieces(view, "Stool").size() == 1, "腰掛けが見える")
	_check(_room_pieces(view, "Bench").size() == 1 and _room_pieces(view, "SideSeat").size() == 1, "家族の席(北の長椅子と西の腰掛け)もある")
	_check(main.furniture_line().contains("腰掛け"), "そばで案内が出る")
	figure._process(10.0)
	press.call(KEY_H)
	_check(hud.is_shop_open() and main._panel == "table" and not player.is_physics_processing(), "H で座って、歩かなくなる")
	_check(main.shop_title().contains("腰掛け") and main.shop_header().contains("調子が変わる"), "見出しが腰掛けになる")
	_check(not hud.status_text().contains("─ 持ち物 ─"), "座っているあいだは持ち物を重ねない")
	_check(figure.sitting and player._posing, "座る姿勢になる")
	player._pose.custom_step(10.0)
	figure._process(10.0)
	var seat: Vector3 = view.seat_spot()
	var hips_y: float = player._body.global_position.y + figure.HIP_Y
	_check(is_equal_approx(hips_y, seat.y), "腰が座面の高さにある(%.2fm)" % hips_y)
	_check(Vector2(player._body.global_position.x, player._body.global_position.z).distance_to(stool) < 0.01, "腰掛けの上にいる")
	var facing: Vector3 = -player._body.global_basis.z
	_check(facing.x < -0.9, "テーブルのほう(西)を向く")
	_check(absf(figure._leg_l.rotation.x - figure.SIT_LEG) < 0.05, "足を前へ伸ばす")
	var foot: Vector3 = figure._leg_l.get_node("Boot").global_position
	_check(foot.y > view.FLOOR_Y - 0.1 and foot.y < view.FLOOR_Y + 0.15, "足が床に着いている(%.2fm)" % (foot.y - view.FLOOR_Y))
	var rows: Array = main.kitchen_panel.table_rows()
	_check(rows.any(func(r): return r.id == "eat_sauce" and r.text.contains("トマトソース") and r.text.contains("3瓶") and r.text.contains("薪割りと雪かきが楽")), "持っている保存食と効果が並ぶ")
	_check(_room_pieces(view, "Food").size() == 3, "テーブルに 3 瓶ある")
	main._on_shop_action("eat_sauce")
	_check(k.stock.sauce == 2 and k.ate_today() and hud._message.contains("トマトソースを食べた") and hud._message.contains("温まる"), "選ぶと 1 つ食べて、効果を知らせる")
	_check(figure.current_action() == "eat" and figure.current_tool() == "bite", "座ったまま手を口へ運ぶ")
	_check(_room_pieces(view, "Food").size() == 2, "テーブルの瓶が減る")
	_check(main.shop_header().contains("1/3種類") and main.meal_line().contains("1/3種類") and main.meal_line().contains("薪割りと雪かきが楽"), "今日は何種類食べて、何が効いているか分かる")
	main.update_shovel(0.1, false)
	_check(player.speed_scale == 1.0, "トマトソースでは速く歩けない(系統が違う)")
	_check(main.kitchen_panel.table_rows().any(func(r): return r.id == "eat_sauce" and r.text.begins_with("今日は食べた")), "食べたものは一覧で分かる")
	figure._process(0.6)
	_check(figure._arm_r.rotation.x > 2.0, "手が口のほうへ上がる(%.2f rad)" % figure._arm_r.rotation.x)
	figure._process(10.0)
	main._on_shop_action("eat_sauce")
	_check(k.stock.sauce == 2 and hud._message.contains("同じものは") and not figure.is_acting(), "同じものは 1 日 1 つまで")
	k.stock.jam = 1
	k.stock.pirozhki = 1
	k.stock.pryanik = 1
	k.changed.emit()
	k.stock.sbiten = 1
	_check(main.kitchen_panel.table_rows().any(func(r): return r.id == "eat_sbiten" and r.text.contains("もう効いている")), "同じ系統の品は「もう効いている」と分かる")
	k.stock.sbiten = 0
	main._on_shop_action("eat_jam")
	_check(k.stock.jam == 0 and figure.current_action() == "eat", "種類が違えば食べられる")
	figure._process(10.0)
	main._on_shop_action("eat_pirozhki")
	_check(k.stock.pirozhki == 0 and main.shop_header().contains("3/3種類") and main.shop_header().contains("速く歩ける"), "3 種類まで食べられて、効果が並ぶ")
	figure._process(10.0)
	main._on_shop_action("eat_pryanik")
	_check(k.stock.pryanik == 1 and hud._message.contains("お腹いっぱい") and not figure.is_acting(), "4 つ目はお腹いっぱい")
	main.update_shovel(0.1, false)
	_check(is_equal_approx(player.speed_scale, k.MEAL_SPEED), "ピロシキを食べると速く歩ける")
	var w_forest_season: String = w.forest.season
	w.forest.set_season("winter")
	var seat_pos: Vector3 = player.global_position
	player.global_position = Vector3(c.site.x, 0, c.site.y + 8.0)  # 小屋の外で、画面を閉じて
	hud.close_shop()
	main._shovel_wait = 0.0
	main.update_shovel(0.1, true)
	_check(is_equal_approx(player.speed_scale, k.MEAL_SHOVEL_SPEED * k.MEAL_SPEED), "温まると雪かきしながらも速く歩ける")
	hud.open_shop()
	player.global_position = seat_pos
	w.forest.set_season(w_forest_season)
	k.stock.pryanik = 0
	k.changed.emit()
	press.call(KEY_H)
	_check(not hud.is_shop_open() and player.is_physics_processing() and not figure.sitting, "H で立ち上がる")
	player._pose.custom_step(10.0)
	figure._process(10.0)
	_check(not player._posing, "立つ動きが終わる")
	_check(absf(player._body.position.x) < 0.01 and absf(player._body.position.z) < 0.01, "体が足元に戻る")
	_check(absf(figure._leg_l.rotation.x) < 0.1, "足が戻る")
	main.update_shovel(0.1, false)
	_check(is_equal_approx(player.speed_scale, k.MEAL_SPEED), "立ったあとも速く歩ける")
	k.ate_day = w.forest.day_number() - 1
	main.update_shovel(0.1, false)
	_check(player.speed_scale == 1.0 and main.meal_line() == "", "次の日は切れて、もとの速さ")
	w.snow.cells.clear()
	w.snow.changed.emit()
	# 保存食がないとき
	k.stock.sauce = 0
	k.changed.emit()
	press.call(KEY_H)
	_check(main.kitchen_panel.table_rows().any(func(r): return r.id == "no_food"), "保存食がなければ、そう出る")
	main._on_shop_action("no_food")
	press.call(KEY_ESCAPE)
	_check(not hud.is_shop_open() and not figure.sitting, "Esc でも立ち上がる")
	player._pose.custom_step(10.0)
	figure._process(10.0)
	k.ate_day = -1
	k.ate_foods = []
	k.stock.sauce = 0
	k.changed.emit()
	player._body.basis = keep_basis
	player.global_position = keep_pos
	view._process(0.0)

# 親しさ: 見出しと持ち物に出て、言葉が増え、贈り物をくれて、上がると知らせる
func _test_closeness_view() -> void:
	print("近所の人との親しさ")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var vs = w.visitors
	var keep_visit: Dictionary = vs.visit.duplicate(true)
	var today: int = w.forest.day_number()
	var keep_close: Dictionary = vs.closeness.duplicate()
	var open := func(kind: String, extra := {}) -> void:
		var v := {"day": today, "who": "nina", "kind": kind, "done": false, "line": 0}
		v.merge(extra)
		vs.visit = v
		vs.changed.emit()
		main._panel = "visitor"
		player.set_physics_process(false)
		hud.open_shop()
	for id in vs.closeness:
		vs.closeness[id] = 0
	open.call("chat")
	_check(main.shop_title() == "加藤さん(顔見知り)", "見出しに親しさが出る")
	_check(main.visitor_talk.visitor_chat_lines("nina").size() == main.visitor_talk.VISITOR_CHATS.nina.size(), "顔見知りの言葉はそのまま")
	_check(main.neighbors_line().contains("加藤さん 顔見知り") and main.neighbors_line().contains("伊藤さん 顔見知り"), "持ち物に全員の親しさが出る")
	hud.close_shop()
	hud.inventory_open = true
	_check(hud.status_text().contains("近所の人:"), "Tab で見られる")
	hud.inventory_open = false
	hud.open_shop()
	# 段階が上がると言葉が増える。どの人のどの段階にも言葉がある
	for who in vs.CAST:
		var base: int = main.visitor_talk.VISITOR_CHATS[who].size()
		_check(main.visitor_talk.VISITOR_CHATS_CLOSE[who].size() == vs.LEVELS.size() - 1, "%s の段階ごとの言葉がある" % who)
		for level in range(1, vs.LEVELS.size()):
			vs.closeness[who] = vs.LEVELS[level]
			_check(main.visitor_talk.visitor_chat_lines(who).size() == base + level * 2, "%s は段階 %d で言葉が増える" % [who, level])
			for line in main.visitor_talk.VISITOR_CHATS_CLOSE[who][level - 1]:
				_check(line.contains("\n"), "2 行で読める: %s" % line.substr(0, 8))
		vs.closeness[who] = 0
	vs.closeness.nina = vs.LEVELS[1]
	vs.visit.line = main.visitor_talk.VISITOR_CHATS.nina.size()  # 増えた言葉の 1 つ目
	_check(main.visitor_talk.visitor_text() == main.visitor_talk.VISITOR_CHATS_CLOSE.nina[0][0], "増えた言葉を話す")
	vs.closeness.nina = vs.LEVELS[1] - 1
	# 話し終えると、段階が上がったことを知らせる
	vs.visit.line = 0
	main._close_shop()
	_check(vs.closeness.nina == vs.LEVELS[1] and hud._message.contains("顔なじみになった"), "親しくなると知らせる")
	_check(vs.last_level_up == "", "知らせは 1 回だけ")
	# 頼みごとに応えて上がると、お礼の文言に足す
	w.garden.produce.tomato = 5
	vs.closeness.nina = vs.LEVELS[2] - 1
	open.call("request", {"item": "tomato", "amount": 5, "reward": {"type": "money", "amount": 260}})
	main._on_shop_action("give")
	_check(hud._message.contains("260₽をもらった") and hud._message.contains("親しくなった"), "お礼といっしょに知らせる")
	# 贈り物
	var gift := {"type": "item", "item": "pickles", "count": 2}
	var keep_pickles: int = w.kitchen.stock.pickles
	open.call("gift", {"reward": gift})
	_check(main.visitor_talk.visitor_text().contains("きゅうりの塩漬け 2瓶"), "贈り物の中身を話す")
	_check(main.visitor_talk.visitor_line().contains("加藤さん"), "HUD に来ていることが出る")
	_check(main.visitor_talk.visitor_rows().any(func(r): return r.id == "receive" and r.text.contains("塩漬け 2瓶")), "受け取る行が出る")
	var view = main.get_node("Visitor")
	view._state = "wait"
	view._show_mark()
	var marked: Material = view._mark.get_child(0).material_override
	_check(marked == view._request_mat, "贈り物があると橙の印")
	main._on_shop_action("receive")
	_check(w.kitchen.stock.pickles == keep_pickles + 2 and hud._message.contains("もらった") and not vs.is_here(), "受け取ると増えて帰っていく")
	w.kitchen.stock.pickles = keep_pickles
	# 薪の贈り物の文言
	_check(main.visitor_talk.reward_text({"type": "firewood", "count": 2}) == "薪 2回分", "薪の文言")
	_check(main.visitor_talk.reward_text({"type": "item", "item": "honey", "count": 1}) == "はちみつ 1kg", "はちみつの文言")
	# 片づけ
	for id in keep_close:
		vs.closeness[id] = keep_close[id]
	vs.last_level_up = ""
	vs.visit = keep_visit
	vs.changed.emit()
	if hud.is_shop_open():
		main._close_shop()
	player.set_physics_process(true)
	main._panel = "market"

# 市場のページ: どのページも画面に収まり、全部の品にたどり着ける
func _test_market_pages() -> void:
	print("市場のページ")
	var w = main.world
	var hud = main.get_node("HUD")
	var ids := func(rows: Array) -> Array:
		return rows.map(func(r): return r.id)
	var keep := {}
	for item in w.market.SELL_PRICES:
		keep[item] = main.produce_count(item)
	var pile_set := func(item: String, n: int) -> void:
		w.market.pile_of(item)[w.market.key_of(item)] = n
	# 全部の品を持っている、いちばん行が多い状態
	for item in w.market.SELL_PRICES:
		pile_set.call(item, 3)
	main._panel = "market"
	main.market_panel._buy_page = 0
	main.market_panel._sell_page = 0
	hud.open_shop()
	var seen := {}
	var tallest := 0
	for buy_step in range(main.market_panel.BUY_PAGES.size()):
		for sell_step in range(main.market_panel.SELL_PAGES.size()):
			var rows: Array = main.visible_shop_rows()
			for id in ids.call(rows):
				seen[id] = true
			tallest = maxi(tallest, rows.filter(func(r): return r.column == 0).size())
			tallest = maxi(tallest, rows.filter(func(r): return r.column == 1).size())
			_check(hud._shop.get_combined_minimum_size().y <= 648.0, "画面の高さに収まる(買う %d・売る %d: %.0fpx)" % [main.market_panel._buy_page, main.market_panel._sell_page, hud._shop.get_combined_minimum_size().y])
			main._on_shop_action("page_sell")
		main._on_shop_action("page_buy")
	_check(main.market_panel._buy_page == 0 and main.market_panel._sell_page == 0, "ページは一周すると最初に戻る")
	_check(tallest <= 15, "1 列は多くても 15 行(%d 行)" % tallest)
	var missing := []
	for g in w.market.GOODS:
		if w.market.sells(g) and not seen.has(g.id):  # その土地で育たない木は並ばない(県を選ぶ前は、県を選んで足した木)
			missing.append(g.id)
	for item in w.market.SELL_PRICES:
		if not seen.has("sell_" + item):
			missing.append(item)
	_check(missing.is_empty(), "どの品にもたどり着ける(足りない: %s)" % str(missing))
	_check(hud._shop_columns[0].get_child(0).text.contains("押すと次: 森の木の苗木"), "1 行目で次のページが分かる")
	_check(hud._shop_columns[1].get_child(0).text.contains("根菜といも 7種類"), "次のページに持っている数が分かる(持っていれば、県を選ぶ前の土地に育たない野菜も売れる)")
	# 押すと買う列が変わる。フォーカスはページの行に残る
	hud._shop_columns[0].get_child(0).grab_focus()
	main._on_shop_action("page_buy")
	_check(hud._shop_columns[0].get_child(1).text.contains("の苗木(樹齢"), "森の木の苗木のページになる")
	_check(hud._shop_columns[0].get_child(0).has_focus(), "続けて押せるように、フォーカスが残る")
	# ほかの画面にページの行は出ない
	main._panel = "kitchen"
	_check(main.kitchen_panel.kitchen_rows()[0].id == "page_cook" and main.visible_shop_rows().all(func(r): return not r.has("page") or r.page == main.kitchen_panel._cook_page), "ストーブの画面は料理のページで分ける")
	main._panel = "market"
	main.market_panel._buy_page = 0
	main.market_panel._sell_page = 0
	hud.close_shop()
	for item in keep:
		pile_set.call(item, keep[item])
	w.market.changed.emit()

func _test_chop_collision() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = main.world.cabin.chop_pos()
	var east := Transform3D(Basis.IDENTITY, Vector3(at.x + 1.5, 0, at.y))
	_check(player.test_move(east, Vector3(-1.5, 0, 0)), "薪割り台は通り抜けられない")
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x + 1.5, 0, at.y + 1.5))
	_check(not player.test_move(south, Vector3(0, 0, -1.0)), "台の横は歩ける")

func _test_feeder_collision() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = main.world.feeders.feeders[0].pos
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y + 2.0))
	_check(player.test_move(south, Vector3(0, 0, -2.0)), "餌台は通り抜けられない")
	_check(not player.test_move(south, Vector3(1.5, 0, 0)), "餌台の横は歩ける")

func _test_hive_collision() -> void:
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = main.world.bees.hives[0].pos
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y + 2.0))
	_check(player.test_move(south, Vector3(0, 0, -2.0)), "巣箱は通り抜けられない")
	_check(not player.test_move(south, Vector3(1.5, 0, 0)), "巣箱の横は歩ける")

func _test_hint_panel() -> void:
	print("ヒントの表示")
	var w = main.world
	var g = w.guide
	var hud = main.get_node("HUD")
	var panel: PanelContainer = hud._hint_panel
	var press := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)
	g.current = ""
	hud._update_hint()
	_check(not panel.visible, "ヒントがなければ何も出ない")
	g.current = "broke"
	hud._update_hint()
	_check(panel.visible and hud._hint_label.text.contains("お金と種") and hud._hint_label.text.contains("K で閉じる"), "ヒントが右上に出る")
	main._panel = "market"
	hud.open_shop()
	hud._update_hint()
	_check(not panel.visible, "市場の画面を開いているあいだは隠す")
	hud.close_shop()
	hud.open_diary("日記")
	hud._update_hint()
	_check(not panel.visible, "日記を開いているあいだは隠す")
	hud.close_diary()
	hud._update_hint()
	_check(panel.visible, "閉じるとまた出る")
	press.call(KEY_K)
	_check(g.current == "" and "broke" in g.seen, "K で閉じる")
	hud._update_hint()
	_check(not panel.visible, "閉じると消える")
	g.seen.erase("broke")

func _test_visitor_view() -> void:
	print("訪ねてくる人")
	var w = main.world
	var vs = w.visitors
	var view: Node3D = main.get_node("Visitor")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var today: int = w.forest.day_number()
	# 歩かせる: 動かなくなるまで進める
	var walk := func(state: String) -> void:
		for _i in range(400):
			if view.state() == state:
				return
			view.step(0.1)
	var press := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)

	# 来ない日
	vs.visit = {"day": today}
	view.sync_visit()
	_check(view.state() == "away" and main.visitor_talk.visitor_line() == "", "来ない日は誰もいない")
	player.global_position = Vector3(-20, 0, -10)
	press.call(KEY_C)
	_check(not hud.is_shop_open(), "誰もいなければ C を押しても何も起きない")

	# 頼みごとの日: 入口から歩いて来て、足元の近くで待つ
	vs.visit = {"day": today, "who": "nina", "kind": "request", "item": "tomato", "amount": 5, "reward": {"type": "money", "amount": 260}, "done": false, "line": 0}
	w.garden.produce.tomato = 3
	view.sync_visit()
	_check(view.state() == "arrive" and view.ground_pos() == view.GATE, "土地の入口から来る")
	var figure: Node3D = view._figure
	_check(figure != null and figure.name.contains("nina"), "加藤さんの姿が出る")
	view.step(0.1)
	_check(figure.moving and view.ground_pos() != view.GATE, "歩いて来る")
	walk.call("wait")
	var spot: Vector2 = view.ground_pos()
	_check(view.state() == "wait" and not figure.moving, "着くと止まる")
	_check(spot.distance_to(main.player_pos()) <= view.GOAL_RADII[0] + 0.01, "足元の近くで待つ(%.1fm)" % spot.distance_to(main.player_pos()))
	_check(spot.y < main.player_pos().y, "プレイヤーの北に立つ(顔がカメラのほうを向く)")
	_check(figure.current_action() == "wave", "着くと手を振る")
	figure._process(0.5)
	_check(figure._arm_r.rotation.x > 1.0, "手を上げている")
	figure._process(10.0)
	_check(not figure.is_acting() and absf(figure._arm_r.get_parent().rotation.z - figure.ARM_SPREAD) < 0.01, "振り終えると腕が戻る")
	view.step(0.1)
	var facing: Vector3 = -figure.global_basis.z
	view.step(10.0)
	facing = -figure.global_basis.z
	var to_player: Vector2 = (main.player_pos() - spot).normalized()
	_check(Vector2(facing.x, facing.z).dot(to_player) > 0.95, "プレイヤーのほうを向く")
	_check(view._mark.visible and view._mark.get_child(0).material_override == view._request_mat, "頼みごとがあると橙の印が出る")

	# 色は人ごとに違い、プレイヤーの色は変わらない
	var tunic: MeshInstance3D = figure.get_node("Hips/Upper/Tunic")
	var player_tunic: MeshInstance3D = player.get_node("Body/Figure/Hips/Upper/Tunic")
	_check(tunic.material_override.albedo_color == view.LOOKS.nina.look.TUNIC, "加藤さんの服の色になっている")
	_check(player_tunic.material_override.albedo_color == player.get_node("Body/Figure").TUNIC, "プレイヤーの服の色は変わらない")

	# HUD の案内: 離れていると向きと距離、近いと C
	player.global_position = Vector3(spot.x + 20, 0, spot.y)
	var far_line: String = main.visitor_talk.visitor_line()
	_check(far_line.contains("加藤さん") and far_line.contains("西") and far_line.contains("20m") and far_line.contains("頼みごと"), "離れていると向きと距離が出る: %s" % far_line)
	press.call(KEY_C)
	_check(not hud.is_shop_open(), "離れていると話せない")
	_check(hud._message.contains("加藤さん"), "どこにいるかを知らせる")
	player.global_position = Vector3(spot.x + 2, 0, spot.y)
	_check(main.visitor_talk.visitor_line().contains("C で話す"), "近いと C の案内が出る")
	_check(main.kitchen_panel.diary_text().contains("加藤さんの頼みごとがまだ"), "日記にも出る")
	_check(main.compass(Vector2(1, 0)) == "東" and main.compass(Vector2(0, -1)) == "北" and main.compass(Vector2(-1, 1)) == "南西", "向きの文言が合う")

	# 話す: 足りないと渡せない
	press.call(KEY_C)
	_check(hud.is_shop_open() and main._panel == "visitor" and not player.is_physics_processing(), "C で話す画面が開き、歩かなくなる")
	_check(figure.current_action() == "wave", "話しかけると手を振る")
	_check(main.shop_title().begins_with("加藤さん"), "見出しが名前になる")
	var text: String = main.shop_header()
	_check(text.contains("トマト") and text.contains("5kg") and text.contains("260₽"), "何を頼むかが分かる: %s" % text)
	_check(not hud.status_text().contains("─ 持ち物 ─"), "話す画面には持ち物を重ねない")
	_check(main.visitor_talk.visitor_rows().any(func(r): return r.id == "give" and r.text.contains("トマト 3kg")), "持っている量が分かる")
	main._on_shop_action("give")
	_check(hud._message.contains("あと2kg足りない") and vs.is_here() and hud.is_shop_open(), "足りなければ足りない量を知らせる")
	press.call(KEY_C)
	_check(not hud.is_shop_open() and player.is_physics_processing() and vs.is_here(), "C で閉じても、まだ待っている(断っても罰はない)")
	_check(main._panel == "market", "閉じると市場の画面に戻る")

	# 渡す: お礼をもらって帰っていく
	w.garden.produce.tomato = 5
	var money: int = w.market.money
	press.call(KEY_C)
	main._on_shop_action("give")
	_check(w.market.money == money + 260 and w.garden.produce.tomato == 0, "渡すとお礼をもらう")
	_check(hud._message.contains("260₽") and hud._message.contains("ありがとう"), "お礼の文言: %s" % hud._message)
	_check(not hud.is_shop_open() and player.get_node("Body/Figure").current_action() == "pick", "画面が閉じて、渡す動きをする")
	player.get_node("Body/Figure")._process(10.0)
	view.sync_visit()
	_check(view.state() == "leave" and not view._mark.visible, "帰っていく。印は消える")
	walk.call("away")
	_check(view.state() == "away" and view._figure == null, "入口まで行くと消える")
	_check(main.visitor_talk.visitor_line() == "", "帰ると案内が消える")

	# 話すだけの日: 話し終えると帰る
	vs.visit = {"day": today, "who": "pavel", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(-20, 0, -10)
	view.sync_visit()
	walk.call("wait")
	_check(view._mark.get_child(0).material_override == view._chat_mat, "話すだけの日は白い印")
	_check(view._figure.get_node("Hips/Upper/Head").get_child_count() > 2, "帽子などが付いている")
	press.call(KEY_C)
	_check(main.shop_title().begins_with("伊藤さん") and main.shop_header().contains("明日は"), "伊藤さんは明日の空模様を話す: %s" % main.shop_header())
	_check(main.visitor_talk.visitor_rows().any(func(r): return r.id == "chat_end"), "別れの行が出る")
	main._on_shop_action("chat_end")
	_check(not hud.is_shop_open() and not vs.is_here(), "話し終えると用が済む")
	view.sync_visit()
	_check(view.state() == "leave", "帰っていく")
	view.sync_visit()
	press.call(KEY_ESCAPE)
	walk.call("away")

	# Esc で閉じても帰る
	vs.visit = {"day": today, "who": "tanya", "kind": "chat", "done": false, "line": 1}
	view.sync_visit()
	walk.call("wait")
	var tanya_scale: float = view._figure.scale.x
	_check(tanya_scale < 1.0, "ゆいちゃんは体が小さい")
	press.call(KEY_C)
	press.call(KEY_ESCAPE)
	_check(not vs.is_here(), "Esc で閉じても話し終えたことになる")
	view.sync_visit()
	walk.call("away")

	# 小屋があると回り込む。小屋の上で待たない
	var c = w.cabin
	var cabin_rect: Rect2 = c.rect()
	var inside := false
	var north: Vector2 = c.site + Vector2(0, -6)
	var pts: Array = view.route(view.GATE, north)
	var at: Vector2 = view.GATE
	for p in pts:
		for i in range(21):
			if cabin_rect.has_point(at.lerp(p, i / 20.0)):
				inside = true
		at = p
	_check(pts.size() >= 2 and not inside and pts[-1] == north, "小屋を通り抜けず、回り込む(%d 点)" % pts.size())
	var straight: Array = view.route(Vector2(0, 49), Vector2(0, 40))
	_check(straight == [Vector2(0, 40)], "何もなければまっすぐ")
	var goal: Vector2 = view.goal_near(c.site)
	_check(not cabin_rect.has_point(goal) and view._is_free(goal), "小屋の中にいるときは、外で待つ")
	var pond_save = w.land.pond
	w.land.pond = Vector2(0, 35)
	var pond_pts: Array = view.route(view.GATE, Vector2(0, 25))
	var in_pond := false
	at = view.GATE
	for p in pond_pts:
		for i in range(21):
			if at.lerp(p, i / 20.0).distance_to(w.land.pond) < w.land.POND_RADIUS:
				in_pond = true
		at = p
	_check(not in_pond, "池も回り込む")
	w.land.pond = pond_save
	var edge_goal: Vector2 = view.goal_near(Vector2(0, 56))
	_check(absf(edge_goal.y) <= 49.5, "プレイヤーが土地の外にいても、土地の中で待つ")

	# プレイヤーをすり抜けない: 北で待っていて、南の入口へ帰るとき
	var f = w.forest
	var saved_trees: Array = f.trees.duplicate()
	f.trees.clear()  # 前のテストの木で立つ場所が変わらないように
	vs.visit = {"day": today, "who": "nina", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(0, 0, 8)  # 入口の真北。まっすぐ帰ると体を通る
	view.sync_visit()
	walk.call("wait")
	_check(view.ground_pos().y < main.player_pos().y and absf(view.ground_pos().x - main.player_pos().x) < 0.01, "前提: プレイヤーの真北で待っている")
	vs.finish_chat()
	view.sync_visit()
	var closest := 99.0
	for _i in range(400):
		if view.state() == "away":
			break
		view.step(0.05)
		closest = minf(closest, view.ground_pos().distance_to(main.player_pos()))
	_check(view.state() == "away" and closest >= view.AVOID_RADIUS - 0.05, "帰るときプレイヤーをすり抜けない(いちばん近くて %.2fm)" % closest)

	# 来るときも、プレイヤーをすり抜けない(プレイヤーの北へ回り込む)
	vs.visit = {"day": today, "who": "nina", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(0, 0, 30)  # 入口の真北
	view.sync_visit()
	closest = 99.0
	for _i in range(400):
		if view.state() == "wait":
			break
		view.step(0.05)
		closest = minf(closest, view.ground_pos().distance_to(main.player_pos()))
	_check(view.state() == "wait" and closest >= view.AVOID_RADIUS - 0.05, "来るときプレイヤーをすり抜けない(いちばん近くて %.2fm)" % closest)

	# 歩いている途中にプレイヤーが道へ入っても、よけて進む
	vs.finish_chat()
	view.sync_visit()
	view.step(0.2)
	var ahead: Vector2 = view.ground_pos() + (view._route_points[0] - view.ground_pos()).normalized() * 1.5
	player.global_position = Vector3(ahead.x, 0, ahead.y)
	closest = 99.0
	for _i in range(400):
		if view.state() == "away":
			break
		view.step(0.05)
		closest = minf(closest, view.ground_pos().distance_to(main.player_pos()))
	_check(view.state() == "away", "道をふさがれても、よけて帰り着く")
	_check(closest >= view.AVOID_RADIUS - 0.2, "途中で入ってきたプレイヤーをよける(いちばん近くて %.2fm)" % closest)

	# 行き先にプレイヤーが立っていても、止まらない(周りを回り続けない)
	vs.visit = {"day": today, "who": "nina", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(0, 0, 20)
	view.sync_visit()
	var goal_spot: Vector2 = view._route_points[-1]
	player.global_position = Vector3(goal_spot.x, 0, goal_spot.y)  # 待つはずの場所へ先回りする
	for _i in range(400):
		if view.state() == "wait":
			break
		view.step(0.05)
	_check(view.state() == "wait" and view.can_talk(main.player_pos()), "待つ場所にプレイヤーが立っていても、そばで止まって話せる")
	vs.finish_chat()
	view.sync_visit()
	player.global_position = Vector3(view.GATE.x, 0, view.GATE.y)  # 入口に立ちふさがる
	for _i in range(400):
		if view.state() == "away":
			break
		view.step(0.05)
	_check(view.state() == "away", "入口にプレイヤーが立っていても帰れる")

	# 木をすり抜けない
	for z in [40.0, 30.0, 20.0]:
		f.trees.append({"pos": Vector2(0, z), "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 20.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	# 芽が出ていない種は避けない
	f.trees.append({"pos": Vector2(0, 45), "species": "birch", "form": "seed", "planted_at": f._now(), "start_age": 0.0, "sprouts": false, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	player.global_position = Vector3(30, 0, 0)
	var tree_pts: Array = view.route(view.GATE, Vector2(0, 10))
	var hit_tree := false
	at = view.GATE
	for p in tree_pts:
		var d: float = at.distance_to(p)
		for i in range(int(d * 10.0) + 1):
			var q: Vector2 = at.lerp(p, i / maxf(d * 10.0, 1.0))
			for z in [40.0, 30.0, 20.0]:
				if q.distance_to(Vector2(0, z)) < 0.5:
					hit_tree = true
		at = p
	_check(not hit_tree and tree_pts.size() > 1, "幹の並びを回り込む(%d 点)" % tree_pts.size())
	_check(view.route(view.GATE, Vector2(0, 47)) == [Vector2(0, 47)], "芽が出ていない種は避けない")
	_check(not view._is_free(Vector2(0, 30.3)), "木のすぐそばには立たない")
	f.trees.assign(saved_trees)
	vs.visit = {"day": today}
	view.sync_visit()

	# 手詰まりのとき: 分けてくれる
	var keep_money: int = w.market.money
	var keep_seeds: Dictionary = w.garden.seeds.duplicate()
	var keep_produce: Dictionary = w.garden.produce.duplicate()
	var keep_stock: Dictionary = w.kitchen.stock.duplicate()
	var keep_apple: int = int(f.produce.apple)
	var keep_crops: Array = w.garden.crops.duplicate()
	var keep_pots: Array = w.seedlings.pots.duplicate()
	var keep_ready: Dictionary = w.seedlings.ready.duplicate()
	var keep_trees: Array = f.trees.duplicate()
	var keep_pot: Dictionary = w.kitchen.pot.duplicate()
	f.trees.clear()  # 秋に実るリンゴがあると手詰まりにならない
	w.kitchen.pot = {}
	w.market.money = 20
	for k in w.garden.seeds:
		w.garden.seeds[k] = 0
	for k in w.garden.produce:
		w.garden.produce[k] = 0
	for k in w.kitchen.stock:
		w.kitchen.stock[k] = 0
	for k in w.seedlings.ready:
		w.seedlings.ready[k] = 0
	f.produce.apple = 0
	w.garden.crops.clear()
	w.seedlings.pots.clear()
	f.set_season("autumn")
	_check(vs.is_stuck(), "前提: 手詰まり")
	vs.visit = {"day": today, "who": "tanya", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(-20, 0, 8)
	view.sync_visit()
	walk.call("wait")
	press.call(KEY_C)
	_check(vs.has_help() and hud.is_shop_open(), "話しかけると、手詰まりなら分けてくれる")
	var help_text: String = main.shop_header()
	_check(help_text.contains("ラディッシュの種 3つ"), "何をくれるかが分かる: %s" % help_text)
	_check(main.visitor_talk.visitor_rows().any(func(r): return r.id == "receive"), "受け取る行が出る")
	press.call(KEY_C)
	_check(vs.has_help() and vs.is_here(), "閉じても、まだ待っている")
	view.sync_visit()
	_check(view._mark.get_child(0).material_override == view._request_mat, "分けてくれるものがあると橙の印")
	player.global_position = Vector3(-20, 0, 40)
	_check(main.visitor_talk.visitor_line().contains("渡したいものがある"), "離れていても分かる: %s" % main.visitor_talk.visitor_line())
	player.global_position = Vector3(view.ground_pos().x, 0, view.ground_pos().y + 2)
	press.call(KEY_C)
	main._on_shop_action("receive")
	_check(w.garden.seeds.radish == 3 and not vs.is_here() and not hud.is_shop_open(), "受け取ると種が増えて、帰っていく")
	_check(hud._message.contains("ゆいちゃん") and hud._message.contains("3つ"), "もらった文言: %s" % hud._message)
	view.sync_visit()
	_check(view.state() == "leave", "受け取ると帰っていく")
	walk.call("away")
	# 冬はお金
	w.garden.seeds.radish = 0
	f.set_season("winter")
	vs.visit = {"day": today, "who": "pavel", "kind": "chat", "done": false, "line": 0}
	player.global_position = Vector3(-20, 0, 8)
	view.sync_visit()
	walk.call("wait")
	press.call(KEY_C)
	_check(main.shop_header().contains("200₽") and main.shop_header().contains("冬"), "冬はお金をくれる: %s" % main.shop_header())
	main._on_shop_action("receive")
	_check(w.market.money == 220, "受け取ると所持金が増える")
	view.sync_visit()
	walk.call("away")
	f.set_season("autumn")
	w.market.money = keep_money
	w.garden.seeds.assign(keep_seeds)
	w.garden.produce.assign(keep_produce)
	w.kitchen.stock.assign(keep_stock)
	w.seedlings.ready.assign(keep_ready)
	f.produce.apple = keep_apple
	w.garden.crops.assign(keep_crops)
	w.seedlings.pots.assign(keep_pots)
	f.trees.assign(keep_trees)
	w.kitchen.pot = keep_pot

	# 日記に明日来る人が出る。今日の日付に左右されないよう、明日が訪問日の日と、そうでない日の両方にずらして見る
	# (前は今日の日付で片方しか通らず、名前を地方ごとにしたとき(64bb1de)の CAST[..].name が残っていた。2026-12-07)
	var keep_offset: int = w.time.offset_seconds
	var visit_shift := -1
	var quiet_shift := -1
	for d in range(vs.VISIT_CYCLE):
		if vs.is_visit_day(today + d + 1):
			visit_shift = d if visit_shift < 0 else visit_shift
		elif quiet_shift < 0:
			quiet_shift = d
	w.time.shift_days(visit_shift)
	var who: String = vs.who_on(w.forest.day_number() + 1)
	_check(main.kitchen_panel.diary_text().contains("%sが来そう" % vs.name_of(who)), "明日来る人が日記に出る(%s)" % vs.name_of(who))
	w.time.offset_seconds = keep_offset
	w.time.shift_days(quiet_shift)
	_check(not main.kitchen_panel.diary_text().contains("が来そう"), "明日来ない日は出ない")
	w.time.offset_seconds = keep_offset
	vs.visit = {"day": today}
	player.global_position = Vector3(20, 0, 23)

func _test_wildlife_view() -> void:
	print("土地に来る生き物")
	var w = main.world
	var f = w.forest
	var wl = w.wildlife
	var view: Node3D = main.get_node("Wildlife")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	const NOON := {"month": 10, "day": 15, "hour": 12, "minute": 0, "second": 0}
	const MIDNIGHT := {"month": 10, "day": 15, "hour": 23, "minute": 30, "second": 0}
	# まっさらにして始める
	var saved_trees: Array = f.trees.duplicate()
	var saved_crops: Array = w.garden.crops.duplicate()
	var saved_plots: Array = w.land.plots.duplicate()
	f.trees.clear()
	w.garden.crops.clear()
	w.land.plots.clear()
	f.set_season("autumn")
	f.last_day = f.today()
	f.today_event = "birch_seed"
	w.clock.fixed_now = NOON
	player.global_position = Vector3(-30, 0, 30)
	view.sync_animals()
	_check(view._animals.is_empty(), "何もない土地には何もいない")

	# 木と畑を足すと現れる
	for i in range(12):
		f.trees.append({"pos": Vector2(i * 4 - 20, -30), "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 8.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	for i in range(8):
		w.land.plots.append(Vector2(i * 3 + 1.5, -40.5))
	w.garden.crops.append({"pos": Vector2(1.5, -40.5), "kind": "radish", "sown_day": w.garden.day_number(), "water_days": 0, "last_watered": "", "head": 0.0})
	view.sync_animals()
	var want: Dictionary = wl.counts()
	for id in want:
		_check(view.count(id) == want[id], "%s が %d 匹いる" % [wl.SPECIES[id].name, want[id]])
	_check(want.has("sparrow") and want.has("squirrel") and want.has("butterfly") and want.has("bee"), "前提: 昼の 4 種類")
	view.sync_animals()
	_check(view.count("sparrow") == want.sparrow, "見直しても増えすぎない")
	for a in view._animals:
		var ok: bool = a.node.get_child_count() > 0 and wl.is_free(a.pos) and a.node.is_inside_tree()
		if not ok:
			_check(false, "%s の置き場所" % a.id)
	_check(view._animals.all(func(a): return a.pos.distance_to(a.home) <= 3.5), "住みかの近くにいる")

	# 歩く: 止まっている時間がすぎると動く
	var bird: Dictionary = view._animals.filter(func(a): return a.id == "sparrow")[0]
	bird.wait = 0.0
	var from: Vector2 = bird.pos
	view._walk(bird, 0.01, Vector2(500, 500))
	_check(bird.mode == "walk", "時間がたつと歩きだす")
	for _i in range(20):
		view._walk(bird, 0.05, Vector2(500, 500))
	_check(bird.pos != from or bird.mode == "idle", "歩いて動く")
	_check(bird.pos.distance_to(bird.home) <= view.MOVES.sparrow.roam + 0.01, "住みかの範囲にいる")

	# プレイヤーが近づくと逃げる
	bird.mode = "idle"
	bird.wait = 5.0
	var near: Vector2 = bird.pos + Vector2(1.0, 0)
	view._walk(bird, 0.02, near)
	_check(bird.mode == "flee", "近づくと小鳥が逃げる")
	_check(bird.target.distance_to(near) > bird.pos.distance_to(near), "プレイヤーから離れる向きに逃げる")
	_check(bird.target.distance_to(bird.from) > view.MOVES.sparrow.roam, "住みかの範囲より遠くまで逃げる(%.1fm)" % bird.target.distance_to(bird.from))
	# 土地の端では、向きを振って土地の中へ逃げる
	var edge_goal: Vector2 = view._flee_goal(Vector2(49, 0), Vector2.RIGHT, 12.0, bird)
	_check(wl.is_free(edge_goal) and edge_goal.distance_to(Vector2(48, 0)) > 3.0, "土地の端でも、外へ出ずに逃げる")
	var flap_max := 0.0
	for _i in range(10):
		view._walk(bird, 0.05, near)
		flap_max = maxf(flap_max, absf(bird.wings[0].rotation.z))
	_check(bird.node.position.y > 0.1, "小鳥は飛んで逃げる(高さ %.2f)" % bird.node.position.y)
	_check(flap_max > 0.3 and is_equal_approx(bird.wings[0].rotation.z, -bird.wings[1].rotation.z), "飛ぶときは左右の羽で羽ばたく(%.2f rad)" % flap_max)
	_check(bird.wings[0].rotation.y == 0.0, "飛ぶときは羽を広げる")
	var landed_at: Vector2 = bird.target
	for _i in range(100):
		if bird.mode != "flee":
			break
		view._walk(bird, 0.05, Vector2(500, 500))
	_check(bird.mode == "idle" and bird.node.position.y < 0.2, "逃げ終わると地面に降りる")
	_check(bird.pos == landed_at and bird.wait >= view.FLEE_REST_MIN, "逃げたあとはしばらくそこに留まる(%.1f 秒)" % bird.wait)
	# 羽の先が尾のほう(+z)を向いていれば、たためている
	var wing_tip: Vector3 = bird.wings[1].basis * Vector3.RIGHT
	var wing_tip_l: Vector3 = bird.wings[0].basis * Vector3.LEFT
	_check(wing_tip.z > 0.9 and wing_tip_l.z > 0.9, "降りると羽を背中へたたむ")
	# 仲良しなら逃げない(2026-12-03)。止まって、こちらを向く
	var keep_friend: int = w.pests.friendship
	w.pests.friendship = w.pests.FRIEND_SAFE
	bird.mode = "walk"
	var tame_at: Vector2 = bird.pos
	var tame_near: Vector2 = bird.pos + Vector2(1.0, 0)
	view._walk(bird, 0.02, tame_near)
	_check(bird.mode == "idle" and bird.pos == tame_at, "仲良しなら、近づいても小鳥は逃げずに止まる")
	_check(is_equal_approx(bird.node.rotation.y, atan2(-1.0, 0.0)), "近づいた人のほうを向く")
	for _i in range(20):
		view._walk(bird, 0.1, tame_near)
	_check(bird.mode == "idle" and bird.pos == tame_at, "そばにいるあいだは止まったまま")
	bird.wait = 0.0  # 止まっている時間がすぎたとする
	view._walk(bird, 0.1, Vector2(500, 500))
	_check(bird.mode == "walk", "離れると、また歩きだす")
	_check(view.stays_near("boar") and view.stays_near("hare") and not view.stays_near("migrant"), "渡り鳥は通りすがりなので、仲良しでも逃げる")
	w.pests.friendship = keep_friend
	_check(not view.stays_near("sparrow"), "仲良しでなくなると、また逃げる")

	# 虫はひらひら飛ぶ。住みかから離れすぎない
	var butterfly: Dictionary = view._animals.filter(func(a): return a.id == "butterfly")[0]
	var y_seen := []
	var far_seen := 0.0
	for _i in range(60):
		view._flutter(butterfly, 0.1)
		y_seen.append(butterfly.node.position.y)
		far_seen = maxf(far_seen, Vector2(butterfly.node.position.x, butterfly.node.position.z).distance_to(butterfly.home))
	_check(y_seen.min() > 0.3 and y_seen.max() < 1.5, "チョウは野菜の上を飛ぶ")
	_check(far_seen < view.FLUTTER_RADIUS * 1.3, "チョウは畑から離れすぎない(%.1fm)" % far_seen)

	# 夜になると入れかわる
	w.clock.fixed_now = MIDNIGHT
	view.sync_animals()
	_check(view.count("sparrow") == 0 and view.count("butterfly") == 0, "夜は小鳥もチョウもいなくなる")
	_check(view.count("hare") == wl.counts().hare and view.count("hedgehog") == wl.counts().hedgehog, "夜はノウサギとハリネズミが出る")
	var hedgehog: Dictionary = view._animals.filter(func(a): return a.id == "hedgehog")[0]
	hedgehog.mode = "walk"
	var stay: Vector2 = hedgehog.pos
	view._walk(hedgehog, 0.1, stay + Vector2(0.5, 0))
	_check(hedgehog.mode == "idle" and hedgehog.pos == stay, "ハリネズミは逃げず、じっとする")
	var hare: Dictionary = view._animals.filter(func(a): return a.id == "hare")[0]
	hare.mode = "idle"
	view._walk(hare, 0.05, hare.pos + Vector2(1, 0))
	view._walk(hare, 0.1, hare.pos + Vector2(1, 0))
	_check(hare.mode == "flee" and hare.node.position.y > 0.0, "ノウサギは跳ねて逃げる")
	# 当たり判定(2026-11-30 とむ: たぬきに追いつくとすり抜ける)。地面を歩く生き物だけ、足元に付く
	_check(hare.has("body") and hare.body.is_inside_tree() and not hedgehog.get("body") == null, "ノウサギとハリネズミには当たり判定がある")
	_check(hare.body.position.is_equal_approx(Vector3(hare.pos.x, 0, hare.pos.y)), "当たり判定は足元についていく")
	var keep_player: Vector3 = player.global_position
	player.global_position = Vector3(hare.pos.x + 0.1, 0, hare.pos.y)
	view._place_body(hare)
	_check(hare.shape.disabled, "プレイヤーと重なっているあいだは当たり判定を入れない")
	player.global_position = keep_player
	view._place_body(hare)
	_check(not hare.shape.disabled, "離れると入る")
	w.clock.fixed_now = NOON

	# 渡り鳥の日は群れで、足元の近くに降りる
	f.today_event = "birds"
	player.global_position = Vector3(-30, 0, 30)
	view.sync_animals()
	var flock: Array = view._animals.filter(func(a): return a.id == "migrant")
	_check(flock.size() == wl.MIGRANT_FLOCK, "渡り鳥の発見の日は群れが見える(%d 羽)" % flock.size())
	_check(flock.all(func(a): return a.home == flock[0].home), "群れは同じ場所に降りる")
	_check(flock[0].home.distance_to(main.player_pos()) < 12.0, "足元の近くに降りる")
	f.today_event = "birch_seed"
	view.sync_animals()
	_check(view.count("migrant") == 0, "次の日にはいない")
	_check(view._animals.filter(func(a): return a.id == "sparrow").all(func(a): return not a.has("body")), "小鳥には当たり判定がない(飛んで逃げる)")
	_check(view.MOVES.tanuki.flee == 2.5 and view.MOVES.tanuki.speed == 0.7, "たぬきの足の速さは今のまま")

	# 逃げるイノシシは小屋をすり抜けない(2026-11-30 とむ)。小屋の西にいて、西から近づくと東(小屋のほう)へ逃げようとする
	var c = w.cabin
	var keep_site = c.site
	var keep_stage: int = c.stage
	c.site = Vector2(10, 10)
	c.stage = c.STAGES.size()
	view._spawn("boar")
	var boar: Dictionary = view._animals.filter(func(a): return a.id == "boar").back()
	boar.pos = Vector2(5.5, 10)
	boar.home = boar.pos
	boar.mode = "idle"
	var chaser := Vector2(3.5, 10)
	_check(not wl.path_free(boar.pos, boar.pos + Vector2(12, 0)), "前提: まっすぐ東へ逃げると小屋を通る")
	var through := false
	for _i in range(600):
		view._walk(boar, 0.05, chaser)
		through = through or c.footprints().any(func(r): return r.has_point(boar.pos))
	_check(not through, "逃げるイノシシは小屋の中を通らない")
	_check(boar.pos.distance_to(Vector2(5.5, 10)) > 2.0, "それでも逃げてはいる(%.1fm)" % boar.pos.distance_to(Vector2(5.5, 10)))
	# 歩きだしたあとに小屋の場所が決まっても、小屋に入る手前で止まる
	boar.pos = Vector2(5.5, 10)
	boar.mode = "walk"
	boar.target = Vector2(14.5, 10)
	var entered := false
	for _i in range(200):
		view._walk(boar, 0.05, Vector2(500, 500))
		entered = entered or c.footprints().any(func(r): return r.has_point(boar.pos))
	_check(not entered and boar.pos.x < 7.0, "歩いている先に小屋があれば手前で止まる(x %.1f)" % boar.pos.x)
	view._remove_one("boar")
	c.site = keep_site
	c.stage = keep_stage

	# はじめて来たら知らせる。ほかの知らせは消さない
	wl.seen.clear()
	hud.show_message("先の知らせ", 5.0)
	main.check_wildlife()
	_check(hud._message == "先の知らせ" and wl.seen.is_empty(), "ほかの知らせが出ているあいだは待つ")
	hud._process(10.0)
	main.check_wildlife()
	_check(hud._message.contains("来るようになった") and hud._message.contains("小鳥"), "はじめて来ると知らせる: %s" % hud._message)
	_check(main.creatures_line().contains("小鳥"), "持ち物に見かけた生き物が出る")
	hud._process(10.0)
	main.check_wildlife()
	_check(not hud.is_message_visible(), "二度は知らせない")

	# 元に戻す
	f.trees.assign(saved_trees)
	w.garden.crops.assign(saved_crops)
	w.land.plots.assign(saved_plots)
	w.clock.fixed_now = {}
	view.sync_animals()

func _test_work_motions() -> void:
	print("作業の動き")
	var w = main.world
	var f = w.forest
	var g = w.garden
	var player: CharacterBody3D = main.get_node("Player")
	var figure: Node3D = player.get_node("Body/Figure")
	var effects: Node3D = player.get_node("WorkEffects")
	var arm_r: Node3D = figure._arm_r
	var finish := func() -> void:
		figure._process(10.0)
		if player._effect_tween != null:
			player._effect_tween.kill()
	f.set_season("autumn")
	f.last_day = f.today()
	f.today_event = "birds"
	player.global_position = Vector3(-30, 0, -30)
	player.set_indoors(false)

	# 耕す: くわを持って振る
	finish.call()
	_check(not figure.is_acting() and figure.current_tool() == "", "はじめは何もしておらず、道具も持っていない")
	g.tilled_day = ""
	main._toggle_plot()
	_check(figure.current_action() == "dig" and figure.current_tool() == "hoe", "耕すと、くわを持つ")
	figure._process(0.28)  # 振りかぶったところ
	var raised: float = arm_r.rotation.x
	_check(raised > 1.0, "くわを振りかぶる(腕 %.2f rad)" % raised)
	figure._process(0.14)  # 振り下ろしたところ
	_check(arm_r.rotation.x < raised, "くわを振り下ろす(腕 %.2f rad)" % arm_r.rotation.x)
	player._effect_tween.custom_step(10.0)
	_check(effects.get_child_count() >= 7, "土が飛ぶ(%d 個)" % effects.get_child_count())
	figure._process(10.0)
	_check(not figure.is_acting() and figure.current_tool() == "", "終わると道具をしまう")
	figure._process(0.1)
	_check(absf(arm_r.rotation.x) < 0.01, "腕が元に戻る")

	# 種まき・水やり・収穫: 成功したときだけ動く
	var plot_pos: Vector2 = main.player_pos()
	g.seeds.radish = 1
	main.selected_crop = "radish"
	main._on_plant_tree(plot_pos)
	_check(figure.current_action() == "plant", "種をまくとかがむ")
	finish.call()
	main._water()
	_check(figure.current_action() == "water" and figure.current_tool() == "can", "水やりでじょうろを持つ")
	figure._process(0.5)
	var spout: Vector3 = figure.spout_pos()
	_check(spout.y > 0.3 and spout.y < 1.6 and Vector2(spout.x, spout.z).distance_to(plot_pos) > 0.2, "注ぎ口は体の前の高さにある(高さ %.2f)" % spout.y)
	var before_drop: int = effects.get_child_count()
	effects._drop()
	_check(effects.get_child_count() == before_drop + 1, "水の粒が落ちる")
	finish.call()
	main._water()
	_check(not figure.is_acting(), "今日もう水をあげた区画では動かない")
	var crop: Dictionary = g.crop_at(plot_pos)
	crop.sown_day -= 10
	main._harvest()
	_check(figure.current_action() == "pick" and g.crop_at(plot_pos).is_empty(), "収穫するとかがんで手を伸ばす")
	player._effect_tween.custom_step(10.0)  # 収穫の玉を飛ばす
	_check(effects._mats.has(load("res://view/3d/GardenView3D.gd").LOOKS.radish.ripe), "収穫物の色の玉が飛ぶ")
	finish.call()
	main._harvest()
	_check(not figure.is_acting(), "収穫するものがなければ動かない")

	# 実ったリンゴは手を上げて採る
	f.trees.append({"pos": Vector2(-31, -30), "species": "apple", "form": "sapling", "planted_at": f._now(), "start_age": 8.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	f.changed.emit()
	var apples: int = int(f.produce.apple)
	main._harvest()
	_check(figure.current_action() == "pick_high" and int(f.produce.apple) > apples, "リンゴは手を上げて採る")
	finish.call()
	f.trees.pop_back()
	f.changed.emit()

	# 作業の相手のほうを向く
	var body: Node3D = player.get_node("Body")
	body.rotation.y = 0.0
	player.act("water", Vector2(-25, -30))  # 東
	player._process(10.0)
	_check((-body.global_basis.z).dot(Vector3.RIGHT) > 0.99, "作業の相手のほうを向く")
	finish.call()
	player._face_yaw = null

	# 夜はランタンを置いて作業する
	player.set_night(1.0)
	_check(figure.holding_lantern, "夜はランタンを持っている")
	player.act("dig")
	_check(not figure.holding_lantern and not player.get_node("Body").find_child("Lantern", true, false).visible, "作業のあいだはランタンを持たない")
	figure._process(10.0)
	_check(figure.holding_lantern, "終わるとランタンを持つ")
	player.set_night(0.0)
	if player._effect_tween != null:
		player._effect_tween.kill()

	# 育った木を伐る: 斧を振って、反対側へ倒れる
	var tree_at := Vector2(-30, -27)
	f.trees.append({"pos": tree_at, "species": "birch", "form": "sapling", "planted_at": f._now(), "start_age": 30.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	f.changed.emit()
	player.global_position = Vector3(-30, 0, -28.5)
	var trees_view: Node3D = main.get_node("Trees")
	main._remove()
	_check(not figure.is_acting(), "確認の 1 回目では動かない")
	var logs_before: int = int(w.cabin.materials.log)
	main._remove()
	_check(figure.current_action() == "chop" and figure.current_tool() == "axe", "伐ると斧を振る")
	_check(int(w.cabin.materials.log) > logs_before and f.nearest_index(tree_at, 0.5, "") < 0, "ルールの結果はすぐ入る(丸太が増え、木はなくなる)")
	var falling: Array = main.get_children().filter(func(n): return str(n.name).contains("FallingTree"))
	_check(not falling.is_empty(), "倒れる木の形ができる")
	var pivot: Node3D = falling[-1]  # 前のテストで倒した木も、まだ動いている途中で残っている
	_check(pivot.get_child_count() >= 2 and pivot.quaternion.is_equal_approx(Quaternion.IDENTITY), "はじめは立っている")
	trees_view.last_fall.custom_step(trees_view.FALL_WAIT + trees_view.FALL_SECONDS)
	var top: Vector3 = pivot.quaternion * Vector3.UP
	_check(top.z > 0.9 and absf(top.x) < 0.01, "足元の反対側(南)へ倒れる")
	trees_view.last_fall.custom_step(trees_view.FALL_FADE + 0.1)
	_check(pivot.is_queued_for_deletion(), "倒れたあと消える")
	finish.call()

	# 幹のない苗木は倒れず、抜く動きになる
	f.saplings.birch = 1
	main.selected_species = "birch"
	main.selected_form = "sapling"
	player.global_position = Vector3(-35, 0, -35)
	main._on_plant_tree(Vector2(-35, -35))
	finish.call()
	f.trees[-1].start_age = 0.1
	f.changed.emit()
	var count_before: int = main.get_child_count()
	main._remove()
	main._remove()
	_check(figure.current_action() == "pull", "幹のない苗木は抜く動きになる")
	_check(main.get_child_count() == count_before, "苗木は倒れない")
	finish.call()
	main.selected_form = "seed"

	# 寝ているあいだは動かない
	player.lie_down(Vector3(-35, 0.7, -35))
	player.act("dig")
	_check(not figure.is_acting(), "横になっているあいだは作業の動きをしない")
	player.get_up()
	player._pose.custom_step(10.0)

# 名前が name で始まる、部屋の中の形
func _room_pieces(view: Node3D, prefix: String) -> Array:
	var room: Node3D = view.get_child(0).get_node("Interior")
	return room.get_children().filter(func(n): return str(n.name).contains(prefix))

func _test_furniture() -> void:
	print("ストーブとベッド")
	var w = main.world
	var k = w.kitchen
	var view: Node3D = main.get_node("Cabin")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var c = w.cabin
	var site: Vector2 = c.site
	var key := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)

	# ストーブの前: H で台所が開く(苗づくりにはならない)
	player.global_position = Vector3(site.x + c.STOVE_OFFSET.x - 0.65, 0, site.y + c.STOVE_OFFSET.y)
	_check(main.furniture_line().contains("ストーブ"), "ストーブの前で案内が出る")
	_check(main.kitchen_line() == "", "はじめは鍋の行が出ない")
	_check(_room_pieces(view, "CookPot").size() == 1 and _room_pieces(view, "PotInside").size() == 1 and _room_pieces(view, "PotLid").is_empty(), "空でも鍋はストーブの上に見える(蓋なし)")
	_check(view._steam_puffs.is_empty(), "空の鍋から湯気は出ない")
	var fire: MeshInstance3D = _room_pieces(view, "StoveFire")[0]
	_check(not fire.material_override.emission_enabled, "はじめは火が消えている")
	var logs_before: int = int(c.materials.log)
	c.materials.log = 2
	w.garden.produce.tomato = 10
	key.call(KEY_H)
	_check(hud.is_shop_open() and main._panel == "kitchen" and not player.is_physics_processing(), "H で台所が開き、歩かなくなる")
	_check(main.shop_title().contains("ストーブ") and main.shop_header().contains("薪"), "見出しが台所になる")
	_check(main.kitchen_panel.kitchen_rows().any(func(r): return r.id == "cook_sauce" and r.text.contains("トマト 10kg") and r.text.contains("5瓶")), "料理の一覧に材料とできる数が出る")

	# 薪がなければ仕込めない(丸太があっても、自動では割らない)
	main._on_shop_action("cook_sauce")
	_check(k.is_empty() and hud._message.contains("薪がない") and c.materials.log == 2, "薪がないと仕込めず、割り方を案内する")
	k.firewood = k.LOG_FIRES

	# 仕込む: 鍋と火と薪が見える
	main._on_shop_action("cook_sauce")
	_check(not k.is_empty() and k.pot.recipe == "sauce" and w.garden.produce.tomato == 0, "画面から仕込める")
	_check(hud._message.contains("トマトソース") and hud._message.contains("薪 -1"), "仕込んだ文言が出る")
	_check(_room_pieces(view, "CookPot").size() == 1 and _room_pieces(view, "PotLid").size() == 1 and _room_pieces(view, "PotInside").is_empty(), "仕込むと鍋に蓋がのる")
	_check(view._steam_puffs.size() == view.STEAM_PUFFS, "仕込んでいるあいだは湯気が出る")
	var puff: MeshInstance3D = view._steam_puffs[0]
	var puff_y: float = puff.position.y
	view._animate_steam(view.STEAM_SECONDS * 0.2)
	_check(puff.position.y != puff_y and puff.scale.x > 0.0, "湯気が動く")
	var pot_piece: MeshInstance3D = _room_pieces(view, "CookPot")[0]
	var stove_x: float = c.STOVE_OFFSET.x
	_check(is_equal_approx(pot_piece.position.x, stove_x) and pot_piece.position.y > view.STOVE_H, "鍋はストーブの上にある")
	var fire2: MeshInstance3D = _room_pieces(view, "StoveFire")[0]
	_check(fire2.material_override.emission_enabled, "火が見える")
	_check(_room_pieces(view, "Firewood").size() == view.WOOD_PILES_MAX, "割った薪が積まれる")
	_check(main.kitchen_line().contains("あと1日"), "HUD に鍋の残り日数が出る")
	_check(main.kitchen_panel.kitchen_rows().any(func(r): return r.id == "pot_wait" and r.text.contains("あと1日")), "台所にも残り日数が出る")
	main._on_shop_action("cook_sauce")
	_check(hud._message.contains("鍋は使っている"), "鍋がふさがっていると仕込めない")
	key.call(KEY_H)
	_check(not hud.is_shop_open() and player.is_physics_processing(), "もう一度 H で閉じる")

	# 次の日: 受け取るとテーブルに並び、市場で売れる
	k.pot.start_day -= 1
	k.changed.emit()
	_check(main.kitchen_line().contains("できた"), "できると HUD で知らせる")
	_check(_room_pieces(view, "PotFood").size() == 1 and _room_pieces(view, "PotLid").is_empty() and view._steam_puffs.is_empty(), "できると蓋が取れて中身が見え、湯気は止まる")
	_check(not _room_pieces(view, "StoveFire")[0].material_override.emission_enabled, "できると火は落ちている")
	main.kitchen_panel._open_kitchen()
	_check(main.kitchen_panel.kitchen_rows().any(func(r): return r.id == "pot_collect" and r.text.contains("5瓶")), "受け取りの行が出る")
	main._on_shop_action("pot_collect")
	_check(k.stock.sauce == 5 and k.is_empty() and _room_pieces(view, "PotInside").size() == 1 and _room_pieces(view, "PotFood").is_empty(), "受け取ると鍋が空く")
	_check(_room_pieces(view, "Food").size() == 5, "できた瓶がテーブルに並ぶ")
	_check(not _room_pieces(view, "StoveFire")[0].material_override.emission_enabled, "火が消える")
	main._on_shop_action("close")
	_check(main.food_line().contains("トマトソース 5瓶") and not main.produce_line().contains("トマトソース"), "持ち物の保存食の行に出る")
	main.kitchen_panel._open_kitchen()
	_check(not hud.status_text().contains("─ 持ち物 ─"), "ストーブの画面には持ち物を重ねない")
	main._close_shop()
	main._panel = "market"
	hud.open_shop()
	_check(hud.status_text().contains("保存食: トマトソース 5瓶"), "市場の画面では持ち物に保存食が出る")
	main._close_shop()
	main._panel = "market"
	var real_season: String = w.forest.season
	w.forest.season = "winter"
	_check(main.shop_rows().any(func(r): return r.id == "sell_sauce" and r.text.ends_with("トマトソース 5瓶 × 225₽(冬)")), "冬は高い値段と、そのわけが出る")
	_check(main.kitchen_panel._preserve_price_text("sauce", "瓶") == "市場で1瓶 225₽で売れる", "冬にできあがると、今の値段を知らせる")
	w.forest.season = "autumn"
	_check(main.shop_rows().any(func(r): return r.id == "sell_sauce" and r.text.ends_with("トマトソース 5瓶 × 150₽")), "市場に売る行が出る")
	_check(main.kitchen_panel._preserve_price_text("sauce", "瓶") == "市場で1瓶 150₽で売れる。冬は225₽", "秋にできあがると、冬の値段も知らせる")
	_test_market_pages()
	var money: int = w.market.money
	main._on_shop_action("sell_sauce")
	main._on_shop_action("count_sell")  # 売る数(はじめは全部)を決めて売る
	_check(w.market.money == money + 750 and _room_pieces(view, "Food").is_empty(), "売るとお金が増え、テーブルから消える")
	w.forest.season = real_season
	# はちみつの料理: 画面から仕込めて、ピャーニクは平たく、スビーテンは瓶で並ぶ
	for id in k.RECIPES:
		_check(view.FOOD_COLORS.has(id), "%s の色がある(鍋とテーブルに見える)" % id)
	w.bees.stock.honey = 1
	main.kitchen_panel._open_kitchen()
	_check(main.kitchen_panel.kitchen_rows().any(func(r): return r.id == "cook_pryanik" and r.text.contains("はちみつ 1kg") and r.text.contains("10個") and r.text.contains("持っている 1kg")), "ストーブの料理にはちみつの品が出る")
	main._on_shop_action("cook_pryanik")
	_check(k.pot.recipe == "pryanik" and int(w.bees.stock.honey) == 0, "画面からはちみつで仕込める")
	k.pot.start_day -= 1
	k.changed.emit()
	_check(_room_pieces(view, "PotFood").size() == 1, "できあがると鍋にピャーニクの色が見える")
	main._on_shop_action("pot_collect")
	main._close_shop()
	_check(_room_pieces(view, "Food").size() == view.JARS_SHOWN and main.food_line().contains("ピャーニク 10個"), "テーブルに並び、持ち物に出る")
	k.stock.pryanik = 0
	k.stock.sbiten = 2
	k.changed.emit()
	_check(_room_pieces(view, "Food").size() == 2 and main.food_line().contains("スビーテン 2瓶"), "スビーテンは瓶でテーブルに並ぶ")
	k.stock.sbiten = 0
	k.changed.emit()
	k.stock.pickles = 100
	k.changed.emit()
	_check(_room_pieces(view, "Food").size() == view.JARS_SHOWN, "たくさんあっても机に収まる数だけ並べる")
	k.stock.pickles = 0
	k.firewood = 0
	c.materials.log = logs_before
	k.changed.emit()

	# ベッド: 暗くなって日記が出る。時間は進まない
	player.global_position = Vector3(site.x + c.BED_OFFSET.x + c.BED_SIZE.x * 0.5 + 0.35, 0, site.y + c.BED_OFFSET.y)  # 足元(東)のそば
	view._process(0.1)  # 小屋の中にいることを view が知る
	_check(main.furniture_line().contains("ベッド"), "ベッドのそばで案内が出る")
	var day_before: String = w.forest.today()
	key.call(KEY_H)
	_check(hud.is_diary_open() and not player.is_physics_processing(), "H で休むと日記が出て、歩かなくなる")
	var stand_pos: Vector2 = player.ground_pos()
	var body: Node3D = player.get_node("Body")
	_check(player.is_lying() and body.position.length() < 0.5, "横になる動きが始まる(まだ立っている近く)")
	_check(hud._diary.modulate.a == 0.0, "横になるあいだは、まだ暗くならない")
	player._pose.custom_step(10.0)
	hud._diary_fade.custom_step(10.0)
	_check(is_equal_approx(hud._diary.modulate.a, 1.0), "横になったあと暗くなる")
	var head: Node3D = player.get_node("Body/Figure/Hips/Upper/Head")
	var pillow_x: float = site.x + c.BED_OFFSET.x - 0.65
	var head_p: Vector3 = head.global_position
	_check(absf(head_p.x - pillow_x) < 0.15 and absf(head_p.z - (site.y + view.LYING_OFFSET.z)) < 0.1 and head_p.z > site.y + c.BED_OFFSET.y, "頭が枕の上にある(大きいベッドの南の半分。%.2f, %.2f)" % [head_p.x, head_p.z])
	_check(player.get_node("Body/Figure").eyes_closed(), "寝ているあいだは目を閉じる")
	_check(head_p.y > view.FLOOR_Y + 0.39, "頭は敷布団より上(高さ %.2f)" % head_p.y)
	var face_dir: Vector3 = -body.global_basis.z
	_check(face_dir.dot(Vector3.UP) > 0.99, "顔が上を向いている")
	var foot_x: float = view.lying_spot().x
	_check(foot_x < site.x + c.BED_OFFSET.x + c.BED_SIZE.x * 0.5, "足はベッドからはみ出ない")
	_check(player.ground_pos() == stand_pos, "足元の位置(当たり判定)は動かない")
	view._cover_tween.custom_step(10.0)
	var cover: MeshInstance3D = _room_pieces(view, "SleepCover")[0]
	_check(cover.visible and cover.scale.is_equal_approx(view.COVER_SCALE), "掛け布団がかかる")
	k.changed.emit()  # 寝ているあいだに作り直しても
	_check(_room_pieces(view, "SleepCover")[0].visible, "作り直しても布団はかかったまま")
	var text: String = hud._diary_label.text
	_check(text.contains("の日記") and text.contains("今日") and text.contains("明日"), "日記に今日と明日がある")
	_check(w.forest.today() == day_before, "寝ても日付は変わらない")
	main._on_plant_tree(main.player_pos())
	key.call(KEY_Q)
	_check(hud.is_diary_open(), "日記を開いているあいだ、ほかのキーは効かない")
	key.call(KEY_H)
	_check(not hud.is_diary_open() and player.is_physics_processing(), "H で起きる")
	_check(not player.is_lying() and not player.get_node("Body/Figure").eyes_closed(), "起き上がる動きが始まる(目を開ける)")
	player._pose.custom_step(10.0)
	view._cover_tween.custom_step(10.0)
	_check(body.position.is_equal_approx(Vector3(0, view.FLOOR_Y, 0)) and absf((-body.global_basis.z).dot(Vector3.UP)) < 0.01, "立った姿勢に戻る")
	_check(not _room_pieces(view, "SleepCover")[0].visible, "掛け布団が片づく")
	key.call(KEY_H)
	key.call(KEY_ESCAPE)  # 横になっている途中で起きても
	_check(not hud.is_diary_open(), "Esc でも起きる")
	player._pose.custom_step(10.0)
	view._cover_tween.custom_step(10.0)
	_check(body.position.is_equal_approx(Vector3(0, view.FLOOR_Y, 0)), "途中で起きても立った姿勢に戻る")
	player.get_node("Body/Figure")._process(10.0)  # 前の作業の動きを終わらせる(このテストは 1 フレームの中で進む)
	player.set_night(1.0)
	key.call(KEY_H)
	_check(not player.get_node("Body/Figure").holding_lantern, "夜に横になるとランタンを持たない")
	key.call(KEY_H)
	player._pose.custom_step(10.0)
	view._cover_tween.custom_step(10.0)
	var lantern: Node3D = player._lantern
	_check(not player.get_node("Body/Figure").holding_lantern and not lantern.visible and not player.get_node("LanternLight").visible, "小屋の中では、起きてもランタンを持たない(部屋の明かりがある)")
	var inside_at: Vector3 = player.global_position
	player.global_position = Vector3(site.x, 0, site.y + c.DEPTH * 0.5 + 1.5)  # 戸口の外へ
	view._process(0.1)
	_check(not player.is_indoors() and player.get_node("Body/Figure").holding_lantern and lantern.visible and player.get_node("LanternLight").visible, "外に出るとランタンを持ってともす")
	player.global_position = inside_at
	view._process(0.1)
	_check(player.is_indoors() and not lantern.visible, "また入るとランタンをしまう")
	player.set_night(0.0)

	# 日記の中身は今の状態に合わせて変わる
	# 明日が霜の降りる日(今までのルールでは 12〜2 月)だと、ラディッシュは「明日の霜で枯れる」に数えられるので、
	# このあいだだけ霜の降りない秋の日にする(実際の日付で流すと、11/30〜2 月末は失敗していた。2026-11-30)
	var keep_offset: int = w.time.offset_seconds
	w.time.set_today("2026-10-15")
	var g = w.garden
	g.crops.clear()
	g.crops.append({"pos": Vector2(40, 40), "kind": "radish", "sown_day": g.day_number() - 5, "water_days": 0, "last_watered": "", "head": 0.0})
	var d: String = main.kitchen_panel.diary_text()
	_check(d.contains("収穫できる区画: 1") and d.contains("まだ水をやっていない区画が 1"), "明日収穫できる区画とやり残しが出る")
	_check(d.contains("鍋が空いている"), "鍋が空いていると出る")
	g.crops.clear()
	w.time.offset_seconds = keep_offset
	g.crops.clear()
	k.pot = {"recipe": "jam", "start_day": k.forest.day_number()}
	_check(main.kitchen_panel.diary_text().contains("鍋のリンゴジャムを受け取れる"), "明日できる鍋が出る")
	k.pot = {"recipe": "pickles", "start_day": k.forest.day_number()}
	var d2: String = main.kitchen_panel.diary_text()
	_check(not d2.contains("鍋の") and not d2.contains("鍋が"), "まだできない鍋は出さない")
	k.pot = {}
	k.changed.emit()
	player.global_position = Vector3(20, 0, 23)
	view._process(0.1)

# 井戸・ポンプ・薪割り機・道具の動き(2026-11-14)
func _test_3d_well() -> void:
	print("井戸と道具")
	var w = main.world
	var view: Node3D = main.get_node("Well")
	var player = main.get_node("Player")
	var spot := Vector2(30, -30)
	w.tools.owned.clear()  # 池のテストで買ったポンプを片付ける
	w.tools.changed.emit()
	_check(not w.bees.is_blocked(spot), "前提: 井戸を掘れる場所")
	_check(view.get_node_or_null("Well") == null, "はじめは井戸がない")
	_check(w.well_action(spot, spot) == "placed", "場所を決める")
	var node: Node3D = view.get_node("Well")
	_check(node.get_child_count() == 7 and is_equal_approx(node.position.x, 30.0), "縄の輪と杭 6 本が立つ")
	w.well.days_dug = 1
	w.well.changed.emit()
	node = view.get_node("Well")
	_check(node.get_node_or_null("WellHole") != null and node.get_node_or_null("WellDirt") != null, "掘りはじめると、穴と土の山")
	var small: float = node.get_node("WellDirt").scale.x
	w.well.days_dug = 2
	w.well.changed.emit()
	_check(view.get_node("Well/WellDirt").scale.x > small, "掘るほど土の山が大きくなる")
	w.well.days_dug = w.well.DIG_DAYS
	w.well.changed.emit()
	node = view.get_node("Well")
	_check(node.get_node_or_null("WellBucket") != null and node.get_node_or_null("WellWater") != null and node.get_node_or_null("WellBody") != null,
		"掘り終えると、桶と水面と当たり判定")
	_check(view.get_node_or_null("Pump") == null and view.get_node_or_null("WellReachRing") == null, "ポンプがなければ、ポンプも輪も出ない")
	w.tools.receive("pump")
	_check(view.get_node_or_null("Pump") != null and view.get_node_or_null("PumpHose") != null, "ポンプを買うと、井戸の横にホース付きで置く")
	var ring: MeshInstance3D = view.get_node("WellReachRing")
	player.global_position = Vector3(spot.x + 1.5, 0, spot.y)
	view._process(0.1)
	_check(ring.visible, "井戸のそばに立つと、まとめて水やりの輪が見える")
	player.global_position = Vector3(spot.x + 10, 0, spot.y)
	view._process(0.1)
	_check(not ring.visible, "離れると輪は消える")
	var count: int = view.get_child_count()
	w.tools.gas = 30
	w.tools.can_water = 2
	w.tools.changed.emit()
	_check(view.get_child_count() == count and view.get_node("Pump") != null, "ガソリンやジョウロの水が減っても作り直さない")
	# 汲む動き
	player.global_position = Vector3(spot.x + 1.5, 0, spot.y)
	w.tools.can_water = 0
	main._water()
	var figure: Node3D = player.get_node("Body/Figure")
	_check(w.tools.can_water == w.tools.can_size() and figure.current_action() == "draw" and figure.current_tool() == "can", "井戸のそばで Q を押すと、かがんでジョウロに汲む")
	_check(main.get_node("HUD")._message.contains("井戸の水をジョウロに汲んだ"), "汲んだことを知らせる")
	for i in range(40):
		figure._process(0.05)
	# チェーンソーとエンジンをかける動き
	figure.play("saw")
	_check(figure.current_tool() == "chainsaw", "チェーンソーを持つ")
	for i in range(40):
		figure._process(0.05)
	figure.play("machine")
	_check(figure.current_tool() == "", "エンジンのひもは手で引く")
	for i in range(40):
		figure._process(0.05)
	# 薪割り機は小屋の東の庭に置く(小屋が完成しているときだけ見える)
	var cabin_view: Node3D = main.get_node("Cabin")
	w.tools.receive("splitter")
	if w.cabin.is_complete():
		_check(cabin_view.find_child("Splitter", true, false) != null, "薪割り機を買うと、薪割り台の横に置く")
	else:
		_check(cabin_view.find_child("Splitter", true, false) == null, "小屋が未完成なら薪割り機は見えない")
	# あとのテストに残さない
	w.tools.owned.clear()
	w.tools.gas = 0
	w.tools.can_water = w.tools.can_size()
	w.well.site = null
	w.well.days_dug = 0
	w.well.changed.emit()
	w.tools.changed.emit()
	_check(view.get_child_count() == 0 or view.get_node_or_null("Pump") == null, "片付けた")

# 石臼・粉袋・製粉機・挽く動き(2026-11-14)
func _test_3d_mill() -> void:
	print("石臼と粉")
	var w = main.world
	var view: Node3D = main.get_node("Mill")
	var player = main.get_node("Player")
	var spot := Vector2(30, -36)
	_check(view.get_child_count() == 0, "はじめは石臼がない")
	w.tools.receive("quern")
	_check(w.mill_action(spot, spot) == "placed", "石臼を置く")
	var q: Node3D = view.get_node("Quern")
	_check(q.get_node_or_null("QuernTop") != null and q.get_node_or_null("QuernHandle") != null and q.get_node_or_null("QuernBody") != null, "台と石と取っ手、当たり判定がある")
	_check(q.get_node_or_null("FlourSack") == null and q.get_node_or_null("MillMachine") == null, "粉がなければ袋はない・製粉機もない")
	w.garden.produce.wheat = 3
	player.global_position = Vector3(spot.x + 1.2, 0, spot.y)
	_check(main.mill_line().contains("O で1kg挽く"), "そばに立つと、挽く案内が出る")
	main._mill_action()
	var figure: Node3D = player.get_node("Body/Figure")
	_check(w.mill.flour.wheat == 1 and figure.current_action() == "grind", "O で取っ手を回して挽く")
	_check(main.get_node("HUD")._message.contains("小麦粉 1kg"), "挽いたことを知らせる")
	_check(view.get_node("Quern").get_node_or_null("FlourSack") != null, "粉ができると、粉袋が置かれる")
	for i in range(40):
		figure._process(0.05)
	w.tools.receive("mill")
	_check(view.get_node("Quern").get_node_or_null("MillMachine") != null, "製粉機を買うと、石臼の横に置く")
	_check(main.produce_name("flour_wheat") == "小麦粉" and main.produce_count("flour_wheat") == 1, "持ち物と市場では「小麦粉」と出る")
	# 片付け
	w.tools.owned.clear()
	w.mill.site = null
	w.mill.flour.wheat = 0
	w.garden.produce.wheat = 0
	w.mill.changed.emit()
	_check(view.get_child_count() == 0, "片付けた")

func hud_has_ring_text(m) -> bool:
	return m.get_node("HUD")._message.contains("水色の輪")

func _test_3d_pond() -> void:
	print("池")
	var w = main.world
	var p = w.pond
	var player = main.get_node("Player")
	var view: Node3D = main.get_node("Pond")
	var pieces := func() -> int: return view.get_child(0).get_child_count() if view.get_child_count() > 0 else 0
	_check(view.get_child_count() == 0 and main.pond_line().contains("P で足元"), "はじめは池がない")
	player.global_position = Vector3(-20, 0, -20)
	main._pond_action()
	_check(pieces.call() == 9, "P で場所を決めると、縄の輪と杭 8 本が立つ")
	var ring: MeshInstance3D = view.get_node("ReachRing")
	view._process(0.1)
	_check(not ring.visible, "エンジンポンプがなければ、まとめて水やりの輪は出ない")
	w.tools.receive("pump")
	view._process(0.1)
	_check(ring.visible and absf((ring.mesh as TorusMesh).outer_radius - p.WATER_RADIUS) < 0.2, "ポンプがあれば、まとめて水やりの範囲(20m)の輪が見える")
	_check(hud_has_ring_text(main), "場所を決めたときの知らせで輪のことを言う")
	player.global_position = Vector3(-20, 0, -5)
	view._process(0.1)
	_check(not ring.visible, "池から離れると輪は消える")
	player.global_position = Vector3(-20, 0, -20)
	view._process(0.1)
	player.global_position = Vector3(-20, 0, -20)
	main._remove()
	_check(not p.is_placed() and view.get_child_count() == 0, "掘りはじめる前なら Z で取り消せる")
	main._pond_action()
	main._pond_action()
	_check(pieces.call() == 3 and main.pond_line().contains("1/5"), "掘ると岸・穴・掘った土の山が見える")
	var hole: float = (view.get_child(0).get_child(1).mesh as CylinderMesh).top_radius
	var dirt: float = view.get_child(0).get_child(2).scale.x
	p.last_dug = ""
	main._pond_action()
	_check((view.get_child(0).get_child(1).mesh as CylinderMesh).top_radius > hole, "掘るたびに穴が広がる")
	_check(view.get_child(0).get_child(2).scale.x > dirt, "掘った土の山が大きくなる")
	for i in range(3):
		p.last_dug = ""
		main._pond_action()
	_check(p.is_dug() and p.water == p.SPRING_FILL and pieces.call() == 4, "掘り終えると湧き水がたまり、岸・穴・水面(2 枚)になる")
	_check(main.pond_line().contains("水 50%"), "HUD に水の量が出る")
	_check(main.get_node("HUD")._message.contains("湧いて"), "湧き水を知らせる")
	p.water = 0
	p.changed.emit()
	_check(pieces.call() == 2, "水がなければ、岸と空の穴だけ")

	p.water = 25
	p.changed.emit()
	_check(pieces.call() == 4, "水がたまると水面(2 枚)が出る")
	var small: float = (view.get_child(0).get_child(2).mesh as CylinderMesh).top_radius
	p.water = 100
	p.changed.emit()
	_check((view.get_child(0).get_child(2).mesh as CylinderMesh).top_radius > small, "水が増えると水面が広がる")

	var f = w.forest
	f.set_season("summer")
	p.wet_since_day = f.day_number() - 20
	p.changed.emit()
	_check(pieces.call() == 4 + 5 + 16 + 2 + 3 + 2, "夏・20 日後: アメンボ 5・ガマ 8 本(葉と穂)・カエル 2・トンボ 3・カモ 2 が出る")
	_check(main.pond_line().contains("カモ"), "HUD にいる生き物が出る")
	# 池のそばの Q: まとめて水やり。足元に何もなければ、運べない理由を出す
	var hud = main.get_node("HUD")
	f.today_event = "birds"
	f.last_day = f.today()
	f.saplings.birch = 1
	f.add_tree(Vector2(-20, -12), "birch", "sapling")
	_check(not main.pond_beside_line().contains("木 1"), "ガソリンがなければ、まとめて水やりの案内は出ない")
	w.tools.receive("gasoline", 50)
	w.tools.can_water = w.tools.can_size()  # 前の水やりで減ったジョウロ(汲む案内が出ないように)
	_check(main.pond_beside_line().contains("木 1"), "ポンプがあれば、池のそばにまとめて水やりの案内が出る")
	var water_before: int = p.water
	main._water()
	_check(f.watered_today(f.trees[-1]) and p.water == water_before - 5 and hud._message.contains("木 1") and w.tools.gas == 45, "Q でまとめて水やりでき、池の水とガソリンが減る")
	_check(main.pond_beside_line() == "", "水のいるものがなくなると、案内は消える")
	main._water()
	_check(hud._message.contains("水のいる木や区画がない") and p.water == water_before - 5, "もう何もなければ、その理由を出す(水は減らない)")
	f.trees.remove_at(f.trees.size() - 1)
	p.water = 100
	f.changed.emit()
	var strider: Node3D = view.get_child(0).get_child(4)
	var before: Vector3 = strider.position
	view._process(1.0)
	_check(strider.position != before, "生き物はゆっくり動く")
	f.set_season("winter")
	_check(pieces.call() == 3 + 16 and main.pond_line().contains("氷"), "冬: 氷が張り、ガマだけ残る")
	f.set_season("autumn")

func _test_fell_confirm() -> void:
	print("木を伐る前の確認")
	var w = main.world
	_check(w.backup_dir == "", "テストのセーブでは控えを取らない(Main は本物のセーブのときだけ設定する)")
	var f = w.forest
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	var cabin = w.cabin
	f.saplings.birch = 2
	f.add_tree(Vector2(35, 35), "birch", "sapling")
	f.trees[-1].start_age = 20.0
	f.add_tree(Vector2(36, 35), "birch", "sapling")
	var old_tree: Dictionary = f.trees[-2]
	player.global_position = Vector3(34.9, 0, 35)
	var n: int = f.trees.size()
	var logs: int = cabin.materials.log
	main._remove()
	_check(f.trees.size() == n and hud._message.contains("もう一度 Z") and hud._message.contains("樹齢20年") and hud._message.contains("丸太2本"), "1 回目は伐らず、樹齢と採れる丸太を知らせる")
	main.tree_work._fell_deadline = 0.0
	main._remove()
	_check(f.trees.size() == n and hud._message.contains("もう一度 Z"), "時間が過ぎていれば、もう一度確認する")
	# 確認中に別の木の近くへ移ると、その木は伐らずに確認し直す
	player.global_position = Vector3(36.1, 0, 35)
	main._remove()
	_check(f.trees.size() == n and hud._message.contains("細くて"), "別の木に移ると、そちらの確認になる")
	player.global_position = Vector3(34.9, 0, 35)
	main._remove()
	_check(f.trees.size() == n, "元の木に戻っても、いきなり伐らない")
	main._remove()
	_check(f.trees.size() == n - 1 and not f.trees.has(old_tree) and cabin.materials.log == logs + 2, "時間内にもう一度押すと伐れて、丸太が増える")
	# 芽が出ていない種は確認なしで抜ける
	f.remove_nearest(Vector2(36, 35), 2.0)
	f.germination_rates.birch = 0.0
	f.seeds.birch = 1
	f.add_tree(Vector2(35, 35), "birch")
	n = f.trees.size()
	main._remove()
	_check(f.trees.size() == n - 1, "まいたばかりの種は 1 回で抜ける")

# ── 記念樹(2026-11-23) ─────────────────────────────────────────
func _test_tree_memorial_view() -> void:
	print("記念樹")
	var w = main.world
	var f = w.forest
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	var spot := Vector2(-30, 30)
	_check(f.nearest_index(spot, 3.0, "") < 0, "テストの場所のまわりに木がない")
	f.saplings.konara = 0
	f.saplings.birch = 1
	f.add_tree(spot, "birch", "sapling")
	var tree: Dictionary = f.trees[-1]
	player.global_position = Vector3(spot.x + 1.0, 0, spot.y)
	_check(main.memorial_line() == "", "名前を付ける前は、そばを通っても何も出ない")
	_press(KEY_Y)
	_check(hud.tree_memorial.visible and hud.is_picker_open() and not player.is_physics_processing(), "木のそばの Y で記念樹の画面が開き、そのあいだは歩かない")
	_check(not hud.family_names.visible, "家族の名前の画面は開かない")
	_check(hud.tree_memorial.info_text().begins_with("白樺") and hud.tree_memorial.info_text().contains("今日植えた"), "画面に木の 1 行(%s)" % hud.tree_memorial.info_text())
	_check(hud.tree_memorial.chronicle_text().contains("まだ記録はありません"), "歳時記はまだ空")
	hud.tree_memorial.type_text("長男の木", "春の朝、みんなで植えた")
	hud.tree_memorial.press("決める")
	_check(not hud.tree_memorial.visible and player.is_physics_processing(), "決めると閉じて、歩ける")
	_check(hud._message.contains("白樺を記念樹「長男の木」にした"), "記念樹にしたと知らせる")
	_check(main.memorial_line() == "記念樹「長男の木」白樺・今日植えた  春の朝、みんなで植えた", "そばを通ると名前とメモが出る(%s)" % main.memorial_line())
	_check(hud._status_lines().has(main.memorial_line()), "PC の左上に出る")
	var visit_before: Dictionary = w.visitors.visit
	w.visitors.visit = {}  # 訪問者の案内は 3 行目で先に出るので、来ていない日にする
	hud.touch_mode = true
	_check(hud._here_line() == main.memorial_line(), "タッチの 3 行目にも出る(%s)" % hud._here_line())
	hud.touch_mode = false
	w.visitors.visit = visit_before
	player.global_position = Vector3(spot.x + 5.0, 0, spot.y)
	_check(main.memorial_line() == "", "離れると出ない")
	player.global_position = Vector3(spot.x + 1.0, 0, spot.y)
	_press(KEY_Y)
	_check(hud.tree_memorial.chronicle_text().contains("白樺「長男の木」  春の朝、みんなで植えた"), "歳時記に記録が出る")
	# 暮らしの節目(2026-11-26)も日付の順に混ざる。同じ日は記念樹が先
	var named_on: String = w.memorials.records[-1].named_on
	w.memorials.events.append({"kind": "first_dinner", "on": "2000-01-02", "food": "ジャム", "people": ["アリョーナ", "ワーニャ"]})
	var lines: PackedStringArray = main.tree_memorials.chronicle_lines()
	_check(lines[0] == "2000/01/02  家族ではじめての夕食  ジャム(アリョーナ・ワーニャと)" and lines[-1].contains("「長男の木」"), "前の日の夕食が先に出る(%s)" % lines[0])
	w.memorials.events[0].on = named_on
	lines = main.tree_memorials.chronicle_lines()
	_check(lines[-2].contains("「長男の木」") and lines[-1].contains("家族ではじめての夕食"), "同じ日は記念樹が先")
	w.memorials.events.clear()
	hud.tree_memorial.type_text("べつの名前")
	hud.tree_memorial.press("やめる")
	_check(w.memorials.record_for(tree).name == "長男の木" and player.is_physics_processing(), "やめると何も変わらない")
	# 伐る前の確認に、記念樹と出る。伐っても歳時記には残る
	tree.start_age = 20.0
	main.tree_work._fell_deadline = 0.0
	main._remove()
	_check(hud._message.contains("もう一度 Z で伐る: 記念樹「長男の木」の白樺"), "伐る前の確認に記念樹の名前(%s)" % hud._message)
	var axe_before: int = w.tools.axe_count
	main._remove()
	w.tools.axe_count = axe_before  # 斧の 1 日の本数を、あとのテストのために戻す
	_check(f.tree_by_id(int(tree.id)).is_empty() and main.memorial_line() == "", "伐ると、そばの 1 行は消える")
	_check(main.tree_memorials.chronicle_lines()[-1].contains("「長男の木」") and main.tree_memorials.chronicle_lines()[-1].contains("になくなった"), "歳時記には、なくなった日と一緒に残る")
	# 木のないところの Y は、今までどおり自分と家族の名前
	_press(KEY_Y)
	_check(not hud.tree_memorial.visible, "木のないところの Y では記念樹の画面は開かない")
	if hud.family_names.visible:
		hud.family_names.press("やめる")
	player.set_physics_process(true)
	# 芽が出る前の種には付けられない
	f.seeds.birch = 1
	f.add_tree(spot, "birch", "seed")
	_press(KEY_Y)
	_check(not hud.tree_memorial.visible and hud._message.contains("芽が出てから"), "芽が出る前の種には名前を付けられない")
	f.remove_nearest(spot, 1.0)
	w.memorials.records.clear()

func _press(keycode: int) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.pressed = true
	main._unhandled_input(e)

func _test_hud() -> void:
	print("HUD")
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	player.global_position = Vector3(30, 0, 30)
	hud.inventory_open = false
	hud.help_open = false
	# 日によって出る行(訪問者は 5 日に 2 回)と、前のテストで作った丸太で出る巣箱の行を外して数える。
	# 外さないと、テストの結果が今日の日付で変わる(レビュー C2)
	var w = main.world
	var keep_visit: Dictionary = w.visitors.visit
	var keep_own: int = w.cabin.own_logs
	w.visitors.visit = {}
	w.cabin.own_logs = 0
	var base: int = hud.status_text().split("\n").size()
	print("    いつも出る行数: ", base)
	_check(base <= 8, "いつも出るのは 8 行まで")
	w.visitors.visit = keep_visit
	w.cabin.own_logs = keep_own
	var text: String = hud.status_text()
	_check(text.contains("所持金") and text.contains("丸太") and (text.contains("クエスト") or text.contains("愛の空間")) and text.contains("小屋") and text.contains("池"), "所持金・丸太・クエスト・小屋・池はいつも出る")
	_check(text.contains("植える: ") and text.contains("畑にまく: "), "選んでいるものはいつも出る")
	_check(not text.contains("苗木:") and not text.contains("SPACE"), "持ち物と操作説明はふだん出さない")

	_press(KEY_TAB)
	_check(hud.status_text().contains("苗木:") and hud.status_text().contains("収穫物:"), "Tab で持ち物が出る")
	_press(KEY_TAB)
	_check(not hud.status_text().contains("苗木:"), "もう一度 Tab で閉じる")
	_press(KEY_F1)
	_check(hud.status_text().contains("SPACE") and hud.status_text().contains("H:小屋"), "F1 で操作説明が出る")
	_press(KEY_F1)
	_check(not hud.status_text().contains("SPACE"), "もう一度 F1 で閉じる")

	# 市場を開いているあいだは持ち物が出る(閉じれば戻る)
	player.global_position = Vector3(0, 0, 54)
	_check(hud.status_text().contains("市場の前"), "市場の前では、その案内が出る")
	main._toggle_shop()
	_check(hud.status_text().contains("苗木:"), "市場を開いているあいだは持ち物が出る")
	_check(not hud.status_text().contains("市場の前"), "開いているあいだは、市場の前の案内を出さない")
	main._close_shop()
	_check(not hud.status_text().contains("苗木:"), "閉じると元に戻る")

	# メッセージは下の中央に別に出て、数秒で消える
	hud.show_message("てすと", 1.0)
	_check(hud.is_message_visible() and not hud.status_text().contains("てすと"), "メッセージは左上とは別に出る")
	hud._process(0.5)
	_check(hud.is_message_visible(), "時間が来るまでは出ている")
	hud._process(0.6)
	_check(not hud.is_message_visible(), "時間が来ると消える")
	player.global_position = Vector3(20, 0, 23)  # 次の当たり判定のテストのために小屋の南へ戻す

func _test_plot_limit() -> void:
	print("耕す上限")
	var w = main.world
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	var keep: Vector3 = player.global_position
	w.garden.tilled_day = ""
	w.garden.tilled_count = 0
	var spots := [Vector3(-40, 0, 40), Vector3(-37, 0, 40), Vector3(-34, 0, 40)]
	var plots: int = w.land.plots.size()
	for s in spots:
		player.global_position = s
		main._toggle_plot()
	_check(w.land.plots.size() == plots + 2, "F で耕せるのは 1 日 2 区画まで")
	_check(hud._message.contains("1日2区画まで") and hud._message.contains("明日"), "上限になると、その理由を出す")
	_check(main.Msg.QUEST_TEXTS.garden.hint.contains("1日2区画"), "クエストの案内にも上限が書いてある")
	for i in range(2):
		player.global_position = spots[i]
		main._toggle_plot()
	_check(w.land.plots.size() == plots, "取り消すと元に戻る")
	player.global_position = keep

# シーンの中の形を全部たどって、材質を集める
func _collect_materials(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.material_override != null:
			out.append(mi.material_override)
		for i in range(mi.get_surface_override_material_count()):
			if mi.get_surface_override_material(i) != null:
				out.append(mi.get_surface_override_material(i))
	for c in n.get_children():
		_collect_materials(c, out)

func _test_toon() -> void:
	print("トゥーン")
	var mats := []
	_collect_materials(main, mats)
	var bad := 0
	var toon := 0
	var bending := 0
	for m in mats:
		# 共通の材質(世界といっしょに曲がる)は、光を受けるならトゥーンで作ってある
		if m is WorldMaterial:
			bending += 1
			if not m.unshaded:
				toon += 1
				bad += 0 if m.shader.code.contains("diffuse_toon") else 1
			continue
		var s := m as StandardMaterial3D
		if s == null or s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		if s.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON and s.specular_mode == BaseMaterial3D.SPECULAR_DISABLED:
			toon += 1
		else:
			bad += 1
	print("    トゥーンの材質 %d 個 / それ以外 %d 個 / 世界といっしょに曲がる材質 %d 個" % [toon, bad, bending])
	_check(bending > 20, "地面・木・小屋などの材質は世界といっしょに曲がる")
	_check(toon > 20 and bad == 0, "光を受ける材質は全部トゥーン(地面・木・小屋・プレイヤーなど)")
	var outline: MeshInstance3D = main.get_node("Player/Camera3D/Outline")
	var outline_mat := outline.get_surface_override_material(0) as ShaderMaterial
	_check(outline.visible and outline_mat != null and outline_mat.shader != null, "カメラの前に輪郭線の板がある")
	_check(outline.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "輪郭線の板は影を落とさない")

	var player = main.get_node("Player")
	var sun: DirectionalLight3D = main.get_node("Sun")
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in range(30):
		player._unhandled_input(wheel)
	_check(sun.directional_shadow_max_distance == player.SHADOW_DIST_MAX, "カメラを引くと影を遠くまで描く")
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	for i in range(30):
		player._unhandled_input(wheel)
	_check(sun.directional_shadow_max_distance == player.SHADOW_DIST_MIN, "寄ると影の範囲を狭めてくっきりさせる")
	player._cam_dist = 28.0
	player.update_shadow_distance()

func _test_2d_still_works() -> void:
	print("2D のシーン(比較用)")
	_check(main is Node2D, "Main2D.tscn は 2D")
	main.get_node("Player").global_position = Vector2(400, -200)
	_check(main.player_pos() == Vector2(10, -5), "2D の px を m にしてロジックに渡す(400px → 10m)")
	main._act("dig", Vector2(10, -5))  # 2D のプレイヤーには作業の動きがない
	_check(not main.get_node("Player").has_method("act"), "2D では作業の動きを呼ばない")
	main.check_wildlife()
	_check(main.world.wildlife.seen.is_empty(), "2D には生き物の姿がないので、来たと数えない")
	main.world.visitors.visit = {"day": main.world.forest.day_number(), "who": "nina", "kind": "chat", "done": false, "line": 0}
	main._talk()
	_check(main.visitor_talk.visitor_line() == "" and not main.get_node("HUD").is_shop_open(), "2D には訪問者の姿がないので、話せない")
	main.world.visitors.visit = {}
	main._sfx("click")  # 2D には音がない
	_check(not main.get_node("Audio").has_method("play"), "2D では音を鳴らさない")
	main.world.guide.update(main.player_pos(), 10.0)
	main.get_node("HUD")._update_hint()
	_check(not main.world.guide.has_people, "2D では訪問者と生き物のヒントを出さない")
	main.world.forest.seeds["birch"] = 1
	main._on_plant_tree(main.player_pos())
	_check(main.world.forest.trees.size() == 1 and main.world.forest.trees[0].pos == Vector2(10, -5), "2D でも植えられる")
	main.world.forest.set_season("autumn")
	main.get_node("Player").global_position = Vector2(-400, -200)
	main._toggle_plot()
	main.world.garden.seeds.radish = 1
	main._on_plant_tree(main.player_pos())
	_check(main.world.garden.crops.size() == 1, "2D でも区画に野菜をまける")
	main.get_node("Player").global_position = Vector2(800, 800)
	main._cabin_action()
	_check(main.world.cabin.site == Vector2(20, 20), "2D でも小屋の場所を決められる")
	main.get_node("Player").global_position = Vector2(-800, 800)
	main._pond_action()
	main._pond_action()
	_check(main.world.pond.days_dug == 1, "2D でも池を掘れる")

# ── 家族(2026-11-16) ─────────────────────────────────────────
func _test_family_view() -> void:
	print("家族")
	var w = main.world
	var f = w.family
	var view: Node3D = main.get_node("Family")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var press := func(code: int) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		main._unhandled_input(e)
	_check(view.people_ids().is_empty() and view.tent_node() == null, "家族を決める前は誰もいない")
	_check(main.family_line() == "まだ決めていない", "持ち物: まだ決めていない")
	w.forest.trees.clear()
	w.cabin.site = null
	w.cabin.stage = 0
	w.forest.changed.emit()
	player.global_position = Vector3(30, 0, 30)
	view.set_night(0.0)
	view.hours_override = 12.0  # 寝る時刻は時計で決まるので、テストでは時刻を決める
	# 選ぶ画面
	main.open_family_picker()
	_check(hud.is_picker_open() and not player.is_physics_processing(), "家族を選ぶ画面が開き、そのあいだは歩かない")
	hud.family_picker.press("妻(赤い頭巾)")
	_check(hud.family_picker._name_edit.visible and hud.family_picker.name_text() == "", "配偶者の名前の欄が空で出る")
	press.call(KEY_Y)  # 名前を打っているあいだは、ほかのキーは効かない
	_check(not hud.family_names.visible, "選ぶ画面の途中で Y を押しても、名前の画面は開かない")
	hud.family_picker.type_name("アリョーナ")
	hud.family_picker.press("次へ")
	hud.family_picker.press("3人")
	_check(hud.family_picker._sex_row.visible and hud.family_picker._age_row.visible, "子どもは息子か娘かと年齢も決める")
	for kid_name in ["ワーニャ", "マーシャ", "ポーリャ"]:  # 子どもの名前も自分で入れる(はじめの名前はない)
		hud.family_picker.type_name(kid_name)
		hud.family_picker.press("次へ")
	hud.family_picker.press("この家族で暮らす")
	_check(not hud.is_picker_open() and player.is_physics_processing() and f.chosen, "決めると閉じて、歩けるようになる")
	_check(hud._message.contains("アリョーナ・ワーニャ・マーシャ・ポーリャと一緒に"), "家族の名前を知らせる")
	_check(view.people_ids().size() == 4, "家族 4 人の姿がある")
	_check(main.family_line().contains("ワーニャ(息子 9歳)") and main.family_line().contains("テントで休む"), "持ち物に家族と住まい")
	var tent: Node3D = view.tent_node()
	_check(tent != null and Vector2(tent.position.x, tent.position.z).is_equal_approx(f.tent), "テントが立つ")
	_check(tent != null and tent.get_node_or_null("Cloth") != null and tent.get_node_or_null("Door") != null, "テントは布と入口でできている")
	_check(tent != null and tent.get_node_or_null("Bedroll4") != null and tent.get_node_or_null("Bedroll5") == null, "寝袋は自分と家族 4 人の 5 枚")
	_check(tent != null and tent.get_node("Cloth").scale.y > 2.0, "人が立てる高さ")
	_check(view.figure_of("polya").scale.x < view.figure_of("vanya").scale.x and view.figure_of("vanya").scale.x < view.figure_of("alyona").scale.x, "子どもは年齢に合わせて小さい")
	_check(view.figure_of("vera") == null, "選ばなかった人はいない")
	# 名前を付け直す(Y)
	press.call(KEY_Y)
	_check(hud.family_names.visible and hud.is_picker_open() and not player.is_physics_processing(), "Y で家族の名前の画面が開き、そのあいだは歩かない")
	_check(hud.family_names.name_of("alyona") == "アリョーナ" and hud.family_names.name_of("polya") == "ポーリャ", "今の名前が欄に入っている")
	hud.family_names.type_name("vanya", "りく")
	hud.family_names.type_name("masha", "  ")
	hud.family_names.press("決める")
	_check(not hud.family_names.visible and player.is_physics_processing(), "決めると閉じて、歩ける")
	_check(f.member("vanya").name == "りく" and f.member("masha").name == "マーシャ", "名前を付け直せる(空にした人はそのまま)")
	_check(hud._message.contains("ワーニャ → りく"), "付け直した名前を知らせる")
	_check(main.family_line().contains("りく(息子 9歳)"), "持ち物にも新しい名前")
	press.call(KEY_Y)
	hud.family_names.type_name("vanya", "べつ")
	hud.family_names.press("やめる")
	_check(not hud.family_names.visible and player.is_physics_processing() and f.member("vanya").name == "りく", "やめると何も変わらない")
	f.rename("vanya", "ワーニャ")
	_check(view.figure_of("masha").get_node("Hips/Upper/Head").get_child_count() > view.figure_of("vanya").get_node("Hips/Upper/Head").get_child_count(), "娘は頭に布を巻いている")
	# 話す
	var at: Vector2 = view.person_pos("alyona")
	player.global_position = Vector3(at.x, 0, at.y + 1.5)
	for id in view.people_ids():  # ほかの人を遠ざける(いちばん近い人に話しかけるので)
		if id != "alyona":
			view._people[id].pos = Vector2(-40, -40)
	_check(main.family_talk.family_near() == "alyona", "近くの家族に話せる")
	_check(main.people_line() == "アリョーナ(妻)(C で話す)", "左上に「C で話す」")
	press.call(KEY_C)
	_check(hud.is_shop_open() and main._panel == "family" and main.shop_title() == "アリョーナ(妻)" and main.shop_header().begins_with("「"), "C で話しかけると、話す画面に言葉が出る(%s)" % main.shop_header().left(30))
	_check(not player.is_physics_processing(), "話しているあいだは歩かない")
	var talk_ids: Array = main.shop_rows().map(func(r): return r.id)
	_check(talk_ids == ["invite_harvest", "close"], "テントのころは「一緒に収穫しよう」と「またね」(料理と夕食は小屋ができてから): %s" % str(talk_ids))
	_check(f.talked_today("alyona") and view.figure_of("alyona").current_action() == "wave", "話しかけると手を振る")
	_check(view.state_of("alyona") == "stand", "話しているあいだは立ち止まる")
	press.call(KEY_C)
	_check(not hud.is_shop_open() and player.is_physics_processing(), "もう一度 C で閉じる")
	for _i in range(20):
		view.step(0.1)
	_check(view.state_of("alyona") == "stand", "少しのあいだは歩きださない")
	press.call(KEY_C)
	_check(not main.shop_header().contains("をもらった"), "同じ日の 2 回目は贈り物なし")
	main._on_shop_action("close")
	player.global_position = Vector3(30, 0, 30)
	_check(main.family_talk.family_near() == "" and main.people_line() == main.visitor_talk.visitor_line(), "離れると話せない")
	# 朝の手伝いの動き
	var plot := Vector2(19.5, 19.5)
	w.land.toggle_plot(plot)
	view._people["alyona"].wait = 0.0
	view._people["alyona"].talk_t = 0.0
	view._people["alyona"].pos = Vector2(10, 10)
	f.last_help = [{"who": "alyona", "kind": "water", "pos": plot}]
	f.helped_day = w.forest.day_number() + 100  # 新しい日の手伝いとして
	view.sync()
	_check(view._people["alyona"].tasks.size() == 1, "手伝いの場所を覚える")
	var watered := false
	for _i in range(400):
		view.step(0.1)
		if view.figure_of("alyona").current_action() == "water":
			watered = true
			break
	_check(watered and view.person_pos("alyona").distance_to(plot) < 1.6, "手伝いの区画へ行って水をやる動きをする")
	view.sync()
	_check(view._people["alyona"].tasks.is_empty(), "同じ日の手伝いを 2 回は動かない")
	w.land.toggle_plot(plot)
	# 歩き回る(木は回り込む)
	f.forest.trees.append({"pos": Vector2(0, 20), "species": "birch", "form": "sapling", "planted_at": w.forest._now(), "start_age": 30.0, "sprouts": true, "last_harvest": "", "last_watered": "", "bonus_years": 0.0})
	var pts: Array = view.route(Vector2(0, 25), Vector2(0, 15))
	_check(pts.size() >= 2, "木があれば回り込む道になる")
	var through := false
	var prev := Vector2(0, 25)
	for q in pts:
		if view.Route.crosses(prev, q, Rect2(Vector2(0, 20) - Vector2.ONE * 0.5, Vector2.ONE)):
			through = true
		prev = q
	_check(not through, "木の幹を通り抜けない")
	f.forest.trees.clear()
	_check(not view.is_free(f.tent), "テントの上には立たない")
	var start: Vector2 = view.person_pos("masha")
	view._people["masha"].wait = 0.0
	var moved := false
	for _i in range(200):
		view.step(0.1)
		if view.person_pos("masha").distance_to(start) > 1.0:
			moved = true
			break
	_check(moved, "昼は歩き回る")
	# 暗くなると家へ帰って、テントの中で起きている(冬の 18 時。2026-11-18 とむ「寝るのが少し早い」)
	view.set_night(1.0)
	view.hours_override = 18.0
	for id in view.people_ids():
		view._people[id].wait = 0.0
	var settle := func(cond: Callable) -> bool:
		for _i in range(1500):
			if cond.call():
				return true
			view.step(0.1)
		return cond.call()
	var all_home: bool = settle.call(func(): return view.people_ids().all(func(id): return view._people[id].get("settled", false) and view.state_of(id) == "stand"))
	_check(all_home, "暗くなると、みんなテントに入る")
	_check(view.people_ids().all(func(id): return f.is_in_tent(view.person_pos(id)) and view.person_pos(id).distance_to(view.tent_spot(id)) < 0.3), "寝る時刻までは、それぞれの寝袋の前で起きている")
	_check(view.people_ids().all(func(id): return view.figure_of(id).basis.y.normalized().is_equal_approx(Vector3.UP) and not view.figure_of(id).eyes_closed()), "まだ立っていて、目を開けている")
	# 子どもは 20 時半、配偶者は 22 時に寝る
	view.hours_override = 21.0
	var kids_asleep: bool = settle.call(func(): return ["vanya", "masha", "polya"].all(func(id): return view.state_of(id) == "inside"))
	_check(kids_asleep and view.state_of("alyona") == "stand", "21 時: 子どもは寝て、配偶者はまだ起きている")
	view.hours_override = 23.0
	var all_asleep: bool = settle.call(func(): return view.people_ids().all(func(id): return view.state_of(id) == "inside"))
	_check(all_asleep, "23 時: みんな寝ている")
	var lying_ok := true
	for id in view.people_ids():
		var fig: Node3D = view.figure_of(id)
		var bed: Vector2 = f.bedroll_of(id)
		lying_ok = lying_ok and fig.visible and Vector2(fig.position.x, fig.position.z).distance_to(bed) < 1.0 and fig.basis.y.normalized().is_equal_approx(Vector3(0, 0, -1))
	_check(lying_ok, "テントでは、それぞれの寝袋で横になっている(頭が北)")
	_check(view.people_ids().all(func(id): return view.figure_of(id).eyes_closed()), "寝ているあいだは目を閉じている")
	_check(view.people_ids().all(func(id): return view.cover_of(id) != null and view.cover_of(id).visible), "寝ている人には掛け布団がかかる")
	# 寝ている家族は踏めない
	var roll: Vector2 = f.bedroll_of("masha")
	var beside := Transform3D(Basis.IDENTITY, Vector3(roll.x, 0, roll.y + Family.BEDROLL_SIZE.y * 0.5 + 0.5))
	_check(player.test_move(beside, Vector3(0, 0, -1.2)), "寝袋で寝ている家族の上は歩けない")
	var tent_cloth: MeshInstance3D = view.tent_node().get_node("Cloth")
	_check(tent_cloth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "外からはテントの布で中は見えない")
	_check(view.tent_node().get_node("TentLight").visible, "夜はテントのランタンがともる")
	player.global_position = Vector3(f.home_pos().x, 0, f.home_pos().y + 0.5)
	_check(main.family_talk.family_near() == "", "中で寝ている家族とは話せない")
	# テントに入る
	player.global_position = Vector3(f.tent.x, 0, f.tent.y + 1.0)
	view._process(0.0)
	_check(view.is_in_tent() and tent_cloth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "テントの中に入ると、布が影だけになって中が見える")
	_check(main.furniture_line() == "テントの中(西のいちばん端が自分の寝袋)", "テントの中の案内")
	var my_bed: Vector2 = f.bedroll_of("")
	player.global_position = Vector3(my_bed.x, 0, my_bed.y + 0.5)
	_check(f.is_at_bedroll(main.player_pos()) and main.furniture_line().begins_with("寝袋のそば(H"), "自分の寝袋のそばで「H で休む」")
	press.call(KEY_H)
	_check(hud.is_diary_open() and not player.is_physics_processing(), "寝袋で H を押すと休んで日記が出る")
	press.call(KEY_H)
	_check(not hud.is_diary_open() and player.is_physics_processing(), "もう一度 H で起きる")
	player.global_position = Vector3(30, 0, 30)
	view._process(0.0)
	_check(not view.is_in_tent() and tent_cloth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "出ると布が戻る")
	# 朝 6 時に起きる。暗いうちはテントの中、明るくなったら出てくる
	view.hours_override = 6.5
	view.step(0.1)
	_check(view.people_ids().all(func(id): return view.state_of(id) == "stand" and view.figure_of(id).visible and not view.figure_of(id).eyes_closed()), "6 時に起きて目を開ける")
	_check(view.people_ids().all(func(id): return view.cover_of(id) == null), "起きたら掛け布団を片付ける")
	_check(view.figure_of("vanya").basis.y.normalized().is_equal_approx(Vector3.UP), "起きて立っている")
	_check(f.is_in_tent(view.person_pos("vanya")) and view._people["vanya"].indoor, "暗いうちはテントの中にいる")
	_check(view.people_ids().all(func(id): return view._people[id].get("sleep_body") == null) and view.find_children("SleepBody_*", "", false, false).is_empty(), "起きたら寝袋の上の当たり判定はなくなる")
	view.set_night(0.0)
	view.hours_override = 12.0
	for id in view.people_ids():
		view._people[id].wait = 0.0
	var went_out: bool = settle.call(func(): return view.people_ids().all(func(id): return not view._people[id].indoor and not f.is_in_tent(view.person_pos(id))))
	_check(went_out, "明るくなると入口から出ていく")
	_check(not view.tent_node().get_node("TentLight").visible, "昼はランタンを消す")
	# 訪問者はテントを回り込む
	var visitor: Node3D = main.get_node("Visitor")
	_check(visitor._obstacles().any(func(r): return r.has_point(f.tent)), "訪問者はテントを回り込む")
	# 小屋が完成するとテントを片付ける
	w.cabin.site = Vector2(-20, -20)
	w.cabin.stage = w.cabin.STAGES.size()
	view._sync_tent()
	_check(view.tent_node() == null and not f.has_tent(), "小屋が完成するとテントを片付ける")
	_check(main.family_line().contains("小屋で暮らす"), "持ち物: 小屋で暮らす")
	w.cabin.site = null
	w.cabin.stage = 0
	view._sync_tent()
	_check(view.tent_node() != null, "小屋がなければテントがまた立つ")
	# 当たり判定を確かめる準備: 家族を決まった場所に立たせる
	var i := 0
	for id in view.people_ids():
		var p: Dictionary = view._people[id]
		p.pos = Vector2(-40 + i * 3.0, 40)
		p.wait = 999.0
		view._stand(p)
		view._place(p)
		i += 1
	player.global_position = Vector3(30, 0, 30)

func _test_family_collision() -> void:
	var view: Node3D = main.get_node("Family")
	var player: CharacterBody3D = main.get_node("Player")
	var at: Vector2 = view.person_pos("alyona")
	var south := Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y + 2.0))
	_check(player.test_move(south, Vector3(0, 0, -2.0)), "立っている家族は通り抜けられない")
	_check(not player.test_move(south, Vector3(1.4, 0, 0)), "家族の横は歩ける")
	var t: Vector2 = main.world.family.tent
	var from := Transform3D(Basis.IDENTITY, Vector3(t.x + 3.0, 0, t.y))
	_check(player.test_move(from, Vector3(-3.0, 0, 0)), "テントの横からは入れない")
	var front := Transform3D(Basis.IDENTITY, Vector3(t.x, 0, t.y + 3.0))
	_check(not player.test_move(front, Vector3(0, 0, -3.0)), "南の入口からは歩いて入れる")
	var front_side := Transform3D(Basis.IDENTITY, Vector3(t.x + 1.2, 0, t.y + 3.0))
	_check(player.test_move(front_side, Vector3(0, 0, -3.0)), "入口の横の布は通り抜けられない")

# 家族と一緒にする作業(2026-11-18 とむ決定: 収穫・料理・夕食。C で話す画面から誘う)
func _test_family_together() -> void:
	print("家族と一緒にする作業")
	var w = main.world
	var f = w.family
	var g = w.garden
	var k = w.kitchen
	var view: Node3D = main.get_node("Family")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var steps := func(cond: Callable) -> bool:
		for _i in range(2000):
			if cond.call():
				return true
			view.step(0.1)
		return cond.call()
	# 昼、みんな外にいる
	view.set_night(0.0)
	view.hours_override = 12.0
	view.step(0.1)
	for id in view.people_ids():
		var p: Dictionary = view._people[id]
		p.pos = Vector2(-8, -4) + Vector2(view.people_ids().find(id) * 1.2, 0)
		p.indoor = false
		p.tasks = []
		view._stand(p)
		p.wait = 1000.0  # 勝手に歩きださない
	player.global_position = Vector3(-7.5, 0, -1.5)
	# 話す画面: 小屋ができていれば 3 つの誘い。小さい子は夕食だけ
	main.family_talk._talk_family("alyona")
	_check(main.shop_rows().map(func(r): return r.id) == ["invite_harvest", "invite_cook", "invite_dinner", "close"], "配偶者には 収穫・料理・夕食 を誘える")
	main._on_shop_action("close")
	main.family_talk._talk_family("polya")
	_check(main.shop_rows().map(func(r): return r.id) == ["invite_dinner", "invite_explore", "close"], "3 歳の子は夕食と生き物探し")
	main._on_shop_action("close")
	main.family_talk._talk_family("vanya")
	_check(main.shop_rows().map(func(r): return r.id) == ["invite_harvest", "invite_dinner", "invite_explore", "invite_seeds", "close"], "9 歳の子は 収穫・夕食・生き物探し・種拾い")
	main._on_shop_action("close")
	# 収穫: 実った区画がなければ断られる
	main.family_talk._talk_family("alyona")
	main._on_shop_action("invite_harvest")
	_check(not hud.is_shop_open() and hud._message.contains("まだないみたい") and not f.invited_today("alyona", "harvest"), "実った区画がなければ「まだないみたい」(誘ったことにならない)")
	# 実った区画を 3 つ(3m おき)
	var plots := [Vector2(-7.5, -1.5), Vector2(-4.5, -1.5), Vector2(-7.5, 1.5)]  # 区画の格子(3m おき)にそろえる
	for q in plots:
		g.crops.append({"pos": q, "kind": "radish", "sown_day": g.day_number(), "water_days": 0, "last_watered": "", "head": float(g.CROPS.radish.grow_days),
			"weeded_day": g.day_number(), "weed_days": 0, "mulched": false, "bites": 0})
	_check(plots.all(func(q): return g.is_ripe(g.crop_at(q))), "区画が実っている")
	# 暗いと断られる
	view.set_night(1.0)
	main.family_talk._talk_family("alyona")
	main._on_shop_action("invite_harvest")
	_check(hud._message.contains("明日にしよう") and not f.invited_today("alyona", "harvest"), "暗いと「収穫は明日にしよう」")
	view.set_night(0.0)
	for id in view.people_ids():  # 暗くなって家へ向かいかけたのを戻す
		var p: Dictionary = view._people[id]
		p.pos = Vector2(-8, -4) + Vector2(view.people_ids().find(id) * 1.2, 0)
		p.indoor = false
		view._stand(p)
		p.wait = 1000.0
	main.family_talk._talk_family("alyona")
	main._on_shop_action("invite_harvest")
	_check(f.invited_today("alyona", "harvest") and view.invite_of("alyona") == "harvest" and hud._message.contains("一緒に採ろう"), "配偶者を収穫に誘う: " + hud._message.left(40))
	main.family_talk._talk_family("vanya")
	main._on_shop_action("invite_harvest")
	_check(view.invite_of("vanya") == "harvest" and hud._message.contains("得意だよ"), "子どもも収穫に誘える")
	main.family_talk._talk_family("alyona")
	_check(not main.shop_rows().any(func(r): return r.id == "invite_harvest"), "同じ日にもう一度は誘えない")
	main._on_shop_action("close")
	var follows: bool = steps.call(func(): return ["alyona", "vanya"].all(func(id): return view.person_pos(id).distance_to(main.player_pos()) <= view.FOLLOW_DIST + 0.3 and view.state_of(id) == "stand"))
	_check(follows, "誘った 2 人がついてくる")
	_check(view.state_of("masha") == "stand" and view.invite_of("masha") == "", "誘っていない人はついてこない")
	# 自分が収穫すると、2 人が近くの区画を 1 つずつ採る
	var radish_before: int = int(g.produce.radish)
	main._harvest()
	_check(plots.all(func(q): return g.crop_at(q).is_empty()), "1 回の収穫で 3 区画とも採れた")
	_check(int(g.produce.radish) > radish_before and hud._message.contains("採ってくれた") and hud._message.contains("アリョーナ") and hud._message.contains("ワーニャ"), "家族が採った分も持ち物に入り、知らせが出る: " + hud._message.replace("\n", " ").left(80))
	var picked: bool = steps.call(func(): return ["alyona", "vanya"].any(func(id): return view.figure_of(id).current_action() == "pick"))
	_check(picked, "家族が区画へ行って採る動きをする")
	var done: bool = steps.call(func(): return view.invite_of("alyona") == "" and view.invite_of("vanya") == "")
	_check(done, "実った区画がなくなると、一緒の収穫はおしまい")
	# 生き物探し: 子どもがついてきて、近くの生き物を見つけて教える(仲良し度が上がる)
	main.family_talk._talk_family("masha")
	main._on_shop_action("invite_explore")
	_check(view.invite_of("masha") == "explore" and hud._message.contains("いっぱい見つける"), "子どもを生き物探しに誘う: " + hud._message.replace("\n", " ").left(60))
	var wl_view = main.get_node("Wildlife")
	var keep_animals: Array = wl_view._animals
	wl_view._animals = [{"id": "squirrel", "pos": view.person_pos("masha") + Vector2(3, 0)}]  # 見つける生き物(この関数のなかだけ)
	var friend_before: int = w.pests.friendship
	var spotted := []
	var on_spot := func(who, creature): spotted.append([who, creature])
	view.spotted.connect(on_spot)
	var told: bool = steps.call(func(): return not spotted.is_empty())
	_check(told and spotted[0] == ["masha", "squirrel"] and view.figure_of("masha").current_action() == "wave", "近くの生き物を見つけて、手を振って教える")
	_check(hud._message.contains("あそこ! リスがいるよ") and w.pests.friendship == friend_before + f.EXPLORE_GAIN, "「あそこ! リスがいるよ!」で仲良し度 +%d: %s" % [f.EXPLORE_GAIN, hud._message.replace("\n", " ")])
	for _i in range(50):
		view.step(0.1)
	_check(spotted.size() == 1, "同じ種類は 2 回は教えない")
	view.spotted.disconnect(on_spot)
	wl_view._animals = keep_animals
	view._end_invite(view._people["masha"])
	# 種拾い: 外の林に種が落ちていなければ、次に落ちる日を教えてくれる
	w.forest.pickups = w.forest.pickups.filter(func(pk): return not w.forest.is_outside_land(pk.pos))
	main.family_talk._talk_family("vanya")
	main._on_shop_action("invite_seeds")
	_check(hud._message.contains("種が落ちてないみたい") and (hud._message.contains("の種が落ちるよ") or w.wilds.species_here().is_empty()) and not f.invited_today("vanya", "seeds"), "外の林に種がない日は断って、次に落ちる日を教える: " + hud._message.replace("\n", " "))
	w.forest.pickups.append({"pos": Vector2(5, -55), "species": "birch", "amount": 3})
	w.forest.pickups.append({"pos": Vector2(9, -56), "species": "birch", "amount": 3})
	main.family_talk._talk_family("vanya")
	main._on_shop_action("invite_seeds")
	_check(view.invite_of("vanya") == "seeds" and hud._message.contains("一緒に拾おう"), "子どもを外の林の種拾いに誘う")
	player.global_position = Vector3(5, 0, -54)
	var out_follow: bool = steps.call(func(): return view.person_pos("vanya").distance_to(main.player_pos()) <= view.FOLLOW_DIST + 0.3 and view.state_of("vanya") == "stand")
	_check(out_follow and w.forest.is_outside_land(view.person_pos("vanya")), "一族の土地の外までついてくる")
	var seeds_before: int = int(w.forest.seeds.birch)
	player.global_position = Vector3(5, 0, -55)
	main._collect_pickups()
	_check(int(w.forest.seeds.birch) == seeds_before + 6 and hud._message.contains("ワーニャも白樺の種を拾った"), "自分が拾うと、子どもも近くの種を拾う: " + hud._message.replace("\n", " "))
	var picked_seed: bool = steps.call(func(): return view.figure_of("vanya").current_action() == "pick")
	_check(picked_seed, "子どもが種のところへ行って拾う動きをする")
	var seeds_done: bool = steps.call(func(): return view.invite_of("vanya") == "")
	_check(seeds_done, "外の林の種がなくなると、種拾いはおしまい")
	player.global_position = Vector3(-7.5, 0, -1.5)
	# 料理: 配偶者がストーブの前で待ち、仕込むと鍋をかき混ぜる。できる数が 2 割増える
	main.family_talk._talk_family("alyona")
	main._on_shop_action("invite_cook")
	_check(view.invite_of("alyona") == "cook" and hud._message.contains("ストーブの前で待ってる"), "配偶者を料理に誘う")
	var at_stove: bool = steps.call(func(): return view.cook_helper() == "alyona")
	_check(at_stove and view.person_pos("alyona").distance_to(view.indoor_spot("alyona")[0]) < 0.3, "配偶者が小屋に入って、ストーブの前で待つ")
	k.active = 0
	k.pots[0] = {}
	k.firewood = 5
	g.produce.tomato = 20
	var sauce_before: int = int(k.stock.sauce)
	main.kitchen_panel._kitchen_action("cook_sauce")
	_check(k.pots[0].get("helped", false) and hud._message.contains("鍋をかき混ぜてくれた"), "一緒に仕込む: " + hud._message.replace("\n", " ").left(60))
	_check(view.figure_of("alyona").current_action() == "grind", "配偶者が鍋をかき混ぜる動きをする")
	k.pots[0].start_day = int(k.pots[0].start_day) - 1
	main.kitchen_panel._kitchen_action("pot_collect")
	_check(int(k.stock.sauce) == sauce_before + int(k.RECIPES.sauce.output) + 1 and hud._message.contains("一緒に作ったぶん +1瓶"), "できる数が増える: " + hud._message.left(60))
	var cook_done: bool = steps.call(func(): return view.invite_of("alyona") == "")
	_check(cook_done, "かき混ぜたあと、いつもの暮らしに戻る")
	# 夜、ストーブの前にいる配偶者を料理に誘っても、部屋の真ん中へ歩き直さない(2026-11-30 とむ: 戻ってきた配偶者と
	# ストーブのあいだに挟まれて動けなくなった)
	var al: Dictionary = view._people["alyona"]
	var spot: Vector2 = view.indoor_spot("alyona")[0]
	view.set_night(1.0)
	view.hours_override = 19.0
	al.pos = spot
	al.indoor = true
	al.settled = true
	al.look_at = view.indoor_spot("alyona")[1]
	view._stand(al)
	al.wait = 5.0
	var stand_at: Vector2 = w.cabin.site + Vector2(1.55, -0.95)  # ストーブのそば(配偶者とは重ならない)
	player.global_position = Vector3(stand_at.x, 0, stand_at.y)
	_check(w.cabin.is_at_stove(stand_at) and not view.overlaps_player(al), "前提: 自分はストーブのそば、配偶者はいつもの場所")
	view.start_invite("alyona", "cook")
	var walked := false
	for _i in range(60):
		view.step(0.1)
		walked = walked or view.state_of("alyona") == "walk"
	_check(not walked and view.person_pos("alyona") == spot and view.cook_helper() == "alyona", "もうストーブの前にいれば、歩き直さずにそのまま待つ")
	_check(not al.shape.disabled, "立っている配偶者には当たり判定がある")
	# 自分が立っている場所に家族が立ち止まっても、離れるまで当たり判定を入れない(中に閉じ込められないように)
	player.global_position = Vector3(spot.x + 0.1, 0, spot.y)
	view._stand(al)
	view.step(0.1)
	_check(al.shape.disabled, "自分と重なっているあいだは、家族の当たり判定を入れない")
	player.global_position = Vector3(spot.x - 1.2, 0, spot.y)
	view.step(0.1)
	_check(not al.shape.disabled, "離れると当たり判定が入る")
	view._end_invite(al)
	view.set_night(0.0)
	view.hours_override = 12.0
	player.global_position = Vector3(-7.5, 0, -1.5)
	_test_task_talk()
	# 夕食: 昼は断られる。暗くなってから誘うと、家族が席に座る
	main.family_talk._talk_family("masha")
	main._on_shop_action("invite_dinner")
	_check(hud._message.contains("暗くなってから") and not f.invited_today("masha", "dinner"), "昼は「夕ごはんは暗くなってから」")
	view.set_night(1.0)
	view.hours_override = 19.0
	main.family_talk._talk_family("masha")
	main._on_shop_action("invite_dinner")
	_check(f.invited_today("polya", "dinner") and hud._message.contains("みんな、座って"), "暗くなってから誘うと、みんなに声をかける")
	var seated: bool = steps.call(func(): return view.seated_ids().size() == 4)
	_check(seated, "家族 4 人がテーブルの席に座る")
	var al_seat: Array = view.seat_of("alyona")
	_check(view.person_pos("alyona") == al_seat[0] and al_seat[0] == w.cabin.site + w.cabin.SIDE_STOOL_OFFSET and view.figure_of("alyona").sitting, "配偶者は西の腰掛けに座る")
	var bench: Rect2 = Rect2(w.cabin.site + w.cabin.BENCH_OFFSET - w.cabin.BENCH_SIZE * 0.5, w.cabin.BENCH_SIZE)
	_check(["vanya", "masha", "polya"].all(func(id): return bench.has_point(view.person_pos(id)) and absf(view.figure_of(id).position.y + view.PlayerFigure.HIP_Y * view.figure_of(id).scale.x - (view.CABIN_FLOOR_Y + w.cabin.SEAT_H)) < 0.01), "子どもは北の長椅子に並んで座る(腰が座面の高さ)")
	_check(view.figure_of("masha").rotation.y == 0.0 or absf(absf(view.figure_of("masha").rotation.y) - PI) < 0.01, "長椅子からはテーブル(南)を向く")
	# 自分が食べると、みんなで食べたことになる
	for id in k.stock:
		k.stock[id] = 0
	k.stock.jam = 1
	main.kitchen_panel._table_action("eat_jam")
	_check(f.dined_today() and hud._message.contains("みんなで食べた"), "腰掛けで食べると、みんなで食べた: " + hud._message.replace("\n", " ").left(60))
	# はじめての家族の夕食は、歳時記に残る(2026-11-26)
	var first_dinner: Array = w.memorials.events.filter(func(e): return e.kind == "first_dinner")
	_check(first_dinner.size() == 1 and first_dinner[0].food == k.RECIPES.jam.name and first_dinner[0].people.size() == 4, "はじめての家族の夕食を、食べたものと座っていた 4 人で残す")
	_check(hud._message.contains("はじめての家族の夕食。歳時記に残した"), "歳時記に残したと知らせる")
	var last_line: String = main.tree_memorials.chronicle_lines()[-1]
	_check(last_line.contains("家族ではじめての夕食  %s(" % k.RECIPES.jam.name), "歳時記の行に出る: " + last_line)
	_check(view.seated_ids().all(func(id): return view.figure_of(id).current_action() == "eat"), "座っている家族も食べる動きをする")
	var stood: bool = steps.call(func(): return view.seated_ids().is_empty())
	_check(stood and not view.figure_of("alyona").sitting, "食べ終わると席を立つ")
	# 子どもは寝る時刻に席を立って寝に行く
	main.family_talk._talk_family("alyona")
	_check(not main.shop_rows().any(func(r): return r.id == "invite_dinner"), "夕食は 1 日 1 回")
	main._on_shop_action("close")
	f.invited.erase("all:dinner")
	view.start_dinner()
	var seated2: bool = steps.call(func(): return view.seated_ids().size() == 4)
	view.hours_override = 21.0
	var kids_bed: bool = steps.call(func(): return ["vanya", "masha", "polya"].all(func(id): return view.state_of(id) == "inside"))
	_check(seated2 and kids_bed and view.state_of("alyona") == "sit", "21 時: 子どもは席を立って寝に行き、配偶者はまだ座っている")
	view.hours_override = 23.0
	var all_bed: bool = steps.call(func(): return view.state_of("alyona") == "inside")
	_check(all_bed and not view.figure_of("alyona").sitting, "配偶者も寝る時刻に寝る")
	view.set_night(0.0)
	view.hours_override = 12.0
	view.step(0.1)

# 田植え・雪かき・石臼を一緒に(2026-11-18 とむ「E」)。県を選んで、季節を動かして確かめる(3D のテストの最後なので、ほかに響かない)
func _test_family_seasons() -> void:
	print("田植え・雪かき・石臼を一緒に")
	var w = main.world
	var f = w.family
	var g = w.garden
	var view: Node3D = main.get_node("Family")
	var player: CharacterBody3D = main.get_node("Player")
	var hud = main.get_node("HUD")
	var steps := func(cond: Callable) -> bool:
		for _i in range(2000):
			if cond.call():
				return true
			view.step(0.1)
		return cond.call()
	var gather := func(at: Vector2) -> void:  # みんなを近くに集める(昼・外)
		for id in view.people_ids():
			var p: Dictionary = view._people[id]
			if p.state == "sit":
				view._get_up(p)
			view._end_invite(p)
			p.pos = at + Vector2(view.people_ids().find(id) * 1.2, 0)
			p.indoor = false
			p.tasks = []
			view._stand(p)
			p.wait = 1000.0
	if not w.region.is_chosen():
		w.choose_region("niigata")
	view.set_night(0.0)
	view.hours_override = 12.0
	# 石臼(季節を問わない): 配偶者がそばで待ち、2 人で回すと今日挽ける量が 2 倍
	w.mill.site = Vector2(-12, 12)
	g.produce.wheat = 20
	gather.call(Vector2(-12, 6))
	player.global_position = Vector3(-12, 0, 13.2)
	main.family_talk._talk_family("alyona")
	_check(main.shop_rows().any(func(r): return r.id == "invite_mill"), "石臼を置くと「一緒に石臼を回そう」が出る")
	main._on_shop_action("invite_mill")
	_check(hud._message.contains("5kg → 10kg") and w.mill.hand_limit() == 10, "誘うと今日手で挽ける量が 5kg → 10kg: " + hud._message.replace("\n", " "))
	var at_mill: bool = steps.call(func(): return view.mill_helper() == "alyona")
	_check(at_mill, "配偶者が石臼のそばへ行って待つ")
	var left_before: int = w.mill.hand_left()
	main._mill_action()
	_check(hud._message.contains("2 人で回している") and w.mill.hand_left() == left_before - 1 and view.figure_of("alyona").current_action() == "grind", "一緒に回す: " + hud._message)
	view._end_invite(view._people["alyona"])
	# 田植え(春): ついてきて、となりの空いた田んぼにも植える
	w.time.set_today("2027-05-10")
	w.refresh_season()
	var paddies := [Vector2(-1.5, -46.5), Vector2(1.5, -46.5), Vector2(-1.5, -43.5)]
	for q in paddies:
		if w.land.plot_at(q) == null:
			w.land.toggle_plot(q)
		g.crops = g.crops.filter(func(c): return c.pos != q)
	_check(paddies.all(func(q): return w.land.plot_at(q) != null and g.is_paddy_spot(q)), "川のそばに田んぼにできる区画が 3 つ")
	g.seeds.rice = 5
	gather.call(Vector2(-4, -42))
	player.global_position = Vector3(-1.5, 0, -46.5)
	main.family_talk._talk_family("alyona")
	main._on_shop_action("invite_rice")
	main.family_talk._talk_family("vanya")
	main._on_shop_action("invite_rice")
	_check(view.invite_of("alyona") == "rice" and view.invite_of("vanya") == "rice", "配偶者と子どもを田植えに誘う")
	steps.call(func(): return ["alyona", "vanya"].all(func(id): return view.state_of(id) == "stand" and view.person_pos(id).distance_to(main.player_pos()) <= view.FOLLOW_DIST + 0.3))
	main.selected_crop = "rice"
	main._sow(main.player_pos())
	_check(paddies.all(func(q): return g.crop_at(q).get("kind", "") == "rice") and int(g.seeds.rice) == 2, "1 回の田植えで 3 つの田んぼに植わる(苗 5 → 2)")
	_check(hud._message.contains("となりの田んぼに植えてくれた"), "知らせ: " + hud._message.replace("\n", " "))
	var planted: bool = steps.call(func(): return ["alyona", "vanya"].any(func(id): return view.figure_of(id).current_action() == "plant"))
	_check(planted, "家族が田んぼへ行って植える動きをする")
	# 雪かき(冬): 横に並んで、隣のマスの雪もどかす
	w.time.set_today("2028-01-15")
	w.refresh_season()
	gather.call(Vector2(10, -10))
	player.global_position = Vector3(10, 0, -5)
	main.family_talk._talk_family("vanya")
	_check(main.shop_rows().any(func(r): return r.id == "invite_snow") and not main.shop_rows().any(func(r): return r.id == "invite_rice"), "冬は雪かきが出て、田植えは出ない")
	main._on_shop_action("invite_snow")
	_check(view.invite_of("vanya") == "snow", "子どもを雪かきに誘う")
	var beside: bool = steps.call(func(): return view.person_pos("vanya").distance_to(view.snow_spot("vanya")) < 0.7)
	_check(beside and absf(view.person_pos("vanya").distance_to(main.player_pos()) - view.SNOW_SIDE) < 0.7, "プレイヤーの横に並ぶ")
	var cells_before: int = w.snow.cells.size()
	main._shovel_wait = 0.0
	main.update_shovel(0.1, true)
	_check(w.snow.cells.size() == cells_before + 2 and w.snow.is_cleared(view.person_pos("vanya")), "自分のマスと、横の子どものマスの雪がどける")
	_check(view.figure_of("vanya").current_action() == "shovel", "子どもも雪をすくう動きをする")
	view._end_invite(view._people["vanya"])

# ── 自分の名前と性別(2026-11-16) ─────────────────────────────────
func _test_profile_view() -> void:
	print("自分の名前と性別")
	var w = main.world
	var p = w.profile
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var figure: Node3D = player.get_node("Body/Figure")
	_check(not p.chosen and main.profile_suffix() == "" and main.with_call("{呼}ありがとう") == "ありがとう", "決める前は呼びかけなし")
	_check(main.kitchen_panel.diary_text().begins_with("%d月%d日の日記" % [int(w.forest.today().substr(5, 2)), int(w.forest.today().substr(8, 2))]), "決める前の日記の見出し")
	_check(not figure.has_long_hair(), "決める前は今の髪")
	main.open_profile_picker()
	_check(hud.is_picker_open() and hud.profile_picker.visible and not player.is_physics_processing(), "自分のことを決める画面が開き、そのあいだは歩かない")
	hud.profile_picker.type_name("とむ")
	hud.profile_picker.set_sex("f")
	hud.profile_picker.press("次へ")
	hud.profile_picker.press("これで始める")
	_check(p.chosen and p.name == "とむ" and p.sex == "f" and player.is_physics_processing(), "決めると閉じて、歩ける")
	_check(hud._message.contains("ようこそ、とむさん"), "ようこそと知らせる")
	_check(figure.has_long_hair() and figure.get_node("Hips/Upper/Head/LongHair").get_child_count() >= 4, "女性は長めの髪と三つ編み")
	_check(main.profile_suffix() == "  とむ(女性)" and hud._inventory_lines()[0] == "─ 持ち物 ─  とむ(女性)", "持ち物の見出しに名前")
	_check(main.kitchen_panel.diary_text().contains("日 とむの日記"), "日記の見出しに名前")
	_check(main.with_call("{呼}ありがとう、助かったよ。") == "とむさん、ありがとう、助かったよ。", "近所の人は「とむさん、」と呼ぶ")
	_check(main.with_call("{呼}無理しないでね。", "spouse") == "とむ、無理しないでね。", "配偶者は「とむ、」と呼ぶ")
	_check(main.with_call("{親}見て見て!", "child") == "お母さん、見て見て!", "子どもは「お母さん、」と呼ぶ")
	_check(main.visitor_talk.VISITOR_CHATS.nina.any(func(l): return l.begins_with("{呼}")) and main.visitor_talk.VISITOR_THANKS.values().all(func(l): return l.contains("{呼}")), "近所の人の言葉のいくつかとお礼で名前を呼ぶ")
	# 名前を付け直す(Y。自分の行がいちばん上)
	var e := InputEventKey.new()
	e.keycode = KEY_Y
	e.pressed = true
	main._unhandled_input(e)
	_check(hud.family_names.visible and hud.family_names.name_of("self") == "とむ", "Y の画面に自分の行がある")
	hud.family_names.type_name("self", "トム")
	hud.family_names.press("決める")
	_check(p.name == "トム" and p.sex == "f" and hud._message.contains("とむ → トム"), "自分の名前を付け直せる(性別はそのまま)")
	# 見た目を戻す(ほかのテストの見た目に響かないように)
	player.set_sex("")
	_check(not figure.has_long_hair(), "性別を決めないなら今の髪")

# 一族の土地の外では植えられない(2026-11-16)
func _test_no_planting_outside() -> void:
	print("土地の外には植えない")
	var w = main.world
	var hud = main.get_node("HUD")
	w.forest.seeds.birch = 2
	main.selected_species = "birch"
	main.selected_form = "seed"
	var before: int = w.forest.trees.size()
	main._on_plant_tree(Vector2(5, -54))
	_check(w.forest.trees.size() == before and w.forest.seeds.birch == 2, "外の林で SPACE を押しても種をまかない")
	_check(hud._message.begins_with("一族の土地の外には植えられない"), "外では植えられないと知らせる")

# 小屋の中の家族(2026-11-16)
func _test_cabin_family() -> void:
	print("小屋の中の家族")
	var w = main.world
	var f = w.family
	var view: Node3D = main.get_node("Family")
	var player: CharacterBody3D = main.get_node("Player")
	var steps := func(cond: Callable) -> bool:
		for _i in range(2000):
			if cond.call():
				return true
			view.step(0.1)
		return cond.call()
	w.forest.trees.clear()
	w.cabin.site = Vector2(-20, -20)
	w.cabin.stage = w.cabin.STAGES.size()
	view._sync_tent()
	player.global_position = Vector3(30, 0, 30)
	_check(view.tent_node() == null and f.home_pos() == w.cabin.door_pos() + Vector2(0, f.DOOR_OUT), "小屋が完成すると、家は小屋(戸口の外から出入りする)")
	for id in view.people_ids():
		var p: Dictionary = view._people[id]
		p.pos = Vector2(-10, -10) + Vector2(view.people_ids().find(id), 0)
		p.indoor = false
		view._stand(p)
		p.wait = 0.0
	# 子どものベッド(2 段ベッドと小さいベッド)が南西に置かれる
	view._sync_beds()
	var beds: Node3D = view.beds_node()
	_check(beds != null and beds.get_node_or_null("Bunk") != null and beds.get_node_or_null("Cot") != null, "子ども 3 人: 2 段ベッドと小さいベッドがある")
	var bunk_rect := Rect2(w.cabin.site + Family.BUNK_OFFSET - Family.BUNK_SIZE * 0.5, Family.BUNK_SIZE)
	var by_bunk := Transform3D(Basis.IDENTITY, Vector3(bunk_rect.get_center().x, 0, bunk_rect.end.y + 0.8))
	_check(player.test_move(by_bunk, Vector3(0, 0, -1.2)), "2 段ベッドにはぶつかる(上に乗れない)")
	# 暗くなると戸口から入って、寝る時刻までは小屋の中で起きている(配偶者はストーブの前、子どもはテーブルのまわり)
	view.set_night(1.0)
	view.hours_override = 18.0
	var all_in: bool = steps.call(func(): return view.people_ids().all(func(id): return view._people[id].get("settled", false) and view.state_of(id) == "stand"))
	_check(all_in, "暗くなると、みんな小屋に入る")
	_check(view.people_ids().all(func(id): return view.person_pos(id).distance_to(view.indoor_spot(id)[0]) < 0.3), "寝る時刻までは、いつもの場所で起きている")
	_check(view.people_ids().all(func(id): return absf(view.figure_of(id).position.y - view.CABIN_FLOOR_Y) < 0.01), "床の高さに立っている")
	var stove_front: Vector2 = w.cabin.site + w.cabin.STOVE_OFFSET + Vector2(-0.75, 0.6)
	_check(w.cabin.is_at_stove(stove_front) and view.people_ids().all(func(id): return view.person_pos(id).distance_to(stove_front) > 0.5), "家族がいても、ストーブの前で料理できる")
	# 寝る時刻: それぞれのベッドで横になる
	view.hours_override = 23.0
	var all_asleep: bool = steps.call(func(): return view.people_ids().all(func(id): return view.state_of(id) == "inside"))
	_check(all_asleep, "23 時: みんな寝ている")
	var in_bed := true
	for id in view.people_ids():
		var fig: Node3D = view.figure_of(id)
		var bed: Dictionary = f.bed_of(id)
		in_bed = in_bed and fig.visible and Vector2(fig.position.x, fig.position.z).distance_to(bed.feet) < 0.05 and fig.position.y > view.CABIN_FLOOR_Y + 0.3
	_check(in_bed, "それぞれのベッドで横になっている(床より上)")
	_check(f.bed_of("alyona").kind == "double" and view.figure_of("alyona").basis.y.normalized().is_equal_approx(Vector3(-1, 0, 0)) and view.figure_of("vanya").basis.y.normalized().is_equal_approx(Vector3(-1, 0, 0)), "大きいベッドも 2 段ベッドも、頭は西の枕")
	_check(view.figure_of("vanya").position.y > view.CABIN_FLOOR_Y + 1.2 and view.figure_of("masha").position.y < view.CABIN_FLOOR_Y + 0.6, "上の子は 2 段ベッドの上、下の子は下の段")
	_check(view.people_ids().all(func(id): return view.figure_of(id).eyes_closed() and view.cover_of(id) != null), "目を閉じて、掛け布団がかかっている")
	_check(not w.cabin.rect().has_point(Vector2.ZERO) and w.cabin.rect().has_point(f.bed_of("alyona").feet), "ベッドは小屋の中")
	# 朝: 起きてベッドのそばに立ち、明るくなったら戸口から出ていく
	view.hours_override = 7.0
	view.step(0.1)
	var vanya: Dictionary = view._people["vanya"]
	_check(vanya.state == "stand" and vanya.indoor and w.cabin.is_inside(vanya.pos), "朝はベッドから起きて、小屋の中に立つ")
	_check(absf(view.figure_of("vanya").position.y - view.CABIN_FLOOR_Y) < 0.01 and not view.figure_of("vanya").eyes_closed(), "小屋の中では床の高さに立つ(目を開けて)")
	view.set_night(0.0)
	view.hours_override = 12.0
	for id in view.people_ids():
		view._people[id].wait = 0.0
	var went_out: bool = steps.call(func(): return view.people_ids().all(func(id): return not view._people[id].get("indoor", false)))
	_check(went_out, "戸口から外へ出ていく")
	_check(view.people_ids().all(func(id): return not w.cabin.rect().grow(0.3).has_point(view.person_pos(id))), "出たあとは、みんな小屋の外")
	# 昼: ときどき小屋に入って過ごす(配偶者はストーブの前)
	var al: Dictionary = view._people["alyona"]
	al.pos = w.cabin.door_pos() + Vector2(2, 3)
	view._stand(al)
	view._go(al, f.home_pos(), "enter")
	var settled: bool = steps.call(func(): return al.state == "stand" and al.get("indoor", false))
	var spot: Array = view.indoor_spot("alyona")
	_check(settled and al.pos.distance_to(spot[0]) < 0.5, "昼は小屋に入って、ストーブの前に立つ")
	_check(absf(view.figure_of("alyona").position.y - view.CABIN_FLOOR_Y) < 0.01 and not al.shape.disabled, "小屋の中でも当たり判定がある")
	_check(al.wait >= view.INDOOR_SECONDS[0], "しばらく小屋の中で過ごす")
	# 寝る時刻になったら、小屋の中からそのままベッドへ
	view.set_night(1.0)
	view.hours_override = 22.5
	al.wait = 0.0
	var slept: bool = steps.call(func(): return al.state == "inside")
	_check(slept and view.figure_of("alyona").basis.y.normalized().is_equal_approx(Vector3(-1, 0, 0)), "小屋の中にいれば、寝る時刻にそのままベッドで寝る")
	_test_family_together()
	_test_family_seasons()
	# 片付け(このあとのテストのため)
	view.set_night(0.0)
	view.hours_override = 12.0
	view.step(0.1)
	w.cabin.site = null
	w.cabin.stage = 0
	view._sync_tent()
	view._sync_beds()

# 市場で売る数を選ぶ(2026-11-30 とむ「収穫した作物を売るとき、売れる数を選択できるように」)
func _test_sell_count() -> void:
	print("売る数を選ぶ")
	var w = main.world
	var g = w.garden
	var m = w.market
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var keep_pos: Vector3 = player.global_position
	var row := func(id): 
		for r in main.visible_shop_rows():
			if r.id == id:
				return r
		return null
	var focused := func() -> String:
		var b = hud.get_viewport().gui_get_focus_owner()
		return b.text if b is Button else ""
	player.global_position = Vector3(0, 0, 54)
	main._panel = "market"
	if not hud.is_shop_open():
		main._toggle_shop()
	g.produce.radish = 25
	var price: int = m.sell_price("radish")
	var name: String = main.produce_name("radish")
	var unit: String = main.produce_unit("radish")
	var money: int = m.money
	main.market_panel._sell_page = main.market_panel._sell_page_of("radish")
	hud.refresh_shop()
	main._on_shop_action("sell_radish")
	_check(m.money == money and g.produce.radish == 25, "売る行を押しただけでは売れない")
	_check(row.call("count_sell") != null and row.call("count_sell").text == "売る: %s 25%s(+%d₽)" % [name, unit, 25 * price], "はじめは全部の数で、金額も出る")
	_check(focused.call().begins_with("売る: %s 25" % name), "決める行にフォーカスが移る(そのまま押せば全部売れる)")
	_check(row.call("page_sell") == null and row.call("sell_radish") == null, "数を選んでいるあいだ、売る列はほかの品を出さない")
	_check(row.call("count_up10") != null and row.call("close") != null and row.call("count_back") != null, "10 ずつ増減・やめる・閉じるの行がある")
	var down_button: Button = hud._shop_columns[1].get_children().filter(func(b): return b.text == hud._shown(row.call("count_down").text))[0]
	down_button.grab_focus()  # 押したボタンにはフォーカスが来る(クリック・タップ・Enter)
	down_button.pressed.emit()
	_check(main.market_panel.sell_count == 24 and row.call("count_sell").text.contains("24%s(+%d₽)" % [unit, 24 * price]), "1つ減らすと数と金額が変わる")
	_check(focused.call() == hud._shown(row.call("count_down").text), "押した行にフォーカスが残る(続けて押せる)")
	main._on_shop_action("count_down10")
	main._on_shop_action("count_up")
	_check(main.market_panel.sell_count == 15, "10減らす・1つ増やす")
	main._on_shop_action("count_up10")
	main._on_shop_action("count_up10")
	main._on_shop_action("count_up")
	_check(main.market_panel.sell_count == 25, "持っている数より多くはならない")
	main._on_shop_action("count_one")
	main._on_shop_action("count_down")
	_check(main.market_panel.sell_count == 1, "1つより少なくはならない")
	main._on_shop_action("count_all")
	_check(main.market_panel.sell_count == 25, "全部にする")
	main._on_shop_action("count_one")
	main._on_shop_action("count_up")
	main._on_shop_action("count_up")
	main._on_shop_action("count_sell")
	_check(m.money == money + 3 * price and g.produce.radish == 22, "選んだ 3kg だけ売れる")
	_check(hud._message.contains("%sを3%s売った(+%d₽)(残り 22%s)" % [name, unit, 3 * price, unit]), "売った数と残りを知らせる: %s" % hud._message)
	_check(row.call("page_sell") != null and row.call("sell_radish") != null and row.call("count_sell") == null, "売ると品の一覧に戻る")
	_check(focused.call().begins_with("売る品:"), "戻るとページの行にフォーカス")
	# やめる
	main._on_shop_action("sell_radish")
	main._on_shop_action("count_back")
	_check(g.produce.radish == 22 and row.call("sell_radish") != null, "やめると売らずに一覧に戻る")
	# 選んでいる途中で閉じると、次は一覧から
	main._on_shop_action("sell_radish")
	main._on_shop_action("close")
	main._toggle_shop()
	_check(row.call("count_sell") == null and row.call("page_sell") != null and g.produce.radish == 22, "途中で閉じると売らず、次に開くと一覧から")
	# 10 以下なら 10 ずつの行は出さない
	g.produce.radish = 4
	main._on_shop_action("sell_radish")
	_check(row.call("count_up10") == null and row.call("count_all").text.contains("4%s" % unit), "10 以下なら 10 ずつの行は出ない")
	# 選んでいるあいだに品がなくなったら一覧へ
	g.produce.radish = 0
	hud.refresh_shop()
	_check(row.call("count_sell") == null and row.call("page_sell") != null, "品がなくなると一覧に戻る")
	main._on_shop_action("close")
	m.money = money
	player.global_position = keep_pos

# 雨と雪の日のカッパ(2026-11-30 とむ「雨や雪の時はユーザーと配偶者や子どももカッパを着る」)
func _test_raincoat() -> void:
	print("雨と雪の日のカッパ")
	var w = main.world
	var f = w.family
	var forest = w.forest
	var view: Node3D = main.get_node("Family")
	var weather = main.get_node("Weather")
	var player: CharacterBody3D = main.get_node("Player")
	var figure = player._figure
	var keep := [forest.last_day, forest.today_event, forest.season]
	var hidden_hats := func(fig: Node3D) -> Array:  # フードの下に隠す物の見え方
		return fig.get_node("Hips/Upper/Head").get_children().filter(func(n): return n.has_meta("under_hood")).map(func(n): return n.visible)
	player.set_indoors(false)
	player.global_position = Vector3(30, 0, 30)
	forest.last_day = forest.today()
	forest.today_event = "birds"
	forest.set_season("summer")
	weather.refresh(true)
	weather._process(0.0)
	view.dress_for_weather()
	_check(not player.has_raincoat() and not view.figure_of("alyona").has_raincoat(), "晴れの日はカッパを着ない")
	_check(hidden_hats.call(view.figure_of("alyona")) == [true, true], "晴れの日は頭巾が見える")
	# 雨
	forest.today_event = "rain"
	weather.refresh(true)
	weather._process(0.0)
	_check(player.has_raincoat(), "雨の日、外ではプレイヤーがカッパを着る")
	_check(figure.get_node("Hips/Upper/Head/Hood").visible and figure.get_node("Hips/Upper/Raincoat").visible and figure.get_node("Hips/RaincoatSkirt").visible, "フード・上着・裾が見える")
	_check(figure.get_node("Hips/Upper/ArmLSpread/ArmL/RaincoatSleeve").visible and figure.get_node("Hips/Upper/ArmRSpread/ArmR/RaincoatSleeve").visible, "両腕に袖")
	var ids: Array = view.people_ids()
	for id in ids:  # みんな外に立たせる
		view._people[id].pos = Vector2(-40 + ids.find(id) * 3.0, 40)
	view.dress_for_weather()
	_check(ids.size() == 4 and ids.all(func(id): return view.figure_of(id).has_raincoat()), "配偶者も子どももカッパを着る")
	_check(f.members.all(func(m): return view.look_of(m).look.has("RAINCOAT")), "一人ずつカッパの色がある")
	_check(hidden_hats.call(view.figure_of("alyona")) == [false, false], "頭巾はフードの下に隠れる")
	# 屋内では脱ぐ
	view._people["masha"].pos = f.tent
	view.dress_for_weather()
	_check(not view.figure_of("masha").has_raincoat() and view.figure_of("vanya").has_raincoat(), "テントの中にいる子どもは脱ぐ")
	player.set_indoors(true)
	weather._process(0.0)
	_check(not player.has_raincoat(), "小屋・テントの中ではプレイヤーも脱ぐ")
	player.set_indoors(false)
	weather._process(0.0)
	_check(player.has_raincoat(), "外へ出るとまた着る")
	# 雪(雪の積もる土地の冬は、同じ日が雪になる)
	forest.set_season("winter")
	weather.refresh(true)
	weather._process(0.0)
	view.dress_for_weather()
	_check(weather._snow.emitting == forest.snowy_winter() and player.has_raincoat() and view.figure_of("alyona").has_raincoat(), "雪の日もカッパを着る")
	# 止むと脱ぐ
	forest.today_event = "birds"
	weather.refresh(true)
	weather._process(0.0)
	view.dress_for_weather()
	_check(not player.has_raincoat() and not ids.any(func(id): return view.figure_of(id).has_raincoat()), "降っていない日は脱ぐ")
	_check(not figure.get_node("Hips/Upper/Head/Hood").visible and hidden_hats.call(view.figure_of("alyona")) == [true, true], "フードが消えて、頭巾がまた見える")
	forest.last_day = keep[0]
	forest.today_event = keep[1]
	forest.set_season(keep[2])
	weather.refresh(true)

# 一緒に作業しているあいだに話しかけると、その作業の話をする(2026-11-30 とむ「依頼とは関係ないデフォルトの会話になってる」)
func _test_task_talk() -> void:
	print("作業中の家族と話す")
	var w = main.world
	var f = w.family
	var g = w.garden
	var view: Node3D = main.get_node("Family")
	var hud = main.get_node("HUD")
	var talk := func(id: String) -> String:
		main.family_talk._talk_family(id)
		return main.family_talk._family_talk.text
	var row_ids := func() -> Array: return main.family_talk.family_rows().map(func(r): return r.id)
	# 何もしていないときは、いつもの言葉
	var plain: String = talk.call("alyona")
	_check(not plain.contains("ストーブの前で待ってるよ") and not row_ids.call().has("end_invite"), "何もしていないときは、いつもの言葉で、おしまいの行もない")
	main._on_shop_action("close")
	# 料理に誘っているあいだ
	view.start_invite("alyona", "cook")
	var cooking: String = talk.call("alyona")
	_check(cooking.contains("ストーブの前で待ってるよ") and cooking.contains("一緒に作ってくれる"), "料理に誘っているあいだは、料理の話をする: " + cooking.replace("\n", " "))
	_check(row_ids.call()[0] == "end_invite" and main.family_talk.family_rows()[0].text == "料理はまた今度にしよう", "おしまいにする行が先頭に出る")
	main._on_shop_action("end_invite")
	_check(view.invite_of("alyona") == "" and not hud.is_shop_open() and hud._message.contains("また今度にしよう"), "おしまいにできる: " + hud._message.replace("\n", " "))
	# 子どもとの夕食: 呼びかけが入り、食べ方を教える
	view.start_invite("masha", "dinner")
	var dinner: String = talk.call("masha")
	_check(dinner.contains("早く食べようよ") and dinner.contains("H を押して食べる") and not dinner.contains("{"), "夕食のあいだは、夕食の話をする: " + dinner.replace("\n", " "))
	hud.touch_mode = true
	var touch_dinner: String = hud._shown(dinner)
	var touch_snow: String = hud._shown(main.family_talk.task_chat("vanya", "snow"))
	hud.touch_mode = false
	_check(not touch_dinner.contains("H を") and not touch_snow.contains("U を"), "タッチではキーがボタンの名前になる: %s / %s" % [touch_dinner.replace("\n", " "), touch_snow.replace("\n", " ")])
	main._on_shop_action("end_invite")
	_check(view.invite_of("masha") == "" and hud._message.contains("もうおしまい?"), "子どもは子どもの言葉で終わる")
	# 進み具合が言葉に出る
	var ripe: int = g.crops.filter(func(c): return g.is_ripe(c)).size()
	var harvest_line: String = main.family_talk.task_chat("alyona", "harvest")
	_check(harvest_line.contains("あと%dつ" % ripe) if ripe > 0 else harvest_line.contains("もうないね"), "収穫: 実った区画の残りを話す(%d)" % ripe)
	var keep_rice: int = int(g.seeds.get("rice", 0))
	g.seeds["rice"] = 4
	_check(main.family_talk.task_chat("alyona", "rice").contains("苗はあと4本"), "田植え: 苗の残りを話す")
	g.seeds["rice"] = 0
	_check(main.family_talk.task_chat("alyona", "rice").contains("苗がなくなった"), "田植え: 苗がなくなったら、そう話す")
	g.seeds["rice"] = keep_rice
	_check(main.family_talk.task_chat("alyona", "mill").contains("あと%dkg" % w.mill.hand_left()), "石臼: 今日挽ける量を話す")
	var keep_spotted: Array = f.spotted.duplicate()
	var keep_spotted_day: int = f.spotted_day
	f.spotted = ["squirrel"]
	f.spotted_day = f.day_number()
	_check(main.family_talk.task_chat("masha", "explore").contains("もう1種類見つけたよ"), "生き物探し: 今日見つけた数を話す")
	f.spotted = ["squirrel", "hare", "fox"]
	_check(main.family_talk.task_chat("masha", "explore").contains("1 日 3 種類まで"), "生き物探し: 上限まで見つけたら、そう話す")
	f.spotted = keep_spotted
	f.spotted_day = keep_spotted_day
	var wild: int = f.wild_pickups().size()
	var seeds_line: String = main.family_talk.task_chat("vanya", "seeds")
	_check(seeds_line.contains("%dか所" % wild) if wild > 0 else seeds_line.contains("全部拾えた"), "種拾い: 林に残っている種を話す(%d)" % wild)
	_check(main.family_talk.task_chat("vanya", "snow").contains("U を押したまま歩く"), "雪かき: してくれることを話す")
	# 残りがあるとき(実った区画・林の種)
	var keep_crops: Array = g.crops.duplicate()
	var keep_pickups: Array = w.forest.pickups.duplicate()
	g.crops.append({"pos": Vector2(40, 40), "kind": "radish", "sown_day": g.day_number() - 9, "water_days": 0, "last_watered": "", "head": 0.0})
	var ripe_now: int = g.crops.filter(func(c): return g.is_ripe(c)).size()
	_check(ripe_now > 0 and main.family_talk.task_chat("vanya", "harvest").contains("実ってるの、あと%dつあるよ" % ripe_now), "収穫: 実った区画があれば、残りの数を話す(%d)" % ripe_now)
	w.forest.pickups.append({"pos": Vector2(5, -55), "species": "birch", "amount": 3})
	w.forest.pickups.append({"pos": Vector2(9, -56), "species": "birch", "amount": 3})
	_check(main.family_talk.task_chat("vanya", "seeds").contains("まだ種が%dか所" % f.wild_pickups().size()), "種拾い: 林に残っている種の数を話す(%d)" % f.wild_pickups().size())
	g.crops.assign(keep_crops)
	w.forest.pickups.assign(keep_pickups)

# 訪問者と話す画面を開いたまま日付をまたぐ(レビュー S7)。日付を 1 日進めるので、3D のテストの最後に置く
func _test_visitor_day_change() -> void:
	print("訪問者の画面を開いたまま日付をまたぐ")
	var w = main.world
	var hud = main.get_node("HUD")
	var player: CharacterBody3D = main.get_node("Player")
	var today: int = w.forest.day_number()
	w.visitors.visit = {"day": today, "who": "nina", "kind": "chat", "done": false, "line": 0}
	w.visitors.changed.emit()
	main._panel = "visitor"
	player.set_physics_process(false)
	hud.open_shop()
	w.time.shift_days(1)
	main._check_new_day()
	_check(int(w.visitors.visit.get("day", -1)) == today + 1, "次の日の訪問に入れ替わった")
	_check(main._panel != "visitor" and not hud.is_shop_open(), "前の日の人と話す画面は閉じる")
	_check(player.is_physics_processing(), "閉じたあとは歩ける")
	_check(not bool(w.visitors.visit.get("done", false)), "今日の人を「話し終えた」ことにはしない(今日も来られる)")
	# 同じ日のうちに訪問がなくなったとき(来ない日の形)も閉じる
	w.visitors.visit = {"day": today + 1, "who": "nina", "kind": "chat", "done": false, "line": 0}
	main._panel = "visitor"
	player.set_physics_process(false)
	hud.open_shop()
	w.visitors.visit = {"day": today + 1}
	main._check_new_day()
	_check(main._panel != "visitor" and not hud.is_shop_open(), "訪問がなくなったら画面を閉じる")
	w.time.shift_days(-1)

# 市場で売り買いしても、木・畑・池・クエストの印を作り直さない(レビュー M2)。見える持ち物(棚の瓶)だけ描き直す
func _test_market_no_rebuild() -> void:
	print("市場の売り買いでは、木や畑を作り直さない")
	var w = main.world
	var m = w.market
	var added := {}
	for name in ["Trees", "Garden", "Pond", "Quests"]:
		added[name] = 0
		main.get_node(name).child_entered_tree.connect(func(_n): added[name] += 1)
	w.forest.changed.emit()
	_check(added.Quests > 0, "(確かめ方) forest.changed ならクエストの印を作り直す")
	for name in added:
		added[name] = 0
	var keep_money: int = m.money
	m.money = 100000
	_check(m.buy("birch_seed") == "bought", "種を買える")
	w.forest.produce["apple"] = 2
	_check(m.sell_all("apple") > 0, "リンゴを売れる")
	_check(added.values().all(func(n): return n == 0), "買っても売っても作り直さない: %s" % [added])
	var jar: String = w.kitchen.RECIPES.keys()[0]
	var kitchen_changes := [0]
	var count := func(): kitchen_changes[0] += 1
	w.kitchen.changed.connect(count)
	w.kitchen.stock[jar] = 1
	m.sell_all(jar)
	w.kitchen.changed.disconnect(count)
	_check(kitchen_changes[0] == 1, "保存食を売ると、小屋の棚の瓶だけ描き直す")
	m.money = keep_money

# 体の上の札: 今ここでできること 1 つ(レビュー G6)
func _test_near_action() -> void:
	print("体のそばに、今できること")
	var w = main.world
	var hud = main.get_node("HUD")
	var player = main.get_node("Player")
	var g = w.garden
	var keep_season: String = w.forest.season
	w.forest.set_season("autumn")
	var spot := Vector2(-38, 38)
	player.global_position = Vector3(spot.x, 0, spot.y)
	var before: Array = main.near_action()
	_check(w.land.plot_at(spot) == null, "(前提) 足元に区画がない")
	w.land.toggle_plot(spot)
	_check(main.near_action() == [KEY_SPACE, "まく"], "空いた区画では「SPACE まく」(前は %s)" % [before])
	g.seeds.radish = int(g.seeds.get("radish", 0)) + 1
	_check(g.sow(spot, "radish") == "sown", "(前提) ラディッシュをまいた")
	var crop: Dictionary = g.crop_at(spot)
	crop.last_watered = ""
	_check(main.near_action() == [KEY_Q, "水やり"], "水をやっていない野菜は「Q 水やり」")
	crop.last_watered = w.forest.today()
	_check(main.near_action().is_empty() or main.near_action()[1] != "水やり", "水をやったら「水やり」は出ない")
	crop.sown_day -= 30
	crop.water_days = 30
	_check(main.near_action() == [KEY_E, "収穫"], "実った野菜は「E 収穫」")
	# 札の見た目
	hud._action_text = hud.action_text()
	hud._process(0.0)
	_check(hud._action_panel.visible and hud._action_label.text == "E 収穫", "体の上に「E 収穫」の札が出る")
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	var head: Vector2 = cam.unproject_position(player.global_position + Vector3(0, 2.4, 0))
	var box: Rect2 = hud._action_panel.get_rect()
	_check(absf(box.get_center().x - head.x) < 1.0 and absf(box.end.y - head.y) < 1.0, "札は頭の上(真ん中の下が頭の位置)")
	hud.touch_mode = true
	_check(hud.action_text() == "収穫", "タッチではキーを出さず、押すボタンの名前だけ")
	hud.touch_mode = false
	hud.text_hidden = true
	hud._process(0.0)
	_check(not hud._action_panel.visible, "F2 で文字を隠しているあいだは札も出ない")
	hud.text_hidden = false
	# 市場の前
	player.global_position = Vector3(w.market.POS.x, 0, w.market.POS.y)
	_check(main.near_action() == [KEY_B, "市場"], "市場の前では「B 市場」")
	main._toggle_shop()
	hud._process(0.0)
	_check(hud.is_shop_open() and not hud._action_panel.visible, "市場の画面を開いているあいだは札を出さない")
	main._close_shop()
	# 片付け
	g.crops.erase(crop)
	w.land.toggle_plot(spot)
	w.forest.set_season(keep_season)
