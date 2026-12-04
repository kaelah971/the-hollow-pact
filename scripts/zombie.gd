extends CharacterBody3D
## A zombie guarding the relic. Wanders near home; notices the player by sight (12 m, frontal cone, line of sight,
## concealment applies) or by noise (sprinting is loud, crouching silent); chases slow but steady (faster than her
## walk, slower than her sprint); attacks in melee. Far from the player it sleeps (no animation, slow thinking).

signal hit_player
signal died

enum { WANDER, CHASE, INVESTIGATE, RETURN }

const SIGHT := 12.0
const FOV_COS := 0.34            # ~70 degrees either side of where it faces
const WANDER_SPEED := 0.55
const CHASE_SPEED := 2.4
const ATTACK_RANGE := 1.55
const HIT_RANGE := 1.9
const ATTACK_COOLDOWN := 1.5
const LOSE_TIME := 4.0
const SLEEP_DIST := 48.0
const HP := 4                    # knife 1, arrow 2, rifle 6: four knife blows, two arrows or one bullet

var game: Node
var world: Node3D
var player: CharacterBody3D
var home := Vector3.ZERO
var state := WANDER
var detects := false
var speed_now := 0.0
var last_known := Vector3.ZERO
var steer := Steering.new()
var model: Node3D
var anim: AnimationPlayer
var groan: AudioStreamPlayer3D

var _target := Vector3.ZERO
var _wait := 0.0
var _lost_t := 0.0
var _attack_t := 0.0
var _attack_cd := 0.0
var _hit_done := false
var _think_t := randf() * 0.1
var _want := Vector3.ZERO
var _cur := ""
var _sleeping := false
var _groan_t := randf_range(3.0, 9.0)
var hp := HP
var dead := false
var _mat: StandardMaterial3D
var _flash_t := 0.0

static var _groan_wav: AudioStreamWAV
static var _lib: AnimationLibrary

## One shared library for all zombies: her walk/idle with the lurch baked in, plus the punch.
static func _library(ap: AnimationPlayer, skel: Skeleton3D) -> AnimationLibrary:
	if _lib: return _lib
	var src := AnimUtil.build_library(ap, skel, ["idle", "walk", "punch"], ["punch"])
	ap.add_animation_library("src", src)
	var LurchScript = load("res://scripts/zombie_lurch.gd")
	_lib = AnimationLibrary.new()
	_lib.add_animation("walk", LurchScript.bake(ap, skel, "src/walk", "walk"))
	_lib.add_animation("idle", LurchScript.bake(ap, skel, "src/idle", "idle", 10.0))
	_lib.add_animation("punch", src.get_animation("punch"))
	ap.remove_animation_library("src")
	return _lib

func _ready() -> void:
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.MONSTER
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cs.name = "Shape"
	cap.radius = 0.33; cap.height = 1.75; cs.shape = cap; cs.position.y = 0.875
	add_child(cs)
	model = (load("res://assets/zombie/zombie.glb") as PackedScene).instantiate()
	add_child(model)
	var mi: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.emission_enabled = false       # Meshy exported an emissive copy of the albedo: it would glow
	m.metallic = 0.0
	m.metallic_texture = null
	mi.material_override = m
	_mat = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # seven skinned shadow passes are too much on the web
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim = AnimationPlayer.new()
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	anim.add_animation_library("", _library(anim, skel))
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	groan = AudioStreamPlayer3D.new()
	groan.stream = _groan()
	groan.max_distance = 26.0
	groan.unit_size = 4.0
	groan.position.y = 1.6
	add_child(groan)
	home = global_position
	_target = home
	_play("idle", 0.6)

func eye_position() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)

func distance_to_player() -> float:
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

func danger_range() -> float:
	return 12.0

func reset_home() -> void:
	global_position = home
	velocity = Vector3.ZERO
	state = WANDER
	_target = home
	detects = false
	_attack_t = 0.0
	_attack_cd = 0.0
	_hit_done = false
	_lost_t = 0.0
	_wait = randf_range(1.0, 3.0)
	_want = Vector3.ZERO
	steer.reset()

## Sight needs her inside the frontal cone (unless very close); noise is all around.
func _senses() -> bool:
	var to := player.global_position - global_position; to.y = 0
	var d := to.length()
	var facing := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var in_cone := d < 3.5 or facing.dot(to / maxf(d, 0.01)) > FOV_COS
	if not in_cone:
		return d < player.noise_radius()
	return game.monster_detects(self, SIGHT, 1.0, false)

## Struck by a knife, an arrow or a bullet: it staggers, turns on her, and falls when it has taken enough.
func take_damage(dmg: int, from: Vector3) -> void:
	if dead: return
	hp -= dmg
	_flash_t = 0.16
	_mat.albedo_color = Color(1.8, 0.55, 0.5)
	var away := global_position - from; away.y = 0
	if away.length() > 0.01:
		velocity.x = away.normalized().x * 3.0
		velocity.z = away.normalized().z * 3.0
	if hp <= 0:
		_die()
		return
	state = CHASE
	detects = true
	last_known = player.global_position
	_target = last_known
	_lost_t = 0.0
	_groan_t = 0.0

## Down for good: the body drops, lies there for a while and then is gone.
func _die() -> void:
	dead = true
	detects = false
	state = WANDER
	set_physics_process(false)
	velocity = Vector3.ZERO
	var shape := get_node_or_null("Shape") as CollisionShape3D
	if shape: shape.set_deferred("disabled", true)
	anim.stop()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model, "rotation:z", -PI * 0.5, 0.55)
	tw.tween_property(model, "position:y", 0.35, 0.55)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tw.chain().tween_property(_mat, "albedo_color:a", 0.0, 2.5).set_delay(6.0)
	tw.chain().tween_callback(queue_free)
	died.emit()

