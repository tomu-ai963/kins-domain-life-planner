extends Node3D

# ── 堆肥場の 3D 表示(2026-12-03) ─────────────────────────────────────
# 状態とルールは logic/Compost.gd。丸太を 2 段ずつ横に寝かせた四角い囲いの中に、積んだ草の山(緑がかった茶)と、
# できた堆肥の山(黒っぽい茶)を置く。山は量が多いほど高い。日がたって堆肥になると色が変わるので、ときどき状態を見直す。
# 通り抜けられないように、囲いに当たり判定を付ける
const Compost = preload("res://logic/Compost.gd")
const Look = preload("res://view/3d/Look.gd")

const LOG_R := 0.09        # 囲いの丸太の半径
const ROWS := 2            # 丸太の段数
const GRASS := Color(0.46, 0.52, 0.24)
const COMPOST := Color(0.20, 0.14, 0.09)
const CHECK_SECONDS := 1.0

var compost: Compost
var _shown := ""
var _wait := 0.0
var _cylinder := CylinderMesh.new()
var _ball := SphereMesh.new()
var _wood := Look.mat(Color(0.50, 0.35, 0.20))

func setup(c: Compost) -> void:
	compost = c
	_cylinder.top_radius = 0.5
	_cylinder.bottom_radius = 0.5
	_cylinder.height = 1.0
	_cylinder.radial_segments = 10
	_cylinder.rings = 1
	_ball.radius = 0.5
	_ball.height = 1.0
	_ball.radial_segments = 12
	_ball.rings = 6
	compost.changed.connect(_rebuild)
	_rebuild()

# 日がたって草が堆肥になったら作り直す
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_SECONDS
	if _state() != _shown:
		_rebuild()

func _state() -> String:
	return "%s|%d|%d" % [str(compost.site), compost.heap_grass(), compost.ready_compost()]

func _rebuild() -> void:
	Look.clear_children(self)
	_shown = _state()
	if not compost.is_placed():
		return
	var spot := Node3D.new()
	spot.name = "CompostHeap"
	spot.position = Look.at(compost.site)
	add_child(spot, true)
	var side: float = Compost.RADIUS * 2.0
	# 囲い: 4 辺に丸太を 2 段。東西の辺は南北の辺の内側に入れて、角で重ならないようにする
	for row in range(ROWS):
		var y: float = LOG_R + row * LOG_R * 2.0
		for s in [-1.0, 1.0]:
			var ns := Look.mesh_node(_cylinder, _wood, Vector3(0, y, s * (Compost.RADIUS - LOG_R)), Vector3(LOG_R * 2.0, side, LOG_R * 2.0))
			ns.rotation.z = PI / 2.0
			spot.add_child(ns)
			var ew := Look.mesh_node(_cylinder, _wood, Vector3(s * (Compost.RADIUS - LOG_R), y, 0), Vector3(LOG_R * 2.0, side - LOG_R * 4.0, LOG_R * 2.0))
			ew.rotation.x = PI / 2.0
			spot.add_child(ew)
	# 中の山(できた堆肥は西寄り、積んだ草は東寄り。片方だけなら真ん中)
	var ready: int = compost.ready_compost()
	var grass: int = compost.heap_grass() - compost.ready_grass()
	var inner: float = side - LOG_R * 4.0
	if ready > 0:
		_mound(spot, "CompostMound", COMPOST, ready * Compost.GRASS_PER_COMPOST, -0.18 if grass > 0 else 0.0, inner)
	if grass > 0:
		_mound(spot, "GrassMound", GRASS, grass, 0.18 if ready > 0 else 0.0, inner)
	_collider(spot)

# 山 1 つ(量 amount の草で、高さが決まる)
func _mound(spot: Node3D, mound_name: String, c: Color, amount: int, x: float, inner: float) -> void:
	var h: float = lerpf(0.12, 0.55, minf(amount, Compost.MAX_HEAP) / float(Compost.MAX_HEAP))
	var w: float = inner * (0.55 if x != 0.0 else 0.9)
	var m := Look.mesh_node(_ball, Look.mat(c), Vector3(x, 0.0, 0), Vector3(w, h * 2.0, inner * 0.9))
	m.name = mound_name
	spot.add_child(m)

func _collider(spot: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "CompostBody"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Compost.RADIUS * 2.0, LOG_R * 2.0 * ROWS, Compost.RADIUS * 2.0)
	shape.shape = box
	shape.position = Vector3(0, LOG_R * ROWS, 0)
	body.add_child(shape)
	spot.add_child(body)
