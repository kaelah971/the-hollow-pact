class_name HollowExpedition
extends Node3D
## Cohesive Level 1 Expedition & Action-RPG Combat Encounter Controller for The Hollow Pact:
## - City Captain NPC in the Revived City Square (`VisualMesh` decoupled)
## - Live Level 1 Quest Loop: Slay Monsters (0/12), Save Supply Wagon, Defeat Alpha Pack Beast
## - Glowing Ground Attack Telegraphs (Yellow Cone lunges & Orange Circle slams) with Perfect Dodge registry
## - Glowing Vertical Loot Beams (Gold Coins & Green Heal Potions, 2x rewards at Night!)
## - Stranded Supply Wagon Ambush Event (2 Ambush Beasts -> [E] Escort/Ride back across Stone Arch Bridge!)
## - Alpha Pack Beast Boss with Top-Center Boss Health Bar & subtle OTS pullback signal
## - Enforces `performance_profile.json` max_simultaneous_enemies cap & safe respawns (zero soft-locks!)

signal quest_updated(state: Dictionary)
signal boss_bar_updated(visible: bool, boss_name: String, hp: float, max_hp: float)
signal loot_collected(kind: String, amount: int, message: String)
signal level_1_completed()
signal citizen_rescue_alert(citizen: Node3D, banner_text: String)
signal citizen_rescue_completed(citizen: Node3D, reward_msg: String)
signal biome_boss_spawned(lvl: int, boss_name: String)
signal level_unlocked(lvl: int)
signal level_completed(lvl: int)

const KILL_QUOTA := 12

# Shared static registry of active glowing ground attack telegraphs for Perfect Dodge & Boss OTS pullback!
static var active_telegraphs: Array = []

static func clear_telegraphs() -> void:
	active_telegraphs.clear()

static func is_point_in_active_telegraph(pt: Vector3) -> bool:
	var now_s := float(Time.get_ticks_msec()) * 0.001
	var kept: Array = []
	var hit := false
	for tg in active_telegraphs:
		if float(tg.get("expires_at", 0.0)) < now_s:
			continue
		kept.append(tg)
		var orig: Vector3 = tg["origin"]
		var flat := Vector3(pt.x - orig.x, 0.0, pt.z - orig.z)
		var dist := flat.length()
		var rad := float(tg.get("radius", 3.0))
		if String(tg.get("kind", "circle")) == "circle" or String(tg.get("kind", "circle")) == "purple_ring":
			if dist <= rad + 0.75:
				hit = true
		else:
			if dist <= rad + 0.75:
				var d: Vector3 = tg["dir"]
				var cos_half := float(tg.get("cos_half", 0.7))
				if dist < 0.45 or flat.normalized().dot(d) >= (cos_half - 0.12):
					hit = true
	active_telegraphs = kept
	return hit

static func has_nearby_boss_telegraph(pt: Vector3, max_dist: float = 16.0) -> bool:
	var now_s := float(Time.get_ticks_msec()) * 0.001
	for tg in active_telegraphs:
		if float(tg.get("expires_at", 0.0)) < now_s:
			continue
		if bool(tg.get("is_boss", false)):
			var orig: Vector3 = tg["origin"]
			if Vector2(pt.x - orig.x, pt.z - orig.z).length() <= max_dist:
				return true
	return false

