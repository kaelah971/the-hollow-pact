class_name RCState
extends RefCounted
## Global runtime state & Step-0 hardware profile loader for Revived City Action-RPG (GDD v2.0 Phase 1).

static var perf_profile: Dictionary = {
	"tier": "LOW",
	"target_fps": 60,
	"max_active_zone_size_meters": 500,
	"use_zone_chunk_streaming": true,
	"max_simultaneous_enemies": 12,
	"max_foliage_instances": 450,
}

# Player & Combat State
static var hp: float = 100.0
static var max_hp: float = 100.0
static var stamina: float = 100.0
static var max_stamina: float = 100.0
static var potions: int = 3
static var coins: int = 0
static var xp: int = 0
static var sword_tier: int = 1
static var battle_focus_timer: float = 0.0
static var empowered_next_hit: bool = false

# World Mode & Level 1 Quest Progression
static var current_level: int = 1
static var is_night: bool = false
static var quest_started: bool = false
static var kills: int = 0
static var kill_quota: int = 12
static var wagon_ambush_slain: int = 0
static var wagon_ambush_total: int = 2
static var wagon_rescued: bool = false
static var boss_defeated: bool = false
static var level_complete: bool = false
static var city_guards_unlocked: bool = false

# Active ground telegraphs for Perfect Dodge detection (Array of Dictionaries)
static var active_telegraphs: Array = []

static func load_performance_profile() -> Dictionary:
	var path := "res://performance_profile.json"
	if FileAccess.file_exists(path):
		var txt := FileAccess.get_file_as_string(path)
		var parsed = JSON.parse_string(txt)
		if parsed is Dictionary:
			perf_profile = parsed
	return perf_profile

static func reset() -> void:
	load_performance_profile()
	hp = 100.0
	max_hp = 100.0
	stamina = 100.0
	max_stamina = 100.0
	potions = 3
	coins = 0
	xp = 0
	sword_tier = 1
	battle_focus_timer = 0.0
	empowered_next_hit = false
	current_level = 1
	is_night = false
	quest_started = false
	kills = 0
	kill_quota = 12
	wagon_ambush_slain = 0
	wagon_ambush_total = 2
	wagon_rescued = false
	boss_defeated = false
	level_complete = false
	city_guards_unlocked = false
	active_telegraphs.clear()

static func get_sword_damage() -> float:
	var base := 22.0 + float(sword_tier - 1) * 10.0
	if battle_focus_timer > 0.0:
		base *= 1.45
	return base

static func get_sword_tier_name() -> String:
	match sword_tier:
		1: return "Iron Protector Blade (T1)"
		2: return "Tempered Steel Blade (T2)"
		_: return "Sunforged Captain's Blade (T3)"

static func get_loot_multiplier() -> int:
	return 2 if is_night else 1

static func get_max_simultaneous_enemies() -> int:
	return clampi(int(perf_profile.get("max_simultaneous_enemies", 12)), 6, 20)

static func get_max_foliage() -> int:
	return clampi(int(perf_profile.get("max_foliage_instances", 450)), 80, 1200)

static func check_level1_completion() -> bool:
	if not level_complete and quest_started and kills >= kill_quota and wagon_rescued and boss_defeated:
		level_complete = true
		city_guards_unlocked = true
		xp += 250 * get_loot_multiplier()
		coins += 100 * get_loot_multiplier()
		return true
	return false
