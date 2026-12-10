extends Node3D
## The river and its marsh, as in the reference: still olive water with a low sun glittering on it, dense tall reeds
## and cattails along the banks that lean away as she walks through them (first or third person), pale sedge heads,
## lily pads, thin dead trees standing in the water, mist and frogs.
##
## The reeds are one MultiMesh and one shader: every blade reads her position from a shared uniform and bends away
## from her, so the marsh opens around her whichever camera she is using. Two meshes per kind (near / far) keep the
## draw count at a handful.

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node

const GRID := 2.0                 # water mesh cell
const REEDS := 4800               # blade clumps (twelve blades each)
const CATTAILS := 700
const SEDGES := 220
const LILIES := 260
const DEAD_TREES := 22
const MIST := 14
const SPLASH_CD := 0.26
const PUSH_RADIUS := 1.35

var _mat: ShaderMaterial           # water
var _blade_mat: ShaderMaterial     # reeds / cattails / sedges (shared: one uniform set per frame)
var _mist: Array = []
var _splash: CPUParticles3D
var _splash_t := 0.0
var _frogs: AudioStreamPlayer3D
var _frog_t := 3.0
var _t := 0.0
var _sun: DirectionalLight3D

## Water: murky olive, slow flow, a low sun glittering off it. Opaque, one material, one draw call.
const WATER_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 shallow_col : source_color = vec4(0.20, 0.20, 0.13, 1.0);
uniform vec4 deep_col : source_color = vec4(0.07, 0.08, 0.06, 1.0);
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform vec4 sun_col : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float dim = 1.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.5 + TIME * 0.7) * sin(wpos.z * 0.42 - TIME * 0.5) * 0.012;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 uv = wpos.xz;
	vec2 flow = vec2(0.0, -TIME * 0.09);              // the current runs south
	float big = vnoise(uv * 0.18 + flow);
	float fine = vnoise(uv * 0.95 - flow * 2.5 + vec2(3.1, 7.7));
	float grain = vnoise(uv * 3.4 + flow * 5.0);
	float n = clamp(big * 0.45 + fine * 0.38 + grain * 0.17, 0.0, 1.0);
	vec3 c = mix(deep_col.rgb, shallow_col.rgb, n);
	c *= 0.9 + 0.1 * fine;
	c *= dim;
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 h = normalize(view + normalize(-sun_dir));
	float spec = pow(max(dot(h, vec3(0.0, 1.0, 0.0)), 0.0), 28.0);
	float glint = smoothstep(0.62, 0.95, vnoise(uv * 2.3 + flow * 3.0)) * 0.2;
	// the low sun's path across the water
	float path_light = smoothstep(0.35, 1.0, dot(normalize(-sun_dir).xz, normalize(view.xz + vec2(1e-4)))) * 0.1;
	c += sun_col.rgb * (spec * 0.7 + glint + path_light) * dim;
	ALBEDO = c;
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}"

