extends SceneTree
## Automated verification suite for Milestone 2: Survival Stats, Jobs & Economy.
## Run: Godot --headless --path . -s res://hollow_pact/tests/test_milestone2.gd

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % label)

func _step_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== The Hollow Pact: Milestone 2 Verification ===")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_check(packed != null, "Load hollow_pact_world.tscn")
	if packed == null:
		quit(1)
		return

	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _step_physics(6)

	var world: HollowWorldBuilder = game.world
	var player: HollowPlayer = game.player
	var survival: HollowSurvival = game.survival
	var fishing: HollowFishing = game.fishing
	var shifts: HollowShiftJobs = game.shift_jobs
	var hud: HollowHUD = game.hud

	# 1. Hunger decay, <25 Stamina 50% cap, and Hunger==0 Starvation HP drain
	HollowWorldState.hunger = 20.0
	HollowWorldState.stamina = 100.0
	survival.tick_survival(0.2)
	_check(HollowWorldState.get_effective_max_stamina() == 50.0 and HollowWorldState.stamina <= 50.01, "Hunger < 25 halves Max Stamina to 50 (stam=%.1f)" % HollowWorldState.stamina)

	HollowWorldState.hunger = 0.0
	var hp_before_starve := HollowWorldState.hp
	survival.tick_survival(2.0)
	_check(HollowWorldState.hp < hp_before_starve - 3.0, "Starvation (Hunger==0) drains HP (%.1f -> %.1f)" % [hp_before_starve, HollowWorldState.hp])
	HollowWorldState.hunger = 90.0
	HollowWorldState.hp = 100.0

	# 2. Stamina consumption & 0-stamina lockout on dodge/attack/sprint
	HollowWorldState.stamina = 100.0
	var dodged := player.perform_dodge()
	_check(dodged and HollowWorldState.stamina < 85.0, "Dodge consumes stamina (remaining=%.1f)" % HollowWorldState.stamina)
	HollowWorldState.stamina = 0.0
	survival.consume_stamina(1.0)
	var dodge_blocked := not player.perform_dodge()
	var atk_blocked := player.perform_attack().is_empty()
	_check(dodge_blocked and atk_blocked, "At 0 Stamina, dodge and melee attack are blocked")
	HollowWorldState.stamina = 100.0
	survival.tick_survival(1.5)

	# 3. Fatigue night rate + >80 exhaustion speed penalty + sleep recovery
	HollowWorldState.fatigue = 20.0
	HollowWorldState.time_of_day = 12.0
	HollowWorldState.is_night = false
	survival.tick_survival(10.0)
	var day_gain := HollowWorldState.fatigue - 20.0

	HollowWorldState.fatigue = 20.0
	HollowWorldState.time_of_day = 22.0
	HollowWorldState.is_night = true
	survival.tick_survival(10.0)
	var night_gain := HollowWorldState.fatigue - 20.0
	_check(night_gain > day_gain * 1.5, "Fatigue rises faster at night (day=+%.2f, night=+%.2f)" % [day_gain, night_gain])

	HollowWorldState.fatigue = 88.0
	_check(HollowWorldState.is_exhausted() and player.get_current_speed_multiplier() < 0.75, "Fatigue > 80 slows movement speed (mult=%.2f)" % player.get_current_speed_multiplier())
	HollowWorldState.fatigue = 10.0
	_check(player.get_current_speed_multiplier() == 1.0, "Normal fatigue restores full movement speed")

	# 4. HP == 0 downed respawn at last_bed_pos with money penalty
	HollowWorldState.money = 100
	HollowWorldState.last_bed_pos = Vector3(2.0, 0.25, 26.0)
	player.global_position = Vector3(50.0, 0.25, -20.0)
	survival.apply_damage(150.0, "test_trap")
	_check(player.global_position.distance_to(HollowWorldState.last_bed_pos) < 0.5, "HP==0 respawns player at last slept bed")
	_check(HollowWorldState.money == 75 and HollowWorldState.hp == 60.0, "Downed respawn applies 25%% money penalty ($100 -> $%d) and partial HP" % HollowWorldState.money)

	# 5. Swamp Fishing (from Dock & from Boat)
	var dock_spot: InteractableFishingSpot = world.fishing_spots[0]
	var f_start := dock_spot.interact(player)
	_check(bool(f_start.get("start_fishing", false)), "Dock fishing spot triggers fishing via IInteractable")
	fishing.start_fishing()
	fishing.cursor = 0.50  # Inside green band (0.36..0.64)
	var catch_res := fishing.attempt_catch()
	_check(bool(catch_res.get("caught", false)) and HollowWorldState.fish_caught_count == 1 and HollowWorldState.has_flag("caught_fish"), "Swamp Fishing catches fish and sets caught_fish flag (%s)" % String(catch_res.get("item_id", "")))
	var caught_fish_id := String(catch_res.get("item_id", "fish_perch"))

	# 6. Woods Hunting (Wild Animals VisualMesh decoupling, combat, harvest, campfire cooking, eating)
	_check(game.wild_animals.size() >= 4, "Deep Woods spawned %d Wild Animals" % game.wild_animals.size())
	var beast: WildAnimal = game.wild_animals[0]
	_check(beast.get_node_or_null("VisualMesh") != null, "Wild Animal isolates orange box primitive in child VisualMesh")
	beast.apply_damage(20.0, player)
	_check(beast.provoked and beast.hp == 20.0, "Wild Animal takes damage and becomes provoked (hp=%.0f)" % beast.hp)
	beast.apply_damage(25.0, player)
	await _step_physics(2)
	_check(beast.is_dead and HollowWorldState.beasts_hunted_count == 1 and HollowWorldState.has_flag("hunted_beast"), "Defeating Wild Animal increments beasts_hunted_count and sets hunted_beast")

	# Harvest the spawned carcass via IInteractable
	var carcass: InteractablePickup = beast._harvest_pickup
	_check(carcass != null, "Defeated Wild Animal spawned harvestable carcass")
	var harv_res := carcass.interact(player)
	_check(bool(harv_res.get("picked_up", false)) and HollowWorldState.has_item("raw_meat", 2) and HollowWorldState.has_item("pelt", 1), "Harvested 2x Raw Meat and 1x Wild Pelt")

	# Cook raw_meat at campfire -> cooked_meat -> eat to restore hunger
	var cook_res := survival.cook_raw_food()
	_check(bool(cook_res.get("ok", false)) and HollowWorldState.has_item("cooked_meat", 1), "Campfire cooks Raw Meat into Cooked Meat")
	HollowWorldState.hunger = 30.0
	HollowWorldState.hp = 60.0
	var eat_res := survival.use_item("cooked_meat")
	_check(bool(eat_res.get("ok", false)) and HollowWorldState.hunger >= 80.0 and HollowWorldState.hp >= 75.0 and HollowWorldState.has_flag("ate_food"), "Eating Cooked Meat restores Hunger & HP")

	# 7. Village Delivery Shift & Tavern Bar Shift
	var money_before_jobs := HollowWorldState.money
	var del_start := shifts.start_delivery_shift()
	_check(bool(del_start.get("ok", false)) and shifts.active_kind == "delivery", "Started Village Delivery Shift")
	var del_done := shifts.complete_delivery_drop(shifts.delivery_target_index)
	_check(bool(del_done.get("ok", false)) and HollowWorldState.money == money_before_jobs + HollowShiftJobs.DELIVERY_PAY and HollowWorldState.has_flag("completed_delivery_shift"), "Completed Delivery Shift (+$%d)" % HollowShiftJobs.DELIVERY_PAY)

	var tav_start := shifts.start_tavern_shift()
	_check(bool(tav_start.get("ok", false)) and shifts.active_kind == "tavern", "Started Tavern Bar Shift")
	shifts.serve_tavern_table(0)
	var tav_done := shifts.serve_tavern_table(1)
	_check(bool(tav_done.get("ok", false)) and HollowWorldState.has_flag("completed_tavern_shift") and HollowWorldState.shifts_completed_count == 2, "Completed Tavern Bar Shift (+$%d)" % HollowShiftJobs.TAVERN_PAY)

	# 8. Trader's Post & Swamp Island House Commerce (Sell catch/pelt -> Buy weapon upgrade & rare drink)
	var sell_fish := HollowShop.sell_item("trader", caught_fish_id)
	var sell_pelt := HollowShop.sell_item("trader", "pelt")
	_check(bool(sell_fish.get("ok", false)) and bool(sell_pelt.get("ok", false)), "Sold caught fish and hunted pelt at Trader's Post (Balance: $%d)" % HollowWorldState.money)

	var buy_knife := HollowShop.buy_item("trader", "hunting_knife")
	_check(bool(buy_knife.get("ok", false)) and HollowWorldState.equipped_weapon == "hunting_knife" and HollowWorldState.get_weapon_damage() == 28.0, "Bought & auto-equipped Hunting Knife (damage boosted 15 -> %.0f)" % HollowWorldState.get_weapon_damage())

	var buy_brew := HollowShop.buy_item("island", "swamp_brew")
	_check(bool(buy_brew.get("ok", false)) and HollowWorldState.has_item("swamp_brew"), "Bought Rare Swamp Brew from Swamp Island Shop")
	HollowWorldState.stamina = 20.0
	HollowWorldState.fatigue = 50.0
	var drink_res := survival.use_item("swamp_brew")
	_check(bool(drink_res.get("ok", false)) and HollowWorldState.stamina > 80.0 and HollowWorldState.fatigue < 35.0, "Drinking Rare Swamp Brew restores Stamina & lowers Fatigue")

	# 9. Verify Shop & Backpack HUD modals open and close cleanly
	hud.open_shop("trader")
	_check(hud.shop_open and hud.is_modal_open(), "Trader Shop HUD modal opens cleanly")
	hud.open_backpack()
	_check(hud.backpack_open and not hud.shop_open, "Backpack HUD modal opens cleanly")
	hud.close_all_modals()
	_check(not hud.is_modal_open(), "Modals close cleanly")

	print("=== Milestone 2 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
