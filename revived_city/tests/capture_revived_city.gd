extends SceneTree
## Live GPU visual verification of Revived City Action-RPG Phase 1 Greybox Prototype.

const OUT_DIR := "c:/dev/games/the-forgotten-godot/screenshots"

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("[RC SNAP] Saved: ", filename)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load("res://revived_city/scenes/revived_city_main.tscn")
	var game: RCGame = packed.instantiate()
	root.add_child(game)
	await _wait_frames(12)

	# 1. Vibrant Sunlit Revived City Hub (Houses, Campfire, Captain, Day/Night Shrine, North Gate)
	game._on_player_interacted(game.world.captain_npc)
	game.player.global_position = Vector3(0.0, 0.25, 22.0)
	game.player.yaw = 0.0
	game.player.pitch = -0.22
	await _wait_frames(10)
	await _snap("rc_1_city_hub_day.png")

	# 2. Shallow River Crossing Combat + Cyan Slash Arc + Yellow/Orange Ground Telegraphs in NIGHT MODE!
	game.apply_day_night_mode(true)
	game.player.global_position = Vector3(4.0, -0.35, -44.0)
	game.player.yaw = 0.28
	game.player.pitch = -0.32
	for _i in 35:
		await physics_frame
		await process_frame
	game.player.perform_whirlwind_slash()
	await _wait_frames(4)
	await _snap("rc_2_river_combat_night.png")

	# 3. Alpha Pack Beast Boss Fight with Top-Center Boss Health Bar & Orange Circle Slam Telegraph!
	game.apply_day_night_mode(false)
	game.player.global_position = RCWorld.BOSS_ARENA_POS + Vector3(0.0, 0.25, 9.5)
	game.player.yaw = 0.0
	game.player.pitch = -0.28
	for _i in 40:
		await physics_frame
		await process_frame
	await _snap("rc_3_alpha_boss_telegraph.png")

	quit(0)
