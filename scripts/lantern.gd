extends Node3D
## Trail lantern: a post with the hanging lantern model, a warm light that comes on at twilight.
## While lit it is a safe zone (SAFE_RADIUS) the stalker cannot enter. Touching any lantern sets the respawn point.

const SAFE_RADIUS := 6.0
const LIGHT_ENERGY := 2.2

var index := 0
var lit := false
var light: OmniLight3D
var glow: Sprite3D
var glass_mat: StandardMaterial3D
var pool: MeshInstance3D
var _level := 0.0  # 0..1 animated brightness
var _flicker_t := randf() * 10.0

static var _glow_tex: Texture2D

func _ready() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.16, 0.12, 0.09); post_mat.roughness = 1.0
	var post := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.07; cm.bottom_radius = 0.1; cm.height = 2.6; cm.radial_segments = 8
	post.mesh = cm; post.position.y = 1.3; post.material_override = post_mat
	add_child(post)
	var arm := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.75, 0.08, 0.08)
	arm.mesh = bm; arm.position = Vector3(0.33, 2.5, 0); arm.material_override = post_mat
	add_child(arm)
	var model: Node3D = (load("res://scenes/props/lantern_model.tscn") as PackedScene).instantiate()
	model.position = Vector3(0.62, 2.5 - 0.6, 0)
	(model.get_node("model/Mesh_0") as MeshInstance3D).material_override = load("res://materials/iron.tres")
	add_child(model)
	# glowing core inside the cage
	glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.2, 0.16, 0.1)
	glass_mat.emission_enabled = true; glass_mat.emission = Color(1.0, 0.62, 0.25); glass_mat.emission_energy_multiplier = 0.0
	var core := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.2
	sm.radial_segments = 8; sm.rings = 4
	core.mesh = sm; core.material_override = glass_mat; core.position = Vector3(0.62, 2.5 - 0.36, 0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	glow = Sprite3D.new()
	glow.texture = _get_glow_tex(); glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = 0.012; glow.modulate = Color(1.0, 0.65, 0.3, 0.0)
	glow.position = core.position
	glow.shaded = false; glow.transparent = true; glow.no_depth_test = false
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	# warm pool on the ground: additive, unshaded, costs no light pass (only the nearest lantern gets a real light)
	pool = MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(SAFE_RADIUS * 2.4, SAFE_RADIUS * 2.4); qm.orientation = PlaneMesh.FACE_Y
	pool.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = _get_glow_tex()
	pm.albedo_color = Color(1.0, 0.55, 0.22, 0.0)
	pm.disable_fog = true
	pool.material_override = pm
	pool.position = Vector3(0.62, 0.3, 0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.38)
	light.omni_range = SAFE_RADIUS + 3.0
	light.omni_attenuation = 1.2
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.light_cull_mask = 0xFFFFF & ~4  # not the tree layer: a tree chunk is one huge MultiMesh per light pass
	light.position = core.position
	light.visible = false
	add_child(light)

static func _get_glow_tex() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.85)); g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64; gt.height = 64
		_glow_tex = gt
	return _glow_tex

func set_lit(on: bool) -> void:
	lit = on

## The lantern manager decides which few lanterns get a real light (nearest lit ones).
func set_real_light(on: bool) -> void:
	light.visible = on and _level > 0.01

func is_safe(p: Vector3) -> bool:
	return lit and Vector2(p.x - global_position.x, p.z - global_position.z).length() < SAFE_RADIUS

func _process(delta: float) -> void:
	_level = move_toward(_level, 1.0 if lit else 0.0, delta * 0.6)
	_flicker_t += delta
	var flick := 0.92 + 0.08 * sin(_flicker_t * 13.0) * sin(_flicker_t * 7.3 + 1.0)
	light.light_energy = LIGHT_ENERGY * _level * flick
	glass_mat.emission_energy_multiplier = 4.0 * _level * flick
	glow.modulate.a = 0.75 * _level * flick
	(pool.material_override as StandardMaterial3D).albedo_color.a = 0.42 * _level * flick
	pool.visible = _level > 0.01
	if _level <= 0.01: light.visible = false
