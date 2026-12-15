class_name HollowTacticalAI
extends RefCounted
## Advanced Monster Combat AI, Action Token Pool, LimboAI Boss HSM, Beehave Mob Behavior Trees,
## Zero-Slide 2-Leg & 4-Leg Gait (AnimationTree + Articulated Quadruped Rigs), Active Area3D Attack
## Hitboxes, Ranged Projectiles, Timed Parry Stagger, Citizen Raiding + Hero Rescue Aggro Switch & Active Ragdoll!

# ==============================================================================
# 1. SHARED ACTION TOKEN POOL (Combat Choreography — Prevents Dogpiling!)
# ==============================================================================
class CombatDirector extends RefCounted:
	const MAX_REGULAR_TOKENS := 2
	static var active_holders: Array[int] = []

	static func reset() -> void:
		active_holders.clear()

	static func request_token(actor_id: int) -> bool:
		if active_holders.has(actor_id):
			return true
		if active_holders.size() < MAX_REGULAR_TOKENS:
			active_holders.append(actor_id)
			return true
		return false

	static func release_token(actor_id: int) -> void:
		active_holders.erase(actor_id)

	static func has_token(actor_id: int) -> bool:
		return active_holders.has(actor_id)

	static func active_token_count() -> int:
		return active_holders.size()


# ==============================================================================
# 2. RANGED ENEMY PROJECTILE WITH ACTIVE AREA3D HITBOX (Vampires, Ferrymen, Bosses)
# ==============================================================================
class EnemyProjectile extends Area3D:
	var velocity_vec: Vector3 = Vector3.ZERO
	var damage: float = 16.0
	var source_name: String = "Monster"
	var shooter: Node = null
	var survival_ref: HollowSurvival = null
	var _life: float = 3.2

	func configure(pos: Vector3, dir: Vector3, spd: float, dmg: float, src: String, owner_m: Node, s_ref: HollowSurvival, col: Color) -> void:
		position = pos
		velocity_vec = dir.normalized() * spd
		damage = dmg
		source_name = src
		shooter = owner_m
		survival_ref = s_ref
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		monitorable = false

		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.55
		cs.shape = sp
		add_child(cs)

		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		global_position += velocity_vec * delta
		for b in get_overlapping_bodies():
			if b is HollowPlayer:
				var p := b as HollowPlayer
				if p.has_method("resolve_incoming_strike"):
					var parry_res: Dictionary = p.resolve_incoming_strike(damage, source_name, shooter, velocity_vec.normalized())
					if bool(parry_res.get("parried", false)):
						queue_free()
						return
					var eff_dmg := float(parry_res.get("damage", damage))
					if eff_dmg > 0.0 and survival_ref != null:
						survival_ref.apply_damage(eff_dmg, source_name)
				elif survival_ref != null:
					survival_ref.apply_damage(damage, source_name)
				HollowVFX.spawn_hit_impact(global_position, damage, false, Color(1.0, 0.35, 0.25))
				queue_free()
				return


# ==============================================================================
# 3. BEEHAVE BEHAVIOR TREE LEAVES (Aggressive Combat Loop + Dual Targeting!)
# ==============================================================================
class BTConditionHasTarget extends ConditionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is TacticalMonster and (actor as TacticalMonster).resolve_active_target() != null:
			return SUCCESS
		return FAILURE

class BTConditionCanAttackWithToken extends ConditionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is TacticalMonster and (actor as TacticalMonster).try_acquire_attack_turn():
			return SUCCESS
		return FAILURE

class BTActionExecuteTelegraphedAttack extends ActionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if not (actor is TacticalMonster):
			return FAILURE
		var m := actor as TacticalMonster
		if m.attack_phase == TacticalMonster.Phase.IDLE:
			m.start_telegraphed_attack()
			return RUNNING
		if m.attack_phase == TacticalMonster.Phase.WIND_UP or m.attack_phase == TacticalMonster.Phase.ACTIVE_STRIKE or m.attack_phase == TacticalMonster.Phase.RECOVERY:
			return RUNNING
		return SUCCESS

class BTActionTacticalApproachStrafe extends ActionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is TacticalMonster:
			(actor as TacticalMonster).do_tactical_circle_strafe()
			return RUNNING
		return FAILURE

class BTActionPatrolHome extends ActionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is TacticalMonster:
			(actor as TacticalMonster).do_patrol()
			return RUNNING
		return FAILURE


