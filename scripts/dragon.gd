extends CharacterBody3D
## Draalyyr, the Twin-Maw: a towering two-headed dark-fantasy dragon with armored charcoal-silver scales,
## tattered crimson bat wings, rhythmic alive wing-flap & breathing vertex animation, and twin roaring
## fire-breath streams exhaled simultaneously from both jaws (matching the reference video).

var game: Node
var world: Node3D
var player: CharacterBody3D

const MAX_HP := 26.0        # about a dozen sword blows, fewer if she takes the openings
const AGGRO := 26.0
const WALK := 3.5
const BITE_RANGE := 5.4
const BITE_ARC := 0.45      # dot() against the facing: about 60 degrees either side
const BITE_DAMAGE := 26.0
const FIRE_MIN_RANGE := 4.5
const FIRE_MAX_RANGE := 13.5
const FIRE_DPS := 22.0
const WINDUP_TIME := 0.62
const BITE_TIME := 0.22
const BREATH_WINDUP_TIME := 0.85
const BREATH_TIME := 2.45
const RECOVER_TIME := 1.45
const ROAR_TIME := 1.25

enum { DORMANT, ROAR, CHASE, WINDUP, BITE, BREATH_WINDUP, FIRE_BREATH, RECOVER, DEAD }

const DRAGON_ANIM_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D rough_tex;
uniform sampler2D metal_tex;
uniform float flap_speed = 2.4;
uniform float flap_amp = 0.20;
uniform float breath_speed = 1.6;
uniform float breath_amp = 0.045;
uniform float fire_glow : hint_range(0.0, 2.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	// Wing flapping on outer lateral vertices (wings extend beyond |x| > 0.34, upper half y > -0.15)
	float wing_mask = smoothstep(0.32, 0.88, abs(VERTEX.x)) * smoothstep(-0.25, 0.25, VERTEX.y);
	float flap = sin(TIME * flap_speed - abs(VERTEX.x) * 1.9) * flap_amp * wing_mask;
	VERTEX.y += flap;
	VERTEX.z += flap * 0.22;

	// Rhythmic heavy chest/neck breathing expansion
	float torso_mask = (1.0 - wing_mask) * smoothstep(-0.35, 0.35, VERTEX.y);
	float inhale = sin(TIME * breath_speed) * breath_amp * torso_mask;
	VERTEX.xz *= 1.0 + inhale;
	VERTEX.y += inhale * 0.55;

	// Subtle organic sway on the twin heads/necks (high y) and spiked tail (rear z)
	float head_mask = smoothstep(0.28, 0.80, VERTEX.y) * (1.0 - wing_mask);
	float sway = sin(TIME * 2.1 + sign(VERTEX.x) * 1.1) * 0.045 * head_mask;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 1.7 + sign(VERTEX.x) * 0.9) * 0.03 * head_mask;
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	ALBEDO = alb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.35;
	ROUGHNESS = clamp(texture(rough_tex, UV).g * 0.92, 0.28, 0.95);
	METALLIC = texture(metal_tex, UV).b * 0.38;
	// Subtle molten ember glow ONLY inside the two necks/throats (never washing out the crimson wings!)
	float throat_mask = (1.0 - smoothstep(0.28, 0.55, abs(v_local_pos.x))) * smoothstep(0.05, 0.55, v_local_pos.y);
	float red_scale = clamp((alb.r - max(alb.g, alb.b)) * 2.2, 0.0, 1.0);
	vec3 fire_em = vec3(1.0, 0.36, 0.05) * fire_glow * throat_mask * (0.15 + 0.65 * red_scale);
	vec3 flash_em = vec3(0.95, 0.22, 0.14) * hit_flash * 1.25;
	EMISSION = fire_em + flash_em;
}
"""

var hp := MAX_HP
var state := DORMANT
var state_t := 0.0
var dead := false
var awakened := false

var model: Node3D
var _body_mi: MeshInstance3D
var _shader_mat: ShaderMaterial
var _streams: Array = []          # two CombatVFX fire streams (left jaw & right jaw)
var _breath_cd := 3.5
var _fire_tick := 0.0
var _flash := 0.0
var _bob := 0.0
var _home := Vector3.ZERO
var _age := 0.0


func _ready() -> void:
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.LOW
	_home = global_position
	_build_body()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.0
	cyl.height = 3.2
	shape.shape = cyl
	shape.position.y = 1.6
	add_child(shape)
	state = DORMANT


func _build_body() -> void:
	model = Node3D.new()
	model.name = "Body"
	add_child(model)
	var baked: Mesh = load("res://assets/dragon/dragon_mesh.res")
	if baked != null:
		_add_mesh.call_deferred(baked, 3.6)   # ~6.0 m tall, ~6.8 m wingspan twin-headed dragon boss!


## Deferred one frame so the Compatibility (WebGL2) renderer registers the boss mesh reliably.
func _add_mesh(merged: Mesh, scl := 3.6) -> void:
	await get_tree().process_frame
	if not is_inside_tree() or model == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "BodyMesh"
	mi.mesh = merged
	mi.scale = Vector3.ONE * scl
	# Meshy image_to_3d front faces +Z; turn PI so the twin heads face -Z (matching dragon.gd forward)
	mi.rotation.y = PI
	var ab := merged.get_aabb()
	mi.position.y = -ab.position.y * scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Attach alive PBR vertex-animation shader (wing flapping, chest breathing, neck sway, fire throat glow)
	var sh := Shader.new()
	sh.code = DRAGON_ANIM_SHADER
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = sh
	if ResourceLoader.exists("res://assets/dragon/dragon_twin_albedo_0.jpg"):
		_shader_mat.set_shader_parameter("albedo_tex", load("res://assets/dragon/dragon_twin_albedo_0.jpg"))
	if ResourceLoader.exists("res://assets/dragon/dragon_twin_normal_0.png"):
		_shader_mat.set_shader_parameter("normal_tex", load("res://assets/dragon/dragon_twin_normal_0.png"))
	if ResourceLoader.exists("res://assets/dragon/dragon_twin_rough_0.jpg"):
		_shader_mat.set_shader_parameter("rough_tex", load("res://assets/dragon/dragon_twin_rough_0.jpg"))
	if ResourceLoader.exists("res://assets/dragon/dragon_twin_metal_0.jpg"):
		_shader_mat.set_shader_parameter("metal_tex", load("res://assets/dragon/dragon_twin_metal_0.jpg"))
	mi.material_override = _shader_mat
	model.add_child(mi)
	_body_mi = mi

	# Twin fire-breath emitters anchored cleanly at BOTH roaring dragon jaws (left head & right head, facing -Z)
	_streams.clear()
	var mouth_offsets := [
		[Vector3(-1.15, 4.95, -1.25), Vector3(deg_to_rad(-21.0), deg_to_rad(8.0), 0.0)],
		[Vector3(0.95, 4.75, -1.05), Vector3(deg_to_rad(-20.0), deg_to_rad(-6.0), 0.0)],
	]
	for mo in mouth_offsets:
		var anchor := Node3D.new()
		anchor.position = mo[0]
		anchor.rotation = mo[1]
		model.add_child(anchor)
		_streams.append(CombatVFX.build_fire_stream(anchor, 12.0))


func _set_fire_streams(active: bool, power: float) -> void:
	for s in _streams:
		var rn: Node3D = s["root"]
		var sm: ShaderMaterial = s["mat"]
		var em: CPUParticles3D = s["embers"]
		rn.visible = active and power > 0.02
		if sm: sm.set_shader_parameter("power", power)
		if em: em.emitting = active and power > 0.25


## Helper to force the twin fire-breath animation immediately (used for captures & testing).
func trigger_fire_breath() -> void:
	if dead: return
	awakened = true
	_enter(FIRE_BREATH)
	_set_fire_streams(true, 1.35)


# ------------------------------------------------------------------------------------------------- state
func _physics_process(delta: float) -> void:
	if player == null:
		return
	state_t += delta
	_bob += delta
	_breath_cd = maxf(_breath_cd - delta, 0.0)
	_pin_to_ground(delta)
	_age += delta
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
	_update_shader_anim()
	match state:
		DORMANT:
			_idle(delta)
		ROAR:
			_face(delta, 2.8)
			if model:
				model.rotation.x = lerpf(model.rotation.x, 0.14, clampf(5.0 * delta, 0.0, 1.0))
			if state_t > ROAR_TIME:
				_enter(CHASE)
		CHASE:
			_chase(delta)
		WINDUP:
			_face(delta, 1.8)
			if model:
				model.rotation.x = lerpf(model.rotation.x, 0.16, clampf(6.0 * delta, 0.0, 1.0))
			if state_t < 0.05:
				game.event("dragon winds up")
			if state_t > WINDUP_TIME:
				_enter(BITE)
				_bite()
		BITE:
			if model:
				model.rotation.x = lerpf(model.rotation.x, -0.18, clampf(14.0 * delta, 0.0, 1.0))
			if state_t > BITE_TIME:
				_enter(RECOVER)
		BREATH_WINDUP:
			velocity.x = 0.0; velocity.z = 0.0
			_face(delta, 3.2)
			# Deep inhale & rear up while both throats glow molten orange
			if model:
				model.rotation.x = lerpf(model.rotation.x, 0.20, clampf(4.0 * delta, 0.0, 1.0))
			if state_t > BREATH_WINDUP_TIME:
				_enter(FIRE_BREATH)
				game.event("dragon breathes fire")
		FIRE_BREATH:
			velocity.x = 0.0; velocity.z = 0.0
			_face(delta, 1.2)
			var ramp := smoothstep(0.0, 0.25, state_t) * (1.0 - smoothstep(BREATH_TIME - 0.35, BREATH_TIME, state_t))
			_set_fire_streams(true, ramp * 1.45)
			if model:
				# Sweep twin flame jets gently across the arena as it exhales
				model.rotation.x = lerpf(model.rotation.x, -0.08, clampf(6.0 * delta, 0.0, 1.0))
				model.rotation.z = sin(state_t * 3.0) * 0.05
			_check_fire_damage(delta)
			if state_t > BREATH_TIME:
				_set_fire_streams(false, 0.0)
				_breath_cd = 6.5
				_enter(RECOVER)
		RECOVER:
			_set_fire_streams(false, 0.0)
			if model:
				model.rotation.x = lerpf(model.rotation.x, 0.0, clampf(4.0 * delta, 0.0, 1.0))
				model.rotation.z = lerpf(model.rotation.z, 0.0, clampf(4.0 * delta, 0.0, 1.0))
			if state_t > RECOVER_TIME:
				_enter(CHASE)
		DEAD:
			_set_fire_streams(false, 0.0)


func _update_shader_anim() -> void:
	if _shader_mat == null: return
	var f_spd := 2.2
	var f_amp := 0.16
	var b_amp := 0.045
	var glow := 0.0
	match state:
		DORMANT:
			f_spd = 1.6; f_amp = 0.10; b_amp = 0.045; glow = 0.08
		ROAR:
			f_spd = 4.2; f_amp = 0.30; b_amp = 0.075; glow = 0.65
		CHASE:
			f_spd = 3.4; f_amp = 0.24; b_amp = 0.055; glow = 0.22
		WINDUP, BITE:
			f_spd = 4.6; f_amp = 0.28; b_amp = 0.06; glow = 0.45
		BREATH_WINDUP:
			f_spd = 4.0; f_amp = 0.26; b_amp = 0.095; glow = clampf(state_t / BREATH_WINDUP_TIME, 0.0, 1.0) * 1.4
		FIRE_BREATH:
			f_spd = 5.2; f_amp = 0.34; b_amp = 0.08; glow = 1.65
		RECOVER:
			f_spd = 1.8; f_amp = 0.10; b_amp = 0.06; glow = 0.15
		DEAD:
			f_spd = 0.0; f_amp = 0.0; b_amp = 0.0; glow = 0.0
	_shader_mat.set_shader_parameter("flap_speed", f_spd)
	_shader_mat.set_shader_parameter("flap_amp", f_amp)
	_shader_mat.set_shader_parameter("breath_amp", b_amp)
	_shader_mat.set_shader_parameter("fire_glow", glow)
	_shader_mat.set_shader_parameter("hit_flash", 1.0 if _flash > 0.0 else 0.0)


func _check_fire_damage(delta: float) -> void:
	_fire_tick += delta
	if _fire_tick < 0.35: return
	_fire_tick = 0.0
	if game.busy or player == null or model == null: return
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d < 1.5 or d > FIRE_MAX_RANGE: return
	var facing := -model.global_transform.basis.z
	facing.y = 0.0
	facing = facing.normalized()
	if facing.dot(to.normalized()) > 0.72:
		if game.survival:
			game.survival.damage(FIRE_DPS * 0.35)
		if game.hud:
			game.hud.flash_hit()
		CombatVFX.play_impact(game.survival if game.survival else self, player.global_position + Vector3(0, 1.1, 0))
		game.event("dragon fire hit")


func _pin_to_ground(delta: float) -> void:
	if world == null or not world.has_method("ground_point"):
		return
	var g: Vector3 = world.ground_point(Vector2(global_position.x, global_position.z))
	global_position.y = lerpf(global_position.y, g.y + 0.04, clampf(12.0 * delta, 0.0, 1.0))
	velocity.y = 0.0


func _enter(s: int) -> void:
	state = s
	state_t = 0.0


func _idle(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if model:
		model.position.y = sin(_bob * 1.1) * 0.06
		model.rotation.x = lerpf(model.rotation.x, 0.0, clampf(4.0 * delta, 0.0, 1.0))
		model.rotation.z = sin(_bob * 0.75) * 0.02
	if player and global_position.distance_to(player.global_position) < AGGRO:
		wake()


func wake() -> void:
	if awakened or dead:
		return
	awakened = true
	_enter(ROAR)
	game.event("dragon wakes")
	if game.hud and game.hud.has_method("show_boss"):
		game.hud.show_boss("Draalyyr, the Twin-Maw", 1.0)


func _face(delta: float, rate: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	if to.length() < 0.1 or model == null:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z) + PI, clampf(rate * delta, 0.0, 1.0))


func _chase(delta: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	_face(delta, 3.4)
	# Mid-range: rear up and exhale twin fire streams from both jaws!
	if _breath_cd <= 0.0 and d >= FIRE_MIN_RANGE and d <= FIRE_MAX_RANGE - 1.5:
		_enter(BREATH_WINDUP)
		return
	if d < BITE_RANGE * 0.85:
		_enter(WINDUP)
		return
	var dir := to.normalized() if d > 0.01 else Vector3.ZERO
	velocity.x = dir.x * WALK
	velocity.z = dir.z * WALK
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if model:
		model.position.y = absf(sin(_bob * 3.4)) * 0.14
		model.rotation.x = lerpf(model.rotation.x, -0.05, clampf(5.0 * delta, 0.0, 1.0))
		model.rotation.z = sin(_bob * 3.4) * 0.035
	if d > AGGRO * 2.2:
		_enter(DORMANT)
		awakened = false
		if game.hud and game.hud.has_method("hide_boss"):
			game.hud.hide_boss()


func _bite() -> void:
	var fwd := -model.global_transform.basis.z
	fwd.y = 0.0
	velocity = fwd.normalized() * 6.5
	move_and_slide()
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var facing := (-model.global_transform.basis.z)
	facing.y = 0.0
	facing = facing.normalized()
	if d < BITE_RANGE + 0.8 and (d < 1.2 or facing.dot(to.normalized()) > BITE_ARC):
		_hit_player()


func _hit_player() -> void:
	if game.busy or player == null:
		return
	player.take_hit(global_position)
	if game.survival:
		game.survival.damage(BITE_DAMAGE)
	if game.hud:
		game.hud.flash_hit()
	game.event("dragon bite")


# ------------------------------------------------------------------------------------------------- damage
func take_damage(dmg: int, from: Vector3) -> void:
	if dead:
		return
	var amount := float(dmg)
	if state == RECOVER:
		amount *= 1.6
	hp -= amount
	_flash = 0.18
	if game.hud and awakened:
		game.hud.set_boss_health(maxf(hp, 0.0) / MAX_HP)
	game.event("dragon hit %.0f" % amount)
	if hp <= 0.0:
		_die()
		return
	if not awakened:
		wake()


func _die() -> void:
	dead = true
	_enter(DEAD)
	_set_fire_streams(false, 0.0)
	velocity = Vector3.ZERO
	if game.hud and game.hud.has_method("hide_boss"):
		game.hud.hide_boss()
	game.event("dragon slain")
	if game.has_method("on_dragon_slain"):
		game.on_dragon_slain()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "rotation:z", 1.35, 1.2)
	tw.tween_property(model, "position:y", -0.55, 1.2)
	tw.tween_property(model, "scale", Vector3(1.0, 0.7, 1.0), 1.2)


func is_dead() -> bool:
	return dead
