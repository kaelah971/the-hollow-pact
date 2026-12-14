class_name HollowDragon
extends Node3D
## The Dragon aerial & ground-perching apex threat (GDD Sections 3, 8, 9 & Milestones 4–5).
## Features live PBR wing-flapping / breathing vertex shader and a natural multi-state
## flight cycle: SOARING -> DESCENDING -> GROUNDED (perches on ground) -> TAKING_OFF.

signal breath_hazard_triggered(pos: Vector3)
signal dragon_defeated()

enum FlightState { SOARING, DESCENDING, GROUNDED, TAKING_OFF }

const DRAGON_COLOR := Color(0.863, 0.149, 0.149)  # #DC2626
const BASE_CENTER := Vector3(4.0, 22.0, -112.0)

const DRAGON_ANIM_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D rough_tex;
uniform sampler2D metal_tex;
uniform float flap_speed = 2.6;
uniform float flap_amp = 0.24;
uniform float breath_speed = 1.6;
uniform float breath_amp = 0.048;
uniform float fire_glow : hint_range(0.0, 2.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	float wing_mask = smoothstep(0.32, 0.88, abs(VERTEX.x)) * smoothstep(-0.25, 0.25, VERTEX.y);
	float flap = sin(TIME * flap_speed - abs(VERTEX.x) * 1.9) * flap_amp * wing_mask;
	VERTEX.y += flap;
	VERTEX.z += flap * 0.24;

	float torso_mask = (1.0 - wing_mask) * smoothstep(-0.35, 0.35, VERTEX.y);
	float inhale = sin(TIME * breath_speed) * breath_amp * torso_mask;
	VERTEX.xz *= 1.0 + inhale;
	VERTEX.y += inhale * 0.55;

	float head_mask = smoothstep(0.28, 0.80, VERTEX.y) * (1.0 - wing_mask);
	float sway = sin(TIME * 2.1 + sign(VERTEX.x) * 1.1) * 0.045 * head_mask;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 1.7 + sign(VERTEX.x) * 0.9) * 0.03 * head_mask;
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	ALBEDO = alb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.30;
	ROUGHNESS = clamp(texture(rough_tex, UV).g * 0.90, 0.28, 0.95);
	METALLIC = texture(metal_tex, UV).b * 0.38;
	float throat_mask = (1.0 - smoothstep(0.28, 0.55, abs(v_local_pos.x))) * smoothstep(0.05, 0.55, v_local_pos.y);
	float red_scale = clamp((alb.r - max(alb.g, alb.b)) * 2.2, 0.0, 1.0);
	vec3 fire_em = vec3(1.0, 0.36, 0.05) * fire_glow * throat_mask * (0.15 + 0.65 * red_scale);
	vec3 flash_em = vec3(0.95, 0.22, 0.14) * hit_flash * 1.25;
	EMISSION = fire_em + flash_em;
}
"""

@export var max_hp: float = 160.0

var hp: float = 160.0
var is_dead: bool = false
var siege_mode: bool = false
var flight_state: FlightState = FlightState.SOARING
var player_ref: HollowPlayer = null
var survival_ref: HollowSurvival = null

var _visual_mesh: Node3D
var _model_holder: Node3D
var _shader_mat: ShaderMaterial = null
var _body_mat: StandardMaterial3D = null
var _label: Label3D
var _orbit_angle: float = 0.0
var _state_timer: float = 18.0
var _perch_index: int = 0
var _perch_spots: Array[Vector3] = [
	Vector3(16.0, 0.10, -58.0),                                   # Valley Waterfall Overlook (visible from Village & Bridge!)
	Vector3(18.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.15, -120.0), # Dragon's Roost Plateau
]
var _current_perch: Vector3 = Vector3(16.0, 0.10, -58.0)
var _bank_roll: float = 0.0
var _pitch_tilt: float = 0.0
var _breath_cd: float = 5.0
var _hit_flash: float = 0.0

# Active area-denial fire hazard ring on the ground
var hazard_active: bool = false
var hazard_pos: Vector3 = Vector3.ZERO
var hazard_radius: float = 5.2
var _hazard_timer: float = 0.0
var _hazard_mesh: MeshInstance3D

func _ready() -> void:
	name = "TheDragon"
	add_to_group("hp_damageable")
	add_to_group("hp_monster")
	hp = max_hp
	_build_visual()
	global_position = BASE_CENTER + Vector3(24.0, 0.0, 0.0)

func _build_visual() -> void:
	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	_model_holder = HollowVisuals.mount_mesh_res(
		_visual_mesh,
		"res://assets/dragon/dragon_mesh.res",
		"res://assets/dragon/dragon_twin_albedo_0.jpg",
		12.5,
		-1,
		180.0,
		Vector3.ZERO
	)
	if _model_holder != null:
		# Upgrade mounted dragon mesh to live PBR wing-flapping & breathing shader!
		var mi := _model_holder.find_child("ResMesh", true, false) as MeshInstance3D
		if mi != null:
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
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		var body := MeshInstance3D.new()
		body.name = "DragonCone"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 2.6
		cm.height = 7.4
		cm.radial_segments = 4
		body.mesh = cm
		body.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_body_mat = StandardMaterial3D.new()
		_body_mat.albedo_color = DRAGON_COLOR
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(0.55, 0.06, 0.04)
		_body_mat.emission_energy_multiplier = 0.45
		body.material_override = _body_mat
		_visual_mesh.add_child(body)

	_label = Interactable.create_floating_label(_visual_mesh, "DRAGON", Vector3(0.0, 6.8, 0.0), Color(1.0, 0.36, 0.32), 0.015)

	# Area-denial fire hazard ring (world-space positioned via top_level)
	_hazard_mesh = MeshInstance3D.new()
	_hazard_mesh.name = "DragonFireHazard"
	_hazard_mesh.top_level = true
	var hm := CylinderMesh.new()
	hm.top_radius = hazard_radius
	hm.bottom_radius = hazard_radius
	hm.height = 0.25
	_hazard_mesh.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.98, 0.28, 0.08, 0.58)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.32, 0.06)
	hmat.emission_energy_multiplier = 1.4
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hazard_mesh.material_override = hmat
	_hazard_mesh.visible = false
	_visual_mesh.add_child(_hazard_mesh)
	# Populate roaring stylized painterly Dragon fire vortex (fal vfx_dragon_fire.png!)
	HollowVFX.populate_dragon_fire_vortex(_hazard_mesh, hazard_radius)

func set_siege_mode(enabled: bool) -> void:
	siege_mode = enabled
	if enabled:
		flight_state = FlightState.SOARING
		_state_timer = 16.0
	if enabled and is_dead:
		is_dead = false
		hp = max_hp
		_visual_mesh.visible = true

func _physics_process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		if _body_mat != null:
			_body_mat.albedo_color = Color(1.0, 0.85, 0.85) if _hit_flash > 0.0 else DRAGON_COLOR
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("hit_flash", clampf(_hit_flash * 6.0, 0.0, 1.0))
		_shader_mat.set_shader_parameter("fire_glow", 1.35 if hazard_active else 0.25)

	if is_dead or HollowWorldState.world_transformed:
		_visual_mesh.visible = false
		_hazard_mesh.visible = false
		hazard_active = false
		return

	_visual_mesh.visible = true
	var escalated := HollowWorldState.has_flag("curse_stage_2_active") or siege_mode

	var target_roll := 0.0
	var target_pitch := 0.0
	var flap_speed := 2.6
	var flap_amp := 0.26

	match flight_state:
		FlightState.SOARING:
			var orbit_r := 36.0 if escalated else 28.0
			var orbit_y := 13.5 if siege_mode else (19.0 if escalated else 22.0)
			var speed := 0.48 if escalated else 0.32
			_orbit_angle += speed * delta
			var prev_pos := global_position
			# Graceful figure-8 / sweeping ellipse soaring above Tower, Waterfall & Valley
			var next_pos := Vector3(
				BASE_CENTER.x + cos(_orbit_angle) * orbit_r,
				orbit_y + sin(_orbit_angle * 2.0) * 2.8,
				BASE_CENTER.z + sin(_orbit_angle) * (orbit_r * 0.78)
			)
			global_position = global_position.lerp(next_pos, clampf(delta * 2.2, 0.0, 1.0))
			var move_dir := global_position - prev_pos
			var flat_dir := Vector3(move_dir.x, 0.0, move_dir.z)
			if flat_dir.length_squared() > 0.0001:
				var desired_yaw := atan2(-flat_dir.x, -flat_dir.z)
				var yaw_diff := angle_difference(rotation.y, desired_yaw)
				rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 3.5, 0.0, 1.0))
				target_roll = clampf(-yaw_diff * 1.8, -0.34, 0.34)
				target_pitch = clampf(move_dir.y * 1.4, -0.22, 0.26)
			flap_speed = 2.8 if move_dir.y > 0.0 else 1.85
			flap_amp = 0.28 if move_dir.y > 0.0 else 0.14  # Glides smoothly on downstrokes!

			if not siege_mode:
				_state_timer -= delta
				if _state_timer <= 0.0:
					_current_perch = _perch_spots[_perch_index % _perch_spots.size()]
					_perch_index += 1
					flight_state = FlightState.DESCENDING

		FlightState.DESCENDING:
			var to_perch := _current_perch - global_position
			var dist := to_perch.length()
			if dist <= 1.1:
				global_position = _current_perch
				flight_state = FlightState.GROUNDED
				_state_timer = 11.5
				HollowAudio.play_3d("dragon_roar", global_position, -2.0, 140.0, 0.92)
			else:
				var approach_speed := clampf(dist * 0.9, 5.5, 14.0)
				global_position += to_perch.normalized() * approach_speed * delta
				var flat_d := Vector3(to_perch.x, 0.0, to_perch.z)
				if flat_d.length_squared() > 0.05:
					rotation.y = lerp_angle(rotation.y, atan2(-flat_d.x, -flat_d.z), clampf(delta * 3.0, 0.0, 1.0))
				# Flare wings & pitch nose slightly upward as it touches down naturally
				target_pitch = lerpf(-0.18, 0.20, clampf(1.0 - dist / 16.0, 0.0, 1.0))
				flap_speed = 3.6
				flap_amp = 0.30

		FlightState.GROUNDED:
			# Perched naturally on the ground: slow heavy wing-breathing & scanning toward the player
			flap_speed = 1.05
			flap_amp = 0.06
			target_roll = 0.0
			target_pitch = 0.0
			if player_ref != null and is_instance_valid(player_ref):
				var to_p := player_ref.global_position - global_position
				to_p.y = 0.0
				if to_p.length() < 42.0 and to_p.length() > 1.0:
					rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), clampf(delta * 1.4, 0.0, 1.0))
			_state_timer -= delta
			if _state_timer <= 0.0 or _hit_flash > 0.05:
				flight_state = FlightState.TAKING_OFF
				_state_timer = 3.2
				HollowAudio.play_3d("dragon_roar", global_position, -1.5, 150.0, 1.05)

		FlightState.TAKING_OFF:
			# Powerful wingbeats lifting smoothly upward and banking into a soaring climb
			flap_speed = 4.3
			flap_amp = 0.38
			target_pitch = 0.28
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			if fwd.length_squared() < 0.01:
				fwd = Vector3.FORWARD
			global_position += (fwd.normalized() * 8.5 + Vector3.UP * 6.8) * delta
			_state_timer -= delta
			if _state_timer <= 0.0 or global_position.y >= BASE_CENTER.y - 2.0:
				flight_state = FlightState.SOARING
				_state_timer = 22.0

	_bank_roll = lerpf(_bank_roll, target_roll, clampf(delta * 3.5, 0.0, 1.0))
	_pitch_tilt = lerpf(_pitch_tilt, target_pitch, clampf(delta * 3.5, 0.0, 1.0))
	if _model_holder != null:
		_model_holder.rotation.x = _pitch_tilt
		_model_holder.rotation.z = _bank_roll
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("flap_speed", flap_speed)
		_shader_mat.set_shader_parameter("flap_amp", flap_amp)

	# Area-denial fire breath hazard over Tower Hills / exposed open clearings
	if hazard_active:
		_hazard_timer -= delta
		if player_ref != null and survival_ref != null:
			var flat_dist := Vector2(player_ref.global_position.x - hazard_pos.x, player_ref.global_position.z - hazard_pos.z).length()
			if flat_dist <= hazard_radius and absf(player_ref.global_position.y - hazard_pos.y) < 3.0:
				survival_ref.apply_damage(18.0 * delta, "Dragon Breath")
		if _hazard_timer <= 0.0:
			hazard_active = false
			_hazard_mesh.visible = false
	else:
		_breath_cd -= delta
		if _breath_cd <= 0.0 and player_ref != null:
			var dist_to_tower := Vector2(player_ref.global_position.x - BASE_CENTER.x, player_ref.global_position.z - BASE_CENTER.z).length()
			var trigger_r := 56.0 if escalated else 38.0
			if dist_to_tower <= trigger_r:
				trigger_fire_hazard(player_ref.global_position)

func trigger_fire_hazard(target_pos: Vector3) -> void:
	hazard_active = true
	hazard_pos = Vector3(target_pos.x, target_pos.y + 0.12, target_pos.z)
	_hazard_timer = 4.0
	_breath_cd = 8.5 if siege_mode else 12.0
	_hazard_mesh.global_position = hazard_pos
	_hazard_mesh.visible = true
	HollowAudio.play_3d("dragon_roar", global_position, -1.0, 160.0)
	HollowAudio.play_3d("dragon_fire", hazard_pos, -1.5, 90.0)
	HollowVFX.add_camera_trauma(0.45)
	breath_hazard_triggered.emit(hazard_pos)

func apply_damage(amount: float, _attacker: Node = null) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash = 0.18
	HollowAudio.play_3d("dragon_roar", global_position, -2.0, 150.0, 1.12)
	HollowVFX.spawn_hit_impact(global_position, amount, true, Color(1.0, 0.55, 0.25))
	if _label != null:
		_label.text = "DRAGON (%d/%d)" % [int(ceil(hp)), int(max_hp)]
	if hp <= 0.01:
		is_dead = true
		HollowAudio.play_3d("dragon_roar", global_position, 0.0, 180.0, 0.72)
		hazard_active = false
		_hazard_mesh.visible = false
		_visual_mesh.visible = false
		dragon_defeated.emit()
