class_name RCWorld
extends Node3D
## Connected Phase 1 Greybox Map for Revived City Action-RPG (GDD v2.0):
## - Streamable Zone Chunks enforcing performance_profile.json (LOW: 500x500m, foliage cap, enemy cap)
## - Revived City Hub (Z: +6..+60): sunlit dirt paths, 6 houses, central campfire, CITY CAPTAIN,
##   BLACKSMITH, Day/Night Toggle Shrine at the City Gate, and post-victory CITY GUARDS!
## - Level 1 Expedition Zone (Z: -120..+4): Forest Trail, Supply Wagon Ambush site, Shallow Walkable
##   River Crossing (Z: -54..-38) with Wooden Docks & Ruins, and Alpha Pack Beast Boss Clearing (Z: -96)!
## Every prop isolates visuals in a swappable child `VisualMesh` node.

const CITY_GATE_Z := 4.0
const RIVER_Z_SOUTH := -38.0
const RIVER_Z_NORTH := -54.0
const RIVER_WATER_Y := -0.18
const RIVER_BED_Y := -0.44
const BOSS_ARENA_POS := Vector3(0.0, 0.0, -96.0)
const WAGON_START_POS := Vector3(-16.0, 0.0, -24.0)

var city_chunk: Node3D
var level1_chunk: Node3D
var level2_preview_chunk: Node3D
var static_world: StaticBody3D

var captain_npc: RCInteractable
var blacksmith_npc: RCInteractable
var day_night_shrine: RCInteractable
var supply_wagon: RCInteractable
var shrine_orb_mat: StandardMaterial3D
var campfire_light: OmniLight3D
var city_guards_holder: Node3D

var wagon_escorting: bool = false
var wagon_escort_progress: float = 0.0

var _water_mat: StandardMaterial3D
var _chunk_stream_enabled: bool = true

func build_all() -> void:
	_chunk_stream_enabled = bool(RCState.perf_profile.get("use_zone_chunk_streaming", true))

	static_world = StaticBody3D.new()
	static_world.name = "TerrainCollision"
	static_world.collision_layer = 1
	static_world.collision_mask = 0
	add_child(static_world)

	city_chunk = Node3D.new()
	city_chunk.name = "ZoneChunk_CityHub"
	add_child(city_chunk)

	level1_chunk = Node3D.new()
	level1_chunk.name = "ZoneChunk_Level1_ForestRiver"
	add_child(level1_chunk)

	level2_preview_chunk = Node3D.new()
	level2_preview_chunk.name = "ZoneChunk_Level2_PreviewGate"
	add_child(level2_preview_chunk)

	_build_base_terrain_and_river()
	_build_city_hub()
	_build_level1_forest_river_arena()
	_build_level2_preview_gate()
	_build_world_boundaries()

func _add_solid_box(parent_vis: Node3D, pos: Vector3, sz: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, with_col: bool = true, node_name: String = "Box") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	mi.material_override = mat
	parent_vis.add_child(mi)
	if with_col:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		cs.position = pos
		cs.rotation = rot
		static_world.add_child(cs)
	return mi

