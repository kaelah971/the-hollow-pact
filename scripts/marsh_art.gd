extends Node3D
## Standalone art scene for the marsh: the whole look in one small file, so it can be iterated in seconds
## instead of inside the 300 m forest.
##
## Everything here is built in code so a value can be changed and re-shot immediately. The four shaders
## (water, blade, bed, sky) are the ones that will be ported back into scripts/swamp.gd.
##
## Layers: 1 = reflective world (reeds, trees, moss, mist), 2 = below the surface (water, bed, lilies),
## 3 = screen effects (the sun's halo). The reflection camera only draws layer 1.

const CLUMPS := 700             # geometry reed clumps (the ones she walks through)
const CARDS := 2600             # crossed atlas-card clumps (the bulk behind them)
const CATTAILS := 190
const SEDGES := 70
const LILIES := 90
const TREES := 44
const MISTS := 20

const Z_MIN := -62.0
const Z_MAX := 13.0
const X_HALF := 27.0
const CHANNEL := 4.6            # half-width of the open channel

const TEX := preload("res://scripts/marsh_tex.gd")

var water_y := 0.0
var sun: DirectionalLight3D
var cam: Camera3D
var env: Environment
var world_env: WorldEnvironment
var refl_vp: SubViewport
var refl_cam: Camera3D
var water_mat: ShaderMaterial
var blade_mats: Array = []
var walker := Vector3(0, 0, 9)    # where the grass is pushed away from (the camera stands in for her)
var to_sun := Vector3(0.4, 0.16, -0.9)
var _t := 0.0

# --------------------------------------------------------------------------------------------- look
const SKY_SHADER := "shader_type sky;
uniform vec4 horizon : source_color = vec4(0.86, 0.72, 0.55, 1.0);
uniform vec4 zenith : source_color = vec4(0.30, 0.265, 0.235, 1.0);
uniform vec4 sun_col : source_color = vec4(1.0, 0.88, 0.66, 1.0);
uniform float haze = 1.0;
void sky() {
	vec3 d = EYEDIR;
	float y = clamp(d.y, 0.0, 1.0);
	// the haze is thickest at the horizon and thins out overhead
	vec3 c = mix(horizon.rgb, zenith.rgb, pow(y, 0.40));
	float s = max(dot(d, -LIGHT0_DIRECTION), 0.0);
	// a broad bloom that paints the whole sky around the sun, then a tighter halo
	c += sun_col.rgb * (pow(s, 1.5) * 0.34 + pow(s, 8.0) * 0.85 + pow(s, 55.0) * 1.35) * haze;
	c += sun_col.rgb * smoothstep(0.99940, 0.99988, s) * 60.0;
	COLOR = c;
}"

## Water: a mirror that knows about the sun. The reflection comes from a small mirrored camera; the
## ripples are four layers of drifting sine, which give both the fine chop and the glitter.
const WATER_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
uniform sampler2D refl_tex : filter_linear, repeat_disable;
uniform vec4 silt : source_color = vec4(0.135, 0.110, 0.080, 1.0);
uniform vec4 silt_deep : source_color = vec4(0.055, 0.045, 0.034, 1.0);
uniform vec3 to_sun = vec3(0.4, 0.16, -0.9);
uniform vec4 sun_col : source_color = vec4(1.0, 0.85, 0.60, 1.0);
uniform float refl_tint = 1.0;
uniform float ripple = 1.0;
uniform float refl_distort = 0.042;
uniform float murk_mix = 0.0;
varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec2 ripple_n(vec2 p, float t) {
	vec2 n = vec2(0.0);
	n += vec2(sin(p.x * 2.6 + t * 1.3), cos(p.y * 3.1 - t * 1.1)) * 0.55;
	n += vec2(sin(p.x * 5.7 - p.y * 4.3 + t * 1.9), cos(p.x * 4.9 + p.y * 6.1 - t * 1.7)) * 0.30;
	n += vec2(sin(p.x * 11.3 + p.y * 9.1 - t * 2.6), cos(p.x * 9.7 - p.y * 12.9 + t * 2.2)) * 0.15;
	n += vec2(sin(p.x * 23.1 - p.y * 19.7 + t * 3.7), cos(p.x * 21.1 + p.y * 24.3 - t * 3.1)) * 0.07;
	return n;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	vec2 big = ripple_n(p * 0.5, t * 0.5) * ripple;
	vec2 fine = ripple_n(p * 2.1 + 7.0, t * 0.95) * ripple;
	vec2 n2 = big * 0.55 + fine * 0.45;
	vec3 N = normalize(vec3(n2.x * 0.125, 1.0, n2.y * 0.125));

	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	// Schlick: a mirror at grazing angles, almost transparent mud looking straight down
	float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

	// the mirrored camera draws the world upside down in its own screen space, so the texture is sampled mirrored
	vec2 suv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
	vec2 d = N.xz * refl_distort;
	vec3 refl = texture(refl_tex, clamp(suv + d, vec2(0.001), vec2(0.999))).rgb;
	// one extra sample a little lower smears tall thin things into the vertical streaks the reference has
	refl = mix(refl, texture(refl_tex, clamp(suv + d * 1.9 + vec2(0.0, 0.008), vec2(0.001), vec2(0.999))).rgb, 0.40);
	// and the surface is never a clean mirror: the chop breaks the reflection into patches
	float mott = vn(p * 0.66 + vec2(t * 0.03, -t * 0.07));
	refl *= 0.80 + 0.34 * mott;

	float m = vn(p * 0.20 + vec2(t * 0.02, -t * 0.05));
	vec3 bedc = mix(silt_deep.rgb, silt.rgb, m * 0.75 + 0.25 * vn(p * 0.85));
	vec3 col = mix(bedc, refl * refl_tint, clamp(fres + murk_mix + 0.05, 0.0, 0.98));

	vec3 H = normalize(V + normalize(to_sun));
	float dnh = max(dot(N, H), 0.0);
	float glitter = pow(dnh, 720.0) * 2.6;
	float path = pow(dnh, 14.0) * 0.26;
	col += sun_col.rgb * (glitter + path);

	ALBEDO = col;
}"

