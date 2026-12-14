class_name HollowWorldBuilder
extends Node3D
## Constructs all 6 seamless connected greybox zones for The Hollow Pact (GDD Sections 3, 9 & Milestone 1).
## Every landmark, prop, boat, house, and pedestal isolates visuals inside a child `VisualMesh` node.

const WATER_Y := -0.35
const TOWER_PLATEAU_Y := 7.5

# Key world references exposed for gameplay systems & Milestone 1-5 hooks
var player_spawn: Vector3 = Vector3(0.0, 0.25, 28.2)
var houses: Dictionary = {}       # id -> HollowHouse
var boats: Array = []             # Array[SwampBoat]
var pedestals: Array = []         # Array[InteractableInspect]
var zone_centers: Dictionary = {} # zone_id -> Vector3
var fishing_spots: Array = []     # Array[InteractableFishingSpot]
var shop_counters: Dictionary = {} # shop_id -> InteractableShop
var campfires: Array = []         # Array[InteractableCampfire]
var wild_animal_spawns: Array = [] # Array[Vector3]

# Material references stored for Milestone 5 real-time World Transformation
var ground_mat: StandardMaterial3D
var track_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var hill_mat: StandardMaterial3D
var foliage_mat: StandardMaterial3D
var tower_mat: StandardMaterial3D
var grass_shader_mat: ShaderMaterial = null
var river_shader_mat: ShaderMaterial = null
var upper_stream_mat: ShaderMaterial = null
var plunge_pool_mat: ShaderMaterial = null
var swamp_shader_mat: ShaderMaterial = null
var waterfall_shader_mat: ShaderMaterial = null
var waterfall_veil_mat: ShaderMaterial = null
var plunge_boil_mat: ShaderMaterial = null
var wildflowers_node: MultiMeshInstance3D = null
var cursed_ruins_root: Node3D = null
var tower_model_root: Node3D = null
var mountain_model_root: Node3D = null
var windmill_model_root: Node3D = null
var bridge_model_root: Node3D = null
var forest_tree_nodes: Array = [] # Array of {vm, height, yaw} for cursed -> lush swap
var forest_transformed: bool = false
var relic_3_pickup: InteractablePickup = null
var retaining_wall_roots: Array[Node3D] = []
var village_lantern_glow_mat: StandardMaterial3D = null
var night_lantern_lights: Array[OmniLight3D] = []
var _last_night_strength: float = -1.0
var _last_night_restored: bool = false
var perf_profile: Dictionary = {}
var revived_city_root: Node3D = null
var gate_guards_root: Node3D = null
var day_night_shrine: Interactable = null
var revived_vibe_applied: bool = false
var biomes: HollowBiomes = null

var _static_world: StaticBody3D
var _world_visuals: Node3D

func build_all() -> void:
	_static_world = StaticBody3D.new()
	_static_world.name = "TerrainCollision"
	_static_world.collision_layer = 1
	_static_world.collision_mask = 0
	add_child(_static_world)

	_world_visuals = Node3D.new()
	_world_visuals.name = "VisualMesh"
	add_child(_world_visuals)

	_load_performance_profile()
	_init_materials()
	_build_base_terrain()
	_build_zone1_deserted_village()
	_build_zone2_traders_post()
	_build_zone3_swamp_and_boats()
	_build_zone4_swamp_island_house()
	_build_zone5_deep_woods_and_tracks()
	_build_zone6_tower_and_cursed_hills()
	_build_mountain_waterfall_river_and_bridge()
	_build_cursed_abandoned_ruins()
	_build_village_lantern_posts()
	_build_revived_city_expansion()
	biomes = HollowBiomes.new()
	biomes.name = "HollowBiomes"
	add_child(biomes)
	biomes.build_all_biomes(self)
	_build_swaying_grass_blades()
	_build_perimeter_walls()
	apply_revived_city_vibe()

func _init_materials() -> void:
	# Starts in CURSED / ABANDONED dark-fantasy state (muddy ash earth, dark murky water, weathered stone)
	# and blooms live into radiant sunlit BotW meadow & crystal turquoise waters when the curse is lifted!
	ground_mat = StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.58, 0.56, 0.50)
	HollowMaterials.apply_cursed_ground_pbr(ground_mat)

	track_mat = StandardMaterial3D.new()
	track_mat.albedo_color = Color(0.46, 0.42, 0.36)
	HollowMaterials.apply_dirt_track_pbr(track_mat)

	water_mat = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.14, 0.17, 0.16, 0.90)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	HollowMaterials.apply_swamp_water_pbr(water_mat)

	hill_mat = StandardMaterial3D.new()
	hill_mat.albedo_color = Color(0.42, 0.44, 0.43)
	HollowMaterials.apply_hill_rock_pbr(hill_mat)

	foliage_mat = StandardMaterial3D.new()
	foliage_mat.albedo_color = Color(0.18, 0.17, 0.14)
	foliage_mat.roughness = 0.94

	tower_mat = StandardMaterial3D.new()
	tower_mat.albedo_color = Color(0.44, 0.45, 0.44)
	HollowMaterials.apply_hill_rock_pbr(tower_mat)

# ---------------------------------------------------------------------------
# Base Seamless Ground, Recessed River Channel, Sloped Banks & Swamp Water Basin
# ---------------------------------------------------------------------------
func _build_base_terrain() -> void:
	# 1. Dry ground split cleanly around the sunken River Channel (Z: -38.8..-29.2) & Upper Waterfall Stream (X: 20.5..35.5, Z: -76..-38.8)!
	# South of main river (Village, Trader's Post, South Deep Woods): X: -48..135, Z: -29.2..60
	_add_terrain_box(Vector3(43.5, -0.5, 15.4), Vector3(183.0, 1.0, 89.2), ground_mat, true)
	# North-West dry ground (between River & Tower foothills, west of Waterfall Stream): X: -48..20.5, Z: -160..-38.8
	_add_terrain_box(Vector3(-13.75, -0.5, -99.4), Vector3(68.5, 1.0, 121.2), ground_mat, true)
	# East of Waterfall Stream (Deep Woods & Mt. Hollowcrest east side): X: 35.5..135, Z: -160..-29.2
	_add_terrain_box(Vector3(85.25, -0.5, -94.6), Vector3(99.5, 1.0, 130.8), ground_mat, true)
	# Far-North dry ground behind Waterfall Gorge: X: 20.5..35.5, Z: -160..-76.0
	_add_terrain_box(Vector3(28.0, -0.5, -118.0), Vector3(15.0, 1.0, 84.0), ground_mat, true)

	# 2. Sunken Riverbed Floor (Y = -1.10m) with realistic wet cobblestone/pebble PBR so shallow water reveals stones!
	var bed_mat := HollowMaterials.make_riverbed_pebbles_material()
	# Main Valley Riverbed (X: -48..36, Z: -39.2..-28.8)
	_add_terrain_box(Vector3(-6.0, -1.60, -34.0), Vector3(84.0, 1.0, 10.4), bed_mat, true)
	# Upper Waterfall Stream & Plunge Pool Bed (X: 20..36, Z: -76.5..-38.0)
	_add_terrain_box(Vector3(28.0, -1.60, -57.25), Vector3(16.0, 1.0, 38.5), bed_mat, true)

	# 3. Walkable Sloped Riverbanks & Swamp Shore Ramps sloping smoothly from Y=0.0 dry ground down to riverbed!
	# Main River South Bank spans FULL river X=-48..+36 (no vertical trap wall at the bend!)
	_add_sloped_bank(Vector3(-6.0, -0.55, -30.5), Vector3(84.0, 0.35, 3.4), Vector3(deg_to_rad(-21.0), 0.0, 0.0), bed_mat)
	# Main River North Bank (X=-48..+20.5)
	_add_sloped_bank(Vector3(-13.75, -0.55, -37.5), Vector3(68.5, 0.35, 3.4), Vector3(deg_to_rad(21.0), 0.0, 0.0), bed_mat)
	# Upper Stream West Bank (X=20.5 -> slopes DOWN toward +X) & East Bank (X=35.5 -> slopes DOWN toward -X)
	_add_sloped_bank(Vector3(21.8, -0.55, -57.0), Vector3(3.4, 0.35, 37.0), Vector3(0.0, 0.0, deg_to_rad(-21.0)), bed_mat)
	_add_sloped_bank(Vector3(34.2, -0.55, -57.0), Vector3(3.4, 0.35, 37.0), Vector3(0.0, 0.0, deg_to_rad(21.0)), bed_mat)
	# Swamp East & South Walkable Sloped Shorelines so player can ALWAYS climb/jump cleanly out of the swamp!
	_add_sloped_bank(Vector3(-49.6, -0.82, -13.0), Vector3(4.2, 0.35, 36.0), Vector3(0.0, 0.0, deg_to_rad(24.0)), bed_mat)
	_add_sloped_bank(Vector3(-49.6, -0.82, -66.0), Vector3(4.2, 0.35, 56.0), Vector3(0.0, 0.0, deg_to_rad(24.0)), bed_mat)
	_add_sloped_bank(Vector3(-91.5, -0.82, 2.4), Vector3(86.0, 0.35, 4.2), Vector3(deg_to_rad(-24.0), 0.0, 0.0), bed_mat)

	# 4. Southern Trader/Village extension west of swamp (X: -145..-48, Z: 4..60)
	_add_terrain_box(Vector3(-96.5, -0.5, 32.0), Vector3(97.0, 1.0, 56.0), ground_mat, true)
	# Northern dry bank above swamp (X: -145..-48, Z: -160..-94)
	_add_terrain_box(Vector3(-96.5, -0.5, -127.0), Vector3(97.0, 1.0, 66.0), ground_mat, true)
	# Far-west swamp shore border (X: -155..-135, Z: -94..4)
	_add_terrain_box(Vector3(-145.0, -0.5, -45.0), Vector3(20.0, 1.0, 98.0), ground_mat, true)

	# Swamp basin floor (X: -135..-48, Z: -94..4) recessed at y = -1.6
	_add_terrain_box(Vector3(-91.5, -2.1, -45.0), Vector3(87.0, 1.0, 98.0), bed_mat, true)

	# Swamp Water Surface — dark glassy bayou mirror matching eL4-4jm5ruzYVkvU.mp4 (olive-umber peat -> deep forest lake!)
	swamp_shader_mat = HollowMaterials.make_river_material(Vector2(-0.35, 0.12), 0.05, false)
	swamp_shader_mat.set_shader_parameter("flow_speed", 0.16)
	swamp_shader_mat.set_shader_parameter("wave_amp", 0.020)
	swamp_shader_mat.set_shader_parameter("edge_fade_enabled", 0.0)
	swamp_shader_mat.set_shader_parameter("shallow_color", Color(0.09, 0.11, 0.07, 0.68))
	swamp_shader_mat.set_shader_parameter("deep_color", Color(0.02, 0.035, 0.03, 0.94))
	swamp_shader_mat.set_shader_parameter("sky_reflect_col", Color(0.40, 0.43, 0.45))
	swamp_shader_mat.set_shader_parameter("foam_color", Color(0.58, 0.60, 0.56, 0.65))
	var water_mi := MeshInstance3D.new()
	water_mi.name = "SwampWaterSurface"
	var wp := PlaneMesh.new()
	wp.size = Vector2(88.0, 99.0)
	wp.subdivide_width = 36
	wp.subdivide_depth = 36
	water_mi.mesh = wp
	water_mi.position = Vector3(-91.5, WATER_Y, -45.0)
	water_mi.material_override = swamp_shader_mat
	_world_visuals.add_child(water_mi)

