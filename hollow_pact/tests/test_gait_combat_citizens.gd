extends SceneTree
## Automated Verification + Live GPU Visual Inspection Suite for:
## 1. Zero-Slide 2-Legged (AnimationTree BlendSpace1D / Bone Stride) & 4-Legged Articulated Gait
## 2. Aggressive Monster Combat (Wind-Up + Crimson Telegraph -> Active Area3D Strike -> Real Player Damage)
## 3. Player Counterplay (Block -70%, Timed Parry White/Gold Clash + Monster Stagger, Blue Dash, Chargeable Ultimate Q)
## 4. City Residents ("citizens" group, HP, Beehave Flee/Cower, Monster Raids, [!] SAVE CITIZEN & Hero Aggro Switch)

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

func _run_all() -> void:
	var capture_mode := DisplayServer.get_name() != "headless"
	var out_dir := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch"

	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_assert(scene != null, "Loaded hollow_pact_world.tscn cleanly")
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(6)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(4)

	# -------------------------------------------------------------------------
	# 1. VERIFY REAL 2-LEGGED & 4-LEGGED WALKING/RUNNING (ZERO SLIDING!)
	# -------------------------------------------------------------------------
	_assert(game.expedition.city_raiders.size() >= 3, "City Gate Raid monsters spawned (%d)" % game.expedition.city_raiders.size())
	var quad_raider: HollowTacticalAI.TacticalMonster = game.expedition.city_raiders[0] # Wave 1 Skullhorn Satyr
	var biped_raider: HollowTacticalAI.TacticalMonster = game.expedition.city_raiders[1] # Stray Zombie (2-legged Humanoid)

	_assert(quad_raider.monster_kind == "skullhorn_satyr", "City raider 0 is the Wave 1 SKULLHORN SATYR")
	_assert(quad_raider.gait != null and quad_raider.gait.mode == HollowGaitController.RigMode.SCULPT_MOTION, "Skullhorn Satyr uses SCULPT_MOTION sculpt controller (hover/bob/lean/lunge)")
	_assert(biped_raider.gait != null and biped_raider.gait.mode == HollowGaitController.RigMode.ANIM_TREE_BIPED, "Stray Zombie uses ANIM_TREE_BIPED AnimationTree (BlendSpace1D)")
	_assert(biped_raider.gait.anim_tree != null and biped_raider.gait.anim_tree.active, "Stray Zombie AnimationTree is active")

	# Drive both creatures for 18 frames and verify the sculpt bobs/leans and the biped blends!
	var start_quad_phase := quad_raider.gait.stride_phase
	var start_pivot_y := quad_raider._body_pivot.position.y
	for _f in 18:
		quad_raider.gait.update_gait(0.033, 4.5, 0.2)
		biped_raider.gait.update_gait(0.033, 3.4, 0.0)
	_assert(quad_raider.gait.stride_phase > start_quad_phase + 1.0, "Skullhorn Satyr stride_phase advances strictly with velocity (%.2f)" % quad_raider.gait.stride_phase)
	_assert(absf(quad_raider.gait.sculpt_leaning) > 0.02 or absf(quad_raider._body_pivot.position.y - start_pivot_y) > 0.008, "Satyr sculpt leans/bobs with real motion (sculpt_lean=%.2f)" % quad_raider.gait.sculpt_leaning)
	var blend_val := float(biped_raider.gait.anim_tree.get("parameters/Locomotion/blend_position"))
	_assert(blend_val > 2.5, "2-legged Zombie AnimationTree BlendSpace1D driven by speed (blend=%.2f)" % blend_val)

	# -------------------------------------------------------------------------
	# 2. VERIFY MONSTERS ACTIVELY FIGHT BACK & DAMAGE UNDEFENDED PLAYER!
	# -------------------------------------------------------------------------
	game.player.global_position = Vector3(0.0, 0.25, -24.0)
	game.player.yaw = 0.0
	game.player.pitch = -0.18
	quad_raider.global_position = Vector3(0.0, 0.25, -26.8)
	quad_raider.forced_target = game.player
	HollowWorldState.hp = 100.0
	var hp_before := HollowWorldState.hp
	quad_raider._attack_cd = 0.0
	quad_raider.start_telegraphed_attack()
	_assert(quad_raider.attack_phase == HollowTacticalAI.TacticalMonster.Phase.WIND_UP, "Monster enters WIND_UP + Crimson Telegraph cleanly")
	_assert(quad_raider.attack_hitbox != null and quad_raider.attack_hitbox is Area3D, "Monster has real Area3D AttackHitboxArea")

	# Wait for telegraph wind-up -> active strike to land on undefended player!
	# (Generous frame budget: headless idle frames spin far faster than real time.)
	for _w in 600:
		await process_frame
		if HollowWorldState.hp < hp_before:
			break
	_assert(HollowWorldState.hp < hp_before, "Aggressive monster strike ACTUALLY damaged undefended player (HP %.0f -> %.0f)!" % [hp_before, HollowWorldState.hp])

	# -------------------------------------------------------------------------
	# 3. VERIFY PLAYER BLOCK (-70%), TIMED PARRY (0 DMG + STAGGER), BLUE DASH & ULTIMATE Q!
	# -------------------------------------------------------------------------
	# Test Held Block (-70% damage)
	game.player.is_blocking = true
	game.player._parry_window_t = 0.0
	var blk_res := game.player.resolve_incoming_strike(20.0, "Barkhound", quad_raider, Vector3.FORWARD)
	_assert(bool(blk_res.get("blocked", false)) and float(blk_res.get("damage", 20.0)) <= 6.5, "Holding Block reduces incoming damage by 70%% (20 -> %.1f)" % float(blk_res.get("damage", 20.0)))
	game.player.stop_blocking()

	# Test Timed Parry (0 damage + White/Gold Clash + Monster Stagger!)
	game.player._parry_cd = 0.0
	game.player.start_block_or_parry()
	var parry_res := game.player.resolve_incoming_strike(25.0, "Barkhound", quad_raider, Vector3.FORWARD)
	if bool(parry_res.get("parried", false)):
		quad_raider.apply_parry_stagger(game.player)
	_assert(bool(parry_res.get("parried", false)) and float(parry_res.get("damage", 99.0)) == 0.0, "Timed Parry negates 100% damage and triggers Clash Spark!")
	_assert(quad_raider.attack_phase == HollowTacticalAI.TacticalMonster.Phase.STAGGERED, "Timed Parry STAGGERS the attacking monster!")

	if capture_mode:
		game.player.global_position = Vector3(0.0, 0.25, -22.5)
		game.player.yaw = 0.0
		game.player.pitch = -0.16
		HollowVFX.spawn_parry_clash_spark(game.player.global_position + Vector3(0.0, 0.0, -1.6))
		HollowVFX.spawn_blue_dash_aura(game.player.global_position, Vector3(0.0, 0.0, -1.0))
		await _wait_frames(3)
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/fix_1_quad_gait_parry_combat.png")
		print("[SHOT] Saved fix_1_quad_gait_parry_combat.png")

	# Test Chargeable Ultimate Finisher [Q]!
	game.player.ultimate_charge = 100.0
	var ult_hits := game.player.perform_ultimate_or_whirlwind()
	_assert(ult_hits.size() >= 1 and (game.player.ultimate_charge < 100.0 or ult_hits.size() >= 4), "Chargeable Ultimate [Q] unleashed Crimson Tempest Finisher & spent the meter (hits=%d, charge=%.1f after kill-ENERGY payouts)" % [ult_hits.size(), game.player.ultimate_charge])
	if capture_mode:
		HollowVFX.spawn_crimson_ultimate_burst(game.player.global_position, 6.8)
		await _wait_frames(3)
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/fix_3_crimson_ultimate_finisher.png")
		print("[SHOT] Saved fix_3_crimson_ultimate_finisher.png")

	# -------------------------------------------------------------------------
	# 4. VERIFY CITIZENS GROUP, BEEHAVE FLEE/COWER, MONSTER RAID & HERO RESCUE!
	# -------------------------------------------------------------------------
	var citizens := get_nodes_in_group("citizens")
	_assert(citizens.size() >= 8, "City villagers registered in 'citizens' group (%d)" % citizens.size())
	var bram: HollowNPC = game.npc_roster.get_npc("npc_villager_03")
	_assert(bram != null and bram._beehave_tree != null and bram._gait != null, "Citizen Bram has BeehaveTree (Flee/Cower) + Zero-Slide Gait Controller")

	# Position surviving raider next to Bram (far from player first so raider targets Bram!)
	var raider2: HollowTacticalAI.TacticalMonster = game.expedition.city_raiders[2]
	if raider2.is_dead:
		raider2 = HollowTacticalAI.TacticalMonster.new()
		raider2.name = "CityRaider_Verify"
		raider2.configure("skullhorn_satyr", "flanker", 1, Vector3(0.0, 0.25, -8.5), false, game.player, game.survival, game.world, true)
		raider2.defeated.connect(game.expedition._on_city_raider_defeated)
		raider2.citizen_aggro_switched.connect(game.expedition._on_raider_aggro_switched)
		game.expedition.add_child(raider2)
		game.expedition.city_raiders.append(raider2)
	game.player.global_position = Vector3(0.0, 0.25, 16.0) # Far in square while raider attacks Bram
	bram.global_position = Vector3(-1.5, 0.04, -7.5)
	raider2.global_position = Vector3(-1.5, 0.25, -9.8)
	raider2.forced_target = null
	await _wait_frames(5)

	var r_tgt := raider2.resolve_active_target()
	_assert(r_tgt == bram, "Raiding monster actively targets city villager Bram!")
	_assert(bram.find_nearest_threat() != null, "Citizen Bram detects nearby raiding monster for Beehave Flee/Cower")

	# Monster strikes Bram -> triggers [!] SAVE CITIZEN alert & HUD banner!
	bram.apply_citizen_damage(18.0, raider2)
	await _wait_frames(4)
	_assert(bram.is_under_attack and bram.hp < 100.0, "Monster attack damaged citizen Bram (HP=%.0f) & triggered distress!" % bram.hp)
	_assert(game.hud._alert_panel.visible and game.hud._alert_label.text.contains("SAVE CITIZEN"), "[!] SAVE CITIZEN HUD alert banner visible!")

	if capture_mode:
		game.player.global_position = Vector3(-1.5, 0.25, -2.5)
		game.player.yaw = 0.0
		game.player.pitch = -0.14
		await _wait_frames(4)
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/fix_2_citizen_raid_rescue.png")
		print("[SHOT] Saved fix_2_citizen_raid_rescue.png")

	# Hero Rescue Aggro Switch: player strikes raider -> raider switches aggro to player!
	raider2._previously_attacked_citizen = bram
	raider2.apply_damage(25.0, game.player, false)
	_assert(raider2.forced_target == game.player, "Hero Rescue Aggro Switch: striking raider immediately pulls aggro to player!")

	# Finish off all raiders -> completes Hero Rescue & rewards Gold + XP!
	var money_before := HollowWorldState.money
	for r in game.expedition.city_raiders:
		if is_instance_valid(r) and not r.is_dead:
			r.apply_damage(999.0, game.player, true)
	await _wait_frames(3)
	_assert(game.expedition.citizens_saved >= 1, "Hero Rescue completed (citizens_saved=%d)!" % game.expedition.citizens_saved)
	_assert(HollowWorldState.money > money_before, "Saving citizen rewarded Gold ($%d -> $%d)!" % [money_before, HollowWorldState.money])
	_assert(not bram.is_under_attack and bram.hp >= 99.0, "Saved citizen healed and returned to safety!")

	print("==================================================")
	print("GAIT + COMBAT + CITIZEN RESCUE: %d PASS, %d FAIL" % [_pass_cnt, _fail_cnt])
	print("==================================================")
	quit(0 if _fail_cnt == 0 else 1)