static func spawn_ground_telegraph(
	parent: Node3D,
	origin: Vector3,
	forward_dir: Vector3,
	shape_kind: String,
	radius_or_len: float,
	cone_angle_deg: float,
	duration: float,
	is_boss: bool,
	on_resolve: Callable
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var fdir := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if fdir.length_squared() < 0.0001:
		fdir = Vector3(0.0, 0.0, -1.0)
	else:
		fdir = fdir.normalized()

	var root := Node3D.new()
	root.name = "GroundTelegraph_" + shape_kind
	root.position = Vector3(origin.x, origin.y + 0.09, origin.z)
	parent.add_child(root)

	var base_col := Color(0.84, 0.24, 1.0) if shape_kind == "purple_ring" else (Color(0.98, 0.48, 0.08) if shape_kind == "circle" else Color(1.0, 0.90, 0.26))
	# Reference telegraph language (KU42/yltz/hKr captures): a faint translucent wash
	# under a BRIGHT thin outline — never a saturated filled disc. The scaling filler
	# disc is the timer: it fills toward the outline as the strike lands.
	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.12)
	border_mat.emission_enabled = true
	border_mat.emission = base_col
	border_mat.emission_energy_multiplier = 1.5
	border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.25)
	fill_mat.emission_enabled = true
	fill_mat.emission = base_col * 1.18
	fill_mat.emission_energy_multiplier = 1.9
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var filler: Node3D = null
	if shape_kind == "circle" or shape_kind == "purple_ring":
		# No filled decal: references (hKr/7OUZ) telegraph with a bright THIN RING over a
		# faint wash only — the fal shockwave decal blew out to a solid magenta disc.
		var outer := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius_or_len
		cm.bottom_radius = radius_or_len
		cm.height = 0.04
		cm.radial_segments = 28
		outer.mesh = cm
		outer.material_override = border_mat
		root.add_child(outer)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = maxf(0.1, radius_or_len - 0.18)
		tm.outer_radius = radius_or_len + 0.04
		ring.mesh = tm
		ring.position = Vector3(0.0, 0.03, 0.0)
		ring.material_override = fill_mat
		root.add_child(ring)

		var inner := MeshInstance3D.new()
		var im := CylinderMesh.new()
		im.top_radius = radius_or_len
		im.bottom_radius = radius_or_len
		im.height = 0.06
		im.radial_segments = 28
		inner.mesh = im
		inner.scale = Vector3(0.08, 1.0, 0.08)
		inner.material_override = fill_mat
		root.add_child(inner)
		filler = inner
	else:
		root.rotation.y = atan2(-fdir.x, -fdir.z)
		var outer_cone: MeshInstance3D = _make_cone_sector_mesh(radius_or_len, cone_angle_deg, border_mat)
		root.add_child(outer_cone)
		var inner_cone: MeshInstance3D = _make_cone_sector_mesh(radius_or_len, cone_angle_deg, fill_mat)
		inner_cone.position.y = 0.02
		inner_cone.scale = Vector3(0.08, 1.0, 0.08)
		root.add_child(inner_cone)
		filler = inner_cone
		# Bright thin edge rails along both cone borders (the reference outline look).
		var half_rad := deg_to_rad(cone_angle_deg * 0.5)
		for side_sign in [-1.0, 1.0]:
			var edge := MeshInstance3D.new()
			var eb := BoxMesh.new()
			eb.size = Vector3(0.1, 0.05, radius_or_len)
			edge.mesh = eb
			edge.material_override = fill_mat
			edge.position = Vector3(sin(half_rad) * side_sign * radius_or_len * 0.5, 0.03, -cos(half_rad) * radius_or_len * 0.5)
			edge.rotation.y = -side_sign * half_rad
			edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(edge)

	var now_s := float(Time.get_ticks_msec()) * 0.001
	var tg_entry := {
		"origin": origin,
		"dir": fdir,
		"kind": shape_kind,
		"radius": radius_or_len,
		"cos_half": cos(deg_to_rad(cone_angle_deg * 0.5)),
		"is_boss": is_boss,
		"expires_at": now_s + duration,
	}
	active_telegraphs.append(tg_entry)

	var tw := root.create_tween()
	if filler != null:
		tw.tween_property(filler, "scale", Vector3(1.0, 1.0, 1.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(duration)
	tw.tween_callback(func():
		active_telegraphs.erase(tg_entry)
		if on_resolve.is_valid():
			on_resolve.call()
		if is_instance_valid(root):
			root.queue_free()
	)
	return root

static func _make_cone_sector_mesh(length: float, angle_deg: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(angle_deg * 0.5)
	var steps := 14
	for i in range(steps):
		var a0 := lerpf(-half, half, float(i) / float(steps))
		var a1 := lerpf(-half, half, float(i + 1) / float(steps))
		var p0 := Vector3(sin(a0) * length, 0.0, -cos(a0) * length)
		var p1 := Vector3(sin(a1) * length, 0.0, -cos(a1) * length)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(p0)
		st.add_vertex(p1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


# ==============================================================================
# GLOWING VERTICAL LOOT BEAM PICKUP (VisualMesh Decoupled)
# ==============================================================================
class ExpeditionLootBeam extends Interactable:
	var loot_kind: String = "gold" # "gold" or "potion"
	var amount: int = 18
	var xp_amount: int = 25
	var collected: bool = false
	var _t: float = 0.0
	var _orb: MeshInstance3D = null
	var _player_ref: HollowPlayer = null
	var _exp_ref: HollowExpedition = null

	func setup_beam(pos: Vector3, kind: String, amt: int, xp_amt: int, p_ref: HollowPlayer, e_ref: HollowExpedition) -> void:
		loot_kind = kind
		amount = amt
		xp_amount = xp_amt
		_player_ref = p_ref
		_exp_ref = e_ref
		position = pos
		interaction_id = "loot_%s_%d" % [kind, Time.get_ticks_msec()]
		display_name = ("%d Gold Coins" % amt) if kind == "gold" else ("%d Heal Potion" % amt)
		action_verb = "Collect"
		interact_range = 3.2

	func _ready() -> void:
		super._ready()
		var vm := _ensure_visual_mesh_node()
		var col := Color(1.0, 0.82, 0.18) if loot_kind == "gold" else Color(0.18, 0.90, 0.42)

		var beam_mat := StandardMaterial3D.new()
		beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.36)
		beam_mat.emission_enabled = true
		beam_mat.emission = col
		beam_mat.emission_energy_multiplier = 2.8
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.34
		cm.height = 5.4
		beam.mesh = cm
		beam.position = Vector3(0.0, 2.7, 0.0)
		beam.material_override = beam_mat
		vm.add_child(beam)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.56
		ring.mesh = tm
		ring.position = Vector3(0.0, 0.08, 0.0)
		ring.material_override = beam_mat
		vm.add_child(ring)

		var orb_mat := StandardMaterial3D.new()
		orb_mat.albedo_color = col
		orb_mat.emission_enabled = true
		orb_mat.emission = col
		orb_mat.emission_energy_multiplier = 3.2
		_orb = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.24
		sm.height = 0.48
		_orb.mesh = sm
		_orb.position = Vector3(0.0, 0.72, 0.0)
		_orb.material_override = orb_mat
		vm.add_child(_orb)

		var tag := "+$%d GOLD" % amount if loot_kind == "gold" else "+%d HEAL POTION" % amount
		Interactable.create_floating_label(vm, tag, Vector3(0.0, 1.55, 0.0), col, 0.007, 22.0)

	func _process(delta: float) -> void:
		if collected:
			return
		_t += delta
		if _orb != null:
			_orb.position.y = 0.72 + sin(_t * 3.8) * 0.16
			_orb.rotation.y += delta * 2.2
		if _player_ref != null and is_instance_valid(_player_ref):
			var d := Vector2(_player_ref.global_position.x - global_position.x, _player_ref.global_position.z - global_position.z).length()
			if d <= 1.85:
				_collect()

	func _on_interact(_actor: Node) -> Dictionary:
		return _collect()

	func _collect() -> Dictionary:
		if collected:
			return {"ok": false, "message": ""}
		collected = true
		interaction_enabled = false
		var msg := ""
		if loot_kind == "gold":
			HollowWorldState.add_money(amount)
			HollowAudio.play("coin_trade", -3.5, 1.12)
			msg = "Collected +$%d Gold (+%d XP)!" % [amount, xp_amount]
		else:
			HollowWorldState.add_item("bandage", amount)
			HollowAudio.play("pickup_item", -3.0, 1.08)
			msg = "Collected +%d Heal Potion!" % amount
		if _exp_ref != null and is_instance_valid(_exp_ref):
			_exp_ref.on_loot_picked_up(loot_kind, amount, xp_amount, msg)
		queue_free()
		return {"ok": true, "message": msg}


# ==============================================================================
# LEVEL 1 EXPEDITION MONSTER & ALPHA PACK BEAST BOSS (Telegraphs + Night Glow!)
# ==============================================================================
class ExpeditionEnemy extends CharacterBody3D:
	signal defeated(enemy: ExpeditionEnemy)

	const GRAVITY := 18.0
	var enemy_kind: String = "beast"  # "beast", "zombie", "alpha_boss"
	var is_boss: bool = false
	var is_ambush: bool = false
	var home_pos: Vector3 = Vector3.ZERO
	var max_hp: float = 55.0
	var hp: float = 55.0
	var move_speed: float = 4.6
	var aggro_range: float = 16.0
	var attack_damage: float = 14.0
	var is_dead: bool = false
	var player_ref: HollowPlayer = null
	var survival_ref: HollowSurvival = null
	var world_ref: HollowWorldBuilder = null
	var exp_ref: HollowExpedition = null

	var _visual_mesh: Node3D
	var _eyes_node: Node3D = null
	var _label: Label3D = null
	var _collision: CollisionShape3D
	var _anim_player: AnimationPlayer = null
	var _attack_cd: float = 0.8
	var _telegraph_active: bool = false
	var _stagger_timer: float = 0.0
	var _hit_flash: float = 0.0
	var _knockback: Vector3 = Vector3.ZERO
	var _boss_pattern: int = 0
	var _roam_t: float = 0.0
	var _rng := RandomNumberGenerator.new()

	func configure(kind: String, pos: Vector3, ambush: bool, p_ref: HollowPlayer, s_ref: HollowSurvival, w_ref: HollowWorldBuilder, e_ref: HollowExpedition) -> void:
		enemy_kind = kind
		is_boss = (kind == "alpha_boss")
		is_ambush = ambush
		position = pos
		home_pos = pos
		player_ref = p_ref
		survival_ref = s_ref
		world_ref = w_ref
		exp_ref = e_ref
		if is_boss:
			max_hp = 420.0
			move_speed = 5.4
			aggro_range = 24.0
			attack_damage = 26.0
		elif kind == "zombie":
			max_hp = 60.0
			move_speed = 3.6
			aggro_range = 15.0
			attack_damage = 14.0
		else:
			max_hp = 52.0
			move_speed = 4.9
			aggro_range = 16.5
			attack_damage = 13.0
		hp = max_hp

	func _ready() -> void:
		_rng.randomize()
		add_to_group("hp_damageable")
		add_to_group("hp_expedition_enemy")
		collision_layer = 4
		collision_mask = 1
		floor_max_angle = deg_to_rad(50.0)
		floor_snap_length = 0.5
		_build_structure()

	func _build_structure() -> void:
		_collision = CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.95 if is_boss else 0.45
		cap.height = 2.8 if is_boss else 1.55
		_collision.shape = cap
		_collision.position = Vector3(0.0, cap.height * 0.5, 0.0)
		add_child(_collision)

		_visual_mesh = Node3D.new()
		_visual_mesh.name = "VisualMesh"
		add_child(_visual_mesh)

		var lbl_txt := "ALPHA PACK BEAST (BOSS)" if is_boss else ("EXPEDITION ZOMBIE" if enemy_kind == "zombie" else ("AMBUSH BEAST" if is_ambush else "PACK BEAST"))
		var lbl_col := Color(1.0, 0.36, 0.28) if is_boss else Color(1.0, 0.80, 0.45)
		var lbl_h := 3.65 if is_boss else 2.25

		var mounted: Node3D = null
		if is_boss:
			mounted = HollowVisuals.mount_scene(_visual_mesh, "res://assets/werewolf/werewolf.scn", 3.15, 1, 180.0, Vector3.ZERO)
			if mounted != null:
				var boss_fur := StandardMaterial3D.new()
				boss_fur.albedo_color = Color(0.24, 0.10, 0.09)
				boss_fur.roughness = 0.86
				boss_fur.metallic = 0.08
				boss_fur.rim_enabled = true
				boss_fur.rim = 0.45
				boss_fur.rim_tint = 0.35
				for mnode in mounted.find_children("*", "MeshInstance3D", true, false):
					(mnode as MeshInstance3D).material_override = boss_fur
				_anim_player = HollowVisuals.setup_looping_anim(mounted)
			# Glowing crimson boss aura ground ring
			var aura := MeshInstance3D.new()
			var atm := TorusMesh.new()
			atm.inner_radius = 1.45
			atm.outer_radius = 1.72
			aura.mesh = atm
			aura.position = Vector3(0.0, 0.08, 0.0)
			var amat := StandardMaterial3D.new()
			amat.albedo_color = Color(0.95, 0.18, 0.12, 0.65)
			amat.emission_enabled = true
			amat.emission = Color(1.0, 0.22, 0.12)
			amat.emission_energy_multiplier = 2.6
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			aura.material_override = amat
			_visual_mesh.add_child(aura)
		elif enemy_kind == "zombie":
			mounted = HollowVisuals.mount_scene(_visual_mesh, "res://assets/zombie/zombie.glb", 1.85, 1, 180.0, Vector3.ZERO)
			if mounted != null:
				_anim_player = HollowVisuals.setup_looping_anim(mounted)
		else:
			# Wave 1: pack/ambush beasts are Skullhorn Satyrs (replaces hyena).
			mounted = HollowVisuals.mount_mesh_res(_visual_mesh, "res://assets/hollow_pact/monsters/skullhorn_satyr/skullhorn_satyr_mesh.res", "res://assets/hollow_pact/monsters/skullhorn_satyr/skullhorn_satyr_albedo.png", 2.25, -1, 180.0, Vector3.ZERO)

		if mounted == null:
			var fb := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.6, 2.6, 1.8) if is_boss else Vector3(0.85, 1.4, 1.2)
			fb.mesh = bm
			fb.position = Vector3(0.0, bm.size.y * 0.5, 0.0)
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = Color(0.75, 0.12, 0.12) if is_boss else Color(0.55, 0.28, 0.14)
			fb.material_override = fmat
			_visual_mesh.add_child(fb)

		# Glowing eyes (visible at night or always on Boss!)
		_eyes_node = Node3D.new()
		_eyes_node.name = "GlowingEyes"
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(1.0, 0.20, 0.12)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(1.0, 0.22, 0.10)
		eye_mat.emission_energy_multiplier = 4.2
		var eye_y := 2.45 if is_boss else (1.58 if enemy_kind == "zombie" else 0.92)
		var eye_z := -0.78 if is_boss else (-0.36 if enemy_kind == "zombie" else -0.68)
		var eye_sep := 0.22 if is_boss else 0.12
		for ex in [-eye_sep, eye_sep]:
			var emi := MeshInstance3D.new()
			var esm := SphereMesh.new()
			esm.radius = 0.08 if is_boss else 0.045
			esm.height = esm.radius * 2.0
			emi.mesh = esm
			emi.position = Vector3(ex, eye_y, eye_z)
			emi.material_override = eye_mat
			_eyes_node.add_child(emi)
		_eyes_node.visible = is_boss or HollowWorldState.is_night
		_visual_mesh.add_child(_eyes_node)

		_label = Interactable.create_floating_label(_visual_mesh, lbl_txt, Vector3(0.0, lbl_h, 0.0), lbl_col, 0.0085 if is_boss else 0.007, 28.0)

	func _physics_process(delta: float) -> void:
		if is_dead:
			return
		if _eyes_node != null:
			_eyes_node.visible = is_boss or HollowWorldState.is_night
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _visual_mesh != null:
				var rest_tint := Color(1.25, 0.52, 0.44) if is_boss else Color.WHITE
				HollowVisuals.tint_model(_visual_mesh, Color(1.9, 1.65, 1.45) if _hit_flash > 0.0 else rest_tint)
		if _attack_cd > 0.0:
			_attack_cd = maxf(0.0, _attack_cd - delta)
		if _stagger_timer > 0.0:
			_stagger_timer = maxf(0.0, _stagger_timer - delta)
		if _knockback.length_squared() > 0.01:
			_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))

		if not is_on_floor():
			velocity.y -= GRAVITY * delta

		# Shallow river wading support (slight drag, works cleanly in river & on land!)
		var in_water := false
		if world_ref != null:
			var wi := world_ref.get_water_info_at(global_position)
			in_water = bool(wi.get("in_water", false)) and global_position.y < float(wi.get("surface_y", -999.0)) + 0.05

		if _stagger_timer > 0.0 or _telegraph_active:
			velocity.x = _knockback.x
			velocity.z = _knockback.z
			move_and_slide()
			return

		var night_mult := 1.24 if HollowWorldState.is_night else 1.0
		var dist := INF
		if player_ref != null and is_instance_valid(player_ref):
			dist = global_position.distance_to(player_ref.global_position)

		var eff_aggro := aggro_range * (1.35 if HollowWorldState.is_night else 1.0)
		var in_city_safe := player_ref != null and player_ref.global_position.z > -15.5
		if player_ref != null and dist <= eff_aggro and not in_city_safe:
			var to_p := player_ref.global_position - global_position
			to_p.y = 0.0
			var d_flat := to_p.length()
			var dir := to_p.normalized() if d_flat > 0.01 else Vector3.FORWARD
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 9.0, 0.0, 1.0))

			var trigger_range := (6.4 if is_boss else 4.0)
			if d_flat <= trigger_range and _attack_cd <= 0.0:
				_begin_telegraphed_attack(dir, night_mult)
			elif d_flat > (2.6 if is_boss else 1.85):
				var spd := move_speed * night_mult * (0.78 if in_water else 1.0)
				velocity.x = dir.x * spd + _knockback.x
				velocity.z = dir.z * spd + _knockback.z
			else:
				velocity.x = _knockback.x
				velocity.z = _knockback.z
		else:
			_roam_t += delta
			var orbit := home_pos + Vector3(cos(_roam_t * 0.45) * 3.8, 0.0, sin(_roam_t * 0.45) * 3.8)
			var to_o := orbit - global_position
			to_o.y = 0.0
			if to_o.length() > 0.8:
				var odir := to_o.normalized()
				velocity.x = odir.x * (move_speed * 0.42)
				velocity.z = odir.z * (move_speed * 0.42)
				rotation.y = lerp_angle(rotation.y, atan2(-odir.x, -odir.z), clampf(delta * 5.0, 0.0, 1.0))
			else:
				velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
				velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))

		move_and_slide()

	func _begin_telegraphed_attack(dir: Vector3, night_mult: float) -> void:
		_telegraph_active = true
		var shape_kind := "cone"
		var rad := 4.4
		var angle_deg := 52.0
		var windup := 0.72 / (1.12 if HollowWorldState.is_night else 1.0)
		var orig := global_position

		if is_boss:
			_boss_pattern = (_boss_pattern + 1) % 2
			if _boss_pattern == 0:
				# Giant Orange Circle Leap-Slam (triggers subtle OTS camera pullback!)
				shape_kind = "circle"
				rad = 5.4
				windup = 0.96
				if player_ref != null and is_instance_valid(player_ref):
					orig = global_position.lerp(player_ref.global_position, 0.45)
					orig.y = global_position.y
			else:
				# Sweeping Yellow Cone Lunge!
				shape_kind = "cone"
				rad = 7.2
				angle_deg = 58.0
				windup = 0.80
			HollowAudio.play_3d("werewolf_roar", global_position, -1.5, 48.0)
		elif enemy_kind == "zombie":
			shape_kind = "circle"
			rad = 3.1
			windup = 0.76
		else:
			shape_kind = "cone"
			rad = 4.6
			angle_deg = 52.0
			windup = 0.68

		var dmg := attack_damage * (1.22 if HollowWorldState.is_night else 1.0)
		var cos_half := cos(deg_to_rad(angle_deg * 0.5))
		HollowExpedition.spawn_ground_telegraph(
			get_parent() as Node3D,
			orig,
			dir,
			shape_kind,
			rad,
			angle_deg,
			windup,
			is_boss,
			func():
				if not is_instance_valid(self) or is_dead:
					return
				_telegraph_active = false
				_attack_cd = (1.65 if is_boss else 1.85) / night_mult
				if is_boss and shape_kind == "circle":
					global_position = Vector3(orig.x, global_position.y, orig.z)
					HollowVFX.add_camera_trauma(0.45)
				if player_ref != null and is_instance_valid(player_ref) and survival_ref != null:
					var flat := Vector3(player_ref.global_position.x - orig.x, 0.0, player_ref.global_position.z - orig.z)
					var hit_ok := false
					if shape_kind == "circle":
						hit_ok = flat.length() <= rad
					else:
						hit_ok = flat.length() <= rad and (flat.length() < 0.5 or flat.normalized().dot(dir) >= cos_half)
					if hit_ok:
						survival_ref.apply_damage(dmg, "Alpha Pack Beast" if is_boss else "Expedition Monster")
		)

	func apply_damage(amount: float, attacker: Node = null, stagger: bool = false) -> void:
		if is_dead:
			return
		hp = maxf(0.0, hp - amount)
		_hit_flash = 0.16
		if stagger and not is_boss:
			_stagger_timer = 0.45
		elif stagger and is_boss:
			_stagger_timer = 0.18
		if attacker is Node3D:
			var push := global_position - (attacker as Node3D).global_position
			push.y = 0.0
			if push.length_squared() > 0.01:
				var force := (3.2 if is_boss else 7.2) * (1.45 if stagger else 1.0)
				_knockback = push.normalized() * force
		var is_crit := amount >= 75.0
		HollowVFX.spawn_hit_impact(global_position, amount, is_crit, Color(1.0, 0.84, 0.26) if is_crit else Color(1.0, 0.94, 0.72))
		if hp <= 0.0:
			is_dead = true
			if _collision != null:
				_collision.disabled = true
			if _visual_mesh != null:
				_visual_mesh.visible = false
			defeated.emit(self)