func _add_sloped_bank(pos: Vector3, sz: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	_world_visuals.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = pos
	cs.rotation = rot
	_static_world.add_child(cs)

## Query real water depth, surface height, and downstream river current at any world position!
func get_water_info_at(pos: Vector3) -> Dictionary:
	if biomes != null and biomes.active_level >= 1:
		var bw := biomes.get_biome_water_info(pos)
		if bool(bw.get("in_water", false)):
			return bw
	# 1. Waterfall Plunge Pool (radial churning push outward from impact zone)
	var pool_center := Vector2(29.8, -71.5)
	var pool_off := Vector2(pos.x, pos.z) - pool_center
	if pool_off.length() <= 8.2:
		var push_dir := pool_off.normalized() if pool_off.length() > 0.2 else Vector2(-0.4, 0.9)
		return {
			"in_water": true,
			"surface_y": -0.20,
			"current": Vector3(push_dir.x * 2.1, 0.0, push_dir.y * 2.1),
			"is_waterfall_pool": true,
		}
	# 2. Upper Waterfall Stream (flows South-Southwest from Waterfall Plunge Pool into Main Valley River!)
	if pos.x >= 20.6 and pos.x <= 35.4 and pos.z >= -75.5 and pos.z <= -34.0:
		return {
			"in_water": true,
			"surface_y": -0.22,
			"current": Vector3(-0.45, 0.0, 2.05),
			"is_waterfall_pool": false,
		}
	# 3. Main Valley River Channel (flows Westward under the Stone Arch Bridge into the Swamp Basin!)
	if pos.x >= -48.5 and pos.x <= 35.0 and pos.z >= -38.6 and pos.z <= -29.4:
		return {
			"in_water": true,
			"surface_y": -0.24,
			"current": Vector3(-1.95, 0.0, 0.0),
			"is_waterfall_pool": false,
		}
	# 4. Swamp Basin (excluding dry Swamp Island & Docks)
	if pos.x >= -135.0 and pos.x <= -48.0 and pos.z >= -94.0 and pos.z <= 4.0:
		var isl_dist := Vector2(pos.x + 98.0, pos.z + 52.0).length()
		if isl_dist > 12.6:
			return {
				"in_water": true,
				"surface_y": WATER_Y,
				"current": Vector3(-0.25, 0.0, 0.08),
				"is_waterfall_pool": false,
			}
	return {"in_water": false, "surface_y": -999.0, "current": Vector3.ZERO, "is_waterfall_pool": false}

# ---------------------------------------------------------------------------
# Zone 1: The Deserted Village
# ---------------------------------------------------------------------------
func _build_zone1_deserted_village() -> void:
	zone_centers["village"] = Vector3(0.0, 0.0, 10.0)
	var zone_node := _create_zone_root("Zone1_DesertedVillage", Vector3(0.0, 0.0, 10.0), "ZONE 1: THE DESERTED VILLAGE")

	# Village Square cobblestone pad
	_add_road_strip(Vector3(0.0, 0.02, 8.0), Vector3(20.0, 0.04, 20.0), Color(0.36, 0.36, 0.34))
	# Village road north toward Stone Bridge (stops cleanly at south bridge entry Z=-27.5) & north from bridge to Tower Ridge Ramp (Z=-40.5..-74)
	_add_road_strip(Vector3(0.0, 0.02, -14.5), Vector3(5.2, 0.04, 26.0), track_mat.albedo_color)
	_add_road_strip(Vector3(0.0, 0.02, -57.0), Vector3(5.2, 0.04, 33.5), track_mat.albedo_color)
	# Road west toward Trader's Post
	_add_road_strip(Vector3(-22.0, 0.02, 18.0), Vector3(38.0, 0.04, 4.5), track_mat.albedo_color)
	# Road east toward Deep Woods bush tracks
	_add_road_strip(Vector3(28.0, 0.02, -2.0), Vector3(36.0, 0.04, 4.0), track_mat.albedo_color)

	# Central Square Signpost
	var sq_sign := _add_inspectable(
		zone_node,
		"village_square_sign",
		"Village Notice Board",
		"Read",
		Vector3(0.0, 0.04, 8.0),
		Vector3(1.1, 1.7, 0.25),
		Color(0.50, 0.38, 0.24),
		"VILLAGE CURFEW NOTICE",
		"Lock all doors before nightfall. Zombies raid the outer houses.\nWest: Trader's Post & Swamp Docks | East: Deep Woods | North: The Tower.",
		"read_village_notice",
		true
	)
	sq_sign.rotation.y = 0.0
	_add_campfire(zone_node, "village_campfire", "Village Hearth", Vector3(6.5, 0.04, 12.5))

	# 1A. Awakening House (Player starts disarmed inside here, facing North toward Village Square)
	var wake_house := _create_house(zone_node, "awakening_house", "AWAKENING HOUSE", Vector3(0.0, 0.0, 28.0), PI, Vector3(8.0, 3.6, 7.0))
	player_spawn = wake_house.to_global(Vector3(0.0, 0.25, 0.6))
	HollowWorldState.last_bed_pos = wake_house.to_global(Vector3(-1.4, 0.25, -1.2))
	_add_bed(wake_house, "awakening_bed", "Awakening Bed", Vector3(-2.4, 0.12, -1.6), 0.0)
	_add_inspectable(
		wake_house,
		"awakening_note",
		"Crumpled Note",
		"Read",
		Vector3(2.2, 0.12, -1.8),
		Vector3(0.55, 0.72, 0.55),
		Color(0.76, 0.70, 0.55),
		"THE MARK ON YOUR WRIST",
		"You woke up with no weapons, no coins, and an empty stomach.\nStep outside and speak with the Trader west of the square. Three Relics must return to the Tower.",
		"read_awakening_note",
		true
	)
	_add_pickup(
		wake_house,
		"starter_bandage",
		"Field Bandage",
		"bandage",
		1,
		Vector3(2.3, 0.12, 1.2),
		Color(0.86, 0.86, 0.80),
		Vector3(0.42, 0.28, 0.42),
		"",
		"Keep this for emergencies."
	)

	# 1B. Village Tavern / Bar (East side of square, door facing West)
	var tavern := _create_house(zone_node, "village_tavern", "TAVERN", Vector3(18.0, 0.0, 8.0), -PI * 0.5, Vector3(11.0, 4.0, 9.0), false, false, "", "Locked", false, true)
	# Bar counter inside tavern + wooden tavern chairs around table
	_add_static_prop(tavern, Vector3(0.0, 0.62, -2.8), Vector3(6.8, 1.0, 0.9), Color(0.38, 0.24, 0.14))
	var tavern_vm := tavern.get_node_or_null("VisualMesh") as Node3D
	if tavern_vm != null:
		HollowVisuals.mount_mesh_res(tavern_vm, "res://assets/ruins/chair_mesh.res", "res://assets/ruins/chair_albedo.jpg", 0.92, 1, 90.0, Vector3(-3.6, 0.12, 1.0))
		HollowVisuals.mount_mesh_res(tavern_vm, "res://assets/ruins/chair_mesh.res", "res://assets/ruins/chair_albedo.jpg", 0.92, 1, -90.0, Vector3(-1.6, 0.12, 1.0))
	_add_shop_counter(tavern, "tavern", "Tavern Bar", Vector3(-1.8, 1.12, -2.8), Color(0.68, 0.44, 0.20), Vector3(0.6, 0.36, 0.45))
	_add_inspectable(
		tavern,
		"tavern_ledger",
		"Tavern Debt Ledger",
		"Inspect",
		Vector3(2.2, 1.12, -2.8),
		Vector3(0.5, 0.14, 0.4),
		Color(0.68, 0.24, 0.20),
		"TAVERN LEDGER",
		"Pages of unpaid tabs and rumors. Several villagers vanished near the swamp docks.\nThe Island Merchant still pays in full every week.",
		"inspected_tavern_ledger",
		false
	)
	_add_inspectable(
		tavern,
		"tavern_table_seat",
		"Tavern Table",
		"Sit at",
		Vector3(-2.6, 0.12, 1.0),
		Vector3(1.4, 0.78, 1.0),
		Color(0.46, 0.32, 0.18),
		"VILLAGE TAVERN",
		"You take a seat at the weathered tavern table. Locals whisper about the Fisherman and the Swamp Island.",
		"sat_at_tavern",
		true
	)
	_add_pickup(
		tavern,
		"tavern_water_flask",
		"Water Flask",
		"water_flask",
		1,
		Vector3(-2.2, 1.12, -2.8),
		Color(0.32, 0.62, 0.82),
		Vector3(0.28, 0.42, 0.28),
		"",
		"Restores stamina when thirsty."
	)

	# 1C. Overlooked Elderly Villager's House (Outer Village SW, porch + locked secret back room)
	var elder_house := _create_house(
		zone_node,
		"elder_house",
		"ELDER'S HOUSE",
		Vector3(-18.0, 0.0, 26.0),
		PI * 0.5,
		Vector3(8.5, 3.6, 8.0),
		true,
		true,
		"trader_house_key",
		"Requires Elder's Key (MQ3)"
	)
	_add_bed(elder_house, "elder_bed", "Elder's Bed", Vector3(-2.4, 0.12, 1.6), PI * 0.5)
	_add_inspectable(
		elder_house,
		"trader_secret_box",
		"Old Lockbox (Trader's Secret)",
		"Inspect",
		Vector3(0.0, 0.12, -2.5),
		Vector3(0.75, 0.5, 0.55),
		Color(0.52, 0.42, 0.20),
		"TRADER'S OLD LETTERS",
		"Proof hidden in the back room: breaking the curse will cost the Trader everything he is protecting.",
		"trader_secret_found",
		true
	)

	# 1D. Villager House A (West of Square)
	var vh_a := _create_house(zone_node, "villager_house_a", "VILLAGER HOUSE A", Vector3(-18.0, 0.0, 4.0), PI * 0.5, Vector3(7.5, 3.5, 7.0))
	_add_bed(vh_a, "villager_a_bed", "Guest Cot", Vector3(-2.1, 0.12, -1.6), 0.0)
	_add_inspectable(
		vh_a,
		"villager_a_journal",
		"Torn Villager Journal",
		"Read",
		Vector3(1.8, 0.12, -1.6),
		Vector3(0.55, 0.72, 0.55),
		Color(0.68, 0.62, 0.48),
		"VILLAGER JOURNAL",
		"'The Boat Fisherman pulled something glowing from the marsh years ago. He hasn't slept easy since.'",
		"read_villager_a_journal",
		true
	)

	# 1E. Villager House B (North-East of Square)
	var vh_b := _create_house(zone_node, "villager_house_b", "VILLAGER HOUSE B", Vector3(18.0, 0.0, -10.0), -PI * 0.5, Vector3(7.5, 3.5, 7.0))
	_add_bed(vh_b, "villager_b_bed", "Straw Bed", Vector3(-2.1, 0.12, -1.6), 0.0)
	_add_pickup(
		vh_b,
		"village_lantern_oil",
		"Supply Crate",
		"supply_crate",
		1,
		Vector3(1.8, 0.12, -1.4),
		Color(0.62, 0.46, 0.24),
		Vector3(0.6, 0.5, 0.6),
		"",
		"Useful for village delivery shifts."
	)

# ---------------------------------------------------------------------------
# Zone 2: The Trader's Post
# ---------------------------------------------------------------------------
func _build_zone2_traders_post() -> void:
	zone_centers["traders_post"] = Vector3(-42.0, 0.0, 26.0)
	var zone_node := _create_zone_root("Zone2_TradersPost", Vector3(-42.0, 0.0, 26.0), "ZONE 2: THE TRADER'S POST")

	# Dirt clearing & path north to Swamp East Dock
	_add_road_strip(Vector3(-42.0, 0.02, 26.0), Vector3(22.0, 0.04, 22.0), track_mat.albedo_color)
	_add_road_strip(Vector3(-43.0, 0.02, 2.0), Vector3(4.2, 0.04, 46.0), track_mat.albedo_color)

	# Trader's Enterable Cabin
	var cabin := _create_house(zone_node, "traders_cabin", "TRADER'S CABIN", Vector3(-52.0, 0.0, 30.0), PI * 0.5, Vector3(8.0, 3.6, 7.0))
	_add_bed(cabin, "trader_cabin_bed", "Cabin Bunk", Vector3(-2.3, 0.12, -1.6), 0.0)
	_add_inspectable(
		cabin,
		"trader_cabin_notes",
		"Trader's Route Map",
		"Inspect",
		Vector3(2.0, 0.12, -1.6),
		Vector3(0.7, 0.8, 0.5),
		Color(0.62, 0.56, 0.42),
		"VALLEY ROUTE MAP",
		"Marks the Swamp Docks to the north-west, Deep Woods hunting trails to the east, and The Tower far north.",
		"read_trader_map",
		true
	)

	# Trader's Stall (Open-air counter + 3D market canopy + supply cart)
	var stall := Node3D.new()
	stall.name = "TradersStall"
	stall.position = Vector3(-39.0, 0.0, 24.0)
	zone_node.add_child(stall)
	var stall_col_body := StaticBody3D.new()
	stall_col_body.collision_layer = 1
	stall_col_body.collision_mask = 0
	var stall_cs := CollisionShape3D.new()
	var stall_box := BoxShape3D.new()
	stall_box.size = Vector3(3.6, 1.1, 1.2)
	stall_cs.shape = stall_box
	stall_cs.position = Vector3(0.0, 0.55, 0.0)
	stall_col_body.add_child(stall_cs)
	stall.add_child(stall_col_body)

	var stall_vm := Node3D.new()
	stall_vm.name = "VisualMesh"
	stall.add_child(stall_vm)
	var stall_3d := HollowVisuals.mount_scene(stall_vm, "res://assets/hollow_pact/props/trader_stall.glb", 4.0, 0, 0.0, Vector3.ZERO)
	if stall_3d == null:
		_add_static_prop(stall, Vector3(0.0, 0.55, 0.0), Vector3(3.6, 1.1, 1.2), Color(0.45, 0.30, 0.16))
		_add_static_prop(stall, Vector3(0.0, 2.85, 0.0), Vector3(4.0, 0.18, 2.0), Color(0.55, 0.24, 0.18))
	# Parked wooden supply cart beside Trader's Post
	HollowVisuals.mount_mesh_res(stall_vm, "res://assets/props/cart_mesh.res", "res://assets/props/cart_albedo.png", 2.8, -1, 32.0, Vector3(-5.8, 0.0, 1.8))
	_add_landmark_label(stall, "TRADER'S STALL", Vector3(0.0, 3.65, 0.0), Color(0.98, 0.90, 0.60), 0.009)
	_add_shop_counter(zone_node, "trader", "Trader's Stall", Vector3(-39.0, 1.10, 24.0), Color(0.84, 0.62, 0.22), Vector3(0.9, 0.42, 0.55))

	_add_inspectable(
		zone_node,
		"trader_job_board",
		"Trader's Job Board",
		"Inspect",
		Vector3(-36.2, 0.0, 22.0),
		Vector3(1.2, 1.8, 0.22),
		Color(0.54, 0.42, 0.26),
		"TRADER'S POST — JOBS & TRADE",
		"Bring Swamp Fish, Woods Meat, or Pelts to earn money.\n(Full Shop & Jobs unlock in Milestone 2; Trader NPC spawns in Milestone 3.)",
		"checked_job_board",
		true
	)

	# Directional Signpost at crossroads
	_add_inspectable(
		zone_node,
		"crossroads_signpost",
		"Crossroads Signpost",
		"Read",
		Vector3(-36.0, 0.0, 14.0),
		Vector3(0.35, 2.2, 0.35),
		Color(0.46, 0.34, 0.20),
		"DIRECTIONAL SIGNPOST",
		"NORTH: Swamp East Dock -> Swamp Island\nEAST: Deserted Village -> Deep Woods\nFAR NORTH: The Tower & Cursed Hills",
		"read_crossroads_sign",
		true
	)

	# Supply crates pickup
	_add_pickup(
		zone_node,
		"trader_spare_rope",
		"Coiled Rope",
		"rope",
		1,
		Vector3(-42.5, 0.0, 20.5),
		Color(0.72, 0.60, 0.38),
		Vector3(0.48, 0.36, 0.48),
		"",
		"Sturdy dock rope."
	)

# ---------------------------------------------------------------------------
# Zone 3: The Swamp & Waterways (with Drivable Boats & Docks)
# ---------------------------------------------------------------------------
func _build_zone3_swamp_and_boats() -> void:
	zone_centers["swamp"] = Vector3(-76.0, 0.0, -32.0)
	var zone_node := _create_zone_root("Zone3_SwampWaterways", Vector3(-66.0, 0.0, -20.0), "ZONE 3: THE SWAMP & WATERWAYS")

	# East Swamp Dock extending from x = -48 into water to x = -58 at z = -20
	_build_dock(zone_node, "EastSwampDock", Vector3(-52.5, 0.08, -20.0), Vector3(11.0, 0.24, 3.6), "SWAMP EAST DOCK")
	# North Swamp Dock extending from z = -94 into water to z = -85 at x = -80
	_build_dock(zone_node, "NorthSwampDock", Vector3(-80.0, 0.08, -89.5), Vector3(3.8, 0.24, 10.0), "SWAMP NORTH DOCK")
	# Path from North Swamp Dock east to Tower foothills
	_add_road_strip(Vector3(-42.0, 0.02, -96.0), Vector3(80.0, 0.04, 4.0), track_mat.albedo_color)

	# Interactive Swamp Fishing Spots on East & North Docks (clear of boat mooring tip)
	_add_fishing_spot(zone_node, "east_dock_fishing_spot", "East Swamp Dock", Vector3(-52.5, 0.2, -21.5))
	_add_fishing_spot(zone_node, "north_dock_fishing_spot", "North Swamp Dock", Vector3(-78.5, 0.2, -86.5))

	# Sunken debris pillars in the swamp
	for deb_pos in [
		Vector3(-68.0, -0.1, -10.0),
		Vector3(-74.0, -0.1, -36.0),
		Vector3(-66.0, -0.1, -64.0),
		Vector3(-118.0, -0.1, -24.0),
		Vector3(-116.0, -0.1, -72.0),
	]:
		_add_swamp_stump(zone_node, deb_pos)

	# Safe dock disembark positions shared by all swamp boats
	var water_rect := Rect2(-134.0, -93.0, 85.0, 96.0)
	var island_circles := [{"center": Vector2(-98.0, -52.0), "radius": 13.5}]
	var docks := [
		Vector3(-54.0, 0.35, -20.0),  # East Swamp Dock
		Vector3(-82.5, 0.35, -52.0),  # Swamp Island Dock
		Vector3(-80.0, 0.35, -88.0),  # North Swamp Dock
	]

	# Boat 1 moored right alongside East Swamp Dock
	var boat1 := SwampBoat.new()
	boat1.name = "SwampBoat_EastDock"
	boat1.interaction_id = "boat_east_dock"
	boat1.display_name = "Swamp Boat"
	boat1.water_y = WATER_Y
	boat1.water_bounds = water_rect
	boat1.solid_islands = island_circles
	boat1.disembark_points = docks
	boat1.position = Vector3(-58.8, WATER_Y, -20.0)
	boat1.rotation.y = PI * 0.5  # Facing West (-X) toward Swamp Island
	zone_node.add_child(boat1)
	boats.append(boat1)

	# Boat 2 moored near Swamp Island Dock (for return trips or fishing)
	var boat2 := SwampBoat.new()
	boat2.name = "SwampBoat_IslandDock"
	boat2.interaction_id = "boat_island_dock"
	boat2.display_name = "Island Skiff"
	boat2.water_y = WATER_Y
	boat2.water_bounds = water_rect
	boat2.solid_islands = island_circles
	boat2.disembark_points = docks
	boat2.position = Vector3(-78.5, WATER_Y, -55.0)
	boat2.rotation.y = -PI * 0.5  # Facing East (+X)
	zone_node.add_child(boat2)
	boats.append(boat2)

# ---------------------------------------------------------------------------
# Zone 4: The Swamp Island House
# ---------------------------------------------------------------------------
func _build_zone4_swamp_island_house() -> void:
	zone_centers["swamp_island"] = Vector3(-98.0, 0.15, -52.0)
	var zone_node := _create_zone_root("Zone4_SwampIslandHouse", Vector3(-98.0, 0.15, -52.0), "ZONE 4: THE SWAMP ISLAND HOUSE")

	# Dry Swamp Island landmass (24m x 24m rounded-feel square platform at y = 0.15)
	_add_terrain_box(Vector3(-98.0, -0.85, -52.0), Vector3(24.0, 2.0, 24.0), ground_mat, true)
	# Island Dock extending East from island edge (-86) out to (-80)
	_build_dock(zone_node, "IslandDock", Vector3(-83.0, 0.12, -52.0), Vector3(7.0, 0.24, 3.6), "ISLAND DOCK")

	# Elevated Swamp Island House with Front Shop Counter & Locked Back Room (MQ3 Twist Hub!)
	var island_house := _create_house(
		zone_node,
		"swamp_island_house",
		"ISLAND SHOP",
		Vector3(-100.0, 0.15, -52.0),
		PI * 0.5,
		Vector3(10.5, 3.8, 9.5),
		true,
		true,
		"island_backroom_unlocked",
		"Locked Back Room (MQ3)",
		true,
		false
	)

	# Front Shop Counter inside Island House (live meat & rare drinks shop)
	_add_static_prop(island_house, Vector3(0.0, 0.62, 1.4), Vector3(5.6, 1.0, 0.85), Color(0.42, 0.28, 0.16))
	_add_shop_counter(island_house, "island", "Swamp Island Shop", Vector3(-1.4, 1.12, 1.4), Color(0.76, 0.36, 0.22), Vector3(0.75, 0.38, 0.48))
	_add_pickup(
		island_house,
		"island_cooked_meat",
		"Cooked Meat Wrap",
		"cooked_meat",
		1,
		Vector3(1.6, 1.12, 1.4),
		Color(0.68, 0.30, 0.18),
		Vector3(0.4, 0.25, 0.4),
		"",
		"Hearty meal from the Swamp Island."
	)

	# Inside the Locked Back Room: Smuggler's Ledger + Gold Relic 2 placeholder cue
	_add_inspectable(
		island_house,
		"smugglers_ledger",
		"Hidden Smuggler's Ledger",
		"Read",
		Vector3(-2.0, 0.12, -2.9),
		Vector3(0.65, 0.72, 0.55),
		Color(0.64, 0.16, 0.16),
		"SMUGGLER'S LEDGER (TWIST CLUE)",
		"Night deliveries logged for 'The Pale Guests' and 'The Pack'.\nThe Swamp Island Merchant has been supplying the monsters all along.",
		"smuggling_exposed",
		true
	)
	_add_pickup(
		island_house,
		"relic_2_placeholder",
		"Relic Ornament (Back Room)",
		"relic_2",
		1,
		Vector3(2.2, 0.12, -2.9),
		Color(0.92, 0.70, 0.03),  # Gold #EAB308
		Vector3(0.55, 0.55, 0.55),
		"relic_2_recovered",
		"Glowing gold Relic Ornament hidden in the back room!",
		"sphere"
	)

# ---------------------------------------------------------------------------
# Zone 5: The Deep Woods & Bush Tracks
# ---------------------------------------------------------------------------
func _build_zone5_deep_woods_and_tracks() -> void:
	zone_centers["deep_woods"] = Vector3(72.0, 0.0, -34.0)
	var zone_node := _create_zone_root("Zone5_DeepWoods", Vector3(64.0, 0.0, -18.0), "ZONE 5: DEEP WOODS & BUSH TRACKS")

	# Winding Bush Tracks (dirt strips)
	_add_road_strip(Vector3(52.0, 0.02, -10.0), Vector3(28.0, 0.04, 3.2), track_mat.albedo_color, 0.45)
	_add_road_strip(Vector3(78.0, 0.02, -37.0), Vector3(3.4, 0.04, 48.0), track_mat.albedo_color, -0.62)
	_add_road_strip(Vector3(36.0, 0.02, -52.0), Vector3(58.0, 0.04, 3.4), track_mat.albedo_color, 0.52)

	# Hunter's Camp at (64, 0, -18)
	var camp := Node3D.new()
	camp.name = "HuntersCamp"
	camp.position = Vector3(64.0, 0.0, -18.0)
	zone_node.add_child(camp)
	_add_landmark_label(camp, "HUNTER'S CAMP", Vector3(0.0, 3.4, 0.0), Color(0.95, 0.85, 0.62), 0.009)
	# Interactive Cooking Campfire at Hunter's Camp
	_add_campfire(camp, "hunter_campfire", "Hunter's Campfire", Vector3(0.0, 0.0, 0.0))
	# Bedroll inside Hunter's Camp
	_add_bed(camp, "hunter_camp_bedroll", "Hunter's Bedroll", Vector3(-3.2, 0.0, -1.5), 0.4)
	_add_inspectable(
		camp,
		"hunter_camp_notes",
		"Hunter's Field Notes",
		"Read",
		Vector3(2.8, 0.0, -1.2),
		Vector3(0.65, 0.75, 0.65),
		Color(0.52, 0.42, 0.28),
		"DEEP WOODS HUNTING LOG",
		"Wild animals roam the eastern clearing by day. Werewolves stalk these bush tracks after dark.\nStay alert — not every truce in these woods is clean.",
		"read_hunter_notes",
		true
	)
	_add_pickup(
		camp,
		"woods_hunting_bait",
		"Hunting Snare",
		"hunting_snare",
		1,
		Vector3(2.4, 0.0, 2.2),
		Color(0.64, 0.48, 0.26),
		Vector3(0.45, 0.35, 0.45),
		"",
		"Useful for Deep Woods hunting."
	)

	# Beast Den Clearing at (94, 0, -56)
	var den := Node3D.new()
	den.name = "BeastDen"
	den.position = Vector3(94.0, 0.0, -56.0)
	zone_node.add_child(den)
	var den_vm := Node3D.new()
	den_vm.name = "VisualMesh"
	den.add_child(den_vm)
	var den_3d := HollowVisuals.mount_scene(den_vm, "res://assets/hollow_pact/props/beast_den_cave.glb", 8.2, 0, 0.0, Vector3(0.0, 0.0, -3.6))
	if den_3d != null:
		# Solid backstop collision behind cave mouth
		var den_body := StaticBody3D.new()
		den_body.collision_layer = 1
		den_body.collision_mask = 0
		var den_cs := CollisionShape3D.new()
		var den_sh := BoxShape3D.new()
		den_sh.size = Vector3(7.6, 4.2, 3.2)
		den_cs.shape = den_sh
		den_cs.position = Vector3(0.0, 2.1, -4.2)
		den_body.add_child(den_cs)
		den.add_child(den_body)
	else:
		_add_static_prop(den, Vector3(-2.6, 1.8, -3.5), Vector3(2.4, 3.6, 3.2), hill_mat.albedo_color)
		_add_static_prop(den, Vector3(2.6, 1.8, -3.5), Vector3(2.4, 3.6, 3.2), hill_mat.albedo_color)
		_add_static_prop(den, Vector3(0.0, 3.4, -3.5), Vector3(7.6, 1.2, 3.4), hill_mat.albedo_color)
	_add_landmark_label(den, "BEAST DEN CLEARING", Vector3(0.0, 5.2, 0.0), Color(0.96, 0.68, 0.42), 0.0095)
	_add_inspectable(
		den,
		"beast_den_claw_marks",
		"Deep Claw Marks",
		"Inspect",
		Vector3(0.0, 0.0, -0.5),
		Vector3(1.1, 0.4, 0.9),
		Color(0.55, 0.24, 0.16),
		"WEREWOLF DEN TRACKS",
		"Fresh paw prints lead back toward the bush tracks. Something big hunts here every night.",
		"inspected_beast_den",
		false
	)
	_add_pickup(
		den,
		"beast_pelt_sample",
		"Wild Pelt",
		"pelt",
		1,
		Vector3(2.2, 0.0, 1.5),
		Color(0.58, 0.36, 0.20),
		Vector3(0.55, 0.25, 0.55),
		"",
		"Can be sold at the Trader's Post."
	)

	# Forest Trees framing Deep Woods, Village outskirts, Trader's Post & Swamp Island (cursed -> lush on World Transformation!)
	var tree_coords := [
		Vector3(44, 0, 12), Vector3(54, 0, 14), Vector3(68, 0, 8), Vector3(84, 0, 6), Vector3(96, 0, -4),
		Vector3(44, 0, -24), Vector3(52, 0, -34), Vector3(64, 0, -44), Vector3(76, 0, -10), Vector3(88, 0, -22),
		Vector3(104, 0, -32), Vector3(108, 0, -48), Vector3(106, 0, -68), Vector3(82, 0, -72), Vector3(64, 0, -70),
		Vector3(48, 0, -66), Vector3(38, 0, -32), Vector3(54, 0, 2), Vector3(92, 0, -80), Vector3(74, 0, -56),
		Vector3(36, 0, -14), Vector3(74, 0, -28), Vector3(100, 0, -18), Vector3(84, 0, -44),
		# Village outskirts, riverside bridge & Trader's Post lush trees (matching reference framing!)
		Vector3(-28, 0, 36), Vector3(-60, 0, 18), Vector3(28, 0, 26), Vector3(-26, 0, -18),
		Vector3(24, 0, -32), Vector3(-106, 0.15, -42), Vector3(-90, 0.15, -61),
		Vector3(-12, 0, 16), Vector3(12, 0, 19), Vector3(-12, 0, -24), Vector3(13, 0, -25),
		Vector3(-10, 0, -44), Vector3(15, 0, -45), Vector3(8, 0, -64),
	]
	for i in tree_coords.size():
		_add_greybox_tree(zone_node, tree_coords[i], 5.6 + float(i % 3) * 1.4, i)

	# Wild Animal territories (Deep Woods + scenic grazing meadow boars near valley & riverbank!)
	wild_animal_spawns = [
		Vector3(74.0, 0.2, -24.0),
		Vector3(88.0, 0.2, -50.0),
		Vector3(56.0, 0.2, -52.0),
		Vector3(-58.0, 0.2, 12.0),
		Vector3(-16.0, 0.2, -18.0),
		Vector3(16.0, 0.2, -21.0),
	]

# ---------------------------------------------------------------------------
# Zone 6: The Tower & Cursed Hills
# ---------------------------------------------------------------------------
func _build_zone6_tower_and_cursed_hills() -> void:
	zone_centers["tower_hills"] = Vector3(0.0, TOWER_PLATEAU_Y, -118.0)
	var zone_node := _create_zone_root("Zone6_TowerCursedHills", Vector3(0.0, TOWER_PLATEAU_Y, -114.0), "ZONE 6: THE TOWER & CURSED HILLS")

	# Elevated Cursed Hills Plateau (X: -34..34, Z: -146..-98, top surface at y = TOWER_PLATEAU_Y)
	_add_terrain_box(
		Vector3(0.0, TOWER_PLATEAU_Y * 0.5, -122.0),
		Vector3(68.0, TOWER_PLATEAU_Y, 48.0),
		hill_mat,
		true
	)

	# Walkable Sloped Rocky Ridge Path climbing smoothly from Z = -72 (y = 0) up to Z = -98 (y = 7.5)
	var ramp_len := 27.1
	var ramp_angle := atan2(TOWER_PLATEAU_Y, 26.0)
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "TowerRidgeRamp"
	ramp_body.collision_layer = 1
	ramp_body.collision_mask = 0
	ramp_body.position = Vector3(0.0, TOWER_PLATEAU_Y * 0.5 - 0.35, -85.0)
	ramp_body.rotation.x = ramp_angle
	zone_node.add_child(ramp_body)

	var rcol := CollisionShape3D.new()
	var rshape := BoxShape3D.new()
	rshape.size = Vector3(8.0, 0.8, ramp_len)
	rcol.shape = rshape
	ramp_body.add_child(rcol)

	var ramp_vm := Node3D.new()
	ramp_vm.name = "VisualMesh"
	ramp_body.add_child(ramp_vm)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(8.0, 0.8, ramp_len)
	rmi.mesh = rbm
	rmi.material_override = track_mat
	ramp_vm.add_child(rmi)

	# Ridge guide sign at bottom of climb
	_add_inspectable(
		zone_node,
		"tower_ridge_sign",
		"Tower Ridge Marker",
		"Read",
		Vector3(5.2, 0.0, -73.0),
		Vector3(0.4, 2.0, 0.4),
		Color(0.42, 0.34, 0.28),
		"THE CURSED HILLS",
		"Ascend the rocky ridge to reach The Tower. Beware the Dragon patrolling the high crags.",
		"read_tower_sign",
		true
	)

	# Tall Central Tower Landmark at (0, TOWER_PLATEAU_Y, -126)
	var tower := Node3D.new()
	tower.name = "TheTower"
	tower.position = Vector3(0.0, TOWER_PLATEAU_Y, -126.0)
	zone_node.add_child(tower)
	var t_body := StaticBody3D.new()
	t_body.collision_layer = 1
	t_body.collision_mask = 0
	var t_col := CollisionShape3D.new()
	var t_cyl := CylinderShape3D.new()
	t_cyl.radius = 5.4
	t_cyl.height = 28.0
	t_col.shape = t_cyl
	t_col.position = Vector3(0.0, 14.0, 0.0)
	t_body.add_child(t_col)
	tower.add_child(t_body)

	var t_vm := Node3D.new()
	t_vm.name = "VisualMesh"
	tower.add_child(t_vm)
	tower_model_root = HollowVisuals.mount_scene(t_vm, "res://assets/hollow_pact/props/hero_tower_v2.glb", 30.5, 1, 0.0, Vector3.ZERO)
	if tower_model_root == null:
		tower_model_root = HollowVisuals.mount_scene(t_vm, "res://assets/hollow_pact/props/hero_tower.glb", 29.8, 1, 0.0, Vector3.ZERO)
	if tower_model_root != null:
		HollowVisuals.tint_model(tower_model_root, Color(0.46, 0.47, 0.48))
	if tower_model_root == null:
		var spire := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 4.2
		sm.bottom_radius = 5.5
		sm.height = 28.0
		sm.radial_segments = 12
		spire.mesh = sm
		spire.position = Vector3(0.0, 14.0, 0.0)
		spire.material_override = tower_mat
		t_vm.add_child(spire)

		var crown := MeshInstance3D.new()
		var cr := CylinderMesh.new()
		cr.top_radius = 5.0
		cr.bottom_radius = 4.6
		cr.height = 1.6
		cr.radial_segments = 12
		crown.mesh = cr
		crown.position = Vector3(0.0, 28.6, 0.0)
		crown.material_override = tower_mat
		t_vm.add_child(crown)
	Interactable.create_floating_label(t_vm, "THE TOWER", Vector3(0.0, 31.8, 0.0), Color(0.98, 0.85, 0.35), 0.018)

	# 3 Interactive Relic Ornament Pedestals in front of the Tower
	var ped_positions := [
		Vector3(-5.0, TOWER_PLATEAU_Y, -112.0),
		Vector3(0.0, TOWER_PLATEAU_Y, -110.0),
		Vector3(5.0, TOWER_PLATEAU_Y, -112.0),
	]
	for i in ped_positions.size():
		var idx := i + 1
		var ped := InteractablePedestal.new()
		ped.name = "TowerPedestal_%d" % idx
		ped.interaction_id = "tower_pedestal_%d" % idx
		ped.pedestal_index = idx
		ped.required_relic_id = "relic_%d" % idx
		ped.display_name = "Relic Pedestal %d" % idx
		ped.action_verb = "Inspect"
		ped.mesh_size = Vector3(1.1, 1.35, 1.1)
		ped.primitive_color = Color(0.36, 0.34, 0.32)
		ped.inspect_title = "RELIC PEDESTAL %d (EMPTY)" % idx
		ped.inspect_body = "An empty carved socket awaiting Relic Ornament %d. Placing all three Relics here will shatter the curse." % idx
		ped.grants_flag = "inspected_tower_pedestal_%d" % idx
		ped.has_collider = true
		ped.position = ped_positions[i]
		zone_node.add_child(ped)
		pedestals.append(ped)

	# Dragon's Roost rocky overlook to the east of the Tower + Relic Ornament 3 (MQ4)
	var roost := Node3D.new()
	roost.name = "DragonsRoost"
	roost.position = Vector3(24.0, TOWER_PLATEAU_Y, -128.0)
	zone_node.add_child(roost)
	var roost_vm := Node3D.new()
	roost_vm.name = "VisualMesh"
	roost.add_child(roost_vm)
	var roost_3d := HollowVisuals.mount_scene(roost_vm, "res://assets/hollow_pact/props/dragon_roost_crag.glb", 9.5, -1, 0.0, Vector3.ZERO)
	if roost_3d != null:
		var r_body := StaticBody3D.new()
		r_body.collision_layer = 1
		r_body.collision_mask = 0
		var r_cs := CollisionShape3D.new()
		var r_sh := BoxShape3D.new()
		r_sh.size = Vector3(8.5, 4.4, 8.5)
		r_cs.shape = r_sh
		r_cs.position = Vector3(0.0, 2.2, 0.0)
		r_body.add_child(r_cs)
		roost.add_child(r_body)
	else:
		_add_static_prop(roost, Vector3(0.0, 2.2, 0.0), Vector3(9.0, 4.4, 9.0), Color(0.28, 0.22, 0.22))
	_add_landmark_label(roost, "DRAGON'S ROOST", Vector3(0.0, 6.8, 0.0), Color(0.95, 0.30, 0.30), 0.012)

	relic_3_pickup = _add_pickup(
		zone_node,
		"relic_3_roost",
		"Relic Ornament 3 (Dragon's Roost)",
		"relic_3",
		1,
		Vector3(18.0, TOWER_PLATEAU_Y, -126.0),
		Color(0.92, 0.70, 0.03),  # Gold #EAB308
		Vector3(0.62, 0.62, 0.62),
		"relic_3_recovered",
		"Carry the Final Relic to Pedestal 3 at The Tower!",
		"sphere"
	)
	relic_3_pickup.required_flag = "dragon_ridge_unlocked"
	relic_3_pickup.locked_hint = "Confront The Trader in MQ4 first"

# ---------------------------------------------------------------------------
# Reference-Video Natural Landmark: Sculpted Alpine Mountain, Waterfall, River, Stone Bridge & Windmill
# ---------------------------------------------------------------------------
func _build_mountain_waterfall_river_and_bridge() -> void:
	var nature := Node3D.new()
	nature.name = "MountainWaterfallRiver"
	add_child(nature)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	nature.add_child(vm)

	var mtn_mat := HollowMaterials.make_mountain_rock_material()
	var wood_fence_mat := HollowMaterials.make_dark_timber_material(Color(0.95, 0.90, 0.84))

	# 1. SCULPTED BIG ALPINE MOUNTAIN MASSIF (Mt. Hollowcrest) + Distant Alpine Skyline Ridge!
	# Zero smooth cones — real sculpted jagged Blender 5.2 meshes with embedded rock + grass PBR!
	mountain_model_root = HollowVisuals.mount_scene(
		vm,
		"res://assets/hollow_pact/props/alpine_mountain_waterfall.glb",
		62.0,
		1,
		-18.0,
		Vector3(56.0, -0.6, -106.0)
	)
	if mountain_model_root != null:
		mountain_model_root.name = "MountainPeak_0"
		HollowVisuals.tint_model(mountain_model_root, Color(0.50, 0.51, 0.50))

	var skyline := HollowVisuals.mount_scene(
		vm,
		"res://assets/hollow_pact/props/distant_mountain_ridge.glb",
		58.0,
		1,
		6.0,
		Vector3(-26.0, -0.6, -158.0)
	)
	if skyline != null:
		skyline.name = "DistantAlpineRidge"
		HollowVisuals.tint_model(skyline, Color(0.52, 0.54, 0.56))

	# Rustic Hillside Windmill overlooking the river & stone bridge (weathered while cursed!)
	windmill_model_root = HollowVisuals.mount_scene(
		vm,
		"res://assets/hollow_pact/props/hillside_windmill.glb",
		16.5,
		1,
		-32.0,
		Vector3(24.0, 0.0, -22.0)
	)
	if windmill_model_root != null:
		windmill_model_root.name = "HillsideWindmill"
		HollowVisuals.tint_model(windmill_model_root, Color(0.48, 0.47, 0.45))

	# Chunky mossy stone retaining walls lining village terraces (weathered dark ash-stone while cursed!)
	for rw in [
		{"p": Vector3(11.5, 0.0, 14.5), "yaw": -85.0},
		{"p": Vector3(-11.5, 0.0, 15.0), "yaw": 88.0},
		{"p": Vector3(-10.5, 0.0, -14.0), "yaw": 12.0},
		{"p": Vector3(12.5, 0.0, -16.5), "yaw": -16.0},
	]:
		var rw_node := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/stone_retaining_wall.glb", 8.0, 0, float(rw["yaw"]), rw["p"])
		if rw_node != null:
			HollowVisuals.tint_model(rw_node, Color(0.38, 0.40, 0.37))
			retaining_wall_roots.append(rw_node)

	# Mountain landmark is now tracked cleanly on the top-center RPG Compass Bar!

	# 2. MULTI-LAYER PHOTOREALISTIC 3D WATERFALL (Wet Cliff Core + Inner Plunge Sheet + Outer Spray Veil!)
	waterfall_shader_mat = HollowMaterials.make_waterfall_material(false)
	waterfall_shader_mat.set_shader_parameter("water_tint", Color(0.15, 0.21, 0.23, 0.88))
	waterfall_shader_mat.set_shader_parameter("foam_tint", Color(0.76, 0.80, 0.82, 0.94))
	waterfall_veil_mat = HollowMaterials.make_waterfall_material(true)
	waterfall_veil_mat.set_shader_parameter("water_tint", Color(0.24, 0.30, 0.32, 0.80))
	waterfall_veil_mat.set_shader_parameter("foam_tint", Color(0.84, 0.88, 0.90, 0.92))
	waterfall_veil_mat.set_shader_parameter("fall_speed", 2.15)

	var wf_holder := HollowVisuals.mount_scene(
		vm,
		"res://assets/hollow_pact/props/waterfall_cascade.glb",
		23.2,
		1,
		-16.0,
		Vector3(31.5, -0.55, -76.4)
	)
	if wf_holder != null:
		wf_holder.name = "WaterfallUpper"
		for c in wf_holder.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_override = waterfall_shader_mat
	else:
		var wf_fallback := MeshInstance3D.new()
		wf_fallback.name = "WaterfallUpper"
		var q1 := QuadMesh.new()
		q1.size = Vector2(6.8, 22.0)
		wf_fallback.mesh = q1
		wf_fallback.position = Vector3(31.5, 10.5, -76.5)
		wf_fallback.material_override = waterfall_shader_mat
		vm.add_child(wf_fallback)

	# Second outer aerated spray & tumbling froth veil offset slightly forward for real 3D volumetric depth!
	var wf_veil := HollowVisuals.mount_scene(
		vm,
		"res://assets/hollow_pact/props/waterfall_cascade.glb",
		23.6,
		1,
		-16.0,
		Vector3(31.2, -0.45, -75.6)
	)
	if wf_veil != null:
		wf_veil.name = "WaterfallOuterVeil"
		for c in wf_veil.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_override = waterfall_veil_mat

	# Grounded wet dark basalt cliff face & Highland Gorge Canyon feeding the waterfall (water flows FROM the mountain!)
	var wet_rock_mat := HollowMaterials.make_wet_boulder_material()
	var rock_meshes := [
		HollowMaterials.build_craggy_boulder_mesh(11),
		HollowMaterials.build_craggy_boulder_mesh(29),
		HollowMaterials.build_craggy_boulder_mesh(47),
		HollowMaterials.build_craggy_boulder_mesh(73),
	]
	for lip_spec in [
		# Tall solid grounded alpine cliff face buried into earth (Y=0) rising behind the waterfall
		{"p": Vector3(32.5, 0.5, -84.2), "s": Vector3(14.5, 25.0, 9.5), "m": 0},
		# Twin Alpine Gorge Walls deeply grounded at Y=-1.0 flanking the Highland Mountain Stream!
		{"p": Vector3(22.0, -0.5, -86.8), "s": Vector3(11.5, 31.0, 13.0), "m": 1},
		{"p": Vector3(43.2, -0.5, -85.8), "s": Vector3(12.0, 32.0, 13.5), "m": 2},
		{"p": Vector3(23.0, 1.5, -96.8), "s": Vector3(11.0, 29.0, 12.5), "m": 3},
		{"p": Vector3(42.0, 1.5, -95.8), "s": Vector3(11.5, 30.0, 12.5), "m": 0},
		# Mossy wet spillway boulders framing the top waterfall lip where the highland stream spills over!
		{"p": Vector3(26.8, 21.8, -79.2), "s": Vector3(2.8, 2.2, 2.6), "m": 2},
		{"p": Vector3(37.6, 21.8, -78.4), "s": Vector3(3.0, 2.4, 2.8), "m": 3},
		# Grounded wet gorge base boulders flanking the plunge pool!
		{"p": Vector3(25.0, 0.2, -75.0), "s": Vector3(4.2, 3.0, 3.6), "m": 3},
		{"p": Vector3(37.5, 0.2, -74.0), "s": Vector3(4.6, 3.4, 3.8), "m": 1},
	]:
		var lr := MeshInstance3D.new()
		lr.mesh = rock_meshes[int(lip_spec["m"])]
		lr.position = lip_spec["p"]
		lr.scale = lip_spec["s"]
		lr.material_override = wet_rock_mat
		vm.add_child(lr)

	# HIGHLAND MOUNTAIN SOURCE STREAM flowing out of the alpine gorge canyon at Y=21.9m toward the cliff edge!
	var high_stream := MeshInstance3D.new()
	high_stream.name = "WaterfallSourceStream"
	var hs_mesh := PlaneMesh.new()
	hs_mesh.size = Vector2(9.2, 22.0)
	hs_mesh.subdivide_width = 10
	hs_mesh.subdivide_depth = 16
	high_stream.mesh = hs_mesh
	high_stream.position = Vector3(32.8, 21.85, -90.8)
	high_stream.rotation.y = deg_to_rad(-14.0)
	high_stream.material_override = waterfall_shader_mat
	vm.add_child(high_stream)

	# CURVED 90-DEGREE SPILLWAY CREST bending the rushing Highland Creek smoothly over the rock lip into the plunge!
	var crest_lip := MeshInstance3D.new()
	crest_lip.name = "WaterfallCrestLip"
	crest_lip.mesh = HollowMaterials.build_waterfall_crest_mesh(8.2, 3.0)
	crest_lip.position = Vector3(31.8, 22.05, -79.8)
	crest_lip.rotation.y = deg_to_rad(-16.0)
	crest_lip.material_override = waterfall_shader_mat
	vm.add_child(crest_lip)

	# Organic animated foaming plunge-boil shockwave decal (replaces cartoon white TorusMesh!)
	plunge_boil_mat = HollowMaterials.make_plunge_boil_material()
	plunge_boil_mat.set_shader_parameter("foam_color", Color(0.80, 0.85, 0.88, 0.92))
	var boil := MeshInstance3D.new()
	boil.name = "WaterfallPlungeBoil"
	var b_plane := PlaneMesh.new()
	b_plane.size = Vector2(13.5, 11.5)
	boil.mesh = b_plane
	boil.position = Vector3(30.2, -0.175, -71.2)
	boil.material_override = plunge_boil_mat
	vm.add_child(boil)

	# Layer A: Billowing soft translucent waterfall mist clouds rising & drifting downwind!
	var mist := CPUParticles3D.new()
	mist.name = "WaterfallMist"
	mist.position = Vector3(30.0, 0.45, -71.2)
	mist.amount = 42
	mist.lifetime = 3.2
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(4.8, 0.55, 2.6)
	mist.direction = Vector3(-0.22, 1.0, 0.42)
	mist.spread = 48.0
	mist.gravity = Vector3(0.0, 0.14, 0.0)
	mist.initial_velocity_min = 0.55
	mist.initial_velocity_max = 1.55
	mist.scale_amount_min = 2.8
	mist.scale_amount_max = 5.4
	var mist_mesh := QuadMesh.new()
	mist_mesh.size = Vector2(1.45, 1.45)
	var mist_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/hollow_pact/textures/soft_mist.png"):
		mist_mat.albedo_texture = load("res://assets/hollow_pact/textures/soft_mist.png")
	mist_mat.albedo_color = Color(0.90, 0.95, 0.98, 0.48)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist_mesh.material = mist_mat
	mist.mesh = mist_mesh
	vm.add_child(mist)

	# Layer B: Crisp high-velocity impact water spray droplets arcing outward from plunge base!
	var spray := CPUParticles3D.new()
	spray.name = "WaterfallSpray"
	spray.position = Vector3(30.2, 0.05, -71.4)
	spray.amount = 52
	spray.lifetime = 1.15
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(3.4, 0.25, 1.4)
	spray.direction = Vector3(-0.1, 1.0, 0.65)
	spray.spread = 56.0
	spray.gravity = Vector3(0.0, -7.8, 0.0)
	spray.initial_velocity_min = 2.4
	spray.initial_velocity_max = 5.2
	spray.scale_amount_min = 0.22
	spray.scale_amount_max = 0.58
	var spray_mesh := QuadMesh.new()
	spray_mesh.size = Vector2(0.55, 0.55)
	var spray_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/hollow_pact/textures/soft_mist.png"):
		spray_mat.albedo_texture = load("res://assets/hollow_pact/textures/soft_mist.png")
	spray_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.72)
	spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spray_mesh.material = spray_mat
	spray.mesh = spray_mesh
	vm.add_child(spray)

	# 3. CONTINUOUS PHOTOREAL FLOWING WATERWAYS (Natural glassy olive-slate river -> bayou swamp lake!)
	river_shader_mat = HollowMaterials.make_river_material(Vector2(-1.0, 0.0), 0.22, false)
	river_shader_mat.set_shader_parameter("flow_speed", 0.58)
	river_shader_mat.set_shader_parameter("shallow_color", Color(0.10, 0.13, 0.09, 0.44))
	river_shader_mat.set_shader_parameter("deep_color", Color(0.025, 0.045, 0.045, 0.88))
	river_shader_mat.set_shader_parameter("sky_reflect_col", Color(0.42, 0.45, 0.48))
	river_shader_mat.set_shader_parameter("foam_color", Color(0.74, 0.78, 0.78, 0.85))

	upper_stream_mat = HollowMaterials.make_river_material(Vector2(0.0, 1.0), 0.38, false)
	upper_stream_mat.set_shader_parameter("flow_speed", 0.82)
	upper_stream_mat.set_shader_parameter("shallow_color", Color(0.10, 0.14, 0.11, 0.46))
	upper_stream_mat.set_shader_parameter("deep_color", Color(0.025, 0.05, 0.055, 0.88))
	upper_stream_mat.set_shader_parameter("sky_reflect_col", Color(0.42, 0.45, 0.48))
	upper_stream_mat.set_shader_parameter("foam_color", Color(0.76, 0.80, 0.80, 0.88))

	plunge_pool_mat = HollowMaterials.make_river_material(Vector2(-0.18, 0.98), 0.56, true)
	plunge_pool_mat.set_shader_parameter("flow_speed", 0.88)
	plunge_pool_mat.set_shader_parameter("wave_amp", 0.048)
	plunge_pool_mat.set_shader_parameter("shallow_color", Color(0.10, 0.15, 0.13, 0.52))
	plunge_pool_mat.set_shader_parameter("deep_color", Color(0.025, 0.05, 0.06, 0.90))
	plunge_pool_mat.set_shader_parameter("sky_reflect_col", Color(0.42, 0.45, 0.48))
	plunge_pool_mat.set_shader_parameter("foam_color", Color(0.80, 0.84, 0.85, 0.90))

	# Organic Feathered Plunge Pool Lake at base of waterfall (Y = -0.20, replaces rigid CylinderMesh!)
	var pool := MeshInstance3D.new()
	pool.name = "WaterfallPlungePool"
	var pm := PlaneMesh.new()
	pm.size = Vector2(21.5, 20.5)
	pm.subdivide_width = 20
	pm.subdivide_depth = 20
	pool.mesh = pm
	pool.position = Vector3(29.8, -0.20, -70.5)
	pool.material_override = plunge_pool_mat
	vm.add_child(pool)

	# Wide Continuous Upper Stream flowing South from Plunge Pool Lake (28, -72) right into Main River (28, -34)!
	var seg_a := MeshInstance3D.new()
	seg_a.name = "RiverUpperReach"
	var qa := PlaneMesh.new()
	qa.size = Vector2(15.2, 41.0)
	qa.subdivide_width = 16
	qa.subdivide_depth = 36
	seg_a.mesh = qa
	seg_a.position = Vector3(28.0, -0.22, -53.0)
	seg_a.material_override = upper_stream_mat
	vm.add_child(seg_a)

	# Main Valley River Channel flowing Westward from (35, -34) right UNDER Stone Arch Bridge (0, -34) into Swamp (-48.5, -34)!
	var seg_b := MeshInstance3D.new()
	seg_b.name = "RiverValleyChannel"
	var qb := PlaneMesh.new()
	qb.size = Vector2(85.0, 10.4)
	qb.subdivide_width = 64
	qb.subdivide_depth = 14
	seg_b.mesh = qb
	seg_b.position = Vector3(-6.8, -0.24, -34.0)
	seg_b.material_override = river_shader_mat
	vm.add_child(seg_b)

	# 64 Sculpted Craggy Mossy Boulders organically breaking up EVERY straight bank edge (zero spheres!)
	var rock_rng := RandomNumberGenerator.new()
	rock_rng.seed = 4099
	var bank_boulders: Array[Dictionary] = []
	# Plunge pool rim boulders
	for k in 14:
		var ang := (float(k) / 14.0) * TAU
		if ang > 0.95 and ang < 2.15:
			continue # Leave South outlet channel open into Upper Stream!
		var rx := 29.8 + cos(ang) * rock_rng.randf_range(8.4, 10.6)
		var rz := -70.8 + sin(ang) * rock_rng.randf_range(7.8, 10.0)
		bank_boulders.append({"p": Vector3(rx, rock_rng.randf_range(0.05, 0.45), rz), "s": rock_rng.randf_range(1.1, 2.4)})
	# Upper stream east & west banks
	for zi in range(-64, -36, 4):
		bank_boulders.append({"p": Vector3(20.6 + rock_rng.randf_range(-0.6, 0.8), 0.12, float(zi) + rock_rng.randf_range(-1.1, 1.1)), "s": rock_rng.randf_range(0.85, 1.75)})
		bank_boulders.append({"p": Vector3(35.4 + rock_rng.randf_range(-0.8, 0.6), 0.15, float(zi) + rock_rng.randf_range(-1.1, 1.1)), "s": rock_rng.randf_range(0.95, 1.90)})
	# Main river north & south banks (clear of Stone Arch Bridge at X=-5..+5!)
	for xi in range(-46, 36, 5):
		if absf(float(xi)) < 6.2:
			continue
		bank_boulders.append({"p": Vector3(float(xi) + rock_rng.randf_range(-1.2, 1.2), 0.05, -29.2 + rock_rng.randf_range(-0.4, 0.6)), "s": rock_rng.randf_range(0.70, 1.45)})
		if float(xi) < 19.5:
			bank_boulders.append({"p": Vector3(float(xi) + rock_rng.randf_range(-1.2, 1.2), 0.05, -38.8 + rock_rng.randf_range(-0.6, 0.4)), "s": rock_rng.randf_range(0.75, 1.55)})
	# Swamp Lake East & South organic boulder shorelines + Swamp Island rim (eliminates straight rectangular lake edges!)
	for szi in range(-86, 4, 6):
		if absf(float(szi) + 20.0) < 4.5 or absf(float(szi) + 34.0) < 5.5:
			continue
		bank_boulders.append({"p": Vector3(-48.0 + rock_rng.randf_range(-1.0, 0.9), 0.02, float(szi) + rock_rng.randf_range(-1.5, 1.5)), "s": rock_rng.randf_range(1.1, 2.2)})
	for sxi in range(-132, -50, 8):
		bank_boulders.append({"p": Vector3(float(sxi) + rock_rng.randf_range(-2.0, 2.0), 0.02, 4.0 + rock_rng.randf_range(-1.0, 0.9)), "s": rock_rng.randf_range(1.2, 2.5)})
	for ik in 14:
		var iang := (float(ik) / 14.0) * TAU
		if absf(iang) < 0.40 or absf(iang - TAU) < 0.40:
			continue # Leave Island Dock east landing clear!
		bank_boulders.append({"p": Vector3(-98.0 + cos(iang) * 12.6, -0.05, -52.0 + sin(iang) * 12.6), "s": rock_rng.randf_range(0.9, 1.8)})
	# Half-submerged natural river rapids stones in upper stream & bend
	for mid_p in [Vector3(25.8, -0.35, -58.0), Vector3(30.4, -0.32, -48.5), Vector3(23.5, -0.34, -36.2), Vector3(-22.0, -0.36, -36.5), Vector3(-34.0, -0.35, -31.8)]:
		bank_boulders.append({"p": mid_p, "s": rock_rng.randf_range(0.85, 1.35)})

	for bi in bank_boulders.size():
		var bd := bank_boulders[bi]
		var b := MeshInstance3D.new()
		b.mesh = rock_meshes[bi % rock_meshes.size()]
		b.position = bd["p"]
		var sc: float = bd["s"]
		b.scale = Vector3(sc * rock_rng.randf_range(0.85, 1.35), sc * rock_rng.randf_range(0.50, 0.85), sc * rock_rng.randf_range(0.85, 1.30))
		b.rotation.y = rock_rng.randf_range(0.0, TAU)
		b.material_override = wet_rock_mat
		vm.add_child(b)

	# Tall Dense Cattails & Marsh Reeds lining Plunge Pool, Upper Stream, Main River & Swamp Shores (eL4-4jm5ruzYVkvU.mp4!)
	var reed_xforms: Array[Transform3D] = []
	var cattail_xforms: Array[Transform3D] = []
	for _r in 360:
		var rx: float
		var rz: float
		var pick := rock_rng.randf()
		if pick < 0.18:
			rx = (20.4 if rock_rng.randf() < 0.5 else 35.6) + rock_rng.randf_range(-1.4, 1.4)
			rz = rock_rng.randf_range(-74.0, -37.0)
		elif pick < 0.48:
			rx = rock_rng.randf_range(-47.0, 34.0)
			if absf(rx) < 6.5:
				continue
			rz = (-29.3 if rock_rng.randf() < 0.5 else -38.7) + rock_rng.randf_range(-1.1, 1.1)
		elif pick < 0.72:
			rx = -48.6 + rock_rng.randf_range(-2.2, 1.4)
			rz = rock_rng.randf_range(-90.0, 3.0)
			if absf(rz + 20.0) < 4.5 or absf(rz + 34.0) < 4.5:
				continue
		elif pick < 0.88:
			rx = rock_rng.randf_range(-132.0, -50.0)
			rz = (3.4 if rock_rng.randf() < 0.65 else -93.2) + rock_rng.randf_range(-2.2, 1.2)
		else:
			var iang := rock_rng.randf_range(0.0, TAU)
			if absf(iang) < 0.45 or absf(iang - TAU) < 0.45:
				continue
			rx = -98.0 + cos(iang) * rock_rng.randf_range(12.0, 14.5)
			rz = -52.0 + sin(iang) * rock_rng.randf_range(12.0, 14.5)
		var rs := rock_rng.randf_range(0.85, 1.48)
		var rb := Basis(Vector3.UP, rock_rng.randf_range(0.0, TAU)).scaled(Vector3(rs, rs * rock_rng.randf_range(0.85, 1.32), rs))
		var xf := Transform3D(rb, Vector3(rx, -0.38, rz))
		reed_xforms.append(xf)
		if rock_rng.randf() < 0.58:
			cattail_xforms.append(xf)

	if not reed_xforms.is_empty():
		var reeds_mm := MultiMeshInstance3D.new()
		reeds_mm.name = "ShorelineRiverReeds"
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = HollowMaterials.build_river_reed_mesh()
		rmm.instance_count = reed_xforms.size()
		for ri in reed_xforms.size():
			rmm.set_instance_transform(ri, reed_xforms[ri])
		reeds_mm.multimesh = rmm
		var rmat := HollowMaterials.create_grass_material()
		rmat.set_shader_parameter("base_color", Color(0.07, 0.11, 0.06))
		rmat.set_shader_parameter("tip_color", Color(0.24, 0.28, 0.14))
		rmat.set_shader_parameter("gust_highlight", Color(0.36, 0.38, 0.18))
		rmat.set_shader_parameter("wind_strength", 0.14)
		reeds_mm.material_override = rmat
		reeds_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vm.add_child(reeds_mm)

	if not cattail_xforms.is_empty():
		var cat_mm := MultiMeshInstance3D.new()
		cat_mm.name = "SwampCattailHeads"
		var cmm := MultiMesh.new()
		cmm.transform_format = MultiMesh.TRANSFORM_3D
		cmm.mesh = HollowMaterials.build_cattail_head_mesh()
		cmm.instance_count = cattail_xforms.size()
		for ci in cattail_xforms.size():
			cmm.set_instance_transform(ci, cattail_xforms[ci])
		cat_mm.multimesh = cmm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.16, 0.09, 0.05)
		cmat.roughness = 0.96
		cat_mm.material_override = cmat
		cat_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vm.add_child(cat_mm)

	# 340+ Floating Notched Swamp Lily Pads (reference frames 2, 35, 43!)
	var lily_xforms: Array[Transform3D] = []
	for _l in 340:
		var lx: float
		var lz: float
		var ly: float = WATER_Y + 0.018
		if rock_rng.randf() < 0.82:
			lx = rock_rng.randf_range(-132.0, -49.5)
			lz = rock_rng.randf_range(-91.0, 2.5)
			if Vector2(lx + 98.0, lz + 52.0).length() < 14.0:
				continue
			# Keep immediate boat dock slips tidy
			if Vector2(lx + 56.0, lz + 20.0).length() < 5.0:
				continue
		else:
			# Calm river edge pockets
			lx = rock_rng.randf_range(-46.0, 18.0)
			lz = (-29.8 if rock_rng.randf() < 0.5 else -38.1) + rock_rng.randf_range(-0.6, 0.6)
			ly = -0.222
		var ls := rock_rng.randf_range(0.55, 1.45)
		lily_xforms.append(Transform3D(Basis(Vector3.UP, rock_rng.randf_range(0.0, TAU)).scaled(Vector3(ls, 1.0, ls)), Vector3(lx, ly, lz)))
	if not lily_xforms.is_empty():
		var lily_mm := MultiMeshInstance3D.new()
		lily_mm.name = "SwampLilyPads"
		var lmm := MultiMesh.new()
		lmm.transform_format = MultiMesh.TRANSFORM_3D
		lmm.mesh = HollowMaterials.build_lily_pad_mesh()
		lmm.instance_count = lily_xforms.size()
		for li in lily_xforms.size():
			lmm.set_instance_transform(li, lily_xforms[li])
		lily_mm.multimesh = lmm
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.24, 0.34, 0.14)
		lmat.roughness = 0.42
		lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		lily_mm.material_override = lmat
		lily_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vm.add_child(lily_mm)

	# 160+ Swaying Submerged Underwater Aquatic Weeds & Kelp on Riverbed Floor (INSIDE THE WATER realism!)
	var weed_xforms: Array[Transform3D] = []
	for _w in 160:
		var wx: float
		var wz: float
		var wy: float = -1.10
		if rock_rng.randf() < 0.65:
			wx = rock_rng.randf_range(-46.0, 34.0)
			wz = rock_rng.randf_range(-37.8, -30.2)
		elif rock_rng.randf() < 0.85:
			wx = rock_rng.randf_range(22.0, 34.0)
			wz = rock_rng.randf_range(-72.0, -37.0)
		else:
			wx = rock_rng.randf_range(-88.0, -50.0)
			wz = rock_rng.randf_range(-84.0, -2.0)
			wy = -1.58
		var ws := rock_rng.randf_range(0.85, 1.55)
		weed_xforms.append(Transform3D(Basis(Vector3.UP, rock_rng.randf_range(-0.5, 0.5)).scaled(Vector3(ws, ws, ws)), Vector3(wx, wy, wz)))
	if not weed_xforms.is_empty():
		var weed_mm := MultiMeshInstance3D.new()
		weed_mm.name = "UnderwaterRiverWeeds"
		var wmm := MultiMesh.new()
		wmm.transform_format = MultiMesh.TRANSFORM_3D
		wmm.mesh = HollowMaterials.build_underwater_weed_mesh()
		wmm.instance_count = weed_xforms.size()
		for wi in weed_xforms.size():
			wmm.set_instance_transform(wi, weed_xforms[wi])
		weed_mm.multimesh = wmm
		var wmat := HollowMaterials.create_grass_material()
		wmat.set_shader_parameter("base_color", Color(0.05, 0.14, 0.08))
		wmat.set_shader_parameter("tip_color", Color(0.12, 0.28, 0.14))
		wmat.set_shader_parameter("gust_highlight", Color(0.18, 0.36, 0.18))
		wmat.set_shader_parameter("wind_strength", 0.24)
		weed_mm.material_override = wmat
		weed_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vm.add_child(weed_mm)

	# 34 Flooded Bayou Cypress Trees Standing Directly IN the Swamp Water with Draped Wispy Spanish Moss (eL4-4jm5ruzYVkvU.mp4!)
	var cypress_bark_mat := HollowMaterials.make_dark_timber_material(Color(0.32, 0.28, 0.24))
	var moss_mat := HollowMaterials.make_spanish_moss_material()
	var cypress_variants := [
		HollowMaterials.build_swamp_cypress_meshes(17),
		HollowMaterials.build_swamp_cypress_meshes(33),
		HollowMaterials.build_swamp_cypress_meshes(51),
	]
	var cypress_spots: Array[Vector3] = [
		Vector3(-56.0, 0.0, -6.0), Vector3(-64.0, 0.0, -4.0), Vector3(-76.0, 0.0, -8.0),
		Vector3(-90.0, 0.0, -10.0), Vector3(-106.0, 0.0, -12.0), Vector3(-122.0, 0.0, -14.0),
		Vector3(-128.0, 0.0, -32.0), Vector3(-126.0, 0.0, -52.0), Vector3(-128.0, 0.0, -72.0),
		Vector3(-118.0, 0.0, -86.0), Vector3(-98.0, 0.0, -88.0), Vector3(-66.0, 0.0, -86.0),
		Vector3(-56.0, 0.0, -78.0), Vector3(-54.0, 0.0, -60.0), Vector3(-54.0, 0.0, -44.0),
		Vector3(-68.0, 0.0, -28.0), Vector3(-70.0, 0.0, -52.0), Vector3(-64.0, 0.0, -72.0),
		Vector3(-116.0, 0.0, -40.0), Vector3(-118.0, 0.0, -64.0), Vector3(-104.0, 0.0, -78.0),
		Vector3(-90.0, 0.0, -26.0), Vector3(-108.0, 0.0, -28.0), Vector3(-86.0, 0.0, -76.0),
		Vector3(-128.0, 0.0, -2.0), Vector3(-78.0, 0.0, 0.0), Vector3(-58.0, 0.0, -90.0),
		Vector3(-112.0, 0.0, -2.0), Vector3(-62.0, 0.0, -14.0), Vector3(-122.0, 0.0, -80.0),
		Vector3(-50.0, 0.0, -28.0), Vector3(-50.0, 0.0, -40.0), Vector3(-42.0, 0.0, -39.5), Vector3(-36.0, 0.0, -28.5),
	]
	for ci in cypress_spots.size():
		var cv: Dictionary = cypress_variants[ci % cypress_variants.size()]
		var c_node := Node3D.new()
		c_node.name = "SwampCypress_%d" % ci
		c_node.position = cypress_spots[ci]
		c_node.rotation.y = rock_rng.randf_range(0.0, TAU)
		var cs := rock_rng.randf_range(0.88, 1.32)
		c_node.scale = Vector3(cs, cs * rock_rng.randf_range(0.90, 1.22), cs)
		var trunk_mi := MeshInstance3D.new()
		trunk_mi.mesh = cv["wood"]
		trunk_mi.material_override = cypress_bark_mat
		c_node.add_child(trunk_mi)
		var moss_mi := MeshInstance3D.new()
		moss_mi.mesh = cv["moss"]
		moss_mi.material_override = moss_mat
		c_node.add_child(moss_mi)
		vm.add_child(c_node)

	# Low-lying Drifting Bayou Surface Mist hovering over the Swamp & River (reference frames 2, 35, 43!)
	var bayou_mist := CPUParticles3D.new()
	bayou_mist.name = "SwampBayouMist"
	bayou_mist.position = Vector3(-86.0, 0.65, -45.0)
	bayou_mist.amount = 36
	bayou_mist.lifetime = 8.5
	bayou_mist.preprocess = 4.0
	bayou_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bayou_mist.emission_box_extents = Vector3(38.0, 0.45, 40.0)
	bayou_mist.direction = Vector3(0.4, 0.08, 0.2)
	bayou_mist.spread = 35.0
	bayou_mist.gravity = Vector3.ZERO
	bayou_mist.initial_velocity_min = 0.25
	bayou_mist.initial_velocity_max = 0.65
	bayou_mist.scale_amount_min = 9.0
	bayou_mist.scale_amount_max = 16.0
	var bm_mesh := QuadMesh.new()
	bm_mesh.size = Vector2(1.5, 0.9)
	var bm_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/hollow_pact/textures/soft_mist.png"):
		bm_mat.albedo_texture = load("res://assets/hollow_pact/textures/soft_mist.png")
	bm_mat.albedo_color = Color(0.82, 0.80, 0.74, 0.24)
	bm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bm_mesh.material = bm_mat
	bayou_mist.mesh = bm_mesh
	vm.add_child(bayou_mist)

	# Rustic wooden riverbank fences east & west of Stone Bridge (frames 16-18!)
	for fx in [-20.0, -12.0, 12.0, 20.0]:
		for fz in [-28.8, -39.2]:
			for px in [-2.6, 2.6]:
				var post := MeshInstance3D.new()
				var pm_box := BoxMesh.new()
				pm_box.size = Vector3(0.18, 1.05, 0.18)
				post.mesh = pm_box
				post.position = Vector3(fx + px, 0.52, fz)
				post.material_override = wood_fence_mat
				vm.add_child(post)
			for ry in [0.42, 0.80]:
				var rail := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(5.4, 0.11, 0.09)
				rail.mesh = rm
				rail.position = Vector3(fx, ry, fz)
				rail.material_override = wood_fence_mat
				vm.add_child(rail)

	# 4. SCULPTED TEXTURED STONE ARCH BRIDGE crossing the River at (0, 0, -34)
	var bridge := Node3D.new()
	bridge.name = "VillageRiverBridge"
	bridge.position = Vector3(0.0, 0.0, -34.0)
	nature.add_child(bridge)
	var b_vm := Node3D.new()
	b_vm.name = "VisualMesh"
	bridge.add_child(b_vm)
	var b_col := StaticBody3D.new()
	b_col.name = "BridgeCollision"
	b_col.collision_layer = 1
	b_col.collision_mask = 0
	bridge.add_child(b_col)

	# Mount sculpted Blender curved flagstone & beveled stone curb bridge (weathered grey while cursed!)
	bridge_model_root = HollowVisuals.mount_scene(b_vm, "res://assets/hollow_pact/props/stone_arch_bridge.glb", 13.0, 2, 0.0, Vector3(0.0, -0.78, 0.0))
	if bridge_model_root != null:
		HollowVisuals.tint_model(bridge_model_root, Color(0.54, 0.55, 0.53))

	# Smooth walkable invisible collision matching the arched bridge deck + curb rails!
	# NOTE: Godot +X right-hand rule: +rot.x lifts -Z UP and +Z DOWN (South ramp climbs toward -Z);
	# -rot.x lifts +Z UP and -Z DOWN (North ramp descends toward -Z)! Verified by automated walk test.
	for col_spec in [
		{"p": Vector3(0.0, 0.27, 0.0),  "s": Vector3(6.8, 0.54, 6.2), "r": Vector3.ZERO},
		{"p": Vector3(0.0, 0.14, 4.9),  "s": Vector3(6.8, 0.24, 4.4), "r": Vector3(deg_to_rad(7.5), 0.0, 0.0)},
		{"p": Vector3(0.0, 0.14, -4.9), "s": Vector3(6.8, 0.24, 4.4), "r": Vector3(deg_to_rad(-7.5), 0.0, 0.0)},
		{"p": Vector3(-3.3, 0.72, 0.0), "s": Vector3(0.55, 0.50, 11.2), "r": Vector3.ZERO},
		{"p": Vector3(3.3, 0.72, 0.0),  "s": Vector3(0.55, 0.50, 11.2), "r": Vector3.ZERO},
	]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = col_spec["s"]
		cs.shape = sh
		cs.position = col_spec["p"]
		cs.rotation = col_spec["r"]
		b_col.add_child(cs)