## Grass: vertex-coloured blades that sway in the wind and lean away from her, with a soft flattening where she steps.
const BLADE_SHADER := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 player_pos;
uniform float push_radius = 1.35;
uniform float push_strength = 0.95;
uniform float wind_strength = 0.055;
uniform vec4 tint_base : source_color = vec4(0.11, 0.14, 0.06, 1.0);
uniform vec4 tint_tip : source_color = vec4(0.46, 0.48, 0.17, 1.0);
uniform float lit = 1.0;
varying float hgt;
varying vec3 wpos_v;
void vertex() {
	hgt = UV2.x;                                   // 0 at the root, 1 at the tip
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos_v = w;
	float ph = w.x * 0.45 + w.z * 0.33;
	vec2 sway = vec2(sin(ph + TIME * 1.05), cos(ph * 0.83 + 1.7 + TIME * 0.9)) * wind_strength * hgt * hgt;
	vec2 d = w.xz - player_pos.xz;
	float dist = length(d);
	float k = clamp(1.0 - dist / push_radius, 0.0, 1.0);
	k = k * k * (3.0 - 2.0 * k);
	vec2 push = normalize(d + vec2(1e-4)) * k * push_strength * hgt;
	// rotation + scale only, so the world offset comes back to local space by projecting on the axes
	mat3 B = mat3(MODEL_MATRIX);
	vec3 s = vec3(length(B[0]), length(B[1]), length(B[2]));
	vec3 off = vec3(sway.x + push.x, -k * hgt * hgt * 0.28, sway.y + push.y);
	vec3 lo = vec3(dot(off, normalize(B[0])), dot(off, normalize(B[1])), dot(off, normalize(B[2]))) / max(s, vec3(1e-4));
	VERTEX += lo;
}
void fragment() {
	float n = 0.85 + 0.15 * sin(wpos_v.x * 3.0 + wpos_v.z * 2.0);
	vec3 c = mix(tint_base.rgb, tint_tip.rgb, hgt) * n * lit;
	// a brighter, backlit edge at the tip so the low sun catches the blades
	c += tint_tip.rgb * pow(hgt, 3.0) * 0.35 * lit;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = tint_tip.rgb * 0.25;
}"

func _ready() -> void:
	_sun = game.get_node_or_null("Sun")
	_build_water()
	_build_marsh()
	_build_lilies()
	_build_dead_trees()
	_build_mist()
	_build_splash()
	_frogs = AudioStreamPlayer3D.new()
	_frogs.stream = _croak()
	_frogs.max_distance = 65.0
	_frogs.unit_size = 9.0
	_frogs.position = world.ground_point(world.pond_center()) + Vector3(0, 1.2, 0)
	add_child(_frogs)
	print("[marsh] water y=%.2f, %d reed clumps, %d cattails" % [world.water_y, REEDS, CATTAILS])

# ---------------------------------------------------------------------------------------------- water
## The water surface follows the ground: a grid of quads where the ground is under the waterline, so the river and
## the marsh are one mesh with no gaps and the bank is exactly where the ground rises.
func _build_water() -> void:
	var pts: PackedVector2Array = world.river_points()
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var pad := 34.0
	lo -= Vector2(pad, pad)
	hi += Vector2(pad, pad)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := 0
	var nx := int((hi.x - lo.x) / GRID)
	var nz := int((hi.y - lo.y) / GRID)
	for iz in nz:
		for ix in nx:
			var a := lo + Vector2(ix * GRID, iz * GRID)
			var b := a + Vector2(GRID, 0)
			var c := a + Vector2(GRID, GRID)
			var d := a + Vector2(0, GRID)
			# keep a cell only if its middle is under water
			var mid := a + Vector2(GRID, GRID) * 0.5
			var gp: Vector3 = world.ground_point(mid)
			if gp.y > world.water_y - 0.03: continue
			quads += 1
			var y: float = world.water_y
			for v in [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y),
					Vector3(a.x, y, a.y), Vector3(c.x, y, c.y), Vector3(d.x, y, d.y)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = st.commit()
	_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = WATER_SHADER
	_mat.shader = sh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	print("[marsh] water cells: %d" % quads)

