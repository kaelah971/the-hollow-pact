extends Node3D
## A campfire she builds from 3 firewood: a ring of stones and crossed logs (one mesh). E lights it: sparks, then the
## flames grow; warm flickering glow (additive ground pool + glow sprite; only the nearest burning fire gets a real,
## shadowless light that skips the tree layer), rising smoke. It burns its fuel down and needs more wood; while it
## burns it is a safe zone like a lantern. Raw meat cooks on a spit over it with rising steam.

signal cooked

const SAFE_RADIUS := 6.0
const FUEL_PER_WOOD := 90.0      # seconds of burning per piece of wood
const MAX_FUEL := 420.0
const COOK_TIME := 7.0
const LIGHT_TIME := 2.2           # kneeling + sparks before the flames catch
const LIGHT_ENERGY := 1.6

var fuel := 0.0
var lit := false
var level := 0.0                  # 0..1 visible flame size
var cooking := 0.0                # seconds left (0 = not cooking)
var cooked_ready := false
var cooking_id := "raw_meat"      # what is on the spit
var cooked_id := "cooked_meat"    # what it becomes
var real_light := false

var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _steam: CPUParticles3D
var _embers_mat: StandardMaterial3D
var _pool: MeshInstance3D
var _glow: Sprite3D
var _light: OmniLight3D
var _spit: Node3D
var _meat_mat: StandardMaterial3D
var _t := randf() * 10.0

static var _base_mesh: ArrayMesh
static var _stone_mat: StandardMaterial3D
static var _wood_mat: StandardMaterial3D

