class_name HollowPlayer
extends CharacterBody3D
## Protagonist controller for The Hollow Pact (Phase 1 Greybox Prototype).
## Decoupled architecture: parent handles physics, camera, melee hitbox, boat state, and IInteractable scanner;
## child `VisualMesh` holds the GDD Blue (#2563EB) capsule placeholder for Phase 2 drop-in replacement.

signal interaction_result(result: Dictionary)
signal attack_performed(hit_nodes: Array)
signal focused_changed(interactable: Interactable)
signal boat_fish_requested(boat: SwampBoat)
signal quick_use_requested(category: String)
signal toggle_backpack_requested()
signal toggle_journal_requested()
signal perfect_dodge_triggered()
signal parry_succeeded(attacker: Node)
signal combat_skill_used(skill_name: String, message: String)

const WALK_SPEED := 5.2
const SPRINT_SPEED := 8.8
const DODGE_SPEED := 13.0
const DODGE_DURATION := 0.22
const DODGE_COOLDOWN := 0.65
const EXHAUSTED_SPEED_MULT := 0.68
const JUMP_VELOCITY := 6.2
const GRAVITY := 18.0
const MOUSE_SENS := 0.0028
const MIN_SPRING := 2.2
const MAX_SPRING := 7.6
const DEFAULT_SPRING := 4.2
const OTS_SHOULDER_OFFSET := Vector3(0.58, 0.16, 0.0)
const ATTACK_COOLDOWN := 0.36
const HEAVY_COOLDOWN := 2.4
const WHIRLWIND_COOLDOWN := 5.0
const FOCUS_COOLDOWN := 10.0
const FOCUS_DURATION := 6.0
const ATTACK_RANGE := 2.6
const PROTAGONIST_COLOR := Color(0.145, 0.388, 0.922)  # #2563EB (GDD Section 9)
const SWORD_DRAW_TIME := 0.78
const AUTO_SHEATHE_DELAY := 6.5
const GRIP_LOCAL_POS := Vector3(0.002, 0.078, 0.010)
const GRIP_LOCAL_ROT := Vector3(0.0, 0.0, deg_to_rad(107.0))

var survival: HollowSurvival = null
var world_ref: HollowWorldBuilder = null
var mouse_sens: float = MOUSE_SENS
var yaw: float = 0.0
var pitch: float = -0.24
var controls_enabled: bool = true
var first_person: bool = false
var auto_move: Vector2 = Vector2.ZERO
var auto_sprint: bool = false
var auto_jump: bool = false

var current_boat: SwampBoat = null
var focused_interactable: Interactable = null
var carrying_node: Node3D = null  # Hook for Milestone 4 NPC rescue carry
var is_sprinting_now: bool = false
var is_rowing_now: bool = false
var in_water: bool = false
var is_swimming: bool = false
var water_depth: float = 0.0
var camera_underwater_depth: float = 0.0
var _water_jump_timer: float = 0.0
var _ripple_timer: float = 0.0
var _swim_bob_t: float = 0.0
var _swim_stroke_t: float = 0.0
var _swim_blend: float = 0.0
var _swim_move_blend: float = 0.0
var _last_stroke_cycle: int = -1
var _step_timer: float = 0.0
var _oar_timer: float = 0.0
var _was_in_water: bool = false

var _visual_mesh: Node3D
var _heroine_holder: Node3D = null
var _skeleton: Skeleton3D = null
var _swim_bones: Dictionary = {}
var _anim_player: AnimationPlayer = null
var _cur_anim: String = ""
var _sword_hand: BoneAttachment3D = null
var _sword_back: BoneAttachment3D = null
var _sword_node: Node3D = null
var _scabbard_node: Node3D = null
var _sword_drawn: bool = false
var _manual_drawn: bool = false
var _draw_timer: float = -1.0
var _draw_stage: int = 0
var _is_sheathing: bool = false
var _sheathe_idle_t: float = -1.0
var _combo_step: int = 0
var _combo_window: float = 0.0
var _active_slash_clip: String = "slash_1"
var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _collision: CollisionShape3D
var _slash_mesh: MeshInstance3D
var _slash_timer: float = 0.0
var _attack_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _desired_spring: float = DEFAULT_SPRING
var _hitstop_timer: float = 0.0
var _cam_shake_offset: Vector3 = Vector3.ZERO
var _cam_shake_roll: float = 0.0
var _heavy_cd: float = 0.0
var _whirlwind_cd: float = 0.0
var _focus_cd: float = 0.0
var _focus_active_t: float = 0.0
var _perfect_dodge_empowered: bool = false
var _perfect_dodge_empower_t: float = 0.0
var _slowmo_end_msec: int = 0
var _boss_pullback_blend: float = 0.0
var is_blocking: bool = false
var _parry_window_t: float = 0.0
var _parry_cd: float = 0.0
var ultimate_charge: float = 45.0 # ENERGY 0..100 — gained by hits/kills/parries, lost when struck, spent on Sky-Suspend, air attacks & the [Q] finisher.
var is_suspending: bool = false # Sky-Suspend: hanging in the air (hold Space after the jump apex), draining Energy.
var _suspend_fx_t: float = 0.0
signal energy_changed(value: float, delta: float)

func _ready() -> void:
	name = "Player"
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(54.0)
	floor_snap_length = 0.42
	_build_structure()

func _build_structure() -> void:
	# Parent collider
	_collision = CollisionShape3D.new()
	_collision.name = "Collision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.75
	_collision.shape = cap
	_collision.position = Vector3(0.0, 0.875, 0.0)
	add_child(_collision)

	# Isolated VisualMesh child (GDD Section 2 & 9 -> Phase 2 Heroine 3D rig + animations)
	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	var heroine_holder := HollowVisuals.mount_scene(_visual_mesh, "res://assets/player/female.glb", 1.75, 1, 180.0, Vector3.ZERO)
	_heroine_holder = heroine_holder
	if heroine_holder != null:
		var model_root: Node = heroine_holder.get_child(0)
		var skel := model_root.find_child("GeneralSkeleton", true, false) as Skeleton3D
		if skel != null:
			_skeleton = skel
			_cache_swim_bones(skel)
			_anim_player = AnimationPlayer.new()
			_anim_player.name = "HeroineAnim"
			heroine_holder.add_child(_anim_player)
			_anim_player.root_node = _anim_player.get_path_to(model_root)
			_anim_player.add_animation_library("", AnimUtil.build_library(
				_anim_player,
				skel,
				["idle", "walk", "sprint", "jump_loop", "slash", "slash_1", "slash_2", "slash_3",
				"draw_sword", "sheathe_sword", "sword_idle", "sword_walk", "sword_run", "sit_idle"],
				["slash", "slash_1", "slash_2", "slash_3", "draw_sword", "sheathe_sword"]
			))
			_build_sword_and_scabbard(skel)
			_play_heroine_anim("idle")
	else:
		var body_mi := MeshInstance3D.new()
		body_mi.name = "CapsuleBody"
		var cm := CapsuleMesh.new()
		cm.radius = 0.38
		cm.height = 1.75
		body_mi.mesh = cm
		body_mi.position = Vector3(0.0, 0.875, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = PROTAGONIST_COLOR
		mat.roughness = 0.65
		body_mi.material_override = mat
		_visual_mesh.add_child(body_mi)

	# Simple melee arc cue inside VisualMesh
	_slash_mesh = MeshInstance3D.new()
	_slash_mesh.name = "MeleeArcCue"
	var sm := BoxMesh.new()
	sm.size = Vector3(1.5, 0.08, 0.9)
	_slash_mesh.mesh = sm
	_slash_mesh.position = Vector3(0.0, 1.05, -1.2)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.92, 0.45, 0.7)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.85, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mesh.material_override = smat
	_slash_mesh.visible = false
	_visual_mesh.add_child(_slash_mesh)

	# Third-person camera rig
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CamPivot"
	_cam_pivot.position = Vector3(0.0, 1.55, 0.0)
	add_child(_cam_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "SpringArm3D"
	_spring_arm.position = OTS_SHOULDER_OFFSET
	_spring_arm.spring_length = DEFAULT_SPRING
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring_arm)

	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = 72.0
	_camera.near = 0.1
	_camera.far = 360.0
	_spring_arm.add_child(_camera)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif current_boat != null:
				boat_fish_requested.emit(current_boat)
			elif Input.is_key_pressed(KEY_SHIFT):
				perform_heavy_cleave()
			else:
				perform_attack()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif current_boat == null:
				start_block_or_parry()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_desired_spring = clampf(_desired_spring - 0.5, MIN_SPRING, MAX_SPRING)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_desired_spring = clampf(_desired_spring + 0.5, MIN_SPRING, MAX_SPRING)
	elif event is InputEventMouseButton and not event.pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			stop_blocking()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * mouse_sens
		pitch = clampf(pitch - mm.relative.y * mouse_sens, -1.15, 0.85)
	elif event is InputEventKey and not event.pressed:
		if (event as InputEventKey).keycode == KEY_F:
			stop_blocking()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif ke.keycode == KEY_V:
			first_person = not first_person
			_visual_mesh.visible = not first_person
		elif ke.keycode == KEY_E:
			try_interact()
		elif ke.keycode == KEY_F:
			if current_boat != null:
				boat_fish_requested.emit(current_boat)
			else:
				start_block_or_parry()
		elif ke.keycode == KEY_X:
			if current_boat == null:
				perform_heavy_cleave()
		elif ke.keycode == KEY_Q:
			if current_boat == null:
				perform_ultimate_or_whirlwind()
		elif ke.keycode == KEY_R:
			perform_heal_potion()
		elif ke.keycode == KEY_G:
			toggle_sword()
		elif ke.keycode == KEY_CTRL or ke.keycode == KEY_C:
			perform_dodge()
		elif ke.keycode == KEY_TAB or ke.keycode == KEY_I:
			toggle_backpack_requested.emit()
		elif ke.keycode == KEY_J:
			toggle_journal_requested.emit()
		elif ke.keycode == KEY_1:
			quick_use_requested.emit("food")
		elif ke.keycode == KEY_2:
			quick_use_requested.emit("drink")
		elif ke.keycode == KEY_3:
			quick_use_requested.emit("medical")

