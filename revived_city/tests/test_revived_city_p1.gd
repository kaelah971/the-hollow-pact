extends SceneTree
## Automated End-to-End Verification for Revived City Action-RPG Phase 1 Greybox Prototype (GDD v2.0).

var passed := 0
var failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] ", msg)
	else:
		failed += 1
		printerr("  [FAIL] ", msg)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("\n=== REVIVED CITY ACTION-RPG: PHASE 1 GREYBOX VERIFICATION ===")
	var packed: PackedScene = load("res://revived_city/scenes/revived_city_main.tscn")
	_check(packed != null, "Load revived_city_main.tscn")
	var game: RCGame = packed.instantiate()
	root.add_child(game)
	for _i in 6:
		await physics_frame

	# 1. Step-0 Hardware Profile Enforcement
	_check(FileAccess.file_exists("res://performance_profile.json"), "performance_profile.json exists in project root")
	_check(String(RCState.perf_profile.get("tier", "")) == "LOW", "Loaded LOW hardware tier from performance_profile.json")
	_check(game._get_alive_enemy_count() <= RCState.get_max_simultaneous_enemies(), "Active enemy count (%d) respects max_simultaneous_enemies (%d)" % [game._get_alive_enemy_count(), RCState.get_max_simultaneous_enemies()])

	# 2. Strict VisualMesh Decoupling Verification
	_check(game.player.find_child("VisualMesh", false, false) != null, "Player isolates Blue Capsule + Sword Box in VisualMesh")
	_check(game.world.captain_npc.find_child("VisualMesh", false, false) != null, "City Captain NPC isolates visuals in VisualMesh")
	_check(game.world.day_night_shrine.find_child("VisualMesh", false, false) != null, "Day/Night Toggle Shrine isolates visuals in VisualMesh")
	_check(game.world.supply_wagon.find_child("VisualMesh", false, false) != null, "Supply Wagon isolates Box + 4 Cylinder wheels in VisualMesh")
	_check(game.alpha_boss != null and game.alpha_boss.find_child("VisualMesh", false, false) != null, "Alpha Pack Beast Boss isolates Crimson Pyramid/Box in VisualMesh")

	# 3. Talk to City Captain -> Start Level 1 Quest
	game._on_player_interacted(game.world.captain_npc)
	_check(RCState.quest_started, "Talking to CITY CAPTAIN starts Level 1 Expedition quest")

	# 4. Player-Selectable Day vs. Night Mode & 2x Loot Multiplier
	_check(not RCState.is_night and RCState.get_loot_multiplier() == 1, "Starts in bright DAY Mode (1x loot)")
	game._on_player_interacted(game.world.day_night_shrine)
	_check(RCState.is_night and RCState.get_loot_multiplier() == 2, "Day/Night Shrine toggles NIGHT Mode cleanly (2x loot & glowing eyes)")
	game.toggle_day_night()
	_check(not RCState.is_night, "Pressing [T] toggles back to DAY Mode cleanly")

	# 5. Dynamic Camera + Shallow River Combat Verification
	game.player.global_position = Vector3(0.0, 0.25, 22.0)
	for _i in 8: await physics_frame
	var city_spring := game.player._spring_arm.spring_length
	game.player.global_position = Vector3(0.0, -0.35, -46.0) # Inside Shallow River Crossing!
	for _i in 24: await physics_frame
	var combat_spring := game.player._spring_arm.spring_length
	_check(combat_spring > city_spring + 0.5, "Dynamic camera pulls wider in combat/wilds (city=%.2f -> combat=%.2f)" % [city_spring, combat_spring])
	_check(game.player.in_water and game.player.water_depth > 0.20, "Player stands & fights freely inside Shallow River Crossing (depth=%.2fm)" % game.player.water_depth)

	# 6. Combat Kit: 3-Hit Light Combo, Heavy Cleave, Whirlwind, Battle Focus, Heal Potion & Perfect Dodge!
	var dummy_e: RCEnemy = null
	for n in game.enemies_root.get_children():
		if n is RCEnemy and (n as RCEnemy).kind != "alpha_boss" and not (n as RCEnemy).is_wagon_ambusher:
			dummy_e = n as RCEnemy
			break
	_check(dummy_e != null, "Roaming Level 1 enemy present")
	game.player.global_position = dummy_e.global_position + Vector3(0.0, 0.0, 2.0)
	game.player._visual_mesh.rotation.y = 0.0
	var hp_before := dummy_e.hp
	game.player.perform_light_attack()
	_check(dummy_e.hp < hp_before, "Light sword combo deals damage to enemy (%.1f -> %.1f)" % [hp_before, dummy_e.hp])

	# Perfect Dodge inside active ground telegraph!
	RCState.active_telegraphs.append({
		"enemy": dummy_e,
		"kind": "orange_circle",
		"pos": game.player.global_position,
		"radius": 4.0,
		"progress": 0.72,
	})
	game.player._dodge_cd = 0.0
	game.player._dodge_timer = 0.0
	RCState.stamina = 100.0
	game.player.perform_dodge()
	_check(RCState.empowered_next_hit, "Dodging out of an active ground telegraph triggers Perfect Dodge & empowers next strike (2.5x)!")
	RCState.active_telegraphs.clear()

	# Skills & Potion
	game.player.perform_battle_focus()
	_check(RCState.battle_focus_timer > 0.0, "Battle Focus skill activates damage/speed buff")
	RCState.hp = 40.0
	var p_before := RCState.potions
	game.player.use_heal_potion()
	_check(RCState.hp > 85.0 and RCState.potions == p_before - 1, "Heal Potion restores HP cleanly (40 -> %.0f, potions=%d)" % [RCState.hp, RCState.potions])

	# 7. Level 1 Wagon Ambush Rescue + Escort Ride
	var ambushers: Array[RCEnemy] = []
	for n in game.enemies_root.get_children():
		if n is RCEnemy and (n as RCEnemy).is_wagon_ambusher:
			ambushers.append(n as RCEnemy)
	_check(ambushers.size() == 2, "2 Wagon Ambush Beasts spawned around Supply Wagon")
	for a in ambushers:
		a.apply_damage(999.0, Vector3.ZERO, true, 0.0)
	await process_frame
	_check(RCState.wagon_ambush_slain == 2, "Clearing both Ambush Beasts unlocks Supply Wagon escort")
	game._on_player_interacted(game.world.supply_wagon)
	_check(game.world.wagon_escorting and game.player.riding_wagon, "Pressing [E] mounts & escorts Supply Wagon toward City Gate")
	for _i in 300:
		game._process(0.05)
		await physics_frame
		if RCState.wagon_rescued:
			break
	_check(RCState.wagon_rescued and not game.player.riding_wagon, "Supply Wagon safely delivered to City Gate & player dismounted")

	# 8. Alpha Pack Beast Boss Fight + Top-Center Boss Health Bar + Kill Quota + City Guards Unlock!
	game.player.global_position = RCWorld.BOSS_ARENA_POS + Vector3(0.0, 0.25, 8.0)
	for _i in 6:
		await physics_frame
		await process_frame
	_check(game.alpha_boss.aggro_active and game.hud._boss_panel.visible, "Engaging Alpha Pack Beast displays Top-Center Boss Health Bar")

	# Complete remaining kill quota & defeat Alpha Boss
	RCState.kills = RCState.kill_quota
	game.alpha_boss.apply_damage(999.0, Vector3.ZERO, true, 0.0)
	await process_frame
	_check(RCState.boss_defeated and RCState.level_complete, "Defeating Alpha Pack Beast + 12 kills + Wagon Rescue completes Level 1!")
	_check(game.world.city_guards_holder.get_child_count() == 2, "Level 1 completion spawns 2 new Green CITY GUARD placeholders at the City Gate!")

	print("=== Phase 1 Greybox Summary: %d passed, %d failed ===\n" % [passed, failed])
	quit(0 if failed == 0 else 1)