## Grass: blades that sway, lean away from her, and glow where the low sun is behind them. One shader for
## the geometry blades, the atlas cards and everything that is a thin leaf.
const BLADE_SHADER := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 player_pos;
uniform float push_radius = 1.45;
uniform float push_strength = 0.85;
uniform float wind_strength = 0.05;
uniform vec4 tip_glow : source_color = vec4(1.0, 0.82, 0.46, 1.0);
uniform sampler2D blade_tex : source_color, filter_linear_mipmap;
uniform bool textured = false;
uniform float lit = 1.0;
uniform float alpha_cut = 0.38;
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
	vec3 off = vec3(sway.x + push.x, -k * hgt * hgt * 0.34, sway.y + push.y);
	vec3 lo = vec3(dot(off, normalize(B[0])), dot(off, normalize(B[1])), dot(off, normalize(B[2]))) / max(s, vec3(1e-4));
	VERTEX += lo;
}
void fragment() {
	vec3 base = COLOR.rgb;
	float t = hgt;
	if (textured) {
		vec4 tex = texture(blade_tex, UV);
		base *= 0.62 + 0.72 * tex.r;
		base *= mix(1.0, 1.25, t);
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	}
	// the tips are thin enough for the sun to come through them
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	base += tip_glow.rgb * rim * pow(t, 1.4) * 0.13 * lit;
	ALBEDO = base * lit;
	ROUGHNESS = 0.93;
	BACKLIGHT = tip_glow.rgb * 0.35;
}"

## The bed: wet mud where the water covers it, leaf litter and roots where it climbs out.
const BED_SHADER := "shader_type spatial;
render_mode cull_disabled;
uniform vec4 wet : source_color = vec4(0.15, 0.115, 0.075, 1.0);
uniform vec4 dry : source_color = vec4(0.185, 0.135, 0.090, 1.0);
uniform vec4 litter : source_color = vec4(0.30, 0.155, 0.080, 1.0);
uniform float water_y = 0.0;
varying vec3 wp;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float up = clamp((wp.y - water_y) / 0.55, 0.0, 1.0);
	vec3 c = mix(wet.rgb, dry.rgb, up);
	float n = vn(wp.xz * 0.9) * 0.6 + vn(wp.xz * 3.3) * 0.4;
	c *= 0.8 + n * 0.4;
	// leaf litter catches the light on the dry banks only
	float l = smoothstep(0.55, 0.95, vn(wp.xz * 1.6 + 11.0)) * smoothstep(0.15, 0.7, up);
	c = mix(c, litter.rgb * (0.8 + n * 0.5), l * 0.55);
	// a rough, lumpy surface: without this the bank is a smooth ramp and reads as concrete
	vec2 dn = vec2(vn(wp.xz * 2.3 + 3.0) - 0.5, vn(wp.xz * 2.1 + 9.0) - 0.5);
	dn += vec2(vn(wp.xz * 7.0) - 0.5, vn(wp.xz * 6.3 + 2.0) - 0.5) * 0.45;
	NORMAL = normalize(vec3(dn.x * 1.5, 1.0, dn.y * 1.5));
	c *= 0.9 + (dn.x + dn.y) * 0.25;
	ALBEDO = c;
	ROUGHNESS = 0.96;
}"

# --------------------------------------------------------------------------------------------- build
func _ready() -> void:
	_build_env()
	_build_sun()
	_build_camera()
	_build_water()
	_build_bed()
	_build_margins()
	_build_reeds()
	_build_cards()
	_build_cattails()
	_build_sedges()
	_build_lilies()
	_build_trees()
	_build_mist()
	_build_halo()
	_build_vignette()
	_build_reflection()
	print("[marsh_art] built: %d clumps, %d cards, %d cattails, %d trees" % [CLUMPS, CARDS, CATTAILS, TREES])

func _build_env() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = SKY_SHADER
	sm.shader = sh
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.28
	env.ambient_light_color = Color(0.50, 0.42, 0.33)
	env.ambient_light_energy = 0.55

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.72, 0.60, 0.465)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0125
	env.fog_sky_affect = 0.16
	env.fog_sun_scatter = 0.14
	env.fog_height = 0.9
	env.fog_height_density = 0.14

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 3.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.98
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.45
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	world_env = WorldEnvironment.new()
	world_env.name = "MarshEnv"
	world_env.environment = env
	add_child(world_env)

func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.80, 0.56)
	sun.light_energy = 1.25
	sun.shadow_enabled = false          # the reference is all haze; shadows would only harden it
	sun.light_angular_distance = 1.2    # a soft, wide sun for the specular
	add_child(sun)
	_aim_sun(26.0, 8.5)

## Point the light from a sun that sits `az` degrees right of -Z and `el` degrees above the water.
func _aim_sun(az: float, el: float) -> void:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	var to_sun2 := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))
	to_sun = to_sun2
	sun.global_position = to_sun * 100.0
	sun.look_at(sun.global_position - to_sun, Vector3.UP)
	if water_mat:
		water_mat.set_shader_parameter("to_sun", to_sun)

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Cam"
	cam.fov = 45.0
	cam.near = 0.08
	cam.far = 400.0
	cam.cull_mask = 0xFFFFF
	add_child(cam)
	cam.position = Vector3(0.6, 1.42, 9.0)
	cam.rotation_degrees = Vector3(-2.0, 0.0, 0.0)
	cam.current = true