func _add_bridge_part(
	vm: Node3D,
	col_body: StaticBody3D,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	solid: bool
) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	vm.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		cs.position = pos
		cs.rotation = rot
		col_body.add_child(cs)

# ---------------------------------------------------------------------------
# Reference-Video Village Hanging Lantern Posts
# ---------------------------------------------------------------------------
func _build_village_lantern_posts() -> void:
	var posts := Node3D.new()
	posts.name = "VillageLanternPosts"
	add_child(posts)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	posts.add_child(vm)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.26, 0.18, 0.11)
	wood_mat.roughness = 0.92
	var glow_mat := StandardMaterial3D.new()
	# Starts unlit weathered glass while cursed -> ignites warm golden glow when curse is lifted!
	glow_mat.albedo_color = Color(0.24, 0.25, 0.27)
	glow_mat.emission_enabled = false
	glow_mat.emission = Color(1.0, 0.72, 0.25)
	glow_mat.emission_energy_multiplier = 0.0
	village_lantern_glow_mat = glow_mat

	var lantern_coords := [
		{"p": Vector3(-5.5, 0.0, 15.0),  "yaw": 0.0},
		{"p": Vector3(6.5, 0.0, 2.0),    "yaw": PI},
		{"p": Vector3(5.2, 0.0, 22.0),   "yaw": PI},
		{"p": Vector3(-4.2, 0.0, -25.5), "yaw": 0.2},
		{"p": Vector3(4.2, 0.0, -42.5),  "yaw": -2.9},
		{"p": Vector3(-26.0, 0.0, 15.0), "yaw": 0.0},
		{"p": Vector3(-36.5, 0.0, 23.0), "yaw": 0.5},
		{"p": Vector3(-45.5, 0.0, -16.5),"yaw": 1.5},
	]
	for lp in lantern_coords:
		var post := Node3D.new()
		post.position = lp["p"]
		post.rotation.y = float(lp["yaw"])
		vm.add_child(post)

		var pole := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.20, 3.6, 0.20)
		pole.mesh = pm
		pole.position = Vector3(0.0, 1.8, 0.0)
		pole.material_override = wood_mat
		post.add_child(pole)

		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(1.15, 0.16, 0.16)
		arm.mesh = am
		arm.position = Vector3(0.45, 3.45, 0.0)
		arm.material_override = wood_mat
		post.add_child(arm)

		HollowVisuals.mount_scene(post, "res://assets/props/lantern.glb", 0.58, 1, 0.0, Vector3(0.88, 2.75, 0.0))

		var bulb := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.13
		bm.height = 0.26
		bulb.mesh = bm
		bulb.position = Vector3(0.88, 3.0, 0.0)
		bulb.material_override = glow_mat
		post.add_child(bulb)

		# Warm nighttime OmniLight3D pool illuminating town roads, square, bridge & Trader's Post!
		var omni := OmniLight3D.new()
		omni.position = Vector3(0.88, 2.85, 0.0)
		omni.light_color = Color(1.0, 0.78, 0.44)
		omni.light_energy = 0.0
		omni.omni_range = 16.0
		omni.omni_attenuation = 1.45
		omni.shadow_enabled = false
		omni.visible = false
		post.add_child(omni)
		night_lantern_lights.append(omni)

