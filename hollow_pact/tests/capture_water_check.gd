extends SceneTree
## Live GPU verification of:
## 1. Bayou Swamp matching eL4-4jm5ruzYVkvU.mp4 (Flooded Cypresses, Spanish Moss, Cattails, Lily Pads, Bayou Mist)
## 2. Waterfall Source Stream & Highland Alpine Gorge spilling over Curved Crest
## 3. Heroine mid-stroke Two-Hand Breaststroke Swimming IN the river + dual hand ripples
## 4. Underwater / Inside-the-Water view (pebbled riverbed, swaying underwater weeds, underwater optics)
## 5. Restored Sunlit River & Bayou Swamp

const OUT_DIR := "c:/dev/games/the-forgotten-godot/screenshots"

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("[BAYOU SNAP] Saved: ", filename)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _wait_frames(20)

	game.skip_title_screen()
	game.hud.set_gameplay_hud_visible(false)
	if game.hud._narration_panel != null:
		game.hud._narration_panel.visible = false
	game._set_world_labels_visible(false)

	# 1. Golden-dusk Bayou Swamp matching reference video eL4-4jm5ruzYVkvU.mp4!
	HollowWorldState.time_of_day = 18.2
	if game.day_night != null: game.day_night.apply_now()
	game.player.global_position = Vector3(-47.5, 0.25, -16.0)
	game.player.yaw = 1.05
	game.player.pitch = -0.06
	await _wait_frames(24)
	await _snap("bayou_1_swamp_reference.png")

	# 2. Highland Mountain Source Stream & Alpine Gorge spilling over the Waterfall Crest!
	HollowWorldState.time_of_day = 10.5
	if game.day_night != null: game.day_night.apply_now()
	game.player.global_position = Vector3(12.0, 7.8, -68.0)
	game.player.yaw = -1.10
	game.player.pitch = 0.26
	await _wait_frames(18)
	await _snap("bayou_2_waterfall_source.png")

	# 3. Heroine Actively Swimming IN the Center of the River (Two-Hand Breaststroke Mid-Sweep!)
	game.player.global_position = Vector3(14.0, -1.05, -34.0)
	game.player.yaw = PI * 0.5
	game.player.pitch = -0.22
	game.player._desired_spring = 3.2
	game.player.auto_move = Vector2(0.0, -1.0)
	for _f in 22:
		await physics_frame
		await process_frame
	# Capture right during peak wide two-hand breaststroke outsweep!
	game.player._swim_stroke_t = 0.44
	await _wait_frames(3)
	await _snap("bayou_3_swimming_twohand.png")
	game.player.auto_move = Vector2.ZERO

	# 4. Restored Sunlit River, Underwater Weeds, Wet Pebbled Bed & Bayou Swamp!
	game.finale_manager.trigger_world_transformation(true)
	game.hud.close_all_modals(false)
	game.hud.set_gameplay_hud_visible(false)
	HollowWorldState.time_of_day = 10.5
	if game.day_night != null: game.day_night.apply_now()

	# Inside-the-water submerged camera angle looking across riverbed weeds & pebbles
	game.player.global_position = Vector3(8.5, -1.05, -34.0)
	game.player.yaw = 1.45
	game.player.pitch = 0.22
	game.player._desired_spring = 2.1
	await _wait_frames(18)
	await _snap("bayou_4_underwater_inside.png")

	# Restored Bayou Swamp view from East Dock showing Cypresses, Lily Pads, Cattails & Mirror Water!
	game.player._desired_spring = 4.4
	game.player.global_position = Vector3(-47.0, 0.25, -22.0)
	game.player.yaw = 1.18
	game.player.pitch = -0.10
	await _wait_frames(18)
	await _snap("bayou_5_restored_river_swamp.png")

	quit(0)
