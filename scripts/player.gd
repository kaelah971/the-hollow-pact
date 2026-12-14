extends CharacterBody3D
## Third-person player: WASD + mouse, Shift sprint, Ctrl/C crouch, Space jump.
## Animations are Mixamo / Quaternius clips retargeted to the humanoid profile (AnimUtil).

const WALK_SPEED := 2.45
## The ground speed each locomotion clip was authored at. Playback is scaled by speed / this, so her feet
## stay planted instead of skating: getting this wrong is what makes a character look like she is gliding.
const WALK_CLIP := 1.55
const SPRINT_CLIP := 4.60
const RUN_SPEED := 6.1
const CROUCH_SPEED := 1.25
const SQUEEZE_SPEED := 0.78
const ACCEL := 10.0
const AIR_ACCEL := 3.0
const MOUSE_SENS := 0.0028
const MIN_SPRING := 1.35
const MAX_SPRING := 5.5
const DEFAULT_SPRING := 2.85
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
var squeezing := false
var _squeeze_t := 0.0
var _desired_spring := DEFAULT_SPRING
var _orbit_dragging := false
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
var sword_stance := ""          # "", "forward" (guard in front), or "drag" (Viking low floor-drag)
var _dash_vel := Vector3.ZERO
var _dash_t := 0.0

func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.LOW | Layers.MONSTER
	floor_max_angle = deg_to_rad(40)
	floor_snap_length = 0.35
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim.add_animation_library("", AnimUtil.build_library(anim, skel,
		["idle", "walk", "jog_fwd", "sprint", "crouch_idle", "crouch_fwd", "squeeze",
		"sword_idle", "sword_walk", "sword_run", "sword_drag_idle", "sword_drag_walk", "sword_drag_run",
		"jump_start", "jump_loop", "jump_land", "hit", "death", "pickup", "interact",
		"slash", "slash_1", "slash_2", "slash_3", "dash_slash", "draw_sword", "sheathe_sword",
		"sit_enter", "sit_idle", "sit_exit", "kneel"],
		["jump_start", "jump_land", "hit", "death", "pickup", "interact",
		"slash", "slash_1", "slash_2", "slash_3", "dash_slash", "draw_sword", "sheathe_sword", "sit_enter", "sit_exit"]))
	spring.add_excluded_object(get_rid())
	spring.collision_mask = Layers.WORLD
	spring.spring_length = DEFAULT_SPRING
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

## Smooth forward combat lunge/dash impulse (collision-safe via move_and_slide).
func apply_dash(dir: Vector3, speed: float, duration: float) -> void:
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.01:
		return
	_dash_vel = d.normalized() * speed
	_dash_t = duration

func _play(n: String, speed := 1.0, blend := 0.25) -> void:
	anim.speed_scale = speed
	if _cur_anim != n:
		_cur_anim = n
		anim.play(n, blend)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and controls_enabled:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed and not first_person:
			_desired_spring = clampf(_desired_spring - 0.35, MIN_SPRING, MAX_SPRING)
			spring.spring_length = _desired_spring
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed and not first_person:
			_desired_spring = clampf(_desired_spring + 0.35, MIN_SPRING, MAX_SPRING)
			spring.spring_length = _desired_spring
			return
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_orbit_dragging = event.pressed
		if event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and controls_enabled:
		# Full 360-degree camera orbit: works whenever mouse is captured OR while dragging
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _orbit_dragging:
			yaw = wrapf(yaw - event.relative.x * MOUSE_SENS, -PI, PI)
			# Full vertical look from steep overhead down to looking straight up at treetops/dragon
			var lo := -1.48 if first_person else -1.32
			var hi := 1.48 if first_person else 1.28
			pitch = clampf(pitch - event.relative.y * MOUSE_SENS, lo, hi)
	if event.is_action_pressed("ui_cancel"):
		_orbit_dragging = false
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
	# horizontal movement + tight-tree-gap squeeze/climb detection
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var squeeze_info := _check_tree_squeeze(dir, on_floor)
	squeezing = bool(squeeze_info["active"])
	if squeezing:
		_squeeze_t += delta
		var gap_nudge: Vector3 = squeeze_info["nudge"]
		if gap_nudge.length() > 0.01:
			dir = (dir * 0.72 + gap_nudge * 0.28).normalized()
	else:
		_squeeze_t = 0.0
		model.position.y = lerpf(model.position.y, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	var max_speed := CROUCH_SPEED if crouched else (SQUEEZE_SPEED if squeezing else (RUN_SPEED if sprinting else WALK_SPEED))
	if squeezing:
		# Rhythmic struggle surge as she pushes and climbs between the two trunks
		max_speed *= 0.65 + 0.50 * absf(sin(_squeeze_t * 4.5))
		model.position.y = absf(sin(_squeeze_t * 4.5)) * 0.14
	if _stagger > 0.0:
		_stagger -= delta
		input = Vector2.ZERO
	if _land_lock > 0.0: max_speed *= 0.5
	max_speed *= speed_mult * aim_mult * wade_mult * relic_mult
	var accel := ACCEL if on_floor else AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(dir * max_speed * input.length(), clampf(accel * delta, 0.0, 1.0))
	if _dash_t > 0.0:
		_dash_t = maxf(_dash_t - delta, 0.0)
		hv = _dash_vel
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
	if squeezing and dir.length() > 0.05:
		# Turn her shoulders slightly sideways while pushing/climbing through the narrow gap
		var twist := sin(_squeeze_t * 3.8) * 0.38
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z) + twist, clampf(8.0 * delta, 0.0, 1.0))
	elif speed > 0.18 and input.length() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), clampf(11.0 * delta, 0.0, 1.0))
	_animate(speed)