func _build_base_terrain_and_river() -> void:
	var city_grass := Color(0.36, 0.66, 0.28)
	var wild_grass := Color(0.24, 0.46, 0.22)
	var dirt_col := Color(0.74, 0.60, 0.42)
	var river_bed_col := Color(0.28, 0.34, 0.30)

	# 1. City Hub Ground (Z: +4 .. +64)
	_add_solid_box(city_chunk, Vector3(0.0, -0.5, 34.0), Vector3(130.0, 1.0, 60.0), city_grass, Vector3.ZERO, true, "CityGround")
	# City Central Dirt Plaza & North Road to Gate
	_add_solid_box(city_chunk, Vector3(0.0, 0.02, 26.0), Vector3(26.0, 0.04, 24.0), dirt_col, Vector3.ZERO, false, "CityPlaza")
	_add_solid_box(city_chunk, Vector3(0.0, 0.02, 10.0), Vector3(8.0, 0.04, 24.0), dirt_col, Vector3.ZERO, false, "CityGateRoad")

	# 2. Level 1 South Forest Ground (between City Gate Z=+4 and River South Bank Z=-38)
	_add_solid_box(level1_chunk, Vector3(0.0, -0.5, -17.0), Vector3(130.0, 1.0, 42.0), wild_grass, Vector3.ZERO, true, "L1SouthGround")
	# Dirt Trail from City Gate to River Crossing + Branch to Wagon Ambush
	_add_solid_box(level1_chunk, Vector3(0.0, 0.02, -17.0), Vector3(6.5, 0.04, 42.0), dirt_col, Vector3.ZERO, false, "ForestMainTrail")
	_add_solid_box(level1_chunk, Vector3(-9.5, 0.02, -24.0), Vector3(18.0, 0.04, 5.2), dirt_col, Vector3.ZERO, false, "WagonSideTrail")

	# 3. Shallow Walkable Riverbed (Z: -54 .. -38, recessed gently to Y = -0.44 for true river combat!)
	_add_solid_box(level1_chunk, Vector3(0.0, RIVER_BED_Y - 0.5, -46.0), Vector3(130.0, 1.0, 18.0), river_bed_col, Vector3.ZERO, true, "RiverBedFloor")
	# Gentle walkable ramps entering/exiting river on South & North banks (zero ledges or soft-locks!)
	_add_solid_box(level1_chunk, Vector3(0.0, -0.22, -38.8), Vector3(130.0, 0.25, 2.8), river_bed_col, Vector3(deg_to_rad(-10.0), 0.0, 0.0), true, "RiverSouthSlope")
	_add_solid_box(level1_chunk, Vector3(0.0, -0.22, -53.2), Vector3(130.0, 0.25, 2.8), river_bed_col, Vector3(deg_to_rad(10.0), 0.0, 0.0), true, "RiverNorthSlope")

	# Translucent Cyan (#06B6D4) Shallow River Plane (GDD Section 6 Visual Key!)
	var river_node := Node3D.new()
	river_node.name = "ShallowRiverWater"
	level1_chunk.add_child(river_node)
	var rvm := Node3D.new()
	rvm.name = "VisualMesh"
	river_node.add_child(rvm)
	var water_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(130.0, 16.4)
	pm.subdivide_width = 16
	pm.subdivide_depth = 6
	water_mi.mesh = pm
	water_mi.position = Vector3(0.0, RIVER_WATER_Y, -46.0)
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.024, 0.714, 0.831, 0.56) # Cyan #06B6D4
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.14
	_water_mat.metallic = 0.15
	_water_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	water_mi.material_override = _water_mat
	rvm.add_child(water_mi)
	RCInteractable.create_label(rvm, "SHALLOW RIVER CROSSING (COMBAT ENABLED)", Vector3(0.0, 2.4, -46.0), Color(0.45, 0.94, 1.0), 0.011)

	# 4. Level 1 North Ground & Alpha Boss Clearing (Z: -124 .. -54)
	_add_solid_box(level1_chunk, Vector3(0.0, -0.5, -89.0), Vector3(130.0, 1.0, 70.0), wild_grass, Vector3.ZERO, true, "L1NorthGround")
	_add_solid_box(level1_chunk, Vector3(0.0, 0.02, -74.0), Vector3(6.5, 0.04, 40.0), dirt_col, Vector3.ZERO, false, "NorthTrail")
	# Boss Arena Dirt Ring
	var boss_pad := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 18.0
	bc.bottom_radius = 18.0
	bc.height = 0.05
	boss_pad.mesh = bc
	boss_pad.position = Vector3(0.0, 0.025, -96.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.54, 0.44, 0.34)
	boss_pad.material_override = bmat
	level1_chunk.add_child(boss_pad)