# ==============================================================================
# STRANDED SUPPLY WAGON (AMBUSH RESCUE & ESCORT / RIDE BACK TO CITY ARCHWAY!)
# ==============================================================================
class ExpeditionSupplyWagon extends Interactable:
	var ambush_beasts: Array = []
	var state: String = "ambushed"  # "ambushed", "ready", "escorting", "saved"
	var escort_t: float = 0.0
	var player_ref: HollowPlayer = null
	var exp_ref: HollowExpedition = null
	var _wheels: Array[MeshInstance3D] = []
	var _status_lbl: Label3D = null

	const ESCORT_WAYPOINTS := [
		Vector3(11.5, 0.0, -47.0),
		Vector3(4.0, 0.0, -43.5),
		Vector3(0.0, 0.0, -40.5),
		Vector3(0.0, 0.45, -34.0),  # Right across our Stone Arch Bridge!
		Vector3(0.0, 0.0, -26.5),
		Vector3(0.0, 0.0, -14.2),   # Safely inside Wooden Village Entrance Archway!
	]

	func _ready() -> void:
		super._ready()
		interaction_id = "supply_wagon"
		display_name = "Stranded Supply Wagon"
		action_verb = "Escort / Ride"
		interact_range = 4.6
		_build_wagon_visuals()

	func _build_wagon_visuals() -> void:
		var vm := _ensure_visual_mesh_node()
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.42, 0.27, 0.14)
		wood.roughness = 0.86
		var canvas := StandardMaterial3D.new()
		canvas.albedo_color = Color(0.92, 0.88, 0.76)
		canvas.roughness = 0.90
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.24, 0.25, 0.28)
		iron.metallic = 0.72
		iron.roughness = 0.42

		# Wagon bed & side rails
		var bed := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 0.34, 3.8)
		bed.mesh = bm
		bed.position = Vector3(0.0, 0.78, 0.0)
		bed.material_override = wood
		vm.add_child(bed)

		for sx in [-1.02, 1.02]:
			var side := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.14, 0.65, 3.7)
			side.mesh = sm
			side.position = Vector3(sx, 1.25, 0.0)
			side.material_override = wood
			vm.add_child(side)

		# Curved canvas cover hoop canopy
		var cover := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.15
		cm.bottom_radius = 1.15
		cm.height = 3.5
		cm.radial_segments = 14
		cover.mesh = cm
		cover.position = Vector3(0.0, 1.75, 0.0)
		cover.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		cover.scale = Vector3(1.0, 1.0, 0.72)
		cover.material_override = canvas
		vm.add_child(cover)

		# 4 Wooden Wheels with iron rims
		for wx in [-1.22, 1.22]:
			for wz in [-1.25, 1.25]:
				var w := MeshInstance3D.new()
				var wm := CylinderMesh.new()
				wm.top_radius = 0.56
				wm.bottom_radius = 0.56
				wm.height = 0.16
				wm.radial_segments = 14
				w.mesh = wm
				w.position = Vector3(wx, 0.56, wz)
				w.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				w.material_override = iron
				vm.add_child(w)
				_wheels.append(w)

		_status_lbl = Interactable.create_floating_label(vm, "SUPPLY WAGON (UNDER AMBUSH!)\nClear 2 Ambush Beasts!", Vector3(0.0, 3.15, 0.0), Color(1.0, 0.84, 0.36), 0.0085, 38.0)

	func alive_ambush_count() -> int:
		var c := 0
		for b in ambush_beasts:
			if is_instance_valid(b) and not b.is_dead:
				c += 1
		return c

	func refresh_ambush_state() -> void:
		if state == "ambushed" and alive_ambush_count() == 0:
			state = "ready"
			if _status_lbl != null:
				_status_lbl.text = "SUPPLY WAGON SAFE!\nPress [E] to Ride Back to City Gate!"
				_status_lbl.modulate = Color(0.45, 1.0, 0.58)

	func get_prompt(_actor: Node) -> String:
		refresh_ambush_state()
		match state:
			"ambushed":
				return "Supply Wagon under attack — slay %d Ambush Beast(s) first!" % alive_ambush_count()
			"ready":
				return "[E] Ride & Escort Supply Wagon to City Gate"
			"escorting":
				return "Escorting Supply Wagon back to City Gate..."
			_:
				return "Supply Wagon safely delivered!"

	func _on_interact(actor: Node) -> Dictionary:
		refresh_ambush_state()
		if state == "ambushed":
			return {"ok": false, "message": "Clear the %d Ambush Beast(s) attacking the Supply Wagon first!" % alive_ambush_count()}
		if state == "ready":
			state = "escorting"
			escort_t = 0.0
			if actor is HollowPlayer:
				player_ref = actor as HollowPlayer
			if _status_lbl != null:
				_status_lbl.text = "ESCORTING TO CITY GATE..."
			HollowAudio.play("quest_complete", -4.5, 1.05)
			return {"ok": true, "message": "Escorting the Supply Wagon across the Stone Bridge back to the City Gate!"}
		return {"ok": true, "message": "The Supply Wagon is safely back inside the Revived City."}

	func _process(delta: float) -> void:
		if state == "ambushed":
			refresh_ambush_state()
		if state != "escorting":
			return
		escort_t += delta * 0.22
		var seg_count := ESCORT_WAYPOINTS.size() - 1
		var scaled := clampf(escort_t * float(seg_count), 0.0, float(seg_count))
		var idx := mini(int(floor(scaled)), seg_count - 1)
		var frac := scaled - float(idx)
		var p0: Vector3 = ESCORT_WAYPOINTS[idx]
		var p1: Vector3 = ESCORT_WAYPOINTS[idx + 1]
		var next_pos := p0.lerp(p1, frac)
		var dir := p1 - p0
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 6.0, 0.0, 1.0))
		global_position = next_pos
		for w in _wheels:
			if is_instance_valid(w):
				w.rotation.x += delta * 5.0
		# Carry protagonist smoothly beside/atop the escort wagon driver seat!
		if player_ref != null and is_instance_valid(player_ref):
			player_ref.global_position = global_position + Vector3(0.0, 1.35, 0.0)
			player_ref.velocity = Vector3.ZERO

		if escort_t >= 1.0:
			state = "saved"
			interaction_enabled = false
			if player_ref != null and is_instance_valid(player_ref):
				player_ref.global_position = global_position + Vector3(2.4, 0.25, 0.8)
			if _status_lbl != null:
				_status_lbl.text = "SUPPLY WAGON SAVED!"
				_status_lbl.modulate = Color(0.55, 1.0, 0.65)
			if exp_ref != null and is_instance_valid(exp_ref):
				exp_ref.on_wagon_saved()


