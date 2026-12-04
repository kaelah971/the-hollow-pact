extends Node3D
## The swamp at the western edge of the forest: a shallow bowl of standing water (one disc, one cheap shader),
## reeds in the shallows, dead half-sunken trees, ground mist and croaking frogs. Wading in the water slows her and
## splashes at her feet. The open pond in the middle is where the fishing rod works (fishing.gd).
## Everything here is one or two draw calls: one water disc, one reed MultiMesh, a handful of tree instances and
## six mist quads.

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node

const REEDS := 700
const DEAD_TREES := 12
const MIST := 6
const SPLASH_CD := 0.28

var _mat: ShaderMaterial
var _mist: Array = []
var _splash: CPUParticles3D
var _splash_t := 0.0
var _frogs: AudioStreamPlayer3D
var _frog_t := 3.0
var _t := 0.0

const WATER_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 shallow_col : source_color = vec4(0.16, 0.19, 0.13, 1.0);
uniform vec4 deep_col : source_color = vec4(0.07, 0.09, 0.07, 1.0);
uniform float dim = 1.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wpos.x * 0.35 + TIME * 0.8) * sin(wpos.z * 0.42 - TIME * 0.6);
	VERTEX.y += w * 0.02;
}
void fragment() {
	vec2 uv = wpos.xz;
	float n1 = sin(uv.x * 1.7 + TIME * 0.55) * sin(uv.y * 2.1 - TIME * 0.42);
	float n2 = sin(uv.x * 5.3 - TIME * 1.1) * sin(uv.y * 6.1 + TIME * 0.9);
	float n = 0.5 + 0.5 * (n1 * 0.65 + n2 * 0.35);
	vec3 c = mix(deep_col.rgb, shallow_col.rgb, n * 0.7);
	c *= 0.9 + 0.1 * n2;
	c *= dim;
	ALBEDO = c;
	ROUGHNESS = 0.22;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	// a faint pale glint on the ripples so the surface reads as water, not paint
	float glint = smoothstep(0.86, 1.0, n2) * 0.09;
	ALBEDO += vec3(glint);
}"

func _ready() -> void:
	_build_water()
	_build_reeds()
	_build_lilies()
	_build_dead_trees()
	_build_mist()
	_build_splash()
	_frogs = AudioStreamPlayer3D.new()
	_frogs.stream = _croak()
	_frogs.max_distance = 55.0
	_frogs.unit_size = 8.0
	_frogs.position = world.ground_point(world.pond_center()) + Vector3(0, 1.2, 0)
	add_child(_frogs)
	print("[swamp] water at y=%.2f (floor %.2f), %d reeds" % [world.water_y, world.swamp_floor, REEDS])

## One disc of standing water, sunk a little into the bowl so its rim is buried in the mud.
func _build_water() -> void:
	var c: Vector2 = world.swamp_center()
	var r: float = world.SWAMP_R + 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 56
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(cos(a0) * r, 0, sin(a0) * r))
		st.add_vertex(Vector3(0, 0, 0))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(cos(a1) * r, 0, sin(a1) * r))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "Water"
	_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = WATER_SHADER
	_mat.shader = sh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(c.x, world.water_y, c.y)

## Reeds in the shallows: one MultiMesh, one draw call.
func _build_reeds() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5501
	var c: Vector2 = world.swamp_center()
	var r: float = world.SWAMP_R * 0.98
	var xf: Array = []
	var tries := 0
	while xf.size() < REEDS and tries < 9000:
		tries += 1
		var a := rng.randf() * TAU
		var d: float = sqrt(rng.randf()) * r
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * d
		if p.distance_to(c) < world.pond_radius() + 1.5: continue
		var gp: Vector3 = world.ground_point(p)
		var depth: float = world.water_y - gp.y
		if depth < 0.04 or depth > 0.42: continue
		var h: float = rng.randf_range(0.9, 1.7)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.16))
		xf.append(Transform3D(b.scaled(Vector3(1, h, 1)), gp + Vector3(0, h * 0.45, 0)))
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012; cyl.bottom_radius = 0.03; cyl.height = 0.9; cyl.radial_segments = 3; cyl.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.24, 0.12); m.roughness = 1.0
	cyl.material = m
	mm.mesh = cyl
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Reeds"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

## Lily pads floating on the still water: one MultiMesh of flat discs.
func _build_lilies() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5504
	var c: Vector2 = world.swamp_center()
	var xf: Array = []
	var tries := 0
	while xf.size() < 150 and tries < 3000:
		tries += 1
		var a := rng.randf() * TAU
		var d: float = sqrt(rng.randf()) * world.SWAMP_R * 0.95
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * d
		if world.water_y - world.height(p.x, p.y) < 0.08: continue
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.6)), Vector3(p.x, world.water_y + 0.012, p.y)))
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disc := CylinderMesh.new()
	disc.top_radius = 0.26; disc.bottom_radius = 0.26; disc.height = 0.012; disc.radial_segments = 7; disc.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.22, 0.1); m.roughness = 0.8
	disc.material = m
	mm.mesh = disc
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lilies"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