## Updates town lantern glow pools & moonlit water reflections dynamically for night vs day!
func set_night_lighting(moon_strength: float, restored: bool) -> void:
	if absf(moon_strength - _last_night_strength) < 0.015 and restored == _last_night_restored:
		return
	_last_night_strength = moon_strength
	_last_night_restored = restored
	var glow_on := restored or moon_strength > 0.20
	if village_lantern_glow_mat != null:
		if glow_on:
			village_lantern_glow_mat.albedo_color = Color(1.0, 0.88, 0.52)
			village_lantern_glow_mat.emission_enabled = true
			village_lantern_glow_mat.emission = Color(1.0, 0.74, 0.28)
			village_lantern_glow_mat.emission_energy_multiplier = 2.6 if restored else lerpf(0.0, 2.2, moon_strength)
		else:
			village_lantern_glow_mat.albedo_color = Color(0.24, 0.25, 0.27)
			village_lantern_glow_mat.emission_enabled = false
			village_lantern_glow_mat.emission_energy_multiplier = 0.0
	for l in night_lantern_lights:
		if is_instance_valid(l):
			l.visible = moon_strength > 0.05
			l.light_energy = moon_strength * (1.85 if restored else 1.55)

## Syncs live sun/moon/sky/fog optics into every water & waterfall shader for true per-pixel reflections & glitter!
func sync_water_lighting(sun_dir: Vector3, sun_col: Color, moon_dir: Vector3, moon_strength: float, sky_top: Color, sky_hor: Color, fog_col: Color, fog_dens: float) -> void:
	for wmat in [river_shader_mat, upper_stream_mat, plunge_pool_mat, swamp_shader_mat]:
		if wmat != null:
			wmat.set_shader_parameter("sun_dir", sun_dir)
			wmat.set_shader_parameter("sun_color", sun_col)
			wmat.set_shader_parameter("moon_dir", moon_dir)
			wmat.set_shader_parameter("moon_strength", moon_strength)
			wmat.set_shader_parameter("sky_top_col", sky_top)
			wmat.set_shader_parameter("sky_reflect_col", sky_hor)
			wmat.set_shader_parameter("fog_color", fog_col)
			wmat.set_shader_parameter("fog_density", fog_dens)
	for wf in [waterfall_shader_mat, waterfall_veil_mat]:
		if wf != null:
			wf.set_shader_parameter("sun_dir", sun_dir)
			wf.set_shader_parameter("sun_color", sun_col)
			wf.set_shader_parameter("moon_strength", moon_strength)
			wf.set_shader_parameter("fog_color", fog_col)
			wf.set_shader_parameter("fog_density", fog_dens)
	if plunge_boil_mat != null:
		plunge_boil_mat.set_shader_parameter("moon_strength", moon_strength)

