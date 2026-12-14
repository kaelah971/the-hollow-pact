extends SceneTree
## Automated verification suite for Milestone 4: Day/Night Cycle, Monsters & Dynamic Rescues.
## Run: Godot --headless --path . -s res://hollow_pact/tests/test_milestone4.gd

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
	print("=== The Hollow Pact: Milestone 4 Verification ===")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_check(packed != null, "Load hollow_pact_world.tscn")
	if packed == null:
		quit(1)
		return

	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _step_physics(6)

	var dn: HollowDayNight = game.day_night
	var spawner: HollowMonsterSpawner = game.monster_spawner
	var rescue: HollowRescueManager = game.rescue_manager
	var player: HollowPlayer = game.player
	var roster: HollowNPCRoster = game.npc_roster
	var hud: HollowHUD = game.hud

	# 1. Verify VisualMesh decoupling on all monsters and Dragon
	_check(spawner.monsters.size() >= 14 and spawner.dragon != null, "Spawned %d monsters + aerial Dragon" % spawner.monsters.size())
	var all_vm := spawner.dragon.get_node_or_null("VisualMesh") != null
	for m in spawner.monsters:
		if (m as Node).get_node_or_null("VisualMesh") == null:
			all_vm = false
	_check(all_vm, "All monsters and Dragon isolate visuals inside child VisualMesh")

	# 2. Verify Day vs Dusk vs Night lighting & zone threat schedules
	HollowWorldState.time_of_day = 10.0
	HollowWorldState.is_night = false
	dn.apply_now()
	await _step_physics(3)
	var day_sun := game.sun.light_energy
	var day_zombies := spawner.get_active_monsters_of_kind("zombie").size()
	var day_wolves := spawner.get_active_monsters_of_kind("werewolf").size()
	var day_vamps := spawner.get_active_monsters_of_kind("vampire").size()
	_check(day_zombies == 2 and day_wolves == 0 and day_vamps == 0, "Day phase (10:00): 2 straggler zombies, 0 werewolves, 0 vampires active")

	HollowWorldState.time_of_day = 18.5
	HollowWorldState.is_night = false
	dn.apply_now()
	await _step_physics(3)
	var dusk_vamps := spawner.get_active_monsters_of_kind("vampire").size()
	_check(dusk_vamps >= 2, "Dusk phase (18:30): %d Swamp Vampires awaken" % dusk_vamps)

	# 3. Verify Dragon aerial patrol & area-denial fire hazard
	var d_pos_0 := spawner.dragon.global_position
	await _step_physics(25)
	_check(spawner.dragon.global_position.distance_to(d_pos_0) > 1.5, "Dragon actively patrols skies above Tower Hills")
	player.global_position = Vector3(0.0, 7.6, -112.0)
	var hp_before_fire := HollowWorldState.hp
	spawner.dragon.trigger_fire_hazard(player.global_position)
	await _step_physics(25)
	_check(spawner.dragon.hazard_active and HollowWorldState.hp < hp_before_fire - 2.0, "Dragon Fire Hazard damages exposed player (HP %.1f -> %.1f)" % [hp_before_fire, HollowWorldState.hp])
	HollowWorldState.hp = 100.0
	spawner.dragon.hazard_active = false

	# 4. Cross into Night (20:30): verify dark lighting, all night monsters active, AND auto Night Rescue!
	HollowWorldState.time_of_day = 20.5
	HollowWorldState.is_night = true
	await _step_physics(5)
	var night_sun := game.sun.light_energy
	_check(night_sun < day_sun * 0.5, "Night lighting shifts smoothly (day=%.2f -> night=%.2f)" % [day_sun, night_sun])

	var night_zombies := spawner.get_active_monsters_of_kind("zombie").size()
	var night_wolves := spawner.get_active_monsters_of_kind("werewolf").size()
	var night_vamps := spawner.get_active_monsters_of_kind("vampire").size()
	_check(night_zombies >= 6 and night_wolves >= 4 and night_vamps >= 2, "Night phase: %d Zombies, %d Werewolves, %d Vampires active" % [night_zombies, night_wolves, night_vamps])

	# 5. Verify Dynamic Night Rescue Event (Mara distress -> [E] Pickup/Carry -> Safe Shelter -> permanent flags)
	var mara: HollowNPC = roster.get_npc("npc_villager_01")
	_check(rescue.active_npc == mara and mara.is_in_distress, "Nightfall automatically triggered Mara Night Rescue distress event")
	_check(not rescue.get_alert_banner_text().is_empty(), "HUD distress alert banner active")

	# Player approaches Mara and interacts via [E] to pick her up
	player.global_position = mara.global_position + Vector3(1.2, 0.1, 0.0)
	await _step_physics(4)
	_check(player.focused_interactable == mara, "Player focuses distressed Mara for [E] Rescue")
	var carry_res := player.try_interact()
	_check(rescue.carrying_npc == mara and player.carrying_node == mara and player.get_current_speed_multiplier() < 0.8, "Player picked up & carries Mara (carry speed mult=%.2f)" % player.get_current_speed_multiplier())

	# Carry Mara into Village Square Safe Shelter -> auto completes rescue!
	var money_before := HollowWorldState.money
	var price_before := HollowWorldState.price_multiplier
	player.global_position = Vector3(0.0, 0.25, 8.0)
	await _step_physics(4)
	_check(rescue.carrying_npc == null and player.carrying_node == null and not mara.is_in_distress, "Reaching Village Square Safe Shelter completes rescue cleanly")
	_check(bool(HollowWorldState.npc_saved_flags.get("npc_villager_01", false)) and HollowWorldState.has_flag("villager_01_saved"), "Permanent npc_saved_flags & villager_01_saved set")
	_check(HollowWorldState.money == money_before + HollowRescueManager.RESCUE_REWARD and HollowWorldState.price_multiplier < price_before, "Rescue awards +$%d & permanent shop discount (mult=%.2f)" % [HollowRescueManager.RESCUE_REWARD, HollowWorldState.price_multiplier])

	# 6. Verify MQ2 Swamp Vampire Ambush clears flag on defeat
	spawner.spawn_vampire_ambush()
	var amb_count := 0
	for m in spawner.monsters:
		var mon: HollowMonster = m
		if mon.quest_tag == "vampire_ambush" and mon.is_currently_active():
			amb_count += 1
			mon.apply_damage(100.0, player)
	_check(amb_count == 2 and HollowWorldState.has_flag("vampire_ambush_survived"), "Defeating 2 Swamp Ambush Vampires sets vampire_ambush_survived")

	# 7. Verify Deep Woods Werewolf Rescue for Veteran Hunter (MQ2 Side Web)
	HollowWorldState.set_flag("mq2_completed", true)
	var h_trig := rescue.trigger_next_rescue("npc_hunter")
	var hunter: HollowNPC = roster.get_npc("npc_hunter")
	_check(bool(h_trig.get("ok", false)) and hunter.is_in_distress, "Deep Woods Werewolf Rescue triggers for Veteran Hunter")
	rescue.begin_carrying(hunter)
	player.global_position = Vector3(-42.0, 0.25, 26.0)  # Trader's Post Safe Perimeter
	await _step_physics(4)
	_check(HollowWorldState.has_flag("hunter_rescued") and bool(HollowWorldState.npc_saved_flags.get("npc_hunter", false)), "Carrying Hunter to Trader's Post Safe Shelter sets hunter_rescued")

	print("=== Milestone 4 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