func _build_city_hub() -> void:
	# 6 Placeholder Half-Timbered Houses (decoupled inside VisualMesh children!)
	var house_specs := [
		{"pos": Vector3(-22.0, 0.0, 20.0), "sz": Vector3(9.0, 4.6, 8.0), "lbl": "BAKERY HOUSE"},
		{"pos": Vector3(22.0, 0.0, 20.0),  "sz": Vector3(9.0, 4.6, 8.0), "lbl": "TAVERN"},
		{"pos": Vector3(-24.0, 0.0, 36.0), "sz": Vector3(10.0, 5.0, 8.5),"lbl": "BLACKSMITH FORGE"},
		{"pos": Vector3(24.0, 0.0, 36.0),  "sz": Vector3(9.5, 4.8, 8.0), "lbl": "GUARD BARRACKS"},
		{"pos": Vector3(-14.0, 0.0, 48.0), "sz": Vector3(9.0, 4.4, 7.5), "lbl": "CITIZEN HOME"},
		{"pos": Vector3(14.0, 0.0, 48.0),  "sz": Vector3(9.0, 4.4, 7.5), "lbl": "GRANARY"},
	]
	for hs in house_specs:
		var h := Node3D.new()
		h.name = "CityHouse_" + String(hs["lbl"]).replace(" ", "_")
		h.position = hs["pos"]
		city_chunk.add_child(h)
		var vm := Node3D.new()
		vm.name = "VisualMesh"
		h.add_child(vm)
		var sz: Vector3 = hs["sz"]
		# Collider on parent
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		cs.position = hs["pos"] + Vector3(0.0, sz.y * 0.5, 0.0)
		static_world.add_child(cs)
		# Visual body + roof inside VisualMesh
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		body.mesh = bm
		body.position = Vector3(0.0, sz.y * 0.5, 0.0)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.92, 0.87, 0.76)
		body.material_override = wmat
		vm.add_child(body)

		var roof := MeshInstance3D.new()
		var rm := PrismMesh.new()
		rm.size = Vector3(sz.x + 1.0, 2.4, sz.z + 1.0)
		roof.mesh = rm
		roof.position = Vector3(0.0, sz.y + 1.2, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.68, 0.28, 0.18)
		roof.material_override = rmat
		vm.add_child(roof)
		RCInteractable.create_label(vm, String(hs["lbl"]), Vector3(0.0, sz.y + 3.0, 0.0), Color(0.96, 0.94, 0.84), 0.009)

	# City Perimeter Walls & Open North Expedition Gate (Z = +4, gap X = -6..+6)
	var wall_col := Color(0.60, 0.58, 0.54)
	_add_solid_box(city_chunk, Vector3(-35.0, 2.5, CITY_GATE_Z), Vector3(58.0, 5.0, 2.2), wall_col, Vector3.ZERO, true, "CityWallWest")
	_add_solid_box(city_chunk, Vector3(35.0, 2.5, CITY_GATE_Z), Vector3(58.0, 5.0, 2.2), wall_col, Vector3.ZERO, true, "CityWallEast")
	# Gate Arch Pillars & Overhead Beam (plenty of headroom Y = 6.2m!)
	_add_solid_box(city_chunk, Vector3(-6.2, 3.4, CITY_GATE_Z), Vector3(2.2, 6.8, 3.0), Color(0.52, 0.50, 0.46), Vector3.ZERO, true, "GatePillarL")
	_add_solid_box(city_chunk, Vector3(6.2, 3.4, CITY_GATE_Z), Vector3(2.2, 6.8, 3.0), Color(0.52, 0.50, 0.46), Vector3.ZERO, true, "GatePillarR")
	_add_solid_box(city_chunk, Vector3(0.0, 6.5, CITY_GATE_Z), Vector3(14.8, 1.4, 2.8), Color(0.52, 0.50, 0.46), Vector3.ZERO, false, "GateArch")
	RCInteractable.create_label(city_chunk, "NORTH CITY GATE  ->  LEVEL 1 EXPEDITION", Vector3(0.0, 8.2, CITY_GATE_Z), Color(1.0, 0.92, 0.45), 0.014)

	# Central Campfire at (0, 0, 26)
	var camp := Node3D.new()
	camp.name = "CentralCampfire"
	camp.position = Vector3(0.0, 0.0, 26.0)
	city_chunk.add_child(camp)
	var cvm := Node3D.new()
	cvm.name = "VisualMesh"
	camp.add_child(cvm)
	var stones := MeshInstance3D.new()
	var sm := TorusMesh.new()
	sm.inner_radius = 0.75; sm.outer_radius = 1.15
	stones.mesh = sm
	stones.scale = Vector3(1.0, 0.35, 1.0)
	stones.position = Vector3(0.0, 0.16, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.45, 0.44, 0.42)
	stones.material_override = smat
	cvm.add_child(stones)

	var flame := MeshInstance3D.new()
	var fm := PrismMesh.new()
	fm.size = Vector3(0.85, 1.35, 0.85)
	flame.mesh = fm
	flame.position = Vector3(0.0, 0.72, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.56, 0.12)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.48, 0.10)
	fmat.emission_energy_multiplier = 2.4
	flame.material_override = fmat
	cvm.add_child(flame)

	campfire_light = OmniLight3D.new()
	campfire_light.position = Vector3(0.0, 1.5, 0.0)
	campfire_light.light_color = Color(1.0, 0.68, 0.30)
	campfire_light.light_energy = 1.8
	campfire_light.omni_range = 16.0
	camp.add_child(campfire_light)

	# CITY CAPTAIN NPC (Quest Giver — Green #16A34A Capsule inside VisualMesh!)
	captain_npc = RCInteractable.new()
	captain_npc.name = "CityCaptainNPC"
	captain_npc.interact_id = "city_captain"
	captain_npc.prompt_text = "[E] Talk to CITY CAPTAIN (Level 1 Quest)"
	captain_npc.interact_range = 4.6
	captain_npc.position = Vector3(-4.2, 0.0, 16.5)
	city_chunk.add_child(captain_npc)
	captain_npc.setup_placeholder("capsule", Vector3(0.95, 2.0, 0.95), Color(0.086, 0.639, 0.290), "CAPTAIN (QUEST GIVER)", 2.55, Color(0.55, 1.0, 0.62))

	# BLACKSMITH NPC (Upgrade Sword & Stock Potions — Green #16A34A Capsule!)
	blacksmith_npc = RCInteractable.new()
	blacksmith_npc.name = "BlacksmithNPC"
	blacksmith_npc.interact_id = "blacksmith"
	blacksmith_npc.prompt_text = "[E] Blacksmith (Upgrade Sword / Buy Potion)"
	blacksmith_npc.interact_range = 4.6
	blacksmith_npc.position = Vector3(-14.5, 0.0, 32.0)
	city_chunk.add_child(blacksmith_npc)
	blacksmith_npc.setup_placeholder("capsule", Vector3(1.0, 2.0, 1.0), Color(0.086, 0.639, 0.290), "BLACKSMITH (UPGRADES)", 2.55, Color(0.75, 0.96, 0.65))

	# DAY / NIGHT TOGGLE SHRINE right beside the North City Gate!
	day_night_shrine = RCInteractable.new()
	day_night_shrine.name = "DayNightShrine"
	day_night_shrine.interact_id = "day_night_shrine"
	day_night_shrine.prompt_text = "[E] Toggle DAY / NIGHT Mode (Night = 2x Loot!)"
	day_night_shrine.interact_range = 4.8
	day_night_shrine.position = Vector3(7.6, 0.0, 8.8)
	city_chunk.add_child(day_night_shrine)
	day_night_shrine.setup_placeholder("cylinder", Vector3(1.1, 2.2, 1.1), Color(0.42, 0.44, 0.52), "DAY / NIGHT SHRINE\n[E] Switch Mode (or [T])", 3.55, Color(1.0, 0.92, 0.52))
	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.52; om.height = 1.04
	orb.mesh = om
	orb.position = Vector3(0.0, 2.65, 0.0)
	shrine_orb_mat = StandardMaterial3D.new()
	shrine_orb_mat.albedo_color = Color(1.0, 0.88, 0.32)
	shrine_orb_mat.emission_enabled = true
	shrine_orb_mat.emission = Color(1.0, 0.82, 0.25)
	shrine_orb_mat.emission_energy_multiplier = 2.0
	orb.material_override = shrine_orb_mat
	day_night_shrine.visual_mesh.add_child(orb)

	# Holder for Living City Hub Upgrades (spawns 2 new CITY GUARD placeholders upon Level 1 clear!)
	city_guards_holder = Node3D.new()
	city_guards_holder.name = "CityUpgradesHolder"
	city_chunk.add_child(city_guards_holder)

