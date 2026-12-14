class_name RCPlayer
extends CharacterBody3D
## Responsive 3rd-Person Action-RPG Player Controller (GDD v2.0 Phase 1 Greybox):
## - Decoupled `VisualMesh` child: Blue (#2563EB) Capsule + Sword Box.
## - Dynamic Camera: closer over-the-shoulder in City Hub, pulled wider & higher in Combat!
## - Sword Kit: LMB 3-hit light combo, RMB Heavy Guard-Break Cleave, Q Whirlwind/Dash Slash,
##   F Battle Focus (Empower), Space/Shift Dodge Roll w/ i-frames + 0.3s PERFECT DODGE Slow-Mo Counter,
##   R/1 Heal Potion, E Interact, T Toggle Day/Night!
## - True Shallow River Combat with splash particles & tactical movement slowdown.

signal perfect_dodge_triggered()
signal day_night_toggle_requested()
signal hud_toast(msg: String)
signal interacted_with(inter: RCInteractable)
signal player_respawned()

const WALK_SPEED := 6.8
const DODGE_SPEED := 14.5
const DODGE_DURATION := 0.28
const DODGE_COST := 22.0
const GRAVITY := 20.0
const MOUSE_SENS := 0.0028

const HEAVY_CD := 2.4
const WHIRLWIND_CD := 5.0
const FOCUS_CD := 10.0

var world_ref: RCWorld = null
var yaw: float = 0.0
var pitch: float = -0.26
var controls_enabled: bool = true
var riding_wagon: bool = false
var auto_move: Vector2 = Vector2.ZERO

var focused_interactable: RCInteractable = null
var heavy_cd_left: float = 0.0
var whirlwind_cd_left: float = 0.0
var focus_cd_left: float = 0.0
var in_water: bool = false
var water_depth: float = 0.0

var _visual_mesh: Node3D
var _sword_pivot: Node3D
var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D

var _combo_step: int = 0
var _combo_reset_t: float = 0.0
var _light_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _splash_cd: float = 0.0
var _sword_swing_t: float = 0.0
var _slowmo_active: bool = false

func _ready() -> void:
	name = "RCPlayer"
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	_build_structure()

func _build_structure() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42; cap.height = 1.80
	cs.shape = cap
	cs.position = Vector3(0.0, 0.90, 0.0)
	add_child(cs)

	# Swappable VisualMesh child: Blue (#2563EB) Capsule + Sword Box (GDD Section 6!)
	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	var body := MeshInstance3D.new()
	body.name = "HeroCapsule"
	var cm := CapsuleMesh.new()
	cm.radius = 0.42; cm.height = 1.80
	body.mesh = cm
	body.position = Vector3(0.0, 0.90, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.145, 0.388, 0.922) # Blue #2563EB
	bmat.roughness = 0.52
	body.material_override = bmat
	_visual_mesh.add_child(body)

	# Sword Box mounted on right hand pivot
	_sword_pivot = Node3D.new()
	_sword_pivot.name = "SwordPivot"
	_sword_pivot.position = Vector3(0.55, 1.05, -0.25)
	_visual_mesh.add_child(_sword_pivot)

	var sword := MeshInstance3D.new()
	sword.name = "SwordBox"
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.10, 0.14, 1.55)
	sword.mesh = sbm
	sword.position = Vector3(0.0, 0.0, -0.68)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.82, 0.92, 1.0)
	smat.emission_enabled = true
	smat.emission = Color(0.15, 0.80, 1.0)
	smat.emission_energy_multiplier = 0.65
	sword.material_override = smat
	_sword_pivot.add_child(sword)

	# Dynamic Third-Person Camera Rig
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CamPivot"
	_cam_pivot.position = Vector3(0.0, 1.75, 0.0)
	add_child(_cam_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 4.8
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring_arm)

	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.far = 420.0
	_spring_arm.add_child(_camera)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				perform_light_attack()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			perform_heavy_cleave()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * MOUSE_SENS
		pitch = clampf(pitch - mm.relative.y * MOUSE_SENS, -1.05, 0.55)
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif ke.keycode == KEY_SPACE or ke.keycode == KEY_SHIFT:
			perform_dodge()
		elif ke.keycode == KEY_Q:
			perform_whirlwind_slash()
		elif ke.keycode == KEY_F:
			perform_battle_focus()
		elif ke.keycode == KEY_R or ke.keycode == KEY_1:
			use_heal_potion()
		elif ke.keycode == KEY_E:
			if focused_interactable != null and is_instance_valid(focused_interactable):
				focused_interactable.trigger(self)
				interacted_with.emit(focused_interactable)
			else:
				perform_battle_focus()
		elif ke.keycode == KEY_T:
			day_night_toggle_requested.emit()