# ---------------------------------------------------------------------------
# Reference-Video Dense Curved 3D Grass Meadow + Wildflower Patches (2 Draw Calls!)
# ---------------------------------------------------------------------------
func _build_swaying_grass_blades() -> void:
	var grass_node := MultiMeshInstance3D.new()
	grass_node.name = "StylizedGrassField"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = HollowMaterials.build_grass_tuft_mesh()

	var transforms: Array[Transform3D] = []
	var flower_transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	var tier_str := String(perf_profile.get("tier", "MEDIUM"))
	var grass_cap := 4200 if tier_str == "LOW" else (7200 if tier_str == "MEDIUM" else 9600)
	var flower_cap := 450 if tier_str == "LOW" else 950
	var attempts := 8500 if tier_str == "LOW" else 14500
	for _i in attempts:
		var gx := rng.randf_range(-44.0, 96.0)
		var gz := rng.randf_range(-74.0, 42.0)
		# Skip ALL water basins, sunken river channel, upper waterfall stream, roads & houses!
		if bool(get_water_info_at(Vector3(gx, 0.0, gz)).get("in_water", false)):
			continue
		if absf(gz + 34.0) < 5.2 and gx < 36.0:
			continue
		if gx > 19.5 and gx < 36.5 and gz < -29.0 and gz > -76.5:
			continue
		if absf(gx) < 3.1 and gz < 22.0 and gz > -74.0:
			continue
		if Vector2(gx, gz - 8.0).length() < 8.6:
			continue
		if absf(gz - 18.0) < 2.9 and gx < -2.0 and gx > -42.0:
			continue
		if absf(gz + 2.0) < 2.6 and gx > 8.0 and gx < 48.0:
			continue
		var in_house := false
		for h in houses.values():
			var hh := h as HollowHouse
			if absf(gx - hh.position.x) < (hh.house_size.x * 0.62 + 0.85) and absf(gz - hh.position.z) < (hh.house_size.z * 0.62 + 0.85):
				in_house = true
				break
		if in_house:
			continue
		var s := rng.randf_range(0.92, 1.65)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.38), s))
		var xf := Transform3D(b, Vector3(gx, 0.0, gz))
		transforms.append(xf)
		if flower_transforms.size() < flower_cap and rng.randf() < 0.11:
			flower_transforms.append(xf)
		if transforms.size() >= grass_cap:
			break

	# Lush swaying grass BLANKETING THE TOWER HILLS PLATEAU (Y = 7.5m) & MT. HOLLOWCREST GRASSY FOOTHILLS!
	for _t in 1400:
		var hx := rng.randf_range(-32.0, 32.0)
		var hz := rng.randf_range(-143.0, -100.0)
		if Vector2(hx, hz + 126.0).length() < 7.8 or Vector2(hx, hz + 111.0).length() < 8.5:
			continue
		if Vector2(hx - 24.0, hz + 128.0).length() < 6.2:
			continue
		var s := rng.randf_range(0.95, 1.55)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.3), s))
		var xf := Transform3D(b, Vector3(hx, TOWER_PLATEAU_Y, hz))
		transforms.append(xf)
		if flower_transforms.size() < 1200 and rng.randf() < 0.12:
			flower_transforms.append(xf)

	# Grassy alpine foothill slopes rising along the south & west skirts of Mt. Hollowcrest!
	for _m in 1200:
		var mx := rng.randf_range(38.0, 96.0)
		var mz := rng.randf_range(-124.0, -78.0)
		var dist_peak := Vector2(mx - 58.0, mz + 106.0).length()
		if dist_peak < 18.0 or dist_peak > 44.0:
			continue
		# Matches grassy lower slope elevation of alpine_mountain_waterfall.glb
		var slope_y := clampf((44.0 - dist_peak) * 0.42, 0.0, 11.5)
		var s := rng.randf_range(1.1, 1.8)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.4), s))
		transforms.append(Transform3D(b, Vector3(mx, slope_y, mz)))

	mm.instance_count = transforms.size()
	for idx in transforms.size():
		mm.set_instance_transform(idx, transforms[idx])
	grass_node.multimesh = mm
	grass_shader_mat = HollowMaterials.create_grass_material()
	# Starts as WITHERED DEAD CHARCOAL-STRAW GRASS (exact dzF6TpuKonxKgsqa.mp4 frames 1, 3, 12!)
	grass_shader_mat.set_shader_parameter("base_color", Color(0.09, 0.08, 0.06))
	grass_shader_mat.set_shader_parameter("tip_color", Color(0.38, 0.34, 0.25))
	grass_shader_mat.set_shader_parameter("gust_highlight", Color(0.48, 0.43, 0.32))
	grass_node.material_override = grass_shader_mat
	grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_visuals.add_child(grass_node)

	# Delicate wildflowers remain dormant (hidden) while cursed -> burst into bloom when curse is lifted!
	if not flower_transforms.is_empty():
		var fl_node := MultiMeshInstance3D.new()
		fl_node.name = "MeadowWildflowers"
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.mesh = HollowMaterials.build_wildflower_mesh()
		fmm.instance_count = flower_transforms.size()
		for fi in flower_transforms.size():
			fmm.set_instance_transform(fi, flower_transforms[fi])
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.84, 0.88, 1.0)
		fmat.emission_enabled = true
		fmat.emission = Color(0.75, 0.82, 1.0)
		fmat.emission_energy_multiplier = 0.25
		fmat.roughness = 0.75
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fl_node.multimesh = fmm
		fl_node.material_override = fmat
		fl_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl_node.visible = false
		_world_visuals.add_child(fl_node)
		wildflowers_node = fl_node

