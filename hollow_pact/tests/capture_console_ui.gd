extends SceneTree
## Captures live GPU screenshots of the Console-Grade UI Overhaul:
## 0. Clean 3D valley backdrop -> build/web/splash_bg.jpg (for custom HTML5 loading screen)
## 1. Kena-style Full-Bleed Live 3D Title Screen (console_1_title_kena.png)
## 2. Gameplay HUD: Sun/Moon Dial, Ivory Pills, Sandrock Hotbar & Circular Brass Radar (console_2_hud_day.png)
## 3. Warm Parchment 4x4 Visual Grid Backpack + Item Inspector (console_3_inventory_parchment.png)
## 4. Warm Parchment Trader Shop with fal item icons (console_4_shop_parchment.png)
## 5. Console Pause Menu over live moonlit night village (console_5_pause_console.png)

const OUT_DIR := "c:/dev/games/the-forgotten-godot/screenshots"

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	if filename.ends_with(".jpg"):
		img.save_jpg(filename, 0.90)
	else:
		img.save_png(OUT_DIR + "/" + filename)
	print("[UI SNAP] Saved: ", filename)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	DirAccess.make_dir_recursive_absolute("c:/dev/games/the-forgotten-godot/build/web")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _wait_frames(22)

	# Seed a rich sample inventory & coin pouch so HUD hotbar, Backpack & Shop look alive!
	HollowWorldState.money = 185
	HollowWorldState.equipped_weapon = "iron_blade"
	HollowWorldState.add_item("cooked_meat", 3)
	HollowWorldState.add_item("fish_perch", 4)
	HollowWorldState.add_item("cooked_fish", 2)
	HollowWorldState.add_item("water_flask", 3)
	HollowWorldState.add_item("swamp_brew", 1)
	HollowWorldState.add_item("bandage", 2)
	HollowWorldState.add_item("medicine", 1)
	HollowWorldState.add_item("pelt", 3)
	HollowWorldState.add_item("iron_blade", 1)
	HollowWorldState.add_item("lantern", 1)
	HollowWorldState.add_item("relic_1", 1)
	HollowWorldState.fish_caught_count = 6
	HollowWorldState.beasts_hunted_count = 3
	HollowWorldState.shifts_completed_count = 2

	# 0. Clean 3D valley beauty shot (no HUD/title/world labels) for HTML5 loading screen backdrop!
	game.hud.close_all_modals(false)
	game.hud.set_gameplay_hud_visible(false)
	game._set_world_labels_visible(false)
	if game.hud._narration_panel != null:
		game.hud._narration_panel.visible = false
	game.player.global_position = Vector3(-4.5, 0.25, 18.0)
	game.player.yaw = -0.14
	game.player.pitch = -0.02
	HollowWorldState.time_of_day = 16.8
	if game.day_night != null:
		game.day_night.apply_now()
	await _wait_frames(10)
	await _snap("c:/dev/games/the-forgotten-godot/build/web/splash_bg.jpg")

	# 1. Kena-style Full-Bleed Live 3D Title Screen
	game._enter_title_screen()
	game.player.yaw = -0.14
	game.player.pitch = -0.02
	await _wait_frames(12)
	await _snap("console_1_title_kena.png")

	# 2. Gameplay HUD (Morning Sunlight, Outlanders Sun/Moon Dial, Sandrock Hotbar + Brass Radar!)
	game.skip_title_screen()
	if game.hud._narration_panel != null:
		game.hud._narration_panel.visible = false
	HollowWorldState.time_of_day = 10.6
	if game.day_night != null:
		game.day_night.apply_now()
	game.player.global_position = Vector3(2.0, 0.25, 10.0)
	game.player.yaw = 0.05
	game.player.pitch = -0.10
	game.hud.update_status("The Deserted Village", false, "MQ1 — Speak with The Trader")
	game.hud.set_prompt("[E] Inspect Village Notice Board")
	await _wait_frames(12)
	await _snap("console_2_hud_day.png")

	# 3. Warm Parchment 2-Column Visual Grid Backpack + Item Inspector
	game.hud.open_backpack()
	await _wait_frames(18)
	await _snap("console_3_inventory_parchment.png")

	# 4. Warm Parchment Trader's Post Shop with fal icons
	game.hud.open_shop("trader_post")
	await _wait_frames(18)
	await _snap("console_4_shop_parchment.png")

	# 5. Console Pause Menu over live moonlit night scene
	HollowWorldState.time_of_day = 22.5
	if game.day_night != null:
		game.day_night.apply_now()
	game.hud.open_pause_menu()
	await _wait_frames(18)
	await _snap("console_5_pause_console.png")

	quit(0)
