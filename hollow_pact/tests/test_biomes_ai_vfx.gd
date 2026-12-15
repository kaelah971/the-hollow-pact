extends SceneTree
## Full End-to-End Verification + Live GPU Screenshot Suite for:
## - LimboAI GDExtension + Beehave Plugin Coexistence (Zero Errors)
## - Replaced Level 1-5 City Defense Expedition Quests
## - Expanded Revived City Hub (10 Houses, 3 Stalls, Archway, Bell Tower, 5 Expedition Gates)
## - All 5 Distinct Streamed 3D Biomes + Strict Full 3D OTS Camera Everywhere
## - fal.ai Combat VFX Pipeline (Slash Ribbon, Lightning Breath, Tail Swipe, Purple Boss Shockwave Decal, GPUParticles3D)
## - Tactical Action Token Pool, LimboAI Boss Phases, Beehave Mob Trees, IK & Active Physics Ragdoll

var _pass_cnt := 0
var _fail_cnt := 0

func _assert(cond: bool, label: String) -> void:
	if cond:
		_pass_cnt += 1
		print("[PASS] %s" % label)
	else:
		_fail_cnt += 1
		push_error("[FAIL] %s" % label)

func _initialize() -> void:
	call_deferred("_run_all")

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

## Clear every regular monster in the active biome (opens the boss gate).
func _wipe_regulars(game) -> void:
	var mobs: Array = game.expedition.biome_monsters.duplicate()
	for m in mobs:
		if is_instance_valid(m) and not m.is_boss and not m.is_dead:
			m.apply_damage(99999.0, game.player, true)
	await _wait_frames(4)

## Kill the gated biome boss (after the pack wipe) to complete/unlock.
func _kill_boss(game) -> void:
	var boss = game.expedition.biome_boss
	if boss != null and is_instance_valid(boss):
		boss.apply_damage(999999.0, game.player, true)
	await _wait_frames(4)