## Detects when she is pushing into a narrow gap between TWO nearby tree trunks so she visibly
## struggles/squeezes/climbs between them rather than clipping through or freezing silently.
func _check_tree_squeeze(wish_dir: Vector3, on_floor: bool) -> Dictionary:
	var none := {"active": false, "nudge": Vector3.ZERO}
	if not on_floor or crouched or wish_dir.length() < 0.2 or anim_override != "":
		return none
	var parent_node := get_parent()
	if parent_node == null or not ("world" in parent_node):
		return none
	var w = parent_node.world
	if w == null or not ("obstacles" in w) or w.obstacles == null:
		return none
	var pos2 := Vector2(global_position.x, global_position.z)
	var fwd2 := Vector2(wish_dir.x, wish_dir.z).normalized()
	var right2 := Vector2(-fwd2.y, fwd2.x)
	var left_tree := Vector3.ZERO
	var right_tree := Vector3.ZERO
	var best_l := 99.0
	var best_r := 99.0
	for o in w.obstacles.query(pos2 + fwd2 * 0.65, 2.2):
		var ov: Vector3 = o
		if ov.z < 0.35:
			continue
		var rel := Vector2(ov.x, ov.y) - pos2
		var edge_d: float = rel.length() - ov.z
		if edge_d > 1.35:
			continue
		var fwd_dot := rel.normalized().dot(fwd2)
		if fwd_dot < -0.25:
			continue
		var side := rel.dot(right2)
		if side < -0.1 and edge_d < best_l:
			best_l = edge_d
			left_tree = ov
		elif side > 0.1 and edge_d < best_r:
			best_r = edge_d
			right_tree = ov
	if best_l < 1.05 and best_r < 1.05:
		var c_l := Vector2(left_tree.x, left_tree.y)
		var c_r := Vector2(right_tree.x, right_tree.y)
		var gap := c_l.distance_to(c_r) - (left_tree.z + right_tree.z)
		if gap < 1.45 and gap > -0.25:
			var mid := (c_l + c_r) * 0.5
			var to_mid := mid - pos2
			var nudge := Vector3(to_mid.x, 0.0, to_mid.y)
			if nudge.length() > 0.01:
				nudge = nudge.normalized()
			return {"active": true, "nudge": nudge}
	return none

func _animate(speed: float) -> void:
	if anim_override != "": return
	if squeezing:
		_play("squeeze", 1.35, 0.18)
		return
	if speed_mult < 0.9 and speed_mult > 0.0 and speed > 0.3 and is_on_floor() and not crouched:
		_play("walk", clampf(speed / WALK_CLIP, 0.65, 1.35))   # laden: no sprint gait
		return
	if not is_on_floor() and _air_time > 0.05:
		if _since_jump < 0.35: return               # jump_start plays out
		if _air_time > 0.12: _play("jump_loop", 1.0, 0.2)
		return
	if _land_lock > 0.0: return
	if crouched:
		if speed < 0.2: _play("crouch_idle")
		else: _play("crouch_fwd", speed / CROUCH_SPEED * 0.9)
	elif sword_stance == "drag":
		if speed < 0.25: _play("sword_drag_idle")
		elif speed < (WALK_SPEED + RUN_SPEED) * 0.50: _play("sword_drag_walk", clampf(speed / WALK_CLIP, 0.78, 1.55))
		else: _play("sword_drag_run", clampf(speed / SPRINT_CLIP, 0.90, 1.40))
	elif sword_stance == "forward":
		if speed < 0.25: _play("sword_idle")
		elif speed < (WALK_SPEED + RUN_SPEED) * 0.50: _play("sword_walk", clampf(speed / WALK_CLIP, 0.78, 1.55))
		else: _play("sword_run", clampf(speed / SPRINT_CLIP, 0.90, 1.40))
	elif speed < 0.25: _play("idle")
	elif speed < (WALK_SPEED + RUN_SPEED) * 0.50: _play("walk", clampf(speed / WALK_CLIP, 0.75, 1.50))
	else: _play("sprint", clampf(speed / SPRINT_CLIP, 0.90, 1.40))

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
		spring.spring_length = _desired_spring
		fov_base = 70.0
		pitch = clampf(pitch, -1.32, 1.28)
	camera.fov = fov_base
