extends CharacterBody3D
## Third-person player: WASD + mouse, Shift sprint, Ctrl/C crouch, Space jump.
## Animations are Mixamo / Quaternius clips retargeted to the humanoid profile (AnimUtil).

const WALK_SPEED := 1.85
## The ground speed each locomotion clip was authored at. Playback is scaled by speed / this, so her feet
## stay planted instead of skating: getting this wrong is what makes a character look like she is gliding.
const WALK_CLIP := 1.45
const SPRINT_CLIP := 4.30
const RUN_SPEED := 5.6
const CROUCH_SPEED := 1.25
const ACCEL := 10.0
const AIR_ACCEL := 3.0
const MOUSE_SENS := 0.0025
const GRAVITY := 18.0
const JUMP_VELOCITY := 5.4       # ~0.8 m apex: logs, rubble, low walls; never a tree
const COYOTE := 0.12
const STEP_HEIGHT := 0.25         # thresholds and slabs; logs (0.35 m) and low walls still need a jump
const STAND_HEIGHT := 1.7
const CROUCH_HEIGHT := 1.1
const CAM_STAND := 1.55
const CAM_FIRST := 1.63          # eye height in first person
const CAM_CROUCH := 1.0

@onready var model: Node3D = $Model
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var cam_pivot: Node3D = $CamPivot
@onready var spring: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D
@onready var collision: CollisionShape3D = $Collision

var yaw := 0.0
var pitch := -0.15
var controls_enabled := true
var auto_input := Vector2.ZERO   # automated test runs
var auto_sprint := false
var auto_crouch := false
var auto_jump := false
var crouched := false
var sprinting := false
var _cur_anim := ""
var _air_time := 0.0
var _since_jump := 9.0
var _land_lock := 0.0
var _jump_held := false
var jump_count := 0
var pilot_target = null          # test autopilot: Vector3 to walk to (null = off)
var pilot_crouch := false
var pilot_sprint := false
var pilot_field: ObstacleField
var pilot_hold: Callable          # careful mode: returns true while she should stay still (a monster is looking)
var _pilot_steer := Steering.new()
var _pilot_stuck := 0.0
signal pilot_arrived
var anim_override := ""          # cutscenes (intro, pickup) drive the animation directly
var first_person := false         # V: first person, otherwise the over-the-shoulder camera
var cam_orbit := 0.0              # debug/capture only: swing the camera around her to watch a gait
var fov_base := 70.0              # the resting field of view for the current camera mode
var cam_height_override := -1.0  # cutscenes move the camera pivot (>= 0 overrides)
var speed_mult := 1.0            # carrying a kill slows her; actions (slash, pick up) hold her still
var aim_mult := 1.0              # aiming a bow slows her to a walk
var wade_mult := 1.0             # wading in the swamp slows her
var wade_dip := 0.0             # ... and sinking into it pulls the camera down with her
var relic_mult := 1.0           # a relic on her back is a weight she carries

func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.LOW | Layers.MONSTER
	floor_max_angle = deg_to_rad(40)
	floor_snap_length = 0.35
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim.add_animation_library("", AnimUtil.build_library(anim, skel,
		["idle", "walk", "sprint", "crouch_idle", "crouch_fwd", "jump_start", "jump_loop", "jump_land", "hit", "death", "pickup", "interact",
		"slash", "sit_enter", "sit_idle", "sit_exit", "kneel"],
		["jump_start", "jump_land", "hit", "death", "pickup", "interact", "slash", "sit_enter", "sit_exit"]))
	spring.add_excluded_object(get_rid())
	spring.collision_mask = Layers.WORLD
	_play("idle")
	model.rotation.y = PI  # face away from the camera (forward, -Z) at spawn

func play_override(n: String, speed := 1.0, from_end := false) -> void:
	anim_override = n
	_cur_anim = n
	anim.speed_scale = 1.0
	if from_end: anim.play_backwards(n, 0.0)
	else: anim.play(n, 0.15, speed)

func clear_override() -> void:
	anim_override = ""
	_cur_anim = ""

func _play(n: String, speed := 1.0, blend := 0.25) -> void:
	anim.speed_scale = speed
	if _cur_anim != n:
		_cur_anim = n
		anim.play(n, blend)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and controls_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and controls_enabled:
		yaw -= event.relative.x * MOUSE_SENS
		# look anywhere: straight up and down in first person, and as far as the over-the-shoulder rig can
		# go without the camera climbing inside her back
		var lo := -1.45 if first_person else -1.15
		var hi := 1.45 if first_person else 1.35
		pitch = clamp(pitch - event.relative.y * MOUSE_SENS, lo, hi)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## How far her movement can be heard (metres). Zombies use it; crouching is silent.
func noise_radius() -> float:
	var hv := Vector2(velocity.x, velocity.z).length()
	if crouched or hv < 0.3: return 0.0
	if not is_on_floor(): return 4.0
	return 22.0 if sprinting else 6.0

func chest_position() -> Vector3:
	return global_position + Vector3(0, 0.75 if crouched else 1.3, 0)

