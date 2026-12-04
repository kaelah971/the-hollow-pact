extends Node3D
## The trader's camp by the trail: a weathered man (Meshy, rigged and retargeted to the humanoid profile, so he
## plays her idle clips), his cart, crates and a hanging lantern. He stays put, breathes, shifts, turns towards her
## when she is near and gestures now and then. E opens the dialogue + shop. His lantern makes the camp a safe zone.

const SAFE_RADIUS := 6.0
const TALK_REACH := 2.6

var game: Node
var world: Node3D
var player: CharacterBody3D
var man: Node3D
var anim: AnimationPlayer
var _glow: Sprite3D
var _pool: MeshInstance3D
var _core: StandardMaterial3D
var _gesture_t := randf_range(6.0, 12.0)
var _t := 0.0

static var _gtex: Texture2D

func _ready() -> void:
	_build_camp()
	_build_man()

func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 1.0
	return m

## A baked Meshy prop scaled so its extent along `axis` is `size_to`, standing on the ground at `at`.
func _prop(mesh_path: String, tex_path: String, at: Vector3, yaw: float, size_to: float, axis: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(mesh_path)
	var m := StandardMaterial3D.new(); m.albedo_texture = load(tex_path); m.roughness = 0.95
	mi.material_override = m
	var aabb: AABB = mi.mesh.get_aabb()
	var k := size_to / aabb.size[axis]
	mi.scale = Vector3.ONE * k
	mi.position = at - Vector3(0, aabb.position.y * k, 0)
	mi.rotation.y = yaw
	add_child(mi)
	return mi

func _build_camp() -> void:
	_prop("res://assets/props/cart_mesh.res", "res://assets/props/cart_albedo.png", Vector3(0.2, 0, -1.9), 0.25, 2.3, 0)
	var crate := _mat(Color(0.36, 0.26, 0.16))
	for c in [[Vector3(1.6, 0.0, -0.6), 0.5, 0.2], [Vector3(1.65, 0.5, -0.55), 0.42, 0.5], [Vector3(-1.5, 0.0, -0.4), 0.44, -0.3]]:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3.ONE * float(c[1])
		b.mesh = bm; b.material_override = crate
		b.position = Vector3(c[0].x, c[0].y + float(c[1]) * 0.5, c[0].z); b.rotation.y = c[2]
		add_child(b)
	var sack := MeshInstance3D.new(); var sk := SphereMesh.new(); sk.radius = 0.28; sk.height = 0.5; sk.radial_segments = 8; sk.rings = 4
	sack.mesh = sk; sack.material_override = _mat(Color(0.45, 0.38, 0.26)); sack.position = Vector3(-1.05, 0.22, -0.75)
	add_child(sack)
	# lantern on a pole
	var wood := _mat(Color(0.18, 0.13, 0.09))
	var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.07; cm.height = 2.3; cm.radial_segments = 6
	pole.mesh = cm; pole.material_override = wood; pole.position = Vector3(-1.2, 1.15, -1.1)
	add_child(pole)
	var arm := MeshInstance3D.new(); var am := BoxMesh.new(); am.size = Vector3(0.6, 0.06, 0.06)
	arm.mesh = am; arm.material_override = wood; arm.position = Vector3(-0.95, 2.2, -1.1)
	add_child(arm)
	var lm: Node3D = (load("res://scenes/props/lantern_model.tscn") as PackedScene).instantiate()
	lm.position = Vector3(-0.72, 2.2 - 0.6, -1.1)
	(lm.get_node("model/Mesh_0") as MeshInstance3D).material_override = load("res://materials/iron.tres")
	add_child(lm)
	_core = StandardMaterial3D.new(); _core.albedo_color = Color(0.2, 0.16, 0.1)
	_core.emission_enabled = true; _core.emission = Color(1.0, 0.62, 0.25); _core.emission_energy_multiplier = 2.5
	var core := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.18; sm.radial_segments = 8; sm.rings = 4
	core.mesh = sm; core.material_override = _core; core.position = Vector3(-0.72, 2.2 - 0.36, -1.1)
	add_child(core)
	_glow = Sprite3D.new()
	_glow.texture = _glow_tex()
	_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.pixel_size = 0.03
	_glow.modulate = Color(1.0, 0.7, 0.35, 0.6)
	_glow.shaded = false
	_glow.transparent = true
	_glow.position = core.position
	add_child(_glow)
	# warm pool of light on the ground at night (additive, no real light)
	_pool = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9, 9)
	_pool.mesh = pm; _pool.position = Vector3(-0.4, 0.08, -0.6)
	var pmat := StandardMaterial3D.new(); pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_texture = _glow.texture; pmat.albedo_color = Color(1.0, 0.6, 0.3, 0.35)
	_pool.material_override = pmat
	add_child(_pool)
	for gi in find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0
	for s in [[Vector3(0.2, 0.7, -1.9), Vector3(2.3, 1.4, 1.4)], [Vector3(1.65, 0.5, -0.6), Vector3(0.6, 1.0, 0.6)], [Vector3(-1.5, 0.22, -0.4), Vector3(0.5, 0.44, 0.5)]]:
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = s[1]
		cs.shape = bx; cs.position = s[0]
		body.add_child(cs)
	add_child(body)
	# tell the shared obstacle field about the camp, so monsters steer and path around the cart and crates
	for s in [[Vector3(0.2, 0.7, -1.9), Vector3(2.3, 1.4, 1.4)], [Vector3(1.65, 0.5, -0.6), Vector3(0.6, 1.0, 0.6)], [Vector3(-1.5, 0.22, -0.4), Vector3(0.5, 0.44, 0.5)]]:
		var w: Vector3 = global_transform * (s[0] as Vector3)
		var sz: Vector3 = s[1]
		world.obstacles.add_cylinder(w.x, w.z, global_position.y, maxf(sz.x, sz.z) * 0.45, sz.y, Layers.WORLD)

