class_name HollowMonster
extends CharacterBody3D
## Ground threat actor for The Hollow Pact (GDD Sections 8 & 9).
## Supports: "zombie", "werewolf", "vampire", "hostile_human".
## Parent handles collision, active time window, zone patrol/chase/lunge/shadow-retreat AI, and HP;
## child `VisualMesh` isolates the GDD color-coded primitive shape and floating 3D label.

signal defeated(monster: HollowMonster)

const GRAVITY := 18.0
const VISUAL_PRESETS := {
	"zombie":        {"color": Color(0.212, 0.325, 0.078), "label": "JAW STALKER",       "hp": 45.0, "patrol": 1.6, "chase": 3.1, "dmg": 14.0, "aggro": 11.0, "reward": 12}, # #365314
	"werewolf":      {"color": Color(0.471, 0.208, 0.059), "label": "STORM APE",         "hp": 75.0, "patrol": 2.8, "chase": 5.8, "dmg": 22.0, "aggro": 15.0, "reward": 26}, # #78350F
	"vampire":       {"color": Color(0.494, 0.133, 0.808), "label": "LANTERN MOTH FAE",  "hp": 65.0, "patrol": 3.0, "chase": 6.4, "dmg": 18.0, "aggro": 16.0, "reward": 28}, # #7E22CE
	"hostile_human": {"color": Color(0.600, 0.106, 0.106), "label": "OBSIDIAN BRUTE",    "hp": 55.0, "patrol": 2.4, "chase": 4.6, "dmg": 15.0, "aggro": 12.0, "reward": 20}, # #991B1B
}

@export var kind: String = "zombie"
@export var active_window: String = "night"   # "always", "night", "dusk_night", "quest"
@export var patrol_radius: float = 9.0
@export var quest_tag: String = ""            # e.g. "vampire_ambush", "rescue_raid", "tower_siege"
@export var respawn_delay: float = 75.0

var home_pos: Vector3 = Vector3.ZERO
var max_hp: float = 45.0
var hp: float = 45.0
var is_dead: bool = false
var force_active: bool = false
var player_ref: HollowPlayer = null
var survival_ref: HollowSurvival = null

var _patrol_speed: float = 1.6
var _chase_speed: float = 3.1
var _attack_damage: float = 14.0
var _aggro_range: float = 11.0
var _coin_reward: int = 12
var _base_color: Color = Color(0.212, 0.325, 0.078)
var _label_base: String = "ZOMBIE"

## Wave 2 reskin: legacy monster kinds now wear the new baked sculpt roster (no old GLBs/SCNs).
const MONSTER_MODELS := {
	"zombie":        {"path": "res://assets/hollow_pact/monsters/jaw_stalker/jaw_stalker_mesh.res", "height": 2.30, "yaw": 180.0, "sculpt": "jaw_stalker"},
	"werewolf":      {"path": "res://assets/hollow_pact/monsters/storm_ape/storm_ape_mesh.res", "height": 2.70, "yaw": 180.0, "sculpt": "storm_ape"},
	"vampire":       {"path": "res://assets/hollow_pact/monsters/lantern_moth_fae/lantern_moth_fae_mesh.res", "height": 2.10, "yaw": 180.0, "sculpt": "lantern_moth_fae"},
	"hostile_human": {"path": "res://assets/hollow_pact/monsters/obsidian_brute/obsidian_brute_mesh.res", "height": 2.60, "yaw": 180.0, "sculpt": "obsidian_brute"},
}

var _visual_mesh: Node3D
var _body_mat: StandardMaterial3D
var _label: Label3D
var _collision: CollisionShape3D
var _anim_player: AnimationPlayer = null
var _gait: HollowGaitController = null

