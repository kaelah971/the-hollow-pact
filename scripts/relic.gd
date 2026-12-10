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

## Buried relics: nothing hangs in the air. A relic in the ground shows only a scuff of turned earth and a
## faint cold light coming up through it, and it takes several blows of digging to bring it out.
const DIG_PRESSES := 3
var buried := false
var digs := 0
var mound: MeshInstance3D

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

## Put it in the ground: the crystal and its rings go under, and only a heap of turned earth and a thread of
## light show where it is.
func bury(at: Vector3) -> void:
	buried = true
	digs = 0
	global_position = Vector3(at.x, at.y + 0.06, at.z)
	float_y = 0.06
	crystal.visible = false
	ring.visible = false
	mound = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.62; sphere.height = 0.44; sphere.radial_segments = 9; sphere.rings = 4
	mound.mesh = sphere
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.20, 0.155, 0.105)
	soil.roughness = 1.0
	mound.material_override = soil
	mound.scale = Vector3(1.0, 0.55, 1.0)
	mound.position = Vector3(0, 0.02, 0)
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mound)
	# a few clods thrown out around the hole
	for i in 5:
		var clod := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := randf_range(0.07, 0.15)
		bm.size = Vector3(s, s * 0.7, s)
		clod.mesh = bm
		clod.material_override = soil
		var a := randf() * TAU
		clod.position = Vector3(cos(a) * randf_range(0.5, 0.95), 0.03, sin(a) * randf_range(0.5, 0.95))
		clod.rotation.y = randf() * TAU
		clod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(clod)

## One blow of digging. Returns true when the relic is out of the ground.
func dig_once() -> bool:
	if not buried: return true
	digs += 1
	if mound:
		mound.scale = mound.scale * 0.80
		mound.position.y -= 0.02
	if digs >= DIG_PRESSES:
		_reveal()
		return true
	return false

func _reveal() -> void:
	buried = false
	crystal.visible = true
	ring.visible = true
	if mound: mound.visible = false
	float_y = 0.55          # sits in the hollow it came out of, glowing up out of the earth
	position.y = float_y

func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	if buried:
		# a faint thread of cold light through the soil: the only clue that anything is down there
		crystal_mat.emission_energy_multiplier = 0.5
		glow.modulate.a = 0.10 + 0.05 * pulse
		return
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
