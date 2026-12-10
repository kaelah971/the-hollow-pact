extends Node3D
## The river and its marsh, built to sit next to the reference: a narrow slow channel of olive water with a low sun
## glittering on it; dense reeds and cattails that lean away as she walks through them; pale sedge heads; lily pads;
## thin drowned trees hung with moss; warm heavy haze.
##
## The reeds come in two layers so the marsh can be genuinely thick without costing the web build its frames:
##   - geometry blades, curved and tapered, for the clumps near the walking line (she walks through these)
##   - crossed alpha cards from a procedurally drawn blade texture for the bulk of the marsh out to the fog
## Every layer reads her position from one uniform per material, so the grass parts around her in either camera.

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node

const GRID := 1.5                 # water mesh cell
const BLADES := 2800              # geometry clumps (curved blades, close detail)
const CARDS := 11000              # crossed-card clumps (the bulk of the marsh)
const CATTAILS := 1400
const SEDGES := 420
const LILIES := 220
const DEAD_TREES := 26
const MIST := 14
const SPLASH_CD := 0.26
const PUSH_RADIUS := 1.5

var _mat: ShaderMaterial           # water
var _blade_mats: Array = []        # every grass material (player position is pushed to each)
var _mist: Array = []
var _splash: CPUParticles3D
var _splash_t := 0.0
var _frogs: AudioStreamPlayer3D
var _frog_t := 3.0
var _t := 0.0
var _sun: DirectionalLight3D
var _glow: Sprite3D

## Water: murky olive, slow flow, and the low sun laid across it in a bright path. Opaque, one draw call.
const WATER_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 shallow_col : source_color = vec4(0.22, 0.2, 0.12, 1.0);
uniform vec4 deep_col : source_color = vec4(0.10, 0.10, 0.07, 1.0);
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform vec4 sun_col : source_color = vec4(1.0, 0.82, 0.55, 1.0);
uniform float dim = 1.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.5 + TIME * 0.7) * sin(wpos.z * 0.42 - TIME * 0.5) * 0.012;
}
void fragment() {
	vec2 uv = wpos.xz;
	vec2 flow = vec2(0.0, -TIME * 0.08);
	float big = vnoise(uv * 0.16 + flow);
	float fine = vnoise(uv * 0.9 - flow * 2.2 + vec2(3.1, 7.7));
	float grain = vnoise(uv * 3.6 + flow * 5.0);
	float n = clamp(big * 0.42 + fine * 0.4 + grain * 0.18, 0.0, 1.0);
	vec3 c = mix(deep_col.rgb, shallow_col.rgb, n);
	c *= 0.88 + 0.12 * grain;
	c *= dim;
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sd = normalize(-sun_dir);
	vec3 h = normalize(view + sd);
	float spec = pow(max(dot(h, vec3(0.0, 1.0, 0.0)), 0.0), 40.0);
	float glint = smoothstep(0.7, 0.99, vnoise(uv * 1.7 + flow * 3.0)) * 0.08;
	// the low sun's path: strongest looking up the river towards the sun
	float path_light = pow(max(dot(normalize(sd.xz), normalize(view.xz + vec2(1e-4))), 0.0), 3.0) * 0.15;
	// a touch of sky in the reflection at grazing angles
	float fres = pow(1.0 - max(dot(view, vec3(0.0, 1.0, 0.0)), 0.0), 3.0);
	c = mix(c, c * 1.12 + sun_col.rgb * 0.06, fres * 0.2);
	c *= 0.82;
	c += sun_col.rgb * (spec * 0.3 + glint + path_light) * dim;
	ALBEDO = c;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}"