# ---------------------------------------------------------------------------------------------- reeds
## A clump of blades: three quads per blade, tapering, slightly curved, with the height in UV2.x for the shader.
static func _blade_clump(seed_v: int, blades: int, h: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a) * rng.randf_range(0.0, 0.3), 0, sin(a) * rng.randf_range(0.0, 0.3))
		var lean := rng.randf_range(0.05, 0.3)
		var dir := Vector3(cos(a + rng.randf_range(-0.6, 0.6)), 0, sin(a + rng.randf_range(-0.6, 0.6)))
		var width := rng.randf_range(0.022, 0.042)
		var height := h * rng.randf_range(0.72, 1.15)
		var segs := 3
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var p0 := off + Vector3(0, height * t0, 0) + dir * lean * t0 * t0 * height
			var p1 := off + Vector3(0, height * t1, 0) + dir * lean * t1 * t1 * height
			var w0 := width * (1.0 - t0 * 0.85)
			var w1 := width * (1.0 - t1 * 0.85)
			if s == segs - 1: w1 = 0.0
			var side := dir.cross(Vector3.UP).normalized()
			for v in [[p0 - side * w0, t0], [p0 + side * w0, t0], [p1 + side * w1, t1],
					[p0 - side * w0, t0], [p1 + side * w1, t1], [p1 - side * w1, t1]]:
				st.set_normal((v[0] as Vector3) - off + Vector3(0, 0.001, 0))
				st.set_uv(Vector2(float(v[1]), 0.0))
				st.set_uv2(Vector2(float(v[1]), 0.0))
				st.set_color(Color(1, 1, 1))
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()

## The cattail: a thin stem with the brown seed head near the top.
static func _cattail(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.5
	var stem := CylinderMesh.new()
	stem.top_radius = 0.012; stem.bottom_radius = 0.016; stem.height = h; stem.radial_segments = 4; stem.rings = 1
	var sarr := stem.get_mesh_arrays()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sarr)
	st.append_from(m, 0, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	# the head: a fat brown cylinder
	var head := CylinderMesh.new()
	head.top_radius = 0.028; head.bottom_radius = 0.03; head.height = 0.22; head.radial_segments = 6; head.rings = 1
	var harr := ArrayMesh.new(); harr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head.get_mesh_arrays())
	st.append_from(harr, 0, Transform3D(Basis(), Vector3(0, h * rng.randf_range(0.82, 0.92), 0)))
	st.generate_normals()
	var out := st.commit()
	if out.get_surface_count() > 0:
		var tip := StandardMaterial3D.new()
		tip.albedo_color = Color(0.24, 0.15, 0.09)
		out.surface_set_material(0, null)
	return out

## A sedge head: a pale feathery spray on a thin stem.
static func _sedge(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.2
	var stem := CylinderMesh.new()
	stem.top_radius = 0.008; stem.bottom_radius = 0.012; stem.height = h; stem.radial_segments = 3; stem.rings = 1
	var sm := ArrayMesh.new(); sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stem.get_mesh_arrays())
	st.append_from(sm, 0, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	# the spray: six small crossed quads fanning out at the top
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), rng.randf_range(0.15, 0.55), sin(a)).normalized()
		var side := dir.cross(Vector3.UP).normalized() * 0.05
		var base := Vector3(0, h * 0.92, 0)
		var tip := base + dir * rng.randf_range(0.1, 0.2)
		for v in [[base - side, 0.85], [base + side, 0.85], [tip, 1.0]]:
			st.set_normal((v[0] as Vector3) - base)
			st.set_uv2(Vector2(float(v[1]), 0))
			st.set_color(Color(1, 1, 1))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()

