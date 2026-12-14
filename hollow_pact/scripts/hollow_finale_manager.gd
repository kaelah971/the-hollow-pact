class_name HollowFinaleManager
extends Node
## Manages Relic 1-3 progressive world relief, MQ4 Tower Finale Siege (rallied rescued allies +
## multi-threat wave + Dragon boss), and real-time World Transformation (GDD Sections 1, 6, 9, 11).

signal partial_relief_applied(relics_placed: int, message: String)
signal siege_started(allies_rallied: int, message: String)
signal siege_cleared(message: String)
signal world_transformed_completed(summary: Dictionary)

var siege_active: bool = false
var siege_monsters: Array = []
var rallied_allies: Array = []

var _world: HollowWorldBuilder
var _player: HollowPlayer
var _day_night: HollowDayNight
var _spawner: HollowMonsterSpawner
var _roster: HollowNPCRoster
var _ally_assist_timer: float = 0.0
var _transform_progress: float = 0.0
var _transforming: bool = false

# Cursed (Souls-like abandoned dark fantasy) -> Restored (BotW radiant sunlit paradise)!
const CURSED_GROUND := Color(0.58, 0.56, 0.50)
const RESTORED_GROUND := Color(0.98, 1.00, 0.88)
const CURSED_HILL := Color(0.42, 0.44, 0.43)
const RESTORED_HILL := Color(0.98, 1.00, 0.94)
const CURSED_WATER := Color(0.14, 0.17, 0.16, 0.90)
const RESTORED_WATER := Color(0.20, 0.70, 0.92, 0.82)
const CURSED_FOLIAGE := Color(0.18, 0.17, 0.14)
const RESTORED_FOLIAGE := Color(0.32, 0.74, 0.24)
const CURSED_TRACK := Color(0.46, 0.42, 0.36)
const RESTORED_TRACK := Color(0.98, 0.94, 0.84)
const CURSED_TOWER := Color(0.44, 0.45, 0.44)
const RESTORED_TOWER := Color(1.00, 0.98, 0.90)

func setup(
	world: HollowWorldBuilder,
	player: HollowPlayer,
	day_night: HollowDayNight,
	spawner: HollowMonsterSpawner,
	roster: HollowNPCRoster
) -> void:
	_world = world
	_player = player
	_day_night = day_night
	_spawner = spawner
	_roster = roster

func on_relic_placed(pedestal_index: int) -> void:
	var count := HollowWorldState.relics_placed
	var ped_pos := Vector3(0.0, HollowWorldBuilder.TOWER_PLATEAU_Y, -110.0)
	if count == 1:
		_apply_visual_blend(0.28)
		HollowVFX.spawn_relic_burst(ped_pos + Vector3(-3.0, 0.0, 0.0))
		partial_relief_applied.emit(1, "Relic 1 placed! Fog thins near The Tower—but the curse stirs across the valley.")
	elif count == 2:
		_apply_visual_blend(0.58)
		HollowVFX.spawn_relic_burst(ped_pos)
		partial_relief_applied.emit(2, "Relic 2 placed! Sunlight pierces the mist—one final Relic remains on the Dragon's ridge.")
	elif count >= 3:
		trigger_world_transformation()

func apply_partial_relief(relic_count: int) -> void:
	if relic_count == 1:
		_apply_visual_blend(0.28)
	elif relic_count == 2:
		_apply_visual_blend(0.58)
	elif relic_count >= 3:
		trigger_world_transformation(true)