## Grass: blades that sway and lean away from her, with a soft flattening where she steps. Same shader for the
## geometry blades and for the alpha cards; `textured` switches on the blade texture.
const BLADE_SHADER := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 player_pos;
uniform float push_radius = 1.5;
uniform float push_strength = 0.95;
uniform float wind_strength = 0.06;
uniform vec4 tint_base : source_color = vec4(0.13, 0.15, 0.07, 1.0);
uniform vec4 tint_tip : source_color = vec4(0.52, 0.46, 0.18, 1.0);
uniform sampler2D blade_tex : source_color, filter_linear_mipmap;
uniform bool textured = false;
uniform float lit = 1.0;
varying float hgt;
varying vec3 wpos_v;
void vertex() {
	hgt = textured ? UV.y : UV2.x;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos_v = w;
	float ph = w.x * 0.42 + w.z * 0.31;
	vec2 sway = vec2(sin(ph + TIME * 1.1), cos(ph * 0.83 + 1.7 + TIME * 0.95)) * wind_strength * hgt * hgt;
	vec2 d = w.xz - player_pos.xz;
	float dist = length(d);
	float k = clamp(1.0 - dist / push_radius, 0.0, 1.0);
	k = k * k * (3.0 - 2.0 * k);
	vec2 push = normalize(d + vec2(1e-4)) * k * push_strength * hgt;
	mat3 B = mat3(MODEL_MATRIX);
	vec3 s = vec3(length(B[0]), length(B[1]), length(B[2]));
	vec3 off = vec3(sway.x + push.x, -k * hgt * hgt * 0.3, sway.y + push.y);
	vec3 lo = vec3(dot(off, normalize(B[0])), dot(off, normalize(B[1])), dot(off, normalize(B[2]))) / max(s, vec3(1e-4));
	VERTEX += lo;
}
void fragment() {
	vec3 base = mix(tint_base.rgb, tint_tip.rgb, hgt);
	float n = 0.88 + 0.12 * sin(wpos_v.x * 2.7 + wpos_v.z * 1.9);
	base *= n * lit;
	base += tint_tip.rgb * pow(hgt, 2.5) * 0.45 * lit;      // backlit tips against the low sun
	if (textured) {
		vec4 tex = texture(blade_tex, UV);
		ALBEDO = base * (0.7 + 0.6 * tex.r);
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = 0.42;
	} else {
		ALBEDO = base;
	}
	ROUGHNESS = 0.92;
	BACKLIGHT = tint_tip.rgb * 0.45;
}"

func _ready() -> void:
	_sun = game.get_node_or_null("Sun")
	_build_water()
	_build_marsh()
	_build_lilies()
	_build_dead_trees()
	_build_mist()
	_build_sun_glow()
	_build_splash()
	_frogs = AudioStreamPlayer3D.new()
	_frogs.stream = _croak()
	_frogs.max_distance = 70.0
	_frogs.unit_size = 9.0
	_frogs.position = world.ground_point(world.pond_center()) + Vector3(0, 1.2, 0)
	add_child(_frogs)
	print("[marsh] water y=%.2f, %d blades, %d cards, %d cattails" % [world.water_y, BLADES, CARDS, CATTAILS])

# ---------------------------------------------------------------------------------------------- water
## The water surface follows the ground: quads wherever the ground is under the waterline, so the river and the marsh
## are one mesh and the shoreline is exactly where the bank rises.
## The water is one continuous surface, not a patchwork: a ribbon extruded along the river centreline (width from
## _river_half) plus a wide sheet over the marsh bowl. Both are laid at the waterline and simply disappear where the
## bank rises through them, so the shoreline is wherever the ground crosses the water - no cell tests, no holes.
func _build_water() -> void:
	var y: float = world.water_y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the river ribbon
	var pts: PackedVector2Array = world.river_points()
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var fwd: Vector2 = b - a
		if fwd.length() < 0.001: continue
		fwd = fwd.normalized()
		var side := Vector2(-fwd.y, fwd.x)
		var ha: float = world._river_half(a) + 4.0
		var hb: float = world._river_half(b) + 4.0
		var a0 := a - side * ha
		var a1 := a + side * ha
		var b0 := b - side * hb
		var b1 := b + side * hb
		for tri in [[a0, b0, b1], [a0, b1, a1]]:
			for p in tri:
				var q: Vector2 = p
				st.set_normal(Vector3.UP)
				st.set_uv(q * 0.25)
				st.add_vertex(Vector3(q.x, y, q.y))
	# the marsh sheet, a fan around the bowl laid a hair lower so the ribbon wins where they overlap
	var c: Vector2 = world.swamp_center()
	var r: float = world.SWAMP_R + 8.0
	var seg := 56
	for i in seg:
		var t0: float = TAU * i / seg
		var t1: float = TAU * (i + 1) / seg
		var p0: Vector2 = c + Vector2(cos(t0), sin(t0)) * r
		var p1: Vector2 = c + Vector2(cos(t1), sin(t1)) * r
		for p in [c, p0, p1]:
			var q: Vector2 = p
			st.set_normal(Vector3.UP)
			st.set_uv(q * 0.25)
			st.add_vertex(Vector3(q.x, y - 0.004, q.y))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = st.commit()
	_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = WATER_SHADER
	_mat.shader = sh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	print("[marsh] water: ribbon + marsh sheet at y=%.2f" % y)