func _process(delta: float) -> void:
	# Restore real-time Engine.time_scale cleanly after Perfect Dodge 0.30s slow-motion flash!
	if _slowmo_end_msec > 0 and Time.get_ticks_msec() >= _slowmo_end_msec:
		_slowmo_end_msec = 0
		Engine.time_scale = 1.0
	# Apply procedural two-hand breaststroke / water-treading skeleton pose AFTER AnimationPlayer updates!
	_apply_swimming_pose(delta)

func _cache_swim_bones(skel: Skeleton3D) -> void:
	var lookup := {
		"hips": ["Hips", "mixamorig:Hips"],
		"spine": ["Spine", "mixamorig:Spine"],
		"chest": ["Chest", "Spine1", "mixamorig:Spine1"],
		"upper_chest": ["UpperChest", "Spine2", "mixamorig:Spine2"],
		"neck": ["Neck", "mixamorig:Neck"],
		"head": ["Head", "mixamorig:Head"],
		"l_shoulder": ["LeftShoulder", "mixamorig:LeftShoulder"],
		"l_uarm": ["LeftUpperArm", "LeftArm", "mixamorig:LeftArm"],
		"l_farm": ["LeftLowerArm", "LeftForeArm", "mixamorig:LeftForeArm"],
		"r_shoulder": ["RightShoulder", "mixamorig:RightShoulder"],
		"r_uarm": ["RightUpperArm", "RightArm", "mixamorig:RightArm"],
		"r_farm": ["RightLowerArm", "RightForeArm", "mixamorig:RightForeArm"],
		"l_uleg": ["LeftUpperLeg", "LeftUpLeg", "mixamorig:LeftUpLeg"],
		"l_lleg": ["LeftLowerLeg", "LeftLeg", "mixamorig:LeftLeg"],
		"r_uleg": ["RightUpperLeg", "RightUpLeg", "mixamorig:RightUpLeg"],
		"r_lleg": ["RightLowerLeg", "RightLeg", "mixamorig:RightLeg"],
	}
	for k in lookup.keys():
		var idx := -1
		for candidate in lookup[k]:
			idx = skel.find_bone(String(candidate))
			if idx >= 0:
				break
		_swim_bones[k] = idx

func _set_bone_swim_rot(key: String, euler_deg: Vector3, blend: float) -> void:
	var idx: int = int(_swim_bones.get(key, -1))
	if idx < 0 or _skeleton == null or blend <= 0.001:
		return
	var target_q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	var cur_q := _skeleton.get_bone_pose_rotation(idx)
	_skeleton.set_bone_pose_rotation(idx, cur_q.slerp(target_q, clampf(blend, 0.0, 1.0)))

