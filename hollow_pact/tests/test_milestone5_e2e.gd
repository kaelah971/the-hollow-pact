extends SceneTree
## Complete End-to-End Phase 1 Playtest (Milestone 5 Verification).
## Plays through The Hollow Pact from disarmed Awakening to Real-Time World Transformation
## using live interactions, jobs, dialogue choices, rescues, combat, Tower rituals, and Finale Siege.
## Run: Godot --headless --path . -s res://hollow_pact/tests/test_milestone5_e2e.gd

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
	print("=== The Hollow Pact: Milestone 5 Full End-to-End Playtest ===")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_check(packed != null, "Boot hollow_pact_world.tscn")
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
	var qm: HollowQuestManager = game.quest_manager
	var roster: HollowNPCRoster = game.npc_roster
	var spawner: HollowMonsterSpawner = game.monster_spawner
	var rescue: HollowRescueManager = game.rescue_manager
	var finale: HollowFinaleManager = game.finale_manager
	var hud: HollowHUD = game.hud

	var ped1: InteractablePedestal = world.pedestals[0]
	var ped2: InteractablePedestal = world.pedestals[1]
	var ped3: InteractablePedestal = world.pedestals[2]

	# =========================================================================
	# CHAPTER 1 — MQ1: The Mark & The First Whisper
	# =========================================================================
	_check(HollowWorldState.money == 0 and HollowWorldState.equipped_weapon == "fists", "Awakens disarmed and broke ($0, unarmed)")
	game.open_npc_dialogue("npc_trader"); hud.close_all_modals()
	ped1.interact(player); hud.close_all_modals()
	qm.evaluate(false)
	_check(qm.is_completed("MQ1_THE_MARK") and qm.is_locked("MQ2_BLOOD_IN_THE_WATER"), "Chapter 1: MQ1 complete; MQ2 gated behind Side-Quest Web 1")

	# Side-Quest Web 1: Fish, Delivery Shift, buy food, eat, sleep, meet cast, night rescue Mara -> Relic 1 clue
	fishing.start_fishing()
	fishing.cursor = 0.50
	var fcatch := fishing.attempt_catch()
	_check(bool(fcatch.get("caught", false)), "Side Web 1: Caught Swamp Fish")
	HollowShop.sell_item("trader", String(fcatch["item_id"]))
	shifts.start_delivery_shift()
	shifts.complete_delivery_drop(shifts.delivery_target_index)
	var bought_food := HollowShop.buy_item("island", "cooked_meat")
	_check(bool(bought_food.get("ok", false)), "Side Web 1: Bought Cooked Meat Wrap from Swamp Island Shop ($%d left)" % HollowWorldState.money)
	HollowWorldState.hunger = 50.0
	survival.use_item("cooked_meat")
	var wake_bed: InteractableBed = world.houses["awakening_house"].get_node("Bed_awakening_bed")
	wake_bed.interact(player)
	game.open_npc_dialogue("npc_fisherman"); hud.close_all_modals()
	game.open_npc_dialogue("npc_island_merch"); hud.close_all_modals()
	game.open_npc_dialogue("npc_tavern"); hud.close_all_modals()

	# Nightfall triggers Mara Zombie Raid Rescue -> carry to Village Safe Zone -> get Relic 1 clue
	HollowWorldState.time_of_day = 21.0
	HollowWorldState.is_night = true
	await _step_physics(4)
	var mara: HollowNPC = roster.get_npc("npc_villager_01")
	_check(rescue.active_npc == mara and mara.is_in_distress, "Side Web 1: Nightfall triggered Mara Rescue")
	rescue.begin_carrying(mara)
	player.global_position = Vector3(0.0, 0.25, 8.0)
	await _step_physics(4)
	var mara_dlg := game.open_npc_dialogue("npc_villager_01")
	for ch in mara_dlg["choices"]:
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			break
	_check(qm.is_active("MQ2_BLOOD_IN_THE_WATER"), "Side Web 1 complete -> MQ2: Blood in the Water UNLOCKED")

	# =========================================================================
	# CHAPTER 2 — MQ2: Blood in the Water (Relic 1 + Vampire Ambush + Pedestal 1)
	# =========================================================================
	var fish_dlg := game.open_npc_dialogue("npc_fisherman")
	for ch in fish_dlg["choices"]:
		if String(ch.get("action", "")) == "give_relic_1":
			game.execute_dialogue_choice(ch)
			break
	_check(HollowWorldState.has_item("relic_1"), "Chapter 2: Recovered Relic Ornament 1 from Fisherman (Vampire Ambush triggered)")
	for m in spawner.monsters:
		var mon: HollowMonster = m
		if mon.quest_tag == "vampire_ambush" and mon.is_currently_active():
			mon.apply_damage(100.0, player)
	_check(HollowWorldState.has_flag("vampire_ambush_survived"), "Chapter 2: Survived & defeated Swamp Vampire Ambush")

	var ground_before_r1 := world.ground_mat.albedo_color
	var p1_res := ped1.interact(player)
	_check(int(p1_res.get("relic_placed", 0)) == 1 and HollowWorldState.relics_placed == 1, "Chapter 2: Placed Relic 1 on Tower Pedestal 1")
	_check(game.day_night.curse_relief > 0.2 and world.ground_mat.albedo_color != ground_before_r1, "Relic 1 visibly shifts fog relief & terrain color (relief=%.2f)" % game.day_night.curse_relief)
	_check(qm.is_completed("MQ2_BLOOD_IN_THE_WATER") and qm.is_locked("MQ3_TRAITORS_FEAST"), "MQ2 complete; MQ3 gated behind Side-Quest Web 2")

	# Side-Quest Web 2: Work shifts for coin, upgrade weapon, hunt 2 beasts, rescue Hunter, read ledgers
	shifts.start_delivery_shift(); shifts.complete_delivery_drop(shifts.delivery_target_index)
	shifts.start_tavern_shift(); shifts.serve_tavern_table(0); shifts.serve_tavern_table(1)
	HollowShop.buy_item("trader", "hunting_knife")
	(game.wild_animals[0] as WildAnimal).apply_damage(50.0, player)
	(game.wild_animals[1] as WildAnimal).apply_damage(50.0, player)
	rescue.trigger_next_rescue("npc_hunter")
	rescue.begin_carrying(roster.get_npc("npc_hunter"))
	player.global_position = Vector3(-42.0, 0.25, 26.0)
	await _step_physics(4)
	world.houses["village_tavern"].get_node("Inspect_tavern_ledger").interact(player); hud.close_all_modals()
	world.houses["villager_house_a"].get_node("Inspect_villager_a_journal").interact(player); hud.close_all_modals()
	qm.evaluate(false)
	_check(qm.is_active("MQ3_TRAITORS_FEAST") and HollowWorldState.has_flag("island_backroom_unlocked"), "Side Web 2 complete -> Island Back Room & MQ3: The Traitor's Feast UNLOCKED")

	# =========================================================================
	# CHAPTER 3 — MQ3: The Traitor's Feast (Island Back Room + Relic 2 + Pedestal 2)
	# =========================================================================
	var isl_house: HollowHouse = world.houses["swamp_island_house"]
	var back_open := isl_house.back_room_door.interact(player)
	_check(bool(back_open.get("ok", false)) and isl_house.back_room_door.is_open, "Chapter 3: Unlocked Swamp Island House Back Room")
	isl_house.get_node("Inspect_smugglers_ledger").interact(player); hud.close_all_modals()
	isl_house.get_node("Pickup_relic_2_placeholder").interact(player)
	_check(HollowWorldState.has_flag("smuggling_exposed") and HollowWorldState.has_item("relic_2"), "Chapter 3: Exposed Smuggler's Ledger & claimed Relic Ornament 2")
	var p2_res := ped2.interact(player)
	_check(int(p2_res.get("relic_placed", 0)) == 2 and HollowWorldState.relics_placed == 2, "Chapter 3: Placed Relic 2 on Tower Pedestal 2 (relief=%.2f)" % game.day_night.curse_relief)
	_check(qm.is_completed("MQ3_TRAITORS_FEAST") and qm.is_locked("MQ4_ASHES_TO_BLOOM"), "MQ3 complete (Town Fallout); MQ4 gated behind Side-Quest Web 3")

	# Side-Quest Web 3: Talk to Elderly Villager -> get key -> unlock Elder's Back Room -> Trader's Secret
	var elder_dlg := game.open_npc_dialogue("npc_elder")
	for ch in elder_dlg["choices"]:
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			break
	var elder_house: HollowHouse = world.houses["elder_house"]
	var e_open := elder_house.back_room_door.interact(player)
	_check(bool(e_open.get("ok", false)), "Side Web 3: Unlocked Elder's Secret Back Room with Key")
	elder_house.get_node("Inspect_trader_secret_box").interact(player); hud.close_all_modals()
	qm.evaluate(false)
	_check(qm.is_active("MQ4_ASHES_TO_BLOOM"), "Side Web 3 complete -> MQ4: Ashes to Bloom UNLOCKED")

	# =========================================================================
	# CHAPTER 4 — MQ4: Ashes to Bloom (Confront Trader -> Relic 3 -> Tower Siege -> WORLD TRANSFORMATION)
	# =========================================================================
	# Relic 3 is gated before confronting Trader
	var locked_r3 := world.relic_3_pickup.interact(player)
	_check(bool(locked_r3.get("locked", false)), "Relic 3 at Dragon's Roost is locked before confronting Trader")

	var tr_dlg := game.open_npc_dialogue("npc_trader")
	for ch in tr_dlg["choices"]:
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			break
	_check(HollowWorldState.has_flag("trader_confronted") and HollowWorldState.has_flag("dragon_ridge_unlocked"), "Chapter 4: Confronted Trader (Alliance) -> Dragon's Ridge unlocked")

	var r3_res := world.relic_3_pickup.interact(player)
	_check(bool(r3_res.get("picked_up", false)) and HollowWorldState.has_item("relic_3"), "Chapter 4: Claimed Final Relic Ornament 3 at Dragon's Roost")

	# Interacting with Pedestal 3 triggers the Tower Finale Siege & rallies saved NPCs!
	var siege_req := ped3.interact(player)
	_check(bool(siege_req.get("siege_started", false)) and finale.siege_active, "Pedestal 3 triggered MQ4 Tower Finale Siege")
	_check(finale.rallied_allies.size() >= 2, "Rescued allies rallied to The Tower (%d allies standing with player)" % finale.rallied_allies.size())
	_check(finale.get_siege_remaining_ground() == 4 and spawner.dragon.siege_mode, "Siege wave active: 4 ground raiders (Zombies/Werewolf/Vampire) + Dragon Siege Mode")

	# Defeat all siege ground raiders & drive off the Dragon
	for m in finale.siege_monsters:
		(m as HollowMonster).apply_damage(200.0, player)
	spawner.dragon.apply_damage(250.0, player)
	await _step_physics(4)
	_check(not finale.siege_active and HollowWorldState.has_flag("tower_siege_cleared"), "Tower Finale Siege cleared cleanly")

	# Place Final Relic 3 -> triggers REAL-TIME WORLD TRANSFORMATION!
	var p3_res := ped3.interact(player)
	await _step_physics(60)  # Let transformation lerp complete
	_check(int(p3_res.get("relic_placed", 0)) == 3 and HollowWorldState.relics_placed == 3, "Placed Final Relic 3 on Pedestal 3 (3/3 Restored)")
	_check(HollowWorldState.world_transformed and qm.is_completed("MQ4_ASHES_TO_BLOOM"), "REAL-TIME WORLD TRANSFORMATION triggered & MQ4_ASHES_TO_BLOOM COMPLETED")
	_check(world.ground_mat.albedo_color.g > 0.45 and world.water_mat.albedo_color.b > 0.65, "Materials transformed: Lush green terrain (g=%.2f) & crystal blue water (b=%.2f)" % [world.ground_mat.albedo_color.g, world.water_mat.albedo_color.b])
	_check(game.world_env.environment.fog_density < 0.003 and game.sun.light_energy > 1.2, "Atmosphere transformed: Cursed fog cleared (%.4f) & bright sunlight (%.2f)" % [game.world_env.environment.fog_density, game.sun.light_energy])
	_check(mara.is_celebrating and hud.finale_open, "Surviving NPCs celebrating & Finale Epilogue modal displayed")

	# Verify 0 active monsters remain in the restored world
	var active_monsters_left := 0
	for m in spawner.monsters:
		if (m as HollowMonster).is_currently_active():
			active_monsters_left += 1
	_check(active_monsters_left == 0 and spawner.dragon.is_dead, "All threats banished from the restored valley")

	print("=== Milestone 5 End-to-End Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