# ==============================================================================
# HOLLOW EXPEDITION MANAGER (ROOT)
# ==============================================================================
var world_ref: HollowWorldBuilder = null
var player_ref: HollowPlayer = null
var survival_ref: HollowSurvival = null

var captain_node: Interactable = null
var supply_wagon: ExpeditionSupplyWagon = null
var alpha_boss: ExpeditionEnemy = null
var expedition_enemies: Array = []

var expedition_started: bool = true
var active_biome_level: int = 0  # 0 = Hub + Overworld L1, 1..5 = Streamed Biome Arenas
var current_level: int = 0       # expedition level the player is inside (1 = default world L1); 0 = hub/free roam
var biome_monsters: Array = []   # Array[HollowTacticalAI.TacticalMonster]
var city_raiders: Array = []     # Array[HollowTacticalAI.TacticalMonster] actively raiding outskirts/citizens!
var active_attacked_citizen: HollowNPC = null
var citizens_saved: int = 0
var biome_boss: HollowTacticalAI.TacticalMonster = null
var biome_wagon: ExpeditionSupplyWagon = null
var level_progress: Dictionary = {}
var kills_count: int = 0
var xp_total: int = 0
var wagon_saved: bool = false
var boss_defeated: bool = false
var level_1_done: bool = false
var max_active_enemies: int = 12