func _blade_material(base: Color, tip: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BLADE_SHADER
	m.shader = sh
	m.set_shader_parameter("tint_base", base)
	m.set_shader_parameter("tint_tip", tip)
	m.set_shader_parameter("push_radius", PUSH_RADIUS)
	return m

## Reeds, cattails and sedges over the shallows, densest along the water's edge, thinning into the open water.
func _build_marsh() -> void:
	_blade_mat = _blade_material(Color(0.10, 0.13, 0.05), Color(0.38, 0.46, 0.15))
	var rng := RandomNumberGenerator.new(); rng.seed = 7711
	var c: Vector2 = world.swamp_center()
	var pts: PackedVector2Array = world.river_points()
	var reed_xf: Array = []
	var cat_xf: Array = []
	var sed_xf: Array = []
	var tries := 0
	while reed_xf.size() < REEDS and tries < 90000:
		tries += 1
		# walk along the centreline and step sideways: reeds only ever land in or at the edge of the water
		var p: Vector2
		if rng.randf() < 0.65:
			# most of the reeds stand in the marsh itself: sampled by area so the flats are thick
			var a2 := rng.randf() * TAU
			var r2 := 13.0 + sqrt(rng.randf()) * 20.0
			p = c + Vector2(cos(a2), sin(a2)) * r2
		else:
			var i := rng.randi_range(1, pts.size() - 2)
			if pts[i].distance_to(c) > 62.0: continue
			var a: Vector2 = pts[i]
			var fwd := (pts[i + 1] - pts[i - 1]).normalized()
			var side := Vector2(-fwd.y, fwd.x)
			var hw: float = world._river_half(a)
			p = a + side * rng.randf_range(-hw - 2.5, hw + 2.5)
		var depth: float = world.water_depth(Vector3(p.x, 0, p.y))
		if depth < -0.12 or depth > 0.42: continue      # in the shallows or on the wet mud at their edge
		if depth > 0.36 and rng.randf() < 0.45: continue  # scattered clumps stand in the channel too
		if depth > 0.35 and rng.randf() < 0.55: continue  # thinner in the channel itself
		var gp: Vector3 = world.ground_point(p)
		var sc := rng.randf_range(0.95, 1.55)
		reed_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, rng.randf_range(1.0, 1.45), sc)), gp + Vector3(0, -0.05, 0)))
		var r2 := rng.randf()
		if r2 < 0.20: cat_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.25)), gp))
		elif r2 < 0.27: sed_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)), gp))
	_add_multimesh("Reeds", _blade_clump(11, 12, 1.0), reed_xf, _blade_mat, 130.0)
	var cat_mat := _blade_material(Color(0.16, 0.16, 0.08), Color(0.32, 0.32, 0.14))
	_add_multimesh("Cattails", _cattail(12), cat_xf.slice(0, CATTAILS), cat_mat, 110.0)
	var sed_mat := _blade_material(Color(0.3, 0.28, 0.16), Color(0.72, 0.63, 0.42))
	_add_multimesh("Sedges", _sedge(13), sed_xf.slice(0, SEDGES), sed_mat, 100.0)
	print("[marsh] reeds %d, cattails %d, sedges %d" % [reed_xf.size(), cat_xf.size(), sed_xf.size()])

func _add_multimesh(n: String, mesh: Mesh, xf: Array, mat: Material, far: float) -> void:
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = far
	mmi.visibility_range_end_margin = 10.0
	add_child(mmi)

## Lily pads drifting in the still water.
func _build_lilies() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7712
	var c: Vector2 = world.swamp_center()
	var xf: Array = []
	var tries := 0
	while xf.size() < LILIES and tries < 6000:
		tries += 1
		var p := c + Vector2(rng.randf_range(-38, 38), rng.randf_range(-38, 38))
		var depth: float = world.water_depth(Vector3(p.x, 0, p.y))
		if depth < 0.25: continue
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.7)),
			Vector3(p.x, world.water_y + 0.012, p.y)))
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2; disc.bottom_radius = 0.2; disc.height = 0.012; disc.radial_segments = 7; disc.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.26, 0.1); m.roughness = 0.9
	disc.material = m
	mm.mesh = disc
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lilies"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 90.0
	add_child(mmi)

## Thin dead trees standing in the water, most of them drowned to the knees.
func _build_dead_trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7713
	var c: Vector2 = world.swamp_center()
	var scene: PackedScene = load("res://scenes/props/tree_dead.tscn")
	var made := 0
	var tries := 0
	while made < DEAD_TREES and tries < 400:
		tries += 1
		var p := c + Vector2(rng.randf_range(-34, 34), rng.randf_range(-34, 34))
		var gp: Vector3 = world.ground_point(p)
		if world.water_y - gp.y > 0.7: continue
		var n: Node3D = scene.instantiate()
		var mi: MeshInstance3D = n.get_node("model/Mesh_0")
		mi.material_override = load("res://materials/deadwood.tres")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.global_position = gp - Vector3(0, 0.3, 0)
		n.rotation.y = rng.randf() * TAU
		n.rotation.z = rng.randf_range(-0.18, 0.18)
		n.scale = Vector3.ONE * rng.randf_range(0.9, 1.5)
		made += 1

