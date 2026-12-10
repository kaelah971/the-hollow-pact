extends RefCounted
## Bakes a tileable water-surface normal map on the GPU at load.
##
## The old surface was four summed sines, and that is what made it read as CG: a handful of fixed
## frequencies produce a repeating, axis-aligned pattern. Real water is a spectrum - hundreds of waves
## running in every direction at every scale. This bakes 72 of them into a normal map once, so the water
## shader gets real surface data instead of an equation.
##
## Every wave has an integer number of cycles across the tile in x and y, so the result tiles seamlessly.
## Amplitudes follow a power law of the wave number, which is what gives that mix of long swell and fine
## capillary chop.

const SIZE := 512
const WAVES := 128

const BAKE_SHADER := "shader_type canvas_item;
uniform int waves = 128;
uniform float slope_scale = 1.0;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	vec2 dh = vec2(0.0);
	float norm = 0.0;
	for (int i = 0; i < 160; i++) {
		if (i >= waves) break;
		float fi = float(i);
		// a wide band of wave numbers, biased towards the long ones: 2 cycles per tile up to ~48
		float f = 2.0 + 46.0 * pow(hash(fi * 1.7 + 0.3), 1.6);
		float ang = hash(fi * 3.1 + 5.0) * 6.28318;
		// integer wave numbers keep the tile seamless
		float fx = floor(f * cos(ang) + 0.5);
		float fy = floor(f * sin(ang) + 0.5);
		if (abs(fx) < 1.0 && abs(fy) < 1.0) { fx = 1.0; }
		float fm = sqrt(fx * fx + fy * fy);
		// the slope spectrum: nearly flat across the band, so every scale contributes
		float s = pow(fm, -0.35);
		float ph = hash(fi * 7.3 + 2.0) * 6.28318;
		float d = 6.28318 * (fx * uv.x + fy * uv.y) + ph;
		dh += (vec2(fx, fy) / fm) * (s * cos(d));
		norm += s * s;
	}
	// normalise so the map has a usable RMS slope whatever the wave count
	dh /= max(sqrt(norm), 0.0001);
	vec3 n = normalize(vec3(-dh.x * slope_scale, 1.0, -dh.y * slope_scale));
	COLOR = vec4(n * 0.5 + 0.5, 1.0);
}"

## A tileable cloud deck for the sky. Without it the sky is a smooth gradient, the river mirrors that
## gradient, and the water reads as a flat board however good the water shader is.
const CLOUD_SHADER := "shader_type canvas_item;
uniform float scale = 6.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// periodic value noise, so the deck wraps without a seam across the sky dome
float vn_periodic(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(mod(i, period));
	float b = hash(mod(i + vec2(1.0, 0.0), period));
	float c = hash(mod(i + vec2(0.0, 1.0), period));
	float d = hash(mod(i + vec2(1.0, 1.0), period));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, float period) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += vn_periodic(p, period) * amp;
		p *= 2.0;
		period *= 2.0;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float n = fbm(uv * scale, scale);
	// a broken deck rather than an overcast: sharpened mid-tones leave gaps of clear sky
	float a = smoothstep(0.44, 0.80, n);
	a *= smoothstep(0.0, 0.10, uv.y) * (1.0 - smoothstep(0.72, 1.0, uv.y));
	COLOR = vec4(1.0, 1.0, 1.0, clamp(a, 0.0, 1.0));
}"

## Bake the cloud deck once and hand back a mipmapped texture.
static func bake_clouds(host: Node) -> Texture2D:
	var vp := SubViewport.new()
	vp.name = "CloudBake"
	vp.size = Vector2i(512, 256)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	var cr := ColorRect.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CLOUD_SHADER
	m.shader = sh
	cr.material = m
	vp.add_child(cr)
	host.add_child(vp)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Render the map once and hand back a mipmapped texture. Await it: it takes two frames of a throwaway
## viewport, then the viewport is freed.
static func bake(host: Node, slope_scale := 1.0) -> Texture2D:
	var vp := SubViewport.new()
	vp.name = "WaterNormalBake"
	vp.size = Vector2i(SIZE, SIZE)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.gui_disable_input = true
	var cr := ColorRect.new()
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BAKE_SHADER
	m.shader = sh
	m.set_shader_parameter("waves", WAVES)
	m.set_shader_parameter("slope_scale", slope_scale)
	cr.material = m
	vp.add_child(cr)
	host.add_child(vp)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	return tex
