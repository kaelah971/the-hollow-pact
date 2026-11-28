extends CharacterBody3D
## Third-person player: WASD + mouse look, Shift sprint, idle/walk/run animations retargeted from Mixamo clips.

const WALK_SPEED := 2.2
const RUN_SPEED := 5.6
const ACCEL := 10.0
const MOUSE_SENS := 0.0025
const GRAVITY := 18.0

@onready var model: Node3D = $Model
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var cam_pivot: Node3D = $CamPivot
@onready var spring: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D

var yaw := 0.0
var pitch := -0.15
var controls_enabled := true
var auto_input := Vector2.ZERO  # used by automated screenshot runs
var auto_sprint := false
var _cur_anim := ""

func _ready() -> void:
	_setup_animations()
	spring.add_excluded_object(get_rid())
	_play("idle")
	model.rotation.y = PI  # face away from the camera (forward, -Z) at spawn

func _setup_animations() -> void:
	# Clips are retargeted on import to the humanoid profile (%GeneralSkeleton:<Bone>).
	# Re-point them to this model's skeleton path and strip root translation so clips stay in place.
	var lib := AnimationLibrary.new()
	var skel_path := String(anim.get_node(anim.root_node).get_path_to(model.find_child("GeneralSkeleton", true, false)))
	for n in ["idle", "walk", "sprint"]:
		var a: Animation = (load("res://anim/%s.res" % n) as Animation).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			var p := String(a.track_get_path(i))
			p = p.replace("%GeneralSkeleton", skel_path)
			a.track_set_path(i, NodePath(p))
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and p.ends_with(":Hips"):
				for k in a.track_get_key_count(i):
					var v: Vector3 = a.track_get_key_value(i, k)
					a.track_set_key_value(i, k, Vector3(0, v.y, 0))
		a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(n, a)
	anim.add_animation_library("", lib)

func _play(n: String, speed := 1.0) -> void:
	anim.speed_scale = speed
	if _cur_anim != n:
		_cur_anim = n
		anim.play(n, 0.25)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and controls_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clamp(pitch - event.relative.y * MOUSE_SENS, -1.1, 0.5)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	var sprint := false
	if controls_enabled:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		if auto_input != Vector2.ZERO:
			input = auto_input; sprint = auto_sprint
	input = input.limit_length(1.0)
	cam_pivot.rotation = Vector3(pitch, yaw, 0)
	var dir := (Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y))
	var target_speed := (RUN_SPEED if sprint else WALK_SPEED) * input.length()
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(dir * target_speed, clamp(ACCEL * delta, 0, 1))
	velocity.x = hv.x; velocity.z = hv.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	var speed := hv.length()
	if speed > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(hv.x, hv.z), clamp(10.0 * delta, 0, 1))
	if speed < 0.3:
		_play("idle")
	elif speed < (WALK_SPEED + RUN_SPEED) * 0.5:
		_play("walk", speed / WALK_SPEED * 0.95)
	else:
		_play("sprint", speed / RUN_SPEED)

func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