# ---------------------------------------------------------------------------
# Cursed / Abandoned City Ruins Dressing (dzF6TpuKonxKgsqa.mp4)
# Clears away cleanly when the curse is lifted in World Transformation!
# ---------------------------------------------------------------------------
func _build_cursed_abandoned_ruins() -> void:
	cursed_ruins_root = Node3D.new()
	cursed_ruins_root.name = "CursedAbandonedRuins"
	add_child(cursed_ruins_root)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	cursed_ruins_root.add_child(vm)

	# 1. Iconic Ruined Stone Archways framing Village North Gate & Tower Courtyard (frames 2, 3, 12, 13, 16!)
	HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/archway_mesh.res", "res://assets/ruins/archway_albedo_0.jpg", 6.2, 1, 0.0, Vector3(0.0, 0.0, -16.5), Color(0.56, 0.58, 0.56))
	HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/archway_mesh.res", "res://assets/ruins/archway_albedo_0.jpg", 6.8, 1, 0.0, Vector3(0.0, TOWER_PLATEAU_Y, -102.0), Color(0.54, 0.56, 0.55))

	# 2. Toppled Weathered Stone King Statue resting beside the square (frames 1, 5, 8, 15!)
	var statue := HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/statue_mesh.res", "res://assets/ruins/statue_albedo_0.jpg", 3.4, 1, -35.0, Vector3(7.2, 0.05, 4.2), Color(0.55, 0.56, 0.54))
	if statue != null:
		statue.rotation_degrees.x = 68.0  # Toppled diagonally on its back in the rubble!

	# 3. Crumbling Ruined Stone Walls framing the abandoned village approaches (frames 3, 4, 8!)
	for rw in [
		{"p": Vector3(-7.5, 0.0, -16.5), "yaw": 8.0},
		{"p": Vector3(7.5, 0.0, -16.5),  "yaw": -10.0},
		{"p": Vector3(-9.5, 0.0, -2.5),  "yaw": 78.0},
		{"p": Vector3(11.5, 0.0, -2.5),  "yaw": -82.0},
	]:
		HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/ruined_stone_wall.glb", 7.2, 0, float(rw["yaw"]), rw["p"])

	# 4. Mossy Toppled Stone Rubble Piles lining the muddy road & houses (frames 2, 13, 15!)
	for rp in [
		{"p": Vector3(-5.2, 0.0, 14.0), "s": 2.4, "yaw": 22.0},
		{"p": Vector3(5.8, 0.0, 1.5),   "s": 2.6, "yaw": -40.0},
		{"p": Vector3(-4.8, 0.0, -12.0),"s": 2.5, "yaw": 65.0},
		{"p": Vector3(5.4, 0.0, -13.5), "s": 2.2, "yaw": 120.0},
		{"p": Vector3(-6.2, 0.0, -25.0),"s": 2.3, "yaw": -15.0},
		{"p": Vector3(6.0, 0.0, -25.5), "s": 2.4, "yaw": 48.0},
	]:
		HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/ruined_rubble_pile.glb", float(rp["s"]), -1, float(rp["yaw"]), rp["p"])

	# 5. Scattered Weathered Medieval Clay Urns along the abandoned courtyard & archway (frames 7, 8, 13-16!)
	var urn_coords := [
		Vector3(-4.2, 0.0, 10.5), Vector3(-3.6, 0.0, 9.6), Vector3(4.6, 0.0, 6.2),
		Vector3(5.3, 0.0, 5.4),   Vector3(-4.5, 0.0, -6.5), Vector3(-3.8, 0.0, -7.4),
		Vector3(4.2, 0.0, -8.8),  Vector3(4.9, 0.0, -9.8),  Vector3(-3.4, 0.0, -14.5),
		Vector3(3.6, 0.0, -14.8), Vector3(6.4, 0.0, 3.4),   Vector3(6.8, 0.0, 2.5),
	]
	for ui in urn_coords.size():
		HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/abandoned_clay_urn.glb", 0.85 + float(ui % 3) * 0.22, 1, float(ui * 45), urn_coords[ui])

# ---------------------------------------------------------------------------
# World Perimeter Containment Walls
# ---------------------------------------------------------------------------
func _build_perimeter_walls() -> void:
	# Invisible solid boundaries keeping player inside the connected valley
	_add_collider_only(Vector3(0.0, 6.0, 56.0), Vector3(310.0, 14.0, 2.0))
	_add_collider_only(Vector3(0.0, 6.0, -156.0), Vector3(310.0, 14.0, 2.0))
	_add_collider_only(Vector3(-150.0, 6.0, -50.0), Vector3(2.0, 14.0, 220.0))
	_add_collider_only(Vector3(132.0, 6.0, -50.0), Vector3(2.0, 14.0, 220.0))

# ---------------------------------------------------------------------------
# Zone Detection Query (for HUD & AI)
# ---------------------------------------------------------------------------
func get_zone_at(pos: Vector3) -> String:
	if biomes != null and biomes.active_level >= 1:
		var bname := biomes.get_active_zone_name()
		if not bname.is_empty():
			return bname
	if pos.z <= -72.0 and pos.x >= -46.0 and pos.x <= 46.0:
		return "The Tower & Cursed Hills"
	if Vector2(pos.x + 98.0, pos.z + 52.0).length() <= 17.5:
		return "The Swamp Island House"
	if pos.x <= -48.0 and pos.z <= 6.0 and pos.z >= -96.0:
		return "The Swamp & Waterways"
	if pos.x <= -28.0 and pos.z > 6.0:
		return "The Trader's Post"
	if pos.x >= 32.0:
		return "The Deep Woods & Bush Tracks"
	if pos.z < -26.0:
		return "Level 1 Forest & River"
	return "Revived City Hub"

# ---------------------------------------------------------------------------
# Builders & Helper Primitives (all decoupled into VisualMesh)
# ---------------------------------------------------------------------------
func _create_zone_root(node_name: String, _sign_pos: Vector3, _label: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	n.add_child(vm)
	return n

func _create_house(
	parent: Node3D,
	id: String,
	title: String,
	pos: Vector3,
	yaw: float,
	sz: Vector3,
	has_porch: bool = false,
	has_back_room: bool = false,
	back_flag: String = "",
	back_hint: String = "Locked",
	is_stilt: bool = false,
	is_tavern_flag: bool = false
) -> HollowHouse:
	var h := HollowHouse.new()
	h.name = "House_" + id
	h.house_title = title
	h.house_size = sz
	h.front_door_id = id + "_door"
	h.has_porch = has_porch
	h.is_stilt_house = is_stilt
	h.is_tavern = is_tavern_flag
	h.has_locked_back_room = has_back_room
	h.back_room_flag = back_flag
	h.back_room_hint = back_hint
	h.position = pos
	h.rotation.y = yaw
	parent.add_child(h)
	h.build()
	houses[id] = h
	return h

func _add_bed(parent: Node3D, id: String, label: String, local_pos: Vector3, yaw: float) -> InteractableBed:
	var bed := InteractableBed.new()
	bed.name = "Bed_" + id
	bed.interaction_id = id
	bed.display_name = label
	bed.position = local_pos
	bed.rotation.y = yaw
	parent.add_child(bed)
	return bed

func _add_pickup(
	parent: Node3D,
	id: String,
	label: String,
	item_id: String,
	amount: int,
	local_pos: Vector3,
	col: Color,
	sz: Vector3,
	flag: String = "",
	note: String = "",
	mesh_kind: String = "box"
) -> InteractablePickup:
	var p := InteractablePickup.new()
	p.name = "Pickup_" + id
	p.interaction_id = id
	p.display_name = label
	p.item_id = item_id
	p.item_amount = amount
	p.grants_flag = flag
	p.pickup_note = note
	p.mesh_kind = mesh_kind
	p.primitive_color = col
	p.primitive_size = sz
	p.position = local_pos
	parent.add_child(p)
	return p

func _add_inspectable(
	parent: Node3D,
	id: String,
	label: String,
	verb: String,
	local_pos: Vector3,
	sz: Vector3,
	col: Color,
	title: String,
	body: String,
	flag: String = "",
	solid: bool = false
) -> InteractableInspect:
	var insp := InteractableInspect.new()
	insp.name = "Inspect_" + id
	insp.interaction_id = id
	insp.display_name = label
	insp.action_verb = verb
	insp.mesh_size = sz
	insp.primitive_color = col
	insp.inspect_title = title
	insp.inspect_body = body
	insp.grants_flag = flag
	insp.has_collider = solid
	insp.position = local_pos
	parent.add_child(insp)
	return insp

func _build_dock(parent: Node3D, dock_name: String, pos: Vector3, sz: Vector3, sign_text: String) -> void:
	var dock := Node3D.new()
	dock.name = dock_name
	dock.position = pos
	parent.add_child(dock)

	# Walkable dock slab collider on parent (exact original bounds)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	dock.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	dock.add_child(vm)
	var dock_3d := HollowVisuals.mount_scene_box(
		vm,
		"res://assets/hollow_pact/props/swamp_dock.glb",
		Vector3(sz.x, 1.45, sz.z),
		0.0,
		Vector3(0.0, -0.78, 0.0)
	)
	if dock_3d == null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.40, 0.29, 0.18)
		mi.material_override = mat
		vm.add_child(mi)
	_add_landmark_label(dock, sign_text, Vector3(0.0, 2.35, 0.0), Color(0.95, 0.90, 0.72), 0.008)

func _add_landmark_label(parent: Node3D, text: String, offset: Vector3, col: Color, pixel_size: float) -> void:
	var vm := parent.get_node_or_null("VisualMesh") as Node3D
	if vm == null:
		vm = Node3D.new()
		vm.name = "VisualMesh"
		parent.add_child(vm)
	Interactable.create_floating_label(vm, text, offset, col, pixel_size)

func _add_fishing_spot(parent: Node3D, id: String, label: String, local_pos: Vector3) -> InteractableFishingSpot:
	var spot := InteractableFishingSpot.new()
	spot.name = "FishingSpot_" + id
	spot.interaction_id = id
	spot.display_name = label
	spot.position = local_pos
	parent.add_child(spot)
	fishing_spots.append(spot)
	return spot

func _add_shop_counter(parent: Node3D, shop_id: String, label: String, local_pos: Vector3, col: Color, sz: Vector3) -> InteractableShop:
	var s := InteractableShop.new()
	s.name = "Shop_" + shop_id
	s.interaction_id = "shop_" + shop_id
	s.shop_id = shop_id
	s.display_name = label
	s.primitive_color = col
	s.mesh_size = sz
	s.position = local_pos
	parent.add_child(s)
	shop_counters[shop_id] = s
	return s

func _add_campfire(parent: Node3D, id: String, label: String, local_pos: Vector3) -> InteractableCampfire:
	var c := InteractableCampfire.new()
	c.name = "Campfire_" + id
	c.interaction_id = id
	c.display_name = label
	c.position = local_pos
	parent.add_child(c)
	campfires.append(c)
	return c

func _add_swamp_stump(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "SwampDebris"
	n.position = pos
	parent.add_child(n)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	n.add_child(vm)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.36
	cm.height = 1.8
	mi.mesh = cm
	mi.position = Vector3(0.0, 0.6, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.20, 0.15)
	mi.material_override = mat
	vm.add_child(mi)

func _add_greybox_tree(parent: Node3D, pos: Vector3, height: float, variant_idx: int = 0) -> void:
	var tree := Node3D.new()
	tree.name = "ForestTree_%d" % variant_idx
	tree.position = pos
	parent.add_child(tree)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = height * 0.55
	col.shape = cyl
	col.position = Vector3(0.0, height * 0.275, 0.0)
	body.add_child(col)
	tree.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	tree.add_child(vm)

	var yaw_deg := float((variant_idx * 67) % 360)
	# BEFORE CURSE IS LIFTED: Sculpted gnarled dead dark-bark skeletal trees (dzF6TpuKonxKgsqa.mp4)!
	# On World Transformation, swap_forest_to_lush() replaces every tree live with BotW leaf-card oaks & apple trees!
	var mounted := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/cursed_dead_tree.glb", height * 1.15, 1, yaw_deg, Vector3.ZERO)
	if mounted == null:
		mounted = HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/stylized_village_tree.glb", height * 1.18, 1, yaw_deg, Vector3.ZERO)
		if mounted != null:
			HollowVisuals.fix_foliage_alpha_scissor(mounted)
	if mounted == null:
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.25
		tm.bottom_radius = 0.42
		tm.height = height * 0.55
		trunk.mesh = tm
		trunk.position = Vector3(0.0, height * 0.275, 0.0)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.28, 0.20, 0.14)
		trunk.material_override = tmat
		vm.add_child(trunk)

		var canopy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.15
		cm.bottom_radius = 2.1
		cm.height = height * 0.72
		canopy.mesh = cm
		canopy.position = Vector3(0.0, height * 0.68, 0.0)
		canopy.material_override = foliage_mat
		vm.add_child(canopy)

	forest_tree_nodes.append({"vm": vm, "height": height, "yaw": yaw_deg})

