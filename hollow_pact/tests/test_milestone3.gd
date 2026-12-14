extends SceneTree
## Automated verification suite for Milestone 3: NPC Routines, Dialogue & Gated Quest Manager.
## Run: Godot --headless --path . -s res://hollow_pact/tests/test_milestone3.gd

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
	print("=== The Hollow Pact: Milestone 3 Verification ===")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_check(packed != null, "Load hollow_pact_world.tscn")
	if packed == null:
		quit(1)
		return

	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _step_physics(6)

	var qm: HollowQuestManager = game.quest_manager
	var roster: HollowNPCRoster = game.npc_roster
	var hud: HollowHUD = game.hud

	# 1. Verify full 10-NPC cast spawned with isolated VisualMesh children
	_check(roster != null and roster.npcs.size() == 10, "All 10 NPCs spawned (%d/10)" % (roster.npcs.size() if roster else 0))
	var all_npc_vm := true
	for id in roster.npcs:
		var n: HollowNPC = roster.npcs[id]
		if n.get_node_or_null("VisualMesh") == null:
			all_npc_vm = false
	_check(all_npc_vm, "All 10 NPCs isolate visuals inside child VisualMesh")

	# 2. Verify Day waypoint patrol and Night indoor shelter transition
	var v1: HollowNPC = roster.get_npc("npc_villager_01")
	var trader: HollowNPC = roster.get_npc("npc_trader")
	var v1_start := v1.global_position
	await _step_physics(45)
	_check(v1.global_position.distance_to(v1_start) > 0.5, "Day routine: Village resident patrols waypoints (moved %.2f m)" % v1.global_position.distance_to(v1_start))

	var trader_day_pos := trader.global_position
	HollowWorldState.time_of_day = 22.0
	HollowWorldState.is_night = true
	await _step_physics(4)
	var v2: HollowNPC = roster.get_npc("npc_villager_02")
	_check(trader.global_position.distance_to(trader.night_pos) < 0.5 and trader.global_position.distance_to(trader_day_pos) > 5.0, "Night routine: Trader retreats indoors to Cabin")
	_check(v2.global_position.distance_to(v2.night_pos) < 0.5, "Night routine: Tomas retreats indoors to Villager House B")

	HollowWorldState.time_of_day = 9.0
	HollowWorldState.is_night = false
	await _step_physics(4)
	_check(trader.global_position.distance_to(trader.day_waypoints[0]) < 1.5, "Dawn routine: Trader returns to Trader's Stall")

	# 3. Verify initial JSON Quest State: MQ1 active, MQ2-MQ4 locked
	_check(qm.is_active("MQ1_THE_MARK"), "MQ1_THE_MARK starts ACTIVE")
	_check(qm.is_locked("MQ2_BLOOD_IN_THE_WATER") and qm.is_locked("MQ3_TRAITORS_FEAST") and qm.is_locked("MQ4_ASHES_TO_BLOOM"), "MQ2, MQ3, and MQ4 start strictly LOCKED")

	# 4. Complete MQ1 via live Trader dialogue + Tower Pedestal inspection -> unlocks Side Web 1, MQ2 stays LOCKED
	var t_dlg := game.open_npc_dialogue("npc_trader")
	_check(hud.dialogue_open and HollowWorldState.has_flag("talked_to_trader"), "Talking to Trader opens Dialogue modal & sets talked_to_trader")
	hud.close_all_modals()
	HollowWorldState.set_flag("inspected_tower_pedestal_1", true)
	qm.evaluate(false)
	_check(qm.is_completed("MQ1_THE_MARK"), "MQ1_THE_MARK completes once Trader met & Tower pedestal inspected")
	_check(qm.is_active("SQ1_EARN_LIVING") and qm.is_active("SQ1_SURVIVE_DAY") and qm.is_active("SQ1_MEET_CAST") and qm.is_active("SQ1_FIRST_NIGHT_CRISIS"), "Completing MQ1 unlocks all 4 Side-Quest Web 1 quests")
	_check(qm.is_locked("MQ2_BLOOD_IN_THE_WATER"), "MQ2 remains LOCKED while Side-Quest Web 1 is incomplete")

	# 5. Complete 3/4 Side-Quest Web 1 tasks -> verify MQ2 STILL remains locked
	HollowWorldState.set_flag("caught_fish", true)
	HollowWorldState.set_flag("ate_food", true)
	HollowWorldState.set_flag("slept_in_bed", true)
	game.open_npc_dialogue("npc_fisherman"); hud.close_all_modals()
	game.open_npc_dialogue("npc_island_merch"); hud.close_all_modals()
	game.open_npc_dialogue("npc_tavern"); hud.close_all_modals()
	qm.evaluate(false)
	_check(qm.is_completed("SQ1_EARN_LIVING") and qm.is_completed("SQ1_SURVIVE_DAY") and qm.is_completed("SQ1_MEET_CAST"), "3 of 4 Side-Quest Web 1 quests completed")
	_check(qm.is_locked("MQ2_BLOOD_IN_THE_WATER"), "MQ2 STILL LOCKED until 4th Side Quest (Night Rescue + Clue) finishes")

	# 6. Complete 4th Side Quest (Mara rescued -> talk to Mara -> take torn journal page) -> MQ2 UNLOCKS!
	HollowWorldState.set_flag("villager_01_saved", true)
	var mara_dlg := game.open_npc_dialogue("npc_villager_01")
	var took_clue := false
	for ch in mara_dlg.get("choices", []):
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			took_clue = true
			break
	_check(took_clue and HollowWorldState.has_flag("relic_1_clue"), "Saved Mara hands over torn journal clue (relic_1_clue)")
	_check(qm.is_completed("SQ1_FIRST_NIGHT_CRISIS") and qm.is_active("MQ2_BLOOD_IN_THE_WATER"), "Completing Side-Quest Web 1 unlocks MQ2_BLOOD_IN_THE_WATER")

	# 7. Confront Boat Fisherman in MQ2 -> receive Relic 1 -> complete MQ2 -> Curse Escalation & Side Web 2
	var fish_dlg := game.open_npc_dialogue("npc_fisherman")
	var got_relic1 := false
	for ch in fish_dlg.get("choices", []):
		if String(ch.get("action", "")) == "give_relic_1":
			game.execute_dialogue_choice(ch)
			got_relic1 = true
			break
	_check(got_relic1 and HollowWorldState.has_item("relic_1") and HollowWorldState.has_flag("relic_1_recovered"), "Confronting Boat Fisherman yields Relic Ornament 1 (U-Turn 2)")
	HollowWorldState.set_flag("vampire_ambush_survived", true)
	HollowWorldState.set_flag("relic_1_placed", true)
	qm.evaluate(false)
	_check(qm.is_completed("MQ2_BLOOD_IN_THE_WATER") and HollowWorldState.price_multiplier >= 1.25, "Completing MQ2 activates Curse Stage 2 & raises shop prices (x%.2f)" % HollowWorldState.price_multiplier)
	_check(qm.is_locked("MQ3_TRAITORS_FEAST"), "MQ3 remains LOCKED until Side-Quest Web 2 finishes")

	# 8. Complete Side-Quest Web 2 -> unlocks Island Back Room & MQ3_TRAITORS_FEAST
	HollowWorldState.set_flag("upgraded_gear", true)
	HollowWorldState.beasts_hunted_count = 2
	HollowWorldState.set_flag("hunter_rescued", true)
	HollowWorldState.set_flag("inspected_tavern_ledger", true)
	HollowWorldState.set_flag("read_villager_a_journal", true)
	qm.evaluate(false)
	_check(HollowWorldState.has_flag("island_backroom_unlocked") and qm.is_active("MQ3_TRAITORS_FEAST"), "Side-Quest Web 2 unlocks Swamp Island Back Room & MQ3_TRAITORS_FEAST")

	# 9. Complete MQ3 -> triggers Town Fallout (Island Merchant hostile/refuses trade) & Side Web 3
	HollowWorldState.set_flag("smuggling_exposed", true)
	HollowWorldState.set_flag("relic_2_recovered", true)
	HollowWorldState.set_flag("relic_2_placed", true)
	qm.evaluate(false)
	roster.sync_story_states()
	var merch: HollowNPC = roster.get_npc("npc_island_merch")
	_check(qm.is_completed("MQ3_TRAITORS_FEAST") and HollowWorldState.has_flag("town_fallout") and merch.is_hostile, "Completing MQ3 triggers Town Fallout & turns Island Merchant hostile (U-Turn 3)")
	_check(qm.is_locked("MQ4_ASHES_TO_BLOOM"), "MQ4 remains LOCKED until Side-Quest Web 3 (Trader's Secret) finishes")

	# 10. Elderly Villager grants key -> Trader's Secret discovered -> unlocks MQ4 -> Confront Trader!
	var elder_dlg := game.open_npc_dialogue("npc_elder")
	for ch in elder_dlg.get("choices", []):
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			break
	_check(HollowWorldState.has_flag("trader_house_key"), "Elderly Villager grants Back Room Key (trader_house_key)")
	HollowWorldState.shifts_completed_count = 2
	HollowWorldState.set_flag("trader_secret_found", true)
	qm.evaluate(false)
	_check(qm.is_active("MQ4_ASHES_TO_BLOOM"), "Discovering Trader's Secret & rebuilding alliances unlocks MQ4_ASHES_TO_BLOOM")

	var confront_dlg := game.open_npc_dialogue("npc_trader")
	var confronted := false
	for ch in confront_dlg.get("choices", []):
		if String(ch.get("action", "")) == "set_flags":
			game.execute_dialogue_choice(ch)
			confronted = true
			break
	_check(confronted and HollowWorldState.has_flag("trader_confronted") and HollowWorldState.has_flag("dragon_ridge_unlocked"), "Confronting Trader in MQ4 resolves U-Turn 5 & unlocks Dragon's Ridge")

	# 11. Verify Quest Journal Modal opens & closes cleanly
	hud.open_journal(qm)
	_check(hud.journal_open and hud.is_modal_open(), "Quest Journal modal opens cleanly")
	hud.close_all_modals()
	_check(not hud.is_modal_open(), "Quest Journal closes cleanly")

	print("=== Milestone 3 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