var _respawn_timer: float = 0.0
var _boss_bar_shown: bool = false
var _boss_spawned_this_trip: bool = false # boss gate: only after every regular monster is cleared
var _l1_alpha_gated: bool = false # Level 1 default-world Alpha Pack Beast waits hidden until the pack quota is met

const EXPEDITION_SPAWNS := [
	{"kind": "beast",  "pos": Vector3(-11.0, 0.2, -33.5)}, # Shallow River West Ford combat!
	{"kind": "zombie", "pos": Vector3(11.0, 0.2, -33.5)},  # Shallow River East Ford combat!
	{"kind": "beast",  "pos": Vector3(-14.0, 0.2, -45.0)}, # North Riverbank West Meadow
	{"kind": "zombie", "pos": Vector3(-4.5, 0.2, -46.5)},  # Road North of Bridge
	{"kind": "beast",  "pos": Vector3(19.0, 0.2, -43.5)},  # East Meadow near Waterfall Stream
	{"kind": "zombie", "pos": Vector3(-18.5, 0.2, -55.0)}, # Forest Glade West
	{"kind": "beast",  "pos": Vector3(16.0, 0.2, -56.5)},  # Forest Glade East
]

func setup(w: HollowWorldBuilder, p: HollowPlayer, s: HollowSurvival) -> void:
	world_ref = w
	player_ref = p
	survival_ref = s
	clear_telegraphs()
	HollowTacticalAI.CombatDirector.reset()
	max_active_enemies = int(w.perf_profile.get("max_simultaneous_enemies", 12))
	level_progress.clear()
	for lvl in range(1, 6):
		var bdef: Dictionary = HollowBiomes.BIOME_DEFS[lvl]
		var done_before := HollowWorldState.is_level_completed(lvl)
		level_progress[lvl] = {
			"kills": 0,
			"quota": int(bdef.get("quota", 8)),
			"wagon_saved": (lvl != 1),
			"boss_defeated": done_before,
			"completed": done_before,
		}

	_spawn_city_captain()
	_spawn_wagon_ambush()
	_spawn_expedition_pack()
	_spawn_alpha_boss()
	spawn_city_gate_raid()
	_emit_quest_state()

## Spawns active raiding monsters near the North Entrance Archway / Village Outskirts
## that stalk & attack patrolling city villagers (Bram, Tomas, Mara), triggering [!] SAVE CITIZEN events!
func spawn_city_gate_raid() -> void:
	var raid_specs := [
		{"kind": "skullhorn_satyr", "arch": "flanker",     "pos": Vector3(-3.2, 0.25, -19.5)},
		{"kind": "stray_zombie",    "arch": "bruiser",     "pos": Vector3(3.4, 0.25, -21.0)},
		{"kind": "skullhorn_satyr", "arch": "pack_hunter", "pos": Vector3(-1.2, 0.25, -24.0)},
	]
	for i in raid_specs.size():
		var rs: Dictionary = raid_specs[i]
		var rm := HollowTacticalAI.TacticalMonster.new()
		rm.name = "CityRaider_%d" % (i + 1)
		rm.configure(String(rs["kind"]), String(rs["arch"]), 1, rs["pos"], false, player_ref, survival_ref, world_ref, true)
		rm.defeated.connect(_on_city_raider_defeated)
		rm.citizen_aggro_switched.connect(_on_raider_aggro_switched)
		add_child(rm)
		city_raiders.append(rm)

func on_citizen_attacked(npc: HollowNPC, _attacker: Node) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	active_attacked_citizen = npc
	citizen_rescue_alert.emit(npc, "[!] SAVE CITIZEN: %s (%d%% HP) is under monster attack!" % [npc.npc_name.to_upper(), int(round(npc.hp))])

func _on_raider_aggro_switched(_raider: HollowTacticalAI.TacticalMonster, saved_c: Node) -> void:
	var cname: String = (saved_c as HollowNPC).npc_name if (saved_c is HollowNPC) else "Citizen"
	loot_collected.emit("hero", 0, "HERO INTERVENTION! Drew monster aggro away from %s!" % cname)

func _on_city_raider_defeated(rm: HollowTacticalAI.TacticalMonster) -> void:
	_on_tactical_monster_defeated(rm)
	# Check if any living raiders still threaten the attacked citizen!
	var remaining := 0
	for r in city_raiders:
		if is_instance_valid(r) and not r.is_dead:
			remaining += 1
	if active_attacked_citizen != null and is_instance_valid(active_attacked_citizen) and (remaining == 0 or rm._previously_attacked_citizen == active_attacked_citizen):
		var c := active_attacked_citizen
		active_attacked_citizen = null
		c.complete_hero_rescue()
		citizens_saved += 1
		var gold := 90 if HollowWorldState.is_night else 45
		var xp_g := 150 if HollowWorldState.is_night else 75
		HollowWorldState.add_money(gold)
		xp_total += xp_g
		HollowAudio.play("quest_complete", -2.5, 1.12)
		citizen_rescue_completed.emit(c, "HERO RESCUE! Saved %s (+$%d Gold, +%d XP) • City Protected (%d saved)!" % [c.npc_name, gold, xp_g, citizens_saved])
		_emit_quest_state()

func _spawn_city_captain() -> void:
	captain_node = Interactable.new()
	captain_node.name = "CityCaptain"
	captain_node.interaction_id = "city_captain"
	captain_node.display_name = "City Captain (Level 1 Expedition)"
	captain_node.action_verb = "Speak with"
	captain_node.interact_range = 4.0
	captain_node.position = Vector3(-3.8, 0.0, 3.2)
	captain_node.set_meta("expedition_action", "captain_talk")
	add_child(captain_node)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	captain_node.add_child(vm)
	var mounted := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/characters/villager_male.glb", 1.84, 1, 0.0, Vector3.ZERO)
	if mounted != null:
		HollowVisuals.tint_model(mounted, Color(0.92, 0.96, 1.0))
		HollowVisuals.setup_looping_anim(mounted)
	else:
		var fb := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.36
		cm.height = 1.8
		fb.mesh = cm
		fb.position = Vector3(0.0, 0.9, 0.0)
		vm.add_child(fb)

	# Floating golden quest marker above Captain!
	var mark := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.18, 0.52, 0.18)
	mark.mesh = mm
	mark.position = Vector3(0.0, 2.55, 0.0)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(1.0, 0.84, 0.18)
	mmat.emission_enabled = true
	mmat.emission = Color(1.0, 0.82, 0.14)
	mmat.emission_energy_multiplier = 2.6
	mark.material_override = mmat
	vm.add_child(mark)

	Interactable.create_floating_label(vm, "CITY CAPTAIN [E]\nLevel 1 Expedition", Vector3(0.0, 3.15, 0.0), Color(1.0, 0.92, 0.56), 0.008)

func _spawn_wagon_ambush() -> void:
	supply_wagon = ExpeditionSupplyWagon.new()
	supply_wagon.name = "StrandedSupplyWagon"
	supply_wagon.position = Vector3(11.5, 0.0, -47.0)
	supply_wagon.rotation_degrees.y = -45.0
	supply_wagon.player_ref = player_ref
	supply_wagon.exp_ref = self
	add_child(supply_wagon)

	var ambush_positions := [Vector3(9.2, 0.2, -45.2), Vector3(13.8, 0.2, -48.6)]
	for i in ambush_positions.size():
		var ab := _create_enemy("beast", ambush_positions[i], true, "AmbushBeast_%d" % (i + 1))
		supply_wagon.ambush_beasts.append(ab)