func spawn_level1_city_guards() -> void:
	if city_guards_holder == null or city_guards_holder.get_child_count() > 0:
		return
	for g_spec in [
		{"name": "CityGuard_West", "pos": Vector3(-8.2, 0.0, 6.4)},
		{"name": "CityGuard_East", "pos": Vector3(8.2, 0.0, 6.4)},
	]:
		var guard := RCInteractable.new()
		guard.name = String(g_spec["name"])
		guard.interact_id = "city_guard"
		guard.prompt_text = "[E] Salute City Guard"
		guard.position = g_spec["pos"]
		city_guards_holder.add_child(guard)
		guard.setup_placeholder("capsule", Vector3(0.95, 2.0, 0.95), Color(0.086, 0.639, 0.290), "CITY GUARD (UNLOCKED)", 2.55, Color(0.45, 1.0, 0.65))

func _build_level1_forest_river_arena() -> void:
	# 1. Stylized Placeholder Forest Trees (respecting performance_profile.json foliage cap!)
	var max_trees := mini(76, RCState.get_max_foliage() / 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var placed := 0
	for _i in 240:
		if placed >= max_trees:
			break
		var tx := rng.randf_range(-56.0, 56.0)
		var tz := rng.randf_range(-114.0, -1.0)
		# Keep main road, wagon ambush clearing, river channel, and boss arena open!
		if absf(tx) < 7.5 and tz > -78.0:
			continue
		if tz < -35.5 and tz > -56.5:
			continue
		if Vector2(tx - WAGON_START_POS.x, tz - WAGON_START_POS.z).length() < 9.5:
			continue
		if Vector2(tx - BOSS_ARENA_POS.x, tz - BOSS_ARENA_POS.z).length() < 21.5:
			continue
		_spawn_placeholder_tree(level1_chunk, Vector3(tx, 0.0, tz), rng.randf_range(0.85, 1.45), placed)
		placed += 1

	# 2. Wooden Docks & Ruined Stone Walls at the Shallow River Crossing (GDD Pillar 4!)
	var dock_col := Color(0.54, 0.36, 0.20)
	_add_solid_box(level1_chunk, Vector3(-12.0, -0.04, -39.5), Vector3(4.2, 0.26, 7.5), dock_col, Vector3.ZERO, true, "RiverSouthDock")
	_add_solid_box(level1_chunk, Vector3(13.0, -0.04, -52.5), Vector3(4.2, 0.26, 7.5), dock_col, Vector3.ZERO, true, "RiverNorthDock")
	# Ruined Stone Walls framing the crossing & boss clearing
	var ruin_col := Color(0.46, 0.48, 0.50)
	for rw in [
		{"p": Vector3(-16.0, 1.4, -56.0), "s": Vector3(8.5, 2.8, 1.4)},
		{"p": Vector3(16.0, 1.2, -35.5),  "s": Vector3(7.5, 2.4, 1.4)},
		{"p": Vector3(-19.5, 1.8, -96.0), "s": Vector3(2.0, 3.6, 12.0)},
		{"p": Vector3(19.5, 1.8, -96.0),  "s": Vector3(2.0, 3.6, 12.0)},
		{"p": Vector3(0.0, 2.2, -115.0),  "s": Vector3(18.0, 4.4, 2.2)},
	]:
		var rn := Node3D.new()
		rn.position = rw["p"]
		level1_chunk.add_child(rn)
		var vm := Node3D.new()
		vm.name = "VisualMesh"
		rn.add_child(vm)
		_add_solid_box(vm, Vector3.ZERO, rw["s"], ruin_col, Vector3.ZERO, false, "RuinWallMesh")
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = rw["s"]
		cs.shape = sh
		cs.position = rw["p"]
		static_world.add_child(cs)

	# 3. Stranded Supply Wagon (Box + 4 Cylinder Wheels, Tan/Yellow inside VisualMesh — GDD Section 6!)
	supply_wagon = RCInteractable.new()
	supply_wagon.name = "StrandedSupplyWagon"
	supply_wagon.interact_id = "supply_wagon"
	supply_wagon.prompt_text = "[E] Defeat the 2 Ambush Beasts first!"
	supply_wagon.interact_range = 5.2
	supply_wagon.position = WAGON_START_POS
	level1_chunk.add_child(supply_wagon)

	var wvm := Node3D.new()
	wvm.name = "VisualMesh"
	supply_wagon.add_child(wvm)
	supply_wagon.visual_mesh = wvm

	var bed := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(2.6, 1.15, 4.2)
	bed.mesh = bbm
	bed.position = Vector3(0.0, 1.05, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.84, 0.68, 0.34) # Tan / Yellow
	bed.material_override = bmat
	wvm.add_child(bed)

	var canopy := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(2.4, 1.05, 3.6)
	canopy.mesh = cbm
	canopy.position = Vector3(0.0, 2.15, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.88, 0.56)
	canopy.material_override = cmat
	wvm.add_child(canopy)

	# 4 Cylinder Wheels
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.32, 0.22, 0.14)
	for wp in [Vector3(-1.35, 0.52, -1.35), Vector3(1.35, 0.52, -1.35), Vector3(-1.35, 0.52, 1.35), Vector3(1.35, 0.52, 1.35)]:
		var wh := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.52; wm.bottom_radius = 0.52; wm.height = 0.26
		wh.mesh = wm
		wh.position = wp
		wh.rotation.z = PI * 0.5
		wh.material_override = wheel_mat
		wvm.add_child(wh)

	supply_wagon.label_3d = RCInteractable.create_label(wvm, "SUPPLY WAGON (UNDER AMBUSH!)", Vector3(0.0, 3.35, 0.0), Color(1.0, 0.90, 0.32), 0.011)

