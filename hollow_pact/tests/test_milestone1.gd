extends SceneTree
## Automated verification suite for Milestone 1: World Blockout & Universal Interaction.
## Run: Godot --headless --path . -s res://hollow_pact/tests/test_milestone1.gd

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % label)

func _step_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== The Hollow Pact: Milestone 1 Verification ===")
	var packed: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	_check(packed != null, "Load hollow_pact_world.tscn")
	if packed == null:
		quit(1)
		return

	var game: HollowGame = packed.instantiate()
	root.add_child(game)
	await _step_physics(6)

	var world: HollowWorldBuilder = game.world
	var player: HollowPlayer = game.player
	var hud: HollowHUD = game.hud

	# 1. Verify all 6 connected greybox zones exist and detect properly
	_check(world != null and player != null and hud != null, "World, Player, and HUD initialized")
	_check(world.zone_centers.size() == 6, "All 6 zones registered (%d/6)" % world.zone_centers.size())
	_check(world.get_zone_at(world.zone_centers["village"]) == "Revived City Hub", "Zone 1 detected: Revived City Hub (renamed from Deserted Village in the Dec 14 revived-city expansion)")
	_check(world.get_zone_at(world.zone_centers["traders_post"]) == "The Trader's Post", "Zone 2 detected: The Trader's Post")
	_check(world.get_zone_at(world.zone_centers["swamp"]) == "The Swamp & Waterways", "Zone 3 detected: The Swamp & Waterways")
	_check(world.get_zone_at(world.zone_centers["swamp_island"]) == "The Swamp Island House", "Zone 4 detected: The Swamp Island House")
	_check(world.get_zone_at(world.zone_centers["deep_woods"]) == "The Deep Woods & Bush Tracks", "Zone 5 detected: The Deep Woods & Bush Tracks")
	_check(world.get_zone_at(world.zone_centers["tower_hills"]) == "The Tower & Cursed Hills", "Zone 6 detected: The Tower & Cursed Hills")

	# 2. Verify strict Phase 1 VisualMesh decoupling rule across entities
	_check(player.get_node_or_null("VisualMesh") != null, "Player isolates visuals inside child VisualMesh")
	var all_houses_decoupled := true
	for hid in world.houses:
		var h: HollowHouse = world.houses[hid]
		if h.get_node_or_null("VisualMesh") == null:
			all_houses_decoupled = false
	_check(all_houses_decoupled and world.houses.size() >= 6, "All %d enterable houses isolate visuals in VisualMesh" % world.houses.size())

	var interactables := get_nodes_in_group(Interactable.GROUP_NAME)
	var all_inter_decoupled := true
	for n in interactables:
		var vm := n.find_child("VisualMesh", true, false)
		if vm == null:
			all_inter_decoupled = false
			push_error("Missing VisualMesh on interactable: %s" % n.name)
	_check(all_inter_decoupled and interactables.size() >= 20, "All %d interactables have VisualMesh child" % interactables.size())

	# 3. Verify Awakening House door interaction & walking through open doorway
	var wake_house: HollowHouse = world.houses["awakening_house"]
	var door_pos := wake_house.front_door.get_interaction_point()
	player.global_position = Vector3(door_pos.x, 0.25, door_pos.z + 1.4)
	player.yaw = 0.0
	await _step_physics(4)
	_check(player.focused_interactable == wake_house.front_door, "Player focuses Awakening House front door")
	var open_res := player.try_interact()
	_check(bool(open_res.get("ok", false)) and wake_house.front_door.is_open, "Pressing [E] opens Awakening House door")
	await _step_physics(25)  # allow door hinge to swing open

	# Walk straight North through the open doorway into the Village exterior
	player.auto_move = Vector2(0.0, -1.0)
	await _step_physics(45)
	player.auto_move = Vector2.ZERO
	_check(player.global_position.z < door_pos.z - 1.0, "Player walked through open doorway into Village (z=%.2f < %.2f)" % [player.global_position.z, door_pos.z - 1.0])

	# 4. Verify Pickup & Inspectable Ledger/Note
	var bandage: InteractablePickup = wake_house.get_node("Pickup_starter_bandage")
	player.global_position = bandage.global_position + Vector3(-1.0, 0.1, 0.0)
	await _step_physics(4)
	var pick_res := player.try_interact()
	_check(bool(pick_res.get("picked_up", false)) and HollowWorldState.has_item("bandage"), "Picked up Field Bandage via IInteractable")

	var note: InteractableInspect = wake_house.get_node("Inspect_awakening_note")
	player.global_position = note.global_position + Vector3(-1.1, 0.1, 0.0)
	await _step_physics(4)
	var insp_res := player.try_interact()
	_check(bool(insp_res.get("inspect", false)) and HollowWorldState.has_flag("read_awakening_note") and hud.inspect_open, "Inspected Awakening Note & opened HUD modal")
	hud.close_inspect()
	player.controls_enabled = true

	# 5. Verify Bed Sleep interaction (advances time, clears fatigue, updates respawn)
	var bed: InteractableBed = wake_house.get_node("Bed_awakening_bed")
	HollowWorldState.fatigue = 75.0
	var time_before := HollowWorldState.time_of_day
	player.global_position = bed.global_position + Vector3(1.4, 0.1, 0.0)
	await _step_physics(4)
	var sleep_res := player.try_interact()
	_check(bool(sleep_res.get("slept", false)) and HollowWorldState.fatigue == 0.0 and HollowWorldState.time_of_day > time_before, "Slept in Bed: cleared fatigue & advanced time (%.1f -> %.1f)" % [time_before, HollowWorldState.time_of_day])

	# 6. Verify Locked Back Room Door gating on Swamp Island House
	var island_house: HollowHouse = world.houses["swamp_island_house"]
	var back_door: InteractableDoor = island_house.back_room_door
	var locked_res := back_door.interact(player)
	_check(not bool(locked_res.get("ok", false)) and bool(locked_res.get("locked", false)) and not back_door.is_open, "Locked back room door blocks entry without quest flag")
	HollowWorldState.set_flag("island_backroom_unlocked", true)
	var unlock_res := back_door.interact(player)
	_check(bool(unlock_res.get("ok", false)) and back_door.is_open, "Back room door unlocks and opens once flag is set")

	# 7. Verify Swamp Boat boarding, steering across water, and safe Island Dock disembark
	var boat: SwampBoat = world.boats[0]
	player.global_position = Vector3(-57.0, 0.35, -20.0)  # Standing on East Swamp Dock tip
	player.yaw = PI * 0.5  # Facing West toward Swamp Boat
	await _step_physics(4)
	_check(player.focused_interactable == boat, "Player focuses Swamp Boat from East Swamp Dock")
	var board_res := player.try_interact()
	_check(bool(board_res.get("boarded", false)) and player.current_boat == boat, "Boarded Swamp Boat via [E]")

	var boat_start := boat.global_position
	# Row West & slightly North toward Swamp Island (-98, -52)
	player.auto_move = Vector2(0.0, -1.0)
	await _step_physics(90)
	player.auto_move = Vector2(0.45, -1.0)  # Turn right (North-West)
	await _step_physics(90)
	player.auto_move = Vector2.ZERO
	_check(boat.global_position.distance_to(boat_start) > 12.0, "Boat steered smoothly across swamp water (moved %.1f m)" % boat.global_position.distance_to(boat_start))

	# Move boat near Island Dock and disembark onto Swamp Island
	boat.global_position = Vector3(-79.5, HollowWorldBuilder.WATER_Y, -52.0)
	await _step_physics(2)
	var disembark_res := player.try_interact()
	_check(bool(disembark_res.get("disembarked", false)) and player.current_boat == null, "Disembarked Swamp Boat via [E]")
	_check(world.get_zone_at(player.global_position) == "The Swamp Island House", "Disembarked safely on Swamp Island Dock (%s)" % str(player.global_position))

	# 8. Verify Walking seamlessly up Tower Ridge Ramp onto Tower Plateau & inspecting all 3 Pedestals
	player.global_position = Vector3(0.0, 0.25, -70.0)
	player.yaw = 0.0
	player.auto_move = Vector2(0.0, -1.0)
	player.auto_sprint = true
	await _step_physics(240)
	player.auto_move = Vector2.ZERO
	player.auto_sprint = false
	_check(player.global_position.y >= HollowWorldBuilder.TOWER_PLATEAU_Y - 0.3 and player.global_position.z <= -98.0, "Walked up Tower Ridge Ramp onto plateau (pos=%s)" % str(player.global_position))
	_check(world.get_zone_at(player.global_position) == "The Tower & Cursed Hills", "Entered Zone 6: The Tower & Cursed Hills")
	_check(world.pedestals.size() == 3, "All 3 Relic Ornament Pedestals present at Tower")

	for i in world.pedestals.size():
		var ped: InteractableInspect = world.pedestals[i]
		var pres := ped.interact(player)
		_check(bool(pres.get("inspect", false)) and HollowWorldState.has_flag("inspected_tower_pedestal_%d" % (i + 1)), "Inspected Tower Relic Pedestal %d" % (i + 1))
	hud.close_all_modals()

	# 9. Verify Basic Melee Attack executes cleanly (after catching breath post-sprint)
	await _step_physics(90)
	var attacked := [false]
	player.attack_performed.connect(func(_hits): attacked[0] = true)
	player.perform_attack()
	_check(attacked[0], "Player basic melee attack executed cleanly")

	print("=== Milestone 1 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
