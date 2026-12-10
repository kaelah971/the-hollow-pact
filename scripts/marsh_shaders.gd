extends RefCounted
## The marsh shaders in one place, so the standalone art scene and the forest cannot drift apart.
## Every material in scripts/swamp.gd and scripts/marsh_art.gd builds from these.

const WATER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
uniform sampler2D refl_tex : filter_linear, repeat_disable;
uniform vec4 silt : source_color = vec4(0.125, 0.100, 0.072, 1.0);
uniform vec4 silt_deep : source_color = vec4(0.042, 0.036, 0.028, 1.0);
uniform vec3 to_sun = vec3(0.4, 0.16, -0.9);
uniform vec4 sun_col : source_color = vec4(1.0, 0.85, 0.60, 1.0);
uniform float refl_distort = 0.0062;
uniform float chop = 1.0;
uniform float dim = 1.0;
uniform float murk_mix = 0.0;
varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The surface slope, not a height: real water reads as many small waves travelling in different
// directions. Four octaves from ~2 m down to ~10 cm, each drifting at its own speed.
vec2 slopes(vec2 p, float t) {
	vec2 s = vec2(0.0);
	s += vec2(sin(p.x * 1.90 + p.y * 0.45 + t * 1.05), cos(p.y * 2.30 - p.x * 0.30 + t * 0.85)) * 0.078;
	s += vec2(sin(p.x * 4.70 - p.y * 2.90 + t * 1.60), cos(p.x * 3.70 + p.y * 5.30 - t * 1.40)) * 0.046;
	s += vec2(sin(p.x * 11.3 + p.y * 8.10 - t * 2.30), cos(p.x * 9.10 - p.y * 12.7 + t * 2.05)) * 0.015;
	s += vec2(sin(p.x * 23.0 - p.y * 19.0 + t * 3.30), cos(p.x * 21.0 + p.y * 26.0 - t * 2.90)) * 0.0075;
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.5 + TIME * 0.7) * sin(wpos.z * 0.42 - TIME * 0.5) * 0.008;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	// the chop flattens with distance, otherwise the far water aliases into noise
	float near = 1.0 / (1.0 + length(CAMERA_POSITION_WORLD.xz - p) * 0.022);
	float amp = mix(0.55, 1.0, near) * chop;
	vec2 sl = slopes(p, t) * amp;
	sl += slopes(p * 1.73 + 11.0, t * 0.71) * amp * 0.34;
	vec3 N = normalize(vec3(-sl.x, 1.0, -sl.y));

	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	// Schlick: a mirror at grazing angles, the silt almost bare when you look straight down
	float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

	// the mirrored camera draws upside down, so the texture is sampled mirrored in x
	vec2 suv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
	vec2 d = N.xz * refl_distort;
	vec3 refl = texture(refl_tex, clamp(suv + d, vec2(0.001), vec2(0.999))).rgb;
	// a second tap a hair lower stretches the tall reflections towards the viewer
	refl = mix(refl, texture(refl_tex, clamp(suv + d + vec2(0.0, 0.004), vec2(0.001), vec2(0.999))).rgb, 0.16);

	float m = vn(p * 0.20 + vec2(t * 0.02, -t * 0.05));
	vec3 bedc = mix(silt_deep.rgb, silt.rgb, m * 0.75 + 0.25 * vn(p * 0.85));
	// the sky it mirrors is not quite this warm: a touch of cool keeps the water from going sepia
	refl *= vec3(0.90, 0.96, 1.05);
	vec3 col = mix(bedc, refl, clamp(fres * 1.02 + murk_mix + 0.03, 0.0, 0.985));

	// the sun on the water: a few sharp sparkles riding the chop, and a weak broad sheen under them
	vec3 H = normalize(V + normalize(to_sun));
	float ndh = max(dot(N, H), 0.0);
	float sparkle = pow(ndh, 1500.0) * 4.2;
	float sheen = pow(ndh, 70.0) * 0.075;
	col += sun_col.rgb * (sparkle + sheen);

	ALBEDO = col * dim;
}"

const BLADE := "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 player_pos;
uniform float push_radius = 1.6;
uniform float push_strength = 0.85;
uniform float wind_strength = 0.05;
uniform vec4 tip_glow : source_color = vec4(1.0, 0.82, 0.46, 1.0);
uniform sampler2D blade_tex : source_color, filter_linear_mipmap;
uniform bool textured = false;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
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
	vec3 base = COLOR.rgb * tint.rgb;
	float t = hgt;
	if (textured) {
		vec4 tex = texture(blade_tex, UV);
		base *= 0.62 + 0.72 * tex.r;
		base *= mix(1.0, 1.25, t);
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	}
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	base += tip_glow.rgb * rim * pow(t, 1.4) * 0.05 * lit;
	ALBEDO = base * lit;
	ROUGHNESS = 0.93;
	// thin leaves transmit light; a trunk does not, so scale the glow by what the surface already is
	BACKLIGHT = (base * 0.9 + 0.05) * tip_glow.rgb;
}"

const BED := "shader_type spatial;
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
	float l = smoothstep(0.55, 0.95, vn(wp.xz * 1.6 + 11.0)) * smoothstep(0.15, 0.7, up);
	c = mix(c, litter.rgb * (0.8 + n * 0.5), l * 0.55);
	ALBEDO = c;
	ROUGHNESS = 0.96;
}"