func _spawn_placeholder_tree(parent: Node3D, pos: Vector3, s: float, idx: int) -> void:
	var t := Node3D.new()
	t.name = "ForestTree_%d" % idx
	t.position = pos
	parent.add_child(t)
	var vm := Node3D.new()
	vm.name = "VisualMesh"
	t.add_child(vm)

	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.24 * s; tm.bottom_radius = 0.36 * s; tm.height = 3.2 * s
	trunk.mesh = tm
	trunk.position = Vector3(0.0, 1.6 * s, 0.0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.36, 0.24, 0.14)
	trunk.material_override = tmat
	vm.add_child(trunk)

	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.15 * s; cm.bottom_radius = 1.9 * s; cm.height = 3.8 * s; cm.radial_segments = 7
	crown.mesh = cm
	crown.position = Vector3(0.0, 4.4 * s, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.16, 0.44, 0.18)
	crown.material_override = cmat
	vm.add_child(crown)

	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.42 * s; sh.height = 3.2 * s
	cs.shape = sh
	cs.position = pos + Vector3(0.0, 1.6 * s, 0.0)
	static_world.add_child(cs)

func _build_level2_preview_gate() -> void:
	# Lightweight distant streaming preview marker for Level 2 (Dusk River Crossings)
	RCInteractable.create_label(level2_preview_chunk, "LEVEL 2 GATE — DUSK RIVER CROSSINGS (STREAMED ON PROGRESSION)", Vector3(0.0, 6.5, -118.0), Color(0.75, 0.84, 0.96), 0.014)