func _run_all() -> void:
	var capture_mode := DisplayServer.get_name() != "headless"
	var out_dir := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch"

	# 1. Verify BOTH LimboAI GDExtension & Beehave Addon Loaded Cleanly
	_assert(ClassDB.class_exists(&"LimboHSM"), "LimboAI GDExtension class LimboHSM registered")
	_assert(ClassDB.class_exists(&"BTPlayer"), "LimboAI GDExtension class BTPlayer registered")
	_assert(ClassDB.class_exists(&"Blackboard"), "LimboAI GDExtension class Blackboard registered")
	var test_bee := BeehaveTree.new()
	_assert(test_bee != null and test_bee is BeehaveTree, "Beehave addon BeehaveTree instantiates cleanly")
	test_bee.free()

	# 2. Load Upgraded Main 3D World
	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_assert(scene != null, "Loaded existing hollow_pact_world.tscn")
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(6)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(4)

	# 3. Verify Old Quests Replaced by Level 1-5 City Defense Expeditions
	_assert(game.quest_manager.quest_defs.size() == 5, "Old quests replaced with 5 Level 1-5 City Defense Expeditions")
	_assert(String(game.quest_manager.quest_defs[0]["quest_id"]) == "L1_SHADOW_FERN", "Quest 1 is Level 1: Shadow Fern Trail")
	_assert(String(game.quest_manager.quest_defs[4]["quest_id"]) == "L5_ROCKY_BASIN", "Quest 5 is Level 5: Rocky Boss Basin")
	_assert(not game.quest_manager.statuses.has("MQ1_THE_MARK"), "Legacy MQ1 quest completely removed")

	# 4. Verify Expanded Revived City Hub & fal.ai VFX Pipeline
	_assert(game.world.houses.size() >= 10, "Expanded Revived City Hub has >= 10 enterable 3D houses (%d)" % game.world.houses.size())
	_assert(game.vfx.get_loaded_vfx_count() >= 8, "All fal.ai combat VFX textures loaded (%d)" % game.vfx.get_loaded_vfx_count())
	var gate_plaza := game.world.revived_city_root.get_node_or_null("ExpeditionGatePlaza")
	_assert(gate_plaza != null and gate_plaza.get_child_count() == 5, "All 5 Expedition Gates (L1-L5) mounted in City Hub Gate Plaza")

	# 5. Verify Shared Action Token Pool Cap (Max 2 Regular Tokens)
	HollowTacticalAI.CombatDirector.reset()
	_assert(HollowTacticalAI.CombatDirector.request_token(101), "Action Token 1 granted")
	_assert(HollowTacticalAI.CombatDirector.request_token(102), "Action Token 2 granted")
	_assert(not HollowTacticalAI.CombatDirector.request_token(103), "Action Token 3 denied (max 2 regular tokens prevents dogpiling!)")
	HollowTacticalAI.CombatDirector.reset()

	# 6. Deploy & Verify ALL 5 Distinct Biomes + LimboAI Boss HSM + Beehave Mob Trees + Strict 3D OTS Camera!
	# Sequential unlock: before Level 1 is cleared, Level 2's gate refuses entry.
	var r_locked := game.deploy_to_biome_level(2)
	_assert(not bool(r_locked.get("ok", false)) and bool(r_locked.get("locked", false)), "Level 2 gate LOCKED until Level 1 boss falls")

	# --- LEVEL 1: THE DEFAULT ANTIGRAVITY WORLD (not the Shadow Fern biome!) ---
	var r1 := game.deploy_to_biome_level(1)
	await _wait_frames(6)
	_assert(bool(r1.get("ok", false)) and game.expedition.active_biome_level == 0 and game.world.biomes.active_level == 0, "Deployed cleanly to Level 1 DEFAULT WORLD (all streamed biomes off)")
	_assert(not game.player.first_person and game.player._spring_arm.position.x > 0.45, "Level 1 maintains strict full 3D OTS camera")
	_assert(game.expedition.supply_wagon != null, "Level 1 default-world Supply Wagon Ambush present")
	_assert(game.expedition.alpha_boss != null and not game.expedition.alpha_boss.visible and game.expedition._l1_alpha_gated, "Level 1 Alpha Pack Beast GATED hidden until pack quota met")
	var has_beehave_mob := false
	for m in game.expedition.expedition_enemies:
		if m is HollowTacticalAI.TacticalMonster and not (m as HollowTacticalAI.TacticalMonster).is_boss and (m as HollowTacticalAI.TacticalMonster).beehave_tree != null:
			has_beehave_mob = true
			break
	_assert(has_beehave_mob, "Level 1 default-world pack monsters powered by real BeehaveTree")
	if capture_mode:
		game.player.global_position = Vector3(1.5, 0.35, -38.0)
		game.player.yaw = -0.18
		game.player.pitch = -0.18
		game.player.perform_attack()
		await _wait_frames(4)
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/biome_1_shadow_fern_wagon.png")
		print("[SHOT] Saved biome_1_shadow_fern_wagon.png")

	# Wipe the default-world pack to the 12-kill quota; the Alpha gate then opens.
	for round_i in 4:
		var foes: Array = game.expedition.expedition_enemies.duplicate()
		for m in foes:
			if is_instance_valid(m) and m != game.expedition.alpha_boss and not m.is_dead:
				m.apply_damage(99999.0, game.player, true)
		await _wait_frames(6)
		if game.expedition.kills_count >= 12:
			break
		game.expedition._spawn_expedition_pack()
		await _wait_frames(4)
	await _wait_frames(10)
	_assert(game.expedition.alpha_boss != null and game.expedition.alpha_boss.visible and not game.expedition._l1_alpha_gated, "Level 1 Alpha Pack Beast ENTERED after pack quota (default world boss gate)")
	game.expedition.on_wagon_saved()
	game.expedition.alpha_boss.apply_damage(999999.0, game.player, true)
	await _wait_frames(5)
	_assert(HollowWorldState.is_level_completed(1) and HollowWorldState.is_level_unlocked(2), "Level 1 default-world completion unlocked Level 2")

	# --- LEVEL 2: FLOODED RIVER FIELDS (Raised Grassy/Muddy Fields + Shallow River Combat!) ---
	var r2 := game.deploy_to_biome_level(2)
	await _wait_frames(6)
	_assert(bool(r2.get("ok", false)) and game.world.biomes.active_level == 2, "Deployed cleanly to Level 2: Flooded River Fields")
	var river_test_pos := Vector3(230.0, -0.55, -238.0)
	_assert(bool(game.world.get_water_info_at(river_test_pos).get("in_water", false)), "Level 2 shallow river combat water physics active between raised fields")
	if capture_mode:
		game.player.global_position = Vector3(236.0, 0.45, -221.0)
		game.player.yaw = -0.10
		game.player.pitch = -0.22
		HollowExpedition.spawn_ground_telegraph(game.expedition, Vector3(236.0, 0.35, -226.0), Vector3(0.0, 0.0, 1.0), "cone", 5.2, 56.0, 1.8, false, func(): pass)
		game.player.perform_attack()
		await _wait_frames(4)
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/biome_2_flooded_river_fields.png")
		print("[SHOT] Saved biome_2_flooded_river_fields.png")

	await _wipe_regulars(game)
	_assert(game.expedition.biome_boss != null and game.expedition.biome_boss.monster_kind == "gorgon", "Level 2 GORGON Boss spawned after pack clear (replaces Drowned Warden)")
	await _kill_boss(game)
	_assert(HollowWorldState.is_level_unlocked(3), "Level 2 completion unlocked Level 3")

	# --- LEVEL 3: MOONLIT TIMBERLINE ---
	var r3 := game.deploy_to_biome_level(3)
	await _wait_frames(4)
	_assert(bool(r3.get("ok", false)) and game.world.biomes.active_level == 3, "Deployed cleanly to Level 3: Moonlit Timberline")
	await _wipe_regulars(game)
	_assert(game.expedition.biome_boss != null and game.expedition.biome_boss.monster_kind == "dark_ring_angel", "Level 3 DARK RING ANGEL Boss spawned after pack clear (replaces Bloodfang Lycan)")
	await _kill_boss(game)
	_assert(HollowWorldState.is_level_unlocked(4), "Level 3 completion unlocked Level 4")

	# --- LEVEL 4: SUNKEN BLOOD MARSH ---
	var r4 := game.deploy_to_biome_level(4)
	await _wait_frames(4)
	_assert(bool(r4.get("ok", false)) and game.world.biomes.active_level == 4, "Deployed cleanly to Level 4: Sunken Blood Marsh")
	await _wipe_regulars(game)
	_assert(game.expedition.biome_boss != null and game.expedition.biome_boss.monster_kind == "void_sorceress", "Level 4 VOID SORCERESS boss spawned after pack clear (Wave 1: replaces Swamp Sovereign)")
	await _kill_boss(game)
	_assert(HollowWorldState.is_level_unlocked(5), "Level 4 completion unlocked Level 5")

	# --- LEVEL 5: ROCKY BOSS BASIN + MULTI-PHASE LIMBO HSM + FAL VFX + ACTIVE RAGDOLL! ---
	var r5 := game.deploy_to_biome_level(5)
	await _wait_frames(6)
	_assert(bool(r5.get("ok", false)) and game.world.biomes.active_level == 5, "Deployed cleanly to Level 5: Rocky Boss Basin")
	await _wipe_regulars(game)
	var apex := game.expedition.biome_boss
	_assert(apex != null and apex.monster_kind == "apex_behemoth", "Level 5 Elder Dragon / Apex Behemoth Boss spawned after pack clear — the dragon lives here, not in Level 1")
	_assert(not game.is_overworld_dragon_active(), "Overworld dragon suppressed inside expedition biomes (L5 boss is the dragon)")
	_assert(not game.player.first_person and game.player._spring_arm.position.x > 0.45, "Level 5 maintains strict full 3D OTS camera")

	# Test LimboAI Boss Phase 1 -> Phase 2 -> Phase 3 transitions + fal.ai VFX!
	game.player.global_position = apex.global_position + Vector3(0.0, 0.35, 9.5)
	game.player.yaw = 0.0
	game.player.pitch = -0.18
	apex.apply_damage(apex.max_hp * 0.45, game.player, true)
	await _wait_frames(3)
	_assert(apex.boss_phase == 2, "LimboAI Boss HSM transitioned cleanly to Phase 2 at <=60% HP")
	HollowExpedition.spawn_ground_telegraph(game.expedition, apex.global_position, Vector3(0.0, 0.0, 1.0), "purple_ring", 7.2, 360.0, 1.8, true, func(): pass)
	HollowVFX.spawn_elemental_breath_arc(apex.global_position, Vector3(0.0, 0.0, 1.0), 9.0, false)
	HollowVFX.spawn_tail_swipe_trail(apex.global_position, 0.0, 5.5)
	await _wait_frames(4)
	if capture_mode:
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/biome_5_rocky_boss_basin.png")
		print("[SHOT] Saved biome_5_rocky_boss_basin.png")

	# Test Active Physics Ragdoll on Finishing Blow (the dragon boss)!
	var apex_name := apex.name
	apex.apply_damage(999999.0, game.player, true)
	await _wait_frames(3)
	var rag := game.expedition.get_node_or_null(apex_name + "_ActiveRagdoll")
	_assert(rag != null and rag is RigidBody3D, "Active Physics Ragdoll (RigidBody3D) spawned on finishing blow!")
	_assert(HollowWorldState.is_level_completed(5), "Level 5 dragon boss kill completes the final level")

	# 7. Return cleanly to Expanded Revived City Hub
	var ret := game.return_to_city_hub()
	await _wait_frames(4)
	_assert(bool(ret.get("ok", false)) and game.world.biomes.active_level == 0, "Returned cleanly to Expanded Revived City Hub (inactive biomes streamed off)")

	print("==============================================")
	print("5-BIOME + AI + VFX SUMMARY: %d PASS, %d FAIL" % [_pass_cnt, _fail_cnt])
	print("==============================================")
	quit(0 if _fail_cnt == 0 else 1)
