extends CharacterBody3D
## Forest animals (Meshy models, not rigged: the legs swing in a vertex shader with a diagonal trot, the body bobs,
## the head dips to graze). Bush pigs are timid and flee in groups; hyenas hunt in packs, circle her, and dart in to
## bite (bolder at night; they keep out of fire and lantern light). Both are solid, steer around trunks with the shared
## obstacle field / A* (Steering), think at 10 Hz and sleep far from the player. Killed with the knife, a body can be
## carried (survival.gd) and butchered at camp.

signal bite(dmg: float)
signal alarmed
signal died

enum { WANDER, GRAZE, FLEE, CIRCLE, DART, RETREAT, DEAD }
const KINDS := {
	"pig": {"model": "bushpig", "scale": 0.62, "hp": 2, "walk": 0.9, "run": 4.3, "radius": 0.3,
		"leg_top": -0.12, "head_z": 0.55, "meat": 3, "name": "bush pig"},
	"hyena": {"model": "hyena", "scale": 0.72, "hp": 3, "walk": 1.3, "run": 6.2, "radius": 0.3,
		"leg_top": -0.08, "head_z": 0.6, "meat": 2, "name": "hyena"},
}
const SLEEP_DIST := 45.0
const LEG_SHADER := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float phase = 0.0;
uniform float amp = 0.0;
uniform float leg_top = -0.1;
uniform float ground = -0.55;
uniform float graze = 0.0;
uniform float head_z = 0.55;
uniform float hit = 0.0;
uniform float dead = 0.0;
void vertex() {
	float h = clamp((leg_top - VERTEX.y) / (leg_top - ground), 0.0, 1.0);
	float side = ((VERTEX.z > 0.0) != (VERTEX.x > 0.0)) ? 0.0 : 3.14159;
	float s = sin(phase + side);
	VERTEX.z += s * amp * h;
	VERTEX.y += max(0.0, cos(phase + side)) * amp * 0.45 * h * h;
	float neck = max(VERTEX.z - head_z, 0.0);
	VERTEX.y -= graze * neck * 0.9;
	VERTEX.z -= graze * neck * 0.25;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.6) * 0.72;   // Meshy colours are loud for this grey forest
	c = mix(c, vec3(0.9, 0.12, 0.08), hit * 0.6);
	ALBEDO = c * (1.0 - dead * 0.35);
	ROUGHNESS = 0.95;
}"

var kind := "pig"
var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node
var home := Vector3.ZERO
var group_id := 0
var pack_index := 0
var hp := 2
var state := WANDER
var carried := false
var steer := Steering.new()
var model: Node3D
var mat: ShaderMaterial
var def: Dictionary

var _target := Vector3.ZERO
var _want := Vector3.ZERO
var _speed := 0.0
var _think_t := randf() * 0.1
var _timer := 0.0
var _gait := randf() * TAU
var _graze := 0.0
var _hit := 0.0
var _sleeping := false
var _attack_cd := randf_range(2.0, 4.0)
var _circle_a := randf() * TAU
var _bob_t := 0.0
var _knock := Vector3.ZERO
var _dead_t := 0.0
var _recover := 0.0

static var _shader: Shader
static var _scenes := {}

func _ready() -> void:
	def = KINDS[kind]
	hp = def["hp"]
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.MONSTER
	floor_snap_length = 0.5
	var cs := CollisionShape3D.new(); cs.name = "Shape"
	var cap := CapsuleShape3D.new(); cap.radius = def["radius"]; cap.height = 0.75
	cs.shape = cap; cs.position.y = 0.4
	add_child(cs)
	if not _scenes.has(kind):
		_scenes[kind] = [load("res://assets/animals/%s_mesh.res" % def["model"]), load("res://assets/animals/%s_albedo.png" % def["model"])]
	model = Node3D.new()
	add_child(model)
	var mi := MeshInstance3D.new()
	mi.mesh = _scenes[kind][0]
	model.add_child(mi)
	var sc: float = def["scale"]
	model.scale = Vector3.ONE * sc
	var aabb := mi.mesh.get_aabb()
	_base = -aabb.position.y * sc
	model.position.y = _base
	if _shader == null:
		_shader = Shader.new(); _shader.code = LEG_SHADER
	mat = ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("albedo_tex", _scenes[kind][1])
	mat.set_shader_parameter("leg_top", def["leg_top"])
	mat.set_shader_parameter("ground", aabb.position.y)
	mat.set_shader_parameter("head_z", def["head_z"])
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	home = global_position
	_target = home
	_timer = randf_range(1.0, 4.0)

func is_dead() -> bool:
	return state == DEAD

func eye_position() -> Vector3:
	return global_position + Vector3(0, 0.7, 0)

func distance_to_player() -> float:
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

func danger_range() -> float:
	return 10.0 if kind == "hyena" and state in [CIRCLE, DART, RETREAT] else 0.0

func display_name() -> String:
	return def["name"]