func _ready() -> void:
	var base := MeshInstance3D.new()
	base.mesh = _get_base_mesh()
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	# glowing embers in the middle
	_embers_mat = StandardMaterial3D.new()
	_embers_mat.albedo_color = Color(0.12, 0.06, 0.03)
	_embers_mat.emission_enabled = true; _embers_mat.emission = Color(1.0, 0.35, 0.08); _embers_mat.emission_energy_multiplier = 0.0
	var em := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.28; cm.bottom_radius = 0.34; cm.height = 0.06; cm.radial_segments = 10
	em.mesh = cm; em.material_override = _embers_mat; em.position.y = 0.04
	add_child(em)
	_flames = _particles(28, 0.75, Color(1.0, 0.55, 0.15), Color(1.0, 0.25, 0.02, 0.0), 0.32, true)
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; _flames.emission_sphere_radius = 0.16
	_flames.direction = Vector3.UP; _flames.spread = 12.0
	_flames.initial_velocity_min = 0.5; _flames.initial_velocity_max = 1.1
	_flames.gravity = Vector3(0, 0.8, 0)
	_flames.position.y = 0.15
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.8)); sc.add_point(Vector2(0.35, 1.0)); sc.add_point(Vector2(1, 0.1))
	_flames.scale_amount_curve = sc
	_smoke = _particles(14, 3.2, Color(0.35, 0.33, 0.32, 0.35), Color(0.3, 0.3, 0.3, 0.0), 0.6, false)
	_smoke.direction = Vector3.UP; _smoke.spread = 8.0
	_smoke.initial_velocity_min = 0.5; _smoke.initial_velocity_max = 0.9
	_smoke.gravity = Vector3(0.15, 0.25, 0.05)
	_smoke.position.y = 0.9
	var ssc := Curve.new(); ssc.add_point(Vector2(0, 0.4)); ssc.add_point(Vector2(1, 2.2))
	_smoke.scale_amount_curve = ssc
	_steam = _particles(12, 1.6, Color(0.95, 0.95, 0.95, 0.4), Color(1, 1, 1, 0.0), 0.22, false)
	_steam.direction = Vector3.UP; _steam.spread = 15.0
	_steam.initial_velocity_min = 0.35; _steam.initial_velocity_max = 0.6
	_steam.gravity = Vector3(0, 0.3, 0)
	_steam.position.y = 0.95
	_steam.emitting = false
	for p in [_flames, _smoke]: p.emitting = false
	# glow
	_pool = MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(SAFE_RADIUS * 2.2, SAFE_RADIUS * 2.2); qm.orientation = PlaneMesh.FACE_Y
	_pool.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	pm.albedo_color = Color(1.0, 0.5, 0.18, 0.0)
	pm.disable_fog = true
	_pool.material_override = pm
	_pool.position.y = 0.25
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	_glow = Sprite3D.new()
	_glow.texture = pm.albedo_texture; _glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.pixel_size = 0.03; _glow.modulate = Color(1.0, 0.55, 0.2, 0.0)
	_glow.shaded = false; _glow.transparent = true
	_glow.position.y = 0.55
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.32)
	_light.omni_range = SAFE_RADIUS + 2.0
	_light.omni_attenuation = 1.3
	_light.shadow_enabled = false
	_light.light_cull_mask = 0xFFFFF & ~4    # skip the tree layer (one MultiMesh per light pass)
	_light.position.y = 0.8
	_light.visible = false
	add_child(_light)
	# spit with a piece of meat (shown while cooking or when cooked meat waits)
	_spit = Node3D.new(); _spit.position.y = 0.72; _spit.visible = false
	add_child(_spit)
	var stick_mat := _wood()
	for sx in [-0.55, 0.55]:
		var post := MeshInstance3D.new(); var pc := CylinderMesh.new()
		pc.top_radius = 0.02; pc.bottom_radius = 0.025; pc.height = 0.8; pc.radial_segments = 5
		post.mesh = pc; post.material_override = stick_mat; post.position = Vector3(sx, -0.33, 0)
		_spit.add_child(post)
	var bar := MeshInstance3D.new(); var bc := CylinderMesh.new()
	bc.top_radius = 0.015; bc.bottom_radius = 0.015; bc.height = 1.2; bc.radial_segments = 5
	bar.mesh = bc; bar.material_override = stick_mat; bar.rotation.z = PI * 0.5; bar.position.y = 0.05
	_spit.add_child(bar)
	_meat_mat = StandardMaterial3D.new(); _meat_mat.albedo_color = Color(0.72, 0.2, 0.2); _meat_mat.roughness = 0.7
	var meat := MeshInstance3D.new(); var mm := SphereMesh.new()
	mm.radius = 0.11; mm.height = 0.17; mm.radial_segments = 8; mm.rings = 5
	meat.mesh = mm; meat.material_override = _meat_mat; meat.scale = Vector3(1.6, 1.0, 1.0); meat.position.y = 0.04
	_spit.add_child(meat)

func _particles(amount: int, life: float, c0: Color, c1: Color, size: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount; p.lifetime = life
	var qm := QuadMesh.new(); qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	qm.material = m
	p.mesh = qm
	var g := Gradient.new(); g.set_color(0, c0); g.set_color(1, c1)
	p.color_ramp = g
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

static func _wood() -> StandardMaterial3D:
	if _wood_mat == null:
		_wood_mat = StandardMaterial3D.new(); _wood_mat.albedo_color = Color(0.33, 0.22, 0.13); _wood_mat.roughness = 1.0
	return _wood_mat

## Stones in a ring + four crossed logs, merged into one two-surface mesh.
static func _get_base_mesh() -> ArrayMesh:
	if _base_mesh: return _base_mesh
	_stone_mat = StandardMaterial3D.new(); _stone_mat.albedo_color = Color(0.38, 0.37, 0.35); _stone_mat.roughness = 1.0
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sphere := SphereMesh.new(); sphere.radial_segments = 7; sphere.rings = 4; sphere.radius = 0.5; sphere.height = 1.0
	var sarr := sphere.get_mesh_arrays()
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.2
		var xf := Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, 0)).scaled(Vector3(0.26, 0.15, 0.2) * rng.randf_range(0.85, 1.2)),
			Vector3(cos(a) * 0.55, 0.05, sin(a) * 0.55))
		st.append_from(_mesh_from(sarr), 0, xf)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _stone_mat)
	var lt := SurfaceTool.new()
	lt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.06; cyl.bottom_radius = 0.07; cyl.height = 0.8; cyl.radial_segments = 6
	var carr := cyl.get_mesh_arrays()
	for i in 4:
		var a := PI * 0.5 * i + 0.3
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 1.05)
		lt.append_from(_mesh_from(carr), 0, Transform3D(b, Vector3(cos(a) * 0.12, 0.2, sin(a) * 0.12)))
	lt.generate_normals()
	lt.commit(mesh)
	mesh.surface_set_material(1, _wood())
	_base_mesh = mesh
	return mesh

