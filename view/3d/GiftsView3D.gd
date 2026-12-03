extends Node3D

# ── 餌台のそばの、生き物の贈り物の 3D 表示(2026-12-03) ─────────────────────
# 状態は logic/Friends.gd。木の実は茶色の粒 3 つ、羽は白っぽい細長い板、きれいな小石はつやのある青灰色の粒。
# 引いたカメラでも見えるよう、実物より大きく(SIZE 倍)、落ちている種(PickupsView3D)と同じ拾える輪と、浮かぶ橙の目印を付ける。
# 変わったら作り直す(数は餌台の数まで)
const Friends = preload("res://logic/Friends.gd")
const Look = preload("res://view/3d/Look.gd")

const NUT := Color(0.50, 0.32, 0.14)
const NUT_CAP := Color(0.36, 0.28, 0.16)
const FEATHER := Color(0.92, 0.90, 0.84)
const FEATHER_TIP := Color(0.34, 0.36, 0.40)
const PEBBLE := Color(0.62, 0.70, 0.80)
const SIZE := 2.0           # 実物に対する大きさ
const MARKER_Y := 1.4       # 目印の高さ(落ちている種と同じ)

var friends: Friends
var _ball := SphereMesh.new()
var _box := BoxMesh.new()
var _marker_mesh := SphereMesh.new()
var _marker_mat := Look.mat(Color(1.0, 0.55, 0.12), true, 1.5)  # 落ちている種と同じ、淡い地面でも目立つ橙
var _ring_mat := Look.mat(Color(1.0, 0.55, 0.12, 0.9), true)
var _markers := []
var _t := 0.0

func setup(f: Friends) -> void:
	friends = f
	_ball.radius = 0.5
	_ball.height = 1.0
	_ball.radial_segments = 10
	_ball.rings = 5
	_marker_mesh.radius = 0.5
	_marker_mesh.height = 1.0
	_marker_mesh.radial_segments = 4  # ひし形に見える低い分割
	_marker_mesh.rings = 2
	friends.changed.connect(_rebuild)
	_rebuild()

func _process(delta: float) -> void:
	_t += delta
	for i in range(_markers.size()):
		var m: Node3D = _markers[i]
		m.position.y = MARKER_Y + 0.2 * sin(_t * 2.0 + i)
		m.rotation.y = _t * 1.5

# 贈り物 1 つは、置いた場所の Node3D(子: 形 → 拾える輪 → 目印)
func _rebuild() -> void:
	Look.clear_children(self)
	_markers.clear()
	for g in friends.gifts:
		var spot := Node3D.new()
		spot.position = Look.at(g.pos)
		add_child(spot)
		var root := Node3D.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = ("gift_look:%.1f:%.1f" % [g.pos.x, g.pos.y]).hash()
		root.rotation.y = rng.randf() * TAU
		root.scale = Vector3.ONE * SIZE
		spot.add_child(root)
		spot.add_child(Look.ring(Vector2.ZERO, 0.55, 0.1, _ring_mat))  # 拾える範囲の目安になる輪
		var marker := Look.mesh_node(_marker_mesh, _marker_mat, Vector3(0, MARKER_Y, 0), Vector3(0.55, 0.85, 0.55))
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spot.add_child(marker)
		_markers.append(marker)
		match str(g.kind):
			"seed":  # どんぐり 3 つ(帽子つき)
				for i in range(3):
					var p := Vector3(-0.09 + i * 0.09, 0.05, rng.randf_range(-0.05, 0.05))
					_part(root, _ball, NUT, p, Vector3(0.08, 0.10, 0.08))
					_part(root, _ball, NUT_CAP, p + Vector3(0, 0.045, 0), Vector3(0.085, 0.04, 0.085))
			"feather":  # 羽: 白い軸と、先の黒い帯
				_part(root, _box, FEATHER, Vector3(0, 0.02, 0), Vector3(0.07, 0.015, 0.30))
				_part(root, _box, FEATHER_TIP, Vector3(0, 0.021, -0.12), Vector3(0.075, 0.016, 0.07))
			"pebble":
				_part(root, _ball, PEBBLE, Vector3(0, 0.04, 0), Vector3(0.14, 0.08, 0.11))

func _part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, scl: Vector3) -> void:
	parent.add_child(Look.mesh_node(mesh, Look.mat(c), pos, scl))