# ==============================================================================
# 4. TACTICAL MONSTER & MULTI-PHASE BOSS ACTOR
# ==============================================================================
class TacticalMonster extends CharacterBody3D:
	signal defeated(monster: TacticalMonster)
	signal citizen_aggro_switched(monster: TacticalMonster, saved_citizen: Node)

	enum Phase { IDLE, WIND_UP, ACTIVE_STRIKE, RECOVERY, STAGGERED }

	const GRAVITY := 18.0
	## Wave 1 monster kinds (single-mesh Meshy sculpts; see hollow_pact/data/wave1_roster.md).
	const WAVE1_KINDS := ["skullhorn_satyr", "abyssal_lurker", "dusksaw_assassin", "void_reaper", "blade_summoner", "void_sorceress"]
	## Wave 2 roster: replaces EVERY remaining legacy monster kind. No old zombie/werewolf/vampire/
	## boar/wolf/brute/warden/lycan models remain in play; the dragon stays the L5 boss.
	const WAVE2_KINDS := ["jaw_stalker", "forest_colossus", "infernal_ravager", "tusked_behemoth", "smoke_wraith", "gorgon", "blue_tail_ninja", "storm_ape", "dark_ring_angel", "lantern_moth_fae", "obsidian_brute", "frost_yeti"]
	const SCULPT_KINDS := WAVE1_KINDS + WAVE2_KINDS
	## Per-kind moveset cycles (own telegraph shape / wind-up / VFX per move).
	const KIND_MOVESETS := {
		"skullhorn_satyr": ["charge_gore", "horn_rend", "hoof_stomp"],
		"abyssal_lurker": ["tail_whirl", "lunge_snap", "abyssal_spit"],
		"dusksaw_assassin": ["saw_crescent", "saw_leap", "blink_strike"],
		"void_reaper": ["void_crescent", "soul_drain", "void_nova"],
		"blade_summoner": ["blade_ring", "dash_slash", "dagger_volley"],
		"void_sorceress": ["orb_barrage", "rune_explosion", "soul_nova"],
		"jaw_stalker": ["leap_bite", "bite_grab", "lunge_snap"],
		"forest_colossus": ["slam", "punch_combo", "hoof_stomp"],
		"infernal_ravager": ["slam", "punch_combo", "hoof_stomp"],
		"tusked_behemoth": ["charge_gore", "hoof_stomp", "headbutt_shake"],
		"smoke_wraith": ["shadow_slash", "void_nova", "shadow_slash"],
		"gorgon": ["shadow_slash", "void_nova", "lunge_snap"],
		"blue_tail_ninja": ["blink_strike", "saw_crescent", "dash_slash"],
		"storm_ape": ["slam", "leaping_kick", "punch_combo"],
		"dark_ring_angel": ["shadow_slash", "void_nova", "leaping_kick"],
		"lantern_moth_fae": ["shadow_slash", "void_crescent", "shove"],
		"obsidian_brute": ["punch_combo", "slam", "leg_kick"],
		"frost_yeti": ["slam", "charge_gore", "punch_combo"],
	}
	## Wave 2 signature VFX styles (texture set + tint) used by the generic roster VFX branch.
	const ROSTER_VFX := {
		"jaw_stalker":      {"slash": "cyan",   "tint": Color(0.80, 1.00, 0.55), "fx": "slash"},
		"forest_colossus":  {"rune": "crimson", "tint": Color(1.00, 0.90, 0.50), "fx": "slam"},
		"infernal_ravager": {"slash": "crimson","rune": "crimson", "tint": Color(1.25, 0.70, 0.55), "fx": "boss"},
		"tusked_behemoth":  {"rune": "crimson", "tint": Color(1.15, 0.85, 0.55), "fx": "slam"},
		"smoke_wraith":     {"slash": "violet", "tint": Color(0.85, 0.85, 1.05), "fx": "slash"},
		"gorgon":           {"slash": "cyan",   "rune": "blade",   "tint": Color(0.65, 1.10, 0.60), "fx": "boss"},
		"blue_tail_ninja":  {"slash": "cyan",   "tint": Color(0.65, 0.90, 1.20), "fx": "slash"},
		"storm_ape":        {"slash": "cyan",   "rune": "blade",   "tint": Color(0.75, 0.95, 1.25), "fx": "slam"},
		"dark_ring_angel":  {"slash": "violet", "rune": "arcane",  "tint": Color(1.15, 0.82, 1.00), "fx": "boss"},
		"lantern_moth_fae": {"tint": Color(1.20, 1.10, 0.85), "fx": "orb"},
		"obsidian_brute":   {"rune": "crimson", "tint": Color(0.85, 0.82, 1.00), "fx": "slam"},
		"frost_yeti":       {"slash": "cyan",   "rune": "blade",   "tint": Color(0.85, 1.05, 1.25), "fx": "slam"},
	}
	const PRESETS := {
		# Level 1 — Default world / Shadow Fern Trail
		"skullhorn_satyr":  {"lbl": "SKULLHORN SATYR",  "hp": 60.0,  "spd": 5.6, "dmg": 14.0, "model": "skullhorn_satyr", "h": 2.35, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": true,  "ranged": false},
		"jaw_stalker":      {"lbl": "JAW STALKER",      "hp": 62.0,  "spd": 4.6, "dmg": 15.0, "model": "jaw_stalker", "h": 2.35, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"forest_colossus":  {"lbl": "FOREST COLOSSUS",  "hp": 105.0, "spd": 3.4, "dmg": 21.0, "model": "forest_colossus", "h": 2.95, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"infernal_ravager": {"lbl": "INFERNAL RAVAGER", "hp": 440.0, "spd": 5.2, "dmg": 25.0, "model": "infernal_ravager", "h": 3.35, "tint": Color(1.0, 1.0, 1.0), "boss": true,  "quad": false, "ranged": true},
		# Level 2 — Flooded River Fields
		"abyssal_lurker":   {"lbl": "ABYSSAL LURKER",   "hp": 66.0,  "spd": 6.0, "dmg": 16.0, "model": "abyssal_lurker", "h": 2.25, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": true,  "ranged": true},
		"tusked_behemoth":  {"lbl": "TUSKED BEHEMOTH",  "hp": 96.0,  "spd": 3.8, "dmg": 21.0, "model": "tusked_behemoth", "h": 2.65, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"smoke_wraith":     {"lbl": "SMOKE WRAITH",     "hp": 68.0,  "spd": 4.9, "dmg": 15.0, "model": "smoke_wraith", "h": 2.15, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"gorgon":           {"lbl": "GORGON",           "hp": 540.0, "spd": 5.0, "dmg": 27.0, "model": "gorgon", "h": 2.95, "tint": Color(1.0, 1.0, 1.0), "boss": true,  "quad": false, "ranged": true},
		# Level 3 — Moonlit Timberline
		"blue_tail_ninja":  {"lbl": "BLUETAIL NINJA",   "hp": 74.0,  "spd": 6.4, "dmg": 18.0, "model": "blue_tail_ninja", "h": 2.05, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"dusksaw_assassin": {"lbl": "DUSKSAW ASSASSIN", "hp": 74.0,  "spd": 6.6, "dmg": 20.0, "model": "dusksaw_assassin", "h": 1.95, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"storm_ape":        {"lbl": "STORM APE",        "hp": 98.0,  "spd": 5.6, "dmg": 22.0, "model": "storm_ape", "h": 2.75, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"dark_ring_angel":  {"lbl": "DARK RING ANGEL",  "hp": 620.0, "spd": 5.6, "dmg": 30.0, "model": "dark_ring_angel", "h": 3.20, "tint": Color(1.0, 1.0, 1.0), "boss": true,  "quad": false, "ranged": true},
		# Level 4 — Sunken Blood Marsh
		"lantern_moth_fae": {"lbl": "LANTERN MOTH FAE", "hp": 84.0,  "spd": 6.0, "dmg": 20.0, "model": "lantern_moth_fae", "h": 2.15, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": true},
		"void_reaper":      {"lbl": "VOID REAPER",      "hp": 84.0,  "spd": 5.6, "dmg": 20.0, "model": "void_reaper", "h": 2.25, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"obsidian_brute":   {"lbl": "OBSIDIAN BRUTE",   "hp": 115.0, "spd": 4.2, "dmg": 24.0, "model": "obsidian_brute", "h": 2.65, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"void_sorceress":   {"lbl": "VOID SORCERESS",   "hp": 760.0, "spd": 4.8, "dmg": 32.0, "model": "void_sorceress", "h": 2.25, "tint": Color(1.0, 1.0, 1.0), "boss": true,  "quad": false, "ranged": true},
		# Level 5 — Rocky Boss Basin
		"blade_summoner":   {"lbl": "BLADE SUMMONER",   "hp": 105.0, "spd": 5.6, "dmg": 22.0, "model": "blade_summoner", "h": 2.05, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": true},
		"frost_yeti":       {"lbl": "FROST YETI",       "hp": 135.0, "spd": 4.6, "dmg": 26.0, "model": "frost_yeti", "h": 2.65, "tint": Color(1.0, 1.0, 1.0), "boss": false, "quad": false, "ranged": false},
		"apex_behemoth":    {"lbl": "ELDER DRAGON APEX BEHEMOTH", "hp": 840.0, "spd": 5.8, "dmg": 36.0, "model": "dragon", "h": 6.2, "tint": Color(1.0, 0.58, 0.30), "boss": true, "quad": true, "ranged": true},
	}

	var monster_kind: String = "jaw_stalker"
	var archetype: String = "flanker"
	var level_idx: int = 1
	var is_boss: bool = false
	var is_ambush: bool = false
	var is_city_raider: bool = false
	var home_pos: Vector3 = Vector3.ZERO
	var max_hp: float = 60.0
	var hp: float = 60.0
	var base_speed: float = 5.0
	var attack_damage: float = 15.0
	var is_dead: bool = false
	var boss_phase: int = 1
	var attack_phase: Phase = Phase.IDLE
	var current_target: Node3D = null
	var forced_target: Node3D = null
	var _previously_attacked_citizen: Node = null

	var player_ref: HollowPlayer = null
	var survival_ref: HollowSurvival = null
	var world_ref: HollowWorldBuilder = null

	# Real Addon Brains + Real Gait Controller + Active Area3D Attack Hitbox!
	var beehave_tree: BeehaveTree = null
	var limbo_hsm: LimboHSM = null
	var limbo_blackboard: Blackboard = null
	var gait: HollowGaitController = null
	var attack_hitbox: Area3D = null
	var _hitbox_shape: CollisionShape3D = null

	var _visual_mesh: Node3D
	var _body_pivot: Node3D
	var _eyes_node: Node3D = null
	var _skeleton: Skeleton3D = null
	var _head_bone_idx: int = -1
	var _collision: CollisionShape3D

	var _strafe_sign: float = 1.0
	var _strafe_switch_t: float = 2.2
	var _attack_cd: float = 0.75
	var _phase_timer: float = 0.0
	var _hit_flinch_t: float = 0.0
	var _hit_flinch_dir: Vector3 = Vector3.ZERO
	var _knockback: Vector3 = Vector3.ZERO
	var _active_tg_node: Node3D = null
	var _pattern_idx: int = 0
	var current_move: String = ""
	var _move_idx: int = 0
	var _boss_cycle: int = 0
	var _groan_t: float = 2.0
	var _flight_t: float = 0.0
	var is_flying: bool = false

	# Quadruped species gait profile per kind (see HollowGaitController.SPECIES_PROFILES):
	# barkhounds walk like hyenas (front-heavy lope), dire wolves bound like cheetahs at speed,
	# boars amble head-down, the Elder Dragon gallops and flies.
	const KIND_SPECIES := {
		"skullhorn_satyr": "heavy_goat",
		"abyssal_lurker": "abyssal",
		"apex_behemoth": "dragon",
	}
	const ZOMBIE_KINDS := []
	var _roam_t: float = 0.0
	var _prev_yaw: float = 0.0
	var _rng := RandomNumberGenerator.new()

	func configure(kind: String, arch: String, lvl: int, pos: Vector3, ambush: bool, p_ref: HollowPlayer, s_ref: HollowSurvival, w_ref: HollowWorldBuilder, raider: bool = false) -> void:
		monster_kind = kind
		var cfg: Dictionary = PRESETS.get(kind, PRESETS["jaw_stalker"])
		is_boss = bool(cfg.get("boss", false))
		archetype = "boss" if is_boss else arch
		level_idx = lvl
		is_ambush = ambush
		is_city_raider = raider
		position = pos
		home_pos = pos
		# Per-level difficulty scaling: deeper expeditions hit harder, tankier, faster.
		var lvl_scale_hp := 1.0 + float(maxi(0, lvl - 1)) * (0.12 if bool(cfg.get("boss", false)) else 0.18)
		var lvl_scale_dmg := 1.0 + float(maxi(0, lvl - 1)) * 0.10
		var lvl_scale_spd := 1.0 + float(maxi(0, lvl - 1)) * 0.04
		max_hp = float(cfg.get("hp", 60.0)) * lvl_scale_hp
		hp = max_hp
		base_speed = float(cfg.get("spd", 5.0)) * lvl_scale_spd
		attack_damage = float(cfg.get("dmg", 15.0)) * lvl_scale_dmg
		player_ref = p_ref
		survival_ref = s_ref
		world_ref = w_ref

	func _ready() -> void:
		_rng.randomize()
		_strafe_sign = -1.0 if _rng.randf() < 0.5 else 1.0
		add_to_group("hp_damageable")
		add_to_group("hp_tactical_monster")
		collision_layer = 4
		collision_mask = 1
		floor_max_angle = deg_to_rad(52.0)
		floor_snap_length = 0.55
		_build_visuals_and_hitbox()
		if is_boss:
			_attach_limbo_boss_hsm()
		else:
			_attach_beehave_mob_tree()

	func _exit_tree() -> void:
		CombatDirector.release_token(get_instance_id())

	func _build_visuals_and_hitbox() -> void:
		var cfg: Dictionary = PRESETS.get(monster_kind, PRESETS["jaw_stalker"])
		var h: float = float(cfg.get("h", 1.8))
		var tint: Color = cfg.get("tint", Color.WHITE)
		var mdl := String(cfg.get("model", "hyena"))
		var is_quad := bool(cfg.get("quad", false))

		_collision = CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 1.05 if is_boss else 0.46
		cap.height = maxf(1.5, h * 0.92)
		_collision.shape = cap
		_collision.position = Vector3(0.0, cap.height * 0.5, 0.0)
		add_child(_collision)

		# Real Active Area3D Melee Attack Hitbox sweeping forward during ACTIVE_STRIKE!
		attack_hitbox = Area3D.new()
		attack_hitbox.name = "AttackHitboxArea"
		attack_hitbox.collision_layer = 0
		attack_hitbox.collision_mask = 2 | 8
		attack_hitbox.monitoring = false
		attack_hitbox.monitorable = false
		_hitbox_shape = CollisionShape3D.new()
		var hbox := BoxShape3D.new()
		var reach := 4.4 if is_boss else 2.8
		hbox.size = Vector3(reach * 1.15, h * 1.1, reach)
		_hitbox_shape.shape = hbox
		_hitbox_shape.position = Vector3(0.0, h * 0.55, -reach * 0.52)
		attack_hitbox.add_child(_hitbox_shape)
		add_child(attack_hitbox)

		_visual_mesh = Node3D.new()
		_visual_mesh.name = "VisualMesh"
		add_child(_visual_mesh)

		_body_pivot = Node3D.new()
		_body_pivot.name = "ProceduralBodyPivot"
		_visual_mesh.add_child(_body_pivot)

		gait = HollowGaitController.new()
		gait.name = "HollowGaitController"
		add_child(gait)

		var mounted: Node3D = null
		var tex_path := ""
		match mdl:
			"hyena":
				tex_path = "res://assets/animals/hyena_albedo.png"
				mounted = HollowVisuals.mount_mesh_res(_body_pivot, "res://assets/animals/hyena_mesh.res", tex_path, h, -1, 180.0, Vector3.ZERO, tint)
			"boar":
				tex_path = "res://assets/animals/bushpig_albedo.png"
				mounted = HollowVisuals.mount_mesh_res(_body_pivot, "res://assets/animals/bushpig_mesh.res", tex_path, h, -1, 180.0, Vector3.ZERO, tint)
			"zombie":
				mounted = HollowVisuals.mount_scene(_body_pivot, "res://assets/zombie/zombie.glb", h, 1, 180.0, Vector3.ZERO)
				if mounted != null:
					HollowVisuals.tint_model(mounted, tint)
			"vampire":
				mounted = HollowVisuals.mount_scene(_body_pivot, "res://assets/hollow_pact/characters/vampire.glb", h, 1, 180.0, Vector3.ZERO)
				if mounted != null:
					HollowVisuals.tint_model(mounted, tint)
			"guard":
				mounted = HollowVisuals.mount_scene(_body_pivot, "res://assets/hollow_pact/characters/smuggler_guard.glb", h, 1, 180.0, Vector3.ZERO)
				if mounted != null:
					HollowVisuals.tint_model(mounted, tint)
			"dragon":
				tex_path = "res://assets/dragon/dragon2_0.jpg"
				mounted = HollowVisuals.mount_mesh_res(_body_pivot, "res://assets/dragon/dragon_mesh.res", tex_path, h, 1, 180.0, Vector3.ZERO, tint)
			"skullhorn_satyr", "abyssal_lurker", "void_reaper", "void_sorceress", "dusksaw_assassin", "blade_summoner", "jaw_stalker", "forest_colossus", "infernal_ravager", "tusked_behemoth", "smoke_wraith", "gorgon", "blue_tail_ninja", "storm_ape", "dark_ring_angel", "lantern_moth_fae", "obsidian_brute", "frost_yeti":
				# Wave 1 sculpted monsters: baked Meshy mesh + albedo, fitted by max extent.
				tex_path = "res://assets/hollow_pact/monsters/%s/%s_albedo.png" % [mdl, mdl]
				mounted = HollowVisuals.mount_mesh_res(_body_pivot, "res://assets/hollow_pact/monsters/%s/%s_mesh.res" % [mdl, mdl], tex_path, h, -1, 180.0, Vector3.ZERO, tint)
			_:
				mounted = HollowVisuals.mount_scene(_body_pivot, "res://assets/werewolf/werewolf.scn", h, 1, 180.0, Vector3.ZERO)
				if mounted != null:
					var fur := StandardMaterial3D.new()
					fur.albedo_color = tint
					fur.roughness = 0.86
					fur.rim_enabled = true
					fur.rim = 0.40
					for mn in mounted.find_children("*", "MeshInstance3D", true, false):
						(mn as MeshInstance3D).material_override = fur

		# Wire ZERO-SLIDE Gait Controller (Articulated 4-Legged Rig for Quadrupeds, AnimationTree/Bone-Stride for Bipeds!)
		# Wave 1 sculpts have no skeleton: they ride the SCULPT_MOTION hover/bob/lean/lunge controller.
		if SCULPT_KINDS.has(monster_kind):
			gait.setup_sculpt_motion(_body_pivot, monster_kind)
		elif is_quad:
			var quad_species := String(KIND_SPECIES.get(monster_kind, "hyena" if mdl == "hyena" else "boar" if mdl == "boar" else "dragon" if mdl == "dragon" else "wolf"))
			gait.setup_quadruped(_body_pivot, mounted, tex_path, tint, h, mdl == "dragon", quad_species)
		elif mounted != null:
			gait.setup_biped(mounted, _body_pivot)
			_skeleton = gait.skeleton
			if _skeleton != null:
				for bn in ["Head", "Neck", "mixamorig_Head", "mixamorig_Neck", "Spine2"]:
					var idx := _skeleton.find_bone(bn)
					if idx >= 0:
						_head_bone_idx = idx
						break

		# Glowing Eyes (Wave 1 sculpts already have their own painted eyes / glowing faces)
		if not SCULPT_KINDS.has(monster_kind):
			_eyes_node = Node3D.new()
			var eye_mat := StandardMaterial3D.new()
			eye_mat.albedo_color = Color(1.0, 0.24, 0.14)
			eye_mat.emission_enabled = true
			eye_mat.emission = Color(1.0, 0.20, 0.10)
			eye_mat.emission_energy_multiplier = 4.0
			var ey := h * 0.78
			var ez := -0.65 if is_boss else -0.40
			for ex in [-0.16, 0.16]:
				var emi := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.065 if is_boss else 0.04
				sm.height = sm.radius * 2.0
				emi.mesh = sm
				emi.position = Vector3(ex, ey, ez)
				emi.material_override = eye_mat
				_eyes_node.add_child(emi)
			_body_pivot.add_child(_eyes_node)

		if is_boss:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.6
			tm.outer_radius = 1.88
			ring.mesh = tm
			ring.position = Vector3(0.0, 0.08, 0.0)
			var rmat := StandardMaterial3D.new()
			var ring_col := Color(1.0, 0.26, 0.14)
			if SCULPT_KINDS.has(monster_kind):
				ring_col = HollowVFX.monster_palette(monster_kind).get("primary", ring_col)
			rmat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.65)
			rmat.emission_enabled = true
			rmat.emission = ring_col
			rmat.emission_energy_multiplier = 2.6
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ring.material_override = rmat
			_visual_mesh.add_child(ring)

		var lbl_col := Color(1.0, 0.36, 0.26) if is_boss else Color(1.0, 0.86, 0.48)
		Interactable.create_floating_label(_visual_mesh, String(cfg.get("lbl", "MONSTER")), Vector3(0.0, h + 0.55, 0.0), lbl_col, 0.0085 if is_boss else 0.0068, 28.0)

	# --- BEEHAVE BEHAVIOR TREE FOR REGULAR MOBS ---
	func _attach_beehave_mob_tree() -> void:
		beehave_tree = BeehaveTree.new()
		beehave_tree.name = "MobBeehaveTree"
		beehave_tree.actor_node_path = NodePath("..")
		var root_sel := SelectorComposite.new()
		root_sel.name = "CombatRootSelector"

		var atk_seq := SequenceComposite.new()
		atk_seq.name = "TokenAttackSequence"
		atk_seq.add_child(BTConditionHasTarget.new())
		atk_seq.add_child(BTConditionCanAttackWithToken.new())
		atk_seq.add_child(BTActionExecuteTelegraphedAttack.new())
		root_sel.add_child(atk_seq)

		var strafe_seq := SequenceComposite.new()
		strafe_seq.name = "TacticalStrafeSequence"
		strafe_seq.add_child(BTConditionHasTarget.new())
		strafe_seq.add_child(BTActionTacticalApproachStrafe.new())
		root_sel.add_child(strafe_seq)

		root_sel.add_child(BTActionPatrolHome.new())
		beehave_tree.add_child(root_sel)
		add_child(beehave_tree)

	# --- LIMBOAI HIERARCHICAL STATE MACHINE FOR BOSSES ---
	func _attach_limbo_boss_hsm() -> void:
		limbo_hsm = LimboHSM.new()
		limbo_hsm.name = "BossLimboHSM"
		limbo_blackboard = Blackboard.new()
		limbo_blackboard.set_var(&"phase", 1)

		var p1 := LimboState.new()
		p1.name = "BossPhase1"
		var p2 := LimboState.new()
		p2.name = "BossPhase2Enraged"
		var p3 := LimboState.new()
		p3.name = "BossPhase3Apex"

		limbo_hsm.add_child(p1)
		limbo_hsm.add_child(p2)
		limbo_hsm.add_child(p3)
		limbo_hsm.initial_state = p1
		limbo_hsm.add_transition(p1, p2, &"enter_phase_2")
		limbo_hsm.add_transition(p2, p3, &"enter_phase_3")
		add_child(limbo_hsm)
		limbo_hsm.initialize(self)
		limbo_hsm.set_active(true)

	## Dual-Targeting Scanner: Scans BOTH `"citizens"` AND `"player"`!
	## Hero Rescue Aggro Switch: stepping close between a monster and citizen pulls aggro onto player!
	func resolve_active_target() -> Node3D:
		if is_dead:
			current_target = null
			return null
		if forced_target != null and is_instance_valid(forced_target):
			current_target = forced_target
			return current_target

		var aggro := (30.0 if is_boss else 24.0) * (1.25 if HollowWorldState.is_night else 1.0)
		var best: Node3D = null
		var best_score := INF

		# 1. Check Player
		var p_dist := INF
		if player_ref != null and is_instance_valid(player_ref):
			p_dist = global_position.distance_to(player_ref.global_position)
			if p_dist <= aggro:
				best = player_ref
				best_score = p_dist

		# 2. Check City Residents ("citizens" group) — raiders & nearby roaming monsters stalk & attack villagers!
		if not is_boss and is_inside_tree():
			for c in get_tree().get_nodes_in_group("citizens"):
				if not (c is Node3D) or not is_instance_valid(c):
					continue
				if c.has_method("is_targetable_citizen") and not c.is_targetable_citizen():
					continue
				var cn := c as Node3D
				var cd := global_position.distance_to(cn.global_position)
				var max_c_range := 34.0 if is_city_raider else 18.0
				if cd <= max_c_range:
					# Hero Intervention: if player steps within 4.2m between monster & villager, player wins aggro!
					if player_ref != null and p_dist <= 4.2:
						forced_target = player_ref
						if _previously_attacked_citizen != null:
							citizen_aggro_switched.emit(self, _previously_attacked_citizen)
						current_target = player_ref
						return current_target
					var score := cd * (0.55 if is_city_raider else 0.90)
					if score < best_score:
						best_score = score
						best = cn

		current_target = best
		return current_target

	func try_acquire_attack_turn() -> bool:
		if attack_phase != Phase.IDLE:
			return true
		if _attack_cd > 0.0:
			return false
		var tgt := resolve_active_target()
		if tgt == null:
			return false
		var d := global_position.distance_to(tgt.global_position)
		var cfg: Dictionary = PRESETS.get(monster_kind, PRESETS["jaw_stalker"])
		var engage_r := 11.0 if bool(cfg.get("ranged", false)) else (9.5 if is_boss else 5.2)
		if d > engage_r:
			return false
		return CombatDirector.request_token(get_instance_id())

	func do_tactical_circle_strafe() -> void:
		var tgt := resolve_active_target()
		if tgt == null or attack_phase != Phase.IDLE:
			return
		var to_p := tgt.global_position - global_position
		to_p.y = 0.0
		var d := to_p.length()
		var dir := to_p.normalized() if d > 0.01 else Vector3.FORWARD
		var tangent := Vector3(-dir.z, 0.0, dir.x) * _strafe_sign

		# Never clip into player or citizen: maintain crisp combat spacing!
		var min_space := 2.4 if is_boss else 1.75
		var desired_dist := 2.8 if (tgt != player_ref or CombatDirector.has_token(get_instance_id())) else (4.8 if archetype == "flanker" else 4.0)
		var radial := clampf((d - desired_dist) * 0.72, -1.0, 1.0)
		if d < min_space:
			radial = -1.0
		var strafe_w := 0.25 if tgt != player_ref else (0.90 if archetype == "flanker" else 0.55)
		var move_v := (dir * radial + tangent * strafe_w)
		if move_v.length_squared() > 0.001:
			move_v = move_v.normalized()
		var night_m := 1.22 if HollowWorldState.is_night else 1.0
		var spd := base_speed * 0.90 * night_m
		velocity.x = lerpf(velocity.x, move_v.x * spd + _knockback.x, 0.22)
		velocity.z = lerpf(velocity.z, move_v.z * spd + _knockback.z, 0.22)
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 0.18)

	func do_patrol() -> void:
		if attack_phase != Phase.IDLE:
			return
		CombatDirector.release_token(get_instance_id())
		var orbit := home_pos + Vector3(cos(_roam_t * 0.55) * 4.2, 0.0, sin(_roam_t * 0.55) * 4.2)
		var to_o := orbit - global_position
		to_o.y = 0.0
		if to_o.length() > 0.8:
			var odir := to_o.normalized()
			velocity.x = lerpf(velocity.x, odir.x * (base_speed * 0.48), 0.14)
			velocity.z = lerpf(velocity.z, odir.z * (base_speed * 0.48), 0.14)
			rotation.y = lerp_angle(rotation.y, atan2(-odir.x, -odir.z), 0.12)
		else:
			velocity.x = lerpf(velocity.x, 0.0, 0.16)
			velocity.z = lerpf(velocity.z, 0.0, 0.16)

	## Per-kind named movesets. Each monster cycles distinct attacks with its own
	## telegraph shape/wind-up and strike behaviour (zombie bite-grab, bruiser
	## punch/kick/slam, quadruped pounce/charge, vampire shadow-slash/leap-kick).
	func _pick_telegraph_move(cfg: Dictionary) -> Dictionary:
		var quad := bool(cfg.get("quad", false))
		var moves: Array = []
		if KIND_MOVESETS.has(monster_kind):
			moves = KIND_MOVESETS[monster_kind]
		elif quad:
			moves = ["charge_gore", "headbutt_shake", "charge_gore"] if monster_kind == "forest_boar" else ["pounce_scratch", "leap_bite", "lunge_snap"]
		elif monster_kind in ZOMBIE_KINDS:
			moves = ["swipe", "bite_grab", "shove"]
		elif archetype == "bruiser":
			moves = ["punch_combo", "leg_kick", "slam"]
		else:
			moves = ["shadow_slash", "leaping_kick", "shadow_slash"]
		var mv := String(moves[_move_idx % moves.size()])
		_move_idx += 1
		var out := {"move": mv, "shape": "cone", "rad": 4.4, "angle": 54.0, "windup": 0.56, "vfx": "lunge"}
		match mv:
			"charge_gore": out.merge({"rad": 7.0, "angle": 34.0, "windup": 0.68})
			"headbutt_shake": out.merge({"rad": 4.0, "angle": 60.0, "windup": 0.50, "vfx": "tail_swipe"})
			"pounce_scratch": out.merge({"rad": 4.6, "windup": 0.52})
			"leap_bite": out.merge({"rad": 4.2, "angle": 48.0, "windup": 0.60})
			"lunge_snap": out.merge({"rad": 4.8, "angle": 44.0, "windup": 0.66})
			"swipe": out.merge({"rad": 4.2, "angle": 58.0})
			"bite_grab": out.merge({"rad": 3.4, "angle": 50.0, "windup": 0.62})
			"shove": out.merge({"shape": "circle", "rad": 3.4, "windup": 0.60, "vfx": "tail_swipe"})
			"punch_combo": out.merge({"rad": 4.4, "angle": 56.0, "windup": 0.50})
			"leg_kick": out.merge({"rad": 4.9, "angle": 40.0, "windup": 0.66, "vfx": "tail_swipe"})
			"slam": out.merge({"shape": "circle", "rad": 3.7, "windup": 0.80, "vfx": "tail_swipe"})
			"shadow_slash": out.merge({"rad": 5.2, "angle": 62.0, "windup": 0.44})
			"leaping_kick": out.merge({"rad": 4.6, "angle": 48.0, "windup": 0.62})
			# --- Wave 1 monster movesets (wave1_roster.md) ---
			"horn_rend": out.merge({"rad": 4.8, "angle": 54.0, "windup": 0.52})
			"hoof_stomp": out.merge({"shape": "circle", "rad": 3.6, "windup": 0.70, "vfx": "tail_swipe"})
			"tail_whirl": out.merge({"shape": "circle", "rad": 4.2, "windup": 0.72, "vfx": "tail_swipe"})
			"abyssal_spit": out.merge({"rad": 8.0, "angle": 30.0, "windup": 0.55, "vfx": "projectile"})
			"saw_crescent": out.merge({"rad": 5.2, "angle": 62.0, "windup": 0.44})
			"saw_leap": out.merge({"rad": 4.8, "angle": 46.0, "windup": 0.58})
			"blink_strike": out.merge({"rad": 5.4, "angle": 36.0, "windup": 0.50})
			"void_crescent": out.merge({"rad": 5.4, "angle": 60.0, "windup": 0.50})
			"soul_drain": out.merge({"rad": 3.6, "angle": 44.0, "windup": 0.66})
			"void_nova": out.merge({"shape": "circle", "rad": 3.6, "windup": 0.72, "vfx": "tail_swipe"})
			"dagger_volley": out.merge({"rad": 9.0, "angle": 28.0, "windup": 0.55, "vfx": "projectile"})
			"blade_ring": out.merge({"shape": "circle", "rad": 4.4, "windup": 0.78, "vfx": "tail_swipe"})
			"dash_slash": out.merge({"rad": 6.0, "angle": 40.0, "windup": 0.48})
		return out

	## Positional creature vocalisation at wind-up (zombie groans carry across the dark).
	func _play_move_vocal() -> void:
		match monster_kind:
			"apex_behemoth":
				HollowAudio.play_3d("dragon_roar", global_position, -1.5, 90.0)
			"infernal_ravager", "forest_colossus", "storm_ape", "tusked_behemoth", "obsidian_brute", "frost_yeti", "skullhorn_satyr":
				HollowAudio.play_3d("werewolf_roar", global_position, -2.5, 65.0)
			"gorgon":
				HollowAudio.play_3d("werewolf_roar", global_position, -3.0, 60.0, 1.22)
			"void_reaper", "void_sorceress", "smoke_wraith", "dark_ring_angel":
				HollowAudio.play_3d("vampire_shriek", global_position, -3.5, 60.0)
			"dusksaw_assassin", "lantern_moth_fae":
				HollowAudio.play_3d("vampire_shriek", global_position, -4.5, 55.0, 1.18)
			"blade_summoner", "blue_tail_ninja":
				HollowAudio.play_3d("sword_draw", global_position, -3.5, 55.0, 0.9)
			"jaw_stalker", "abyssal_lurker":
				HollowAudio.play_3d("beast_growl", global_position, -3.0, 55.0)
			_:
				HollowAudio.play_3d("beast_growl", global_position, -3.5, 50.0)

	# --- MANDATORY 4-STAGE ATTACK: WIND-UP + CRIMSON TELEGRAPH -> ACTIVE STRIKE (Area3D) -> RECOVERY ---
	func start_telegraphed_attack() -> void:
		var tgt := resolve_active_target()
		if tgt == null or is_dead:
			return
		attack_phase = Phase.WIND_UP
		if tgt != player_ref:
			_previously_attacked_citizen = tgt
		var to_p := tgt.global_position - global_position
		to_p.y = 0.0
		var d_tgt := to_p.length()
		var dir := to_p.normalized() if d_tgt > 0.01 else Vector3.FORWARD
		rotation.y = atan2(-dir.x, -dir.z)

		# Crimson Anticipation Flash (matching video_1.mp4!)
		HollowVFX.spawn_crimson_telegraph_flash(global_position)
		_play_move_vocal()
		current_move = ""

		var cfg: Dictionary = PRESETS.get(monster_kind, PRESETS["jaw_stalker"])
		var can_ranged := bool(cfg.get("ranged", false)) and d_tgt > 5.4 and tgt == player_ref
		var shape_kind := "cone"
		var rad := 4.4
		var angle_deg := 54.0
		var windup := 0.58
		var orig := global_position
		var vfx_kind := "lunge"

		if can_ranged:
			shape_kind = "cone"
			rad = 9.0
			angle_deg = 28.0
			windup = 0.55
			vfx_kind = "projectile"
			if monster_kind == "abyssal_lurker":
				current_move = "abyssal_spit"
			elif monster_kind == "blade_summoner":
				current_move = "dagger_volley"
			elif monster_kind == "void_sorceress":
				current_move = "orb_barrage"
			else:
				current_move = "shadow_projectile"
		elif is_boss:
			_pattern_idx = (_pattern_idx + 1) % 3
			_boss_cycle += 1
			if monster_kind == "void_sorceress":
				# Wave 1 Level-4 boss kit: orb barrage -> rune explosion -> soul nova.
				if _pattern_idx == 0:
					current_move = "orb_barrage"
					shape_kind = "cone"
					rad = 9.0 + float(boss_phase - 1) * 0.8
					angle_deg = 30.0 + float(boss_phase - 1) * 8.0
					windup = 0.62
					vfx_kind = "projectile"
				elif _pattern_idx == 1:
					current_move = "rune_explosion"
					shape_kind = "circle"
					rad = 6.4 + float(boss_phase - 1) * 0.6
					windup = 0.92 - float(boss_phase - 1) * 0.07
					orig = global_position.lerp(tgt.global_position, 0.35)
					orig.y = global_position.y
					vfx_kind = "purple_shockwave"
				else:
					current_move = "soul_nova"
					shape_kind = "purple_ring"
					rad = 6.0 + float(boss_phase - 1) * 0.7
					windup = 0.96 - float(boss_phase - 1) * 0.07
					vfx_kind = "purple_shockwave"
				HollowAudio.play_3d("vampire_shriek", global_position, -1.5, 70.0)
			elif _pattern_idx == 0:
				current_move = "slam"
				shape_kind = "circle"
				rad = 5.6 + float(boss_phase - 1) * 0.65
				windup = 0.88 - float(boss_phase - 1) * 0.07
				orig = global_position.lerp(tgt.global_position, 0.35)
				orig.y = global_position.y
				vfx_kind = "tail_swipe"
			elif _pattern_idx == 1:
				current_move = "shockwave"
				shape_kind = "purple_ring"
				rad = 6.8 + float(boss_phase - 1) * 0.70
				windup = 0.96 - float(boss_phase - 1) * 0.07
				vfx_kind = "purple_shockwave"
			else:
				# Level-5 Elder Dragon: every third breath cycle it takes FLIGHT first —
				# the player must Sky-Suspend (hold Space aloft, drains Energy) to reach it.
				if monster_kind == "apex_behemoth" and _boss_cycle % 3 == 0:
					current_move = "flight_breath"
				elif monster_kind == "apex_behemoth":
					current_move = "breath"
				else:
					current_move = "pounce_leap"
				shape_kind = "cone"
				rad = 8.4
				angle_deg = 52.0
				windup = 0.74
				vfx_kind = "breath_arc"
			if monster_kind == "apex_behemoth":
				HollowAudio.play_3d("werewolf_roar", global_position, -1.5, 50.0)
		elif archetype == "bruiser":
			shape_kind = "cone" if (_pattern_idx % 2 == 0) else "circle"
			rad = 4.4 if shape_kind == "cone" else 3.5
			angle_deg = 58.0
			windup = 0.72
			vfx_kind = "tail_swipe"
			_pattern_idx += 1
		else:
			shape_kind = "cone"
			rad = 4.4
			angle_deg = 52.0
			windup = 0.54
			vfx_kind = "lunge"

		# Non-boss monsters fight from their named moveset (own shape/wind-up/VFX per move).
		if not is_boss and not can_ranged:
			var mv := _pick_telegraph_move(cfg)
			current_move = String(mv["move"])
			shape_kind = String(mv["shape"])
			rad = float(mv["rad"])
			angle_deg = float(mv["angle"])
			windup = float(mv["windup"])
			vfx_kind = String(mv["vfx"])

		if HollowWorldState.is_night:
			windup = maxf(0.45, windup * 0.88)

		var dmg := attack_damage * (1.20 if HollowWorldState.is_night else 1.0) * (1.0 + float(boss_phase - 1) * 0.15)
		var cos_half := cos(deg_to_rad(angle_deg * 0.5))
		_phase_timer = windup

		_active_tg_node = HollowExpedition.spawn_ground_telegraph(
			get_parent() as Node3D,
			orig,
			dir,
			shape_kind,
			rad,
			angle_deg,
			windup,
			is_boss,
			func():
				if not is_instance_valid(self) or is_dead or attack_phase == Phase.STAGGERED:
					return
				_resolve_active_strike(orig, dir, shape_kind, rad, cos_half, dmg, vfx_kind, tgt)
		)

	func _resolve_active_strike(orig: Vector3, dir: Vector3, shape_kind: String, rad: float, cos_half: float, dmg: float, vfx_kind: String, intended_tgt: Node3D) -> void:
		attack_phase = Phase.ACTIVE_STRIKE
		if gait != null:
			if current_move != "":
				gait.trigger_move_anim(current_move)
			else:
				gait.trigger_attack_anim()

		var cfg: Dictionary = PRESETS.get(monster_kind, PRESETS["jaw_stalker"])
		var src_lbl := String(cfg.get("lbl", "Monster"))

		# Enable real Area3D melee hitbox during the active lunge!
		if attack_hitbox != null:
			attack_hitbox.monitoring = true

		# Fire stylized VFX or Ranged Projectile!
		match vfx_kind:
			"projectile":
				if get_parent() != null:
					var proj_col := Color(1.0, 0.22, 0.34)
					var fan_angles: Array = [0.0]
					if current_move == "orb_barrage":
						proj_col = Color(0.62, 0.38, 1.0)
						fan_angles = [-0.26, 0.0, 0.26]
					elif current_move == "dagger_volley":
						proj_col = Color(0.45, 0.95, 1.0)
						fan_angles = [-0.22, 0.0, 0.22]
					elif current_move == "abyssal_spit":
						proj_col = Color(0.40, 0.86, 0.84)
					for ang_off in fan_angles:
						var pdir := dir.rotated(Vector3.UP, float(ang_off))
						var proj := EnemyProjectile.new()
						proj.configure(global_position + Vector3(0.0, 1.35, 0.0) + pdir * 0.9, pdir, 15.0, dmg * (1.0 if float(ang_off) == 0.0 else 0.6), src_lbl, self, survival_ref, proj_col)
						get_parent().add_child(proj)
			"breath_arc":
				HollowVFX.spawn_elemental_breath_arc(global_position, dir, rad, level_idx != 5 and monster_kind != "infernal_ravager")
				HollowAudio.play_3d("dragon_fire", global_position, -2.0, 70.0)
			"purple_shockwave":
				HollowVFX.spawn_boss_purple_shockwave(orig, rad)
			"tail_swipe":
				HollowVFX.spawn_tail_swipe_trail(global_position, rotation.y, rad * 0.92)
				if is_boss and current_move == "slam":
					# Boss slam (hKr37 reference): cracked earth + erupting crystals at the impact origin.
					var slam_col := Color(0.45, 0.95, 1.0) if monster_kind == "apex_behemoth" else Color(0.85, 0.42, 1.0)
					HollowVFX.spawn_ground_slam_fx(orig, rad, slam_col)
			_:
				HollowVFX.spawn_gpu_burst(global_position + dir * 1.4 + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.42, 0.22, 0.9), 14, 5.5, -7.0, 0.24)

		# Wave 1 per-monster signature VFX (ribbon arcs, runes, void flames, blade fans, tethers...)
		if SCULPT_KINDS.has(monster_kind):
			_spawn_wave1_strike_vfx(orig, dir, rad, intended_tgt)

		# Move-specific strike locomotion: charges gore forwards, zombies lurch slowly,
		# pounces/leaping kicks leave the ground, the Elder Dragon takes flight to breathe.
		var lunge_mul := 2.2
		match current_move:
			"charge_gore":
				lunge_mul = 3.4
			"bite_grab", "headbutt_shake":
				lunge_mul = 1.3
			"shadow_slash":
				lunge_mul = 3.0
			"leap_bite", "pounce_scratch", "pounce_leap":
				velocity.y = 6.2
				lunge_mul = 2.6
			"leaping_kick":
				velocity.y = 5.0
				lunge_mul = 2.6
			"leg_kick":
				lunge_mul = 2.0
			"horn_rend":
				velocity.y = 5.2
				lunge_mul = 2.5
			"hoof_stomp", "tail_whirl", "void_nova", "blade_ring", "rune_explosion", "soul_nova", "orb_barrage", "dagger_volley":
				lunge_mul = 0.55
			"saw_leap":
				velocity.y = 5.6
				lunge_mul = 2.6
			"blink_strike":
				lunge_mul = 3.2
			"dash_slash":
				lunge_mul = 2.9
			"soul_drain":
				lunge_mul = 0.9
			"abyssal_spit":
				lunge_mul = 0.8
			"flight_breath":
				velocity.y = 8.8
				_flight_t = 2.6
				is_flying = true
				if gait != null:
					gait.set_flying(true)
				lunge_mul = 1.2
		velocity.x = dir.x * (base_speed * lunge_mul)
		velocity.z = dir.z * (base_speed * lunge_mul)
		if world_ref != null and bool(world_ref.get_water_info_at(global_position).get("in_water", false)):
			HollowVFX.spawn_river_splash(global_position, 1.35 if is_boss else 0.95)

		# Active Hit Detection (Area3D overlapping bodies + telegraph shape check for both Player & Citizens!)
		if vfx_kind != "projectile":
			var hit_player := false
			if attack_hitbox != null:
				for b in attack_hitbox.get_overlapping_bodies():
					if b == player_ref:
						hit_player = true
			if not hit_player and player_ref != null and is_instance_valid(player_ref):
				var flat := Vector3(player_ref.global_position.x - orig.x, 0.0, player_ref.global_position.z - orig.z)
				if shape_kind == "circle" or shape_kind == "purple_ring":
					hit_player = flat.length() <= rad
				else:
					hit_player = flat.length() <= rad and (flat.length() < 0.65 or flat.normalized().dot(dir) >= cos_half)

			if hit_player and player_ref != null and is_instance_valid(player_ref) and survival_ref != null:
				# Check Player Block / Timed PARRY counterplay (matching video_1.mp4!)
				if player_ref.has_method("resolve_incoming_strike"):
					var pres: Dictionary = player_ref.resolve_incoming_strike(dmg, src_lbl, self, dir, current_move)
					if bool(pres.get("parried", false)):
						# Timed PARRY staggers the monster & opens a huge counter window!
						apply_parry_stagger(player_ref)
						if attack_hitbox != null:
							attack_hitbox.monitoring = false
						return
					var eff_dmg := float(pres.get("damage", dmg))
					if eff_dmg > 0.0:
						survival_ref.apply_damage(eff_dmg, src_lbl)
						var kb := 4.5 if is_boss else 2.8
						if current_move in ["leg_kick", "leaping_kick"]:
							kb += 3.5 # kicks launch the player — recover with an air-suspend
						player_ref.velocity += dir * kb + Vector3(0.0, 1.6 if current_move == "bite_grab" else 0.0, 0.0)
						HollowAudio.play_3d("unarmed_hit", global_position, -2.0, 32.0, 0.8)
						if current_move == "soul_drain":
							hp = minf(max_hp, hp + eff_dmg * 0.30) # Void Reaper heals from the drain
				else:
					survival_ref.apply_damage(dmg, src_lbl)

			# Also damage targeted City Citizen if in strike zone!
			if intended_tgt != null and is_instance_valid(intended_tgt) and intended_tgt != player_ref and intended_tgt.has_method("apply_citizen_damage"):
				var cflat := Vector3(intended_tgt.global_position.x - orig.x, 0.0, intended_tgt.global_position.z - orig.z)
				if cflat.length() <= rad + 0.8:
					intended_tgt.apply_citizen_damage(dmg * 0.85, self)
					HollowVFX.spawn_hit_impact(intended_tgt.global_position, dmg * 0.85, false, Color(1.0, 0.30, 0.24))

		# Close active hitbox cleanly -> Recovery & Reposition!
		if attack_hitbox != null:
			attack_hitbox.monitoring = false
		attack_phase = Phase.RECOVERY
		_phase_timer = 0.65 if is_boss else 0.72
		_attack_cd = (1.25 if is_boss else 1.55) / (1.18 if HollowWorldState.is_night else 1.0)
		CombatDirector.release_token(get_instance_id())

	## Wave 1 per-monster strike VFX (hollow_pact/data/wave1_roster.md kits), built from the
	## ribbon/rune/void-flame/afterimage/tether/blade-fan/orb-trail primitives in hollow_vfx.gd.
	func _spawn_wave1_strike_vfx(orig: Vector3, dir: Vector3, rad: float, intended_tgt: Node3D) -> void:
		var pal: Dictionary = HollowVFX.monster_palette(monster_kind)
		var primary: Color = pal.get("primary", Color(0.55, 0.36, 0.96))
		var secondary: Color = pal.get("secondary", Color(0.91, 0.47, 0.98))
		var core: Color = pal.get("core", Color(0.96, 0.93, 1.0))
		var flat_dir := Vector3(dir.x, 0.0, dir.z)
		flat_dir = flat_dir.normalized() if flat_dir.length() > 0.001 else Vector3.FORWARD
		match monster_kind:
			"skullhorn_satyr":
				if current_move == "charge_gore":
					HollowVFX.spawn_ember_dust(global_position + flat_dir * 1.1, flat_dir, primary)
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad * 0.92, 46.0, primary, 0.55, 0.30, 0.85)
				elif current_move == "hoof_stomp":
					HollowVFX.spawn_ground_slam_fx(orig, minf(rad, 3.3), primary)
					HollowVFX.spawn_ember_dust(global_position, flat_dir, primary)
				else:
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 84.0, primary, 0.5, 0.30, 0.95)
					HollowVFX.spawn_ember_dust(global_position, flat_dir, primary)
			"abyssal_lurker":
				if current_move == "abyssal_spit":
					HollowVFX.spawn_orb_trail(global_position + Vector3(0.0, 1.3, 0.0) + flat_dir, flat_dir, secondary, 16.0, 0.7)
				HollowVFX.spawn_aqua_burst(global_position, rad * 0.85, secondary)
				if current_move == "tail_whirl":
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 240.0, secondary, 0.6, 0.36, 0.75, 1.6)
				elif current_move == "lunge_snap":
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 62.0, secondary, 0.55, 0.28, 0.85)
			"dusksaw_assassin":
				if current_move == "saw_crescent":
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 150.0, primary, 0.95, 0.34, 1.0, 1.25)
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad * 0.94, 120.0, core, 0.45, 0.28, 1.0, 1.15)
				elif current_move == "saw_leap":
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 130.0, primary, 0.85, 0.32, 0.9, -1.0)
					HollowVFX.spawn_afterimage(global_position, rotation.y, secondary, 0.35)
				else:
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 80.0, primary, 0.6, 0.26, 1.0, 0.8)
					HollowVFX.spawn_afterimage(global_position - flat_dir * 1.5, rotation.y, secondary, 0.36)
			"void_reaper":
				HollowVFX.spawn_void_flames(global_position, primary, 2.0, 0.75)
				if current_move == "soul_drain":
					if intended_tgt != null and is_instance_valid(intended_tgt):
						HollowVFX.spawn_soul_tether(global_position, intended_tgt.global_position, primary, 0.55)
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 70.0, secondary, 0.5, 0.4, 1.0)
				elif current_move == "void_nova":
					HollowVFX.spawn_boss_purple_shockwave(orig, rad)
				else:
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 125.0, primary, 0.8, 0.32, 1.0, 1.1)
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad * 0.95, 100.0, secondary, 0.45, 0.28, 1.0, -1.0)
			"blade_summoner":
				if current_move == "dagger_volley":
					HollowVFX.spawn_blade_fan(global_position, rotation.y, 6, primary)
				elif current_move == "blade_ring":
					HollowVFX.spawn_ground_rune(global_position, rad, primary, 0.95, "blade")
					HollowVFX.spawn_blade_fan(global_position, rotation.y, 6, core, rad)
					HollowVFX.spawn_blade_fan(global_position, rotation.y + PI, 6, primary, rad)
				else:
					HollowVFX.spawn_ribbon_arc(global_position, rotation.y, rad, 100.0, primary, 0.75, 0.30, 1.0)
					HollowVFX.spawn_afterimage(global_position - flat_dir * 1.6, rotation.y, primary, 0.3)
			"void_sorceress":
				if current_move == "orb_barrage":
					HollowVFX.spawn_ground_rune(global_position, 2.8, primary, 0.9, "arcane")
					HollowVFX.spawn_orb_trail(global_position + Vector3(0.0, 1.5, 0.0) + flat_dir * 1.0, flat_dir.rotated(Vector3.UP, -0.26), secondary, 16.0, 0.7)
					HollowVFX.spawn_orb_trail(global_position + Vector3(0.0, 1.5, 0.0) + flat_dir * 1.0, flat_dir.rotated(Vector3.UP, 0.26), secondary, 16.0, 0.7)
				elif current_move == "rune_explosion":
					HollowVFX.spawn_ground_rune(orig, rad, secondary, 1.0, "arcane")
					HollowVFX.spawn_boss_purple_shockwave(orig, rad)
					HollowVFX.spawn_screen_flash(Color(0.55, 0.30, 1.0), 0.22, 0.35)
				else:
					HollowVFX.spawn_void_flames(global_position, primary, 2.6, 0.9)
					HollowVFX.spawn_boss_purple_shockwave(orig, rad)
					if intended_tgt != null and is_instance_valid(intended_tgt) and intended_tgt == player_ref:
						HollowVFX.spawn_soul_tether(global_position, intended_tgt.global_position, secondary, 0.6)
			_:
				_spawn_styled_roster_vfx(orig, dir, rad, intended_tgt, primary, secondary, core)

	## Wave 2 generic roster VFX: textured painterly slash/rune/starburst sprites styled per
	## monster via ROSTER_VFX (texture key + tint + fx mode), driven by the current move.
	func _spawn_styled_roster_vfx(orig: Vector3, dir: Vector3, rad: float, intended_tgt: Node3D, primary: Color, secondary: Color, core: Color) -> void:
		var style: Dictionary = ROSTER_VFX.get(monster_kind, {})
		var tint: Color = style.get("tint", Color(1.0, 1.0, 1.0))
		var fx: String = String(style.get("fx", "slash"))
		var slash_key: String = String(style.get("slash", "crimson"))
		var rune_key: String = String(style.get("rune", "crimson"))
		var flat_dir := Vector3(dir.x, 0.0, dir.z)
		flat_dir = flat_dir.normalized() if flat_dir.length() > 0.001 else Vector3.FORWARD
		if fx == "orb" or current_move == "shadow_projectile":
			HollowVFX.spawn_orb_trail(global_position + Vector3(0.0, 1.4, 0.0) + flat_dir, flat_dir, primary.lerp(Color(1.0, 0.92, 0.65), 0.5), 15.0, 0.7)
			HollowVFX.spawn_textured_rune(global_position, 2.2, "arcane", 0.8, tint)
			return
		if (fx == "slam" and current_move in ["slam", "hoof_stomp", "void_nova"]) or (fx == "boss" and current_move in ["slam", "shockwave"]):
			HollowVFX.spawn_textured_rune(orig, rad * 0.85, rune_key, 0.75, Color(tint.r * 0.9, tint.g * 0.86, tint.b * 0.82, 1.0))
			HollowVFX.spawn_ground_slam_fx(orig, minf(rad, 3.3), primary)
			if is_boss:
				HollowVFX.spawn_screen_flash(primary, 0.10, 0.22)
			return
		HollowVFX.spawn_textured_slash(global_position, rotation.y, slash_key, rad * 1.4, -52.0, 0.32, Color(tint.r * 0.85, tint.g * 0.85, tint.b * 0.85, 1.0), 1.15)
		if current_move in ["charge_gore", "dash_slash", "blink_strike", "saw_leap", "leaping_kick", "leap_bite"]:
			HollowVFX.spawn_afterimage(global_position - flat_dir * 1.5, rotation.y, primary, 0.32)
		if is_boss:
			HollowVFX.spawn_textured_rune(orig, maxf(2.4, rad * 0.6), rune_key, 0.8, Color(tint.r * 0.85, tint.g * 0.85, tint.b * 0.85, 1.0))

	## Called when Player lands a Timed Parry (`RMB` / `F`)!
	func apply_parry_stagger(parrier: Node3D) -> void:
		if _active_tg_node != null and is_instance_valid(_active_tg_node):
			_active_tg_node.queue_free()
			_active_tg_node = null
		CombatDirector.release_token(get_instance_id())
		attack_phase = Phase.STAGGERED
		is_flying = false # a parry knocks the dragon out of the sky
		if gait != null:
			gait.set_flying(false)
		_phase_timer = 1.45 if not is_boss else 1.05
		if gait != null:
			gait.trigger_hit_anim()
		if parrier != null:
			var push := global_position - parrier.global_position
			push.y = 0.0
			if push.length_squared() > 0.01:
				_knockback = push.normalized() * (5.5 if is_boss else 9.0)

	func _physics_process(delta: float) -> void:
		if is_dead:
			return
		_roam_t += delta
		if _eyes_node != null:
			_eyes_node.visible = is_boss or HollowWorldState.is_night or attack_phase == Phase.WIND_UP
		if _attack_cd > 0.0:
			_attack_cd = maxf(0.0, _attack_cd - delta)
		_strafe_switch_t -= delta
		if _strafe_switch_t <= 0.0:
			_strafe_switch_t = _rng.randf_range(1.6, 3.2)
			_strafe_sign = -_strafe_sign
		if _hit_flinch_t > 0.0:
			_hit_flinch_t = maxf(0.0, _hit_flinch_t - delta)
		if _knockback.length_squared() > 0.01:
			_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 8.5, 0.0, 1.0))

		# Ambient creature audio carried by distance: zombies groan as they shamble
		# (louder the closer they get), quadrupeds growl-bark around the player.
		_groan_t -= delta
		if _groan_t <= 0.0 and player_ref != null and is_instance_valid(player_ref):
			var pd := global_position.distance_to(player_ref.global_position)
			if monster_kind in ZOMBIE_KINDS and pd <= 42.0:
				_groan_t = _rng.randf_range(2.4, 5.2)
				HollowAudio.play_3d("zombie_groan", global_position, clampf(-5.0 - pd * 0.35, -26.0, -4.0), 48.0, _rng.randf_range(0.88, 1.08))
			elif bool(PRESETS.get(monster_kind, {}).get("quad", false)) and monster_kind != "apex_behemoth" and pd <= 20.0 and attack_phase == Phase.IDLE:
				_groan_t = _rng.randf_range(5.0, 9.0)
				HollowAudio.play_3d("beast_growl", global_position, clampf(-6.0 - pd * 0.3, -22.0, -5.0), 40.0, _rng.randf_range(0.9, 1.1))
			else:
				_groan_t = 0.7

		if is_flying:
			# Elder Dragon airborne: wings hold it up (near-zero gravity, gentle hover
			# settle). The player must Sky-Suspend to reach it — ground swings whiff.
			_flight_t -= delta
			velocity.y = lerpf(velocity.y, -0.35, clampf(delta * 2.2, 0.0, 1.0))
			if _flight_t <= 0.0:
				is_flying = false
				if gait != null:
					gait.set_flying(false)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta

		# Boss LimboAI HSM Phase Transitions (60% -> Phase 2, 30% -> Phase 3)!
		if is_boss and limbo_hsm != null:
			var hp_ratio := hp / maxf(1.0, max_hp)
			if boss_phase == 1 and hp_ratio <= 0.60:
				boss_phase = 2
				limbo_blackboard.set_var(&"phase", 2)
				limbo_hsm.dispatch(&"enter_phase_2")
				HollowVFX.spawn_boss_purple_shockwave(global_position, 5.5)
				HollowVFX.spawn_petal_burst(global_position + Vector3(0.0, 1.6, 0.0), Color(1.0, 0.42, 0.55, 0.95), 30)
				HollowAudio.play_3d("werewolf_roar", global_position, -1.0, 80.0)
				if monster_kind == "void_sorceress":
					HollowVFX.spawn_void_flames(global_position, Color(0.55, 0.36, 0.96), 3.0, 1.1)
					HollowVFX.spawn_screen_flash(Color(0.55, 0.30, 1.0), 0.28, 0.35)
			elif boss_phase == 2 and hp_ratio <= 0.30:
				boss_phase = 3
				limbo_blackboard.set_var(&"phase", 3)
				limbo_hsm.dispatch(&"enter_phase_3")
				HollowVFX.spawn_boss_purple_shockwave(global_position, 7.0)
				HollowVFX.spawn_petal_burst(global_position + Vector3(0.0, 1.6, 0.0), Color(1.0, 0.30, 0.38, 0.95), 38)
				HollowAudio.play_3d("dragon_roar" if monster_kind == "apex_behemoth" else "werewolf_roar", global_position, -1.0, 90.0)
				if monster_kind == "void_sorceress":
					HollowVFX.spawn_void_flames(global_position, Color(0.55, 0.36, 0.96), 3.4, 1.2)
					HollowVFX.spawn_screen_flash(Color(0.55, 0.30, 1.0), 0.34, 0.4)
				if gait != null:
					gait.trigger_hit_anim()

		if attack_phase == Phase.RECOVERY or attack_phase == Phase.STAGGERED:
			_phase_timer -= delta
			if is_flying:
				# Hover-brake while airborne: wings hold position instead of backstepping.
				velocity.x = lerpf(velocity.x, _knockback.x, clampf(delta * 3.0, 0.0, 1.0))
				velocity.z = lerpf(velocity.z, _knockback.z, clampf(delta * 3.0, 0.0, 1.0))
			# Backstep gently during Recovery so monster repositions cleanly!
			elif attack_phase == Phase.RECOVERY and current_target != null and is_instance_valid(current_target):
				var away := global_position - current_target.global_position
				away.y = 0.0
				if away.length_squared() > 0.01:
					var adir := away.normalized()
					velocity.x = lerpf(velocity.x, adir.x * (base_speed * 0.45) + _knockback.x, clampf(delta * 6.0, 0.0, 1.0))
					velocity.z = lerpf(velocity.z, adir.z * (base_speed * 0.45) + _knockback.z, clampf(delta * 6.0, 0.0, 1.0))
			else:
				velocity.x = lerpf(velocity.x, _knockback.x, clampf(delta * 8.0, 0.0, 1.0))
				velocity.z = lerpf(velocity.z, _knockback.z, clampf(delta * 8.0, 0.0, 1.0))
			if _phase_timer <= 0.0:
				attack_phase = Phase.IDLE
		elif attack_phase == Phase.WIND_UP:
			velocity.x = _knockback.x * 0.35
			velocity.z = _knockback.z * 0.35
		elif is_boss:
			var tgt := resolve_active_target()
			if tgt != null:
				var d := global_position.distance_to(tgt.global_position)
				if d <= 9.5 and _attack_cd <= 0.0:
					start_telegraphed_attack()
				else:
					do_tactical_circle_strafe()
			else:
				do_patrol()

		move_and_slide()

		# Drive Real Zero-Slide 2-Legged / 4-Legged Gait + Foot/Look-At IK!
		var hspeed := Vector2(velocity.x, velocity.z).length()
		var turn_rate := angle_difference(_prev_yaw, rotation.y) / maxf(0.001, delta)
		_prev_yaw = rotation.y
		if gait != null:
			gait.set_combat_flags(attack_phase == Phase.WIND_UP, false)
			gait.update_gait(delta, hspeed, turn_rate)
		_update_ik_and_flinch(delta)

	func _update_ik_and_flinch(delta: float) -> void:
		if _body_pivot == null:
			return
		# Foot-Plant Slope Alignment via downward raycast
		var slope_pitch := 0.0
		var slope_roll := 0.0
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.8, 0.0), global_position + Vector3(0.0, -1.6, 0.0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var n: Vector3 = hit["normal"]
				var local_n := global_transform.basis.inverse() * n
				slope_pitch = clampf(asin(clampf(local_n.z, -0.45, 0.45)), -0.35, 0.35)
				slope_roll = clampf(-asin(clampf(local_n.x, -0.45, 0.45)), -0.35, 0.35)

		var phase_pitch := -0.24 if attack_phase == Phase.WIND_UP else (0.18 if attack_phase == Phase.ACTIVE_STRIKE else (0.14 if attack_phase == Phase.STAGGERED else 0.0))
		var sculpt_lean := 0.0
		if gait != null and gait.mode == HollowGaitController.RigMode.SCULPT_MOTION:
			sculpt_lean = gait.get_sculpt_lean()
		var flinch_pitch := 0.0
		var flinch_roll := 0.0
		if _hit_flinch_t > 0.0:
			var lf := global_transform.basis.inverse() * _hit_flinch_dir
			flinch_pitch = lf.z * 0.32 * (_hit_flinch_t / 0.22)
			flinch_roll = -lf.x * 0.28 * (_hit_flinch_t / 0.22)

		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, slope_pitch + phase_pitch + flinch_pitch + sculpt_lean, clampf(delta * 12.0, 0.0, 1.0))
		if gait == null or gait.mode != HollowGaitController.RigMode.ARTICULATED_QUADRUPED:
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, slope_roll + flinch_roll, clampf(delta * 12.0, 0.0, 1.0))

		# Look-At IK tracking current target while circling!
		if _skeleton != null and _head_bone_idx >= 0 and current_target != null and is_instance_valid(current_target):
			var to_p := current_target.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.25:
				var desired_yaw := atan2(-to_p.x, -to_p.z)
				var head_err := clampf(angle_difference(rotation.y, desired_yaw), -0.65, 0.65)
				var q_head := Quaternion.from_euler(Vector3(0.0, head_err, 0.0))
				_skeleton.set_bone_pose_rotation(_head_bone_idx, _skeleton.get_bone_pose_rotation(_head_bone_idx).slerp(q_head, clampf(delta * 8.0, 0.0, 1.0)))

	# --- HIT REACTIONS, HERO RESCUE AGGRO SWITCH & ACTIVE PHYSICS RAGDOLL ---
	func apply_damage(amount: float, attacker: Node = null, heavy_stagger: bool = false) -> void:
		if is_dead:
			return
		# Riposte credit only if she was ALREADY staggered (parry) before this blow —
		# the killing heavy hit setting STAGGERED below must not forge its own bonus.
		var _was_staggered := attack_phase == Phase.STAGGERED
		var _was_flinching := _hit_flinch_t > 0.0
		# Hero Rescue Aggro Switch: striking a monster attacking a villager immediately pulls aggro to the player!
		if attacker is HollowPlayer:
			var was_on_citizen := (current_target != null and current_target != attacker) or (_previously_attacked_citizen != null)
			forced_target = attacker as Node3D
			current_target = forced_target
			if was_on_citizen and _previously_attacked_citizen != null:
				citizen_aggro_switched.emit(self, _previously_attacked_citizen)

		hp = maxf(0.0, hp - amount)
		var push_dir := Vector3(0.0, 0.0, -1.0)
		if attacker is Node3D:
			var diff := global_position - (attacker as Node3D).global_position
			diff.y = 0.0
			if diff.length_squared() > 0.01:
				push_dir = diff.normalized()

		_hit_flinch_t = 0.22
		_hit_flinch_dir = push_dir
		if gait != null:
			gait.trigger_hit_anim()
		if is_boss and not _was_flinching:
			# Bosses shed drifting petals/embers when struck (7OUZ reference language).
			HollowVFX.spawn_petal_burst(global_position + Vector3(0.0, 1.3, 0.0), Color(1.0, 0.45, 0.55, 0.9), 12)
		var is_crit := amount >= 85.0
		if heavy_stagger or is_crit:
			if attack_phase == Phase.WIND_UP:
				if _active_tg_node != null and is_instance_valid(_active_tg_node):
					_active_tg_node.queue_free()
					_active_tg_node = null
				CombatDirector.release_token(get_instance_id())
			attack_phase = Phase.STAGGERED
			_phase_timer = 0.42 if is_boss else 0.85
			_knockback = push_dir * (4.5 if is_boss else 9.5)
		else:
			_knockback = push_dir * (1.8 if is_boss else 4.6)

		HollowVFX.spawn_hit_impact(global_position, amount, is_crit or heavy_stagger, Color(0.55, 0.96, 1.0) if is_crit else Color(1.0, 0.88, 0.42))
		HollowVFX.spawn_gpu_burst(global_position + Vector3(0.0, 1.1, 0.0), Color(0.65, 0.95, 1.0, 0.95) if is_crit else Color(1.0, 0.82, 0.35, 0.95), 14, 6.2, -9.0, 0.20)

		if hp <= 0.0:
			# Energy economy: how the player kills decides how much Energy comes back.
			if attacker is HollowPlayer:
				(attacker as HollowPlayer).on_monster_killed(self, heavy_stagger or is_crit, _was_staggered)
			_die_with_active_ragdoll(push_dir, amount)

	func _die_with_active_ragdoll(launch_dir: Vector3, final_dmg: float) -> void:
		is_dead = true
		CombatDirector.release_token(get_instance_id())
		if _active_tg_node != null and is_instance_valid(_active_tg_node):
			_active_tg_node.queue_free()
			_active_tg_node = null
		if attack_hitbox != null:
			attack_hitbox.monitoring = false
		if _collision != null:
			_collision.disabled = true
		if beehave_tree != null:
			beehave_tree.enabled = false
		if limbo_hsm != null:
			limbo_hsm.set_active(false)

		var parent := get_parent()
		if parent != null and _visual_mesh != null:
			var rag := RigidBody3D.new()
			rag.name = name + "_ActiveRagdoll"
			rag.collision_layer = 0
			rag.collision_mask = 1
			rag.mass = 3.5 if is_boss else 1.2
			rag.global_transform = global_transform
			var rcs := CollisionShape3D.new()
			var rcap := CapsuleShape3D.new()
			rcap.radius = 0.65 if is_boss else 0.36
			rcap.height = 1.8 if is_boss else 1.15
			rcs.shape = rcap
			rcs.position = Vector3(0.0, rcap.height * 0.5, 0.0)
			rag.add_child(rcs)
			parent.add_child(rag)

			remove_child(_visual_mesh)
			rag.add_child(_visual_mesh)
			_visual_mesh.position = Vector3.ZERO

			var imp := clampf(final_dmg / 35.0, 1.0, 2.2) * (1.2 if is_boss else 1.0)
			rag.apply_central_impulse(launch_dir * (6.5 * imp) + Vector3(0.0, 4.2 * imp, 0.0))
			rag.apply_torque_impulse(Vector3(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-4.0, 4.0), _rng.randf_range(-6.0, 6.0)))

			var wref := world_ref
			var tw := rag.create_tween()
			tw.tween_interval(0.55)
			tw.tween_callback(func():
				if is_instance_valid(rag) and wref != null:
					if bool(wref.get_water_info_at(rag.global_position).get("in_water", false)):
						HollowVFX.spawn_river_splash(rag.global_position, 1.45)
						HollowAudio.play("water_splash", -3.5, 0.92)
			)
			tw.tween_interval(2.05)
			tw.tween_callback(func():
				if is_instance_valid(rag):
					rag.queue_free()
			)
		defeated.emit(self)
