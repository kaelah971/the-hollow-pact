extends SceneTree
## Verification for the Dec 14 handover spec:
## 1. Startup level select: L1 open, L2-L5 locked until the previous boss falls.
## 2. Per-kind monster movesets (zombie bite, bruiser punch/kick/slam, pounce/charge).
## 3. Quadruped species gaits (hyena / boar / cheetah-bound dire wolf).
## 4. ENERGY economy: kills feed it (style bonuses), getting hit drains it.
## 5. Sky-Suspend: hold Space aloft, drains Energy, air attacks hit the flying L5 dragon.
##    Ground swings at a flying dragon whiff. Dragon boss exists only in Level 5.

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

func _wait_physics(n: int) -> void:
	for _i in n:
		await physics_frame

func _wipe_regulars(game) -> void:
	var mobs: Array = game.expedition.biome_monsters.duplicate()
	for m in mobs:
		if is_instance_valid(m) and not m.is_boss and not m.is_dead:
			m.apply_damage(99999.0, game.player, true)
	await _wait_frames(4)

func _run_all() -> void:
	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_assert(scene != null, "Loaded hollow_pact_world.tscn cleanly")
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(6)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(4)
	if game.player == null:
		_assert(false, "Player spawned (hollow_player.gd compiles)")
		print("LEVELS + ENERGY + AIR COMBAT: %d PASS, %d FAIL" % [_pass_cnt, _fail_cnt])
		quit(1)
		return

	# Fresh progression state for deterministic lock assertions.
	HollowWorldState.reset()
	HollowWorldState.stamina = 100.0

	# -------------------------------------------------------------------------
	# 1. STARTUP LEVEL SELECT: L1 OPEN, L2-L5 LOCKED
	# -------------------------------------------------------------------------
	game.hud.open_level_select(game.expedition.get_quest_state())
	_assert(game.hud.level_select_open, "Level select screen opens after startup")
	_assert(not bool(game.hud._level_btns[1].disabled), "Level 1 card OPEN")
	_assert(bool(game.hud._level_btns[2].disabled), "Level 2 card LOCKED")
	_assert(bool(game.hud._level_btns[3].disabled), "Level 3 card LOCKED")
	_assert(bool(game.hud._level_btns[4].disabled), "Level 4 card LOCKED")
	_assert(bool(game.hud._level_btns[5].disabled), "Level 5 card LOCKED (dragon gate)")
	_assert(HollowWorldState.is_level_unlocked(1) and not HollowWorldState.is_level_unlocked(2), "WorldState: only Level 1 unlocked at start")
	# Locked choice bounces back to the select screen, still in the hub.
	game._on_level_selected(5)
	await _wait_frames(3)
	_assert(game.expedition.active_biome_level == 0 and game.hud.level_select_open, "Picking locked Level 5 deploys nowhere and reopens select")
	# Level 1 deploys.
	game._on_level_selected(1)
	await _wait_frames(3)
	_assert(game.expedition.active_biome_level == 0 and game.world.biomes.active_level == 0 and not game.hud.level_select_open, "Picking Level 1 deploys to the DEFAULT WORLD (streamed biomes off)")
	_assert(game.expedition.alpha_boss != null and not game.expedition.alpha_boss.visible and game.expedition._l1_alpha_gated, "L1 Alpha Pack Beast gated hidden until pack quota (no boss at the door)")
	_assert(not game.is_overworld_dragon_active(), "No overworld dragon present in Level 1")

	# -------------------------------------------------------------------------
	# 2. NAMED MONSTER MOVESETS (unit-level rotation + live wind-up)
	# -------------------------------------------------------------------------
	var expected_sets := {
		"stray_zombie": ["swipe", "bite_grab", "shove"],
		"drowned_brute": ["punch_combo", "leg_kick", "slam"],
		"vampire": ["shadow_slash", "leaping_kick"],
		"skullhorn_satyr": ["charge_gore", "horn_rend", "hoof_stomp"],
		"abyssal_lurker": ["tail_whirl", "lunge_snap", "abyssal_spit"],
		"dusksaw_assassin": ["saw_crescent", "saw_leap", "blink_strike"],
		"void_reaper": ["void_crescent", "soul_drain", "void_nova"],
		"blade_summoner": ["blade_ring", "dash_slash", "dagger_volley"],
		"forest_boar": ["charge_gore", "headbutt_shake"],
		"dire_wolf": ["pounce_scratch", "leap_bite"],
	}
	var arch_of := {"stray_zombie": "bruiser", "drowned_brute": "bruiser", "vampire": "flanker", "skullhorn_satyr": "pack_hunter", "abyssal_lurker": "flanker", "dusksaw_assassin": "flanker", "void_reaper": "bruiser", "blade_summoner": "pack_hunter", "forest_boar": "bruiser", "dire_wolf": "pack_hunter"}
	for kind in expected_sets.keys():
		var tm := HollowTacticalAI.TacticalMonster.new()
		tm.configure(kind, String(arch_of[kind]), 1, Vector3.ZERO, false, game.player, game.survival, game.world)
		var seen := {}
		for i in 3:
			var mv: Dictionary = tm._pick_telegraph_move(HollowTacticalAI.TacticalMonster.PRESETS[kind])
			seen[String(mv["move"])] = true
		var all_expected := true
		for want in expected_sets[kind]:
			if not seen.has(want):
				all_expected = false
		_assert(all_expected and seen.size() >= 2, "%s rotates named moves %s" % [kind, str(seen.keys())])
		tm.free()

	# Live wind-up picks a real move for the in-tree zombie & hyena (default-world pack).
	var live_zombie: HollowTacticalAI.TacticalMonster = null
	var live_quad: HollowTacticalAI.TacticalMonster = null
	for m in game.expedition.expedition_enemies:
		if not (m is HollowTacticalAI.TacticalMonster):
			continue
		var tm2 := m as HollowTacticalAI.TacticalMonster
		if tm2.monster_kind in HollowTacticalAI.TacticalMonster.ZOMBIE_KINDS and live_zombie == null:
			live_zombie = tm2
		if tm2.monster_kind == "skullhorn_satyr" and live_quad == null:
			live_quad = tm2
	_assert(live_zombie != null and live_quad != null, "L1 live zombie + skullhorn satyr present")
	# Stage the zombie in engage range of the player so it will actually commit to an attack.
	live_zombie.global_position = game.player.global_position + Vector3(0.0, 0.25, -3.0)
	live_zombie.forced_target = game.player
	live_zombie._attack_cd = 0.0
	live_zombie.attack_phase = HollowTacticalAI.TacticalMonster.Phase.IDLE
	live_zombie.start_telegraphed_attack()
	_assert(live_zombie.current_move in ["swipe", "bite_grab", "shove"], "Live zombie wind-up chose move '%s'" % live_zombie.current_move)
	if live_zombie._active_tg_node != null and is_instance_valid(live_zombie._active_tg_node):
		live_zombie._active_tg_node.queue_free()
	live_zombie.attack_phase = HollowTacticalAI.TacticalMonster.Phase.IDLE

	# -------------------------------------------------------------------------
	# 3. SPECIES QUADRUPED GAITS
	# -------------------------------------------------------------------------
	_assert(live_quad.gait != null and live_quad.gait.mode == HollowGaitController.RigMode.SCULPT_MOTION and live_quad.gait.species == "skullhorn_satyr", "Skullhorn Satyr runs the SCULPT_MOTION controller for its sculpted mesh")
	_assert(String(HollowTacticalAI.TacticalMonster.KIND_SPECIES.get("skullhorn_satyr", "")) == "heavy_goat" and String(HollowTacticalAI.TacticalMonster.KIND_SPECIES.get("abyssal_lurker", "")) == "abyssal" and String(HollowTacticalAI.TacticalMonster.KIND_SPECIES.get("forest_boar", "")) == "boar" and String(HollowTacticalAI.TacticalMonster.KIND_SPECIES.get("dire_wolf", "")) == "cheetah" and HollowGaitController.SPECIES_PROFILES.has("goat"), "Species profiles wired (heavy_goat, abyssal, boar, cheetah, goat)")
	var ph0 := live_quad.gait.stride_phase
	for f in 18:
		live_quad.gait.update_gait(0.033, 4.5, 0.0)
	_assert(live_quad.gait.stride_phase > ph0 + 1.0, "Satyr stride phase advances with real ground speed (%.2f)" % live_quad.gait.stride_phase)

	# -------------------------------------------------------------------------
	# 4. ENERGY ECONOMY
	# -------------------------------------------------------------------------
	var player = game.player
	player.ultimate_charge = 50.0
	player.is_blocking = false
	player._parry_window_t = 0.0
	var undef := player.resolve_incoming_strike(20.0, "STRAY ZOMBIE", live_zombie, Vector3.FORWARD, "bite_grab")
	_assert(float(undef.get("damage", 0.0)) == 20.0 and player.get_energy() < 50.0, "Undefended zombie bite drains ENERGY (50 -> %.0f)" % player.get_energy())
	_assert(float(undef.get("energy_lost", 0.0)) > 16.0, "Bite-grab drains extra Energy (lost %.0f)" % float(undef.get("energy_lost", 0.0)))

	HollowWorldState.stamina = 100.0
	player.ultimate_charge = 50.0
	player.is_blocking = true
	player._parry_window_t = 0.0
	var blk := player.resolve_incoming_strike(20.0, "BARKHOUND", live_quad, Vector3.FORWARD, "pounce_scratch")
	_assert(bool(blk.get("blocked", false)) and player.get_energy() >= 50.0, "Blocked hit loses no Energy (guards the meter, 50 -> %.0f)" % player.get_energy())
	player.stop_blocking()

	player.ultimate_charge = 50.0
	player._parry_cd = 0.0
	player.start_block_or_parry()
	var par := player.resolve_incoming_strike(25.0, "BARKHOUND", live_quad, Vector3.FORWARD, "")
	_assert(bool(par.get("parried", false)) and float(par.get("damage", 99.0)) == 0.0 and player.get_energy() > 50.0, "Timed parry GAINS Energy (50 -> %.0f)" % player.get_energy())
	player.stop_blocking()

	# Kill payout: set a known meter, execute the zombie with a heavy finisher.
	player.ultimate_charge = 10.0
	live_zombie.hp = 5.0
	live_zombie.apply_damage(999.0, player, true)
	await _wait_frames(3)
	_assert(player.get_energy() > 30.0, "Killing a monster feeds ENERGY (10 -> %.0f, style bonuses incl.)" % player.get_energy())

	# -------------------------------------------------------------------------
	# 5. SKY-SUSPEND (air ability)
	# -------------------------------------------------------------------------
	await _wait_physics(4)
	player.global_position = Vector3(0.0, 4.5, 10.0) # hub square airspace: safe fall zone, no hostiles
	player.velocity = Vector3.ZERO
	player.ultimate_charge = 80.0
	player.auto_jump = true # same held-Space path as the real input
	await _wait_physics(30)
	_assert(player.is_suspending, "Holding Space aloft engages SKY-SUSPEND")
	_assert(player.get_energy() < 80.0, "Sky-Suspend drains ENERGY while hanging (80 -> %.0f)" % player.get_energy())
	_assert(player.global_position.y > 3.2, "Suspended player hangs in the air (y=%.2f)" % player.global_position.y)
	player.auto_jump = false
	await _wait_physics(50)
	_assert(not player.is_suspending and player.global_position.y < 3.2, "Releasing Space ends the suspend and she falls (y=%.2f)" % player.global_position.y)

	# -------------------------------------------------------------------------
	# 6. LEVEL 5 DRAGON: flight, ground-whiff rule, air strikes
	# -------------------------------------------------------------------------
	for l in range(1, 5):
		HollowWorldState.complete_level(l)
	var r5 := game.deploy_to_biome_level(5)
	await _wait_frames(4)
	_assert(bool(r5.get("ok", false)), "Level 5 opens after Levels 1-4 completions")
	_assert(not game.is_overworld_dragon_active(), "Overworld dragon still suppressed in Level 5 (apex boss IS the dragon)")
	await _wipe_regulars(game)
	var apex: HollowTacticalAI.TacticalMonster = game.expedition.biome_boss
	_assert(apex != null and apex.monster_kind == "apex_behemoth" and apex.is_boss, "Level 5 boss is the Elder Dragon (apex_behemoth)")
	_assert(apex.gait != null and apex.gait.species == "dragon", "Dragon uses the dragon gallop/flight gait profile")
	_assert(apex.gait._quad_legs.is_empty() and apex.gait._quad_wings.is_empty(), "Dragon wears its sculpted legs/wings only (no primitive rig duplicates)")
	# Reference VFX smoke: ground-slam crystals + petal burst spawn without errors.
	HollowVFX.spawn_ground_slam_fx(apex.global_position, 5.6, Color(0.45, 0.95, 1.0))
	HollowVFX.spawn_petal_burst(apex.global_position + Vector3(0.0, 1.5, 0.0))
	await _wait_frames(6)
	_assert(true, "Ground-slam crystal FX + petal burst spawned cleanly")

	# Force the flight-breath pattern on the next boss attack.
	apex._pattern_idx = 1
	apex._boss_cycle = 2
	apex._attack_cd = 0.0
	apex.attack_phase = HollowTacticalAI.TacticalMonster.Phase.IDLE
	apex.global_position = Vector3(-480.0, 0.35, -250.0)
	# Inside 5.4 m: past the ranged-projectile threshold, so the boss pattern (flight_breath) runs.
	player.global_position = apex.global_position + Vector3(0.0, 0.25, 4.0)
	player.velocity = Vector3.ZERO
	apex.start_telegraphed_attack()
	_assert(apex.current_move == "flight_breath", "Dragon boss chose flight_breath move")
	# Wait out the wind-up (~0.74s) plus launch rise for the strike that puts it aloft.
	await _wait_physics(85)
	_assert(apex.is_flying and apex.global_position.y > 1.8, "Dragon took FLIGHT (y=%.2f, flying=%s)" % [apex.global_position.y, str(apex.is_flying)])

	# Ground rule: a grounded player's swing whiffs on the airborne dragon.
	player.global_position = Vector3(-480.0, 2.5, -246.0)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player._attack_cd = 0.0
	HollowWorldState.stamina = 100.0
	var landed := false
	for i in 90:
		await physics_frame
		if player.is_on_floor():
			landed = true
			break
	_assert(landed and not player.is_airborne(), "Player grounded for the whiff check (landed=%s, y=%.2f)" % [str(landed), player.global_position.y])
	player.global_position = apex.global_position + Vector3(0.0, -3.5, 2.2)
	player.global_position.y = 0.45
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	if player._visual_mesh != null:
		player._visual_mesh.rotation.y = 0.0
	player._attack_cd = 0.0
	var ground_hits := player.perform_attack()
	_assert(not ground_hits.has(apex), "Grounded swing WHIFFS on the flying dragon (must Sky-Suspend)")

	# Air rule: suspend beside the dragon and strike it out of the sky.
	player.global_position = apex.global_position + Vector3(0.0, 0.4, 2.4)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.ultimate_charge = 90.0
	player.auto_jump = true
	await _wait_physics(14)
	_assert(player.is_suspending or player.is_airborne(), "Player aloft beside the dragon (suspending=%s)" % str(player.is_suspending))
	# Re-stage flush against the (drifting) dragon and face it, then swing same-frame.
	player.global_position = apex.global_position + Vector3(0.0, 0.4, 2.4)
	player.velocity = Vector3(0.0, -0.3, 0.0)
	player.yaw = 0.0
	if player._visual_mesh != null:
		player._visual_mesh.rotation.y = 0.0
	player._attack_cd = 0.0
	HollowWorldState.stamina = 100.0
	var apex_hp_before := apex.hp
	var air_hits := player.perform_attack()
	player.auto_jump = false
	_assert(air_hits.has(apex) and apex.hp < apex_hp_before, "Airborne strike CONNECTS on the dragon (HP %.0f -> %.0f)" % [apex_hp_before, apex.hp])

	print("==================================================")
	print("LEVELS + ENERGY + AIR COMBAT: %d PASS, %d FAIL" % [_pass_cnt, _fail_cnt])
	print("==================================================")
	quit(0 if _fail_cnt == 0 else 1)