func _apply_swimming_pose(delta: float) -> void:
	if _heroine_holder == null:
		return
	var target_blend := 1.0 if (is_swimming and current_boat == null) else 0.0
	_swim_blend = lerpf(_swim_blend, target_blend, clampf(delta * 7.5, 0.0, 1.0))

	var hspeed := Vector2(velocity.x, velocity.z).length()
	var moving_in_water := is_swimming and hspeed > 0.45
	_swim_move_blend = lerpf(_swim_move_blend, 1.0 if moving_in_water else 0.0, clampf(delta * 6.0, 0.0, 1.0))

	if _swim_blend <= 0.005:
		_heroine_holder.rotation.x = 0.0
		_heroine_holder.position.y = 0.0
		return

	# Auto-sheathe sword while swimming so BOTH hands are genuinely free to stroke through the water!
	if _swim_blend > 0.25 and _sword_drawn:
		_place_sword_sheathed()

	# Advance biomechanical stroke cycle (1.15 strokes/s active breaststroke, 0.85 sculls/s treading water)
	var stroke_rate := lerpf(0.85, 1.18, _swim_move_blend)
	_swim_stroke_t += delta * stroke_rate
	var phase := fmod(_swim_stroke_t, 1.0)
	var cyc := int(floor(_swim_stroke_t))

	# Smoothly pitch torso forward (~54° horizontal breaststroke when moving, ~12° upright when treading!)
	var body_pitch := lerpf(deg_to_rad(12.0), deg_to_rad(54.0), _swim_move_blend)
	var bob_y := sin(_swim_stroke_t * TAU) * 0.045
	_heroine_holder.rotation.x = body_pitch * _swim_blend
	_heroine_holder.position.y = (lerpf(0.18, 0.44, _swim_move_blend) + bob_y) * _swim_blend

	if _skeleton == null:
		return

	# Keep neck & head lifted gracefully above the waterline looking ahead!
	var head_lift := lerpf(-10.0, -46.0, _swim_move_blend)
	_set_bone_swim_rot("spine", Vector3(lerpf(4.0, 10.0, _swim_move_blend), 0.0, 0.0), _swim_blend)
	_set_bone_swim_rot("neck", Vector3(head_lift * 0.45, 0.0, 0.0), _swim_blend)
	_set_bone_swim_rot("head", Vector3(head_lift * 0.60, 0.0, 0.0), _swim_blend)

	# --- TWO-HAND SYNCHRONIZED BREASTSTROKE ARM CYCLE ---
	# Phase 0.00..0.24: Forward Reach & Glide (both hands extended forward together)
	# Phase 0.24..0.60: Wide Outsweep & Power Pull (both hands sweep wide outward & pull back!)
	# Phase 0.60..0.80: Insweep under chest
	# Phase 0.80..1.00: Tucked Forward Recovery
	var b_arm_pitch: float   # Forward/back swing of UpperArm
	var b_arm_spread: float  # Symmetrical outward abduction (wide sweep!)
	var b_arm_roll: float
	var b_elbow_bend: float
	if phase < 0.24:
		var k := phase / 0.24
		b_arm_pitch = lerpf(-118.0, -132.0, k)
		b_arm_spread = lerpf(14.0, 22.0, k)
		b_arm_roll = 10.0
		b_elbow_bend = lerpf(32.0, 12.0, k)
	elif phase < 0.60:
		var k := (phase - 0.24) / 0.36
		# Wide sweeping catch -> strong backward pull through water!
		b_arm_pitch = lerpf(-132.0, -28.0, k)
		b_arm_spread = lerpf(22.0, 82.0, sin(k * PI * 0.85))
		b_arm_roll = lerpf(10.0, 35.0, k)
		b_elbow_bend = lerpf(12.0, 68.0, sin(k * PI * 0.8))
	elif phase < 0.80:
		var k := (phase - 0.60) / 0.20
		# Insweep beneath chest
		b_arm_pitch = lerpf(-28.0, -76.0, k)
		b_arm_spread = lerpf(62.0, 16.0, k)
		b_arm_roll = lerpf(35.0, 18.0, k)
		b_elbow_bend = lerpf(68.0, 82.0, k)
	else:
		var k := (phase - 0.80) / 0.20
		# Forward glide recovery
		b_arm_pitch = lerpf(-76.0, -118.0, k)
		b_arm_spread = lerpf(16.0, 14.0, k)
		b_arm_roll = lerpf(18.0, 10.0, k)
		b_elbow_bend = lerpf(82.0, 32.0, k)

	# --- IDLE WATER-TREADING TWO-HAND SCULLING CYCLE ---
	var scull := sin(phase * TAU)
	var t_arm_pitch := -32.0 + cos(phase * TAU) * 18.0
	var t_arm_spread := 44.0 + scull * 28.0
	var t_elbow_bend := 52.0 - scull * 22.0

	var arm_pitch := lerpf(t_arm_pitch, b_arm_pitch, _swim_move_blend)
	var arm_spread := lerpf(t_arm_spread, b_arm_spread, _swim_move_blend)
	var arm_roll := lerpf(15.0, b_arm_roll, _swim_move_blend)
	var elbow_bend := lerpf(t_elbow_bend, b_elbow_bend, _swim_move_blend)

	# Apply symmetric two-hand arm sweeps cleanly to BOTH Left & Right arms!
	_set_bone_swim_rot("l_shoulder", Vector3(0.0, 0.0, -arm_spread * 0.14), _swim_blend)
	_set_bone_swim_rot("r_shoulder", Vector3(0.0, 0.0, arm_spread * 0.14), _swim_blend)
	_set_bone_swim_rot("l_uarm", Vector3(arm_pitch, arm_roll, -arm_spread), _swim_blend)
	_set_bone_swim_rot("r_uarm", Vector3(arm_pitch, -arm_roll, arm_spread), _swim_blend)
	_set_bone_swim_rot("l_farm", Vector3(-elbow_bend * 0.45, elbow_bend * 0.78, 0.0), _swim_blend)
	_set_bone_swim_rot("r_farm", Vector3(-elbow_bend * 0.45, -elbow_bend * 0.78, 0.0), _swim_blend)

	# --- BREASTSTROKE FROG KICK / TREADING FLUTTER KICK ---
	var kick_phase := fmod(_swim_stroke_t + 0.35, 1.0)
	var frog_flex := sin(clampf(kick_phase / 0.55, 0.0, 1.0) * PI)
	var flutter := sin(phase * TAU * 2.0)
	var l_hip_x := lerpf(flutter * 24.0, -28.0 * frog_flex, _swim_move_blend)
	var r_hip_x := lerpf(-flutter * 24.0, -28.0 * frog_flex, _swim_move_blend)
	var l_hip_z := lerpf(4.0, -18.0 * frog_flex, _swim_move_blend)
	var r_hip_z := lerpf(-4.0, 18.0 * frog_flex, _swim_move_blend)
	var l_knee_x := lerpf(28.0 + maxf(0.0, -flutter) * 26.0, 62.0 * frog_flex, _swim_move_blend)
	var r_knee_x := lerpf(28.0 + maxf(0.0, flutter) * 26.0, 62.0 * frog_flex, _swim_move_blend)

	_set_bone_swim_rot("l_uleg", Vector3(l_hip_x, 0.0, l_hip_z), _swim_blend)
	_set_bone_swim_rot("r_uleg", Vector3(r_hip_x, 0.0, r_hip_z), _swim_blend)
	_set_bone_swim_rot("l_lleg", Vector3(l_knee_x, 0.0, 0.0), _swim_blend)
	_set_bone_swim_rot("r_lleg", Vector3(r_knee_x, 0.0, 0.0), _swim_blend)

	# Spawn synchronized dual-hand water ripples & stroke splash SFX at peak arm sweep!
	if _swim_blend > 0.65 and phase >= 0.38 and _last_stroke_cycle != cyc:
		_last_stroke_cycle = cyc
		var fwd_v := -_visual_mesh.global_transform.basis.z
		var right_v := _visual_mesh.global_transform.basis.x
		var surf_y := global_position.y + water_depth
		_spawn_water_ripple(global_position + fwd_v * 0.55 + right_v * 0.45 + Vector3(0.0, water_depth + 0.02, 0.0), moving_in_water)
		_spawn_water_ripple(global_position + fwd_v * 0.55 - right_v * 0.45 + Vector3(0.0, water_depth + 0.02, 0.0), moving_in_water)
		if moving_in_water and surf_y > -90.0:
			HollowAudio.play("water_splash", -7.5, 0.90, 0.08, 300)

func _physics_process(delta: float) -> void:
	# Local Hitstop (BotW / Elden Ring feel): briefly freeze attacker animation on heavy impact while camera/VFX keep running!
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		if _anim_player != null:
			_anim_player.speed_scale = 0.05 if _hitstop_timer > 0.0 else 1.0
		_update_camera(delta)
		return
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)
	if _heavy_cd > 0.0:
		_heavy_cd = maxf(0.0, _heavy_cd - delta)
	if _whirlwind_cd > 0.0:
		_whirlwind_cd = maxf(0.0, _whirlwind_cd - delta)
	if _focus_cd > 0.0:
		_focus_cd = maxf(0.0, _focus_cd - delta)
	if _focus_active_t > 0.0:
		_focus_active_t = maxf(0.0, _focus_active_t - delta)
	if _parry_window_t > 0.0:
		_parry_window_t = maxf(0.0, _parry_window_t - delta)
	if _parry_cd > 0.0:
		_parry_cd = maxf(0.0, _parry_cd - delta)
	if _perfect_dodge_empower_t > 0.0:
		_perfect_dodge_empower_t = maxf(0.0, _perfect_dodge_empower_t - delta)
		if _perfect_dodge_empower_t <= 0.0:
			_perfect_dodge_empowered = false
	if _dodge_cd > 0.0:
		_dodge_cd = maxf(0.0, _dodge_cd - delta)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
	if _slash_timer > 0.0:
		_slash_timer -= delta
		if _slash_timer <= 0.0 and _slash_mesh != null:
			_slash_mesh.visible = false
	if _combo_window > 0.0:
		_combo_window = maxf(0.0, _combo_window - delta)
	_update_sword_draw(delta)

	_update_camera(delta)

	if current_boat != null:
		is_sprinting_now = false
		_process_boat_mode(delta)
		_play_heroine_anim("sit_idle")
		_set_focused(current_boat)
		return

	is_rowing_now = false
	_process_foot_mode(delta)
	_update_heroine_locomotion_anim()
	_scan_interactables()

