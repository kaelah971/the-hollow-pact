class_name HollowWorldState
extends RefCounted
## Centralized global world state for The Hollow Pact (GDD Section 10.2).
## Static state survives scene transitions and keeps all milestones decoupled.

# --- Time & World Progression (GDD 10.2) ---
static var time_of_day: float = 8.0          # 0.0 to 24.0 (starts at 08:00 morning)
static var day_number: int = 1
static var is_night: bool = false            # true when time_of_day >= 20.0 or < 6.0
static var relics_placed: int = 0            # 0 to 3
static var world_transformed: bool = false
static var npc_saved_flags: Dictionary = {}  # dict<string, bool>

# --- Quest, World & Discovery Flags ---
static var flags: Dictionary = {}            # arbitrary story/unlock/inspection flags
static var inventory: Dictionary = {}        # item_id -> count (int)
static var collected_ids: Dictionary = {}    # interaction_id -> true (prevent re-pickup)

# --- Player Survival & Economy Hooks (GDD Section 4.1) ---
static var hp: float = 100.0
static var max_hp: float = 100.0
static var hunger: float = 100.0
static var stamina: float = 100.0
static var max_stamina: float = 100.0
static var fatigue: float = 10.0             # 0..100 (higher = more tired)
static var money: int = 0
static var equipped_weapon: String = "fists" # "fists" (15 dmg), "hunting_knife" (28), "iron_blade" (48)
static var price_multiplier: float = 1.0     # Escalates in MQ2 / discounted by rescued NPCs
static var last_bed_pos: Vector3 = Vector3(0.0, 0.5, 22.0)

# --- Job & Activity Counters (Used by Quest Gating in Milestone 3) ---
static var fish_caught_count: int = 0
static var beasts_hunted_count: int = 0
static var shifts_completed_count: int = 0
static var active_job_title: String = ""
static var active_job_hint: String = ""

static func reset() -> void:
	time_of_day = 8.0
	day_number = 1
	is_night = false
	relics_placed = 0
	world_transformed = false
	npc_saved_flags = {}
	flags = {}
	inventory = {}
	collected_ids = {}
	hp = 100.0
	max_hp = 100.0
	hunger = 100.0
	stamina = 100.0
	max_stamina = 100.0
	fatigue = 10.0
	money = 0
	equipped_weapon = "fists"
	price_multiplier = 1.0
	last_bed_pos = Vector3(0.0, 0.5, 22.0)
	fish_caught_count = 0
	beasts_hunted_count = 0
	shifts_completed_count = 0
	active_job_title = ""
	active_job_hint = ""

static func set_flag(flag_name: String, value: bool = true) -> void:
	flags[flag_name] = value

static func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))

# --- Expedition Level Progression (5 levels, sequential unlock) ---
# Level 1 is always open. Level N (2..5) opens only when level N-1 is completed
# (all its monsters cleared, then its boss defeated). Flags persist in the save.
static func level_completed_flag(lvl: int) -> String:
	return "level_%d_completed" % lvl

static func is_level_completed(lvl: int) -> bool:
	return has_flag(level_completed_flag(lvl))

static func is_level_unlocked(lvl: int) -> bool:
	if lvl <= 1:
		return true
	if lvl > 5:
		return false
	return is_level_completed(lvl - 1)

static func complete_level(lvl: int) -> bool:
	# Returns true only on the first completion (when the next level unlocks).
	var first := not is_level_completed(lvl)
	set_flag(level_completed_flag(lvl), true)
	if lvl >= 1 and lvl < 5:
		set_flag("level_%d_unlocked" % (lvl + 1), true)
	return first

static func max_unlocked_level() -> int:
	var m := 1
	for lvl in range(2, 6):
		if is_level_unlocked(lvl):
			m = lvl
	return m

static func add_item(item_id: String, amount: int = 1) -> void:
	if item_id.is_empty() or amount <= 0:
		return
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount

static func has_item(item_id: String, amount: int = 1) -> bool:
	return int(inventory.get(item_id, 0)) >= amount

static func remove_item(item_id: String, amount: int = 1) -> bool:
	if not has_item(item_id, amount):
		return false
	var next_count := int(inventory.get(item_id, 0)) - amount
	if next_count <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = next_count
	return true

static func total_item_count() -> int:
	var total := 0
	for k in inventory:
		total += int(inventory[k])
	return total

static func get_effective_max_stamina() -> float:
	# GDD Section 4.1: Hunger below 25 reduces Max Stamina by 50%.
	return max_stamina * 0.5 if hunger < 25.0 else max_stamina

static func is_exhausted() -> bool:
	# GDD Section 4.1: Fatigue above 80 triggers blur/vignette and slower speed.
	return fatigue > 80.0

static func is_starving() -> bool:
	return hunger <= 0.01

static func get_weapon_damage() -> float:
	var d := HollowItems.get_def(equipped_weapon)
	return float(d.get("damage", 15.0))

static func get_weapon_range() -> float:
	var d := HollowItems.get_def(equipped_weapon)
	return float(d.get("range", 2.4))

static func get_weapon_name() -> String:
	if equipped_weapon == "fists":
		return "Unarmed (15 dmg)"
	return "%s (%d dmg)" % [HollowItems.item_name(equipped_weapon), int(get_weapon_damage())]

static func add_money(amount: int) -> void:
	money = maxi(0, money + amount)

static func spend_money(amount: int) -> bool:
	if amount < 0 or money < amount:
		return false
	money -= amount
	return true

static func equip_best_weapon() -> void:
	if has_item("iron_blade"):
		equipped_weapon = "iron_blade"
	elif has_item("hunting_knife"):
		equipped_weapon = "hunting_knife"
	else:
		equipped_weapon = "fists"

static func advance_time(hours: float) -> void:
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		day_number += 1
	is_night = (time_of_day >= 20.0 or time_of_day < 6.0)

static func format_clock() -> String:
	var h := int(floor(time_of_day)) % 24
	var m := int(floor((time_of_day - floor(time_of_day)) * 60.0)) % 60
	return "Day %d  %02d:%02d (%s)" % [day_number, h, m, "Night" if is_night else "Day"]
