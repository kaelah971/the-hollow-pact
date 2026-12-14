class_name HollowSurvival
extends Node
## Survival & Economy Engine (GDD Section 4.1).
## Continuously ticks Hunger, Stamina, Fatigue, starvation HP drain, and downed respawn penalties.
## Handles consuming food/drinks/medical items and cooking raw meat/fish.

signal stat_warning(message: String)
signal player_downed(penalty_message: String)
signal player_damaged(amount: float, source: String)
signal item_used(item_id: String, message: String)

# Rates tuned so every stat noticeably matters in real play without becoming annoying
const GAME_HOURS_PER_REAL_SEC := 1.0 / 30.0   # 1 in-game hour = 30 real seconds (12 min full day)
const HUNGER_DECAY_BASE := 0.24               # ~7 min full -> empty idle
const HUNGER_DECAY_EXERT := 0.55              # faster decay while sprinting / rowing / combat
const FATIGUE_RISE_DAY := 0.20                # steady rise during day
const FATIGUE_RISE_NIGHT := 0.42              # faster rise at night (GDD 4.1)
const STARVATION_HP_DRAIN := 2.4              # HP/sec drain when Hunger == 0
const STAMINA_REGEN_WELL_FED := 20.0          # regen/sec when Hunger >= 50
const STAMINA_REGEN_NORMAL := 14.0            # regen/sec when Hunger 25..50
const STAMINA_REGEN_HUNGRY := 9.0             # regen/sec when Hunger < 25
const STAMINA_SPRINT_COST := 18.0             # per sec while sprinting
const STAMINA_ROW_COST := 11.0                # per sec while rowing boat
const STAMINA_ATTACK_COST := 14.0             # per melee swing
const STAMINA_DODGE_COST := 22.0              # per dodge dash

var player: HollowPlayer
var time_scale: float = 1.0                   # can be accelerated in tests or paused in modals
var paused: bool = false

var _warn_hunger_sent: bool = false
var _warn_starve_sent: bool = false
var _warn_fatigue_sent: bool = false
var _stamina_exhausted_lock: float = 0.0

func _physics_process(delta: float) -> void:
	if paused or player == null:
		return
	tick_survival(delta * time_scale)

func tick_survival(dt: float) -> void:
	if dt <= 0.0:
		return

	# Advance in-game clock gently
	HollowWorldState.advance_time(dt * GAME_HOURS_PER_REAL_SEC)

	var exerting := false
	if player != null:
		exerting = player.is_exerting_stamina()

	# 1. Hunger decay (faster when exerting)
	var hunger_rate := HUNGER_DECAY_EXERT if exerting else HUNGER_DECAY_BASE
	HollowWorldState.hunger = maxf(0.0, HollowWorldState.hunger - hunger_rate * dt)

	# 2. Stamina clamp (GDD 4.1: Hunger < 25 halves Max Stamina) & passive recovery
	var eff_max_stam := HollowWorldState.get_effective_max_stamina()
	if _stamina_exhausted_lock > 0.0:
		_stamina_exhausted_lock = maxf(0.0, _stamina_exhausted_lock - dt)

	if not exerting:
		var regen := STAMINA_REGEN_WELL_FED if HollowWorldState.hunger >= 50.0 else (STAMINA_REGEN_NORMAL if HollowWorldState.hunger >= 25.0 else STAMINA_REGEN_HUNGRY)
		HollowWorldState.stamina = minf(eff_max_stam, HollowWorldState.stamina + regen * dt)
	else:
		HollowWorldState.stamina = minf(eff_max_stam, HollowWorldState.stamina)

	# 3. Fatigue rise (faster at night; oil lantern eases night fatigue slightly)
	var fat_rate := FATIGUE_RISE_NIGHT if HollowWorldState.is_night else FATIGUE_RISE_DAY
	if HollowWorldState.is_night and HollowWorldState.has_item("lantern"):
		fat_rate *= 0.72
	HollowWorldState.fatigue = minf(100.0, HollowWorldState.fatigue + fat_rate * dt)

	# 4. Starvation HP drain at Hunger == 0
	if HollowWorldState.is_starving():
		apply_damage(STARVATION_HP_DRAIN * dt, "starvation", false)

	# 5. One-shot contextual warnings
	if HollowWorldState.hunger < 25.0 and not _warn_hunger_sent:
		_warn_hunger_sent = true
		stat_warning.emit("Hungry! Max Stamina halved until you eat.")
	elif HollowWorldState.hunger >= 30.0:
		_warn_hunger_sent = false

	if HollowWorldState.is_starving() and not _warn_starve_sent:
		_warn_starve_sent = true
		stat_warning.emit("Starving! Health is draining — eat food immediately.")
	elif HollowWorldState.hunger > 5.0:
		_warn_starve_sent = false

	if HollowWorldState.is_exhausted() and not _warn_fatigue_sent:
		_warn_fatigue_sent = true
		stat_warning.emit("Exhausted! Vision blurred & movement slowed — find a bed to sleep.")
	elif HollowWorldState.fatigue <= 70.0:
		_warn_fatigue_sent = false

func can_spend_stamina(min_needed: float = 1.0) -> bool:
	return _stamina_exhausted_lock <= 0.0 and HollowWorldState.stamina >= min_needed