func _build_world_boundaries() -> void:
	for b in [
		{"p": Vector3(0.0, 5.0, 63.0),   "s": Vector3(132.0, 12.0, 2.0)},
		{"p": Vector3(0.0, 5.0, -123.0), "s": Vector3(132.0, 12.0, 2.0)},
		{"p": Vector3(-64.0, 5.0, -30.0),"s": Vector3(2.0, 12.0, 190.0)},
		{"p": Vector3(64.0, 5.0, -30.0), "s": Vector3(2.0, 12.0, 190.0)},
	]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b["s"]
		cs.shape = sh
		cs.position = b["p"]
		static_world.add_child(cs)

func is_in_city_hub(pos: Vector3) -> bool:
	return pos.z >= CITY_GATE_Z

func get_water_depth_at(pos: Vector3) -> float:
	if pos.z <= RIVER_Z_SOUTH and pos.z >= RIVER_Z_NORTH and absf(pos.x) <= 64.0:
		# Shallow at banks (0.20m), slightly deeper mid-channel (0.48m) for tactical combat slowdown!
		var center_dist := absf(pos.z - (-46.0))
		var t := clampf(1.0 - center_dist / 8.0, 0.0, 1.0)
		return lerpf(0.18, 0.48, t)
	return 0.0

func update_chunk_streaming(player_pos: Vector3) -> void:
	if not _chunk_stream_enabled:
		return
	var r := float(RCState.perf_profile.get("chunk_stream_radius_meters", 220.0))
	if level2_preview_chunk != null:
		level2_preview_chunk.visible = absf(player_pos.z - (-118.0)) <= r