func _play_heroine_anim(anim_name: String, speed: float = 1.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	_anim_player.speed_scale = speed
	if _cur_anim != anim_name:
		_cur_anim = anim_name
		_anim_player.play(anim_name, 0.18)

func _update_heroine_locomotion_anim() -> void:
	if _anim_player == null:
		return
	if _draw_timer >= 0.0:
		_play_heroine_anim("sheathe_sword" if _is_sheathing else "draw_sword", 1.15)
		return
	if _slash_timer > 0.0:
		_play_heroine_anim(_active_slash_clip, 1.32)
		return
	if not is_on_floor():
		_play_heroine_anim("jump_loop", 0.55 if is_suspending else 1.0)
		return
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if _sword_drawn:
		if hspeed > 6.0:
			_play_heroine_anim("sword_run", clampf(hspeed / 6.2, 0.85, 1.35))
		elif hspeed > 0.35:
			_play_heroine_anim("sword_walk", clampf(hspeed / 2.6, 0.85, 1.5))
		else:
			_play_heroine_anim("sword_idle")
	else:
		if hspeed > 6.2:
			_play_heroine_anim("sprint", clampf(hspeed / 6.5, 0.85, 1.35))
		elif hspeed > 0.35:
			_play_heroine_anim("walk", clampf(hspeed / 2.6, 0.8, 1.6))
		else:
			_play_heroine_anim("idle")

# ---------------------------------------------------------------------------
# Heroine Viking Broadsword & Cross-Back Leather Scabbard Rig
# ---------------------------------------------------------------------------
func _build_sword_and_scabbard(skel: Skeleton3D) -> void:
	_sword_hand = BoneAttachment3D.new()
	_sword_hand.name = "SwordHandBone"
	_sword_hand.bone_name = "RightHand"
	skel.add_child(_sword_hand)

	_sword_back = BoneAttachment3D.new()
	_sword_back.name = "SwordBackBone"
	for bn in ["UpperChest", "Chest", "Spine2", "Spine1", "Spine", "Hips"]:
		if skel.find_bone(bn) >= 0:
			_sword_back.bone_name = bn
			break
	skel.add_child(_sword_back)

	# Cross-back leather harness with brass rivets + upper scabbard cuff
	_scabbard_node = Node3D.new()
	_scabbard_node.name = "BackScabbardHarness"
	_sword_back.add_child(_scabbard_node)

	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.20, 0.12, 0.08)
	leather.roughness = 0.84
	var dark_leather := StandardMaterial3D.new()
	dark_leather.albedo_color = Color(0.12, 0.08, 0.05)
	dark_leather.roughness = 0.88
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.72, 0.56, 0.24)
	brass.metallic = 0.78
	brass.roughness = 0.32

	for side in [-1.0, 1.0]:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.042, 0.56, 0.016)
		strap.mesh = sm
		strap.material_override = leather
		strap.position = Vector3(side * 0.055, -0.02, -0.102)
		strap.rotation = Vector3(deg_to_rad(-4.0), 0.0, side * deg_to_rad(32.0))
		_scabbard_node.add_child(strap)
		for r in 4:
			var rivet := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.008
			rm.bottom_radius = 0.008
			rm.height = 0.022
			rm.radial_segments = 8
			rivet.mesh = rm
			rivet.material_override = brass
			rivet.rotation.x = PI * 0.5
			rivet.position = Vector3(0.0, -0.18 + float(r) * 0.11, -0.002)
			strap.add_child(rivet)

	var ring := MeshInstance3D.new()
	var rng_m := CylinderMesh.new()
	rng_m.top_radius = 0.024
	rng_m.bottom_radius = 0.024
	rng_m.height = 0.018
	rng_m.radial_segments = 12
	ring.mesh = rng_m
	ring.material_override = brass
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0.0, -0.04, -0.112)
	_scabbard_node.add_child(ring)

	var sheath := Node3D.new()
	sheath.name = "ScabbardSheath"
	sheath.position = Vector3(-0.10, 0.22, -0.125)
	sheath.rotation = Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(30.0))
	_scabbard_node.add_child(sheath)

	var cuff := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.095, 0.34, 0.044)
	cuff.mesh = cm
	cuff.material_override = leather
	cuff.position = Vector3(0.0, -0.28, 0.0)
	sheath.add_child(cuff)

	var band := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.105, 0.08, 0.052)
	band.mesh = bm
	band.material_override = dark_leather
	band.position = Vector3(0.0, -0.22, 0.0)
	sheath.add_child(band)

	# Meshy Viking Broadsword mesh mounted inside the back scabbard (transfers to RightHand on draw!)
	_sword_node = Node3D.new()
	_sword_node.name = "HeroineSword"
	_sword_back.add_child(_sword_node)

	var sword_mesh: Mesh = load("res://assets/weapons/sword_mesh.res") if ResourceLoader.exists("res://assets/weapons/sword_mesh.res") else null
	if sword_mesh != null:
		var blade := MeshInstance3D.new()
		blade.name = "BroadswordMesh"
		blade.mesh = sword_mesh
		blade.scale = Vector3.ONE * 0.56
		blade.position = Vector3(0.0, -0.35, 0.0)
		var smat := StandardMaterial3D.new()
		if ResourceLoader.exists("res://assets/weapons/broadsword_albedo_0.jpg"):
			smat.albedo_texture = load("res://assets/weapons/broadsword_albedo_0.jpg")
		if ResourceLoader.exists("res://assets/weapons/broadsword_normal_0.png"):
			smat.normal_enabled = true
			smat.normal_texture = load("res://assets/weapons/broadsword_normal_0.png")
		if ResourceLoader.exists("res://assets/weapons/broadsword_metal_0.jpg"):
			smat.metallic_texture = load("res://assets/weapons/broadsword_metal_0.jpg")
			smat.metallic = 0.82
		if ResourceLoader.exists("res://assets/weapons/broadsword_rough_0.jpg"):
			smat.roughness_texture = load("res://assets/weapons/broadsword_rough_0.jpg")
			smat.roughness = 0.35
		blade.material_override = smat
		_sword_node.add_child(blade)
	else:
		var fallback := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = Vector3(0.07, 1.0, 0.02)
		fallback.mesh = fbm
		fallback.position = Vector3(0.0, -0.35, 0.0)
		_sword_node.add_child(fallback)

	_place_sword_sheathed()

func _place_sword_sheathed() -> void:
	if _sword_node == null or _sword_back == null:
		return
	if _sword_node.get_parent() != _sword_back:
		if _sword_node.get_parent() != null:
			_sword_node.get_parent().remove_child(_sword_node)
		_sword_back.add_child(_sword_node)
	_sword_drawn = false
	_sword_node.position = Vector3(-0.10, 0.22, -0.125)
	_sword_node.rotation = Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(30.0))

func _place_sword_in_hand() -> void:
	if _sword_node == null or _sword_hand == null:
		return
	if _sword_node.get_parent() != _sword_hand:
		if _sword_node.get_parent() != null:
			_sword_node.get_parent().remove_child(_sword_node)
		_sword_hand.add_child(_sword_node)
	_sword_drawn = true
	_sword_node.position = GRIP_LOCAL_POS
	_sword_node.rotation = GRIP_LOCAL_ROT

func toggle_sword() -> void:
	if current_boat != null or _sword_node == null or _draw_timer >= 0.0:
		return
	if _sword_drawn:
		_manual_drawn = false
		_start_sheathe_sword()
	else:
		_manual_drawn = true
		_start_draw_sword()

func _start_draw_sword() -> void:
	if _sword_node == null or _sword_drawn or _draw_timer >= 0.0:
		return
	_is_sheathing = false
	_draw_timer = 0.0
	_draw_stage = 0
	_sheathe_idle_t = -1.0
	HollowAudio.play("sword_draw", -3.5, 1.06)

func _start_sheathe_sword() -> void:
	if _sword_node == null or not _sword_drawn or _draw_timer >= 0.0:
		return
	_is_sheathing = true
	_draw_timer = 0.0
	_draw_stage = 0
	_sheathe_idle_t = -1.0
	HollowAudio.play("sword_draw", -5.0, 0.88)

func _update_sword_draw(delta: float) -> void:
	if _sword_node == null:
		return
	if _draw_timer < 0.0:
		if _sword_drawn and _sheathe_idle_t > 0.0 and _slash_timer <= 0.0:
			_sheathe_idle_t -= delta
			if _sheathe_idle_t <= 0.0:
				_sheathe_idle_t = -1.0
				_start_sheathe_sword()
		return
	_draw_timer += delta
	var k := clampf(_draw_timer / SWORD_DRAW_TIME, 0.0, 1.0)
	if _is_sheathing:
		if _draw_stage == 0 and k >= 0.50:
			_draw_stage = 1
			_place_sword_sheathed()
	else:
		if _draw_stage == 0 and k >= 0.44:
			_draw_stage = 1
			_place_sword_in_hand()
	if k >= 1.0:
		if _is_sheathing:
			_place_sword_sheathed()
		else:
			_place_sword_in_hand()
			if not _manual_drawn:
				_sheathe_idle_t = AUTO_SHEATHE_DELAY
		_draw_timer = -1.0
		_is_sheathing = false

func is_exerting_stamina() -> bool:
	return is_sprinting_now or is_rowing_now or _dodge_timer > 0.0 or carrying_node != null

func get_current_speed_multiplier() -> float:
	var m := 1.0
	if HollowWorldState.is_exhausted():
		m *= EXHAUSTED_SPEED_MULT
	if carrying_node != null:
		m *= 0.72
	return m

func set_camera_shake_offset(off: Vector3, roll_rad: float) -> void:
	_cam_shake_offset = off
	_cam_shake_roll = roll_rad

