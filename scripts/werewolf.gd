extends CharacterBody3D
## A werewolf: what the valley's people become at midnight under a full moon. It runs her down on two legs - fast,
## direct, no stalking - but it will not cross into fire or lantern light, and it turns back into a man at dawn and
## flees. Two rifle rounds, four arrows or eight knife blows put it down.

signal died
signal bit(dmg: float)

const RUN_SPEED := 6.6
const PROWL_SPEED := 2.2
const ATTACK_RANGE := 2.1
const HIT_RANGE := 2.7
const ATTACK_COOLDOWN := 1.8
const HP := 8
const SAFE_DIST := 8.5          # it will not come closer than this to a light
const HUNT_RANGE := 60.0

var game: Node
var world: Node3D
var player: CharacterBody3D
var state := 0                  # 0 hunt, 1 prowl at the edge of the light, 2 dying
var hp := HP
var dead := false
var steer := Steering.new()
var model: Node3D
var anim: AnimationPlayer
var _target := Vector3.ZERO
var _want := Vector3.ZERO
var _cur := ""
var _attack_t := 0.0
var _attack_cd := 0.0
var _hit_done := false
var _flash_t := 0.0
var _mat: StandardMaterial3D
var _t := 0.0
var _stun := 0.0
var _think_t := 0.0
var _howl_t := 0.0
var _howl: AudioStreamPlayer3D

static var _howl_wav: AudioStreamWAV

func _ready() -> void:
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.LOW | Layers.MONSTER
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new(); cs.name = "Shape"
	var cap := CapsuleShape3D.new(); cap.radius = 0.45; cap.height = 2.0
	cs.shape = cap; cs.position.y = 1.0
	add_child(cs)
	model = (load("res://assets/werewolf/werewolf.scn") as PackedScene).instantiate()
	add_child(model)
	model.rotation_degrees.x = 7.0          # hunched forward
	model.position.y = -0.04
	var mi: MeshInstance3D = model.find_child("Mesh_0", true, false)
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = load("res://assets/werewolf/werewolf_albedo.png")
	_mat.roughness = 0.95
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim = AnimationPlayer.new()
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	anim.add_animation_library("", AnimUtil.build_library(anim, skel, ["idle", "walk", "sprint", "punch"], ["punch"]))
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_howl = AudioStreamPlayer3D.new()
	_howl.stream = _make_howl()
	_howl.max_distance = 80.0
	_howl.unit_size = 12.0
	_howl.position.y = 1.8
	add_child(_howl)
	_play("idle", 0.8)

## The change: from crouched and small to a hulking wolf in a burst of dark air, with a howl.
func appear(from := Vector3.ZERO) -> void:
	if from != Vector3.ZERO: global_position = from
	scale = Vector3.ONE * 0.55
	model.position.y = -0.6
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE * 1.12, 0.9)
	tw.tween_property(model, "position:y", -0.04, 0.9)
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 40; p.lifetime = 1.2; p.explosiveness = 0.9
	var qm := QuadMesh.new(); qm.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.25, 0.18, 0.22, 0.7)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 180.0
	p.initial_velocity_min = 0.6; p.initial_velocity_max = 2.6
	add_child(p)
	p.global_position = global_position + Vector3(0, 1.0, 0)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	_howl_t = 0.35

func eye_position() -> Vector3:
	return global_position + Vector3(0, 1.9, 0)

func distance_to_player() -> float:
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

func danger_range() -> float:
	return 24.0

## Struck: flash, stagger, and die when its luck runs out.
func take_damage(dmg: int, from: Vector3) -> void:
	if dead: return
	hp -= dmg
	_flash_t = 0.14
	_mat.albedo_color = Color(1.8, 0.6, 0.55)
	var away := global_position - from; away.y = 0
	if away.length() > 0.01:
		velocity.x = away.normalized().x * 3.0
		velocity.z = away.normalized().z * 3.0
	game.event("werewolf hurt")
	if hp <= 0: _die()

func _die() -> void:
	dead = true
	state = 2
	set_physics_process(false)
	var shape := get_node_or_null("Shape") as CollisionShape3D
	if shape: shape.set_deferred("disabled", true)
	anim.stop()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model, "rotation:x", -PI * 0.5 + 0.2, 0.7)
	tw.tween_property(model, "position:y", 0.4, 0.7)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tw.chain().tween_property(_mat, "albedo_color:a", 0.0, 2.5).set_delay(5.0)
	tw.chain().tween_callback(queue_free)
	died.emit()

