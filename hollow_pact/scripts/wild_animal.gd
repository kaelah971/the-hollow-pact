class_name WildAnimal
extends CharacterBody3D
## Deep Woods & Meadow Wild Animal (GDD Sections 4.3, 8 & 9).
## Natural quadruped locomotion: forward-heading steering (ZERO sideways skating!),
## obstacle & waterbank avoidance, slope hugging, stride-locked diagonal leg trot/gallop
## vertex shader, gentle breathing & head-dip grazing.

signal defeated(animal: WildAnimal)

enum AnimalState { GRAZING, IDLE_LOOK, WANDER, ALERT, FLEE, CHASE }

const BEAST_COLOR := Color(0.918, 0.345, 0.047)
const GRAVITY := 18.0

const QUAD_GAIT_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float phase = 0.0;
uniform float amp = 0.0;
uniform float leg_top = -0.10;
uniform float ground = -0.55;
uniform float graze = 0.0;
uniform float head_z = 0.52;
uniform float hit = 0.0;
void vertex() {
	float h = clamp((leg_top - VERTEX.y) / max(0.05, leg_top - ground), 0.0, 1.0);
	float side = ((VERTEX.z > 0.0) != (VERTEX.x > 0.0)) ? 0.0 : 3.14159;
	float s = sin(phase + side);
	VERTEX.z += s * amp * h;
	VERTEX.y += max(0.0, cos(phase + side)) * amp * 0.52 * h * h;
	// Subtle alive chest breathing even while standing still
	float breath = sin(TIME * 2.2) * 0.015 * (1.0 - h);
	VERTEX.x *= 1.0 + breath;
	// Smooth grazing neck dip
	float neck = max(VERTEX.z - head_z, 0.0);
	VERTEX.y -= graze * neck * 0.85;
	VERTEX.z -= graze * neck * 0.22;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	c = mix(c, vec3(0.92, 0.16, 0.10), hit * 0.55);
	ALBEDO = c;
	ROUGHNESS = 0.90;
}
"""

static var _gait_shader: Shader = null

@export var beast_id: String = "wild_beast"
@export var max_hp: float = 40.0
@export var roam_speed: float = 2.0
@export var chase_speed: float = 5.0
@export var patrol_radius: float = 12.0
@export var aggro_range: float = 7.5
@export var attack_range: float = 2.0
@export var attack_damage: float = 12.0
@export var respawn_delay: float = 90.0

var home_pos: Vector3 = Vector3.ZERO
var hp: float = 40.0
var is_dead: bool = false
var provoked: bool = false
var is_bushpig: bool = false
var state: AnimalState = AnimalState.WANDER
var player_ref: HollowPlayer = null
var survival_ref: HollowSurvival = null
var world_ref: HollowWorldBuilder = null

var _visual_mesh: Node3D
var _model_holder: Node3D
var _gait: HollowGaitController = null
var _shader_mat: ShaderMaterial = null
var _body_mat: StandardMaterial3D = null
var _label: Label3D
var _collision: CollisionShape3D
var _roam_target: Vector3 = Vector3.ZERO
var _state_timer: float = 2.5
var _gait_phase: float = 0.0
var _graze_blend: float = 0.0
var _look_sway_t: float = 0.0
var _attack_cd: float = 0.0
var _hit_flash: float = 0.0
var _respawn_timer: float = 0.0
var _harvest_pickup: InteractablePickup = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	add_to_group("hp_damageable")
	add_to_group("hp_wild_animal")
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.55
	hp = max_hp
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_roam_target = _pick_dry_waypoint()
	_gait_phase = _rng.randf_range(0.0, TAU)
	_state_timer = _rng.randf_range(2.5, 5.5)
	_build_structure()

func _build_structure() -> void:
	_collision = CollisionShape3D.new()
	_collision.name = "Collision"
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.0
	_collision.shape = shape
	_collision.position = Vector3(0.0, 0.50, 0.0)
	add_child(_collision)

	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	is_bushpig = beast_id.ends_with("2") or beast_id.ends_with("4") or beast_id.ends_with("6")
	var m_path := "res://assets/animals/bushpig_mesh.res" if is_bushpig else "res://assets/animals/hyena_mesh.res"
	var t_path := "res://assets/animals/bushpig_albedo.png" if is_bushpig else "res://assets/animals/hyena_albedo.png"
	_model_holder = HollowVisuals.mount_mesh_res(_visual_mesh, m_path, t_path, 1.48, -1, 180.0, Vector3.ZERO)
	if _model_holder != null:
		_gait = HollowGaitController.new()
		_gait.name = "GaitController"
		add_child(_gait)
		_gait.setup_quadruped(_visual_mesh, _model_holder, t_path, Color.WHITE, 1.15, false, "boar" if is_bushpig else "hyena")
		_shader_mat = _gait._quad_shader_mat
	else:
		var body_mi := MeshInstance3D.new()
		body_mi.name = "BeastBox"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.75, 1.55)
		body_mi.mesh = bm
		body_mi.position = Vector3(0.0, 0.375, 0.0)
		_body_mat = StandardMaterial3D.new()
		_body_mat.albedo_color = BEAST_COLOR
		_body_mat.roughness = 0.85
		body_mi.material_override = _body_mat
		_visual_mesh.add_child(body_mi)

	var lbl := "WILD BOAR" if is_bushpig else "WILD HYENA"
	_label = Interactable.create_floating_label(_visual_mesh, lbl, Vector3(0.0, 1.45, 0.0), Color(1.0, 0.84, 0.58), 0.007)

func _pick_dry_waypoint() -> Vector3:
	for _try in 8:
		var ang := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(3.5, patrol_radius)
		var cand := home_pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		if world_ref == null or not bool(world_ref.get_water_info_at(cand).get("in_water", false)):
			return cand
	return home_pos

## Steers animal naturally along its OWN forward facing vector (eliminates sideways crab-walking/skating!)
func _steer_forward_toward(target_dir: Vector3, desired_speed: float, turn_rate: float, delta: float) -> void:
	var dir := Vector3(target_dir.x, 0.0, target_dir.z)
	if dir.length_squared() < 0.001:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		return
	dir = dir.normalized()
	var desired_yaw := atan2(-dir.x, -dir.z)
	var yaw_err := absf(angle_difference(rotation.y, desired_yaw))
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * turn_rate, 0.0, 1.0))

	# Move strictly forward along body heading; slow naturally during sharp turns!
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	var turn_slow := clampf(1.0 - yaw_err * 0.45, 0.25, 1.0)
	var spd := desired_speed * turn_slow

	# Waterbank avoidance: never blindly walk into river/swamp water!
	if world_ref != null:
		var probe := global_position + fwd * 2.2
		if bool(world_ref.get_water_info_at(probe).get("in_water", false)):
			_roam_target = _pick_dry_waypoint()
			rotation.y += 1.4 * delta * turn_rate
			spd *= 0.25

	velocity.x = lerpf(velocity.x, fwd.x * spd, clampf(delta * 6.5, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, fwd.z * spd, clampf(delta * 6.5, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		if _body_mat != null:
			_body_mat.albedo_color = Color(1.0, 0.9, 0.85) if _hit_flash > 0.0 else BEAST_COLOR

	if is_dead:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return

	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var dist_to_player := INF
	var player_sprinting := false
	if player_ref != null and is_instance_valid(player_ref) and player_ref.current_boat == null:
		dist_to_player = global_position.distance_to(player_ref.global_position)
		player_sprinting = player_ref.is_sprinting_now

	var effective_aggro := aggro_range * (1.45 if HollowWorldState.has_flag("curse_stage_2_active") else 1.0)
	var should_chase := (provoked or (not is_bushpig and dist_to_player <= effective_aggro)) and dist_to_player <= 22.0 and player_ref != null and player_ref.current_boat == null

	if should_chase:
		state = AnimalState.CHASE
		var to_p := player_ref.global_position - global_position
		to_p.y = 0.0
		if to_p.length() <= attack_range:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			if to_p.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), clampf(delta * 8.0, 0.0, 1.0))
			if _attack_cd <= 0.0 and survival_ref != null:
				_attack_cd = 1.65
				survival_ref.apply_damage(attack_damage, "Wild Beast")
		else:
			_steer_forward_toward(to_p, chase_speed, 7.2, delta)
	elif is_bushpig and not provoked and player_ref != null and dist_to_player < (11.5 if player_sprinting else 6.8):
		state = AnimalState.FLEE
		var away := global_position - player_ref.global_position
		_steer_forward_toward(away, chase_speed * 0.90, 6.8, delta)
	else:
		provoked = false
		_process_natural_wildlife(delta, dist_to_player)

	move_and_slide()
	if is_on_wall() and state == AnimalState.WANDER:
		_roam_target = _pick_dry_waypoint()
	if _gait != null:
		_gait.update_gait(delta, Vector2(velocity.x, velocity.z).length(), 0.0)
	_update_organic_animation(delta)

func _process_natural_wildlife(delta: float, dist_to_player: float) -> void:
	if dist_to_player < 12.0 and player_ref != null and state != AnimalState.WANDER:
		state = AnimalState.ALERT
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 7.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 7.0, 0.0, 1.0))
		var to_p := player_ref.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), clampf(delta * 3.5, 0.0, 1.0))
		return

	_state_timer -= delta
	match state:
		AnimalState.GRAZING, AnimalState.IDLE_LOOK, AnimalState.ALERT, AnimalState.FLEE:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			if _state_timer <= 0.0:
				var pick := _rng.randf()
				if pick < 0.56:
					_roam_target = _pick_dry_waypoint()
					state = AnimalState.WANDER
					_state_timer = _rng.randf_range(4.5, 8.5)
				elif pick < 0.82:
					state = AnimalState.GRAZING
					_state_timer = _rng.randf_range(3.0, 5.5)
				else:
					state = AnimalState.IDLE_LOOK
					_state_timer = _rng.randf_range(2.0, 3.8)
		AnimalState.WANDER:
			var to_t := _roam_target - global_position
			to_t.y = 0.0
			if to_t.length() < 1.5 or _state_timer <= 0.0:
				state = AnimalState.GRAZING if _rng.randf() < 0.65 else AnimalState.IDLE_LOOK
				_state_timer = _rng.randf_range(2.5, 5.0)
			else:
				_steer_forward_toward(to_t, roam_speed, 3.8, delta)

func _update_organic_animation(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var target_graze := 1.0 if state == AnimalState.GRAZING and hspeed < 0.25 else 0.0
	_graze_blend = lerpf(_graze_blend, target_graze, clampf(delta * 3.4, 0.0, 1.0))
	_look_sway_t += delta

	# Lively stride amplitude even at gentle walking speed (NO sliding feet!)
	var amp := clampf(hspeed / 2.2, 0.0, 1.0) * 0.34 + clampf((hspeed - 2.2) / 3.0, 0.0, 1.0) * 0.12
	if hspeed > 0.12:
		_gait_phase += delta * (4.6 + hspeed * 2.45)
	if _model_holder != null:
		var bob := absf(sin(_gait_phase)) * amp * 0.26 if hspeed > 0.12 else 0.0
		_model_holder.position.y = bob
		var stride_roll := sin(_gait_phase) * amp * 0.12 if hspeed > 0.12 else 0.0
		_model_holder.rotation.z = stride_roll
		var idle_sway := sin(_look_sway_t * 1.45) * 0.16 if state == AnimalState.IDLE_LOOK else 0.0
		_model_holder.rotation.y = PI + idle_sway
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("phase", _gait_phase)
		_shader_mat.set_shader_parameter("amp", amp)
		_shader_mat.set_shader_parameter("graze", _graze_blend)
		_shader_mat.set_shader_parameter("hit", clampf(_hit_flash * 6.0, 0.0, 1.0))

func apply_damage(amount: float, attacker: Node = null) -> void:
	if is_dead:
		return
	provoked = true
	hp = maxf(0.0, hp - amount)
	_hit_flash = 0.16
	HollowAudio.play_3d("beast_growl", global_position, -3.0, 38.0, 1.08)
	HollowVFX.spawn_hit_impact(global_position, amount, amount >= 30.0)
	if attacker is Node3D:
		var push := global_position - (attacker as Node3D).global_position
		push.y = 0.0
		if push.length_squared() > 0.01:
			velocity.x += push.normalized().x * 6.5
			velocity.z += push.normalized().z * 6.5
	if _label != null:
		_label.text = "%s (%d/%d)" % ["WILD BOAR" if is_bushpig else "WILD HYENA", int(ceil(hp)), int(max_hp)]
	if hp <= 0.01:
		_die()

func _die() -> void:
	is_dead = true
	HollowAudio.play_3d("beast_growl", global_position, -2.0, 42.0, 0.78)
	provoked = false
	velocity = Vector3.ZERO
	_collision.disabled = true
	_visual_mesh.visible = false
	_respawn_timer = respawn_delay

	HollowWorldState.beasts_hunted_count += 1
	HollowWorldState.set_flag("hunted_beast", true)

	if _harvest_pickup != null and is_instance_valid(_harvest_pickup):
		_harvest_pickup.queue_free()
	var drop := InteractablePickup.new()
	drop.name = "BeastCarcass_" + beast_id
	drop.interaction_id = "harvest_%s_%d" % [beast_id, HollowWorldState.beasts_hunted_count]
	drop.display_name = "Wild Meat & Pelt"
	drop.action_verb = "Harvest"
	drop.item_id = "raw_meat"
	drop.item_amount = 2
	drop.primitive_color = Color(0.62, 0.24, 0.16)
	drop.primitive_size = Vector3(0.85, 0.35, 0.65)
	drop.pickup_note = "Also collected 1x Wild Beast Pelt!"
	drop.position = global_position
	drop.interacted.connect(func(_a, res):
		if bool(res.get("picked_up", false)):
			HollowWorldState.add_item("pelt", 1)
	)
	get_parent().add_child(drop)
	_harvest_pickup = drop
	defeated.emit(self)

func _respawn() -> void:
	is_dead = false
	provoked = false
	state = AnimalState.WANDER
	hp = max_hp
	global_position = home_pos
	_collision.disabled = false
	_visual_mesh.visible = true
	if _label != null:
		_label.text = "WILD BOAR" if is_bushpig else "WILD HYENA"