func _spawn_expedition_pack() -> void:
	for i in EXPEDITION_SPAWNS.size():
		if _count_alive_enemies() >= max_active_enemies - 1:
			break
		var sp: Dictionary = EXPEDITION_SPAWNS[i]
		var kind := "skullhorn_satyr" if String(sp["kind"]) == "beast" else "stray_zombie"
		var arch := "flanker" if i % 2 == 0 else "bruiser"
		var tm := HollowTacticalAI.TacticalMonster.new()
		tm.name = "OverworldExp_%d" % (i + 1)
		tm.configure(kind, arch, 1, sp["pos"], false, player_ref, survival_ref, world_ref, false)
		tm.defeated.connect(_on_tactical_monster_defeated)
		add_child(tm)
		expedition_enemies.append(tm)

func _spawn_alpha_boss() -> void:
	alpha_boss = _create_enemy("alpha_boss", Vector3(0.0, 0.2, -64.0), false, "AlphaPackBeast")

func _create_enemy(kind: String, pos: Vector3, ambush: bool, node_name: String) -> ExpeditionEnemy:
	var e := ExpeditionEnemy.new()
	e.name = node_name
	e.configure(kind, pos, ambush, player_ref, survival_ref, world_ref, self)
	e.defeated.connect(_on_enemy_defeated)
	add_child(e)
	expedition_enemies.append(e)
	return e

func _count_alive_enemies() -> int:
	var n := 0
	for e in expedition_enemies:
		if is_instance_valid(e) and not e.is_dead:
			n += 1
	return n

func _process(delta: float) -> void:
	# Update Top-Center Boss Health Bar strictly while fighting / near Active Biome Boss OR Overworld Alpha Pack Beast!
	var tracked_boss_node: Node3D = null
	var tracked_name := "ALPHA PACK BEAST"
	var tracked_hp := 0.0
	var tracked_max_hp := 1.0
	if active_biome_level >= 1 and biome_boss != null and is_instance_valid(biome_boss) and not biome_boss.is_dead:
		tracked_boss_node = biome_boss
		tracked_name = String(HollowBiomes.BIOME_DEFS[active_biome_level].get("boss_name", "BOSS"))
		tracked_hp = biome_boss.hp
		tracked_max_hp = biome_boss.max_hp
	elif active_biome_level == 0 and alpha_boss != null and is_instance_valid(alpha_boss) and not alpha_boss.is_dead and not _l1_alpha_gated:
		tracked_boss_node = alpha_boss
		tracked_name = "ALPHA PACK BEAST"
		tracked_hp = alpha_boss.hp
		tracked_max_hp = alpha_boss.max_hp

	if tracked_boss_node != null and player_ref != null and is_instance_valid(player_ref):
		var d := tracked_boss_node.global_position.distance_to(player_ref.global_position)
		var show_bar := d <= 30.0 or tracked_hp < tracked_max_hp
		if show_bar:
			_boss_bar_shown = true
			boss_bar_updated.emit(true, tracked_name, tracked_hp, tracked_max_hp)
		elif _boss_bar_shown:
			_boss_bar_shown = false
			boss_bar_updated.emit(false, "", 0.0, 1.0)
	elif _boss_bar_shown:
		_boss_bar_shown = false
		boss_bar_updated.emit(false, "", 0.0, 1.0)

	# Level 1 default-world boss gate: Alpha Pack Beast enters once the pack quota is met.
	if _l1_alpha_gated and alpha_boss != null and is_instance_valid(alpha_boss) and not boss_defeated and kills_count >= KILL_QUOTA:
		_l1_alpha_gated = false
		alpha_boss.visible = true
		alpha_boss.process_mode = Node.PROCESS_MODE_INHERIT
		HollowAudio.play("werewolf_roar", -1.5)
		biome_boss_spawned.emit(1, "Alpha Pack Beast")
		_emit_quest_state()

	# Zero soft-lock safeguard: replenish roaming expedition enemies if kills < 12 and active count drops low!
	if kills_count < KILL_QUOTA:
		_respawn_timer += delta
		if _respawn_timer >= 8.0:
			_respawn_timer = 0.0
			var alive := _count_alive_enemies()
			if alive < mini(5, max_active_enemies):
				var sp: Dictionary = EXPEDITION_SPAWNS[kills_count % EXPEDITION_SPAWNS.size()]
				# Reinforcements are the same Wave 1 tactical sculpts as the initial pack (not legacy primitives).
				var rkind := "skullhorn_satyr" if String(sp["kind"]) == "beast" else "stray_zombie"
				var rtm := HollowTacticalAI.TacticalMonster.new()
				rtm.name = "OverworldReinforce_%d" % Time.get_ticks_msec()
				rtm.configure(rkind, "flanker" if rkind == "skullhorn_satyr" else "bruiser", 1, sp["pos"], false, player_ref, survival_ref, world_ref, false)
				rtm.defeated.connect(_on_tactical_monster_defeated)
				add_child(rtm)
				expedition_enemies.append(rtm)

func _on_enemy_defeated(enemy: ExpeditionEnemy) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var pos := enemy.global_position
	var night_mult := 2 if HollowWorldState.is_night else 1

	if enemy == alpha_boss:
		alpha_boss = null
		boss_defeated = true
		boss_bar_updated.emit(false, "", 0.0, 1.0)
		_boss_bar_shown = false
		_spawn_loot_beam(pos + Vector3(-1.2, 0.0, 0.0), "gold", 80 * night_mult, 120 * night_mult)
		_spawn_loot_beam(pos + Vector3(1.2, 0.0, 0.0), "potion", 2 * night_mult, 0)
	else:
		kills_count += 1
		_spawn_loot_beam(pos, "gold", 18 * night_mult, 25 * night_mult)
		if kills_count % 3 == 0 or HollowWorldState.is_night:
			_spawn_loot_beam(pos + Vector3(0.95, 0.0, 0.45), "potion", 1, 0)

	if supply_wagon != null and is_instance_valid(supply_wagon):
		supply_wagon.refresh_ambush_state()

	_check_level_1_completion()
	_emit_quest_state()

func register_external_kill(world_pos: Vector3) -> void:
	kills_count += 1
	var night_mult := 2 if HollowWorldState.is_night else 1
	_spawn_loot_beam(world_pos, "gold", 16 * night_mult, 20 * night_mult)
	_check_level_1_completion()
	_emit_quest_state()

func _spawn_loot_beam(pos: Vector3, kind: String, amt: int, xp_amt: int) -> ExpeditionLootBeam:
	var beam := ExpeditionLootBeam.new()
	beam.setup_beam(Vector3(pos.x, maxf(pos.y, 0.0), pos.z), kind, amt, xp_amt, player_ref, self)
	add_child(beam)
	return beam

func on_loot_picked_up(kind: String, amt: int, xp_amt: int, msg: String) -> void:
	xp_total += xp_amt
	loot_collected.emit(kind, amt, msg)
	_emit_quest_state()

func on_wagon_saved() -> void:
	if wagon_saved:
		return
	wagon_saved = true
	var reward := 120 if HollowWorldState.is_night else 60
	HollowWorldState.add_money(reward)
	xp_total += 100 * (2 if HollowWorldState.is_night else 1)
	HollowAudio.play("quest_complete", -2.0, 1.05)
	loot_collected.emit("gold", reward, "Supply Wagon saved! Reward: +$%d Gold!" % reward)
	_check_level_1_completion()
	if active_biome_level >= 1:
		_finalize_biome_completion(active_biome_level)
	_emit_quest_state()

