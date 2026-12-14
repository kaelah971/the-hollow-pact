class_name CombatVFX
extends RefCounted
## Real-time 3D combat & fire VFX driven by high-res fal-generated flame, slash-arc, and impact-burst textures.
## WebGL2 (Compatibility renderer) safe: additive shaders, lightweight crossed ribbons, and pooled short-lived bursts.

const FIRE_TEX_PATH := "res://assets/vfx/vfx_fire_flame.png"
const SLASH_TEX_PATH := "res://assets/vfx/vfx_slash_arc.png"
const IMPACT_TEX_PATH := "res://assets/vfx/vfx_impact_burst.png"

const BLADE_FLAME_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

uniform sampler2D flame_tex : source_color, repeat_enable;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float scroll_speed = 2.6;
uniform vec3 tint_hot : source_color = vec3(1.0, 0.85, 0.35);
uniform vec3 tint_deep : source_color = vec3(1.0, 0.28, 0.04);

void vertex() {
	// Subtle heat flutter along the blade length (UV.y = 0 near crossguard, 1 near tip)
	float wave = sin(TIME * 11.0 + VERTEX.y * 14.0) * 0.016 * (1.0 - UV.y * 0.4);
	VERTEX.x += wave;
	VERTEX.z += cos(TIME * 9.0 + VERTEX.y * 12.0) * 0.012;
}

void fragment() {
	vec2 uv1 = vec2(UV.x, fract(UV.y * 1.15 + TIME * scroll_speed));
	vec2 uv2 = vec2(1.0 - UV.x, fract(UV.y * 1.6 + TIME * (scroll_speed * 1.38) + 0.37));
	vec3 f1 = texture(flame_tex, uv1).rgb;
	vec3 f2 = texture(flame_tex, uv2).rgb;
	vec3 f = max(f1, f2 * 0.85);
	float lum = dot(f, vec3(0.3, 0.59, 0.11));
	// Softly taper edges horizontally and at the guard/tip ends
	float edge_x = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	float edge_y = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.82, UV.y);
	float mask = smoothstep(0.08, 0.55, lum) * edge_x * edge_y;
	vec3 col = mix(tint_deep, tint_hot, clamp(lum * 1.4, 0.0, 1.0));
	ALBEDO = col * f * intensity * mask * 2.2;
	ALPHA = clamp(mask * intensity, 0.0, 1.0);
}
"""

const SLASH_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

uniform sampler2D slash_tex : source_color;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 tex = texture(slash_tex, UV).rgb;
	float lum = dot(tex, vec3(0.3, 0.59, 0.11));
	// Sweep reveal from leading edge across the crescent arc
	float head = smoothstep(progress - 0.55, progress, UV.x) * smoothstep(progress + 0.12, progress - 0.02, UV.x - 0.12);
	float reveal = smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.55, 1.0, progress));
	float mask = smoothstep(0.05, 0.4, lum) * fade * clamp(head + reveal * 0.75, 0.0, 1.0);
	ALBEDO = tex * vec3(1.55, 1.15, 0.85) * mask * 2.4;
	ALPHA = clamp(mask, 0.0, 1.0);
}
"""

const BREATH_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

uniform sampler2D flame_tex : source_color, repeat_enable;
uniform float power : hint_range(0.0, 2.0) = 1.0;
uniform float scroll_speed = 4.2;

void vertex() {
	// Turbulent billow expanding toward the far end of the fire jet (UV.y = 0 at jaws, 1 at far tip)
	float spread = UV.y * UV.y;
	float wob = sin(TIME * 18.0 - UV.y * 12.0 + VERTEX.x * 4.0) * 0.16 * spread;
	VERTEX.x += wob;
	VERTEX.y += cos(TIME * 15.0 - UV.y * 10.0) * 0.12 * spread;
}

