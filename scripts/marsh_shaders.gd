extends RefCounted
## The marsh shaders in one place, so the standalone art scene and the forest cannot drift apart.
## Every material in scripts/swamp.gd and scripts/marsh_art.gd builds from these.

const WATER := "shader_type spatial;
// transparent, because a river shows its bed: the shallow margins are see-through and the channel is not
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D refl_tex : filter_linear, repeat_disable;
uniform sampler2D water_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 silt : source_color = vec4(0.195, 0.160, 0.118, 1.0);
uniform vec4 silt_deep : source_color = vec4(0.080, 0.068, 0.052, 1.0);
uniform vec4 shallow_tint : source_color = vec4(0.34, 0.30, 0.20, 1.0);
uniform vec3 to_sun = vec3(0.4, 0.16, -0.9);
uniform vec4 sun_col : source_color = vec4(1.0, 0.85, 0.60, 1.0);
uniform float refl_distort = 0.017;
uniform float nor_scale = 1.25;
uniform float chop = 1.0;
uniform float dim = 1.0;
uniform float murk = 1.0;          // how quickly water stops being see-through
uniform vec2 flow_dir = vec2(0.14, -1.0);   // the river runs north-south through the marsh
uniform float flow_speed = 0.85;            // metres per second downstream
varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.5 + TIME * 0.7) * sin(wpos.z * 0.42 - TIME * 0.5) * 0.008;
}

// three copies of the baked spectrum, each at its own scale and drifting at its own speed
vec2 surface_slope(vec2 p, float t, float near) {
	// the whole surface is carried downstream, and the layers are stretched along the current, so the
	// chop reads as water moving past rather than a still sheet with noise on it
	vec2 f = normalize(flow_dir);
	vec2 fp = p - f * (t * flow_speed);
	vec2 stretch = vec2(1.0 - abs(f.x) * 0.45, 1.0 - abs(f.y) * 0.45);
	vec3 a = texture(water_nor, fp * 0.085 * stretch + vec2(t * 0.0130, t * 0.0080)).xyz * 2.0 - 1.0;
	vec3 b = texture(water_nor, fp * 0.205 * stretch + vec2(-t * 0.0190, t * 0.0120)).xyz * 2.0 - 1.0;
	vec3 c = texture(water_nor, fp * 0.470 * stretch + vec2(t * 0.0300, -t * 0.0240)).xyz * 2.0 - 1.0;
	// the finest layer fades out with distance, otherwise it aliases into noise
	return a.xy + b.xy * 0.58 + c.xy * (0.34 * near);
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float near = 1.0 / (1.0 + length(CAMERA_POSITION_WORLD.xz - p) * 0.045);

	vec2 slope = surface_slope(p, t, near) * chop;
	// one long low swell underneath, so the surface is never perfectly flat
	slope += vec2(sin(p.x * 0.42 + t * 0.23), cos(p.y * 0.37 - t * 0.19)) * 0.035;
	vec3 N = normalize(vec3(slope.x * nor_scale, 1.0, slope.y * nor_scale));

	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	// real water is strongly reflective well before grazing: Schlick, with the usual nudge upward that
	// every water shader needs, or the surface reads as wet mud until you are almost lying on it
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 4.6);

	// --- how deep is the water here? the depth buffer knows
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
	view.xyz /= view.w;
	float thickness = max(-view.z - (-VERTEX.z), 0.0);
	float deep = clamp(thickness * murk * 1.8, 0.0, 1.0);

	// --- the mirror
	vec2 suv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);      // the mirror camera renders flipped in x
	vec2 d = N.xz * refl_distort;
	vec3 refl = texture(refl_tex, clamp(suv + d, vec2(0.001), vec2(0.999))).rgb;
	refl = mix(refl, texture(refl_tex, clamp(suv + d + vec2(0.0, 0.004), vec2(0.001), vec2(0.999))).rgb, 0.16);
	refl *= vec3(0.78, 0.84, 0.96);                       // darker and cooler: what it mirrors is not this bright

	// --- what is under it
	vec3 bed = mix(silt_deep.rgb, silt.rgb, vn(p * 0.22));
	vec3 body = mix(shallow_tint.rgb, bed, deep);

	vec3 col = mix(body, refl, clamp(fres * 1.15 + 0.03, 0.0, 0.97));

	// --- the sun on it
	vec3 H = normalize(V + normalize(to_sun));
	float ndh = max(dot(N, H), 0.0);
	col += sun_col.rgb * (pow(ndh, 1500.0) * 1.3 + pow(ndh, 70.0) * 0.11);

	// shallow water is clear at the edges, the channel is opaque
	ALPHA = clamp(mix(0.62, 0.97, deep) + fres * 0.45, 0.0, 0.99);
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