func _check_level_1_completion() -> void:
	var p1: Dictionary = level_progress.get(1, {})
	if kills_count >= KILL_QUOTA or int(p1.get("kills", 0)) >= int(p1.get("quota", 8)):
		HollowWorldState.set_flag("l1_kills_done", true)
	if wagon_saved:
		HollowWorldState.set_flag("l1_wagon_done", true)
	if boss_defeated:
		HollowWorldState.set_flag("l1_boss_done", true)
	if level_1_done:
		return
	if (kills_count >= KILL_QUOTA or HollowWorldState.has_flag("l1_kills_done")) and wagon_saved and boss_defeated:
		level_1_done = true
		if level_progress.has(1):
			level_progress[1]["completed"] = true
		if HollowWorldState.complete_level(1):
			level_completed.emit(1)
			level_unlocked.emit(2)
		if world_ref != null and world_ref.has_method("spawn_city_gate_guards"):
			world_ref.spawn_city_gate_guards()
		HollowAudio.play("world_transform", -2.5)
		level_1_completed.emit()

# ==============================================================================
# LEVEL 1-5 BIOME STREAMING & TACTICAL AI ENCOUNTER SPAWNER (LimboAI + Beehave!)
# ==============================================================================
func _clear_biome_encounter() -> void:
	HollowTacticalAI.CombatDirector.reset()
	clear_telegraphs()
	for m in biome_monsters:
		if is_instance_valid(m):
			m.queue_free()
	biome_monsters.clear()
	biome_boss = null
	if biome_wagon != null and is_instance_valid(biome_wagon):
		biome_wagon.queue_free()
	biome_wagon = null
	_boss_bar_shown = false
	boss_bar_updated.emit(false, "", 0.0, 1.0)

func _count_alive_regular_monsters() -> int:
	var n := 0
	for m in biome_monsters:
		if is_instance_valid(m) and not m.is_dead and not m.is_boss:
			n += 1
	return n

## Boss gate: the level boss only arrives once every regular monster in the
## biome is cleared. Clearing the pack triggers its entrance (roar + banner).
func _maybe_spawn_biome_boss() -> void:
	if active_biome_level < 1 or _boss_spawned_this_trip or biome_boss != null:
		return
	var lp: Dictionary = level_progress.get(active_biome_level, {})
	if bool(lp.get("boss_defeated", false)) or bool(lp.get("completed", false)):
		return
	if _count_alive_regular_monsters() > 0:
		return
	var bdef: Dictionary = HollowBiomes.BIOME_DEFS[active_biome_level]
	_boss_spawned_this_trip = true
	biome_boss = HollowTacticalAI.TacticalMonster.new()
	biome_boss.name = "L%d_Boss_%s" % [active_biome_level, String(bdef["boss_kind"])]
	biome_boss.configure(String(bdef["boss_kind"]), "boss", active_biome_level, bdef["boss_pos"], false, player_ref, survival_ref, world_ref)
	biome_boss.defeated.connect(_on_tactical_monster_defeated)
	add_child(biome_boss)
	biome_monsters.append(biome_boss)
	var boss_name := String(bdef.get("boss_name", "BOSS"))
	HollowAudio.play("dragon_roar" if String(bdef.get("boss_kind", "")) == "apex_behemoth" else "werewolf_roar", -1.5)
	biome_boss_spawned.emit(active_biome_level, boss_name)
	_emit_quest_state()

## LEVEL 1 = THE DEFAULT ANTIGRAVITY WORLD (not the streamed Shadow Fern biome):
## Revived City Hub -> north archway -> shallow river / forest expedition areas,
## the original overworld pack, supply-wagon escort and Alpha Pack Beast loop.
## The boss stays gated (hidden) until the kill quota is met, then it enters.
func _travel_to_default_level_1() -> Dictionary:
	_clear_biome_encounter()
	_boss_spawned_this_trip = false
	current_level = 1
	active_biome_level = 0 # hub/overworld semantics: original L1 quest tracker + boss bar
	world_ref.biomes.set_active_biome(0)
	player_ref.global_position = Vector3(0.0, 0.25, -24.0)
	player_ref.velocity = Vector3.ZERO
	player_ref.yaw = 0.0
	player_ref.pitch = -0.16
	player_ref.first_person = false
	if not level_1_done and not HollowWorldState.is_level_completed(1):
		kills_count = 0
		if _count_alive_enemies() < 5:
			_spawn_expedition_pack()
		if alpha_boss == null and not boss_defeated:
			_spawn_alpha_boss()
		if alpha_boss != null and is_instance_valid(alpha_boss) and not boss_defeated:
			alpha_boss.global_position = Vector3(0.0, 0.2, -64.0)
			alpha_boss.visible = false
			alpha_boss.process_mode = Node.PROCESS_MODE_DISABLED
			_l1_alpha_gated = true
		else:
			_l1_alpha_gated = false
	else:
		_l1_alpha_gated = false
	_emit_quest_state()
	return {"ok": true, "level": 1, "name": "Level 1: The Forgotten Valley (Default World)", "biome": {}}

func travel_to_level(lvl: int) -> Dictionary:
	if not HollowBiomes.BIOME_DEFS.has(lvl) or world_ref == null or world_ref.biomes == null or player_ref == null:
		return {"ok": false, "message": "Invalid expedition level."}
	# Sequential unlock: only Level 1 starts open; each boss kill opens the next level.
	if not HollowWorldState.is_level_unlocked(lvl) and not bool(level_progress.get(lvl, {}).get("completed", false)):
		return {"ok": false, "locked": true, "level": lvl, "message": "Level %d is LOCKED — clear the level before it and defeat its boss to open the gate." % lvl}
	# Level 1 plays in the default built world; Levels 2-5 use their streamed biomes.
	if lvl == 1:
		return _travel_to_default_level_1()
	current_level = lvl
	_clear_biome_encounter()
	_boss_spawned_this_trip = false
	active_biome_level = lvl
	# Fresh trip quota = exactly the regular roster (+ L1 wagon ambush pair).
	var _bdef0: Dictionary = HollowBiomes.BIOME_DEFS[lvl]
	var _eff_quota := mini(Array(_bdef0.get("mobs", [])).size(), max_active_enemies - 1) + (2 if lvl == 1 and not wagon_saved else 0)
	if level_progress.has(lvl) and not bool(level_progress[lvl].get("completed", false)):
		level_progress[lvl]["quota"] = _eff_quota
		level_progress[lvl]["kills"] = 0
	world_ref.biomes.set_active_biome(lvl)
	var bdef: Dictionary = HollowBiomes.BIOME_DEFS[lvl]
	var spawn_pt: Vector3 = bdef["spawn"]
	player_ref.global_position = spawn_pt
	player_ref.velocity = Vector3.ZERO
	player_ref.yaw = 0.0
	player_ref.pitch = -0.18
	player_ref.first_person = false # Strict full 3D OTS camera everywhere!

	# Spawn distinct biome regular monster roster (each driven by BeehaveTree + shared Action Token Pool!)
	var mob_list: Array = bdef.get("mobs", [])
	var spawned := 0
	for i in mob_list.size():
		if spawned >= max_active_enemies - 1:
			break
		var mcfg: Dictionary = mob_list[i]
		var tm := HollowTacticalAI.TacticalMonster.new()
		tm.name = "L%d_%s_%d" % [lvl, String(mcfg["kind"]), i + 1]
		tm.configure(String(mcfg["kind"]), String(mcfg["arch"]), lvl, mcfg["pos"], false, player_ref, survival_ref, world_ref)
		tm.defeated.connect(_on_tactical_monster_defeated)
		add_child(tm)
		biome_monsters.append(tm)
		spawned += 1

	# Level 1 Shadow Fern Trail Wagon Ambush right along the dark forest dirt road!
	if lvl == 1 and not wagon_saved:
		var wpos: Vector3 = bdef.get("wagon_pos", Vector3(8.5, 0.0, -238.0))
		biome_wagon = ExpeditionSupplyWagon.new()
		biome_wagon.name = "ShadowFernSupplyWagon"
		biome_wagon.position = wpos
		biome_wagon.player_ref = player_ref
		biome_wagon.exp_ref = self
		add_child(biome_wagon)
		for ai in 2:
			var ab := HollowTacticalAI.TacticalMonster.new()
			ab.name = "L1_WagonAmbushBarkhound_%d" % (ai + 1)
			ab.configure("skullhorn_satyr", "pack_hunter", 1, wpos + Vector3(-2.6 if ai == 0 else 2.6, 0.25, 1.8), true, player_ref, survival_ref, world_ref)
			ab.defeated.connect(_on_tactical_monster_defeated)
			add_child(ab)
			biome_monsters.append(ab)
			biome_wagon.ambush_beasts.append(ab)

	# Boss stays gated until the regular pack is cleared (see _maybe_spawn_biome_boss).
	_maybe_spawn_biome_boss()

	_emit_quest_state()
	return {"ok": true, "level": lvl, "name": String(bdef["name"]), "biome": bdef}