func consume_stamina(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if _stamina_exhausted_lock > 0.0 or HollowWorldState.stamina <= 0.01:
		return false
	HollowWorldState.stamina = maxf(0.0, HollowWorldState.stamina - amount)
	if HollowWorldState.stamina <= 0.01:
		_stamina_exhausted_lock = 1.15
	return true

func apply_damage(amount: float, source: String = "hazard", emit_hit: bool = true) -> void:
	if amount <= 0.0:
		return
	# Dodge Roll Invulnerability Frames (BotW / Souls-like dodge counterplay against combat strikes!)
	if emit_hit and amount < 100.0 and player != null and player.has_method("is_dodge_invulnerable") and player.is_dodge_invulnerable():
		HollowVFX.spawn_hit_impact(player.global_position, 0.0, false, Color(0.58, 0.94, 1.0))
		HollowAudio.play("jump_dodge", -2.0, 1.35)
		stat_warning.emit("PERFECT DODGE!")
		return
	HollowWorldState.hp = maxf(0.0, HollowWorldState.hp - amount)
	if emit_hit:
		player_damaged.emit(amount, source)
	if HollowWorldState.hp <= 0.01:
		_handle_player_downed(source)

func _handle_player_downed(source: String) -> void:
	# GDD 4.1: At HP 0 -> downed/respawns at last slept bed with money/item penalty.
	var lost_money := int(ceil(float(HollowWorldState.money) * 0.25))
	HollowWorldState.money = maxi(0, HollowWorldState.money - lost_money)

	var lost_item_name := ""
	if lost_money == 0:
		# Drop 1 non-relic, non-weapon item if broke
		for item_id in HollowWorldState.inventory.keys():
			var cat := String(HollowItems.get_def(item_id).get("category", ""))
			if cat != "relic" and cat != "weapon" and cat != "gear":
				HollowWorldState.remove_item(item_id, 1)
				lost_item_name = HollowItems.item_name(item_id)
				break

	HollowWorldState.hp = 60.0
	HollowWorldState.hunger = maxf(HollowWorldState.hunger, 40.0)
	HollowWorldState.fatigue = 20.0
	HollowWorldState.stamina = HollowWorldState.get_effective_max_stamina()
	HollowWorldState.advance_time(3.0)

	if player != null:
		if player.current_boat != null:
			player.current_boat.try_disembark(player)
		player.global_position = HollowWorldState.last_bed_pos
		player.velocity = Vector3.ZERO

	var penalty := "Downed by %s! Woke up at last bed." % source
	if lost_money > 0:
		penalty += " Lost $%d." % lost_money
	elif not lost_item_name.is_empty():
		penalty += " Lost 1x %s." % lost_item_name
	player_downed.emit(penalty)

func use_item(item_id: String) -> Dictionary:
	if not HollowWorldState.has_item(item_id):
		return {"ok": false, "message": "You don't have any %s." % HollowItems.item_name(item_id)}
	if not HollowItems.is_consumable(item_id):
		return {"ok": false, "message": "%s cannot be consumed." % HollowItems.item_name(item_id)}

	var def := HollowItems.get_def(item_id)
	HollowWorldState.remove_item(item_id, 1)

	var d_hp := float(def.get("hp", 0.0))
	var d_hun := float(def.get("hunger", 0.0))
	var d_stam := float(def.get("stamina", 0.0))
	var d_fat := float(def.get("fatigue", 0.0))

	HollowWorldState.hp = clampf(HollowWorldState.hp + d_hp, 0.0, HollowWorldState.max_hp)
	HollowWorldState.hunger = clampf(HollowWorldState.hunger + d_hun, 0.0, 100.0)
	HollowWorldState.fatigue = clampf(HollowWorldState.fatigue + d_fat, 0.0, 100.0)
	HollowWorldState.stamina = clampf(HollowWorldState.stamina + d_stam, 0.0, HollowWorldState.get_effective_max_stamina())

	if String(def.get("category", "")) == "food":
		HollowWorldState.set_flag("ate_food", true)
	elif String(def.get("category", "")) == "drink":
		HollowWorldState.set_flag("drank_beverage", true)

	var msg := "Used %s." % HollowItems.item_name(item_id)
	item_used.emit(item_id, msg)
	return {"ok": true, "message": msg}

func quick_use_category(category: String) -> Dictionary:
	for item_id in HollowWorldState.inventory.keys():
		if String(HollowItems.get_def(item_id).get("category", "")) == category:
			return use_item(item_id)
	return {"ok": false, "message": "No %s in backpack." % category}

func cook_raw_food() -> Dictionary:
	# Cooks 1 raw_meat -> cooked_meat or fish -> cooked_fish
	for raw_id in ["raw_meat", "fish_perch", "fish_catfish"]:
		if HollowWorldState.has_item(raw_id):
			var target := String(HollowItems.get_def(raw_id).get("cook_into", ""))
			if not target.is_empty():
				HollowWorldState.remove_item(raw_id, 1)
				HollowWorldState.add_item(target, 1)
				HollowWorldState.set_flag("cooked_food", true)
				return {
					"ok": true,
					"cooked": target,
					"message": "Cooked %s into %s!" % [HollowItems.item_name(raw_id), HollowItems.item_name(target)],
				}
	return {"ok": false, "message": "No raw meat or fish to cook."}
