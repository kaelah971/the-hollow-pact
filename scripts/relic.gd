extends Node3D
## The relic: a faceted crystal in a slowly turning iron ring, pulsing with a cold light. Procedural (no textures).
## On its pedestal it floats and bobs; carried, it rides on her back and glows faintly.

var carried := false
var float_y := 1.35     # the height it hovers at (set per site: the pedestal, the pond, the den slab)
var crystal_mat: StandardMaterial3D
var glow: Sprite3D
var ring: MeshInstance3D
var crystal: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	crystal = MeshInstance3D.new()
	var gem := SphereMesh.new(); gem.radius = 0.5; gem.height = 1.0; gem.radial_segments = 6; gem.rings = 3
	crystal.mesh = gem
	crystal.scale = Vector3(0.09, 0.22, 0.09)
	crystal_mat = StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.55, 0.8, 0.95)
	crystal_mat.metallic = 0.3; crystal_mat.roughness = 0.15
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.55, 0.85, 1.0)
	crystal_mat.emission_energy_multiplier = 3.0
	crystal.material_override = crystal_mat
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crystal)
	ring = MeshInstance3D.new()
	var tor := TorusMesh.new(); tor.inner_radius = 0.13; tor.outer_radius = 0.155; tor.rings = 24; tor.ring_segments = 8
	ring.mesh = tor
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.12, 0.1, 0.08); iron.metallic = 0.7; iron.roughness = 0.4
	ring.material_override = iron
	ring.rotation.x = PI * 0.5
	add_child(ring)
	var ring2 := MeshInstance3D.new(); ring2.mesh = tor; ring2.material_override = iron
	ring2.rotation.z = PI * 0.5
	ring.add_child(ring2)
	glow = Sprite3D.new()
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.9)); g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
	glow.texture = gt
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.shaded = false; glow.transparent = true
	glow.pixel_size = 0.014
	glow.modulate = Color(0.55, 0.85, 1.0, 0.6)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)

func set_carried(on: bool) -> void:
	carried = on
	scale = Vector3.ONE * (0.4 if on else 1.0)

func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	if carried:
		crystal_mat.emission_energy_multiplier = 0.6 + 0.35 * pulse   # faint on her back
		glow.modulate.a = 0.1 + 0.07 * pulse
		ring.rotation.y += delta * 0.4
		return
	crystal_mat.emission_energy_multiplier = 2.5 + 1.8 * pulse
	glow.modulate.a = 0.45 + 0.3 * pulse
	ring.rotation.y += delta * 0.6
	crystal.rotation.y -= delta * 0.3
	position.y = float_y + sin(_t * 1.3) * 0.05