var _roam_target: Vector3 = Vector3.ZERO
var _roam_wait: float = 0.0
var _attack_cd: float = 0.0
var _lunge_timer: float = 0.0
var _lunge_cd: float = 0.0
var _retreat_timer: float = 0.0
var _telegraph_timer: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _hit_flash: float = 0.0
var _respawn_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	add_to_group("hp_damageable")
	add_to_group("hp_monster")
	collision_layer = 4
	collision_mask = 1

	var p: Dictionary = VISUAL_PRESETS.get(kind, VISUAL_PRESETS["zombie"])
	_base_color = p["color"]
	_label_base = String(p["label"])
	max_hp = float(p["hp"])
	hp = max_hp
	_patrol_speed = float(p["patrol"])
	_chase_speed = float(p["chase"])
	_attack_damage = float(p["dmg"])
	_aggro_range = float(p["aggro"])
	_coin_reward = int(p["reward"])

	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_roam_target = home_pos
	_build_structure()
	_sync_active_visibility()

func _build_structure() -> void:
	_collision = CollisionShape3D.new()
	_collision.name = "Collision"
	var col_shape: Shape3D
	var col_y := 0.9
	match kind:
		"zombie":
			var b := BoxShape3D.new()
			b.size = Vector3(0.82, 1.75, 0.82)
			col_shape = b
			col_y = 0.875
		"werewolf":
			var c := CapsuleShape3D.new()
			c.radius = 0.44
			c.height = 2.35
			col_shape = c
			col_y = 1.175
		"vampire":
			var vc := CapsuleShape3D.new()
			vc.radius = 0.28
			vc.height = 1.85
			col_shape = vc
			col_y = 0.925
		_:
			var hc := CapsuleShape3D.new()
			hc.radius = 0.36
			hc.height = 1.75
			col_shape = hc
			col_y = 0.875
	_collision.shape = col_shape
	_collision.position = Vector3(0.0, col_y, 0.0)
	add_child(_collision)

	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	var label_h := 2.95 if kind == "werewolf" else 2.45
	var mcfg: Dictionary = MONSTER_MODELS.get(kind, {})
	var mpath := String(mcfg.get("path", ""))
	var mounted: Node3D = null
	if mpath.ends_with(".res"):
		mounted = HollowVisuals.mount_mesh_res(_visual_mesh, mpath, mpath.replace("_mesh.res", "_albedo.png"), float(mcfg.get("height", 2.2)), -1, float(mcfg.get("yaw", 180.0)))
	else:
		mounted = HollowVisuals.mount_scene(_visual_mesh, mpath, float(mcfg.get("height", 1.82)), 1, float(mcfg.get("yaw", 180.0)))
	if mounted != null:
		_gait = HollowGaitController.new()
		_gait.name = "GaitController"
		add_child(_gait)
		_gait.setup_sculpt_motion(_visual_mesh, String(mcfg.get("sculpt", "jaw_stalker")))
		_anim_player = null
		_label = Interactable.create_floating_label(_visual_mesh, _label_base, Vector3(0.0, label_h, 0.0), Color(1.0, 0.72, 0.62), 0.0075)
		return

	var mi := MeshInstance3D.new()
	mi.name = "MonsterPrimitive"
	var mesh: Mesh
	match kind:
		"zombie":
			var bm := BoxMesh.new()
			bm.size = Vector3(0.82, 1.75, 0.82)
			mesh = bm
			label_h = 2.2
		"werewolf":
			var wm := CapsuleMesh.new()
			wm.radius = 0.44
			wm.height = 2.35
			mesh = wm
			label_h = 2.85
		"vampire":
			var vm := CapsuleMesh.new()
			vm.radius = 0.28
			vm.height = 1.85
			mesh = vm
			label_h = 2.35
		_:
			var hm := CapsuleMesh.new()
			hm.radius = 0.36
			hm.height = 1.75
			mesh = hm
			label_h = 2.25
	mi.mesh = mesh
	mi.position = Vector3(0.0, col_y, 0.0)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _base_color
	_body_mat.roughness = 0.82
	mi.material_override = _body_mat
	_visual_mesh.add_child(mi)
	_label = Interactable.create_floating_label(_visual_mesh, _label_base, Vector3(0.0, label_h, 0.0), Color(1.0, 0.72, 0.62), 0.0075)