func return_to_city_hub() -> Dictionary:
	_clear_biome_encounter()
	current_level = 0
	active_biome_level = 0
	if world_ref != null and world_ref.biomes != null:
		world_ref.biomes.set_active_biome(0)
	if player_ref != null:
		player_ref.global_position = Vector3(0.0, 0.25, 12.5)
		player_ref.velocity = Vector3.ZERO
		player_ref.yaw = 0.0
		player_ref.pitch = -0.16
		player_ref.first_person = false
	_emit_quest_state()
	return {"ok": true, "message": "Returned to the Expanded Revived City Hub!"}

## Single completion path: full clear + boss down (+ L1 wagon) completes the
## level, persists the flag and unlocks the next gate — whichever order the
## player finishes the conditions in (wagon escort may come after the boss).
func _finalize_biome_completion(lvl: int) -> void:
	var lp: Dictionary = level_progress.get(lvl, {})
	if bool(lp.get("completed", false)):
		return
	if int(lp.get("kills", 0)) >= int(lp.get("quota", 8)) and bool(lp.get("boss_defeated", false)) and (lvl != 1 or wagon_saved):
		lp["completed"] = true
		level_progress[lvl] = lp
		if HollowWorldState.complete_level(lvl):
			level_completed.emit(lvl)
			if lvl < 5:
				level_unlocked.emit(lvl + 1)
				HollowAudio.play("quest_complete", -2.0, 1.1)

func _on_tactical_monster_defeated(m: HollowTacticalAI.TacticalMonster) -> void:
	if m == null or not is_instance_valid(m):
		return
	var lvl := m.level_idx
	var pos := m.global_position
	var night_mult := 2 if HollowWorldState.is_night else 1
	var lp: Dictionary = level_progress.get(lvl, {"kills": 0, "quota": 8, "wagon_saved": true, "boss_defeated": false, "completed": false})

	if m.is_boss:
		if m == biome_boss:
			biome_boss = null
		lp["boss_defeated"] = true
		HollowWorldState.set_flag("l%d_boss_done" % lvl, true)
		if lvl == 1:
			boss_defeated = true
		_boss_bar_shown = false
		boss_bar_updated.emit(false, "", 0.0, 1.0)
		_spawn_loot_beam(pos + Vector3(-1.3, 0.0, 0.0), "gold", (90 + lvl * 25) * night_mult, (140 + lvl * 35) * night_mult)
		_spawn_loot_beam(pos + Vector3(1.3, 0.0, 0.0), "potion", 2 * night_mult, 0)
	else:
		lp["kills"] = int(lp.get("kills", 0)) + 1
		if lvl == 1:
			kills_count += 1
		if int(lp["kills"]) >= int(lp.get("quota", 8)):
			HollowWorldState.set_flag("l%d_kills_done" % lvl, true)
		_spawn_loot_beam(pos, "gold", (20 + lvl * 6) * night_mult, (28 + lvl * 8) * night_mult)
		if int(lp["kills"]) % 2 == 0 or HollowWorldState.is_night:
			_spawn_loot_beam(pos + Vector3(0.95, 0.0, 0.45), "potion", 1, 0)

	if biome_wagon != null and is_instance_valid(biome_wagon):
		biome_wagon.refresh_ambush_state()

	level_progress[lvl] = lp
	# Clearing the last regular monster opens the boss gate.
	if not m.is_boss:
		_maybe_spawn_biome_boss()
	# Boss kill + full clear completes the level and unlocks the next gate.
	_finalize_biome_completion(lvl)
	if lvl == 1:
		_check_level_1_completion()
	_emit_quest_state()

func handle_captain_talk() -> Dictionary:
	expedition_started = true
	_emit_quest_state()
	if level_1_done:
		return {
			"ok": true,
			"inspect": true,
			"title": "CITY CAPTAIN — LEVEL 1 COMPLETE!",
			"body": "Outstanding work, Champion!\n\nYou cleared the Level 1 Expedition, escorted our Supply Wagon across the Stone Bridge, and defeated the Alpha Pack Beast.\n\nTwo new City Gate Guards have been stationed at the North Entrance Archway!",
		}
	return {
		"ok": true,
		"inspect": true,
		"title": "CITY CAPTAIN — LEVEL 1 EXPEDITION",
		"body": "Welcome to the Revived City Hub! Head North through the Wooden Entrance Archway and across the Stone River Bridge.\n\nLEVEL 1 OBJECTIVES:\n• Slay Monsters: %d / %d (Forest & Shallow River)\n• Save the Stranded Supply Wagon: %s\n• Defeat the Alpha Pack Beast Boss: %s\n\nTIP: Toggle Night Mode at the Sun/Moon Shrine or press [T] for 2x Gold & XP!" % [
			mini(kills_count, KILL_QUOTA), KILL_QUOTA,
			"DONE" if wagon_saved else "Ambushed east of North Bridge",
			"DONE" if boss_defeated else "Northern Clearing past Bridge",
		],
	}

func get_quest_state() -> Dictionary:
	var levels_info := {}
	for lvl in range(1, 6):
		var lp_i: Dictionary = level_progress.get(lvl, {})
		var bdef_i: Dictionary = HollowBiomes.BIOME_DEFS[lvl]
		levels_info[lvl] = {
			"name": String(bdef_i.get("name", "Level %d" % lvl)),
			"short": String(bdef_i.get("short", "")),
			"boss_name": String(bdef_i.get("boss_name", "")),
			"boss_kind": String(bdef_i.get("boss_kind", "")),
			"unlocked": HollowWorldState.is_level_unlocked(lvl) or bool(lp_i.get("completed", false)),
			"completed": HollowWorldState.is_level_completed(lvl) or bool(lp_i.get("completed", false)),
			"kills": int(lp_i.get("kills", 0)),
			"quota": int(lp_i.get("quota", 8)),
			"boss_defeated": bool(lp_i.get("boss_defeated", false)),
		}
		if lvl == 1:
			# Level 1 is the default built world, not the streamed Shadow Fern biome.
			levels_info[lvl]["name"] = "Level 1: The Forgotten Valley"
			levels_info[lvl]["short"] = "Default World (City + North Expedition)"
			levels_info[lvl]["boss_name"] = "Alpha Pack Beast"
			levels_info[lvl]["boss_kind"] = "alpha_pack_beast"
			levels_info[lvl]["kills"] = kills_count
			levels_info[lvl]["quota"] = KILL_QUOTA
			levels_info[lvl]["boss_defeated"] = boss_defeated
	var active_lp: Dictionary = level_progress.get(maxi(1, active_biome_level), {})
	var bname := "Revived City Hub (Select Gate L1-L5)" if active_biome_level == 0 else String(HollowBiomes.BIOME_DEFS[active_biome_level]["name"])
	return {
		"started": expedition_started,
		"active_level": active_biome_level,
		"biome_name": bname,
		"kills": int(active_lp.get("kills", kills_count)) if active_biome_level >= 1 else kills_count,
		"quota": int(active_lp.get("quota", KILL_QUOTA)) if active_biome_level >= 1 else KILL_QUOTA,
		"wagon_saved": wagon_saved,
		"boss_defeated": bool(active_lp.get("boss_defeated", boss_defeated)) if active_biome_level >= 1 else boss_defeated,
		"boss_name": String(HollowBiomes.BIOME_DEFS[maxi(1, active_biome_level)]["boss_name"]),
		"completed": bool(active_lp.get("completed", level_1_done)) if active_biome_level >= 1 else level_1_done,
		"level_progress": level_progress,
		"levels": levels_info,
		"boss_spawned": (biome_boss != null and is_instance_valid(biome_boss)) or (alpha_boss != null and is_instance_valid(alpha_boss) and alpha_boss.visible),
		"citizens_saved": citizens_saved,
		"xp": xp_total,
		"is_night": HollowWorldState.is_night,
	}

func _emit_quest_state() -> void:
	quest_updated.emit(get_quest_state())