func _set_crouch(on: bool) -> void:
	if on == crouched: return
	crouched = on
	var cap := collision.shape as CapsuleShape3D
	cap.height = CROUCH_HEIGHT if on else STAND_HEIGHT
	collision.position.y = cap.height * 0.5

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var want_sprint := false
	var want_crouch := false
	var want_jump := false
	if controls_enabled:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		want_sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		want_crouch = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
		var jump_key := Input.is_physical_key_pressed(KEY_SPACE)
		want_jump = jump_key and not _jump_held
		_jump_held = jump_key
		if auto_input != Vector2.ZERO or auto_crouch or auto_jump:
			input = auto_input; want_sprint = auto_sprint; want_crouch = auto_crouch
			want_jump = auto_jump; auto_jump = false
		if pilot_target != null and pilot_field != null:
			var tgt: Vector3 = pilot_target
			if Vector2(tgt.x - global_position.x, tgt.z - global_position.z).length() < 1.0:
				pilot_target = null
				pilot_arrived.emit()
			else:
				var hs := Vector2(velocity.x, velocity.z).length()
				var holding: bool = pilot_hold.is_valid() and pilot_hold.call()
				var d := _pilot_steer.direction(global_position, tgt, pilot_field, 0.35, delta, hs, 2.0)
				if d.length() > 0.01: yaw = atan2(-d.x, -d.z)
				input = Vector2.ZERO if holding else Vector2(0, -1)
				want_sprint = pilot_sprint; want_crouch = pilot_crouch
				# blocked by something low (a log, rubble): jump it
				_pilot_stuck = _pilot_stuck + delta if (is_on_wall() and hs < 0.6) else 0.0
				if _pilot_stuck > 0.35:
					_pilot_stuck = 0.0
					want_crouch = false; want_jump = true
	input = input.limit_length(1.0)
	var on_floor := is_on_floor()
	_air_time = 0.0 if on_floor else _air_time + delta
	_since_jump += delta
	_land_lock = maxf(_land_lock - delta, 0.0)
	# crouch (standing up is automatic when the key is released; jumping stands her up)
	_set_crouch(want_crouch and on_floor and not want_jump)
	sprinting = want_sprint and not crouched and input.length() > 0.1
	# camera
	cam_pivot.rotation = Vector3(pitch, yaw + cam_orbit, 0)
	if cam_height_override >= 0.0: cam_pivot.position.y = cam_height_override
	else: cam_pivot.position.y = lerpf(cam_pivot.position.y, (CAM_CROUCH if crouched else CAM_STAND) - wade_dip, clampf(8.0 * delta, 0.0, 1.0))
	# horizontal movement
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var max_speed := CROUCH_SPEED if crouched else (RUN_SPEED if sprinting else WALK_SPEED)
	if _stagger > 0.0:
		_stagger -= delta
		input = Vector2.ZERO
	if _land_lock > 0.0: max_speed *= 0.5
	max_speed *= speed_mult * aim_mult * wade_mult * relic_mult
	var accel := ACCEL if on_floor else AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(dir * max_speed * input.length(), clampf(accel * delta, 0.0, 1.0))
	velocity.x = hv.x; velocity.z = hv.z
	# vertical: jump with a little coyote time
	if want_jump and _air_time < COYOTE and _since_jump > 0.3 and controls_enabled:
		velocity.y = JUMP_VELOCITY
		_since_jump = 0.0
		jump_count += 1
		_play("jump_start", 1.8, 0.1)
		floor_snap_length = 0.0
	elif on_floor:
		velocity.y = 0.0
		floor_snap_length = 0.35
	else:
		velocity.y -= GRAVITY * delta
	var was_air := _air_time > 0.25
	move_and_slide()
	if input.length() > 0.1: StepUp.try_step(self, dir, STEP_HEIGHT)
	if is_on_floor() and was_air and anim_override == "":
		_land_lock = 0.3
		_play("jump_land", 1.6, 0.08)
	# facing
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.2 and input.length() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), clampf(10.0 * delta, 0.0, 1.0))
	_animate(speed)

func _animate(speed: float) -> void:
	if anim_override != "": return
	if speed_mult < 0.9 and speed_mult > 0.0 and speed > 0.3 and is_on_floor() and not crouched:
		_play("walk", speed / WALK_CLIP)   # laden: no sprint gait
		return
	if not is_on_floor() and _air_time > 0.05:
		if _since_jump < 0.35: return               # jump_start plays out
		if _air_time > 0.12: _play("jump_loop", 1.0, 0.2)
		return
	if _land_lock > 0.0: return
	if crouched:
		if speed < 0.2: _play("crouch_idle")
		else: _play("crouch_fwd", speed / CROUCH_SPEED * 0.9)
	elif speed < 0.3: _play("idle")
	elif speed < (WALK_SPEED + RUN_SPEED) * 0.5: _play("walk", speed / WALK_SPEED * 0.95)
	else: _play("sprint", speed / RUN_SPEED)

var _stagger := 0.0

## Struck by a monster: stagger back a step with the hit reaction.
func take_hit(from: Vector3) -> void:
	var away := global_position - from; away.y = 0
	away = away.normalized() if away.length() > 0.01 else -global_transform.basis.z
	velocity.x = away.x * 4.0; velocity.z = away.z * 4.0
	_stagger = 0.45
	play_override("hit", 1.4)
	get_tree().create_timer(0.55).timeout.connect(func(): if anim_override == "hit": clear_override())

func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO

## Eye height for the current camera mode (also used when crouching).
func eye_height() -> float:
	if first_person: return CAM_FIRST - (0.35 if crouched else 0.0)
	return CAM_CROUCH if crouched else CAM_STAND

## V: switch between the over-the-shoulder camera and first person. The body mesh is hidden in first person (the
## held weapon stays, so she can see what is in her hands) and the camera sits at eye height.
func toggle_camera() -> void:
	set_camera_mode(not first_person)

func set_camera_mode(fp: bool) -> void:
	first_person = fp
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = not fp
	if first_person:
		spring.spring_length = 0.0
		cam_pivot.position.y = eye_height()
		fov_base = 78.0
		if pitch > 1.0: pitch = 1.0
	else:
		spring.spring_length = 2.5
		fov_base = 70.0
		if pitch > 0.5: pitch = 0.5
	camera.fov = fov_base