# ---------------------------------------------------------------------------------------------- reeds
## A clump of curved, tapered blades in three dimensions (close detail).
static func _blade_clump(seed_v: int, blades: int, h: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a) * rng.randf_range(0.0, 0.3), 0, sin(a) * rng.randf_range(0.0, 0.3))
		var lean := rng.randf_range(0.08, 0.38)
		var dir := Vector3(cos(a + rng.randf_range(-0.5, 0.5)), 0, sin(a + rng.randf_range(-0.5, 0.5)))
		var width := rng.randf_range(0.02, 0.042)
		var height := h * rng.randf_range(0.7, 1.15)
		var segs := 4
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var p0 := off + Vector3(0, height * t0, 0) + dir * lean * t0 * t0 * height
			var p1 := off + Vector3(0, height * t1, 0) + dir * lean * t1 * t1 * height
			var w0 := width * (1.0 - t0 * 0.82)
			var w1 := width * (1.0 - t1 * 0.82)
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

## Two crossed quads carrying the blade texture: the cheap layer that makes the marsh look thick.
static func _card_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var a := float(k) * PI * 0.5
		var side := Vector3(cos(a), 0, sin(a)) * 0.55
		var up := Vector3(0, 1, 0)
		var n := Vector3(-sin(a), 0, cos(a))
		for v in [[-side, 0.0, Vector2(0, 1)], [side, 0.0, Vector2(1, 1)], [side, 1.0, Vector2(1, 0)],
				[-side, 0.0, Vector2(0, 1)], [side, 1.0, Vector2(1, 0)], [-side, 1.0, Vector2(0, 0)]]:
			st.set_normal(n)
			st.set_uv(v[2])
			st.set_uv2(Vector2(float(v[1]), 0.0))
			st.set_color(Color(1, 1, 1))
			st.add_vertex((v[0] as Vector3) + up * float(v[1]))
	st.generate_normals()
	return st.commit()

## The blade texture, drawn at load: a clump of tapered, curved blades, dark at the root and warm at the tips.
static func _blade_tex(px := 256) -> ImageTexture:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new(); rng.seed = 4711
	for b in 22:
		var x0 := rng.randf_range(0.06, 0.94) * px
		var h := rng.randf_range(0.5, 1.0) * px
		var lean := rng.randf_range(-0.22, 0.22) * px
		var w := rng.randf_range(0.03, 0.06) * px
		var warm := rng.randf()
		var col0 := Color(0.09, 0.11, 0.045)
		var col1 := Color(0.62, 0.56, 0.24).lerp(Color(0.86, 0.74, 0.36), warm)
		var steps := int(h)
		for s in steps:
			var t := float(s) / maxf(h, 1.0)
			var cx := x0 + lean * t * t
			var y := px - 1 - s
			if y < 0: break
			var half := w * (1.0 - t * 0.88)
			for dx in range(int(-half) - 1, int(half) + 2):
				var xx := int(cx) + dx
				if xx < 0 or xx >= px: continue
				var al := 1.0 - absf(float(dx)) / maxf(half, 0.7)
				if al <= 0.05: continue
				var c := col0.lerp(col1, t)
				if al > img.get_pixel(xx, y).a:
					img.set_pixel(xx, y, Color(c.r, c.g, c.b, clampf(al, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _grass_material(base: Color, tip: Color, textured: bool, tex: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BLADE_SHADER
	m.shader = sh
	m.set_shader_parameter("tint_base", base)
	m.set_shader_parameter("tint_tip", tip)
	m.set_shader_parameter("push_radius", PUSH_RADIUS)
	m.set_shader_parameter("textured", textured)
	if tex: m.set_shader_parameter("blade_tex", tex)
	_blade_mats.append(m)
	return m

## Geometry blades through the walkable flats, crossed cards for the rest of the marsh out to the fog.
func _build_marsh() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 9911
	var c: Vector2 = world.swamp_center()
	var pts: PackedVector2Array = world.river_points()
	var tex := _blade_tex()
	var blade_mat := _grass_material(Color(0.13, 0.15, 0.06), Color(0.58, 0.5, 0.19), false)
	var card_mat := _grass_material(Color(0.14, 0.16, 0.07), Color(0.68, 0.58, 0.25), true, tex)
	var blade_xf: Array = []
	var card_xf: Array = []
	var cat_xf: Array = []
	var sed_xf: Array = []
	var tries := 0
	while (blade_xf.size() < BLADES or card_xf.size() < CARDS) and tries < 240000:
		tries += 1
		var p: Vector2
		if rng.randf() < 0.62:
			var a2 := rng.randf() * TAU
			var r2 := 11.0 + sqrt(rng.randf()) * 24.0
			p = c + Vector2(cos(a2), sin(a2)) * r2
		else:
			var i := rng.randi_range(1, pts.size() - 2)
			if pts[i].distance_to(c) > 66.0: continue
			var a: Vector2 = pts[i]
			var fwd := (pts[i + 1] - pts[i - 1]).normalized()
			var side := Vector2(-fwd.y, fwd.x)
			var hw: float = world._river_half(a)
			p = a + side * rng.randf_range(-hw - 3.0, hw + 3.0)
		var depth: float = world.water_depth(Vector3(p.x, 0, p.y))
		if depth < -0.15 or depth > 0.30: continue        # the deeper channel stays open water
		var gp: Vector3 = world.ground_point(p)
		# the geometry blades stay in the shallows she actually wades through
		if blade_xf.size() < BLADES and depth > -0.1 and depth < 0.32 and rng.randf() < 0.72:
			var sc := rng.randf_range(1.0, 1.6)
			blade_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, rng.randf_range(1.25, 1.9), sc)), gp + Vector3(0, -0.06, 0)))
			continue
		if card_xf.size() < CARDS:
			var sc2 := rng.randf_range(1.1, 2.0)
			card_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc2, rng.randf_range(1.1, 1.9), sc2)), gp + Vector3(0, -0.04, 0)))
		var r2b := rng.randf()
		if r2b < 0.16 and cat_xf.size() < CATTAILS:
			cat_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.35)), gp))
		elif r2b < 0.22 and sed_xf.size() < SEDGES:
			sed_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), gp))
	_add_multimesh("Reeds", _blade_clump(11, 12, 1.0), blade_xf, blade_mat, 70.0)
	_add_multimesh("ReedCards", _card_mesh(), card_xf, card_mat, 150.0)
	var cat_mat := _grass_material(Color(0.16, 0.17, 0.08), Color(0.42, 0.34, 0.15), false)
	_add_multimesh("Cattails", _cattail(12), cat_xf, cat_mat, 120.0)
	var sed_mat := _grass_material(Color(0.26, 0.24, 0.14), Color(0.78, 0.68, 0.44), false)
	_add_multimesh("Sedges", _sedge(13), sed_xf, sed_mat, 100.0)
	print("[marsh] blades %d, cards %d, cattails %d, sedges %d" % [blade_xf.size(), card_xf.size(), cat_xf.size(), sed_xf.size()])

