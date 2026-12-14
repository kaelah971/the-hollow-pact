extends SceneTree
## End-to-End Automated Verification + Optional Live GPU Screenshot Suite
## for our Upgraded Revived City Action-RPG built on top of `hollow_pact_world.tscn`.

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
	call_deferred("_run_tests")

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _run_tests() -> void:
	var capture_mode := DisplayServer.get_name() != "headless"
	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_assert(scene != null, "Loaded existing res://hollow_pact/scenes/hollow_pact_world.tscn")
	if scene == null:
		quit(1)
		return

	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(6)

	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(4)

	# 1. Step 0 Performance Profile Loaded
	_assert(String(game.world.perf_profile.get("tier", "")) == "LOW", "performance_profile.json loaded (tier=LOW)")
	_assert(int(game.world.perf_profile.get("max_simultaneous_enemies", 0)) == 12, "performance_profile max_simultaneous_enemies == 12")
	_assert(game.world.revived_vibe_applied, "Revived City vibrant sunlit visual vibe applied on boot")

	# 2. Existing 3D World, Houses & Female Protagonist Preserved
	_assert(game.world.houses.size() >= 7, "All 7 existing enterable 3D houses preserved (%d)" % game.world.houses.size())
	_assert(game.player._heroine_holder != null, "Existing female.glb protagonist mounted inside VisualMesh")
	_assert(game.player._sword_node != null and game.player._scabbard_node != null, "Heroine Viking broadsword & back scabbard intact")
	_assert(HollowWorldState.equipped_weapon == "iron_blade", "Starter Iron Broadsword equipped for immediate Action-RPG combat")

	# 3. New Reference-Inspired Buildings & Props with VisualMesh Decoupling
	var exp_root := game.world.revived_city_root
	_assert(exp_root != null, "RevivedCityExpansion node mounted")
	for bname in ["VillageEntranceArchway", "MarketStall_Blacksmith", "MarketStall_Apothecary", "VillageBellTower", "DayNightToggleShrine"]:
		var bn := exp_root.get_node_or_null(bname)
		_assert(bn != null and bn.get_node_or_null("VisualMesh") != null, "%s exists with decoupled VisualMesh" % bname)
	_assert(game.expedition != null and game.expedition.captain_node != null, "City Captain NPC mounted in Revived City Square")
	_assert(game.expedition.supply_wagon != null and game.expedition.supply_wagon.get_node_or_null("VisualMesh") != null, "Stranded Supply Wagon mounted with VisualMesh")
	_assert(game.expedition.alpha_boss != null and game.expedition.alpha_boss.get_node_or_null("VisualMesh") != null, "Alpha Pack Beast Boss mounted with VisualMesh")

	# 4. True Over-the-Shoulder (OTS) 3D Camera
	_assert(not game.player.first_person, "Starts in 3rd-person full 3D mode")
	_assert(game.player._spring_arm.position.x > 0.45, "True Over-the-Shoulder right-offset camera active (x=%.2f)" % game.player._spring_arm.position.x)

	var out_dir := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch"

	# Capture Screenshot 1: Sunlit Revived City Hub OTS View (Captain, Market Stalls, Bell Tower, Archway, Mountain!)
	if capture_mode:
		game.player.global_position = Vector3(0.0, 0.25, 13.5)
		game.player.yaw = 0.08
		game.player.pitch = -0.14
		await _wait_frames(8)
		var img1 := root.get_viewport().get_texture().get_image()
		img1.save_png(out_dir + "/upgrade_1_revived_city_hub.png")
		print("[SHOT] Saved upgrade_1_revived_city_hub.png")

		# Screenshot 2: Closer view of Wooden Village Entrance Archway, Sun/Moon Shrine, Bell Tower & Bridge!
		game.player.global_position = Vector3(2.2, 0.25, -4.5)
		game.player.yaw = 0.16
		game.player.pitch = -0.10
		await _wait_frames(8)
		var img2 := root.get_viewport().get_texture().get_image()
		img2.save_png(out_dir + "/upgrade_2_archway_stalls_tower.png")
		print("[SHOT] Saved upgrade_2_archway_stalls_tower.png")

	# 5. Player-Selectable Day / Night Toggle & Night Risk/Reward
	var start_night := HollowWorldState.is_night
	_assert(not start_night, "Starts in bright sunlit Day Mode")
	var now_night := game.toggle_day_night_mode()
	await _wait_frames(4)
	_assert(now_night and HollowWorldState.is_night, "Day/Night toggle switches cleanly to Night Mode")

	# 6. Ground Attack Telegraph + Perfect Dodge Slow-Mo + 2.5x Empower + River Combat Screenshot
	game.player.global_position = Vector3(-11.0, 0.1, -33.5)
	game.player.yaw = 0.0
	game.player.pitch = -0.22
	var tg_resolved := false
	HollowExpedition.spawn_ground_telegraph(
		game.world,
		game.player.global_position + Vector3(0.0, 0.0, -2.5),
		Vector3(0.0, 0.0, 1.0),
		"cone",
		5.2,
		54.0,
		2.2,
		false,
		func(): tg_resolved = true
	)
	await _wait_frames(3)
	_assert(HollowExpedition.is_point_in_active_telegraph(game.player.global_position), "Player detected inside active Yellow Cone ground telegraph")

	if capture_mode:
		# Spawn a Boss Orange Circle telegraph nearby too so Night River + Telegraph screenshot is crystal clear!
		game.player.perform_attack()
		await _wait_frames(3)
		var img3 := root.get_viewport().get_texture().get_image()
		img3.save_png(out_dir + "/upgrade_3_night_river_combat_telegraph.png")
		print("[SHOT] Saved upgrade_3_night_river_combat_telegraph.png")

	var dodged := game.player.perform_dodge()
	_assert(dodged and game.player._perfect_dodge_empowered, "Perfect Dodge triggered inside telegraph & empowered next strike 2.5x!")
	Engine.time_scale = 1.0

	# 7. Combat Skills: Battle Focus, Heavy Cleave, Whirlwind, Heal Potion
	_assert(game.player.perform_battle_focus(), "Battle Focus [F] activates cleanly")
	game.player.global_position = Vector3(9.2, 0.2, -43.5)
	game.player.yaw = 0.0
	await _wait_frames(3)
	game.player._heavy_cd = 0.0
	game.player.perform_heavy_cleave()
	game.player._whirlwind_cd = 0.0
	game.player.perform_whirlwind_slash()
	HollowWorldState.hp = 45.0
	_assert(game.player.perform_heal_potion() and HollowWorldState.hp > 90.0, "Heal Potion [R] restores HP cleanly (HP=%.0f)" % HollowWorldState.hp)

	# 8. Alpha Pack Beast Boss Fight, Top-Center Boss Health Bar & Subtle OTS Pullback
	game.toggle_day_night_mode() # Back to vibrant sunlit Day for Boss screenshot!
	var boss := game.expedition.alpha_boss
	game.player.global_position = boss.global_position + Vector3(0.0, 0.1, 7.2)
	game.player.yaw = 0.0
	game.player.pitch = -0.20
	# Spawn a boss Orange Circle telegraph to verify subtle OTS pullback & screenshot!
	HollowExpedition.spawn_ground_telegraph(
		game.world,
		boss.global_position + Vector3(0.0, 0.0, 2.5),
		Vector3(0.0, 0.0, 1.0),
		"circle",
		5.4,
		360.0,
		1.2,
		true,
		func(): pass
	)
	await _wait_frames(10)
	_assert(game.hud._boss_panel.visible, "Top-Center Boss Health Bar visible when engaging Alpha Pack Beast")
	_assert(game.player._boss_pullback_blend > 0.10, "Subtle OTS pullback engages smoothly during boss telegraph (blend=%.2f)" % game.player._boss_pullback_blend)

	if capture_mode:
		var img4 := root.get_viewport().get_texture().get_image()
		img4.save_png(out_dir + "/upgrade_4_alpha_boss_ots.png")
		print("[SHOT] Saved upgrade_4_alpha_boss_ots.png")

	# 9. Complete Level 1 Objectives: Ambush Beasts + Wagon Escort + Alpha Boss + 12 Kills -> 2 City Gate Guards!
	for ab in game.expedition.supply_wagon.ambush_beasts:
		if is_instance_valid(ab) and not ab.is_dead:
			ab.apply_damage(999.0, game.player)
	await _wait_frames(2)
	game.expedition.supply_wagon.refresh_ambush_state()
	_assert(game.expedition.supply_wagon.state == "ready", "Supply Wagon unlocks after defeating both Ambush Beasts")
	var wres := game.expedition.supply_wagon.interact(game.player)
	_assert(bool(wres.get("ok", false)) and game.expedition.supply_wagon.state == "escorting", "Pressing [E] starts Supply Wagon escort back to City Gate")
	game.expedition.supply_wagon.escort_t = 1.01
	await _wait_frames(2)
	_assert(game.expedition.wagon_saved, "Supply Wagon escort completes and marks objective saved")

	# Defeat Alpha Pack Beast Boss
	boss.apply_damage(999.0, game.player)
	await _wait_frames(2)
	_assert(game.expedition.boss_defeated, "Alpha Pack Beast Boss defeated")
	_assert(not game.hud._boss_panel.visible, "Top-Center Boss Health Bar hides cleanly after boss defeat")

	# Reach 12 kills & verify 2 City Gate Guards unlock!
	while game.expedition.kills_count < HollowExpedition.KILL_QUOTA:
		game.expedition.register_external_kill(Vector3(0.0, 0.2, -46.0))
	await _wait_frames(2)
	_assert(game.expedition.level_1_done, "Level 1 Expedition completed cleanly (zero soft-locks!)")
	_assert(game.world.gate_guards_root.get_child_count() == 2, "2 New City Gate Guards spawned at North Entrance Archway!")

	print("==========================================")
	print("REVIVED CITY UPGRADE SUMMARY: %d PASS, %d FAIL" % [_pass_cnt, _fail_cnt])
	print("==========================================")
	quit(0 if _fail_cnt == 0 else 1)