func is_currently_active() -> bool:
	if is_dead or HollowWorldState.world_transformed:
		return false
	if force_active:
		return true
	match active_window:
		"always":
			return true
		"night":
			return HollowWorldState.is_night
		"dusk_night":
			return HollowWorldState.time_of_day >= 17.5 or HollowWorldState.time_of_day < 6.0
		"quest":
			return false
	return false

func _sync_active_visibility() -> void:
	var act := is_currently_active()
	if _visual_mesh != null:
		_visual_mesh.visible = act
	if _collision != null:
		_collision.disabled = not act

func _physics_process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		if _body_mat != null:
			_body_mat.albedo_color = Color(1.0, 0.92, 0.92) if _hit_flash > 0.0 else _base_color
		if _visual_mesh != null:
			HollowVisuals.tint_model(_visual_mesh, Color(1.75, 1.55, 1.45) if _hit_flash > 0.0 else Color.WHITE)

	if is_dead:
		if quest_tag.is_empty() and not HollowWorldState.world_transformed:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_respawn()
		return

	_sync_active_visibility()
	if not is_currently_active():
		velocity = Vector3.ZERO
		return

	if _attack_cd > 0.0: _attack_cd = maxf(0.0, _attack_cd - delta)
	if _lunge_timer > 0.0: _lunge_timer = maxf(0.0, _lunge_timer - delta)
	if _lunge_cd > 0.0: _lunge_cd = maxf(0.0, _lunge_cd - delta)
	if _retreat_timer > 0.0: _retreat_timer = maxf(0.0, _retreat_timer - delta)
	if _knockback_vel.length_squared() > 0.01:
		_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, clampf(delta * 9.0, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var speed_mod := 1.0
	var dmg_mod := 1.0
	# Vampires are weaker/slower during harsh daylight (GDD Section 8)
	if kind == "vampire" and not HollowWorldState.is_night and HollowWorldState.time_of_day >= 7.0 and HollowWorldState.time_of_day < 17.5:
		speed_mod = 0.65
		dmg_mod = 0.65

	var dist := INF
	if player_ref != null and is_instance_valid(player_ref):
		dist = global_position.distance_to(player_ref.global_position)

	# Trader's Post safe perimeter discourages roaming non-siege monsters
	var player_in_trader_safe := player_ref != null and Vector2(player_ref.global_position.x + 42.0, player_ref.global_position.z - 26.0).length() < 9.5
	var can_chase := player_ref != null and dist <= _aggro_range and (not player_in_trader_safe or force_active)

	if _retreat_timer > 0.0 and player_ref != null:
		# Vampire shadow-step retreat after strike
		var away := global_position - player_ref.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			var d := away.normalized()
			velocity.x = d.x * _chase_speed * 1.15 * speed_mod
			velocity.z = d.z * _chase_speed * 1.15 * speed_mod
	elif can_chase:
		var to_p := player_ref.global_position - global_position
		to_p.y = 0.0
		var d_flat := to_p.length()
		var dir := to_p.normalized() if d_flat > 0.01 else Vector3.FORWARD

		# Werewolf lunge burst along bush tracks
		if kind == "werewolf" and d_flat > 2.6 and d_flat < 6.8 and _lunge_cd <= 0.0:
			_lunge_timer = 0.35
			_lunge_cd = 3.2
			HollowAudio.play_3d("werewolf_roar", global_position, -2.0, 42.0)

		if d_flat <= 2.25:
			velocity.x = _knockback_vel.x
			velocity.z = _knockback_vel.z
			# Telegraphed Attack Wind-Up (0.28s crimson lean-back cue so player can read & dodge!)
			if _telegraph_timer > 0.0:
				_telegraph_timer -= delta
				if _visual_mesh != null:
					_visual_mesh.rotation.x = -0.22
					HollowVisuals.tint_model(_visual_mesh, Color(1.55, 0.72, 0.65))
				if _telegraph_timer <= 0.0 and survival_ref != null:
					if _visual_mesh != null:
						_visual_mesh.rotation.x = 0.0
						HollowVisuals.tint_model(_visual_mesh, Color.WHITE)
					_attack_cd = 1.45 if kind != "zombie" else 1.85
					_play_kind_sfx(-2.0)
					if d_flat <= 2.65:
						survival_ref.apply_damage(_attack_damage * dmg_mod, _label_base)
					if kind == "vampire":
						_retreat_timer = 0.75
			elif _attack_cd <= 0.0 and survival_ref != null:
				_telegraph_timer = 0.28
		else:
			if _telegraph_timer > 0.0:
				_telegraph_timer = 0.0
				if _visual_mesh != null:
					_visual_mesh.rotation.x = 0.0
					HollowVisuals.tint_model(_visual_mesh, Color.WHITE)
			var spd := (_chase_speed * (1.65 if _lunge_timer > 0.0 else 1.0)) * speed_mod
			velocity.x = dir.x * spd + _knockback_vel.x
			velocity.z = dir.z * spd + _knockback_vel.z
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 9.0, 0.0, 1.0))
	else:
		_process_patrol(delta, speed_mod)

	move_and_slide()
	if _gait != null:
		_gait.set_combat_flags(_telegraph_timer > 0.0, false)
		_gait.update_gait(delta, Vector2(velocity.x, velocity.z).length(), 0.0)