## The cattail: a thin stem with the brown seed head near the top.
static func _cattail(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.6
	var stem := CylinderMesh.new()
	stem.top_radius = 0.012; stem.bottom_radius = 0.017; stem.height = h; stem.radial_segments = 4; stem.rings = 1
	var sm := ArrayMesh.new(); sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stem.get_mesh_arrays())
	st.append_from(sm, 0, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	var head := CylinderMesh.new()
	head.top_radius = 0.017; head.bottom_radius = 0.019; head.height = 0.2; head.radial_segments = 6; head.rings = 1
	var hm := ArrayMesh.new(); hm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head.get_mesh_arrays())
	st.append_from(hm, 0, Transform3D(Basis(), Vector3(0, h * rng.randf_range(0.8, 0.9), 0)))
	st.generate_normals()
	return st.commit()

## A sedge head: a pale feathery spray on a thin stem.
static func _sedge(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.3
	var stem := CylinderMesh.new()
	stem.top_radius = 0.008; stem.bottom_radius = 0.012; stem.height = h; stem.radial_segments = 3; stem.rings = 1
	var sm := ArrayMesh.new(); sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stem.get_mesh_arrays())
	st.append_from(sm, 0, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	for i in 8:
		var a := TAU * i / 8.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), rng.randf_range(0.2, 0.6), sin(a)).normalized()
		var side := dir.cross(Vector3.UP).normalized() * 0.055
		var base := Vector3(0, h * 0.9, 0)
		var tip := base + dir * rng.randf_range(0.12, 0.24)
		for v in [[base - side, 0.85], [base + side, 0.85], [tip, 1.0]]:
			st.set_normal((v[0] as Vector3) - base)
			st.set_uv2(Vector2(float(v[1]), 0))
			st.set_color(Color(1, 1, 1))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()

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
	mmi.visibility_range_end_margin = 12.0
	add_child(mmi)

## Lily pads drifting in the still water.
func _build_lilies() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7712
	var c: Vector2 = world.swamp_center()
	var xf: Array = []
	var tries := 0
	while xf.size() < LILIES and tries < 8000:
		tries += 1
		var p := c + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
		if world.water_depth(Vector3(p.x, 0, p.y)) < 0.12: continue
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