static func _glow_tex() -> Texture2D:
	if _gtex: return _gtex
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5); t.width = 64; t.height = 64
	_gtex = t
	return t

func _build_man() -> void:
	var path := "res://assets/trader/trader.scn"
	if ResourceLoader.exists(path):
		man = (load(path) as PackedScene).instantiate()
		add_child(man)
		for mi in man.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/trader/trader_albedo.png")
			m.roughness = 0.95
			(mi as MeshInstance3D).material_override = m
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skel: Skeleton3D = man.find_child("GeneralSkeleton", true, false)
		anim = AnimationPlayer.new()
		add_child(anim)
		anim.root_node = anim.get_path_to(man)
		anim.add_animation_library("", AnimUtil.build_library(anim, skel, ["idle", "interact"], ["interact"]))
		anim.play("idle", 0.0, 0.8)
		anim.animation_finished.connect(func(_n): anim.play("idle", 0.4, 0.8))
	else:   # placeholder figure if the model is missing
		man = Node3D.new(); add_child(man)
		var body := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.8
		body.mesh = cap; body.position.y = 0.9; body.material_override = _mat(Color(0.35, 0.27, 0.18))
		man.add_child(body)
	var b := StaticBody3D.new(); b.collision_layer = Layers.WORLD; b.collision_mask = 0
	var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.35; cy.height = 1.8
	cs.shape = cy; cs.position.y = 0.9; b.add_child(cs); add_child(b)

## Where she stands to talk: in front of him.
func talk_point() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)

func near(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < TALK_REACH

## His lantern keeps the camp safe once it is lit, i.e. from twilight until dawn.
func is_safe(p: Vector3) -> bool:
	if not game.day_night.is_dark(): return false
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < SAFE_RADIUS

func gesture() -> void:
	if anim and anim.has_animation("interact"): anim.play("interact", 0.3, 0.9)

func _process(delta: float) -> void:
	_t += delta
	var flick := 0.88 + 0.12 * sin(_t * 9.0) * sin(_t * 5.3 + 0.7)
	var dark: bool = game.day_night.is_dark()
	_core.emission_energy_multiplier = (2.6 if dark else 1.2) * flick
	_glow.modulate.a = (0.6 if dark else 0.2) * flick
	_pool.visible = dark
	# turn towards her when she comes close; otherwise drift back to looking down the trail
	var to := player.global_position - global_position
	var d := Vector2(to.x, to.z).length()
	var want := 0.0
	if d < 8.0: want = wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	man.rotation.y = lerp_angle(man.rotation.y, clampf(want, -1.3, 1.3), clampf(delta * 1.5, 0.0, 1.0))
	_gesture_t -= delta
	if _gesture_t <= 0.0:
		_gesture_t = randf_range(9.0, 16.0)
		if d < 14.0: gesture()