func _process_patrol(delta: float, speed_mod: float) -> void:
	var to_t := _roam_target - global_position
	to_t.y = 0.0
	if to_t.length() < 1.2:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_roam_wait -= delta
		if _roam_wait <= 0.0:
			var ang := _rng.randf_range(0.0, TAU)
			var r := _rng.randf_range(2.0, patrol_radius)
			_roam_target = home_pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
			_roam_wait = _rng.randf_range(1.2, 3.2)
	else:
		var dir := to_t.normalized()
		velocity.x = dir.x * _patrol_speed * speed_mod
		velocity.z = dir.z * _patrol_speed * speed_mod
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 5.0, 0.0, 1.0))

func apply_damage(amount: float, attacker: Node = null) -> void:
	if is_dead or not is_currently_active():
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash = 0.16
	_telegraph_timer = 0.0
	if _visual_mesh != null:
		_visual_mesh.rotation.x = 0.0
	if attacker is Node3D:
		var push := global_position - (attacker as Node3D).global_position
		push.y = 0.0
		if push.length_squared() > 0.01:
			_knockback_vel = push.normalized() * (8.5 if amount >= 30.0 else 5.5)
	HollowVFX.spawn_hit_impact(global_position, amount, amount >= 30.0)
	if _label != null:
		_label.text = "%s (%d/%d)" % [_label_base, int(ceil(hp)), int(max_hp)]
	if hp <= 0.01:
		_die()

func _play_kind_sfx(vol_db: float = -2.5, pitch: float = 1.0) -> void:
	match kind:
		"zombie": HollowAudio.play_3d("zombie_groan", global_position, vol_db, 38.0, pitch)
		"werewolf": HollowAudio.play_3d("werewolf_roar", global_position, vol_db, 48.0, pitch)
		"vampire": HollowAudio.play_3d("vampire_shriek", global_position, vol_db, 46.0, pitch)
		_: HollowAudio.play_3d("unarmed_hit", global_position, vol_db, 30.0, pitch)

func _die() -> void:
	is_dead = true
	_play_kind_sfx(-1.5, 0.82)
	velocity = Vector3.ZERO
	_sync_active_visibility()
	_respawn_timer = respawn_delay
	HollowWorldState.add_money(_coin_reward)
	defeated.emit(self)

func _respawn() -> void:
	is_dead = false
	hp = max_hp
	global_position = home_pos
	if _label != null:
		_label.text = _label_base
	_sync_active_visibility()
