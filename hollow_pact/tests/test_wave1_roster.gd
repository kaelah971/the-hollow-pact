extends SceneTree
## Wave 1 roster contract test (hollow_pact/data/wave1_roster.md):
## - legacy kinds removed from PRESETS; the six new kinds present with correct flags
## - biome rosters + default-world expedition/raider spawns use the replacements
## - baked runtime assets exist (mesh .res + albedo png)
## - every kind spawns as a SCULPT_MOTION sculpt with a mounted ResMesh, no primitive eye spheres
## - moveset rotation per kind and signature strike VFX spawn cleanly

var _pass := 0
var _fail := 0

const NEW_KINDS := ["skullhorn_satyr", "abyssal_lurker", "dusksaw_assassin", "void_reaper", "blade_summoner", "void_sorceress",
	"jaw_stalker", "forest_colossus", "infernal_ravager", "tusked_behemoth", "smoke_wraith", "gorgon", "blue_tail_ninja", "storm_ape",
	"dark_ring_angel", "lantern_moth_fae", "obsidian_brute", "frost_yeti"]
const BOSS_KINDS := ["infernal_ravager", "gorgon", "dark_ring_angel", "void_sorceress", "apex_behemoth"]
const OLD_KINDS := ["barkhound", "drowned_ferryman", "night_stalker", "marsh_zombie", "elite_guard", "swamp_sovereign",
	"stray_zombie", "forest_boar", "alpha_pack_beast", "drowned_brute", "swamp_zombie", "drowned_warden", "dire_wolf",
	"werewolf", "bloodfang_lycan", "vampire", "blood_brute", "armored_brute"]
const EXPECTED_MOVES := {
	"skullhorn_satyr": ["charge_gore", "horn_rend", "hoof_stomp"],
	"abyssal_lurker": ["tail_whirl", "lunge_snap", "abyssal_spit"],
	"dusksaw_assassin": ["saw_crescent", "saw_leap", "blink_strike"],
	"void_reaper": ["void_crescent", "soul_drain", "void_nova"],
	"blade_summoner": ["blade_ring", "dash_slash", "dagger_volley"],
	"void_sorceress": ["orb_barrage", "rune_explosion", "soul_nova"],
	"jaw_stalker": ["leap_bite", "bite_grab", "lunge_snap"],
	"forest_colossus": ["slam", "punch_combo", "hoof_stomp"],
	"infernal_ravager": ["slam", "punch_combo", "hoof_stomp"],
	"tusked_behemoth": ["charge_gore", "hoof_stomp", "headbutt_shake"],
	"smoke_wraith": ["shadow_slash", "void_nova", "shadow_slash"],
	"gorgon": ["shadow_slash", "void_nova", "lunge_snap"],
	"blue_tail_ninja": ["blink_strike", "saw_crescent", "dash_slash"],
	"storm_ape": ["slam", "leaping_kick", "punch_combo"],
	"dark_ring_angel": ["shadow_slash", "void_nova", "leaping_kick"],
	"lantern_moth_fae": ["shadow_slash", "void_crescent", "shove"],
	"obsidian_brute": ["punch_combo", "slam", "leg_kick"],
	"frost_yeti": ["slam", "charge_gore", "punch_combo"],
}