## Real-time World Transformation: replaces all dead cursed trees with lush BotW leaf-card oaks & apple trees,
## restores abandoned village houses, clears cursed ruins/rubble, blooms wildflowers & switches terrain to lush meadow!
func swap_forest_to_lush() -> int:
	if forest_transformed:
		return forest_tree_nodes.size()
	forest_transformed = true
	var swapped := 0
	var lush_paths := [
		"res://assets/hollow_pact/props/stylized_village_tree.glb",
		"res://assets/hollow_pact/props/stylized_apple_tree.glb",
	]
	for idx in forest_tree_nodes.size():
		var entry: Dictionary = forest_tree_nodes[idx]
		var vm: Node3D = entry.get("vm", null)
		if vm == null or not is_instance_valid(vm):
			continue
		for c in vm.get_children():
			vm.remove_child(c)
			c.queue_free()
		var h: float = float(entry.get("height", 6.0))
		var yaw_deg: float = float(entry.get("yaw", 0.0))
		var lush := HollowVisuals.mount_scene(vm, lush_paths[idx % lush_paths.size()], h * 1.24, 1, yaw_deg, Vector3.ZERO)
		if lush != null:
			HollowVisuals.fix_foliage_alpha_scissor(lush)
			swapped += 1

	# Swap ground terrain from muddy ash earth -> vibrant sunlit BotW painterly meadow!
	if ground_mat != null:
		HollowMaterials.apply_grass_pbr(ground_mat)
	# Restore every abandoned boarded-up house into warm golden-ochre BotW cottages!
	for h in houses.values():
		if h != null and h.has_method("set_restored_visuals"):
			h.set_restored_visuals(true)
	for rw_node in retaining_wall_roots:
		if is_instance_valid(rw_node):
			HollowVisuals.tint_model(rw_node, Color(1.0, 1.0, 1.0))
	if village_lantern_glow_mat != null:
		village_lantern_glow_mat.albedo_color = Color(1.0, 0.88, 0.50)
		village_lantern_glow_mat.emission_enabled = true
		village_lantern_glow_mat.emission_energy_multiplier = 2.6
	# Clear cursed ruin rubble & broken urns; bloom all meadow wildflowers!
	if cursed_ruins_root != null:
		cursed_ruins_root.visible = false
	if wildflowers_node != null:
		wildflowers_node.visible = true
	return swapped

# ---------------------------------------------------------------------------
# Step 0 Performance Profile Loader (res://performance_profile.json)
# ---------------------------------------------------------------------------
func _load_performance_profile() -> void:
	perf_profile = {
		"tier": "LOW",
		"target_fps": 60,
		"max_active_zone_size_meters": 500,
		"use_zone_chunk_streaming": true,
		"max_simultaneous_enemies": 12,
		"max_foliage_instances": 450,
	}
	if FileAccess.file_exists("res://performance_profile.json"):
		var raw := FileAccess.get_file_as_string("res://performance_profile.json")
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			for k in (parsed as Dictionary).keys():
				perf_profile[k] = (parsed as Dictionary)[k]

# ---------------------------------------------------------------------------
# Revived City Hub Expansion (Reference Videos 1 & 2: Wooden Entrance Archway,
# Covered Market Stalls w/ Hanging Banners, Tall Stone Watchtower / Bell Tower,
# Stone Yard Walls, Flower Planters, Hay Bales, Signpost & Day/Night Shrine)
# Every structure isolates visuals inside a swappable `VisualMesh` child node!
# ---------------------------------------------------------------------------
func _build_revived_city_expansion() -> void:
	revived_city_root = Node3D.new()
	revived_city_root.name = "RevivedCityExpansion"
	add_child(revived_city_root)

	var wood_dark := StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.26, 0.16, 0.09)
	wood_dark.roughness = 0.88

	var wood_warm := StandardMaterial3D.new()
	wood_warm.albedo_color = Color(0.40, 0.25, 0.13)
	wood_warm.roughness = 0.84

	var stone_warm := StandardMaterial3D.new()
	stone_warm.albedo_color = Color(0.62, 0.59, 0.53)
	stone_warm.roughness = 0.92
	HollowMaterials.apply_hill_rock_pbr(stone_warm)

	var stucco_cream := StandardMaterial3D.new()
	stucco_cream.albedo_color = Color(0.80, 0.73, 0.58)
	stucco_cream.roughness = 0.88

	var terracotta := StandardMaterial3D.new()
	terracotta.albedo_color = Color(0.72, 0.31, 0.19)
	terracotta.roughness = 0.78

	var roof_brown := StandardMaterial3D.new()
	roof_brown.albedo_color = Color(0.42, 0.23, 0.14)
	roof_brown.roughness = 0.82

	var banner_blue := StandardMaterial3D.new()
	banner_blue.albedo_color = Color(0.18, 0.44, 0.78)
	banner_blue.roughness = 0.78
	banner_blue.cull_mode = BaseMaterial3D.CULL_DISABLED

	var banner_olive := StandardMaterial3D.new()
	banner_olive.albedo_color = Color(0.38, 0.48, 0.22)
	banner_olive.roughness = 0.80
	banner_olive.cull_mode = BaseMaterial3D.CULL_DISABLED

	var banner_crimson := StandardMaterial3D.new()
	banner_crimson.albedo_color = Color(0.72, 0.20, 0.16)
	banner_crimson.roughness = 0.78
	banner_crimson.cull_mode = BaseMaterial3D.CULL_DISABLED

	var gold_trim := StandardMaterial3D.new()
	gold_trim.albedo_color = Color(0.92, 0.74, 0.26)
	gold_trim.metallic = 0.55
	gold_trim.roughness = 0.36

	# 1. WOODEN VILLAGE ENTRANCE ARCHWAY / GATE at North Road (0, 0, -17.5) — Video 1 Frame 2!
	_build_village_entrance_archway(
		revived_city_root, Vector3(0.0, 0.0, -17.5),
		wood_dark, wood_warm, stone_warm, roof_brown, banner_blue, gold_trim
	)

	# 2. THREE COVERED MARKET STALLS / SHOPS flanking Village Square & Alleys — Video 2 Frames 4, 12 & 23!
	_build_covered_market_stall(
		revived_city_root, "MarketStall_Blacksmith", "BLACKSMITH & WEAPONS",
		Vector3(-9.8, 0.0, 12.2), PI * 0.5,
		wood_dark, wood_warm, terracotta, banner_crimson, gold_trim, "trader"
	)
	_build_covered_market_stall(
		revived_city_root, "MarketStall_Apothecary", "POTIONS & PROVISIONS",
		Vector3(9.6, 0.0, -3.2), -PI * 0.5,
		wood_dark, wood_warm, banner_olive, banner_olive, gold_trim, "tavern"
	)
	_build_covered_market_stall(
		revived_city_root, "MarketStall_Armorer", "CITY ARMORY & SUPPLIES",
		Vector3(-9.8, 0.0, -3.2), PI * 0.5,
		wood_dark, wood_warm, banner_blue, banner_blue, gold_trim, "trader"
	)

	# 2b. EXPANDED CITY HUB HOUSES & COBBLE ALLEYWAYS (More cottages, alleys & clear city districts!)
	_add_road_strip(Vector3(16.0, 0.02, 18.0), Vector3(22.0, 0.04, 4.2), Color(0.42, 0.40, 0.36))
	_add_road_strip(Vector3(-18.0, 0.02, -8.5), Vector3(18.0, 0.04, 4.0), Color(0.42, 0.40, 0.36))
	_add_road_strip(Vector3(18.0, 0.02, -16.5), Vector3(18.0, 0.04, 4.0), Color(0.42, 0.40, 0.36))
	_create_house(revived_city_root, "city_bakery", "BAKERY COTTAGE", Vector3(28.0, 0.0, 18.5), -PI * 0.5, Vector3(8.0, 3.6, 7.2))
	_create_house(revived_city_root, "guard_barracks", "GUARD BARRACKS", Vector3(-27.0, 0.0, -9.5), PI * 0.5, Vector3(8.8, 3.8, 7.6))
	_create_house(revived_city_root, "guild_hall", "ADVENTURER'S HALL", Vector3(28.0, 0.0, -18.0), -PI * 0.5, Vector3(8.5, 3.8, 7.5))

	# 2c. CLEAR CITY EXPEDITION GATES (LEVELS 1-5) along the North Gate Plaza for instant biome travel!
	_build_expedition_gate_plaza(revived_city_root, stone_warm, wood_dark, gold_trim)

	# 3. TALL HILLSIDE STONE WATCHTOWER / BELL TOWER at (-15.5, 0, -16.5) — Video 2 Frames 4 & 18!
	_build_stone_watchtower(
		revived_city_root, Vector3(-15.5, 0.0, -16.5),
		stone_warm, stucco_cream, wood_dark, terracotta, banner_crimson, gold_trim
	)

	# 4. LOW STONE YARD WALLS, FLOWER PLANTERS, HAY BALES & SIGNPOST — Video 1 Frames 6, 11 & 14!
	_build_revived_village_props(revived_city_root, stone_warm, wood_warm, terracotta)

	# 5. INTERACTIVE DAY / NIGHT TOGGLE SHRINE right beside the Village Entrance Archway!
	_build_day_night_shrine(revived_city_root, Vector3(5.8, 0.0, -15.2), stone_warm, gold_trim)

	# Guard container populated when Level 1 Expedition is completed!
	gate_guards_root = Node3D.new()
	gate_guards_root.name = "CityGateGuards"
	revived_city_root.add_child(gate_guards_root)

func _add_vm_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_vm_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_village_entrance_archway(
	parent: Node3D, pos: Vector3,
	wood_dark: Material, wood_warm: Material, stone_mat: Material,
	roof_mat: Material, banner_mat: Material, gold_mat: Material
) -> void:
	var gate := Node3D.new()
	gate.name = "VillageEntranceArchway"
	gate.position = pos
	parent.add_child(gate)

	# Colliders strictly on the two stone/timber side piers (leaving wide 5.6m clear walkway!)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for sx in [-3.4, 3.4]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.15, 4.8, 1.15)
		cs.shape = sh
		cs.position = Vector3(sx, 2.4, 0.0)
		body.add_child(cs)
	gate.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	gate.add_child(vm)

	# Stepped stone footings + sturdy timber gate pillars + knee braces
	for sx in [-3.4, 3.4]:
		_add_vm_box(vm, Vector3(sx, 0.45, 0.0), Vector3(1.22, 0.90, 1.22), stone_mat)
		_add_vm_box(vm, Vector3(sx, 1.00, 0.0), Vector3(1.00, 0.26, 1.00), stone_mat)
		_add_vm_box(vm, Vector3(sx, 2.85, 0.0), Vector3(0.48, 3.80, 0.48), wood_dark)
		# Diagonal knee braces framing the arch opening
		var side_sign := -1.0 if sx < 0.0 else 1.0
		_add_vm_box(vm, Vector3(sx - side_sign * 0.58, 4.05, 0.0), Vector3(0.22, 1.28, 0.24), wood_warm, Vector3(0.0, 0.0, side_sign * 42.0))
		# Outer hanging royal-blue vertical village banners with golden hem & crossbar
		_add_vm_box(vm, Vector3(sx + side_sign * 0.72, 4.10, 0.0), Vector3(1.10, 0.12, 0.12), wood_warm)
		_add_vm_box(vm, Vector3(sx + side_sign * 0.85, 2.95, 0.0), Vector3(0.76, 2.15, 0.05), banner_mat)
		_add_vm_box(vm, Vector3(sx + side_sign * 0.85, 2.00, 0.0), Vector3(0.80, 0.14, 0.06), gold_mat)
		_add_vm_box(vm, Vector3(sx + side_sign * 0.85, 3.15, 0.0), Vector3(0.32, 0.32, 0.07), gold_mat, Vector3(0.0, 0.0, 45.0))

	# Main overhead crossbeams & carved crest medallion
	_add_vm_box(vm, Vector3(0.0, 4.68, 0.0), Vector3(8.2, 0.42, 0.56), wood_dark)
	_add_vm_box(vm, Vector3(0.0, 5.15, 0.0), Vector3(7.4, 0.26, 0.44), wood_warm)
	# Central diamond village emblem sign
	_add_vm_box(vm, Vector3(0.0, 4.90, 0.34), Vector3(1.10, 1.10, 0.14), wood_dark, Vector3(0.0, 0.0, 45.0))
	_add_vm_box(vm, Vector3(0.0, 4.90, 0.42), Vector3(0.72, 0.72, 0.08), gold_mat, Vector3(0.0, 0.0, 45.0))

	# Curved overhanging tiled roof canopy (two pitched slopes + central ridge beam)
	_add_vm_box(vm, Vector3(0.0, 5.62, 0.92), Vector3(8.9, 0.24, 2.15), roof_mat, Vector3(24.0, 0.0, 0.0))
	_add_vm_box(vm, Vector3(0.0, 5.62, -0.92), Vector3(8.9, 0.24, 2.15), roof_mat, Vector3(-24.0, 0.0, 0.0))
	_add_vm_box(vm, Vector3(0.0, 6.08, 0.0), Vector3(9.2, 0.30, 0.36), wood_dark)
	# Decorative roof rafters underneath
	for rx in [-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6]:
		_add_vm_box(vm, Vector3(rx, 5.42, 0.0), Vector3(0.16, 0.18, 3.3), wood_warm)

	# Center hanging warm lantern beneath the arch
	_add_vm_cyl(vm, Vector3(0.0, 4.28, 0.0), 0.04, 0.04, 0.42, wood_dark)
	var bulb := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.22
	bm.height = 0.40
	bulb.mesh = bm
	bulb.position = Vector3(0.0, 3.92, 0.0)
	bulb.material_override = village_lantern_glow_mat
	vm.add_child(bulb)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 3.85, 0.0)
	omni.light_color = Color(1.0, 0.80, 0.45)
	omni.light_energy = 0.0
	omni.omni_range = 18.0
	omni.visible = false
	vm.add_child(omni)
	night_lantern_lights.append(omni)

	Interactable.create_floating_label(vm, "NORTH GATE — EXPEDITION TRAIL", Vector3(0.0, 6.75, 0.0), Color(1.0, 0.94, 0.72), 0.0085)

func _build_covered_market_stall(
	parent: Node3D, stall_name: String, label_txt: String,
	pos: Vector3, yaw: float,
	wood_dark: Material, wood_warm: Material, awning_mat: Material,
	banner_mat: Material, gold_mat: Material, shop_id: String
) -> void:
	var stall := Node3D.new()
	stall.name = stall_name
	stall.position = pos
	stall.rotation.y = yaw
	parent.add_child(stall)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.2, 1.15, 1.6)
	cs.shape = sh
	cs.position = Vector3(0.0, 0.58, 0.0)
	body.add_child(cs)
	stall.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	stall.add_child(vm)

	# Timber corner posts + counter deck + back shelf
	for px in [-1.95, 1.95]:
		for pz in [-0.72, 0.72]:
			var h := 2.95 if pz < 0.0 else 2.55
			_add_vm_box(vm, Vector3(px, h * 0.5, pz), Vector3(0.18, h, 0.18), wood_dark)
	_add_vm_box(vm, Vector3(0.0, 0.54, 0.18), Vector3(4.1, 1.08, 1.05), wood_warm)
	_add_vm_box(vm, Vector3(0.0, 1.10, 0.20), Vector3(4.3, 0.12, 1.24), wood_dark)
	# Sloped striped market awning roof
	_add_vm_box(vm, Vector3(0.0, 2.82, 0.05), Vector3(4.65, 0.18, 2.35), awning_mat, Vector3(14.0, 0.0, 0.0))
	_add_vm_box(vm, Vector3(0.0, 2.52, 1.14), Vector3(4.65, 0.30, 0.08), gold_mat)

	# Tall hanging vertical shop banner on side pole (exact Video 2 Frames 4 & 12 look!)
	_add_vm_box(vm, Vector3(2.45, 2.10, 0.45), Vector3(0.14, 4.20, 0.14), wood_dark)
	_add_vm_box(vm, Vector3(2.85, 3.95, 0.45), Vector3(0.95, 0.10, 0.10), wood_warm)
	_add_vm_box(vm, Vector3(2.90, 2.75, 0.45), Vector3(0.72, 2.25, 0.05), banner_mat)
	_add_vm_box(vm, Vector3(2.90, 2.85, 0.48), Vector3(0.32, 0.32, 0.04), gold_mat, Vector3(0.0, 0.0, 45.0))

	# Barrels, crates & wares on the counter
	_add_vm_cyl(vm, Vector3(-2.55, 0.46, 0.25), 0.34, 0.38, 0.92, wood_warm)
	_add_vm_box(vm, Vector3(-1.15, 1.34, 0.20), Vector3(0.55, 0.38, 0.48), wood_dark)
	_add_vm_cyl(vm, Vector3(0.45, 1.32, 0.22), 0.14, 0.18, 0.34, gold_mat)
	_add_vm_cyl(vm, Vector3(0.95, 1.29, 0.26), 0.11, 0.15, 0.28, banner_mat)

	Interactable.create_floating_label(vm, label_txt, Vector3(0.0, 3.55, 0.0), Color(1.0, 0.92, 0.65), 0.008)

	# Make stall genuinely interactive as a market shop counter!
	var shop_inter := InteractableShop.new()
	shop_inter.name = "ShopCounter_" + stall_name
	shop_inter.interaction_id = "market_" + stall_name.to_lower()
	shop_inter.shop_id = shop_id
	shop_inter.display_name = label_txt.capitalize()
	shop_inter.primitive_color = Color(0.86, 0.64, 0.24)
	shop_inter.mesh_size = Vector3(0.65, 0.35, 0.45)
	shop_inter.position = Vector3(0.0, 1.18, 0.55)
	stall.add_child(shop_inter)