## Thin drowned trees, moss hanging off them.
func _build_dead_trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7713
	var c: Vector2 = world.swamp_center()
	var scene: PackedScene = load("res://scenes/props/tree_dead.tscn")
	var moss_mat := StandardMaterial3D.new()
	moss_mat.albedo_color = Color(0.30, 0.30, 0.22, 0.85)
	moss_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	moss_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	moss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var made := 0
	var tries := 0
	while made < DEAD_TREES and tries < 500:
		tries += 1
		var p := c + Vector2(rng.randf_range(-36, 36), rng.randf_range(-36, 36))
		var gp: Vector3 = world.ground_point(p)
		if world.water_y - gp.y > 0.8: continue
		var n: Node3D = scene.instantiate()
		var mi: MeshInstance3D = n.get_node("model/Mesh_0")
		mi.material_override = load("res://materials/deadwood.tres")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		var sc := rng.randf_range(0.7, 1.15)
		n.global_position = gp - Vector3(0, 0.3, 0)
		n.rotation.y = rng.randf() * TAU
		n.rotation.z = rng.randf_range(-0.16, 0.16)
		n.scale = Vector3.ONE * sc
		# hanging moss: thin translucent strips near the top of the trunk
		for i in 7:
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.21, 0.55) * 0.0 + rng.randf_range(0.0, 0.35)
			var strip := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(rng.randf_range(0.05, 0.14), rng.randf_range(0.7, 1.8))
			strip.mesh = qm
			strip.material_override = moss_mat
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strip.position = Vector3(cos(a) * d, rng.randf_range(4.0, 6.5), sin(a) * d)
			strip.rotation.y = a
			n.add_child(strip)
		made += 1

## Sheets of warm mist lying on the water.
func _build_mist() -> void:
	var tex: Texture2D = preload("res://scripts/lantern.gd")._get_glow_tex()
	var c: Vector2 = world.swamp_center()
	var rng := RandomNumberGenerator.new(); rng.seed = 7714
	for i in MIST:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(rng.randf_range(16.0, 30.0), rng.randf_range(9.0, 16.0))
		qm.orientation = PlaneMesh.FACE_Y
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(1.0, 0.84, 0.62, 0.11)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = Vector3(c.x + rng.randf_range(-28, 28), world.water_y + rng.randf_range(0.3, 1.6),
			c.y + rng.randf_range(-28, 28))
		_mist.append({"node": mi, "base": mi.global_position, "phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.05, 0.14), "amp": rng.randf_range(1.5, 3.6)})

## The low sun itself, a warm smear hanging over the far reeds: it sells the whole golden-hour mood.
func _build_sun_glow() -> void:
	var tex: Texture2D = preload("res://scripts/lantern.gd")._get_glow_tex()
	_glow = Sprite3D.new()
	_glow.texture = tex
	_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.shaded = false
	_glow.transparent = true
	_glow.pixel_size = 0.001
	_glow.modulate = Color(1.0, 0.72, 0.38, 0.55)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 0.66, 0.3, 0.5)
	m.disable_fog = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	_glow.material_override = m
	add_child(_glow)
	_glow.visible = false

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
	_mat.set_shader_parameter("dim", 0.42 if dark else 1.0)
	var head: Vector3 = player.global_position
	for m in _blade_mats: (m as ShaderMaterial).set_shader_parameter("player_pos", head)
	if _sun:
		var sd: Vector3 = -_sun.global_transform.basis.z
		_mat.set_shader_parameter("sun_dir", sd)
		var col: Color = _sun.light_color
		var e: float = clampf(_sun.light_energy, 0.0, 2.0)
		_mat.set_shader_parameter("sun_col", Color(col.r * e, col.g * e * 0.9, col.b * e * 0.7))
		# the glow sits low over the marsh, on the sun's side
		var c: Vector2 = world.swamp_center()
		var flat := Vector3(sd.x, 0, sd.z)
		flat = flat.normalized() if flat.length() > 0.05 else Vector3(0, 0, -1)
		var target: Vector3 = world.ground_point(c) + flat * 190.0 + Vector3(0, 26.0, 0)
		_glow.global_position = target
		var low: float = clampf(1.0 - absf(sd.y) * 2.2, 0.0, 1.0)
		_glow.visible = low > 0.05 and player.global_position.distance_to(world.ground_point(c)) < 120.0
		_glow.scale = Vector3.ONE * lerpf(95.0, 175.0, low)
		(_glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.68, 0.32, 0.8 * low)
	# a warm haze settles over the marsh while she is in it
	var inside: float = clampf(1.0 - (player.global_position.distance_to(world.ground_point(world.swamp_center())) - 26.0) / 40.0, 0.0, 1.0)
	game.day_night.mood_warm = inside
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
