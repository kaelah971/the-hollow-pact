class_name HollowSave
extends RefCounted
## Persistent Save/Load & User Settings Manager for The Hollow Pact.
## Saves cleanly to user://hollow_pact_save.json (works on Windows Desktop & HTML5/WebGL IndexedDB).

const SAVE_PATH := "user://hollow_pact_save.json"
const SETTINGS_PATH := "user://hollow_pact_settings.json"

static var mouse_sensitivity: float = 0.0028
static var master_volume: float = 1.0      # 0.0 .. 1.0
static var camera_fov: float = 72.0        # 60 .. 95
static var judge_preview_mode: bool = false # Enables T (+4h) & F8 (Lift Curse) preview shortcuts

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func get_save_summary() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	return {
		"day": int(d.get("day_number", 1)),
		"time": float(d.get("time_of_day", 8.0)),
		"money": int(d.get("money", 0)),
		"relics": int(d.get("relics_placed", 0)),
		"transformed": bool(d.get("world_transformed", false)),
	}

static func save_game(player: HollowPlayer) -> bool:
	var ppos := player.global_position if player != null else HollowWorldState.last_bed_pos
	var pyaw := player.yaw if player != null else 0.0
	var ppitch := player.pitch if player != null else 0.0
	var data := {
		"version": 1,
		"time_of_day": HollowWorldState.time_of_day,
		"day_number": HollowWorldState.day_number,
		"is_night": HollowWorldState.is_night,
		"relics_placed": HollowWorldState.relics_placed,
		"world_transformed": HollowWorldState.world_transformed,
		"npc_saved_flags": HollowWorldState.npc_saved_flags.duplicate(true),
		"flags": HollowWorldState.flags.duplicate(true),
		"inventory": HollowWorldState.inventory.duplicate(true),
		"collected_ids": HollowWorldState.collected_ids.duplicate(true),
		"hp": HollowWorldState.hp,
		"max_hp": HollowWorldState.max_hp,
		"hunger": HollowWorldState.hunger,
		"stamina": HollowWorldState.stamina,
		"max_stamina": HollowWorldState.max_stamina,
		"fatigue": HollowWorldState.fatigue,
		"money": HollowWorldState.money,
		"equipped_weapon": HollowWorldState.equipped_weapon,
		"price_multiplier": HollowWorldState.price_multiplier,
		"last_bed_pos": [HollowWorldState.last_bed_pos.x, HollowWorldState.last_bed_pos.y, HollowWorldState.last_bed_pos.z],
		"fish_caught_count": HollowWorldState.fish_caught_count,
		"beasts_hunted_count": HollowWorldState.beasts_hunted_count,
		"shifts_completed_count": HollowWorldState.shifts_completed_count,
		"player_pos": [ppos.x, ppos.y, ppos.z],
		"player_yaw": pyaw,
		"player_pitch": ppitch,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true

static func load_game(game: HollowGame) -> bool:
	if not has_save() or game == null:
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed

	HollowWorldState.reset()
	HollowWorldState.time_of_day = float(d.get("time_of_day", 8.0))
	HollowWorldState.day_number = int(d.get("day_number", 1))
	HollowWorldState.is_night = bool(d.get("is_night", false))
	HollowWorldState.relics_placed = int(d.get("relics_placed", 0))
	HollowWorldState.world_transformed = bool(d.get("world_transformed", false))
	if d.get("npc_saved_flags") is Dictionary:
		HollowWorldState.npc_saved_flags = (d["npc_saved_flags"] as Dictionary).duplicate(true)
	if d.get("flags") is Dictionary:
		HollowWorldState.flags = (d["flags"] as Dictionary).duplicate(true)
	if d.get("inventory") is Dictionary:
		HollowWorldState.inventory = (d["inventory"] as Dictionary).duplicate(true)
	if d.get("collected_ids") is Dictionary:
		HollowWorldState.collected_ids = (d["collected_ids"] as Dictionary).duplicate(true)
	HollowWorldState.hp = float(d.get("hp", 100.0))
	HollowWorldState.max_hp = float(d.get("max_hp", 100.0))
	HollowWorldState.hunger = float(d.get("hunger", 100.0))
	HollowWorldState.stamina = float(d.get("stamina", 100.0))
	HollowWorldState.max_stamina = float(d.get("max_stamina", 100.0))
	HollowWorldState.fatigue = float(d.get("fatigue", 10.0))
	HollowWorldState.money = int(d.get("money", 0))
	HollowWorldState.equipped_weapon = String(d.get("equipped_weapon", "fists"))
	HollowWorldState.price_multiplier = float(d.get("price_multiplier", 1.0))
	HollowWorldState.fish_caught_count = int(d.get("fish_caught_count", 0))
	HollowWorldState.beasts_hunted_count = int(d.get("beasts_hunted_count", 0))
	HollowWorldState.shifts_completed_count = int(d.get("shifts_completed_count", 0))

	var bp = d.get("last_bed_pos", [0.0, 0.5, 22.0])
	if bp is Array and bp.size() == 3:
		HollowWorldState.last_bed_pos = Vector3(float(bp[0]), float(bp[1]), float(bp[2]))

	# Restore player position & facing
	if game.player != null:
		var pp = d.get("player_pos", [0.0, 0.5, 22.0])
		if pp is Array and pp.size() == 3:
			game.player.global_position = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
		game.player.yaw = float(d.get("player_yaw", 0.0))
		game.player.pitch = float(d.get("player_pitch", 0.0))
		game.player.velocity = Vector3.ZERO

	# Hide already-collected pickups cleanly
	for node in game.get_tree().get_nodes_in_group(Interactable.GROUP_NAME):
		if node is InteractablePickup:
			var pk := node as InteractablePickup
			if not pk.interaction_id.is_empty() and HollowWorldState.collected_ids.has(pk.interaction_id):
				pk.picked_up = true
				pk.interaction_enabled = false
				pk.visible = false

	# Sync Tower curse relief / full world transformation state
	if game.finale_manager != null:
		if HollowWorldState.world_transformed:
			game.finale_manager.trigger_world_transformation(true)
			if game.hud != null:
				game.hud.close_all_modals(false)
		elif HollowWorldState.relics_placed > 0:
			game.finale_manager.apply_partial_relief(HollowWorldState.relics_placed)

	if game.day_night != null:
		game.day_night.apply_now()
	if game.quest_manager != null:
		game.quest_manager.evaluate(true)
	if game.npc_roster != null:
		game.npc_roster.sync_story_states()
	return true

static func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"mouse_sensitivity": mouse_sensitivity,
		"master_volume": master_volume,
		"camera_fov": camera_fov,
		"judge_preview_mode": judge_preview_mode,
	}))
	f.close()

static func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		mouse_sensitivity = clampf(float(parsed.get("mouse_sensitivity", 0.0028)), 0.0008, 0.0080)
		master_volume = clampf(float(parsed.get("master_volume", 1.0)), 0.0, 1.0)
		camera_fov = clampf(float(parsed.get("camera_fov", 72.0)), 58.0, 96.0)
		judge_preview_mode = bool(parsed.get("judge_preview_mode", false))

static func apply_settings(player: HollowPlayer = null) -> void:
	var db := linear_to_db(maxf(0.0001, master_volume)) if master_volume > 0.01 else -80.0
	AudioServer.set_bus_volume_db(0, db)
	if player != null:
		player.mouse_sens = mouse_sensitivity
		if player._camera != null:
			player._camera.fov = camera_fov