func _assert(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("[PASS] %s" % label)
	else:
		_fail += 1
		push_error("[FAIL] %s" % label)

func _initialize() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _run() -> void:
	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_assert(scene != null, "Loaded hollow_pact_world.tscn cleanly")
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(6)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(3)
	if game.player == null:
		_assert(false, "Player spawned (scripts compile)")
		print("WAVE1 ROSTER: %d PASS, %d FAIL" % [_pass, _fail])
		quit(1)
		return

	# 1. PRESETS contract + baked runtime assets
	for k in NEW_KINDS:
		_assert(HollowTacticalAI.TacticalMonster.PRESETS.has(k), "PRESETS has %s" % k)
		var cfg: Dictionary = HollowTacticalAI.TacticalMonster.PRESETS.get(k, {})
		_assert(bool(cfg.get("boss", false)) == (k in BOSS_KINDS), "%s boss flag correct" % k)
		_assert(ResourceLoader.exists("res://assets/hollow_pact/monsters/%s/%s_mesh.res" % [k, k]), "%s baked mesh exists" % k)
		_assert(ResourceLoader.exists("res://assets/hollow_pact/monsters/%s/%s_albedo.png" % [k, k]), "%s albedo texture exists" % k)
	for k in OLD_KINDS:
		_assert(not HollowTacticalAI.TacticalMonster.PRESETS.has(k), "Legacy kind %s removed from PRESETS" % k)

	# 2. Biome + default-world rosters
	var biome_expect := {1: "skullhorn_satyr", 2: "abyssal_lurker", 3: "dusksaw_assassin", 4: "void_reaper", 5: "blade_summoner"}
	for lvl in biome_expect.keys():
		var found := false
		for m in HollowBiomes.BIOME_DEFS[lvl]["mobs"]:
			if String(m["kind"]) == String(biome_expect[lvl]):
				found = true
		_assert(found, "Level %d roster includes %s" % [lvl, biome_expect[lvl]])
	_assert(String(HollowBiomes.BIOME_DEFS[4]["boss_kind"]) == "void_sorceress" and String(HollowBiomes.BIOME_DEFS[4]["boss_name"]) == "Void Sorceress", "Level 4 boss is Void Sorceress (replaces Swamp Sovereign)")
	var bad_in_biomes: Array = []
	for lvl in range(1, 6):
		for m in HollowBiomes.BIOME_DEFS[lvl]["mobs"]:
			if String(m["kind"]) in OLD_KINDS:
				bad_in_biomes.append(String(m["kind"]))
		if OLD_KINDS.has(String(HollowBiomes.BIOME_DEFS[lvl]["boss_kind"])):
			bad_in_biomes.append(String(HollowBiomes.BIOME_DEFS[lvl]["boss_kind"]))
	_assert(bad_in_biomes.is_empty(), "No legacy kinds remain in biome rosters %s" % str(bad_in_biomes))
	var satyr_in_pack := 0
	for m in game.expedition.expedition_enemies:
		if m is HollowTacticalAI.TacticalMonster and (m as HollowTacticalAI.TacticalMonster).monster_kind == "skullhorn_satyr":
			satyr_in_pack += 1
	_assert(satyr_in_pack >= 1, "Default-world pack spawns Skullhorn Satyrs (%d)" % satyr_in_pack)
	var satyr_raider := 0
	for r in game.expedition.city_raiders:
		if r.monster_kind == "skullhorn_satyr":
			satyr_raider += 1
	_assert(satyr_raider >= 1, "City raid raiders include Skullhorn Satyrs (%d)" % satyr_raider)

	# 3. Runtime spawn per kind (far from the hub so no combat starts)
	var vfx_parent: Node = HollowVFX.instance.get_parent()
	var probe_i := 0
	for k in NEW_KINDS:
		probe_i += 1
		var tm := HollowTacticalAI.TacticalMonster.new()
		var arch := "boss" if (k in BOSS_KINDS) else "flanker"
		var lvl := 1
		tm.configure(k, arch, lvl, Vector3(300.0 + float(probe_i) * 4.0, 0.25, 300.0), false, game.player, game.survival, game.world)
		game.expedition.add_child(tm)
		await _wait_frames(3)
		_assert(tm.gait != null and tm.gait.mode == HollowGaitController.RigMode.SCULPT_MOTION, "%s runs SCULPT_MOTION gait" % k)
		var model := tm._visual_mesh.find_child("Model3D", true, false)
		var res_mesh := tm._visual_mesh.find_child("ResMesh", true, false)
		_assert(model != null and res_mesh != null, "%s mounts baked ResMesh sculpt" % k)
		_assert(tm._eyes_node == null, "%s has no primitive eye spheres (painted eyes carried by sculpt)" % k)
		var seen := {}
		for i in 3:
			var mv: Dictionary = tm._pick_telegraph_move(HollowTacticalAI.TacticalMonster.PRESETS[k])
			seen[String(mv["move"])] = true
		var all_seen := true
		for want in EXPECTED_MOVES[k]:
			if not seen.has(want):
				all_seen = false
		_assert(all_seen, "%s rotates its Wave 1 moveset %s" % [k, str(seen.keys())])
		var before := vfx_parent.get_child_count()
		for move_name in EXPECTED_MOVES[k]:
			tm.current_move = move_name
			tm._spawn_wave1_strike_vfx(tm.global_position + Vector3(0.0, 0.1, -2.0), Vector3.FORWARD, 4.0, game.player)
		await _wait_frames(2)
		_assert(vfx_parent.get_child_count() > before, "%s signature strike VFX spawned cleanly" % k)
		tm.queue_free()
		await _wait_frames(2)

	print("==================================================")
	print("WAVE1 ROSTER: %d PASS, %d FAIL" % [_pass, _fail])
	print("==================================================")
	quit(0 if _fail == 0 else 1)