## A knife blow: flash red, jerk away; pigs bolt, hyenas back off (and the whole pack breaks when it hurts enough).
func take_damage(dmg: int, from: Vector3) -> void:
	if state == DEAD: return
	hp -= dmg
	_hit = 1.0
	var away := global_position - from; away.y = 0
	_knock = away.normalized() * 4.0 if away.length() > 0.01 else Vector3.ZERO
	if hp <= 0:
		_die()
		return
	if kind == "pig":
		_flee_from(from, 6.0)
		alarmed.emit()
	else:
		state = RETREAT
		_timer = 1.6
		_recover = 0.0
		_retreat_target()
		if hp <= 1:
			_flee_from(from, 25.0)
		alarmed.emit()
		survival.pack_hurt(group_id, from)

func _die() -> void:
	state = DEAD
	_dead_t = 0.0
	(get_node("Shape") as CollisionShape3D).disabled = true
	velocity = Vector3.ZERO
	# announce the death before anything cosmetic: the herd's reaction (and the HUD, and the quest state)
	# must not depend on a tween being able to start
	died.emit()
	if mat:
		mat.set_shader_parameter("amp", 0.0)
		mat.set_shader_parameter("graze", 0.0)
	if not is_inside_tree():
		return
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model, "rotation:z", PI * 0.5, 0.45)
	tw.tween_property(model, "position:y", 0.22 * float(def["scale"]) / 0.62, 0.45)
	tw.tween_method(func(v): mat.set_shader_parameter("dead", v), 0.0, 1.0, 1.0)
	# a death in the herd scatters it just as surely as a wound does - which matters now that one
	# greatsword blow can drop a pig where it stands
	alarmed.emit()
	died.emit()

## Pack/herd reaction: a frightened herd-mate makes the others bolt too.
func flee_with(from: Vector3, secs: float) -> void:
	if state == DEAD or carried: return
	_flee_from(from, secs)

func _flee_from(from: Vector3, secs: float) -> void:
	state = FLEE
	_timer = secs
	var away := global_position - from; away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
	for i in 8:
		var dir := away.rotated(Vector3.UP, (i % 2 * 2 - 1) * i * 0.35)
		var p := global_position + dir * 18.0
		if not world.obstacles.is_blocked(Vector2(p.x, p.z), 0.6) and absf(p.x) < world.HALF - 4 and absf(p.z) < world.HALF - 4:
			_target = p
			return
	_target = global_position + away * 12.0

func _retreat_target() -> void:
	var away := global_position - player.global_position; away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
	_target = player.global_position + away * 7.5

func _night() -> bool:
	return game.day_night.is_dark()

## Pigs notice her by sight (wide frontal cone) or noise. Upright she is seen from 11 m; crouched only from 4.5 m in
## front and 1.2 m behind, so a slow crouched approach from behind reaches knife range.
func _notices(range_mul := 1.0) -> bool:
	if game.busy: return false
	var to: Vector3 = player.global_position - global_position; to.y = 0
	var d := to.length()
	if d < player.noise_radius() * 1.2: return true
	var facing := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var front := facing.dot(to / maxf(d, 0.01)) > -0.2
	var r := 11.0 if not player.crouched else (4.5 if front else 1.2)
	if survival.sitting: r *= 0.6
	return d < r * range_mul

func _physics_process(delta: float) -> void:
	if carried: return
	_hit = maxf(_hit - delta * 3.0, 0.0)
	mat.set_shader_parameter("hit", _hit)
	if state == DEAD:
		_dead_t += delta
		velocity = Vector3(_knock.x, velocity.y, _knock.z)
		_knock = _knock.move_toward(Vector3.ZERO, delta * 10.0)
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		if _dead_t > 1.5: set_physics_process(false)
		return
	var dist := distance_to_player()
	var sleep := dist > SLEEP_DIST and state in [WANDER, GRAZE]
	if sleep != _sleeping:
		_sleeping = sleep
		velocity = Vector3.ZERO
	if _sleeping:
		# far away: frozen in place, a slow check whether to wake
		_think_t -= delta
		if _think_t <= 0.0:
			_think_t = 0.5
		return
	_think_t -= delta
	_attack_cd -= delta
	if _think_t <= 0.0:
		var dt := 0.6 if _sleeping else 0.1
		_think_t = dt
		if kind == "pig": _think_pig(dt, dist)
		else: _think_hyena(dt, dist)
		var spd := _state_speed()
		_want = steer.direction(global_position, _target, world.obstacles, 0.35, dt, _speed, spd) if spd > 0.0 else Vector3.ZERO
	var spd := _state_speed()
	var v := _want * spd + _knock
	_knock = _knock.move_toward(Vector3.ZERO, delta * 10.0)
	velocity.x = v.x; velocity.z = v.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	StepUp.try_step(self, velocity, 0.3)
	_speed = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if state == DART and dist < 1.4 and not game.busy:
		_bite()
	if _sleeping: return
	# face where it goes (hyenas circling watch her)
	var look := Vector3(v.x, 0, v.z)
	if state == CIRCLE and _speed < 1.0: look = player.global_position - global_position
	if look.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), clampf(6.0 * delta, 0.0, 1.0))
	_animate(delta)