# --------------------------------------------------------------------------------------------- water
func _channel_x(_z: float) -> float:
	return sin(_z * 0.021) * 1.6       # the channel snakes a little

func _bed_height(x: float, z: float) -> float:
	var dc := absf(x - _channel_x(z))
	var n := sin(x * 0.31 + z * 0.17) * 0.06 + sin(x * 0.73 - z * 0.41) * 0.03
	# the water's edge wanders: mud shelves, little points, the odd drowned hollow
	var edge := 3.9 + sin(z * 0.47) * 0.75 + sin(z * 1.13 + 2.0) * 0.36 + sin(x * 0.83) * 0.40
	var h := water_y - 0.62 + n
	if dc > 3.2:
		h = maxf(h, lerpf(water_y - 0.62, water_y - 0.02, smoothstep(3.2, edge + 1.6, dc)))
	if dc > edge + 1.6:
		h = water_y - 0.02 + (dc - edge - 1.6) * 0.34 + n * 2.2
	if dc > edge + 6.0:
		h = water_y + 1.5 + (dc - edge - 6.0) * 0.075 + n * 2.4
	return h

func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 1.4
	var nx := int(X_HALF * 2.0 / cell)
	var nz := int((Z_MAX - Z_MIN) / cell)
	for iz in nz:
		for ix in nx:
			var x0 := -X_HALF + ix * cell
			var z0 := Z_MIN + iz * cell
			var quad := [Vector2(x0, z0), Vector2(x0 + cell, z0), Vector2(x0 + cell, z0 + cell), Vector2(x0, z0 + cell)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for k in tri:
					var q: Vector2 = quad[k]
					st.set_normal(Vector3.UP)
					st.set_uv(q * 0.2)
					st.add_vertex(Vector3(q.x, water_y, q.y))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = st.commit()
	water_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = WATER_SHADER
	water_mat.shader = sh
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 << 1
	add_child(mi)

func _build_bed() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 1.2
	var nx := int(X_HALF * 2.0 / cell)
	var nz := int((Z_MAX - Z_MIN) / cell)
	for iz in nz:
		for ix in nx:
			var x0 := -X_HALF + ix * cell
			var z0 := Z_MIN + iz * cell
			var pts: Array = []
			for k in [Vector2(0, 0), Vector2(cell, 0), Vector2(cell, cell), Vector2(0, cell)]:
				var q: Vector2 = Vector2(x0, z0) + k
				pts.append(Vector3(q.x, _bed_height(q.x, q.y), q.y))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for i in tri:
					var v: Vector3 = pts[i]
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(v.x, v.z) * 0.15)
					st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Bed"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BED_SHADER
	m.shader = sh
	m.set_shader_parameter("water_y", water_y)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 << 1
	add_child(mi)

# --------------------------------------------------------------------------------------------- reeds
## One curved, tapered blade as a ribbon of quads. `t` runs 0 at the root to 1 at the tip.
## Each row is three vertices: the two margins and a raised centre line. That shallow fold is what makes a
## blade catch a highlight down its middle and read as a leaf instead of a strip of paper.
func _add_blade(st: SurfaceTool, base: Vector3, yaw: float, h: float, w: float, bend: float,
		twist: float, c0: Color, c1: Color, segs := 5) -> void:
	var side := Vector3(cos(yaw + PI * 0.5), 0.0, sin(yaw + PI * 0.5))
	var lean := Vector3(cos(yaw), 0.0, sin(yaw))
	var rows: Array = []
	for i in range(segs + 1):
		var t := float(i) / segs
		var up := base + Vector3.UP * (h * t) + lean * (h * bend * t * t * 0.55)
		var ww := w * (0.30 + 0.85 * sin(clampf(t * 0.92, 0.0, 1.0) * PI * 0.88)) * (1.0 - pow(t, 2.7) * 0.98)
		ww = maxf(ww, 0.0006)
		var ang := twist * t
		var s := (side * cos(ang) + lean * sin(ang)).normalized()
		var tang := (Vector3.UP + lean * (bend * t * 1.1)).normalized()
		var nrm := s.cross(tang).normalized()
		var mid := up + nrm * ww * 0.42
		rows.append([up - s * ww, mid, up + s * ww, t])
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		var col := c0.lerp(c1, pow(float(b[3]), 0.75))
		var ta: float = a[3]
		var tb: float = b[3]
		for e in [[[a[0], ta], [a[1], ta], [b[1], tb]], [[a[0], ta], [b[1], tb], [b[0], tb]],
				[[a[1], ta], [a[2], ta], [b[2], tb]], [[a[1], ta], [b[2], tb], [b[1], tb]]]:
			for v in e:
				st.set_color(col)
				st.set_uv(Vector2(0.0, v[1]))
				st.set_uv2(Vector2(v[1], 0.0))
				st.add_vertex(v[0])