void fragment() {
	vec2 uv1 = vec2(UV.x, fract(UV.y * 1.4 - TIME * scroll_speed));
	vec2 uv2 = vec2(1.0 - UV.x, fract(UV.y * 2.1 - TIME * (scroll_speed * 1.45) + 0.5));
	vec3 f1 = texture(flame_tex, uv1).rgb;
	vec3 f2 = texture(flame_tex, uv2).rgb;
	vec3 f = f1 * 0.72 + f2 * 0.65;
	float lum = dot(f, vec3(0.3, 0.59, 0.11));
	float edge_x = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float edge_y = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.68, UV.y);
	// Blazing white-gold throat core fading to roaring molten orange-red along the jet
	vec3 core = mix(vec3(1.0, 0.96, 0.72), vec3(1.0, 0.36, 0.05), smoothstep(0.05, 0.75, UV.y));
	float mask = smoothstep(0.06, 0.42, lum) * edge_x * edge_y * power;
	ALBEDO = (f * core + core * (1.0 - UV.y) * 0.45 * edge_x) * mask * 2.6;
	ALPHA = clamp(mask, 0.0, 1.0);
}
"""

static var _fire_tex: Texture2D
static var _slash_tex: Texture2D
static var _impact_tex: Texture2D
static var _flame_sh: Shader
static var _slash_sh: Shader
static var _breath_sh: Shader

static func _ensure_assets() -> void:
	if _fire_tex == null and ResourceLoader.exists(FIRE_TEX_PATH):
		_fire_tex = load(FIRE_TEX_PATH)
	if _slash_tex == null and ResourceLoader.exists(SLASH_TEX_PATH):
		_slash_tex = load(SLASH_TEX_PATH)
	if _impact_tex == null and ResourceLoader.exists(IMPACT_TEX_PATH):
		_impact_tex = load(IMPACT_TEX_PATH)
	if _flame_sh == null:
		_flame_sh = Shader.new()
		_flame_sh.code = BLADE_FLAME_SHADER
	if _slash_sh == null:
		_slash_sh = Shader.new()
		_slash_sh.code = SLASH_SHADER
	if _breath_sh == null:
		_breath_sh = Shader.new()
		_breath_sh.code = BREATH_SHADER

## Attaches glowing additive flames + rising fiery embers along the broadsword blade (local Y: -0.14 to -0.92).
## Returns a Dictionary {"root": Node3D, "mat": ShaderMaterial, "embers": CPUParticles3D} so survival.gd can
## modulate flame intensity during sheathed, draw-ignition, combat-ready, and slash states!
static func attach_blade_flames(sword_root: Node3D) -> Dictionary:
	_ensure_assets()
	var holder := Node3D.new()
	holder.name = "BladeFlames"
	sword_root.add_child(holder)

	var mat := ShaderMaterial.new()
	mat.shader = _flame_sh
	if _fire_tex:
		mat.set_shader_parameter("flame_tex", _fire_tex)
	mat.set_shader_parameter("intensity", 0.0)
	mat.set_shader_parameter("scroll_speed", 2.6)

	# Two crossed double-sided flame ribbons hugging the blade so flames read richly from every 360 angle
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.80)
	for ang in [0.0, PI * 0.5]:
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = mat
		mi.position = Vector3(0.0, -0.52, 0.0)
		mi.rotation.y = ang
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 | 2
		holder.add_child(mi)

	# Rising fiery embers drifting off the burning blade
	var embers := CPUParticles3D.new()
	embers.name = "BladeEmbers"
	embers.amount = 18
	embers.lifetime = 0.55
	embers.emitting = false
	embers.local_coords = false
	embers.position = Vector3(0.0, -0.52, 0.0)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.03, 0.34, 0.03)
	embers.direction = Vector3(0, 1, 0)
	embers.spread = 38.0
	embers.gravity = Vector3(0, 1.4, 0)
	embers.initial_velocity_min = 0.25
	embers.initial_velocity_max = 0.85
	var eq := QuadMesh.new()
	eq.size = Vector2(0.045, 0.045)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	em.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em.disable_fog = true
	em.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	em.albedo_color = Color(1.0, 0.62, 0.16, 0.95)
	if _impact_tex:
		em.albedo_texture = _impact_tex
	eq.material = em
	embers.mesh = eq
	holder.add_child(embers)

	return {"root": holder, "mat": mat, "embers": embers}

## Bright fiery ignition burst right as the broadsword clears the back scabbard.
static func play_draw_burst(host: Node, world_pos: Vector3) -> void:
	_ensure_assets()
	if host == null or not host.is_inside_tree():
		return
	var sp := Sprite3D.new()
	sp.texture = _impact_tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.transparent = true
	sp.pixel_size = 0.0009
	sp.modulate = Color(1.0, 0.78, 0.32, 0.95)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.disable_fog = true
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.albedo_texture = _impact_tex
	sm.albedo_color = Color(1.0, 0.75, 0.3, 1.0)
	sm.no_depth_test = false
	sp.material_override = sm
	host.add_child(sp)
	sp.global_position = world_pos
	sp.scale = Vector3.ONE * 0.25
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(sp, "scale", Vector3.ONE * 1.15, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sm, "albedo_color:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(sp.queue_free)

## Sweeping 3D curved fiery sword-slash crescent arc (fal vfx_slash_arc.png) in front of the player!
static func play_slash_arc(host: Node, origin: Vector3, facing_yaw: float, tilt_deg := -18.0) -> void:
	_ensure_assets()
	if host == null or not host.is_inside_tree():
		return
	# Build a smooth 150-degree curved horizontal ribbon arc (radius 1.05m -> 2.15m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	var r_in := 0.85
	var r_out := 2.25
	var a0 := deg_to_rad(-78.0)
	var a1 := deg_to_rad(78.0)
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var ang0 := lerpf(a0, a1, t0)
		var ang1 := lerpf(a0, a1, t1)
		var p0_in := Vector3(sin(ang0) * r_in, 0.0, cos(ang0) * r_in)
		var p0_out := Vector3(sin(ang0) * r_out, 0.0, cos(ang0) * r_out)
		var p1_in := Vector3(sin(ang1) * r_in, 0.0, cos(ang1) * r_in)
		var p1_out := Vector3(sin(ang1) * r_out, 0.0, cos(ang1) * r_out)
		st.set_uv(Vector2(t0, 1.0)); st.add_vertex(p0_in)
		st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p0_out)
		st.set_uv(Vector2(t1, 0.0)); st.add_vertex(p1_out)
		st.set_uv(Vector2(t0, 1.0)); st.add_vertex(p0_in)
		st.set_uv(Vector2(t1, 0.0)); st.add_vertex(p1_out)
		st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p1_in)
	var arc_mesh := st.commit()

	var mat := ShaderMaterial.new()
	mat.shader = _slash_sh
	if _slash_tex:
		mat.set_shader_parameter("slash_tex", _slash_tex)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("fade", 1.0)

	var mi := MeshInstance3D.new()
	mi.mesh = arc_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	mi.global_position = origin
	mi.rotation = Vector3(deg_to_rad(tilt_deg), facing_yaw, deg_to_rad(14.0))
	mi.scale = Vector3.ONE * 0.85

	var tw := host.create_tween().set_parallel(true)
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.34).set_delay(0.08)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.18, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(mi.queue_free)

## Explosive fiery impact shockwave + directional flying spark shower when the sword strikes a target!
static func play_impact(host: Node, hit_pos: Vector3) -> void:
	_ensure_assets()
	if host == null or not host.is_inside_tree():
		return
	# 1. Expanding fiery shockwave flash (fal vfx_impact_burst.png)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = _impact_tex
	mat.albedo_color = Color(1.0, 0.88, 0.55, 1.0)
	var flash := MeshInstance3D.new()
	flash.mesh = quad
	flash.material_override = mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(flash)
	flash.global_position = hit_pos
	flash.scale = Vector3.ONE * 0.3
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.45, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(flash.queue_free)

	# 2. Directional shower of hot golden sparks
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.amount = 22
	sparks.lifetime = 0.48
	sparks.direction = Vector3(0, 0.55, 0)
	sparks.spread = 110.0
	sparks.initial_velocity_min = 2.4
	sparks.initial_velocity_max = 6.2
	sparks.gravity = Vector3(0, -9.8, 0)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.08, 0.08)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.disable_fog = true
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.albedo_color = Color(1.0, 0.72, 0.22, 1.0)
	if _impact_tex:
		sm.albedo_texture = _impact_tex
	sq.material = sm
	sparks.mesh = sq
	host.add_child(sparks)
	sparks.global_position = hit_pos
	sparks.emitting = true
	host.get_tree().create_timer(0.8).timeout.connect(sparks.queue_free)

## Builds one roaring dragon fire-breath stream (crossed tapered additive flame jets + hot ember spray)
## pointing forward along -Z from a dragon mouth anchor.
static func build_fire_stream(parent: Node3D, length := 11.5) -> Dictionary:
	_ensure_assets()
	var root_n := Node3D.new()
	root_n.name = "FireStream"
	root_n.visible = false
	parent.add_child(root_n)

	# Tapered double-crossed flame cone mesh (narrow at jaw z=0, expanding wide along -Z to z=-length)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	for plane_i in 3:
		var ang := float(plane_i) * (PI / 3.0)
		var ax := Vector3(cos(ang), sin(ang), 0.0)
		for i in segs:
			var t0 := float(i) / segs
			var t1 := float(i + 1) / segs
			var z0 := -t0 * length
			var z1 := -t1 * length
			var w0 := lerpf(0.22, 1.45, pow(t0, 0.85))
			var w1 := lerpf(0.22, 1.45, pow(t1, 0.85))
			var v0l := ax * (-w0) + Vector3(0, 0, z0)
			var v0r := ax * (w0) + Vector3(0, 0, z0)
			var v1l := ax * (-w1) + Vector3(0, 0, z1)
			var v1r := ax * (w1) + Vector3(0, 0, z1)
			st.set_uv(Vector2(0.0, t0)); st.add_vertex(v0l)
			st.set_uv(Vector2(1.0, t0)); st.add_vertex(v0r)
			st.set_uv(Vector2(1.0, t1)); st.add_vertex(v1r)
			st.set_uv(Vector2(0.0, t0)); st.add_vertex(v0l)
			st.set_uv(Vector2(1.0, t1)); st.add_vertex(v1r)
			st.set_uv(Vector2(0.0, t1)); st.add_vertex(v1l)
	var mesh := st.commit()

	var mat := ShaderMaterial.new()
	mat.shader = _breath_sh
	if _fire_tex:
		mat.set_shader_parameter("flame_tex", _fire_tex)
	mat.set_shader_parameter("power", 0.0)
	mat.set_shader_parameter("scroll_speed", 4.6)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(mi)

	# Roaring flame/ember particles blasting down the jet
	var embers := CPUParticles3D.new()
	embers.amount = 28
	embers.lifetime = 0.65
	embers.emitting = false
	embers.local_coords = false
	embers.direction = Vector3(0, -0.18, -1.0).normalized()
	embers.spread = 14.0
	embers.initial_velocity_min = 12.0
	embers.initial_velocity_max = 18.0
	embers.gravity = Vector3(0, 2.2, 0)
	var pq := QuadMesh.new()
	pq.size = Vector2(0.45, 0.45)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.disable_fog = true
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.albedo_color = Color(1.0, 0.58, 0.14, 0.85)
	if _fire_tex:
		pm.albedo_texture = _fire_tex
	pq.material = pm
	embers.mesh = pq
	root_n.add_child(embers)

	return {"root": root_n, "mat": mat, "embers": embers}

## Subtle glowing scrape sparks & embers emitted where the Viking-dragged broadsword tip skims the ground!
static func play_drag_spark(host: Node, tip_pos: Vector3, trail_dir: Vector3) -> void:
	_ensure_assets()
	if host == null or not host.is_inside_tree():
		return
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.85
	sparks.amount = 5
	sparks.lifetime = 0.34
	sparks.direction = (trail_dir.normalized() * 0.65 + Vector3(0.0, 0.75, 0.0)).normalized()
	sparks.spread = 38.0
	sparks.initial_velocity_min = 0.7
	sparks.initial_velocity_max = 1.9
	sparks.gravity = Vector3(0, -4.5, 0)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.055, 0.055)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.disable_fog = true
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.albedo_color = Color(1.0, 0.66, 0.18, 0.92)
	if _impact_tex:
		sm.albedo_texture = _impact_tex
	sq.material = sm
	sparks.mesh = sq
	host.add_child(sparks)
	sparks.global_position = tip_pos
	sparks.emitting = true
	host.get_tree().create_timer(0.55).timeout.connect(sparks.queue_free)