func _build_stone_watchtower(
	parent: Node3D, pos: Vector3,
	stone_mat: Material, stucco_mat: Material, wood_dark: Material,
	terracotta_mat: Material, banner_mat: Material, gold_mat: Material
) -> void:
	var tower := Node3D.new()
	tower.name = "VillageBellTower"
	tower.position = pos
	parent.add_child(tower)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.8, 12.0, 4.8)
	cs.shape = sh
	cs.position = Vector3(0.0, 6.0, 0.0)
	body.add_child(cs)
	tower.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	tower.add_child(vm)

	# Broad stone plinth + tapered cream-stucco tower shaft + timber stringcourses
	_add_vm_box(vm, Vector3(0.0, 1.4, 0.0), Vector3(5.2, 2.8, 5.2), stone_mat)
	_add_vm_box(vm, Vector3(0.0, 6.2, 0.0), Vector3(4.2, 7.0, 4.2), stucco_mat)
	for band_y in [2.9, 6.2, 9.6]:
		_add_vm_box(vm, Vector3(0.0, band_y, 0.0), Vector3(4.55, 0.28, 4.55), wood_dark)
	# Corner stone quoins / timber buttresses
	for cx in [-2.05, 2.05]:
		for cz in [-2.05, 2.05]:
			_add_vm_box(vm, Vector3(cx, 6.2, cz), Vector3(0.32, 7.0, 0.32), stone_mat)

	# Open Belfry Chamber (4 corner piers + hanging golden bronze bell!)
	for cx in [-1.75, 1.75]:
		for cz in [-1.75, 1.75]:
			_add_vm_box(vm, Vector3(cx, 11.1, cz), Vector3(0.58, 2.8, 0.58), stone_mat)
	_add_vm_box(vm, Vector3(0.0, 12.6, 0.0), Vector3(4.8, 0.35, 4.8), wood_dark)
	_add_vm_cyl(vm, Vector3(0.0, 11.2, 0.0), 0.32, 0.66, 0.95, gold_mat)

	# Terracotta Pyramid Spire Roof + Golden Finial
	_add_vm_cyl(vm, Vector3(0.0, 14.35, 0.0), 0.08, 3.65, 3.3, terracotta_mat, Vector3(0.0, 45.0, 0.0), 4)
	_add_vm_cyl(vm, Vector3(0.0, 16.3, 0.0), 0.05, 0.08, 0.9, gold_mat)

	# Hanging crimson heraldic watchtower banner facing the Village Square (+X/+Z)
	_add_vm_box(vm, Vector3(2.22, 8.2, 0.0), Vector3(0.12, 0.14, 1.35), wood_dark)
	_add_vm_box(vm, Vector3(2.24, 6.6, 0.0), Vector3(0.06, 3.1, 1.05), banner_mat)
	_add_vm_box(vm, Vector3(2.28, 6.9, 0.0), Vector3(0.04, 0.45, 0.45), gold_mat, Vector3(45.0, 0.0, 0.0))

	# Belfry warm beacon lantern
	var bell_light := OmniLight3D.new()
	bell_light.position = Vector3(0.0, 11.4, 0.0)
	bell_light.light_color = Color(1.0, 0.82, 0.44)
	bell_light.light_energy = 0.0
	bell_light.omni_range = 24.0
	bell_light.visible = false
	vm.add_child(bell_light)
	night_lantern_lights.append(bell_light)

	Interactable.create_floating_label(vm, "VILLAGE WATCHTOWER", Vector3(0.0, 17.2, 0.0), Color(1.0, 0.94, 0.74), 0.010)

func _build_revived_village_props(parent: Node3D, stone_mat: Material, wood_mat: Material, pot_mat: Material) -> void:
	var props := Node3D.new()
	props.name = "RevivedVillageProps"
	parent.add_child(props)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	props.add_child(vm)

	var hay_mat := StandardMaterial3D.new()
	hay_mat.albedo_color = Color(0.84, 0.68, 0.26)
	hay_mat.roughness = 0.94

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.22, 0.56, 0.20)
	leaf_mat.roughness = 0.82

	var bloom_colors := [Color(0.98, 0.84, 0.20), Color(0.94, 0.34, 0.42), Color(0.96, 0.92, 0.98)]

	# Low mossy stone yard walls flanking the North Village Entrance Archway (Video 1 Frame 6!)
	for wx in [-7.8, 7.8]:
		_add_vm_box(vm, Vector3(wx, 0.52, -17.5), Vector3(7.4, 1.04, 0.68), stone_mat)
		_add_vm_box(vm, Vector3(wx, 1.08, -17.5), Vector3(7.6, 0.14, 0.82), stone_mat)
		_add_collider_only(Vector3(wx, 0.52, -17.5), Vector3(7.4, 1.04, 0.68))

	# Wooden flower boxes & potted blooms lining the Village Square & Entrance Road
	var planter_positions := [
		Vector3(-4.2, 0.0, -14.8), Vector3(4.2, 0.0, -14.8),
		Vector3(-4.2, 0.0, -6.5),  Vector3(4.2, 0.0, -6.5),
		Vector3(-6.8, 0.0, 15.8),  Vector3(6.8, 0.0, 15.8),
	]
	for pi in planter_positions.size():
		var pp: Vector3 = planter_positions[pi]
		_add_vm_box(vm, pp + Vector3(0.0, 0.28, 0.0), Vector3(1.15, 0.56, 0.56), wood_mat)
		_add_vm_box(vm, pp + Vector3(0.0, 0.60, 0.0), Vector3(1.02, 0.22, 0.44), leaf_mat)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = bloom_colors[pi % bloom_colors.size()]
		bmat.roughness = 0.72
		for bx in [-0.32, 0.0, 0.32]:
			var fl := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.14
			sm.height = 0.24
			fl.mesh = sm
			fl.position = pp + Vector3(bx, 0.74, 0.0)
			fl.material_override = bmat
			vm.add_child(fl)

	# Stacked golden hay bales near farm road & village edge (Video 1 Frame 14!)
	for hb in [
		Vector3(11.6, 0.45, -14.6), Vector3(12.8, 0.45, -14.8), Vector3(12.2, 1.25, -14.7),
		Vector3(-10.8, 0.45, -11.2), Vector3(-11.9, 0.45, -11.5),
	]:
		_add_vm_box(vm, hb, Vector3(1.15, 0.85, 0.90), hay_mat, Vector3(0.0, 12.0, 0.0))

	# Crisp Directional Signpost at North Gate Approach
	_add_inspectable(
		props,
		"north_gate_signpost",
		"Expedition Signpost",
		"Read",
		Vector3(-4.6, 0.0, -12.6),
		Vector3(0.32, 2.3, 0.32),
		Color(0.46, 0.31, 0.17),
		"EXPEDITION TRAIL SIGNPOST",
		"NORTH: Stone River Bridge -> Stranded Supply Wagon -> Alpha Pack Beast Den\nSOUTH: Revived City Hub, Market Stalls & City Captain\nTIP: Press [T] or use the Sun/Moon Shrine to toggle Day & Night (2x Loot at Night!).",
		"read_expedition_sign",
		true
	)

func _build_day_night_shrine(parent: Node3D, pos: Vector3, stone_mat: Material, gold_mat: Material) -> void:
	var shrine := Interactable.new()
	shrine.name = "DayNightToggleShrine"
	shrine.interaction_id = "day_night_shrine"
	shrine.display_name = "Sun & Moon Shrine (Day/Night 2x Loot)"
	shrine.action_verb = "Toggle Day/Night"
	shrine.interact_range = 4.2
	shrine.position = pos
	parent.add_child(shrine)

	# Attach custom script behavior cleanly via meta flag handled by HollowPlayer/HollowGame
	shrine.set_meta("toggle_day_night", true)
	day_night_shrine = shrine

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	shrine.add_child(vm)

	_add_vm_cyl(vm, Vector3(0.0, 0.25, 0.0), 1.05, 1.25, 0.50, stone_mat, Vector3.ZERO, 8)
	_add_vm_cyl(vm, Vector3(0.0, 1.15, 0.0), 0.48, 0.62, 1.35, stone_mat, Vector3.ZERO, 8)
	_add_vm_cyl(vm, Vector3(0.0, 1.88, 0.0), 0.66, 0.54, 0.22, gold_mat, Vector3.ZERO, 8)

	var orb := MeshInstance3D.new()
	orb.name = "CelestialOrb"
	var om := SphereMesh.new()
	om.radius = 0.34
	om.height = 0.68
	orb.mesh = om
	orb.position = Vector3(0.0, 2.52, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(1.0, 0.88, 0.42)
	omat.emission_enabled = true
	omat.emission = Color(1.0, 0.78, 0.24)
	omat.emission_energy_multiplier = 2.4
	orb.material_override = omat
	vm.add_child(orb)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.52
	ring.mesh = tm
	ring.position = Vector3(0.0, 2.52, 0.0)
	ring.rotation_degrees = Vector3(25.0, 0.0, 20.0)
	ring.material_override = gold_mat
	vm.add_child(ring)

	Interactable.create_floating_label(vm, "SUN / MOON SHRINE [E]\nToggle Day & Night (2x Loot)", Vector3(0.0, 3.45, 0.0), Color(1.0, 0.94, 0.58), 0.0075)

func _build_expedition_gate_plaza(parent: Node3D, stone_mat: Material, wood_mat: Material, gold_mat: Material) -> void:
	var plaza := Node3D.new()
	plaza.name = "ExpeditionGatePlaza"
	parent.add_child(plaza)

	var gate_specs := [
		{"lvl": 1, "name": "Level 1: Shadow Fern Trail",   "pos": Vector3(-8.4, 0.0, -14.2), "col": Color(0.24, 0.88, 0.52)},
		{"lvl": 2, "name": "Level 2: Flooded River Fields", "pos": Vector3(-5.2, 0.0, -14.2), "col": Color(0.24, 0.72, 0.96)},
		{"lvl": 3, "name": "Level 3: Moonlit Timberline",   "pos": Vector3(8.6, 0.0, -14.2),  "col": Color(0.62, 0.76, 1.0)},
		{"lvl": 4, "name": "Level 4: Sunken Blood Marsh",   "pos": Vector3(11.8, 0.0, -14.2), "col": Color(0.92, 0.24, 0.42)},
		{"lvl": 5, "name": "Level 5: Rocky Boss Basin",     "pos": Vector3(15.0, 0.0, -14.2), "col": Color(1.0, 0.62, 0.18)},
	]
	for gs in gate_specs:
		var lvl := int(gs["lvl"])
		var gcol: Color = gs["col"]
		var gate := Interactable.new()
		gate.name = "ExpeditionGate_L%d" % lvl
		gate.interaction_id = "travel_level_%d" % lvl
		gate.display_name = String(gs["name"])
		gate.action_verb = "Deploy to"
		gate.interact_range = 3.8
		gate.position = gs["pos"]
		gate.set_meta("expedition_action", "travel_level_%d" % lvl)
		plaza.add_child(gate)

		var vm := Node3D.new()
		vm.name = "VisualMesh"
		gate.add_child(vm)

		_add_vm_box(vm, Vector3(0.0, 0.22, 0.0), Vector3(1.5, 0.44, 1.1), stone_mat)
		_add_vm_box(vm, Vector3(-0.56, 1.45, 0.0), Vector3(0.22, 2.3, 0.24), wood_mat)
		_add_vm_box(vm, Vector3(0.56, 1.45, 0.0), Vector3(0.22, 2.3, 0.24), wood_mat)
		_add_vm_box(vm, Vector3(0.0, 2.62, 0.0), Vector3(1.65, 0.24, 0.34), gold_mat)

		var portal := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.86, 1.95, 0.08)
		portal.mesh = pm
		portal.position = Vector3(0.0, 1.45, 0.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(gcol.r, gcol.g, gcol.b, 0.68)
		pmat.emission_enabled = true
		pmat.emission = gcol
		pmat.emission_energy_multiplier = 2.6
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		portal.material_override = pmat
		vm.add_child(portal)

		Interactable.create_floating_label(vm, "GATE L%d [E]\n%s" % [lvl, String(gs["name"]).replace("Level %d: " % lvl, "")], Vector3(0.0, 3.25, 0.0), gcol, 0.0068, 22.0)

## Applies the vibrant, sunlit Revived City Hub visual palette from Reference Videos 1 & 2
## while keeping active monster expeditions, Day/Night toggling & all 7 3D houses intact!
func apply_revived_city_vibe() -> void:
	if revived_vibe_applied:
		return
	revived_vibe_applied = true
	swap_forest_to_lush()
	if grass_shader_mat != null:
		grass_shader_mat.set_shader_parameter("base_color", Color(0.11, 0.36, 0.12))
		grass_shader_mat.set_shader_parameter("tip_color", Color(0.46, 0.74, 0.24))
		grass_shader_mat.set_shader_parameter("gust_highlight", Color(0.76, 0.89, 0.42))
	if river_shader_mat != null:
		river_shader_mat.set_shader_parameter("shallow_color", Color(0.14, 0.42, 0.46, 0.62))
		river_shader_mat.set_shader_parameter("deep_color", Color(0.04, 0.18, 0.26, 0.88))
		river_shader_mat.set_shader_parameter("foam_color", Color(0.94, 0.98, 1.0, 0.90))
	if upper_stream_mat != null:
		upper_stream_mat.set_shader_parameter("shallow_color", Color(0.18, 0.48, 0.52, 0.64))
		upper_stream_mat.set_shader_parameter("deep_color", Color(0.06, 0.22, 0.30, 0.88))
	if plunge_pool_mat != null:
		plunge_pool_mat.set_shader_parameter("shallow_color", Color(0.24, 0.58, 0.62, 0.72))
		plunge_pool_mat.set_shader_parameter("deep_color", Color(0.06, 0.24, 0.34, 0.90))
	if waterfall_shader_mat != null:
		waterfall_shader_mat.set_shader_parameter("water_tint", Color(0.76, 0.92, 0.98, 0.92))
	if bridge_model_root != null and is_instance_valid(bridge_model_root):
		HollowVisuals.tint_model(bridge_model_root, Color(1.0, 0.98, 0.94))
	if windmill_model_root != null and is_instance_valid(windmill_model_root):
		HollowVisuals.tint_model(windmill_model_root, Color(1.0, 0.98, 0.94))
	if mountain_model_root != null and is_instance_valid(mountain_model_root):
		HollowVisuals.tint_model(mountain_model_root, Color(0.96, 1.0, 0.96))
	if tower_model_root != null and is_instance_valid(tower_model_root):
		HollowVisuals.tint_model(tower_model_root, Color(1.0, 0.98, 0.95))

## Spawns 2 armored 3D City Gate Guards flanking the Wooden Village Entrance Archway upon Level 1 Clear!
func spawn_city_gate_guards() -> int:
	if gate_guards_root == null or gate_guards_root.get_child_count() > 0:
		return gate_guards_root.get_child_count() if gate_guards_root != null else 0
	var guard_specs := [
		{"name": "CityGateGuard_West", "pos": Vector3(-4.5, 0.0, -16.2), "yaw": 12.0},
		{"name": "CityGateGuard_East", "pos": Vector3(4.5, 0.0, -16.2),  "yaw": -12.0},
	]
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.76, 0.26)
	gold_mat.metallic = 0.70
	gold_mat.roughness = 0.28
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.74, 0.78, 0.84)
	steel_mat.metallic = 0.80
	steel_mat.roughness = 0.25
	for gs in guard_specs:
		var g := Node3D.new()
		g.name = String(gs["name"])
		g.position = gs["pos"]
		g.rotation_degrees.y = float(gs["yaw"])
		gate_guards_root.add_child(g)
		var vm := Node3D.new()
		vm.name = "VisualMesh"
		g.add_child(vm)
		var mounted := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/characters/smuggler_guard.glb", 1.84, 1, 180.0, Vector3.ZERO)
		if mounted != null:
			HollowVisuals.tint_model(mounted, Color(0.86, 0.92, 1.0))
			HollowVisuals.setup_looping_anim(mounted)
		else:
			_add_vm_cyl(vm, Vector3(0.0, 0.92, 0.0), 0.34, 0.38, 1.84, steel_mat)
		# Ceremonial spear held beside the guard
		_add_vm_cyl(vm, Vector3(0.45, 1.25, 0.10), 0.04, 0.04, 2.50, gold_mat)
		_add_vm_cyl(vm, Vector3(0.45, 2.62, 0.10), 0.01, 0.10, 0.32, steel_mat)
		Interactable.create_floating_label(vm, "CITY GATE GUARD", Vector3(0.0, 2.32, 0.0), Color(0.74, 0.94, 1.0), 0.007)
	return gate_guards_root.get_child_count()

func _add_terrain_box(pos: Vector3, sz: Vector3, mat: Material, with_collision: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	_world_visuals.add_child(mi)
	if with_collision:
		_add_collider_only(pos, sz)

func _add_road_strip(pos: Vector3, sz: Vector3, col: Color, yaw: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = yaw
	var mat := track_mat.duplicate() as StandardMaterial3D
	mat.albedo_color = col.lerp(Color(0.86, 0.78, 0.62), 0.38)
	mi.material_override = mat
	_world_visuals.add_child(mi)

func _add_static_prop(parent: Node3D, local_pos: Vector3, sz: Vector3, col: Color) -> void:
	var holder := Node3D.new()
	holder.name = "Prop"
	holder.position = local_pos
	parent.add_child(holder)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	cs.shape = shape
	body.add_child(cs)
	holder.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	holder.add_child(vm)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.88
	mi.material_override = mat
	vm.add_child(mi)

func _add_collider_only(pos: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	cs.shape = shape
	cs.position = pos
	_static_world.add_child(cs)
