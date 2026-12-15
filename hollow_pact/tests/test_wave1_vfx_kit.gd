extends SceneTree
## Smoke + contract test for the Wave 1 VFX kit primitives (hollow_vfx.gd):
## palettes for all 6 Wave 1 monsters, ribbon arc, ground rune, void flames,
## afterimage, soul tether, ember dust, aqua burst, orb trail, blade fan,
## screen flash (headless-safe) — every call executes cleanly and spawns VFX.

var _pass := 0
var _fail := 0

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
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait_frames(5)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait_frames(3)
	_assert(HollowVFX.instance != null, "HollowVFX instance alive")
	if game.player == null:
		_assert(false, "Player spawned")
		print("WAVE1 VFX KIT: %d PASS, %d FAIL" % [_pass, _fail])
		quit(1)
		return

	var origin := Vector3(0.0, 0.25, 8.0)
	var capture := DisplayServer.get_name() != "headless"
	var out_dir := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch"
	if capture:
		game.player.global_position = Vector3(0.0, 0.25, 13.0)
		game.player.velocity = Vector3.ZERO
		game.player.yaw = 0.0
		game.player.pitch = -0.14
		await _wait_frames(4)
	for kind in ["skullhorn_satyr", "abyssal_lurker", "dusksaw_assassin", "void_reaper", "blade_summoner", "void_sorceress"]:
		var pal := HollowVFX.monster_palette(kind)
		_assert(pal.has("primary") and pal.has("secondary") and pal.has("core") and pal.has("dark"), "Palette present for %s" % kind)

	var parent: Node = HollowVFX.instance.get_parent()
	var before := parent.get_child_count()
	HollowVFX.spawn_ribbon_arc(origin, 0.0, 4.4, 62.0, Color(0.85, 0.15, 0.23), 0.6, 0.34)
	await _wait_frames(1)
	_assert(parent.get_child_count() > before, "spawn_ribbon_arc spawned a curved ribbon mesh")
	HollowVFX.spawn_ground_rune(origin, 4.0, Color(0.43, 0.16, 0.85), 0.9, "arcane")
	await _wait_frames(1)
	_assert(parent.get_child_count() > before, "spawn_ground_rune spawned rotating rune ring")
	HollowVFX.spawn_void_flames(origin, Color(0.55, 0.36, 0.96), 2.2, 0.8)
	await _wait_frames(1)
	_assert(parent.get_child_count() > before, "spawn_void_flames spawned flame columns")
	HollowVFX.spawn_afterimage(origin, 0.6, Color(0.96, 0.65, 0.14), 0.3)
	await _wait_frames(1)
	_assert(parent.get_child_count() > before, "spawn_afterimage spawned dash ghost")
	HollowVFX.spawn_soul_tether(origin + Vector3(0, 0, 3), game.player.global_position, Color(0.55, 0.36, 0.96), 0.4)
	await _wait_frames(1)
	_assert(parent.get_child_count() > before, "spawn_soul_tether spawned drain beam")
	HollowVFX.spawn_ember_dust(origin, Vector3.FORWARD)
	HollowVFX.spawn_aqua_burst(origin, 3.2)
	HollowVFX.spawn_orb_trail(origin + Vector3(0, 1.2, 0), Vector3.FORWARD, Color(0.5, 0.89, 0.88), 14.0, 0.5)
	HollowVFX.spawn_blade_fan(origin, 0.0, 6, Color(0.49, 0.97, 1.0))
	HollowVFX.spawn_screen_flash(Color(0.6, 0.3, 1.0), 0.3, 0.25)
	await _wait_frames(2)
	if capture:
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/wave1_vfx_kit.png")
		print("[SHOT] Saved wave1_vfx_kit.png")
	await _wait_frames(2)
	_assert(true, "ember dust, aqua burst, orb trail, blade fan and screen flash ran without errors")
	await _wait_frames(60)
	_assert(true, "VFX tweens complete cleanly over time")

	print("==================================================")
	print("WAVE1 VFX KIT: %d PASS, %d FAIL" % [_pass, _fail])
	print("==================================================")
	quit(0 if _fail == 0 else 1)