static func _mesh_from(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func add_wood(n: int) -> void:
	fuel = minf(fuel + n * FUEL_PER_WOOD, MAX_FUEL)

func is_burning() -> bool:
	return lit and fuel > 0.0

func is_safe(p: Vector3) -> bool:
	return is_burning() and Vector2(p.x - global_position.x, p.z - global_position.z).length() < SAFE_RADIUS

## Sparks first, then the flames catch and grow.
func ignite() -> void:
	var sp := _particles(30, 0.7, Color(1.0, 0.85, 0.4), Color(1.0, 0.3, 0.0, 0.0), 0.05, true)
	sp.one_shot = true; sp.explosiveness = 0.85
	sp.direction = Vector3.UP; sp.spread = 60.0
	sp.initial_velocity_min = 1.0; sp.initial_velocity_max = 2.4
	sp.gravity = Vector3(0, -3.0, 0)
	sp.position.y = 0.15
	sp.emitting = true
	get_tree().create_timer(1.5).timeout.connect(sp.queue_free)
	lit = true
	level = 0.05

func start_cooking(from_id := "raw_meat") -> void:
	cooking_id = from_id
	cooked_id = Items.COOKS.get(from_id, "cooked_meat")
	cooking = COOK_TIME
	cooked_ready = false
	_meat_mat.albedo_color = Color(0.72, 0.2, 0.2)
	_spit.visible = true
	_steam.emitting = true

func take_cooked() -> void:
	cooked_ready = false
	_spit.visible = false

func set_real_light(on: bool) -> void:
	real_light = on

func _process(delta: float) -> void:
	_t += delta
	if lit:
		fuel = maxf(fuel - delta, 0.0)
		if fuel <= 0.0: lit = false
	var target := 0.0
	if lit: target = clampf(0.35 + fuel / 180.0, 0.35, 1.0)   # burns down as the fuel runs out
	level = move_toward(level, target, delta * (0.45 if target > level else 0.25))
	var flick := 0.88 + 0.12 * sin(_t * 11.0) * sin(_t * 6.7 + 1.3)
	var on := level > 0.02
	_flames.emitting = on
	_smoke.emitting = on
	_flames.scale_amount_min = 0.6 * level; _flames.scale_amount_max = 1.3 * level
	_flames.initial_velocity_max = 0.6 + 0.8 * level
	_embers_mat.emission_energy_multiplier = (1.2 + 2.5 * level) * flick if on else (0.3 if fuel > 0.0 and level > 0.0 else 0.0)
	(_pool.material_override as StandardMaterial3D).albedo_color.a = 0.5 * level * flick
	_pool.visible = on
	_glow.modulate.a = 0.55 * level * flick
	_glow.visible = on
	_light.visible = real_light and on
	_light.light_energy = LIGHT_ENERGY * level * flick
	if cooking > 0.0:
		_spit.rotation.x += delta * 1.2
		var k := 1.0 - cooking / COOK_TIME
		_meat_mat.albedo_color = Color(0.72, 0.2, 0.2).lerp(Color(0.42, 0.22, 0.1), k)
		if is_burning():
			cooking -= delta
			if cooking <= 0.0:
				cooking = 0.0
				cooked_ready = true
				_steam.emitting = false
				cooked.emit()
	elif not cooked_ready:
		_steam.emitting = false
