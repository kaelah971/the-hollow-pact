extends Node3D
## Her tent: a small A-frame of branches with a canvas-and-leaf cover. It goes up in stages (poles, ridge, the
## cover rising, pegs + door flap). Inside, E sleeps until dawn or dusk; while it stands it is a safe zone and the
## place she wakes after a knock-down. One mesh per stage, no lights.

const SAFE_RADIUS := 4.5
const INSIDE := 1.0           # metres from the centre that count as "inside"
const LENGTH := 2.2
const HALF_W := 1.0
const HEIGHT := 1.35

var stage := 0.0              # 0..3 built
var _poles: Node3D
var _cover: MeshInstance3D
var _door: MeshInstance3D
var _pegs: Node3D

static var _wood: StandardMaterial3D
static var _canvas: StandardMaterial3D

func _ready() -> void:
	if _wood == null:
		_wood = StandardMaterial3D.new(); _wood.albedo_color = Color(0.33, 0.23, 0.14); _wood.roughness = 1.0
		_canvas = StandardMaterial3D.new(); _canvas.albedo_color = Color(0.34, 0.32, 0.22); _canvas.roughness = 1.0
		_canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	_poles = Node3D.new(); add_child(_poles)
	for z in [-LENGTH * 0.5, LENGTH * 0.5]:
		for s in [-1.0, 1.0]:
			var p := _stick(Vector3(s * HALF_W * 1.05, 0, z), Vector3(0, HEIGHT + 0.12, z))
			_poles.add_child(p)
	var ridge := _stick(Vector3(0, HEIGHT, -LENGTH * 0.5 - 0.15), Vector3(0, HEIGHT, LENGTH * 0.5 + 0.15))
	ridge.name = "Ridge"
	_poles.add_child(ridge)
	_cover = MeshInstance3D.new(); _cover.mesh = _cover_mesh(); _cover.material_override = _canvas
	add_child(_cover)
	_door = MeshInstance3D.new()
	var dm := PrismMesh.new(); dm.size = Vector3(HALF_W * 1.3, HEIGHT * 0.95, 0.02); dm.left_to_right = 0.5
	_door.mesh = dm; _door.material_override = _canvas
	_door.position = Vector3(-HALF_W * 0.35, HEIGHT * 0.47, LENGTH * 0.5 + 0.02); _door.rotation.y = -0.5
	add_child(_door)
	_pegs = Node3D.new(); add_child(_pegs)
	for z in [-LENGTH * 0.4, 0.0, LENGTH * 0.4]:
		for s in [-1.0, 1.0]:
			var pg := _stick(Vector3(s * (HALF_W + 0.35), -0.05, z), Vector3(s * (HALF_W + 0.3), 0.18, z), 0.018)
			_pegs.add_child(pg)
	for gi in find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# low back wall only: she walks in through the door end
	var body := StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(HALF_W * 2.0, 1.0, 0.2)
	cs.shape = bx; cs.position = Vector3(0, 0.5, -LENGTH * 0.5)
	body.add_child(cs); add_child(body)
	set_stage(stage)

func _stick(a: Vector3, b: Vector3, r := 0.035) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r * 0.8; cm.bottom_radius = r; cm.height = a.distance_to(b); cm.radial_segments = 5; cm.rings = 1
	m.mesh = cm; m.material_override = _wood
	var mid := (a + b) * 0.5
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	m.transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), mid)
	return m

## Two sloped sheets with a sag and leaves stuck on (vertex colour), plus a back triangle.
func _cover_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := 6
	for s in [-1.0, 1.0]:
		for i in nz:
			var z0 := -LENGTH * 0.5 + LENGTH * i / nz
			var z1 := -LENGTH * 0.5 + LENGTH * (i + 1) / nz
			var sag0 := sin(PI * float(i) / nz) * 0.05
			var sag1 := sin(PI * float(i + 1) / nz) * 0.05
			var a := Vector3(0, HEIGHT + 0.02 - sag0, z0); var b := Vector3(0, HEIGHT + 0.02 - sag1, z1)
			var c := Vector3(s * HALF_W * 1.12, 0.02, z1); var d := Vector3(s * HALF_W * 1.12, 0.02, z0)
			var n := Vector3(s * HEIGHT, HALF_W, 0).normalized()
			var col := Color(1, 1, 1) if (i + int(s > 0)) % 3 else Color(0.85, 0.55, 0.3)
			st.set_color(col)
			for v in ([a, b, c, a, c, d] if s > 0 else [a, c, b, a, d, c]):
				st.set_normal(n); st.add_vertex(v)
	var back := [Vector3(-HALF_W * 1.12, 0.02, -LENGTH * 0.5), Vector3(0, HEIGHT, -LENGTH * 0.5), Vector3(HALF_W * 1.12, 0.02, -LENGTH * 0.5)]
	for v in back:
		st.set_color(Color(0.9, 0.9, 0.9)); st.set_normal(Vector3.BACK); st.add_vertex(v)
	_canvas.vertex_color_use_as_albedo = true
	return st.commit()

## 0: nothing, 1: poles, 2: ridge + cover rising, 3: pegs and the door flap.
func set_stage(s: float) -> void:
	stage = s
	if _poles == null: return
	_poles.visible = s > 0.0
	_poles.scale = Vector3(1, clampf(s, 0.05, 1.0), 1)
	_poles.get_node("Ridge").visible = s >= 1.0
	_cover.visible = s > 1.0
	_cover.scale = Vector3(1, clampf(s - 1.0, 0.02, 1.0), 1)
	_pegs.visible = s >= 2.2
	_door.visible = s >= 2.7

func is_safe(p: Vector3) -> bool:
	return stage >= 3.0 and Vector2(p.x - global_position.x, p.z - global_position.z).length() < SAFE_RADIUS

func inside(p: Vector3) -> bool:
	return (global_transform.affine_inverse() * p).length() < INSIDE + 0.2 and stage >= 3.0

## Where she lies (and wakes), just inside the door.
func bed_point() -> Vector3:
	return global_transform * Vector3(0, 0, 0.2)

## Raise it over `secs` seconds (the build animation plays meanwhile).
func raise(secs: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(set_stage, 0.0, 3.0, secs)
	return tw