func start_tower_siege() -> Dictionary:
	if siege_active or HollowWorldState.has_flag("tower_siege_cleared"):
		return {"ok": false, "message": "Siege already active or cleared."}

	siege_active = true
	siege_monsters.clear()
	rallied_allies.clear()

	# 1. Rally every rescued NPC (and allied Trader) to the Tower Courtyard!
	var ally_slots := [
		Vector3(-8.5, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.1, -106.0),
		Vector3(8.5, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.1, -106.0),
		Vector3(-11.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.1, -112.0),
		Vector3(11.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.1, -112.0),
		Vector3(0.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.1, -102.0),
	]
	var slot_i := 0
	for nid in HollowWorldState.npc_saved_flags.keys():
		if bool(HollowWorldState.npc_saved_flags[nid]):
			var npc: HollowNPC = _roster.get_npc(String(nid))
			if npc != null:
				npc.global_position = ally_slots[slot_i % ally_slots.size()]
				slot_i += 1
				rallied_allies.append(npc)

	if HollowWorldState.has_flag("trader_allied"):
		var tr: HollowNPC = _roster.get_npc("npc_trader")
		if tr != null and not rallied_allies.has(tr):
			tr.global_position = ally_slots[slot_i % ally_slots.size()]
			rallied_allies.append(tr)

	# Rally blessing: restore player HP/Stamina proportional to saved allies
	HollowWorldState.hp = HollowWorldState.max_hp
	HollowWorldState.stamina = HollowWorldState.get_effective_max_stamina()

	# 2. Spawn Finale Siege Wave: Zombies, Werewolf, Vampire + Dragon Siege Mode
	var wave_defs := [
		{"kind": "zombie",   "pos": Vector3(-7.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.2, -103.0)},
		{"kind": "zombie",   "pos": Vector3(7.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.2, -103.0)},
		{"kind": "werewolf", "pos": Vector3(-9.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.2, -115.0)},
		{"kind": "vampire",  "pos": Vector3(9.0, HollowWorldBuilder.TOWER_PLATEAU_Y + 0.2, -115.0)},
	]
	for wd in wave_defs:
		var m := _spawner._add_monster(String(wd["kind"]), "quest", wd["pos"], 8.0, "tower_siege")
		m.force_active = true
		m._sync_active_visibility()
		siege_monsters.append(m)

	if _spawner.dragon != null:
		_spawner.dragon.set_siege_mode(true)

	var msg := "TOWER FINALE SIEGE! %d rescued allies rallied to your side! Defeat the raiders and drive off the Dragon!" % rallied_allies.size()
	siege_started.emit(rallied_allies.size(), msg)
	return {"ok": true, "allies": rallied_allies.size(), "message": msg}

func get_siege_remaining_ground() -> int:
	var n := 0
	for m in siege_monsters:
		if is_instance_valid(m) and not (m as HollowMonster).is_dead:
			n += 1
	return n

func get_siege_banner_text() -> String:
	if not siege_active:
		return ""
	var g_left := get_siege_remaining_ground()
	var d_hp := int(ceil(_spawner.dragon.hp)) if (_spawner.dragon != null and not _spawner.dragon.is_dead) else 0
	return "TOWER SIEGE — Raiders Left: %d  |  Dragon HP: %d  |  Rallied Allies: %d" % [g_left, d_hp, rallied_allies.size()]

func _physics_process(delta: float) -> void:
	if siege_active:
		# Rallied allies actively help weaken siege enemies & the Dragon!
		if not rallied_allies.is_empty():
			_ally_assist_timer -= delta
			if _ally_assist_timer <= 0.0:
				_ally_assist_timer = 2.2
				var ally_dmg := 10.0 * float(rallied_allies.size())
				var hit_ground := false
				for m in siege_monsters:
					if is_instance_valid(m) and not (m as HollowMonster).is_dead:
						(m as HollowMonster).apply_damage(ally_dmg)
						hit_ground = true
						break
				if not hit_ground and _spawner.dragon != null and not _spawner.dragon.is_dead:
					_spawner.dragon.apply_damage(ally_dmg)

		var ground_left := get_siege_remaining_ground()
		var dragon_down := _spawner.dragon == null or _spawner.dragon.is_dead
		if ground_left == 0 and dragon_down:
			_complete_siege()

	if _transforming:
		_transform_progress = minf(1.0, _transform_progress + delta * 0.55)
		_apply_visual_blend(_transform_progress)
		if _transform_progress >= 1.0:
			_transforming = false

func _complete_siege() -> void:
	siege_active = false
	HollowWorldState.set_flag("tower_siege_cleared", true)
	var msg := "The Tower Siege is broken! Place Relic Ornament 3 on Pedestal 3 to shatter the curse!"
	siege_cleared.emit(msg)

func trigger_world_transformation(instant: bool = false) -> Dictionary:
	HollowWorldState.world_transformed = true
	HollowWorldState.relics_placed = 3
	HollowWorldState.time_of_day = 10.5
	HollowWorldState.is_night = false

	# Clear all remaining monsters and threats across the valley
	if _spawner != null:
		_spawner.clear_all_for_transformation()

	# Real-time World Transformation: swap cursed/dead forest trees to restored lush canopies!
	if _world != null and _world.has_method("swap_forest_to_lush"):
		_world.swap_forest_to_lush()
	# Launch massive golden-emerald purification shockwave & sky beam from The Tower!
	HollowVFX.spawn_world_transformation_wave(Vector3(0.0, HollowWorldBuilder.TOWER_PLATEAU_Y, -116.0))

	# Gather surviving & saved NPCs to celebrate in the restored valley
	if _roster != null:
		_roster.sync_story_states()

	if instant:
		_transform_progress = 1.0
		_transforming = false
		_apply_visual_blend(1.0)
	else:
		_transform_progress = maxf(_transform_progress, 0.65)
		_transforming = true
		_apply_visual_blend(_transform_progress)

	if _day_night != null:
		_day_night.curse_relief = 1.0
		_day_night.apply_now()

	var saved_count := 0
	for k in HollowWorldState.npc_saved_flags:
		if bool(HollowWorldState.npc_saved_flags[k]):
			saved_count += 1

	var summary := {
		"days": HollowWorldState.day_number,
		"saved_npcs": saved_count,
		"fish_caught": HollowWorldState.fish_caught_count,
		"beasts_hunted": HollowWorldState.beasts_hunted_count,
		"shifts_worked": HollowWorldState.shifts_completed_count,
		"money": HollowWorldState.money,
		"trader_allied": HollowWorldState.has_flag("trader_allied"),
	}
	world_transformed_completed.emit(summary)
	return summary