func _physics_process(delta: float) -> void:
	if dead: return
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0: _mat.albedo_color = Color(1, 1, 1, 1)
	var dist := distance_to_player()
	# sleep when far away: no animation, slow thinking
	var sleep: bool = dist > SLEEP_DIST and state == WANDER
	if sleep != _sleeping:
		_sleeping = sleep
		anim.active = not sleep
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_think_t -= delta
	var think := _think_t <= 0.0
	if think:
		var dt := 0.5 if _sleeping else (0.1 if state == CHASE else 0.2)
		_think_t = dt
		_think(dist, dt)
	# attacking: stand and swing
	if _attack_t > 0.0:
		_attack_t -= delta
		velocity.x = 0; velocity.z = 0
		_face(player.global_position, delta, 10.0)
		if not _hit_done and _attack_t < 0.48:
			_hit_done = true
			if distance_to_player() < HIT_RANGE and not game.busy:
				hit_player.emit()
	else:
		var speed := 0.0
		match state:
			WANDER: speed = WANDER_SPEED if _wait <= 0.0 else 0.0
			CHASE: speed = CHASE_SPEED
			INVESTIGATE: speed = CHASE_SPEED * 0.6
			RETURN: speed = 1.3
		if think and speed > 0.0:
			_want = steer.direction(global_position, _target, world.obstacles, 0.33, 0.1, speed_now, speed)
		var v := _want * speed
		velocity.x = v.x; velocity.z = v.z
		if state == CHASE and dist < ATTACK_RANGE and _attack_cd <= 0.0 and not game.busy:
			_start_attack()
		elif v.length() > 0.1:
			_face(global_position + v, delta, 4.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	StepUp.try_step(self, velocity, 0.3)
	speed_now = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if _sleeping: return
	if _attack_t <= 0.0:
		if speed_now < 0.12: _play("idle", 0.5)
		else: _play("walk", clampf(speed_now / 2.2 * 0.62, 0.3, 0.75))  # her walk, slowed
	_groan_t -= delta
	if _groan_t <= 0.0 and dist < 24.0:
		_groan_t = randf_range(4.0, 10.0) if state != CHASE else randf_range(2.0, 4.0)
		groan.pitch_scale = randf_range(0.8, 1.1)
		groan.play()

func _think(_dist: float, dt: float) -> void:
	if game.busy:
		detects = false
		return
	detects = _senses()
	if detects:
		if state != CHASE: _groan_t = 0.0
		state = CHASE
		last_known = player.global_position
		_target = last_known
		_lost_t = 0.0
		return
	match state:
		CHASE:
			_lost_t += dt
			_target = last_known
			if _lost_t > LOSE_TIME or Vector2(global_position.x - last_known.x, global_position.z - last_known.z).length() < 1.2:
				state = INVESTIGATE
				_lost_t = 0.0
				_pick_wander(last_known, 5.0)
		INVESTIGATE:
			_lost_t += dt
			if _arrived(): _pick_wander(last_known, 6.0)
			if _lost_t > 12.0:
				state = RETURN
				_target = home
		RETURN:
			if _arrived(1.5): state = WANDER; _pick_wander(home, 7.0)
		WANDER:
			if _wait > 0.0:
				_wait -= dt
			elif _arrived():
				_wait = randf_range(1.5, 5.0)
				_pick_wander(home, 7.0)

func _arrived(r := 0.9) -> bool:
	return Vector2(global_position.x - _target.x, global_position.z - _target.z).length() < r

func _pick_wander(centre: Vector3, r: float) -> void:
	for i in 8:
		var a := randf() * TAU
		var p := centre + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, r)
		if not world.obstacles.is_blocked(Vector2(p.x, p.z), 0.5):
			_target = p
			return
	_target = centre

func _start_attack() -> void:
	_attack_t = 0.9
	_attack_cd = ATTACK_COOLDOWN
	_hit_done = false
	_cur = "punch"
	anim.speed_scale = 1.0
	anim.play("punch", 0.1)

func _face(p: Vector3, delta: float, rate: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.05: return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(rate * delta, 0.0, 1.0))

func _play(n: String, spd: float) -> void:
	anim.speed_scale = spd
	if _cur != n:
		_cur = n
		anim.play(n, 0.35)

## A low wet groan: detuned saw-ish tones with a slow pitch fall and breathy noise (no audio files).
static func _groan() -> AudioStreamWAV:
	if _groan_wav: return _groan_wav
	var rate := 22050
	var n := int(rate * 1.1)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var ph1 := 0.0; var ph2 := 0.0; var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := minf(t * 6.0, 1.0) * clampf((1.1 - t) * 3.0, 0.0, 1.0)
		var f := 78.0 - t * 18.0 + sin(t * 23.0) * 3.0
		ph1 += f / rate; ph2 += f * 1.51 / rate
		var tone := (fmod(ph1, 1.0) * 2.0 - 1.0) * 0.5 + sin(ph2 * TAU) * 0.3
		lp += (tone + rng.randf_range(-0.6, 0.6) * 0.35 - lp) * 0.12
		data.encode_s16(i * 2, int(clampf(lp * env * 1.4, -1.0, 1.0) * 26000.0))
	_groan_wav = AudioStreamWAV.new()
	_groan_wav.format = AudioStreamWAV.FORMAT_16_BITS; _groan_wav.mix_rate = rate; _groan_wav.data = data
	return _groan_wav