func _build_reeds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed := 0
	var tries := 0
	while placed < CLUMPS and tries < CLUMPS * 24:
		tries += 1
		var z := rng.randf_range(Z_MIN, Z_MAX)
		var cx := _channel_x(z)
		var dc := absf(rng.randf_range(-1.0, 1.0)) * X_HALF
		# clear in the open channel, thick from the water's edge out to the fog
		var p := smoothstep(CHANNEL - 1.7, CHANNEL + 0.4, dc)
		# and much thicker close to the camera, where the reference has a wall of reeds
		var near := 1.0 + 0.9 * (1.0 - clampf(absf(z - 8.0) / 26.0, 0.0, 1.0))
		if rng.randf() > p * near * 0.8: continue
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		placed += 1
		var base := Vector3(x, maxf(_bed_height(x, z), water_y - 0.22) + 0.02, z)
		var n := rng.randi_range(9, 16)
		# one colour per clump, so a stand of reeds has a tone of its own
		var pal := rng.randf()
		var c0 := Color(0.030, 0.036, 0.017).lerp(Color(0.055, 0.058, 0.024), pal)
		var c1 := Color(0.145, 0.165, 0.072).lerp(Color(0.30, 0.27, 0.115), rng.randf())
		for b in n:
			var a := rng.randf_range(0.0, TAU)
			var off := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.0, 0.36)
			var h := rng.randf_range(0.90, 2.75)
			var w := rng.randf_range(0.013, 0.030)
			_add_blade(st, base + off, a, h, w, rng.randf_range(0.08, 0.55), rng.randf_range(-1.3, 1.3), c0, c1, 4)
	# dry margin grass: the reddish straw on the bank, which catches the low sun and frames the water
	var n_grass := 0
	var gtries := 0
	while n_grass < 900 and gtries < 40000:
		gtries += 1
		var z := rng.randf_range(Z_MIN, Z_MAX)
		var cx := _channel_x(z)
		var dc := rng.randf_range(0.0, 1.0) * X_HALF
		if dc < CHANNEL + 0.6: continue
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var hb := _bed_height(x, z)
		if hb < water_y + 0.02 or hb > water_y + 2.4: continue
		n_grass += 1
		var base := Vector3(x, hb - 0.03, z)
		var c0 := Color(0.075, 0.048, 0.026).lerp(Color(0.14, 0.085, 0.042), rng.randf())
		var c1 := Color(0.40, 0.26, 0.115).lerp(Color(0.62, 0.42, 0.19), rng.randf())
		for b in rng.randi_range(3, 7):
			var a := rng.randf_range(0.0, TAU)
			var bh := rng.randf_range(0.30, 0.95)
			_add_blade(st, base + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.15), a, bh,
					rng.randf_range(0.006, 0.014), rng.randf_range(0.35, 1.1), rng.randf_range(-0.9, 0.9), c0, c1, 3)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Reeds"
	mi.mesh = st.commit()
	var m := _blade_material(Color(1, 1, 1), false)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _blade_material(_tint: Color, textured: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BLADE_SHADER
	m.shader = sh
	m.set_shader_parameter("textured", textured)
	m.set_shader_parameter("player_pos", walker)
	m.set_shader_parameter("tip_glow", Color(1.0, 0.80, 0.44))
	if textured:
		m.set_shader_parameter("blade_tex", TEX.blade_atlas())
	blade_mats.append(m)
	return m

## The bulk of the marsh: crossed cards cut from the blade atlas. Cheap enough to ring the horizon.
func _build_cards() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var atlas := TEX.blade_atlas()
	for i in CARDS:
		var z := rng.randf_range(Z_MIN - 14.0, Z_MAX + 4.0)
		var cx := _channel_x(z)
		var dc := absf(rng.randf_range(-1.0, 1.0)) * (X_HALF + 10.0)
		if dc < CHANNEL + 0.3: continue
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var base := Vector3(x, maxf(_bed_height(x, z), water_y - 0.20), z)
		var q := rng.randi_range(0, 3)
		var u0 := (q % 2) * 0.5 + 0.012
		var u1 := (q % 2) * 0.5 + 0.488
		var v0 := (q / 2) * 0.5 + 0.006      # tip
		var v1 := (q / 2) * 0.5 + 0.494      # root
		var pal := rng.randf()
		var c0 := Color(0.085, 0.095, 0.045).lerp(Color(0.13, 0.135, 0.06), pal)
		var c1 := Color(0.38, 0.36, 0.17).lerp(Color(0.5, 0.44, 0.22), rng.randf())
		var n := rng.randi_range(2, 4)
		for b in n:
			var a := rng.randf_range(0.0, TAU) + b * 1.1
			var h := rng.randf_range(1.2, 2.4)
			var wdt := rng.randf_range(0.055, 0.105)
			var bend := rng.randf_range(0.1, 0.5)
			var side := Vector3(cos(a + PI * 0.5), 0.0, sin(a + PI * 0.5))
			var lean := Vector3(cos(a), 0.0, sin(a))
			var segs := 3
			var prev := []
			for s in range(segs + 1):
				var t := float(s) / segs
				var up := base + Vector3.UP * (h * t) + lean * (h * bend * t * t * 0.5)
				var ww := wdt * (1.0 - pow(t, 2.4) * 0.9) * 0.5
				var col := c0.lerp(c1, pow(t, 0.8))
				var p_l := up - side * ww
				var p_r := up + side * ww
				var vv := lerpf(v1, v0, t)
				if s > 0:
					var pl: Vector3 = prev[0]
					var pr: Vector3 = prev[1]
					var pv: float = prev[2]
					for e in [[[pl, Vector2(u0, pv)], [pr, Vector2(u1, pv)], [p_r, Vector2(u1, vv)]],
							[[pl, Vector2(u0, pv)], [p_r, Vector2(u1, vv)], [p_l, Vector2(u0, vv)]]]:
						for pair in e:
							st.set_color(col)
							st.set_uv(pair[1])
							st.set_uv2(Vector2(t, 0.0))
							st.add_vertex(pair[0])
				prev = [p_l, p_r, vv]
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cards"
	mi.mesh = st.commit()
	mi.material_override = _blade_material(Color(1, 1, 1), true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Cattails: a stiff stalk and the dark brown head. They read as punctuation in the reference.
func _build_cattails() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in CATTAILS:
		var z := rng.randf_range(Z_MIN, Z_MAX)
		var cx := _channel_x(z)
		var dc := rng.randf_range(CHANNEL - 1.2, X_HALF - 6.0)
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var base := Vector3(x, maxf(_bed_height(x, z), water_y - 0.20), z)
		var h := rng.randf_range(1.35, 2.15)
		var lean := rng.randf_range(-0.09, 0.09)
		var top := base + Vector3(lean * h, h, lean * 0.7 * h)
		# stalk
		_pole(st, base, top, 0.011, 4, Color(0.16, 0.17, 0.08), Color(0.30, 0.30, 0.14))
		# the head: a short fat capsule, very dark brown
		var hn := rng.randf_range(0.17, 0.27)
		var hd := rng.randf_range(0.030, 0.044)
		var hb := base.lerp(top, rng.randf_range(0.70, 0.80))
		var ht := hb + Vector3(0, hn, 0)
		_pole(st, hb, ht, hd, 6, Color(0.075, 0.048, 0.028), Color(0.115, 0.075, 0.042), true)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cattails"
	mi.mesh = st.commit()
	mi.material_override = _blade_material(Color(1, 1, 1), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A tapered tube between two points - stalks, heads, branches, logs.
func _pole(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, sides: int, c0: Color, c1: Color, round_ends := false) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var rings: Array = []
	if round_ends:
		rings = [[a, 0.15], [a.lerp(b, 0.06), 1.0], [a.lerp(b, 0.5), 1.05], [a.lerp(b, 0.94), 0.85], [b, 0.25]]
	else:
		rings = [[a, 1.0], [b, 0.72]]
	var prev: Array = []
	for ri in rings.size():
		var ring: Array = rings[ri]
		var c: Vector3 = ring[0]
		var rr: float = r0 * float(ring[1])
		var pts: Array = []
		for s in sides:
			var ang := TAU * s / sides
			pts.append(c + (u * cos(ang) + v * sin(ang)) * rr)
		if ri > 0:
			for s in sides:
				var s2 := (s + 1) % sides
				var col := c0.lerp(c1, float(ri) / rings.size())
				var tri := [[prev[s], prev[s2], pts[s2]], [prev[s], pts[s2], pts[s]]]
				for e in tri:
					for p in e:
						st.set_color(col)
						st.set_uv(Vector2(0, 0))
						st.set_uv2(Vector2(float(ri) / rings.size(), 0.0))
						st.add_vertex(p)
		prev = pts

## Sedge heads: pale straw tussocks on a stem, the light-catching accents of the marsh.
func _build_sedges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in SEDGES:
		var z := rng.randf_range(Z_MIN, Z_MAX)
		var cx := _channel_x(z)
		var dc := rng.randf_range(CHANNEL - 0.5, X_HALF - 8.0)
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var base := Vector3(x, maxf(_bed_height(x, z), water_y - 0.20), z)
		var h := rng.randf_range(0.85, 1.45)
		var top := base + Vector3(rng.randf_range(-0.1, 0.1) * h, h, rng.randf_range(-0.1, 0.1) * h)
		_pole(st, base, top, 0.008, 3, Color(0.20, 0.19, 0.10), Color(0.36, 0.32, 0.16))
		var c0 := Color(0.62, 0.52, 0.28)
		var c1 := Color(0.86, 0.74, 0.44)
		var n := rng.randi_range(9, 15)
		for k in n:
			var a := TAU * k / n + rng.randf_range(-0.2, 0.2)
			var len := rng.randf_range(0.16, 0.30)
			_add_blade(st, top, a, len, 0.005, rng.randf_range(1.1, 1.9), 0.0, c0, c1, 2)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Sedges"
	mi.mesh = st.commit()
	mi.material_override = _blade_material(Color(1, 1, 1), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_lilies() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in LILIES:
		var z := rng.randf_range(Z_MIN + 20.0, Z_MAX - 1.0)
		var cx := _channel_x(z)
		var x := cx + rng.randf_range(-3.4, 3.4)
		var c := Vector3(x, water_y + 0.012, z)
		var r := rng.randf_range(0.10, 0.26)
		var seg := 9
		var notch := rng.randf_range(0.35, 1.0)
		var col := Color(0.36, 0.36, 0.20).lerp(Color(0.52, 0.50, 0.28), rng.randf())
		for s in seg:
			var a0 := TAU * s / seg + notch
			var a1 := TAU * (s + 1) / seg + notch
			var tri := [[c, Vector2(0.5, 0.5)],
					[c + Vector3(cos(a0), 0, sin(a0)) * r, Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)],
					[c + Vector3(cos(a1), 0, sin(a1)) * r, Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)]]
			for p in tri:
				st.set_normal(Vector3.UP)
				st.set_color(col)
				st.set_uv(p[1])
				st.add_vertex(p[0])
	var mi := MeshInstance3D.new()
	mi.name = "Lilies"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BLADE_SHADER
	m.shader = sh
	m.set_shader_parameter("textured", false)
	m.set_shader_parameter("player_pos", walker)
	m.set_shader_parameter("lit", 1.15)
	m.set_shader_parameter("wind_strength", 0.012)
	mi.material_override = m
	blade_mats.append(m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 << 1
	add_child(mi)

# --------------------------------------------------------------------------------------------- trees
## A crossed pair of leaf cards, small enough that a tree reads as dappled light rather than as a balloon.
func _leaf_card(st: SurfaceTool, at: Vector3, size: float, col: Color) -> void:
	for k in 2:
		var ang := k * PI * 0.5 + 0.35
		var side := Vector3(cos(ang), 0, sin(ang)) * size * 0.5
		var q := [at - side - Vector3(0, size * 0.45, 0), at + side - Vector3(0, size * 0.45, 0),
				at + side + Vector3(0, size * 0.45, 0), at - side + Vector3(0, size * 0.45, 0)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for idx in tri:
				st.set_uv(uv[idx])
				st.set_uv2(Vector2(0.8, 0))
				st.set_color(col)
				st.add_vertex(q[idx])

## A curtain of moss hanging from a branch point.
func _moss_card(st: SurfaceTool, at: Vector3, length: float, width: float) -> void:
	for k in 2:
		var ang := k * PI * 0.5 + 0.2
		var side := Vector3(cos(ang), 0, sin(ang)) * width * 0.5
		var q := [at - side, at + side, at + side + Vector3(0, -length, 0), at - side + Vector3(0, -length, 0)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for idx in tri:
				st.set_uv(uv[idx])
				st.set_uv2(Vector2(0.9, 0))
				st.set_color(Color(0.28, 0.30, 0.21))
				st.add_vertex(q[idx])

func _build_trees() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var moss_st := SurfaceTool.new()
	moss_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_tex := TEX.leaf_cluster()
	var moss_tex := TEX.moss()
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	for i in TREES:
		var z := rng.randf_range(Z_MIN, Z_MAX - 2.0)
		var cx := _channel_x(z)
		var dc := rng.randf_range(CHANNEL + 0.4, 15.0)
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var base := Vector3(x, minf(_bed_height(x, z), water_y - 0.15), z)
		var h := rng.randf_range(7.0, 13.5)
		var lean := Vector3(rng.randf_range(-0.09, 0.09), 0.0, rng.randf_range(-0.09, 0.09))
		var top := base + Vector3(0, h, 0) + lean * h
		var r0 := rng.randf_range(0.09, 0.19)
		_pole(st, base, top, r0, 7, Color(0.050, 0.042, 0.036), Color(0.105, 0.090, 0.078))
		# a thin drowned tree is mostly fine branches: the silhouette against the haze is a filigree
		var nb := rng.randi_range(6, 11)
		for b in nb:
			var t := rng.randf_range(0.34, 0.97)
			var from := base.lerp(top, t)
			var a := rng.randf_range(0.0, TAU)
			var len := rng.randf_range(1.2, 4.4) * (1.15 - t * 0.55)
			var dir := Vector3(cos(a), rng.randf_range(0.05, 0.70), sin(a)).normalized()
			var to := from + dir * len
			var br := r0 * rng.randf_range(0.16, 0.34)
			_pole(st, from, to, br, 5, Color(0.050, 0.043, 0.037), Color(0.100, 0.086, 0.074))
			# twigs: two or three off each branch, so nothing is a bare stick
			var ntw := rng.randi_range(2, 4)
			for w in ntw:
				var fw := from.lerp(to, rng.randf_range(0.45, 1.0))
				var aw := a + rng.randf_range(-1.5, 1.5)
				var dw := Vector3(cos(aw), rng.randf_range(-0.1, 0.55), sin(aw)).normalized()
				var tw := fw + dw * rng.randf_range(0.5, 1.7)
				_pole(st, fw, tw, br * rng.randf_range(0.3, 0.5), 4, Color(0.048, 0.041, 0.035), Color(0.090, 0.078, 0.066))
				if rng.randf() < 0.55:
					_leaf_card(leaf_st, tw, rng.randf_range(0.45, 1.05), Color(0.095, 0.108, 0.056).lerp(Color(0.19, 0.185, 0.098), rng.randf()))
				# moss drapes in long, soft curtains - one of the strongest notes in the reference
				if rng.randf() < 0.7:
					_moss_card(moss_st, tw, rng.randf_range(0.9, 2.6), rng.randf_range(0.35, 0.95))
			if rng.randf() < 0.5:
				_leaf_card(leaf_st, to, rng.randf_range(0.7, 1.6), Color(0.10, 0.115, 0.058).lerp(Color(0.20, 0.19, 0.10), rng.randf()))
			_moss_card(moss_st, from.lerp(to, rng.randf_range(0.3, 0.95)), rng.randf_range(1.0, 2.4), rng.randf_range(0.4, 0.9))
	st.generate_normals()
	var bark := MeshInstance3D.new()
	bark.name = "Trunks"
	bark.mesh = st.commit()
	bark.material_override = _blade_material(Color(1, 1, 1), false)
	bark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bark)

	moss_st.generate_normals()
	var moss := MeshInstance3D.new()
	moss.name = "Moss"
	moss.mesh = moss_st.commit()
	var mm := _blade_material(Color(1, 1, 1), true)
	mm.set_shader_parameter("blade_tex", moss_tex)
	mm.set_shader_parameter("wind_strength", 0.02)
	mm.set_shader_parameter("alpha_cut", 0.30)
	moss.material_override = mm
	moss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moss)

	leaf_st.generate_normals()
	var leaves := MeshInstance3D.new()
	leaves.name = "Leaves"
	leaves.mesh = leaf_st.commit()
	var lm := _blade_material(Color(1, 1, 1), true)
	lm.set_shader_parameter("blade_tex", leaf_tex)
	lm.set_shader_parameter("wind_strength", 0.04)
	lm.set_shader_parameter("alpha_cut", 0.32)
	lm.set_shader_parameter("lit", 0.95)
	leaves.material_override = lm
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaves)

# --------------------------------------------------------------------------------------------- margins
## The things that make a shore look like a shore rather than a ramp: rocks half in the water, sunken
## logs, and the roots of the drowned trees crawling down into the mud.
func _build_margins() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	# rocks at the waterline
	for i in 70:
		var z := rng.randf_range(Z_MIN, Z_MAX)
		var cx := _channel_x(z)
		var dc := rng.randf_range(CHANNEL - 0.8, CHANNEL + 7.0)
		var x := cx + dc * (-1.0 if rng.randf() < 0.5 else 1.0)
		var r := rng.randf_range(0.16, 0.60)
		var y := _bed_height(x, z) - r * 0.35
		var c0 := Color(0.085, 0.080, 0.070).lerp(Color(0.16, 0.145, 0.125), rng.randf())
		_rock(st, Vector3(x, y, z), Vector3(r, r * rng.randf_range(0.45, 0.8), r * rng.randf_range(0.7, 1.2)), c0, rng)
	# sunken logs lying out into the channel
	for i in 9:
		var z := rng.randf_range(Z_MIN + 6.0, Z_MAX - 4.0)
		var cx := _channel_x(z)
		var x := cx + rng.randf_range(CHANNEL - 2.2, CHANNEL + 4.0) * (-1.0 if rng.randf() < 0.5 else 1.0)
		var a := rng.randf_range(0.0, TAU)
		var ln := rng.randf_range(3.0, 8.0)
		var p0 := Vector3(x, water_y - 0.12, z)
		var p1 := p0 + Vector3(cos(a), rng.randf_range(-0.03, 0.05), sin(a)) * ln
		_pole(st, p0, p1, rng.randf_range(0.12, 0.25), 7, Color(0.055, 0.042, 0.030), Color(0.11, 0.085, 0.062))
		# a couple of broken limbs sticking up
		for k in rng.randi_range(1, 3):
			var f := p0.lerp(p1, rng.randf_range(0.2, 0.85))
			_pole(st, f, f + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.25, 0.9), rng.randf_range(-0.6, 0.6)),
				0.05, 4, Color(0.06, 0.048, 0.034), Color(0.10, 0.08, 0.058), true)
	# roots: a splay of them at the foot of every drowned tree
	var trng := RandomNumberGenerator.new()
	trng.seed = 53
	for i in TREES:
		var z := trng.randf_range(Z_MIN, Z_MAX - 2.0)
		var cx := _channel_x(z)
		var dc := trng.randf_range(CHANNEL + 0.4, 15.0)
		var x := cx + dc * (-1.0 if trng.randf() < 0.5 else 1.0)
		var base := Vector3(x, minf(_bed_height(x, z), water_y - 0.15), z)
		trng.randf_range(0.09, 0.19); trng.randf_range(7.0, 13.5)
		trng.randf_range(-0.09, 0.09); trng.randf_range(-0.09, 0.09)
		for k in trng.randi_range(3, 6):
			var a := trng.randf_range(0.0, TAU)
			var out := Vector3(cos(a), 0, sin(a))
			var mid := base + out * trng.randf_range(0.5, 1.3) + Vector3(0, 0.18, 0)
			var tip := base + out * trng.randf_range(1.3, 2.6) + Vector3(0, -0.18, 0)
			_pole(st, base + Vector3(0, 0.25, 0), mid, trng.randf_range(0.05, 0.11), 4, Color(0.055, 0.045, 0.033), Color(0.10, 0.082, 0.060))
			_pole(st, mid, tip, trng.randf_range(0.035, 0.07), 4, Color(0.055, 0.045, 0.033), Color(0.095, 0.078, 0.058))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Margins"
	mi.mesh = st.commit()
	var m := _blade_material(Color(1, 1, 1), false)
	m.set_shader_parameter("wind_strength", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A lumpy rock: a squashed, jittered blob of triangles.
func _rock(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var seg := 7
	var rings := [[-0.5, 0.35], [-0.15, 0.92], [0.25, 1.0], [0.5, 0.55]]
	var prev: Array = []
	for ri in rings.size():
		var r: float = rings[ri][0]
		var w: float = rings[ri][1]
		var pts: Array = []
		for s in seg:
			var ang := TAU * s / seg
			var j := 0.82 + rng.randf() * 0.36
			pts.append(at + Vector3(cos(ang) * size.x * w * j, r * size.y, sin(ang) * size.z * w * j))
		if ri > 0:
			for s in seg:
				var s2 := (s + 1) % seg
				for tri in [[prev[s], prev[s2], pts[s2]], [prev[s], pts[s2], pts[s]]]:
					for p in tri:
						st.set_color(col * (0.85 + rng.randf() * 0.3))
						st.set_uv(Vector2(0, 0))
						st.set_uv2(Vector2(0.0, 0.0))
						st.add_vertex(p)
		prev = pts

# --------------------------------------------------------------------------------------------- fx
## Mist lying on the water in bands, which is what gives the reference its depth layering.
func _build_mist() -> void:
	var tex := TEX.mist()
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for i in MISTS:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = 0.001
		sp.no_depth_test = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.90, 0.74, 1.0);
uniform float strength = 0.10;
uniform sampler2D card : filter_linear, repeat_disable;
void fragment() {
	vec4 t = texture(card, UV);
	ALBEDO = tint.rgb;
	ALPHA = t.a * strength;
}"""
		m.shader = sh
		m.set_shader_parameter("tint", Color(1.0, 0.90, 0.74))
		m.set_shader_parameter("strength", rng.randf_range(0.045, 0.085))
		m.set_shader_parameter("card", tex)
		sp.material_override = m
		var z := rng.randf_range(Z_MIN + 4.0, Z_MAX - 20.0)
		sp.position = Vector3(_channel_x(z) + rng.randf_range(-10.0, 10.0), rng.randf_range(0.22, 0.62), z)
		var w := rng.randf_range(22.0, 52.0)
		# pixel_size 0.001 means one texture pixel is 1 mm, so the scale below is the size in metres
		sp.scale = Vector3(w, w * 0.10, 1.0)
		add_child(sp)

## The sun's halo, drawn as a big soft billboard out at the sky. The sky shader does most of it; this adds
## the bloom that the Compatibility renderer's glow leaves out.
func _build_halo() -> void:
	var tex := TEX.glow_soft()
	var core := TEX.sun()
	_halo_sprite("SunBloom", tex, 780.0, Color(1.0, 0.84, 0.58), 0.17, 1.5)
	_halo_sprite("SunCore", core, 132.0, Color(1.0, 0.97, 0.90), 1.0, 3.6)

func _halo_sprite(n: String, tex: Texture2D, size: float, tint: Color, strength: float, gain := 1.0) -> void:
	var sp := Sprite3D.new()
	sp.name = n
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.transparent = true
	sp.pixel_size = 0.001
	sp.position = to_sun * 260.0 + Vector3(0, water_y, 0)
	sp.scale = Vector3(size, size, 1)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.55;
uniform float gain = 1.0;
uniform sampler2D card : filter_linear, repeat_disable;
void fragment() {
	vec4 t = texture(card, UV);
	ALBEDO = tint.rgb * gain;
	ALPHA = t.a * strength;
}"""
	m.shader = sh
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("card", tex)
	sp.material_override = m
	sp.layers = 1 << 2
	add_child(sp)

## A vignette over the frame. The reference is graded like a lens: the corners fall away and the eye is
## pushed to the pale water in the middle.
func _build_vignette() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 2
	add_child(cl)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.50;
uniform float inner = 0.42;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 p = SCREEN_UV - vec2(0.5);
	float d = length(vec2(p.x * 1.10, p.y * 1.18));
	float v = smoothstep(inner, 1.02, d);
	c *= 1.0 - v * strength;
	c *= mix(vec3(1.0), vec3(1.03, 0.99, 0.94), v * 0.8);
	COLOR = vec4(c, 1.0);
}"""
	m.shader = sh
	r.material = m
	cl.add_child(r)

# --------------------------------------------------------------------------------------------- reflection
## A small mirrored camera under the waterline. The marsh is only half a metre deep, so the reflection of a
## 2 m reed cannot be real geometry: this renders the world from below the surface into a 320 px target and
## the water shader samples it. Cheap, and it blurs the thin trunks into the vertical streaks of the reference.
func _build_reflection() -> void:
	refl_vp = SubViewport.new()
	refl_vp.name = "Reflection"
	refl_vp.size = Vector2i(320, 180)
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refl_vp.transparent_bg = false
	refl_vp.msaa_3d = Viewport.MSAA_DISABLED
	refl_vp.own_world_3d = false
	refl_vp.handle_input_locally = false
	add_child(refl_vp)
	refl_cam = Camera3D.new()
	refl_cam.fov = cam.fov
	refl_cam.near = cam.near
	refl_cam.far = cam.far
	refl_cam.cull_mask = 1              # layer 1 only: nothing under the surface, no screen effects
	refl_vp.add_child(refl_cam)
	refl_cam.current = true
	water_mat.set_shader_parameter("refl_tex", refl_vp.get_texture())

func _process(delta: float) -> void:
	_t += delta
	_mirror_camera()
	for m in blade_mats:
		m.set_shader_parameter("player_pos", walker)

## Reflect the camera through the water plane. Reflecting every axis flips the handedness (triangles would
## cull inside-out), so the right axis is negated again and the shader samples the texture mirrored in x.
func _mirror_camera() -> void:
	if refl_cam == null: return
	var t := cam.global_transform
	var b := t.basis
	var right := Vector3(-b.x.x, b.x.y, -b.x.z)
	var up := Vector3(b.y.x, -b.y.y, b.y.z)
	var back := Vector3(b.z.x, -b.z.y, b.z.z)
	var o := t.origin
	o.y = 2.0 * water_y - o.y
	refl_cam.global_transform = Transform3D(Basis(right, up, back), o)
	refl_cam.fov = cam.fov
	var vs := get_viewport().get_visible_rect().size
	if vs.y > 0.0:
		var h := int(round(320.0 * vs.y / vs.x))
		if refl_vp.size != Vector2i(320, h):
			refl_vp.size = Vector2i(320, maxi(h, 60))

# --------------------------------------------------------------------------------------------- shot hooks
func _m(k: String, d: String) -> String:
	return str(get_meta(k, d))

func _shot_setup() -> void:
	var p := _m("pos", "0.6,9.0").split(",")
	cam.position = Vector3(float(p[0]), float(_m("eye", "1.42")), float(p[1]))
	cam.rotation_degrees = Vector3(float(_m("pitch", "-2")), float(_m("yaw", "0")), 0.0)
	cam.fov = float(_m("fov", "45"))
	if _m("az", "") != "":
		_aim_sun(float(_m("az", "26")), float(_m("el", "8.5")))
	_build_mist_tune(float(_m("mist", "1.0")))
	walker = cam.position + Vector3(0, -1.0, float(_m("push", "0")))
	if _m("inreeds", "") == "1":
		walker = cam.position + Vector3(0, -1.0, 0)
	# warm grade strength, for comparing against the reference
	var mood := float(_m("mood", "1.0"))
	env.fog_density = lerpf(0.010, 0.0135, mood)
	env.adjustment_saturation = lerpf(0.9, 1.08, mood)
	var gl := float(_m("glow", "1.0"))
	env.glow_enabled = gl > 0.001
	env.glow_intensity = 0.45 * gl
	env.tonemap_exposure = float(_m("expo", "1.12"))
	print("[marsh_art] shot cv=(%.2f,%.2f) yaw=%.0f pitch=%.0f" % [cam.position.x, cam.position.z, cam.rotation_degrees.y, cam.rotation_degrees.x])

func _build_mist_tune(k: float) -> void:
	for c in get_children():
		if c is Sprite3D and c.name != "SunHalo":
			(c.material_override as ShaderMaterial).set_shader_parameter("strength", 0.10 * k)