func is_dodge_invulnerable() -> bool:
	return _dodge_timer > 0.04

func _update_camera(delta: float) -> void:
	if _cam_pivot == null:
		return
	# Subtle OTS pullback ONLY when a giant Boss ground telegraph is active nearby (keeps true OTS perspective!)
	var boss_tg := HollowExpedition.has_nearby_boss_telegraph(global_position)
	_boss_pullback_blend = lerpf(_boss_pullback_blend, 1.0 if boss_tg else 0.0, clampf(delta * 6.5, 0.0, 1.0))
	_cam_pivot.position = Vector3(0.0, 1.55 + _boss_pullback_blend * 0.24, 0.0)
	_cam_pivot.rotation = Vector3(pitch, yaw, _cam_shake_roll)
	if _spring_arm != null:
		var target_shoulder := Vector3.ZERO if first_person else OTS_SHOULDER_OFFSET
		_spring_arm.position = _spring_arm.position.lerp(target_shoulder, clampf(delta * 10.0, 0.0, 1.0))
	if _camera != null:
		_camera.position = _cam_shake_offset
	var target_len := 0.05 if first_person else (_desired_spring + _boss_pullback_blend * 0.95)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_len, clampf(delta * 12.0, 0.0, 1.0))
	# Check whether the camera lens itself is submerged inside the river/lake/swamp!
	camera_underwater_depth = 0.0
	if _camera != null and world_ref != null:
		var cpos := _camera.global_position
		var cinfo := world_ref.get_water_info_at(cpos)
		if bool(cinfo.get("in_water", false)):
			var c_surf := float(cinfo.get("surface_y", -999.0))
			if cpos.y < c_surf + 0.06:
				camera_underwater_depth = maxf(0.0, (c_surf + 0.06) - cpos.y)

func _read_move_input() -> Vector2:
	if auto_move.length_squared() > 0.0001:
		return auto_move
	if not controls_enabled:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v