## Sheets of mist sitting low over the water.
func _build_mist() -> void:
	var tex: Texture2D = preload("res://scripts/lantern.gd")._get_glow_tex()
	var c: Vector2 = world.swamp_center()
	var rng := RandomNumberGenerator.new(); rng.seed = 7714
	for i in MIST:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(rng.randf_range(18.0, 30.0), rng.randf_range(10.0, 18.0))
		qm.orientation = PlaneMesh.FACE_Y
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(0.95, 0.82, 0.62, 0.13)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = Vector3(c.x + rng.randf_range(-26, 26), world.water_y + rng.randf_range(0.4, 1.5),
			c.y + rng.randf_range(-26, 26))
		_mist.append({"node": mi, "base": mi.global_position, "phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.05, 0.14), "amp": rng.randf_range(1.5, 3.6)})

## Spray at her feet while she wades.
func _build_splash() -> void:
	var p := CPUParticles3D.new()
	p.amount = 16; p.lifetime = 0.55; p.one_shot = true; p.emitting = false
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.72, 0.78, 0.7, 0.45)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 50.0
	p.initial_velocity_min = 0.5; p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.1
	add_child(p)
	_splash = p

func _process(delta: float) -> void:
	_t += delta
	var dark: bool = game.day_night.is_dark()
	_mat.set_shader_parameter("dim", 0.4 if dark else 1.0)
	# the reeds bend away from wherever she is, first person or over the shoulder
	var head: Vector3 = player.global_position
	_blade_mat.set_shader_parameter("player_pos", head)
	for child in get_children():
		if child is MultiMeshInstance3D and child.material_override is ShaderMaterial:
			(child.material_override as ShaderMaterial).set_shader_parameter("player_pos", head)
	# the sun on the water: low, warm, and weaker at night
	if _sun:
		var sd: Vector3 = -_sun.global_transform.basis.z
		_mat.set_shader_parameter("sun_dir", sd)
		var col: Color = _sun.light_color
		var e: float = clampf(_sun.light_energy, 0.0, 2.0)
		_mat.set_shader_parameter("sun_col", Color(col.r * e, col.g * e * 0.92, col.b * e * 0.75))
	for m in _mist:
		var n: Node3D = m["node"]
		var b: Vector3 = m["base"]
		n.global_position = b + Vector3(sin(_t * m["speed"] + m["phase"]) * m["amp"], sin(_t * m["speed"] * 0.7 + m["phase"]) * 0.2,
			cos(_t * m["speed"] * 0.8 + m["phase"]) * m["amp"])
	var depth: float = world.water_depth(player.global_position)
	player.wade_mult = 0.62 if depth > 0.12 else 1.0
	_splash_t -= delta
	if depth > 0.12 and Vector2(player.velocity.x, player.velocity.z).length() > 0.9 and _splash_t <= 0.0 and player.is_on_floor():
		_splash_t = SPLASH_CD
		_splash.global_position = Vector3(player.global_position.x, world.water_y + 0.03, player.global_position.z)
		_splash.restart()
		_splash.emitting = true
	_frog_t -= delta
	if _frog_t <= 0.0:
		_frog_t = randf_range(3.0, 9.0)
		if player.global_position.distance_to(world.ground_point(world.pond_center())) < 70.0:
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
		for c in [[0.0, 0.055], [0.13, 0.05], [0.26, 0.06]]:
			var dt: float = t - c[0]
			if dt >= 0.0 and dt < c[1]: env = maxf(env, sin(PI * dt / c[1]))
		var f := 620.0 + 240.0 * sin(t * 60.0)
		ph += f / rate
		var s := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.6 + rng.randf_range(-0.2, 0.2)
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w