func _apply_visual_blend(ratio: float) -> void:
	var t := clampf(ratio, 0.0, 1.0)
	if _day_night != null:
		_day_night.curse_relief = t
		_day_night.apply_now()
	if _world == null:
		return
	if _world.ground_mat != null:
		_world.ground_mat.albedo_color = CURSED_GROUND.lerp(RESTORED_GROUND, t)
	if _world.hill_mat != null:
		_world.hill_mat.albedo_color = CURSED_HILL.lerp(RESTORED_HILL, t)
	if _world.water_mat != null:
		_world.water_mat.albedo_color = CURSED_WATER.lerp(RESTORED_WATER, t)
	if _world.foliage_mat != null:
		_world.foliage_mat.albedo_color = CURSED_FOLIAGE.lerp(RESTORED_FOLIAGE, t)
	if _world.track_mat != null:
		_world.track_mat.albedo_color = CURSED_TRACK.lerp(RESTORED_TRACK, t)
	if _world.tower_mat != null:
		_world.tower_mat.albedo_color = CURSED_TOWER.lerp(RESTORED_TOWER, t)
	if _world.tower_model_root != null:
		HollowVisuals.tint_model(_world.tower_model_root, Color(0.46, 0.47, 0.48).lerp(Color(1.0, 0.99, 0.94), t))
	if _world.mountain_model_root != null:
		HollowVisuals.tint_model(_world.mountain_model_root, Color(0.50, 0.51, 0.50).lerp(Color(1.0, 1.0, 1.0), t))
	if _world.windmill_model_root != null:
		HollowVisuals.tint_model(_world.windmill_model_root, Color(0.48, 0.47, 0.45).lerp(Color(1.0, 0.98, 0.94), t))
	if _world.bridge_model_root != null:
		HollowVisuals.tint_model(_world.bridge_model_root, Color(0.54, 0.55, 0.53).lerp(Color(1.0, 0.98, 0.94), t))
	if _world.grass_shader_mat != null:
		_world.grass_shader_mat.set_shader_parameter("base_color", Color(0.09, 0.08, 0.06).lerp(Color(0.22, 0.42, 0.12), t))
		_world.grass_shader_mat.set_shader_parameter("tip_color", Color(0.38, 0.34, 0.25).lerp(Color(0.62, 0.82, 0.22), t))
		_world.grass_shader_mat.set_shader_parameter("gust_highlight", Color(0.48, 0.43, 0.32).lerp(Color(0.78, 0.88, 0.30), t))
	for wmat in [_world.river_shader_mat, _world.upper_stream_mat, _world.plunge_pool_mat, _world.swamp_shader_mat]:
		if wmat != null:
			# Natural photoreal alpine emerald-olive shallows & deep glassy river teal (never cartoon cyan!)
			wmat.set_shader_parameter("shallow_color", Color(0.10, 0.13, 0.09, 0.44).lerp(Color(0.09, 0.25, 0.22, 0.42), t))
			wmat.set_shader_parameter("deep_color", Color(0.025, 0.045, 0.045, 0.88).lerp(Color(0.02, 0.11, 0.14, 0.86), t))
			wmat.set_shader_parameter("sky_reflect_col", Color(0.42, 0.45, 0.48).lerp(Color(0.50, 0.76, 0.90), t))
			wmat.set_shader_parameter("foam_color", Color(0.74, 0.78, 0.78, 0.85).lerp(Color(0.92, 0.96, 0.98, 0.92), t))
	for wf in [_world.waterfall_shader_mat, _world.waterfall_veil_mat]:
		if wf != null:
			wf.set_shader_parameter("water_tint", Color(0.15, 0.21, 0.23, 0.88).lerp(Color(0.12, 0.48, 0.62, 0.86), t))
			wf.set_shader_parameter("foam_tint", Color(0.76, 0.80, 0.82, 0.94).lerp(Color(0.95, 0.99, 1.0, 0.96), t))
	if _world.plunge_boil_mat != null:
		_world.plunge_boil_mat.set_shader_parameter("foam_color", Color(0.80, 0.85, 0.88, 0.92).lerp(Color(0.95, 0.99, 1.0, 0.95), t))