## Dawn: it stops, then runs for the trees and is gone.
func flee_at_dawn() -> void:
	if dead: return
	state = 3
	var away := global_position - player.global_position; away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
	_target = global_position + away * 40.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(model, "scale", Vector3.ONE * 0.55, 0.8)
	tw.parallel().tween_property(_mat, "albedo_color:a", 0.0, 0.8)
	tw.tween_callback(queue_free)

## Dazed by a ward: it cannot move for a moment.
func stun(seconds: float) -> void:
	_stun = maxf(_stun, seconds)
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	if dead or state == 3: return
	if _stun > 0.0:
		_stun -= delta
		velocity.x = 0; velocity.z = 0
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		return
	_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0: _mat.albedo_color = Color(1, 1, 1, 1)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if _howl_t > 0.0:
		_howl_t -= delta
		if _howl_t <= 0.0:
			_howl.pitch_scale = randf_range(0.92, 1.05)
			_howl.play()
	var dist := distance_to_player()
	var safe: bool = game.is_in_safe_zone(player.global_position)
	# attack
	if _attack_t > 0.0:
		_attack_t -= delta
		velocity.x = 0; velocity.z = 0
		_face(player.global_position, delta, 12.0)
		if not _hit_done and _attack_t < 0.45:
			_hit_done = true
			if distance_to_player() < HIT_RANGE and not game.busy:
				bit.emit(24.0)
	else:
		var speed := 0.0
		if safe and dist < SAFE_DIST:
			state = 1
			# prowl around the edge of the light, never into it
			var to := global_position - player.global_position; to.y = 0
			var dir := to.normalized() if to.length() > 0.1 else Vector3(1, 0, 0)
			_target = player.global_position + dir * SAFE_DIST
			speed = PROWL_SPEED
		elif dist < HUNT_RANGE:
			state = 0
			_target = player.global_position
			speed = RUN_SPEED
			if dist < ATTACK_RANGE and _attack_cd <= 0.0 and not game.busy:
				_attack_t = 0.85
				_attack_cd = ATTACK_COOLDOWN
				_hit_done = false
				_play("punch", 1.3)
				game.event("werewolf attacks")
		_think_t -= delta
		if _think_t <= 0.0:
			_think_t = 0.12
			_want = steer.direction(global_position, _target, world.obstacles, 0.45, 0.12, speed_now(), speed)
		var v := _want * speed
		velocity.x = v.x; velocity.z = v.z
		if v.length() > 0.1: _face(global_position + v, delta, 6.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	StepUp.try_step(self, velocity, 0.35)
	if _attack_t <= 0.0:
		if speed_now() < 0.3: _play("idle", 0.7)
		else: _play("sprint" if state == 0 else "walk", clampf(speed_now() / 5.0, 0.5, 1.4))

func speed_now() -> float:
	return Vector2(get_real_velocity().x, get_real_velocity().z).length()

func _face(p: Vector3, delta: float, rate: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.05: return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(rate * delta, 0.0, 1.0))

func _play(n: String, spd: float) -> void:
	anim.speed_scale = spd
	if _cur != n:
		_cur = n
		anim.play(n, 0.3)

## A long rising howl (no audio files).
static func _make_howl() -> AudioStreamWAV:
	if _howl_wav: return _howl_wav
	var rate := 22050
	var n := int(rate * 1.9)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := minf(t * 3.5, 1.0) * clampf((1.9 - t) * 1.6, 0.0, 1.0)
		var f := 210.0 + 150.0 * sin(PI * clampf(t / 1.6, 0.0, 1.0)) + sin(t * 17.0) * 6.0
		ph += f / rate
		var s := sin(ph * TAU) * 0.55 + sin(ph * TAU * 2.0) * 0.25 + rng.randf_range(-0.2, 0.2)
		lp += (s - lp) * 0.18
		data.encode_s16(i * 2, int(clampf(lp * env, -1.0, 1.0) * 28000.0))
	_howl_wav = AudioStreamWAV.new()
	_howl_wav.format = AudioStreamWAV.FORMAT_16_BITS; _howl_wav.mix_rate = rate; _howl_wav.data = data
	return _howl_wav