func set_day_night_visuals(is_night: bool) -> void:
	if shrine_orb_mat != null:
		if is_night:
			shrine_orb_mat.albedo_color = Color(0.55, 0.72, 1.0)
			shrine_orb_mat.emission = Color(0.45, 0.65, 1.0)
		else:
			shrine_orb_mat.albedo_color = Color(1.0, 0.88, 0.32)
			shrine_orb_mat.emission = Color(1.0, 0.82, 0.25)
	if campfire_light != null:
		campfire_light.light_energy = 3.2 if is_night else 1.5
	if _water_mat != null:
		_water_mat.albedo_color = Color(0.04, 0.24, 0.38, 0.68) if is_night else Color(0.024, 0.714, 0.831, 0.56)

func step_wagon_escort(delta: float) -> bool:
	if not wagon_escorting or supply_wagon == null:
		return false
	var target := Vector3(-4.0, 0.0, 11.5)
	var to_target := target - supply_wagon.position
	to_target.y = 0.0
	if to_target.length() <= 1.2:
		wagon_escorting = false
		wagon_escort_progress = 1.0
		supply_wagon.position = target
		supply_wagon.enabled = false
		if supply_wagon.label_3d != null:
			supply_wagon.label_3d.text = "SUPPLY WAGON (SAFELY DELIVERED!)"
			supply_wagon.label_3d.modulate = Color(0.45, 1.0, 0.58)
		return true
	var dir := to_target.normalized()
	supply_wagon.position += dir * 10.5 * delta
	supply_wagon.rotation.y = atan2(dir.x, dir.z)
	var total_dist := WAGON_START_POS.distance_to(target)
	wagon_escort_progress = clampf(1.0 - to_target.length() / maxf(1.0, total_dist), 0.0, 1.0)
	return false