func _physics_process(delta: float) -> void:
	# Cooldowns & Stamina regen
	_light_cd = maxf(0.0, _light_cd - delta)
	heavy_cd_left = maxf(0.0, heavy_cd_left - delta)
	whirlwind_cd_left = maxf(0.0, whirlwind_cd_left - delta)
	focus_cd_left = maxf(0.0, focus_cd_left - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_dodge_timer = maxf(0.0, _dodge_timer - delta)
	_combo_reset_t = maxf(0.0, _combo_reset_t - delta)
	if RCState.battle_focus_timer > 0.0:
		RCState.battle_focus_timer = maxf(0.0, RCState.battle_focus_timer - delta)

	if _dodge_timer <= 0.0:
		RCState.stamina = minf(RCState.max_stamina, RCState.stamina + 24.0 * delta)

	# Sword swing visual return
	if _sword_swing_t > 0.0:
		_sword_swing_t = maxf(0.0, _sword_swing_t - delta)
	else:
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(Vector3.ZERO, clampf(delta * 14.0, 0.0, 1.0))

	# Dynamic Third-Person Camera: closer in City Hub, wider/higher in Combat!
	var in_city := world_ref != null and world_ref.is_in_city_hub(global_position)
	var target_spring := 4.8 if in_city else 6.8
	var target_h := 1.72 if in_city else 2.32
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_spring, clampf(delta * 4.5, 0.0, 1.0))
	_cam_pivot.position.y = lerpf(_cam_pivot.position.y, target_h, clampf(delta * 4.5, 0.0, 1.0))
	_cam_pivot.rotation = Vector3(pitch, yaw, 0.0)

	# Riding Supply Wagon during escort rescue!
	if riding_wagon and world_ref != null and world_ref.supply_wagon != null:
		global_position = world_ref.supply_wagon.position + Vector3(0.0, 1.65, 0.0)
		velocity = Vector3.ZERO
		return

	# Movement & Shallow River Combat Physics
	water_depth = world_ref.get_water_depth_at(global_position) if world_ref != null else 0.0
	in_water = water_depth > 0.08
	var water_mult := lerpf(0.86, 0.72, clampf(water_depth / 0.48, 0.0, 1.0)) if in_water else 1.0
	var focus_mult := 1.15 if RCState.battle_focus_timer > 0.0 else 1.0

	var inp := _read_move()
	var move_dir := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0.0, inp.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, atan2(-move_dir.x, -move_dir.z), clampf(delta * 14.0, 0.0, 1.0))

	if _dodge_timer > 0.0:
		velocity.x = _dodge_dir.x * DODGE_SPEED * water_mult
		velocity.z = _dodge_dir.z * DODGE_SPEED * water_mult
	else:
		velocity.x = lerpf(velocity.x, move_dir.x * WALK_SPEED * water_mult * focus_mult, clampf(delta * 14.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * WALK_SPEED * water_mult * focus_mult, clampf(delta * 14.0, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# Shallow river splash particles while moving in water!
	if in_water and Vector2(velocity.x, velocity.z).length() > 1.2:
		_splash_cd -= delta
		if _splash_cd <= 0.0:
			_splash_cd = 0.24
			RCVFX.spawn_water_splash(get_parent(), global_position, 6)

	_scan_interactables_and_loot()

func _read_move() -> Vector2:
	if auto_move.length_squared() > 0.0001:
		return auto_move
	if not controls_enabled:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	return v.normalized() if v.length_squared() > 1.0 else v

func _scan_interactables_and_loot() -> void:
	var best: RCInteractable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(RCInteractable.GROUP_NAME):
		if not (node is RCInteractable):
			continue
		var inter := node as RCInteractable
		if not inter.enabled:
			continue
		var d := global_position.distance_to(inter.global_position)
		# Auto-pickup glowing loot beams on walk-over for snappy Action-RPG feel!
		if inter.interact_id.begins_with("loot_") and d <= 1.9:
			inter.trigger(self)
			interacted_with.emit(inter)
			continue
		if d <= inter.interact_range and d < best_d:
			best_d = d
			best = inter
	if focused_interactable != best:
		if focused_interactable != null and is_instance_valid(focused_interactable):
			focused_interactable.set_focused(false)
		focused_interactable = best
		if focused_interactable != null and is_instance_valid(focused_interactable):
			focused_interactable.set_focused(true)

# ==============================================================================
# SWORD COMBAT KIT & PERFECT DODGE SLOW-MO COUNTER
# ==============================================================================

func perform_light_attack() -> Array:
	if riding_wagon or _light_cd > 0.0:
		return []
	var step := _combo_step if _combo_reset_t > 0.0 else 0
	_combo_step = (step + 1) % 3
	_combo_reset_t = 1.15
	_light_cd = 0.28 if RCState.battle_focus_timer > 0.0 else 0.34
	_sword_swing_t = 0.22
	_sword_pivot.rotation.y = deg_to_rad(-65.0 if step % 2 == 0 else 65.0)

	var dmg := RCState.get_sword_damage() * (1.35 if step == 2 else 1.0)
	var is_emp := RCState.empowered_next_hit
	if is_emp:
		dmg *= 2.5
		RCState.empowered_next_hit = false

	var arc_col := Color(1.0, 0.85, 0.22) if is_emp else Color(0.18, 0.92, 1.0)
	RCVFX.spawn_slash_arc(get_parent(), global_position, _visual_mesh.rotation.y, 2.7 if step == 2 else 2.2, arc_col, false, -14.0 if step == 0 else (14.0 if step == 1 else 0.0))
	if in_water:
		RCVFX.spawn_water_splash(get_parent(), global_position, 10)
	return _deal_melee_hits(dmg, 3.2 if step == 2 else 2.8, false, is_emp or step == 2, 0.25 if step == 2 else 0.0)

func perform_heavy_cleave() -> Array:
	if riding_wagon or heavy_cd_left > 0.0:
		return []
	heavy_cd_left = HEAVY_CD
	_sword_swing_t = 0.32
	_sword_pivot.rotation.x = deg_to_rad(-55.0)

	var dmg := RCState.get_sword_damage() * 2.1
	var is_emp := RCState.empowered_next_hit
	if is_emp:
		dmg *= 2.5
		RCState.empowered_next_hit = false
	RCVFX.spawn_slash_arc(get_parent(), global_position, _visual_mesh.rotation.y, 3.4, Color(1.0, 0.72, 0.16), false, 0.0)
	if in_water:
		RCVFX.spawn_water_splash(get_parent(), global_position, 14)
	return _deal_melee_hits(dmg, 3.8, false, true, 0.95)

func perform_whirlwind_slash() -> Array:
	if riding_wagon or whirlwind_cd_left > 0.0:
		return []
	whirlwind_cd_left = WHIRLWIND_CD
	var fwd := -_visual_mesh.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.01:
		velocity += fwd.normalized() * 9.5
	var dmg := RCState.get_sword_damage() * 1.75
	var is_emp := RCState.empowered_next_hit
	if is_emp:
		dmg *= 2.5
		RCState.empowered_next_hit = false
	RCVFX.spawn_slash_arc(get_parent(), global_position, _visual_mesh.rotation.y, 3.8, Color(0.25, 0.96, 1.0), true, 0.0)
	if in_water:
		RCVFX.spawn_water_splash(get_parent(), global_position, 18)
	return _deal_melee_hits(dmg, 4.2, true, true, 0.45)

func perform_battle_focus() -> bool:
	if riding_wagon or focus_cd_left > 0.0:
		return false
	focus_cd_left = FOCUS_CD
	RCState.battle_focus_timer = 6.0
	RCVFX.spawn_damage_number(get_parent(), global_position, 0, true, "BATTLE FOCUS! +45% DMG")
	hud_toast.emit("Battle Focus active! +45% Sword Damage & Speed for 6s.")
	return true

func perform_dodge() -> bool:
	if riding_wagon or _dodge_cd > 0.0 or _dodge_timer > 0.0 or RCState.stamina < DODGE_COST:
		return false
	RCState.stamina = maxf(0.0, RCState.stamina - DODGE_COST)
	var inp := _read_move()
	var d := Basis(Vector3.UP, yaw) * Vector3(inp.x, 0.0, inp.y)
	d.y = 0.0
	if d.length_squared() < 0.01:
		d = -_visual_mesh.global_transform.basis.z
		d.y = 0.0
	_dodge_dir = d.normalized()
	_dodge_timer = DODGE_DURATION
	_dodge_cd = 0.55
	if in_water:
		RCVFX.spawn_water_splash(get_parent(), global_position, 12)

	# Check PERFECT DODGE: dodging while inside an active enemy telegraph during its late danger window!
	for entry in RCState.active_telegraphs:
		if float(entry.get("progress", 0.0)) >= 0.40 and RCEnemy.is_point_inside_telegraph(global_position, entry):
			_trigger_perfect_dodge()
			break
	return true

func _trigger_perfect_dodge() -> void:
	RCState.empowered_next_hit = true
	RCState.stamina = minf(RCState.max_stamina, RCState.stamina + 35.0)
	RCVFX.spawn_damage_number(get_parent(), global_position, 0, true, "PERFECT DODGE! 2.5x NEXT HIT")
	perfect_dodge_triggered.emit()
	if not _slowmo_active and DisplayServer.get_name() != "headless":
		_slowmo_active = true
		Engine.time_scale = 0.25
		# Real-time 0.30s slow-mo flash regardless of time_scale!
		get_tree().create_timer(0.30, true, false, true).timeout.connect(func():
			Engine.time_scale = 1.0
			_slowmo_active = false
		)

func use_heal_potion() -> bool:
	if RCState.potions <= 0:
		hud_toast.emit("No Heal Potions left! Collect green Loot Beams or visit the Blacksmith.")
		return false
	if RCState.hp >= RCState.max_hp - 0.5:
		hud_toast.emit("Health is already full!")
		return false
	RCState.potions -= 1
	RCState.hp = minf(RCState.max_hp, RCState.hp + 55.0)
	RCVFX.spawn_damage_number(get_parent(), global_position, 55, false, "+55 HP", Color(0.30, 1.0, 0.52))
	return true

func _deal_melee_hits(dmg: float, reach: float, is_360: bool, is_crit: bool, stagger_sec: float) -> Array:
	var hits: Array = []
	var fwd := -_visual_mesh.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	for node in get_tree().get_nodes_in_group("rc_enemies"):
		if not (node is RCEnemy):
			continue
		var e := node as RCEnemy
		if e.is_dead:
			continue
		var dv := e.global_position - global_position
		dv.y = 0.0
		if dv.length() <= reach:
			if is_360 or dv.length() < 0.8 or fwd.dot(dv.normalized()) >= 0.15:
				e.apply_damage(dmg, dv.normalized() * 6.5 if dv.length() > 0.01 else fwd * 6.5, is_crit, stagger_sec)
				hits.append(e)
	return hits

func apply_damage(amount: float, _source: Node3D = null) -> void:
	# Invulnerability frames during Dodge Roll!
	if _dodge_timer > 0.0:
		return
	RCState.hp = maxf(0.0, RCState.hp - amount)
	RCVFX.spawn_damage_number(get_parent(), global_position, int(round(amount)), false, "-%d" % int(round(amount)), Color(1.0, 0.30, 0.25))
	if RCState.hp <= 0.0:
		# Respawn safely at City Hub campfire with full HP (zero soft-lock!)
		RCState.hp = RCState.max_hp
		RCState.stamina = RCState.max_stamina
		global_position = Vector3(0.0, 0.3, 21.0)
		velocity = Vector3.ZERO
		hud_toast.emit("Defeated! Returned safely to the Revived City Campfire.")
		player_respawned.emit()