func _animate(delta: float) -> void:
	var stride: float = 1.6 if kind == "pig" else 1.9
	_gait = fmod(_gait + delta * _speed / (0.55 * float(def["scale"]) / 0.62) * stride, TAU * 8.0)
	var amp := clampf(_speed / 3.0, 0.0, 1.0) * 0.16 + (0.04 if _speed > 0.15 else 0.0)
	mat.set_shader_parameter("phase", _gait)
	mat.set_shader_parameter("amp", amp)
	_graze = move_toward(_graze, 1.0 if state == GRAZE and _speed < 0.2 else 0.0, delta * 1.5)
	mat.set_shader_parameter("graze", _graze)
	_bob_t += delta
	var bob := absf(sin(_gait)) * amp * 0.25
	var breathe := sin(_bob_t * 2.2) * 0.006
	model.position.y = _base_y() + bob + breathe
	model.rotation.x = -sin(_gait * 2.0) * amp * 0.08

func _base_y() -> float:
	return _base

var _base := 0.0

func _state_speed() -> float:
	match state:
		WANDER: return def["walk"] if _timer <= 0.0 else 0.0
		GRAZE: return 0.0
		FLEE: return def["run"] if _timer > 2.0 else def["run"] * 0.65
		CIRCLE: return 3.0
		DART: return def["run"]
		RETREAT: return 0.0 if _recover > 0.0 else 4.0
	return 0.0

func _arrived(r := 1.0) -> bool:
	return Vector2(global_position.x - _target.x, global_position.z - _target.z).length() < r

func _pick_wander(r: float) -> void:
	for i in 8:
		var a := randf() * TAU
		var p := home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, r)
		if not world.obstacles.is_blocked(Vector2(p.x, p.z), 0.6):
			_target = p
			return
	_target = home

func _think_pig(dt: float, _dist: float) -> void:
	match state:
		WANDER, GRAZE:
			if _notices():
				_flee_from(player.global_position, 6.0)
				alarmed.emit()
				return
			_timer -= dt
			if state == GRAZE:
				if _timer <= 0.0: state = WANDER; _pick_wander(9.0); _timer = 0.0
			elif _timer <= 0.0 and _arrived():
				state = GRAZE
				_timer = randf_range(3.0, 8.0)
		FLEE:
			_timer -= dt
			if _arrived(1.5) and _timer > 0.0:
				_flee_from(player.global_position, _timer)
			if _timer <= 0.0:
				if _notices(1.2):
					_flee_from(player.global_position, 4.0)
				else:
					state = WANDER
					home = global_position
					_timer = randf_range(1.0, 3.0)

func _think_hyena(dt: float, dist: float) -> void:
	var night := _night()
	var safe: bool = game.is_in_safe_zone(player.global_position)
	match state:
		WANDER, GRAZE:
			_timer -= dt
			var sense := 26.0 if night else 13.0
			if player.crouched: sense *= 0.6
			if dist < sense and not game.busy:
				state = CIRCLE
				_attack_cd = randf_range(2.5, 4.5) + pack_index * 1.2
				alarmed.emit()
				return
			if state == GRAZE:
				if _timer <= 0.0: state = WANDER; _pick_wander(14.0); _timer = 0.0
			elif _timer <= 0.0 and _arrived():
				state = GRAZE
				_timer = randf_range(2.0, 6.0)
		CIRCLE:
			if game.busy or dist > (45.0 if night else 30.0):
				state = WANDER; _target = home; return
			var r := 9.0 if safe else 5.0
			_circle_a += dt * (0.45 if pack_index % 2 == 0 else -0.45)
			var a := _circle_a + pack_index * TAU / 3.0
			var p := player.global_position + Vector3(cos(a), 0, sin(a)) * r
			if world.obstacles.is_blocked(Vector2(p.x, p.z), 0.5): _circle_a += 0.6
			_target = p
			var cd_mul := 1.0 if night else 1.7
			if not safe and _attack_cd <= 0.0 and survival.pack_can_dart(group_id):
				state = DART
				_timer = 2.5
				_attack_cd = randf_range(3.5, 6.0) * cd_mul
		DART:
			_target = player.global_position
			_timer -= dt
			if safe or _timer <= 0.0 or game.busy:
				state = RETREAT; _timer = 1.2; _retreat_target()
		RETREAT:
			_timer -= dt
			if _recover > 0.0:
				_recover -= dt
				_target = global_position
				if _recover <= 0.0: _retreat_target()
			elif _timer <= 0.0 or _arrived(1.2):
				state = CIRCLE
		FLEE:
			_timer -= dt
			if _arrived(1.5) and _timer > 0.0: _flee_from(player.global_position, _timer)
			if _timer <= 0.0:
				state = WANDER
				_target = home
				hp = maxi(hp, 2)

## Bite, then a moment standing at her side (her chance to strike back), then back off to the circle.
func _bite() -> void:
	state = RETREAT
	_timer = 2.2
	_recover = 0.75
	_target = global_position
	_attack_cd = randf_range(3.5, 6.0) * (1.0 if _night() else 1.6)
	bite.emit(12.0 if _night() else 8.0)