## Dead trees standing in the water, some leaning over.
func _build_dead_trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5502
	var c: Vector2 = world.swamp_center()
	var scene: PackedScene = load("res://scenes/props/tree_dead.tscn")
	var made := 0
	var tries := 0
	while made < DEAD_TREES and tries < 400:
		tries += 1
		var a := rng.randf() * TAU
		var d := rng.randf_range(world.pond_radius() + 3.0, world.SWAMP_R * 0.95)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * d
		var gp: Vector3 = world.ground_point(p)
		if world.water_y - gp.y > 0.45: continue
		var n: Node3D = scene.instantiate()
		var mi: MeshInstance3D = n.get_node("model/Mesh_0")
		mi.material_override = load("res://materials/deadwood.tres")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.global_position = gp - Vector3(0, 0.25, 0)
		n.rotation.y = rng.randf() * TAU
		n.rotation.z = rng.randf_range(-0.22, 0.22)
		n.scale = Vector3.ONE * rng.randf_range(0.7, 1.15)
		made += 1

## Six slow sheets of ground mist, drifting over the water.
func _build_mist() -> void:
	var tex: Texture2D = preload("res://scripts/lantern.gd")._get_glow_tex()
	var c: Vector2 = world.swamp_center()
	var rng := RandomNumberGenerator.new(); rng.seed = 5503
	for i in MIST:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(rng.randf_range(14.0, 26.0), rng.randf_range(9.0, 16.0))
		qm.orientation = PlaneMesh.FACE_Y
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(0.62, 0.7, 0.66, 0.12)
		m.disable_fog = false
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := rng.randf() * TAU
		mi.global_position = Vector3(c.x + cos(a) * rng.randf_range(0, 22), world.water_y + rng.randf_range(0.5, 1.4), c.y + sin(a) * rng.randf_range(0, 22))
		_mist.append({"node": mi, "base": mi.global_position, "phase": rng.randf() * TAU, "speed": rng.randf_range(0.06, 0.16), "amp": rng.randf_range(1.5, 3.4)})

## A little spray at her feet while she wades.
func _build_splash() -> void:
	var p := CPUParticles3D.new()
	p.amount = 14; p.lifetime = 0.55; p.one_shot = true; p.emitting = false
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.7, 0.78, 0.72, 0.5)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 55.0
	p.initial_velocity_min = 0.5; p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.1
	add_child(p)
	_splash = p

func _process(delta: float) -> void:
	_t += delta
	var dark: bool = game.day_night.is_dark()
	_mat.set_shader_parameter("dim", 0.45 if dark else 1.0)
	# mist drifts and rises a little
	for m in _mist:
		var n: Node3D = m["node"]
		var b: Vector3 = m["base"]
		n.global_position = b + Vector3(sin(_t * m["speed"] + m["phase"]) * m["amp"], sin(_t * m["speed"] * 0.7 + m["phase"]) * 0.25, cos(_t * m["speed"] * 0.8 + m["phase"]) * m["amp"])
	# wading: slower, and a splash every step
	var depth: float = world.water_depth(player.global_position)
	player.wade_mult = 0.62 if depth > 0.12 else 1.0
	_splash_t -= delta
	if depth > 0.12 and Vector2(player.velocity.x, player.velocity.z).length() > 0.9 and _splash_t <= 0.0 and player.is_on_floor():
		_splash_t = SPLASH_CD
		_splash.global_position = Vector3(player.global_position.x, world.water_y + 0.03, player.global_position.z)
		_splash.restart()
		_splash.emitting = true
	# frogs, when she is near the water
	_frog_t -= delta
	if _frog_t <= 0.0:
		_frog_t = randf_range(4.0, 10.0)
		if player.global_position.distance_to(world.ground_point(world.pond_center())) < 55.0:
			_frogs.pitch_scale = randf_range(0.85, 1.25)
			_frogs.volume_db = -6.0 - randf() * 6.0
			_frogs.play()

## Two wet chirps: a croak (no audio files).
static func _croak() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.42)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var env := 0.0
		for c in [[0.0, 0.055], [0.13, 0.05], [0.26, 0.06]]:   # three short pulses
			var dt: float = t - c[0]
			if dt >= 0.0 and dt < c[1]: env = maxf(env, sin(PI * dt / c[1]))
		var f := 620.0 + 240.0 * sin(t * 60.0)
		ph += f / rate
		var s := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.6 + rng.randf_range(-0.2, 0.2)
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w
