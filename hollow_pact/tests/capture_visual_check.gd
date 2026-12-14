extends SceneTree
## Captures 4 real rendered GPU screenshots of HollowPactWorld for visual quality verification.

const OUT_DIR := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch/visual_check"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed := load("res://hollow_pact/scenes/hollow_pact_world.tscn") as PackedScene
	var game := packed.instantiate() as HollowGame
	root.add_child(game)
	await process_frame
	await process_frame
	# Ensure nice bright late-morning sunlit time (10:45 AM, exact reference video clock!)
	HollowWorldState.time_of_day = 10.75
	if game.day_night != null:
		game.day_night.apply_now()
	if game.hud != null:
		game.hud.visible = true

	# Let frames settle & shaders compile
	for _i in 12:
		await process_frame

	# Shot 1: Final Branded Title Screen with fal Game Icon Emblem!
	HollowWorldState.time_of_day = 10.75
	HollowWorldState.is_night = false
	if game.day_night != null:
		game.day_night.apply_now()
	for _i in 8:
		await process_frame
	_save_shot("final_1_title_emblem.png")

	# Dismiss Title Screen -> Capture Furnished House Interiors (Tavern & Awakening Cottage)!
	game.skip_title_screen()
	if game.finale_manager != null:
		game.finale_manager.trigger_world_transformation(true)
	if game.hud != null:
		game.hud.close_all_modals()
	HollowWorldState.time_of_day = 10.75
	if game.day_night != null:
		game.day_night.apply_now()

	# Shot 2: Inside the Village Tavern (Bar Counter, Oak Barrels, Tankards, Stone Hearth Fireplace, Rug, Rafters!)
	var tavern: HollowHouse = game.world.houses.get("village_tavern", null)
	if tavern != null:
		game.player.global_position = tavern.to_global(Vector3(-0.6, 0.25, 2.2))
		game.player.yaw = tavern.rotation.y - 0.35
		game.player.pitch = -0.06
		game.player._visual_mesh.rotation.y = game.player.yaw
		game.player.first_person = true
		game.player._visual_mesh.visible = false
	for _i in 10:
		await process_frame
	_save_shot("final_2_tavern_interior.png")

	# Shot 3: Inside the Awakening Cottage (Stone Hearth, Writing Table, Wall Shelf, Woven Rug, Bed!)
	var awake: HollowHouse = game.world.houses.get("awakening_house", null)
	if awake != null:
		game.player.global_position = awake.to_global(Vector3(-1.4, 0.25, 1.6))
		game.player.yaw = awake.rotation.y - 0.72
		game.player.pitch = -0.08
		game.player._visual_mesh.rotation.y = game.player.yaw
	for _i in 10:
		await process_frame
	_save_shot("final_3_cottage_interior.png")

	print("=== CAPTURED 3 FINAL TITLE & INTERIOR GPU SCREENSHOTS ===")
	quit(0)

func _save_shot(filename: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("Saved: ", filename, " (", img.get_width(), "x", img.get_height(), ")")
