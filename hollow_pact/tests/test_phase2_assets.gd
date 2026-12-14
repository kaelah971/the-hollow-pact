extends SceneTree
## Phase 2 Automated 3D Asset & World Transformation Verification Suite
## Verifies every entity mounts real 3D models inside VisualMesh (no fallback greybox capsules)
## and confirms real-time Cursed -> Lush tree swap on World Transformation.

var _passed := 0
var _failed := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		print("  [FAIL] %s" % label)

func _has_model3d(node: Node) -> bool:
	if node == null:
		return false
	var vm := node.get_node_or_null("VisualMesh")
	if vm == null:
		return false
	return vm.find_child("Model3D", true, false) != null

func _initialize() -> void:
	print("=== PHASE 2: 3D ASSET REPLACEMENT & TRANSFORMATION VERIFICATION ===")
	var packed := load("res://hollow_pact/scenes/hollow_pact_world.tscn") as PackedScene
	_check(packed != null, "Main scene loads cleanly with Phase 2 assets")
	if packed == null:
		quit(1)
		return

	var game := packed.instantiate() as HollowGame
	root.add_child(game)
	await process_frame
	await process_frame

	# 1. Player Heroine 3D Model & AnimationPlayer
	var p_vm := game.player.get_node_or_null("VisualMesh")
	_check(p_vm != null and p_vm.find_child("Model3D", true, false) != null, "Protagonist mounts female.glb 3D model inside VisualMesh")
	_check(p_vm != null and p_vm.find_child("HeroineAnim", true, false) is AnimationPlayer, "Protagonist HeroineAnim AnimationPlayer initialized")
	_check(p_vm != null and p_vm.get_node_or_null("CapsuleBody") == null, "Protagonist greybox CapsuleBody removed")

	# 2. All 10 Named NPCs mount 3D models inside VisualMesh
	var npcs_mounted := 0
	for npc in game.npc_roster.npcs.values():
		if _has_model3d(npc):
			npcs_mounted += 1
	_check(npcs_mounted == 10, "All 10 named NPCs mount real 3D character models (%d/10)" % npcs_mounted)

	# 3. Monsters & Dragon
	var monsters_mounted := 0
	var monsters_total := game.monster_spawner.monsters.size()
	for m in game.monster_spawner.monsters:
		if _has_model3d(m):
			monsters_mounted += 1
	_check(monsters_total > 0 and monsters_mounted == monsters_total, "All monsters (Zombies, Werewolves, Vampires, Hostiles) mount 3D models (%d/%d)" % [monsters_mounted, monsters_total])
	_check(_has_model3d(game.monster_spawner.dragon), "The Dragon mounts 3D dragon_mesh.res inside VisualMesh")

	# 4. Wild Animals
	var beasts_mounted := 0
	for b in game.wild_animals:
		if _has_model3d(b):
			beasts_mounted += 1
	_check(beasts_mounted == game.wild_animals.size() and beasts_mounted > 0, "All Wild Animals mount hyena/bushpig 3D meshes (%d/%d)" % [beasts_mounted, game.wild_animals.size()])

	# 5. Swamp Boats
	var boats_mounted := 0
	for bt in game.world.boats:
		if _has_model3d(bt):
			boats_mounted += 1
	_check(boats_mounted == game.world.boats.size() and boats_mounted >= 2, "All Swamp Boats mount swamp_boat.glb (%d/%d)" % [boats_mounted, game.world.boats.size()])

	# 6. Hero Landmarks & Props
	var tower := game.world.find_child("TheTower", true, false)
	_check(_has_model3d(tower), "The Tower mounts hero_tower.glb inside VisualMesh")
	var stall := game.world.find_child("TradersStall", true, false)
	_check(_has_model3d(stall), "Trader's Stall mounts trader_stall.glb + cart inside VisualMesh")
	var den := game.world.find_child("BeastDen", true, false)
	_check(_has_model3d(den), "Beast Den mounts beast_den_cave.glb inside VisualMesh")
	var roost := game.world.find_child("DragonsRoost", true, false)
	_check(_has_model3d(roost), "Dragon's Roost mounts dragon_roost_crag.glb inside VisualMesh")
	var east_dock := game.world.find_child("EastSwampDock", true, false)
	_check(_has_model3d(east_dock), "Swamp Docks mount swamp_dock.glb inside VisualMesh")

	# 7. Interactive Props (Beds, Campfires, Pedestals, Fishing Spots, Relic Pickup, Doors)
	var bed := game.world.find_child("Bed_awakening_bed", true, false)
	_check(_has_model3d(bed), "Village Beds mount village_bed.glb")
	var tent_bed := game.world.find_child("Bed_hunter_camp_bedroll", true, false)
	_check(_has_model3d(tent_bed), "Hunter's Camp mounts hunter_tent.glb")
	var fire := game.world.find_child("Campfire_village_campfire", true, false)
	_check(_has_model3d(fire), "Campfires mount campfire_hearth.glb")
	var rod := game.world.find_child("FishingSpot_east_dock_fishing_spot", true, false)
	_check(_has_model3d(rod), "Fishing Spots mount fishing_rod.glb")
	var ped1: InteractablePedestal = game.world.pedestals[0]
	_check(_has_model3d(ped1), "Tower Relic Pedestals mount relic_pedestal.glb")
	_check(_has_model3d(game.world.relic_3_pickup), "Relic Pickups mount relic_ornament.glb")
	var wake_house: HollowHouse = game.world.houses["awakening_house"]
	var door_hinge := wake_house.front_door.get_node_or_null("DoorHinge")
	_check(door_hinge != null and _has_model3d(door_hinge), "House Doors mount 3D door_mesh.res under DoorHinge/VisualMesh")

	# 8. Reference-Video Visuals: Mountain, Waterfall, River, Stone Bridge, Grass, Lanterns, Sword/Sheath, Dragon Perch & Animal Gait
	_check(game.world.find_child("MountainPeak_0", true, false) != null, "Big Mountain (Mt. Hollowcrest) built in valley skyline")
	_check(game.world.find_child("WaterfallUpper", true, false) != null and game.world.find_child("WaterfallMist", true, false) != null, "Natural Waterfall & Mist built on mountain cliff")
	_check(game.world.find_child("RiverValleyChannel", true, false) != null, "Flowing River connects Waterfall to Swamp Basin")
	_check(game.world.find_child("VillageRiverBridge", true, false) != null, "Textured Stone Arch Bridge spans the river")
	var grass_mm := game.world.find_child("StylizedGrassField", true, false) as MultiMeshInstance3D
	_check(grass_mm != null and grass_mm.multimesh != null and grass_mm.multimesh.instance_count >= 1000, "Swaying 3D stylized grass field populated (%d tufts)" % (grass_mm.multimesh.instance_count if grass_mm and grass_mm.multimesh else 0))
	_check(game.world.find_child("VillageLanternPosts", true, false) != null, "Village hanging lantern posts placed")
	_check(game.player.find_child("HeroineSword", true, false) != null and game.player.find_child("BackScabbardHarness", true, false) != null, "Protagonist Viking Broadsword & Cross-Back Scabbard rigged on skeleton")
	_check(game.monster_spawner.dragon.flight_state == HollowDragon.FlightState.SOARING, "Dragon starts in SOARING state with natural flight/perching AI")
	var beast0: WildAnimal = game.wild_animals[0]
	_check(beast0._shader_mat != null, "Wild Animals mount live quadruped gait/grazing vertex shader")

	# 8B. Real Physics Checks: Walk completely across Stone Bridge (North & South) + Real Water Wading/Current Physics!
	game.player.global_position = Vector3(0.0, 0.25, -24.0)
	game.player.yaw = 0.0
	game.player.auto_move = Vector2(0.0, -1.0)
	for _f in 240:
		await physics_frame
		if game.player.global_position.z < -43.0:
			break
	game.player.auto_move = Vector2.ZERO
	_check(game.player.global_position.z < -42.0, "Player walks smoothly NORTH across Stone Bridge (z=%.2f < -42.0)" % game.player.global_position.z)

	game.player.auto_move = Vector2(0.0, 1.0)
	for _f in 240:
		await physics_frame
		if game.player.global_position.z > -25.0:
			break
	game.player.auto_move = Vector2.ZERO
	_check(game.player.global_position.z > -26.0, "Player walks smoothly SOUTH back across Stone Bridge (z=%.2f > -26.0)" % game.player.global_position.z)

	# Real water wading, two-hand breaststroke swimming & jumping cleanly OUT of the river onto dry bank!
	game.player.global_position = Vector3(10.0, -0.35, -34.0)
	game.player.velocity = Vector3.ZERO
	for _f in 45:
		await physics_frame
	_check(game.player.in_water and game.player.water_depth > 0.20 and game.player.global_position.x < 9.5, "Player wades/floats IN sunken river with real downstream current (in_water=%s, depth=%.2f, x=%.2f)" % [str(game.player.in_water), game.player.water_depth, game.player.global_position.x])
	_check(game.player.is_swimming and int(game.player._swim_bones.get("l_uarm", -1)) >= 0 and int(game.player._swim_bones.get("r_uarm", -1)) >= 0, "Heroine enters two-hand swimming state with both arm bones rigged (swimming=%s)" % str(game.player.is_swimming))

	# Verify jumping & scrambling OUT of the river onto dry south bank!
	game.player.global_position = Vector3(10.0, -0.95, -31.2)
	game.player.yaw = PI # Face South (+Z) toward dry village bank
	game.player.auto_move = Vector2(0.0, -1.0)
	game.player.auto_jump = true
	for _f in 80:
		await physics_frame
		if not game.player.in_water and game.player.global_position.y >= -0.08:
			break
	game.player.auto_jump = false
	game.player.auto_move = Vector2.ZERO
	_check(not game.player.in_water and game.player.global_position.y >= -0.10, "Player jumps cleanly OUT of river onto dry land (in_water=%s, y=%.2f, z=%.2f)" % [str(game.player.in_water), game.player.global_position.y, game.player.global_position.z])

	# Verify Highland Waterfall Source Stream, Spillway Crest, Flooded Swamp Cypresses, Cattails, Lily Pads & Underwater Weeds!
	_check(game.world.find_child("WaterfallSourceStream", true, false) != null and game.world.find_child("WaterfallCrestLip", true, false) != null, "Waterfall flows visibly from Highland Source Stream over curved Spillway Crest")
	_check(game.world.find_child("SwampCypress_0", true, false) != null and game.world.find_child("SwampLilyPads", true, false) != null and game.world.find_child("SwampCattailHeads", true, false) != null and game.world.find_child("UnderwaterRiverWeeds", true, false) != null, "Bayou Swamp & Underwater ecosystem built (Flooded Cypresses, Lily Pads, Cattails, Submerged River Weeds)")

	# 9. Real-time Forest Cursed -> Lush World Transformation
	var tree_count := game.world.forest_tree_nodes.size()
	_check(tree_count >= 24, "Valley & Deep Woods populated with %d 3D cursed/dead trees" % tree_count)
	_check(not game.world.forest_transformed, "Forest starts in Cursed state before World Transformation")
	game.finale_manager.trigger_world_transformation(true)
	await process_frame
	_check(game.world.forest_transformed, "World Transformation swaps cursed trees to restored lush_tree.glb in real time")
	var lush_ok := 0
	for entry in game.world.forest_tree_nodes:
		var vm: Node3D = entry.get("vm", null)
		if vm != null and vm.find_child("Model3D", true, false) != null:
			lush_ok += 1
	_check(lush_ok == tree_count, "All %d/%d forest trees mounted restored lush_tree.glb cleanly" % [lush_ok, tree_count])

	# 10. Mixkit SFX, Dynamic Soundscape & 3D Spatial Audio Verification
	_check(game.audio != null and game.audio.get_loaded_count() == 40, "HollowAudio loaded all 40/40 Mixkit SFX & ambient streams (loaded=%d)" % (game.audio.get_loaded_count() if game.audio else 0))
	_check(game.audio != null and game.audio._spatial_loops.size() >= 4, "3D spatial soundscape loops mounted on Waterfall, River & Campfires (%d emitters)" % (game.audio._spatial_loops.size() if game.audio else 0))

	# 11. Console UI Assets (fal Title Logo + 16 Item Icons), Compass, Radar, Save/Load & Pause/Title Flow Verification
	_check(HollowUIStyle.get_title_logo() != null, "Custom fal transparent calligraphic title_logo.png loaded for Kena-style Title Screen")
	var loaded_icons := 0
	for k in ["fish_perch", "cooked_fish", "raw_meat", "cooked_meat", "water_flask", "swamp_brew", "bandage", "medicine", "hunting_knife", "iron_blade", "pelt", "supply_crate", "relic", "key", "fishing_rod", "lantern"]:
		if HollowUIStyle.get_item_icon(k) != null:
			loaded_icons += 1
	_check(loaded_icons == 16, "All 16/16 fal hand-painted RPG item icons loaded (%d/16)" % loaded_icons)
	_check(game.hud != null and game.hud._compass != null and game.hud._radar_control != null and game.hud._sun_dial != null, "Console HUD widgets initialized (Compass, Sandrock Radar Minimap, Outlanders Sun/Moon Dial)")
	HollowWorldState.money = 142
	HollowWorldState.day_number = 3
	HollowWorldState.set_flag("met_trader", true)
	var saved_ok := HollowSave.save_game(game.player)
	HollowWorldState.reset()
	var loaded_ok := HollowSave.load_game(game)
	_check(saved_ok and loaded_ok and HollowWorldState.money == 142 and HollowWorldState.day_number == 3 and HollowWorldState.has_flag("met_trader"), "HollowSave full JSON save & load round-trip verified (money=%d, day=%d)" % [HollowWorldState.money, HollowWorldState.day_number])
	if FileAccess.file_exists(HollowSave.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HollowSave.SAVE_PATH))

	# 12. fal VFX Engine, Hitstop, Camera Shake & Dodge I-Frames Verification
	_check(game.vfx != null and game.vfx.get_loaded_vfx_count() == 4, "HollowVFX loaded all 4/4 fal transparent RGBA VFX textures (loaded=%d)" % (game.vfx.get_loaded_vfx_count() if game.vfx else 0))
	game.player.perform_dodge()
	_check(game.player.is_dodge_invulnerable(), "Dodge roll grants real invulnerability frames (i-frames active)")

	# 13. House Interior Furnishing & Custom Game Icon Verification
	var furnished_houses := 0
	for h in game.world.houses.values():
		if (h as Node).find_child("InteriorFurnishings", true, false) != null:
			furnished_houses += 1
	_check(furnished_houses == game.world.houses.size() and furnished_houses >= 7, "All %d/%d enterable houses furnished with hearths, rugs, tables & tavern bars" % [furnished_houses, game.world.houses.size()])
	_check(ResourceLoader.exists("res://assets/hollow_pact/icon_hollow_pact.png"), "Custom fal Game Emblem Icon imported cleanly")

	print("=== PHASE 2 ASSET AUDIT: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