func _process_foot_mode(delta: float) -> void:
	var inp := _read_move_input()
	var wants_sprint := (auto_sprint or (controls_enabled and Input.is_key_pressed(KEY_SHIFT))) and inp.length_squared() > 0.01
	var can_sprint := true
	if survival != null:
		can_sprint = survival.can_spend_stamina(1.0)
	is_sprinting_now = wants_sprint and can_sprint and _dodge_timer <= 0.0
	if is_sprinting_now and survival != null:
		if not survival.consume_stamina(HollowSurvival.STAMINA_SPRINT_COST * delta):
			is_sprinting_now = false

	var speed_mult := get_current_speed_multiplier()

	# Real Water Physics: wading drag, river current drift, deep-water buoyancy swimming & effortless bank jump-out!
	if _water_jump_timer > 0.0:
		_water_jump_timer = maxf(0.0, _water_jump_timer - delta)
	var water_info := {"in_water": false, "surface_y": -999.0, "current": Vector3.ZERO}
	if world_ref != null:
		water_info = world_ref.get_water_info_at(global_position)
	var on_bridge := absf(global_position.x) < 3.6 and absf(global_position.z + 34.0) < 6.6 and global_position.y >= 0.05
	var w_surf := float(water_info.get("surface_y", -999.0))
	in_water = bool(water_info.get("in_water", false)) and not on_bridge and global_position.y < (w_surf + 0.05)
	water_depth = maxf(0.0, w_surf - global_position.y) if in_water else 0.0
	is_swimming = in_water and water_depth >= 0.78 and _water_jump_timer <= 0.0
	if in_water:
		speed_mult *= 0.62 if is_swimming else lerpf(0.90, 0.66, clampf(water_depth / 0.72, 0.0, 1.0))

	var target_speed := (SPRINT_SPEED if (is_sprinting_now and not is_swimming) else WALK_SPEED) * speed_mult

	var basis_yaw := Basis(Vector3.UP, yaw)
	var move_dir := (basis_yaw * Vector3(inp.x, 0.0, inp.y))
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.0001:
		move_dir = move_dir.normalized()
		var desired_facing := atan2(-move_dir.x, -move_dir.z)
		var turn_diff := angle_difference(_visual_mesh.rotation.y, desired_facing)
		_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, desired_facing, clampf(delta * 12.0, 0.0, 1.0))
		# Procedural body bank-lean into turns & sprints!
		_visual_mesh.rotation.z = lerpf(_visual_mesh.rotation.z, clampf(turn_diff * 0.22, -0.18, 0.18), clampf(delta * 10.0, 0.0, 1.0))
	else:
		_visual_mesh.rotation.z = lerpf(_visual_mesh.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	var current_push: Vector3 = water_info.get("current", Vector3.ZERO) if (in_water and _water_jump_timer <= 0.0) else Vector3.ZERO
	if _dodge_timer > 0.0:
		velocity.x = _dodge_dir.x * DODGE_SPEED * speed_mult
		velocity.z = _dodge_dir.z * DODGE_SPEED * speed_mult
	else:
		var accel := 6.5 if in_water else 12.0
		velocity.x = lerpf(velocity.x, move_dir.x * target_speed + current_push.x, clampf(delta * accel, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * target_speed + current_push.z, clampf(delta * accel, 0.0, 1.0))

	var wants_jump := auto_jump or (controls_enabled and Input.is_key_pressed(KEY_SPACE))
	if in_water and wants_jump and _water_jump_timer <= 0.0:
		# Crisp bank-vault leap out of ANY river, plunge pool, or swamp!
		_water_jump_timer = 0.48
		is_swimming = false
		velocity.y = 7.8
		if move_dir.length_squared() > 0.01:
			velocity.x += move_dir.x * 2.4
			velocity.z += move_dir.z * 2.4
		HollowAudio.play("water_splash", -3.0, 1.18)
		_spawn_water_ripple(Vector3(global_position.x, w_surf + 0.03, global_position.z), true)
	elif is_swimming:
		is_suspending = false
		# Real buoyancy: float smoothly with gentle water surface bobbing!
		_swim_bob_t += delta
		var target_y := w_surf - 0.88 + sin(_swim_bob_t * 3.0) * 0.045
		var spring_vy := (target_y - global_position.y) * 9.0
		velocity.y = lerpf(velocity.y, clampf(spring_vy, -3.2, 4.2), clampf(delta * 8.0, 0.0, 1.0))
	elif is_on_floor():
		is_suspending = false
		if wants_jump:
			velocity.y = JUMP_VELOCITY
			HollowAudio.play("jump_dodge", -5.0, 1.12)
	else:
		# SKY SUSPEND: keeping Space held past the jump apex hangs her in the air,
		# burning Energy — the only way to fight the Level-5 dragon aloft.
		var can_suspend := wants_jump and velocity.y < 2.2 and ultimate_charge > 1.0 and _dodge_timer <= 0.0 and not is_swimming
		if can_suspend:
			if not is_suspending:
				is_suspending = true
				HollowAudio.play("jump_dodge", -4.0, 1.35)
				combat_skill_used.emit("suspend", "SKY SUSPEND! Airborne — drains ENERGY, attack in the air!")
			velocity.y = lerpf(velocity.y, -0.55, clampf(delta * 10.0, 0.0, 1.0))
			spend_energy(14.0 * delta)
			_suspend_fx_t -= delta
			if _suspend_fx_t <= 0.0:
				_suspend_fx_t = 0.09
				HollowVFX.spawn_blue_dash_aura(global_position + Vector3(0.0, -0.25, 0.0), -_visual_mesh.global_transform.basis.z)
		else:
			if is_suspending:
				is_suspending = false
			velocity.y -= GRAVITY * (0.65 if (in_water and _water_jump_timer <= 0.0) else 1.0) * delta

	move_and_slide()

	# Water entry splash + synchronized footstep SFX (cobblestone / grass / wading splash!)
	if in_water and not _was_in_water and water_depth > 0.06:
		HollowAudio.play("water_splash", -3.0, 1.0)
	_was_in_water = in_water

	var move_spd := Vector2(velocity.x, velocity.z).length()
	if (is_on_floor() or in_water) and move_spd > 0.85 and _dodge_timer <= 0.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.30 if is_sprinting_now else (0.54 if is_swimming else 0.44)
			if in_water and water_depth > 0.06:
				HollowAudio.play("water_splash", -7.5, 1.10 if not is_swimming else 0.86, 0.10, 220)
			else:
				var on_stone := on_bridge or (absf(global_position.x) < 12.0 and absf(global_position.z - 8.0) < 12.0) or (global_position.z < -78.0 and absf(global_position.x) < 28.0)
				HollowAudio.play("step_stone" if on_stone else "step_grass", -7.0 if not is_sprinting_now else -5.0, 1.08 if is_sprinting_now else 0.98, 0.10, 180)
	else:
		_step_timer = minf(_step_timer, 0.10)

	# Spawn expanding water ripple rings & splashes while moving or bobbing in water!
	if in_water and water_depth > 0.06:
		_ripple_timer -= delta
		var interval := 0.24 if move_spd > 0.6 else 0.72
		if _ripple_timer <= 0.0:
			_ripple_timer = interval
			_spawn_water_ripple(Vector3(global_position.x, w_surf + 0.03, global_position.z), move_spd > 0.6)

func _spawn_water_ripple(pos: Vector3, splashing: bool) -> void:
	if get_parent() == null:
		return
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var sz := 2.4 if splashing else 1.65
	pm.size = Vector2(sz, sz)
	ring.mesh = pm
	ring.position = pos
	var rmat := HollowMaterials.make_water_ripple_material()
	rmat.set_shader_parameter("intensity", 0.62 if splashing else 0.36)
	rmat.set_shader_parameter("progress", 0.0)
	ring.material_override = rmat
	get_parent().add_child(ring)

	var tw := ring.create_tween()
	tw.tween_method(func(p: float): rmat.set_shader_parameter("progress", p), 0.0, 1.0, 0.95)
	tw.tween_callback(ring.queue_free)

func _process_boat_mode(delta: float) -> void:
	var inp := _read_move_input()
	var forward_in := -inp.y
	var can_row := true
	if absf(forward_in) > 0.05:
		if survival != null:
			can_row = survival.can_spend_stamina(1.0) and survival.consume_stamina(HollowSurvival.STAMINA_ROW_COST * delta)
		is_rowing_now = can_row
	else:
		is_rowing_now = false
	var row_thrust := forward_in * (1.0 if can_row else 0.25) * get_current_speed_multiplier()
	current_boat.drive(row_thrust, inp.x, delta)
	global_position = current_boat.get_seat_global_position()
	_visual_mesh.rotation.y = current_boat.rotation.y
	if absf(forward_in) > 0.10:
		_oar_timer -= delta
		if _oar_timer <= 0.0:
			_oar_timer = 0.88
			HollowAudio.play("water_splash", -9.5, 0.84, 0.08, 400)
	else:
		_oar_timer = 0.20

func board_boat(boat: SwampBoat) -> void:
	current_boat = boat
	velocity = Vector3.ZERO
	_collision.disabled = true
	global_position = boat.get_seat_global_position()

func exit_boat(target_pos: Vector3) -> void:
	current_boat = null
	_collision.disabled = false
	global_position = target_pos
	velocity = Vector3.ZERO

func _scan_interactables() -> void:
	var best: Interactable = null
	var best_score := INF
	var origin := global_position + Vector3(0.0, 1.1, 0.0)
	var look_dir := -_cam_pivot.global_transform.basis.z
	look_dir.y = 0.0
	if look_dir.length_squared() > 0.0001:
		look_dir = look_dir.normalized()

	for node in get_tree().get_nodes_in_group(Interactable.GROUP_NAME):
		if not (node is Interactable):
			continue
		var inter := node as Interactable
		if not inter.can_interact(self):
			continue
		var pt := inter.get_interaction_point()
		var dist := origin.distance_to(pt)
		if dist > inter.interact_range:
			continue
		var dir := (pt - origin)
		dir.y = 0.0
		var align_penalty := 0.0
		if dir.length_squared() > 0.01 and look_dir.length_squared() > 0.01:
			var dot := look_dir.dot(dir.normalized())
			align_penalty = (1.0 - dot) * 0.85
		var score := dist + align_penalty
		if score < best_score:
			best_score = score
			best = inter

	_set_focused(best)

func _set_focused(inter: Interactable) -> void:
	if focused_interactable == inter:
		return
	if focused_interactable != null and is_instance_valid(focused_interactable):
		focused_interactable.set_focused(false)
	focused_interactable = inter
	if focused_interactable != null and is_instance_valid(focused_interactable):
		focused_interactable.set_focused(true)
	focused_changed.emit(focused_interactable)

func try_interact() -> Dictionary:
	if current_boat != null:
		var boat_res := current_boat.try_disembark(self)
		interaction_result.emit(boat_res)
		return boat_res
	if focused_interactable == null or not is_instance_valid(focused_interactable):
		return {"ok": false, "message": ""}
	var res := focused_interactable.interact(self)
	interaction_result.emit(res)
	_scan_interactables()
	return res

func perform_dodge() -> bool:
	if current_boat != null or _dodge_cd > 0.0 or _dodge_timer > 0.0:
		return false
	if survival != null:
		if not survival.can_spend_stamina(HollowSurvival.STAMINA_DODGE_COST * 0.5):
			return false
		if not survival.consume_stamina(HollowSurvival.STAMINA_DODGE_COST):
			return false
	var inp := _read_move_input()
	var basis_yaw := Basis(Vector3.UP, yaw)
	var d := basis_yaw * Vector3(inp.x, 0.0, inp.y)
	d.y = 0.0
	if d.length_squared() < 0.01:
		d = -_visual_mesh.global_transform.basis.z
		d.y = 0.0
	_dodge_dir = d.normalized()
	_dodge_timer = DODGE_DURATION
	_dodge_cd = DODGE_COOLDOWN
	is_blocking = false
	HollowAudio.play("jump_dodge", -3.5, 0.96)
	HollowVFX.spawn_dodge_dust(global_position, _dodge_dir)
	HollowVFX.spawn_blue_dash_aura(global_position, _dodge_dir)
	if in_water:
		_spawn_water_ripple(Vector3(global_position.x, global_position.y + water_depth + 0.03, global_position.z), true)
		HollowVFX.spawn_river_splash(global_position, 1.15)
		HollowAudio.play("water_splash", -4.5, 1.16)
	# PERFECT DODGE CHECK: dodging inside an active enemy ground telegraph triggers 0.30s slow-mo + 2.5x Crit Counter!
	if HollowExpedition.is_point_in_active_telegraph(global_position):
		_trigger_perfect_dodge()
	return true

func start_block_or_parry() -> void:
	if current_boat != null:
		return
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY
	is_blocking = true
	if _parry_cd <= 0.0:
		_parry_window_t = 0.34
		_parry_cd = 0.55
		HollowAudio.play("sword_draw", -5.0, 1.25)

func stop_blocking() -> void:
	is_blocking = false

func add_ultimate_charge(amount: float) -> void:
	var prev := ultimate_charge
	ultimate_charge = clampf(ultimate_charge + amount, 0.0, 100.0)
	if amount != 0.0:
		energy_changed.emit(ultimate_charge, ultimate_charge - prev)
	if prev < 100.0 and ultimate_charge >= 100.0:
		HollowAudio.play("quest_complete", -4.0, 1.25)
		combat_skill_used.emit("ult_ready", "ENERGY FULL! Press [Q] for CRIMSON TEMPEST FINISHER!")

## --- ENERGY economy -------------------------------------------------------
## Kills feed Energy (style bonuses for ripostes and Sky-Suspend air kills);
## being struck drains it (bite-grabs and kicks drain hardest); Sky-Suspend,
## air attacks and the [Q] finisher spend it.
func get_energy() -> float:
	return ultimate_charge

func gain_energy(amount: float) -> void:
	add_ultimate_charge(amount)

func spend_energy(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if ultimate_charge < amount:
		ultimate_charge = 0.0
		energy_changed.emit(0.0, -amount)
		return false
	ultimate_charge -= amount
	energy_changed.emit(ultimate_charge, -amount)
	return true

func is_airborne() -> bool:
	return not is_on_floor() and not in_water and not is_swimming

func on_monster_killed(victim: Node, heavy_finish: bool = false, riposte: bool = false) -> void:
	if victim == null:
		return
	var gain := 38.0 if bool(victim.get("is_boss")) else 16.0
	var style := ""
	# Riposte kill: finishing a monster that was already parry-staggered pays bonus Energy.
	if riposte:
		gain += 14.0
		style = "RIPOSTE KILL"
	# Sky kill: finishing blow landed while suspended/airborne pays bonus Energy.
	if is_suspending or is_airborne():
		gain += 12.0
		style = "SKY KILL" if style == "" else style + " + SKY KILL"
	elif heavy_finish:
		gain += 6.0
	gain_energy(gain)
	if victim is Node3D and DisplayServer.get_name() != "headless":
		HollowVFX.spawn_gpu_burst((victim as Node3D).global_position + Vector3(0.0, 1.0, 0.0), Color(0.45, 0.85, 1.0, 0.95), 16, 5.0, -6.0, 0.3)
	if style != "":
		combat_skill_used.emit("kill", "%s! +%d ENERGY" % [style, int(round(gain))])
	elif bool(victim.get("is_boss")):
		combat_skill_used.emit("kill", "Boss slain! +%d ENERGY" % int(round(gain)))

## Resolves incoming monster strikes against Player Timed Parry & Guard Block!
func resolve_incoming_strike(incoming_dmg: float, _source: String, attacker: Node, _hit_dir: Vector3, move_kind: String = "") -> Dictionary:
	if _parry_window_t > 0.0:
		_parry_window_t = 0.0
		_perfect_dodge_empowered = true
		_perfect_dodge_empower_t = 5.0
		HollowWorldState.stamina = minf(HollowWorldState.get_effective_max_stamina(), HollowWorldState.stamina + 24.0)
		add_ultimate_charge(28.0)
		HollowVFX.spawn_parry_clash_spark(global_position)
		HollowAudio.play("sword_hit", -0.5, 1.45)
		_hitstop_timer = 0.08
		parry_succeeded.emit(attacker)
		combat_skill_used.emit("parry", "TIMED PARRY! Monster Staggered • Next Strike 2.5x CRIT!")
		return {"parried": true, "blocked": false, "damage": 0.0, "energy_lost": 0.0}
	if is_blocking and (survival == null or survival.can_spend_stamina(4.0)):
		if survival != null:
			survival.consume_stamina(10.0)
		add_ultimate_charge(10.0)
		HollowVFX.spawn_hit_impact(global_position, 0.0, false, Color(0.95, 0.90, 0.55))
		HollowAudio.play("sword_hit", -3.0, 0.85)
		combat_skill_used.emit("block", "Blocked Strike (-70% Damage, +10 ENERGY)!")
		return {"parried": false, "blocked": true, "damage": incoming_dmg * 0.30, "energy_lost": 0.0}
	# Undefended hit: Energy bleeds out with the blow — zombie bite-grabs and
	# roundhouse kicks drain hardest, so an all-out brawl runs dry fast.
	var loss := clampf(incoming_dmg * 0.8, 4.0, 20.0)
	if move_kind == "bite_grab" or move_kind == "soul_drain":
		loss *= 1.5
	elif move_kind in ["leg_kick", "leaping_kick"]:
		loss *= 1.25
	spend_energy(loss)
	return {"parried": false, "blocked": false, "damage": incoming_dmg, "energy_lost": loss}

func _trigger_perfect_dodge() -> void:
	_perfect_dodge_empowered = true
	_perfect_dodge_empower_t = 4.5
	add_ultimate_charge(25.0)
	if survival != null:
		HollowWorldState.stamina = minf(HollowWorldState.get_effective_max_stamina(), HollowWorldState.stamina + 35.0)
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.25
		_slowmo_end_msec = Time.get_ticks_msec() + 300
	HollowAudio.play("sword_draw", -1.5, 1.32)
	HollowVFX.spawn_hit_impact(global_position, 0.0, true, Color(1.0, 0.92, 0.32))
	HollowVFX.add_camera_trauma(0.28)
	perfect_dodge_triggered.emit()

func _compute_sword_damage(base_mult: float) -> float:
	var dmg := maxf(24.0, HollowWorldState.get_weapon_damage()) * base_mult
	if _focus_active_t > 0.0:
		dmg *= 1.45
	if _perfect_dodge_empowered:
		dmg *= 2.5
		_perfect_dodge_empowered = false
		_perfect_dodge_empower_t = 0.0
	return dmg

func _spawn_combat_water_splash() -> void:
	if in_water:
		_spawn_water_ripple(Vector3(global_position.x, global_position.y + water_depth + 0.03, global_position.z), true)
		HollowVFX.spawn_river_splash(global_position, 1.0)
		HollowAudio.play("water_splash", -5.5, 1.08)

## Melee arc test that honours altitude: when she is airborne/suspending (or the
## target is flying), distance is true 3D and a flying target can ONLY be reached
## from the air — ground swings at the Level-5 dragon simply whiff.
func _target_in_melee(target: Node3D, reach: float, min_dot: float) -> bool:
	var target_flying := target is HollowTacticalAI.TacticalMonster and (target as HollowTacticalAI.TacticalMonster).is_flying
	var air_fight := is_suspending or is_airborne()
	if target_flying and not air_fight:
		return false
	var forward := -_visual_mesh.global_transform.basis.z
	if air_fight or target_flying:
		var dv := (target.global_position + Vector3(0.0, 0.9, 0.0)) - global_position
		if dv.length() > reach:
			return false
		var flat := Vector3(dv.x, 0.0, dv.z)
		return flat.length() < 0.6 or flat.normalized().dot(Vector3(forward.x, 0.0, forward.z).normalized()) >= min_dot
	var delta_v := target.global_position - global_position
	delta_v.y = 0.0
	return delta_v.length() <= reach and (delta_v.length() < 0.45 or forward.dot(delta_v.normalized()) >= min_dot)

## Air-swing impulse: spending Energy lunges her into the next sky strike.
func _air_attack_impulse(cost: float, power: float) -> void:
	if not is_airborne():
		return
	if spend_energy(cost):
		var forward := -_visual_mesh.global_transform.basis.z
		forward.y = 0.0
		velocity += forward.normalized() * power + Vector3(0.0, 1.0, 0.0)

func perform_attack() -> Array:
	if current_boat != null or _attack_cd > 0.0:
		return []
	if survival != null:
		if not survival.can_spend_stamina(1.0) or not survival.consume_stamina(HollowSurvival.STAMINA_ATTACK_COST):
			return []
	_attack_cd = ATTACK_COOLDOWN * (0.82 if _focus_active_t > 0.0 else 1.0)
	# Auto-draw broadsword into hand cleanly on strike & cycle 3-hit slash combo
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY
	var step := _combo_step if _combo_window > 0.0 else 0
	_combo_step = (step + 1) % 3
	_combo_window = 1.25
	var clips := ["slash_1", "slash_2", "slash_3"]
	_active_slash_clip = clips[step]
	var is_finisher := (step == 2)
	_slash_timer = 0.36 if is_finisher else 0.30
	# Spawn fal-powered painterly sweeping slash arc trail (BotW / Elden Ring style!)
	HollowVFX.spawn_slash_arc(global_position, _visual_mesh.rotation.y, step, is_finisher)
	HollowAudio.play("sword_swing", -2.5 if is_finisher else -3.5, 0.90 + float(step) * 0.10, 0.06, 90)
	_spawn_combat_water_splash()
	_air_attack_impulse(5.0, 2.6)
	var hits: Array = []
	var reach := maxf(2.9, HollowWorldState.get_weapon_range()) * (1.18 if is_finisher else 1.05)
	var was_empowered := _perfect_dodge_empowered
	var dmg := _compute_sword_damage(1.30 if is_finisher else 1.0)
	for node in get_tree().get_nodes_in_group("hp_damageable"):
		if not (node is Node3D):
			continue
		var target := node as Node3D
		if _target_in_melee(target, reach, 0.05):
			if target is HollowTacticalAI.TacticalMonster:
				(target as HollowTacticalAI.TacticalMonster).apply_damage(dmg, self, is_finisher or was_empowered)
			elif target.has_method("apply_damage"):
				target.apply_damage(dmg, self)
			hits.append(target)
	if not hits.is_empty():
		add_ultimate_charge(14.0 * float(hits.size()))
		HollowAudio.play("sword_hit" if _sword_drawn else "unarmed_hit", -1.5 if is_finisher else -2.5, 0.96 if is_finisher else 1.04, 0.08, 80)
		HollowVFX.add_camera_trauma(0.42 if is_finisher else 0.24)
		_hitstop_timer = 0.055 if (is_finisher or was_empowered) else 0.030
	else:
		HollowVFX.add_camera_trauma(0.08 if is_finisher else 0.04)
	attack_performed.emit(hits)
	return hits

func perform_heavy_cleave() -> Array:
	if current_boat != null or _heavy_cd > 0.0:
		return []
	if survival != null:
		if not survival.can_spend_stamina(8.0) or not survival.consume_stamina(16.0):
			return []
	_heavy_cd = HEAVY_COOLDOWN
	_attack_cd = 0.48
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY
	_active_slash_clip = "slash_3"
	_slash_timer = 0.46
	HollowVFX.spawn_slash_arc(global_position, _visual_mesh.rotation.y, 2, true)
	HollowAudio.play("sword_swing", -1.5, 0.78)
	_spawn_combat_water_splash()
	_air_attack_impulse(12.0, 3.6)
	var hits: Array = []
	var reach := 3.75
	var dmg := _compute_sword_damage(2.10)
	for node in get_tree().get_nodes_in_group("hp_damageable"):
		if not (node is Node3D):
			continue
		var target := node as Node3D
		if _target_in_melee(target, reach, -0.15):
			if target is HollowTacticalAI.TacticalMonster:
				(target as HollowTacticalAI.TacticalMonster).apply_damage(dmg, self, true)
			elif target is HollowExpedition.ExpeditionEnemy:
				(target as HollowExpedition.ExpeditionEnemy).apply_damage(dmg, self, true)
			elif target.has_method("apply_damage"):
				target.apply_damage(dmg, self)
			hits.append(target)
	if not hits.is_empty():
		add_ultimate_charge(18.0 * float(hits.size()))
		HollowAudio.play("sword_hit", -1.0, 0.84)
		HollowVFX.add_camera_trauma(0.50)
		_hitstop_timer = 0.055
	combat_skill_used.emit("heavy", "Heavy Guard-Break Cleave!")
	attack_performed.emit(hits)
	return hits

func perform_ultimate_or_whirlwind() -> Array:
	if ultimate_charge >= 100.0:
		return perform_crimson_ultimate()
	return perform_whirlwind_slash()

## Chargeable Finisher / Ultimate Skill [Q] (matching video_1.mp4 Crimson Eruption Finisher!)
func perform_crimson_ultimate() -> Array:
	if current_boat != null or ultimate_charge < 100.0:
		return []
	ultimate_charge = 0.0
	_attack_cd = 0.55
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY
	_active_slash_clip = "slash_3"
	_slash_timer = 0.52
	HollowVFX.spawn_crimson_ultimate_burst(global_position, 7.2)
	HollowAudio.play("world_transform", -3.0, 1.35)
	HollowAudio.play("sword_swing", -0.5, 0.72)
	_spawn_combat_water_splash()
	var hits: Array = []
	var dmg := _compute_sword_damage(3.80)
	for node in get_tree().get_nodes_in_group("hp_damageable"):
		if not (node is Node3D):
			continue
		var target := node as Node3D
		if _target_in_melee(target, 7.4, -1.0):
			if target is HollowTacticalAI.TacticalMonster:
				(target as HollowTacticalAI.TacticalMonster).apply_damage(dmg, self, true)
			elif target is HollowExpedition.ExpeditionEnemy:
				(target as HollowExpedition.ExpeditionEnemy).apply_damage(dmg, self, true)
			elif target.has_method("apply_damage"):
				target.apply_damage(dmg, self)
			hits.append(target)
	if not hits.is_empty():
		HollowAudio.play("sword_hit", 0.0, 0.80)
		_hitstop_timer = 0.085
	combat_skill_used.emit("ultimate", "CRIMSON TEMPEST ULTIMATE UNLEASHED!")
	attack_performed.emit(hits)
	return hits

func perform_whirlwind_slash() -> Array:
	if current_boat != null or _whirlwind_cd > 0.0:
		return []
	if survival != null:
		if not survival.can_spend_stamina(10.0) or not survival.consume_stamina(20.0):
			return []
	_whirlwind_cd = WHIRLWIND_COOLDOWN
	_attack_cd = 0.44
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY
	_active_slash_clip = "slash_2"
	_slash_timer = 0.44
	var forward := -_visual_mesh.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.01:
		velocity.x += forward.normalized().x * 9.5
		velocity.z += forward.normalized().z * 9.5
	HollowVFX.spawn_slash_arc(global_position, _visual_mesh.rotation.y, 1, true)
	HollowVFX.spawn_slash_arc(global_position, _visual_mesh.rotation.y + PI, 2, true)
	HollowAudio.play("sword_swing", -1.2, 1.18)
	_spawn_combat_water_splash()
	var hits: Array = []
	var dmg := _compute_sword_damage(1.65)
	for node in get_tree().get_nodes_in_group("hp_damageable"):
		if not (node is Node3D):
			continue
		var target := node as Node3D
		var delta_v := target.global_position - global_position
		delta_v.y = 0.0
		if delta_v.length() <= 4.15:
			if target is HollowTacticalAI.TacticalMonster:
				(target as HollowTacticalAI.TacticalMonster).apply_damage(dmg, self, true)
			elif target is HollowExpedition.ExpeditionEnemy:
				(target as HollowExpedition.ExpeditionEnemy).apply_damage(dmg, self, true)
			elif target.has_method("apply_damage"):
				target.apply_damage(dmg, self)
			hits.append(target)
	if not hits.is_empty():
		add_ultimate_charge(14.0 * float(hits.size()))
		HollowAudio.play("sword_hit", -1.2, 1.08)
		HollowVFX.add_camera_trauma(0.45)
		_hitstop_timer = 0.050
	combat_skill_used.emit("whirlwind", "Whirlwind Dash Slash!")
	attack_performed.emit(hits)
	return hits

func perform_battle_focus() -> bool:
	if _focus_cd > 0.0:
		return false
	_focus_cd = FOCUS_COOLDOWN
	_focus_active_t = FOCUS_DURATION
	if not _sword_drawn and _sword_node != null:
		_place_sword_in_hand()
	HollowAudio.play("sword_draw", -2.0, 1.24)
	HollowVFX.spawn_hit_impact(global_position, 0.0, true, Color(1.0, 0.85, 0.25))
	combat_skill_used.emit("focus", "Battle Focus ACTIVE! (+45% Sword Damage & Speed for 6s)")
	return true

func perform_heal_potion() -> bool:
	var item_id := "medicine" if HollowWorldState.has_item("medicine") else ("bandage" if HollowWorldState.has_item("bandage") else "")
	if item_id.is_empty():
		combat_skill_used.emit("potion_empty", "No Heal Potions left! Defeat monsters for Green Loot Beams.")
		return false
	if HollowWorldState.hp >= HollowWorldState.max_hp - 0.5:
		combat_skill_used.emit("potion_full", "Health is already full!")
		return false
	HollowWorldState.remove_item(item_id, 1)
	var heal_amt := 55.0
	HollowWorldState.hp = minf(HollowWorldState.max_hp, HollowWorldState.hp + heal_amt)
	HollowAudio.play("heal_bandage", -2.5, 1.05)
	HollowVFX.spawn_hit_impact(global_position, heal_amt, false, Color(0.25, 0.95, 0.45))
	combat_skill_used.emit("potion", "Used Heal Potion (+55 HP)!")
	return true

func get_combat_hud_state() -> Dictionary:
	return {
		"heavy_cd": _heavy_cd,
		"whirlwind_cd": _whirlwind_cd,
		"focus_cd": _focus_cd,
		"focus_active": _focus_active_t,
		"empowered": _perfect_dodge_empowered,
		"is_blocking": is_blocking,
		"parry_active": _parry_window_t > 0.0,
		"ult_charge": ultimate_charge,
		"energy": ultimate_charge,
		"suspending": is_suspending,
		"airborne": is_airborne(),
		"potions": int(HollowWorldState.inventory.get("bandage", 0)) + int(HollowWorldState.inventory.get("medicine", 0)),
	}

func on_slept(_bed: InteractableBed, _hours: float) -> void:
	pass
