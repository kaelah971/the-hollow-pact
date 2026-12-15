class_name HollowBiomes
extends Node3D
## Constructs & streams all 5 Distinct 3D Biome Locations (Levels 1-5) for The Hollow Pact:
##   Level 1 — Shadow Fern Trail (Dark Forest + Glowing Ferns + Dirt Wagon Road)
##   Level 2 — Flooded River Fields (Raised Grassy/Muddy Fields atop Shallow River + Broken Stone Ruins + Docks)
##   Level 3 — Moonlit Timberline (Misty Pine Ridges + Ruined Hunter Camps + Bush Tracks)
##   Level 4 — Sunken Blood Marsh (Foggy Cypress Islands + Crimson Altars + Sunken Bridges)
##   Level 5 — Rocky Boss Basin (Sun-Baked Canyon Arena + Towering Cliffs + Giant Rocks + Ancient Archways)
##
## Tuned to `performance_profile.json`: streams active biome visibility & physics cleanly for 60 FPS,
## keeps EVERY structure cleanly isolated inside a swappable `VisualMesh` child node, and registers
## shallow river combat zones so full sword combat + water splashes work on land and in rivers!

const BIOME_DEFS := {
	1: {
		"name": "Level 1: Shadow Fern Trail",
		"short": "Shadow Fern Trail",
		"origin": Vector3(0.0, 0.0, -240.0),
		"spawn": Vector3(0.0, 0.35, -214.0),
		"boss_pos": Vector3(0.0, 0.35, -264.0),
		"wagon_pos": Vector3(8.5, 0.0, -238.0),
		"quota": 8,
		"boss_name": "Infernal Ravager",
		"boss_kind": "infernal_ravager",
		"fog_col": Color(0.16, 0.24, 0.22),
		"fog_dens": 0.0055,
		"ambient": Color(0.24, 0.36, 0.32),
		"sky_top": Color(0.08, 0.18, 0.22),
		"sky_hor": Color(0.26, 0.42, 0.38),
		"mobs": [
			{"kind": "skullhorn_satyr",    "arch": "flanker",     "pos": Vector3(-7.0, 0.25, -228.0)},
			{"kind": "skullhorn_satyr",    "arch": "pack_hunter", "pos": Vector3(7.0, 0.25, -228.0)},
			{"kind": "jaw_stalker", "arch": "bruiser",     "pos": Vector3(-11.0, 0.25, -244.0)},
			{"kind": "forest_colossus",  "arch": "bruiser",     "pos": Vector3(13.0, 0.25, -248.0)},
			{"kind": "skullhorn_satyr",    "arch": "pack_hunter", "pos": Vector3(-5.0, 0.25, -252.0)},
			{"kind": "jaw_stalker", "arch": "bruiser",     "pos": Vector3(5.0, 0.25, -254.0)},
		],
	},
	2: {
		"name": "Level 2: Flooded River Fields",
		"short": "Flooded River Fields",
		"origin": Vector3(240.0, 0.0, -240.0),
		"spawn": Vector3(240.0, 0.55, -214.0),
		"boss_pos": Vector3(240.0, 0.45, -264.0),
		"quota": 8,
		"boss_name": "Gorgon",
		"boss_kind": "gorgon",
		"fog_col": Color(0.22, 0.34, 0.38),
		"fog_dens": 0.0042,
		"ambient": Color(0.32, 0.46, 0.52),
		"sky_top": Color(0.14, 0.34, 0.52),
		"sky_hor": Color(0.46, 0.64, 0.68),
		"mobs": [
			{"kind": "abyssal_lurker", "arch": "flanker", "pos": Vector3(234.0, 0.45, -226.0)},
			{"kind": "tusked_behemoth",    "arch": "bruiser", "pos": Vector3(246.0, 0.45, -228.0)},
			{"kind": "smoke_wraith",     "arch": "bruiser", "pos": Vector3(230.0, 0.10, -238.0)}, # Inside shallow river!
			{"kind": "abyssal_lurker", "arch": "flanker", "pos": Vector3(249.0, 0.10, -240.0)}, # Inside shallow river!
			{"kind": "tusked_behemoth",    "arch": "bruiser", "pos": Vector3(238.0, 0.45, -246.0)},
			{"kind": "smoke_wraith",     "arch": "bruiser", "pos": Vector3(244.0, 0.45, -254.0)},
		],
	},
	3: {
		"name": "Level 3: Moonlit Timberline",
		"short": "Moonlit Timberline",
		"origin": Vector3(480.0, 0.0, -240.0),
		"spawn": Vector3(480.0, 0.35, -214.0),
		"boss_pos": Vector3(480.0, 0.65, -264.0),
		"quota": 8,
		"boss_name": "Dark Ring Angel",
		"boss_kind": "dark_ring_angel",
		"fog_col": Color(0.16, 0.22, 0.36),
		"fog_dens": 0.0048,
		"ambient": Color(0.34, 0.44, 0.64),
		"sky_top": Color(0.06, 0.12, 0.28),
		"sky_hor": Color(0.24, 0.36, 0.54),
		"mobs": [
			{"kind": "blue_tail_ninja",     "arch": "pack_hunter", "pos": Vector3(472.0, 0.35, -228.0)},
			{"kind": "dusksaw_assassin", "arch": "flanker",     "pos": Vector3(488.0, 0.35, -230.0)},
			{"kind": "storm_ape",      "arch": "bruiser",     "pos": Vector3(474.0, 0.55, -242.0)},
			{"kind": "blue_tail_ninja",     "arch": "pack_hunter", "pos": Vector3(486.0, 0.55, -246.0)},
			{"kind": "dusksaw_assassin", "arch": "flanker",     "pos": Vector3(477.0, 0.55, -254.0)},
			{"kind": "storm_ape",      "arch": "bruiser",     "pos": Vector3(484.0, 0.55, -256.0)},
		],
	},
	4: {
		"name": "Level 4: Sunken Blood Marsh",
		"short": "Sunken Blood Marsh",
		"origin": Vector3(-240.0, 0.0, -240.0),
		"spawn": Vector3(-240.0, 0.45, -214.0),
		"boss_pos": Vector3(-240.0, 0.45, -264.0),
		"quota": 8,
		"boss_name": "Void Sorceress",
		"boss_kind": "void_sorceress",
		"fog_col": Color(0.28, 0.12, 0.18),
		"fog_dens": 0.0052,
		"ambient": Color(0.42, 0.24, 0.30),
		"sky_top": Color(0.14, 0.05, 0.12),
		"sky_hor": Color(0.42, 0.18, 0.24),
		"mobs": [
			{"kind": "lantern_moth_fae",      "arch": "flanker", "pos": Vector3(-247.0, 0.35, -228.0)},
			{"kind": "void_reaper", "arch": "bruiser", "pos": Vector3(-233.0, 0.15, -230.0)},
			{"kind": "obsidian_brute",  "arch": "bruiser", "pos": Vector3(-245.0, 0.35, -242.0)},
			{"kind": "lantern_moth_fae",      "arch": "flanker", "pos": Vector3(-235.0, 0.35, -246.0)},
			{"kind": "void_reaper", "arch": "bruiser", "pos": Vector3(-244.0, 0.15, -254.0)},
			{"kind": "obsidian_brute",  "arch": "bruiser", "pos": Vector3(-236.0, 0.35, -256.0)},
		],
	},
	5: {
		"name": "Level 5: Rocky Boss Basin",
		"short": "Rocky Boss Basin",
		"origin": Vector3(-480.0, 0.0, -240.0),
		"spawn": Vector3(-480.0, 0.35, -212.0),
		"boss_pos": Vector3(-480.0, 0.35, -256.0),
		"quota": 6,
		"boss_name": "Elder Dragon Apex Behemoth",
		"boss_kind": "apex_behemoth",
		"fog_col": Color(0.66, 0.56, 0.42),
		"fog_dens": 0.0022,
		"ambient": Color(0.56, 0.48, 0.38),
		"sky_top": Color(0.18, 0.44, 0.78),
		"sky_hor": Color(0.84, 0.72, 0.54),
		"mobs": [
			{"kind": "blade_summoner",   "arch": "pack_hunter", "pos": Vector3(-488.0, 0.35, -226.0)},
			{"kind": "blade_summoner",   "arch": "flanker",     "pos": Vector3(-472.0, 0.35, -226.0)},
			{"kind": "frost_yeti", "arch": "bruiser",     "pos": Vector3(-485.0, 0.35, -238.0)},
			{"kind": "frost_yeti", "arch": "bruiser",     "pos": Vector3(-475.0, 0.35, -238.0)},
		],
	},
}

var biome_roots: Dictionary = {} # level_int -> Node3D
var active_level: int = 0        # 0 = Revived City Hub, 1..5 = Streamed Biomes
var world_ref: HollowWorldBuilder = null

func build_all_biomes(w: HollowWorldBuilder) -> void:
	world_ref = w
	_build_level1_shadow_fern_trail()
	_build_level2_flooded_river_fields()
	_build_level3_moonlit_timberline()
	_build_level4_sunken_blood_marsh()
	_build_level5_rocky_boss_basin()
	# Stream inactive biomes off at startup so GPU/CPU stay at 60 FPS on LOW tier!
	set_active_biome(0)

## Zone-streaming controller (respects performance_profile.json): only active biome stays visible & ticking!
func set_active_biome(level_idx: int) -> void:
	active_level = level_idx
	for lvl in biome_roots.keys():
		var r: Node3D = biome_roots[lvl]
		if is_instance_valid(r):
			var on := (int(lvl) == level_idx)
			r.visible = on
			r.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func get_biome_water_info(pos: Vector3) -> Dictionary:
	# Level 2: Flooded River Fields — entire basin has flowing shallow river at Y = -0.18!
	# (Raised grassy/muddy field platforms sit ABOVE Y = +0.20, so stepping off any field drops straight into shallow river combat!)
	if active_level == 2:
		var o2: Vector3 = BIOME_DEFS[2]["origin"]
		if absf(pos.x - o2.x) <= 38.0 and absf(pos.z - o2.z) <= 38.0:
			return {
				"in_water": true,
				"surface_y": -0.16,
				"current": Vector3(0.55, 0.0, 0.35),
				"is_waterfall_pool": false,
			}
	# Level 4: Sunken Blood Marsh — shallow blood-tinted marsh water between cypress island ruins!
	if active_level == 4:
		var o4: Vector3 = BIOME_DEFS[4]["origin"]
		if absf(pos.x - o4.x) <= 38.0 and absf(pos.z - o4.z) <= 38.0:
			return {
				"in_water": true,
				"surface_y": -0.22,
				"current": Vector3(-0.22, 0.0, 0.18),
				"is_waterfall_pool": false,
			}
	return {"in_water": false, "surface_y": -999.0, "current": Vector3.ZERO, "is_waterfall_pool": false}

func get_active_zone_name() -> String:
	if active_level >= 1 and BIOME_DEFS.has(active_level):
		return String(BIOME_DEFS[active_level]["name"])
	return ""

# ==============================================================================
# SHARED BUILDER HELPERS (Decoupled `VisualMesh` + StaticBody3D)
# ==============================================================================
func _create_biome_root(lvl: int, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = BIOME_DEFS[lvl]["origin"]
	add_child(root)
	biome_roots[lvl] = root

	var body := StaticBody3D.new()
	body.name = "BiomeCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	root.add_child(vm)

	# Return-to-City Waystone cleanly placed near every biome spawn!
	var spawn_local: Vector3 = (BIOME_DEFS[lvl]["spawn"] as Vector3) - (BIOME_DEFS[lvl]["origin"] as Vector3)
	_add_return_waystone(root, spawn_local + Vector3(-5.2, 0.0, 2.2), lvl)
	return root

func _add_solid_box(root: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, with_col: bool = true) -> MeshInstance3D:
	var vm := root.get_node("VisualMesh") as Node3D
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	vm.add_child(mi)
	if with_col:
		var body := root.get_node("BiomeCollision") as StaticBody3D
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		cs.position = pos
		cs.rotation_degrees = rot_deg
		body.add_child(cs)
	return mi

func _add_solid_cyl(root: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, with_col: bool = true, segs: int = 10) -> MeshInstance3D:
	var vm := root.get_node("VisualMesh") as Node3D
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	vm.add_child(mi)
	if with_col:
		var body := root.get_node("BiomeCollision") as StaticBody3D
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_top, r_bot)
		sh.height = h
		cs.shape = sh
		cs.position = pos
		body.add_child(cs)
	return mi

func _add_return_waystone(root: Node3D, pos: Vector3, lvl: int) -> void:
	var ws := Interactable.new()
	ws.name = "ReturnCityWaystone_L%d" % lvl
	ws.interaction_id = "return_city_l%d" % lvl
	ws.display_name = "Revived City Hub Waystone"
	ws.action_verb = "Return to"
	ws.interact_range = 4.2
	ws.position = pos
	ws.set_meta("expedition_action", "return_to_city")
	root.add_child(ws)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	ws.add_child(vm)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.56, 0.54, 0.50)
	stone.roughness = 0.88
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.45, 0.92, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.35, 0.88, 1.0)
	glow.emission_energy_multiplier = 2.8

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.72
	bm.bottom_radius = 0.95
	bm.height = 0.65
	base.mesh = bm
	base.position = Vector3(0.0, 0.32, 0.0)
	base.material_override = stone
	vm.add_child(base)

	var pillar := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.24
	pm.bottom_radius = 0.38
	pm.height = 2.6
	pillar.mesh = pm
	pillar.position = Vector3(0.0, 1.65, 0.0)
	pillar.material_override = glow
	vm.add_child(pillar)

	Interactable.create_floating_label(vm, "RETURN TO REVIVED CITY [E]", Vector3(0.0, 3.35, 0.0), Color(0.68, 0.96, 1.0), 0.008, 30.0)

func _add_boundary_ring(root: Node3D, radius: float) -> void:
	var body := root.get_node("BiomeCollision") as StaticBody3D
	for spec in [
		{"p": Vector3(0.0, 4.0, -radius), "s": Vector3(radius * 2.1, 8.0, 1.5)},
		{"p": Vector3(0.0, 4.0, radius),  "s": Vector3(radius * 2.1, 8.0, 1.5)},
		{"p": Vector3(-radius, 4.0, 0.0), "s": Vector3(1.5, 8.0, radius * 2.1)},
		{"p": Vector3(radius, 4.0, 0.0),  "s": Vector3(1.5, 8.0, radius * 2.1)},
	]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = spec["s"]
		cs.shape = sh
		cs.position = spec["p"]
		body.add_child(cs)

# ==============================================================================
# LEVEL 1 — SHADOW FERN TRAIL (Dark Forest Reference: KU42bDw7nkCqHazU.mp4)
# ==============================================================================
func _build_level1_shadow_fern_trail() -> void:
	var root := _create_biome_root(1, "Biome_L1_ShadowFernTrail")
	var vm := root.get_node("VisualMesh") as Node3D

	var forest_floor := StandardMaterial3D.new()
	forest_floor.albedo_color = Color(0.14, 0.28, 0.16)
	forest_floor.roughness = 0.94
	HollowMaterials.apply_grass_pbr(forest_floor)
	forest_floor.albedo_color = Color(0.32, 0.46, 0.34)

	var dirt_road := StandardMaterial3D.new()
	dirt_road.albedo_color = Color(0.34, 0.26, 0.18)
	dirt_road.roughness = 0.94
	HollowMaterials.apply_dirt_track_pbr(dirt_road)

	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.20, 0.14, 0.10)
	bark.roughness = 0.92

	var fern_teal := StandardMaterial3D.new()
	fern_teal.albedo_color = Color(0.20, 0.78, 0.56)
	fern_teal.emission_enabled = true
	fern_teal.emission = Color(0.16, 0.72, 0.52)
	fern_teal.emission_energy_multiplier = 1.25
	fern_teal.cull_mode = BaseMaterial3D.CULL_DISABLED

	var fern_violet := StandardMaterial3D.new()
	fern_violet.albedo_color = Color(0.56, 0.34, 0.88)
	fern_violet.emission_enabled = true
	fern_violet.emission = Color(0.50, 0.28, 0.85)
	fern_violet.emission_energy_multiplier = 1.45
	fern_violet.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Base forest floor + winding brown dirt wagon road
	_add_solid_box(root, Vector3(0.0, -0.5, 0.0), Vector3(76.0, 1.0, 76.0), forest_floor, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(0.0, 0.03, 10.0), Vector3(6.4, 0.06, 36.0), dirt_road, Vector3(0.0, 6.0, 0.0), false)
	_add_solid_box(root, Vector3(3.0, 0.03, -16.0), Vector3(6.8, 0.06, 34.0), dirt_road, Vector3(0.0, -10.0, 0.0), false)

	# Towering gnarled dark-bark trees framing the trail (matching reference video!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 10101
	for i in 26:
		var ang := (float(i) / 26.0) * TAU
		var r := rng.randf_range(16.0, 33.0)
		var tx := cos(ang) * r
		var tz := sin(ang) * r
		if absf(tx) < 7.5 and absf(tz) < 28.0:
			tx += (10.0 if tx >= 0.0 else -10.0)
		var th := rng.randf_range(9.5, 14.5)
		var mounted := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/cursed_dead_tree.glb", th, 1, rng.randf_range(0.0, 360.0), Vector3(tx, 0.0, tz))
		if mounted == null:
			_add_solid_cyl(root, Vector3(tx, th * 0.4, tz), 0.75, 1.35, th * 0.8, bark, true)
		else:
			# Flared buttress trunk base collider
			var body := root.get_node("BiomeCollision") as StaticBody3D
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.85
			sh.height = 5.0
			cs.shape = sh
			cs.position = Vector3(tx, 2.5, tz)
			body.add_child(cs)

	# Glowing organic tapered teal & purple fern frond rosettes lining the dark dirt wagon trail!
	for f in 48:
		var side := -1.0 if (f % 2 == 0) else 1.0
		var fx := side * rng.randf_range(4.2, 19.5)
		var fz := rng.randf_range(-28.0, 26.0)
		var fm := fern_teal if (f % 3 != 0) else fern_violet
		for blade in 4:
			var ang := float(blade) * 90.0 + float(f) * 17.0
			var frond := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.015
			cm.bottom_radius = 0.22
			cm.height = 1.05
			cm.radial_segments = 4
			frond.mesh = cm
			frond.position = Vector3(fx, 0.34, fz)
			frond.rotation_degrees = Vector3(52.0, ang, 0.0)
			frond.material_override = fm
			vm.add_child(frond)

	# Roadside wooden lantern posts guiding the player toward the Wagon Ambush & Alpha Boss!
	var glow_l := StandardMaterial3D.new()
	glow_l.albedo_color = Color(1.0, 0.86, 0.42)
	glow_l.emission_enabled = true
	glow_l.emission = Color(1.0, 0.74, 0.25)
	glow_l.emission_energy_multiplier = 2.8
	for lz in [18.0, 4.0, -10.0, -22.0]:
		var lx := -4.8 if int(lz) % 4 == 0 else 5.2
		_add_solid_box(root, Vector3(lx, 1.75, lz), Vector3(0.22, 3.5, 0.22), bark, Vector3.ZERO, false)
		_add_solid_box(root, Vector3(lx, 3.35, lz), Vector3(0.32, 0.42, 0.32), glow_l, Vector3.ZERO, false)

	_add_boundary_ring(root, 36.0)

# ==============================================================================
# LEVEL 2 — FLOODED RIVER FIELDS (River/Ruins Reference: yltzODyyIJLfsaRf.mp4)
# Raised grassy & muddy fields sitting ON TOP of the shallow river + stone ruins + wooden docks!
# ==============================================================================
func _build_level2_flooded_river_fields() -> void:
	var root := _create_biome_root(2, "Biome_L2_FloodedRiverFields")
	var vm := root.get_node("VisualMesh") as Node3D

	var bed_mat := HollowMaterials.make_riverbed_pebbles_material()
	var mud_mat := StandardMaterial3D.new()
	mud_mat.albedo_color = Color(0.32, 0.25, 0.18)
	mud_mat.roughness = 0.92
	HollowMaterials.apply_dirt_track_pbr(mud_mat)
	var grass_top := StandardMaterial3D.new()
	grass_top.albedo_color = Color(0.46, 0.62, 0.36)
	grass_top.roughness = 0.88
	HollowMaterials.apply_grass_pbr(grass_top)
	grass_top.albedo_color = Color(0.46, 0.62, 0.36)
	var ruin_stone := StandardMaterial3D.new()
	ruin_stone.albedo_color = Color(0.56, 0.56, 0.46)
	ruin_stone.roughness = 0.90
	HollowMaterials.apply_hill_rock_pbr(ruin_stone)
	var dock_wood := StandardMaterial3D.new()
	dock_wood.albedo_color = Color(0.38, 0.26, 0.16)
	dock_wood.roughness = 0.88

	# 1. Walkable Shallow Riverbed spanning the whole biome at Y = -0.78 (water at Y = -0.16 -> 0.62m wading combat!)
	_add_solid_box(root, Vector3(0.0, -1.28, 0.0), Vector3(78.0, 1.0, 78.0), bed_mat, Vector3.ZERO, true)

	# 2. Flowing Shallow River Surface spanning the entire arena!
	var water_mi := MeshInstance3D.new()
	water_mi.name = "FloodedFieldsRiverSurface"
	var wp := PlaneMesh.new()
	wp.size = Vector2(78.0, 78.0)
	wp.subdivide_width = 24
	wp.subdivide_depth = 24
	water_mi.mesh = wp
	water_mi.position = Vector3(0.0, -0.16, 0.0)
	var wmat := HollowMaterials.make_river_material(Vector2(0.45, 0.30), 0.10, false)
	wmat.set_shader_parameter("edge_fade_enabled", 0.0)
	wmat.set_shader_parameter("shallow_color", Color(0.10, 0.26, 0.28, 0.68))
	wmat.set_shader_parameter("deep_color", Color(0.04, 0.14, 0.18, 0.88))
	water_mi.material_override = wmat
	vm.add_child(water_mi)

	# 3. RAISED GRASSY & MUDDY FIELDS SITTING ON TOP OF THE RIVER (exact yltzODyyIJLfsaRf.mp4 layout!)
	var field_islands := [
		{"p": Vector3(0.0, -0.12, 24.0),   "s": Vector3(16.0, 0.82, 13.0)}, # South Spawn Causeway Field
		{"p": Vector3(-5.0, -0.12, 5.0),   "s": Vector3(14.0, 0.84, 15.0)}, # Mid-West Muddy Grass Field
		{"p": Vector3(9.5, -0.14, -4.0),   "s": Vector3(12.0, 0.80, 14.0)}, # Mid-East Dock Island Field
		{"p": Vector3(0.0, -0.10, -23.0),  "s": Vector3(20.0, 0.88, 18.0)}, # North Ruined Stone Keep Boss Field
	]
	for isl in field_islands:
		var p: Vector3 = isl["p"]
		var s: Vector3 = isl["s"]
		_add_solid_box(root, p, s, grass_top, Vector3.ZERO, true)
		# Dark muddy footpath strip down the middle of each raised field
		_add_solid_box(root, Vector3(p.x, p.y + s.y * 0.5 + 0.02, p.z), Vector3(s.x * 0.42, 0.05, s.z * 0.86), mud_mat, Vector3.ZERO, false)
		# Gentle sloped riverbank entry ramps so player & monsters run seamlessly between fields & shallow water!
		_add_solid_box(root, Vector3(p.x, -0.44, p.z - s.z * 0.5 - 1.4), Vector3(s.x * 0.72, 0.24, 3.4), mud_mat, Vector3(14.0, 0.0, 0.0), true)
		_add_solid_box(root, Vector3(p.x, -0.44, p.z + s.z * 0.5 + 1.4), Vector3(s.x * 0.72, 0.24, 3.4), mud_mat, Vector3(-14.0, 0.0, 0.0), true)

	# 4. WOODEN PLANK DOCKS & LOW FOOTBRIDGES connecting raised fields over the shallow river!
	_add_solid_box(root, Vector3(-1.5, 0.22, 15.0), Vector3(4.2, 0.18, 7.6), dock_wood, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(3.0, 0.22, -13.5), Vector3(4.4, 0.18, 9.0), dock_wood, Vector3(0.0, -18.0, 0.0), true)
	_add_solid_box(root, Vector3(16.8, 0.16, -2.0), Vector3(5.6, 0.18, 3.2), dock_wood, Vector3.ZERO, true)

	# 5. BROKEN MOSSY BLOCKY STONE RUINS & COLLAPSED WATCHTOWER (exact reference aesthetic!)
	for rw in [
		{"p": Vector3(-10.5, 1.1, 8.0),  "s": Vector3(1.2, 2.2, 4.6), "r": 8.0},
		{"p": Vector3(1.2, 1.0, 2.5),    "s": Vector3(1.1, 2.0, 3.8), "r": -12.0},
		{"p": Vector3(-7.5, 2.2, -19.5), "s": Vector3(5.2, 4.4, 1.4), "r": 18.0},
		{"p": Vector3(7.5, 2.8, -20.5),  "s": Vector3(5.8, 5.6, 1.6), "r": -22.0},
		{"p": Vector3(0.0, 1.8, -31.0),  "s": Vector3(9.0, 3.6, 1.5), "r": 0.0},
	]:
		_add_solid_box(root, rw["p"], rw["s"], ruin_stone, Vector3(0.0, float(rw["r"]), 0.0), true)

	# Shoreline willow/lush trees & cattails
	for tp in [Vector3(-18.0, -0.5, 14.0), Vector3(19.0, -0.5, 12.0), Vector3(-20.0, -0.5, -14.0), Vector3(21.0, -0.5, -18.0)]:
		HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/stylized_village_tree.glb", 8.5, 1, tp.x * 7.0, tp)

	_add_boundary_ring(root, 36.0)

# ==============================================================================
# LEVEL 3 — MOONLIT TIMBERLINE (Misty Pine Ridges, Ruined Hunter Camps & Bush Tracks)
# ==============================================================================
func _build_level3_moonlit_timberline() -> void:
	var root := _create_biome_root(3, "Biome_L3_MoonlitTimberline")

	var pine_ground := StandardMaterial3D.new()
	pine_ground.albedo_color = Color(0.22, 0.30, 0.28)
	pine_ground.roughness = 0.94
	HollowMaterials.apply_grass_pbr(pine_ground)
	pine_ground.albedo_color = Color(0.30, 0.38, 0.44)

	var ridge_rock := StandardMaterial3D.new()
	ridge_rock.albedo_color = Color(0.42, 0.46, 0.52)
	HollowMaterials.apply_hill_rock_pbr(ridge_rock)

	var pine_needles := StandardMaterial3D.new()
	pine_needles.albedo_color = Color(0.10, 0.26, 0.20)
	pine_needles.roughness = 0.88

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.24, 0.16, 0.12)

	var canvas_mat := StandardMaterial3D.new()
	canvas_mat.albedo_color = Color(0.76, 0.72, 0.62)

	# Base alpine clearing + stepped rocky ridge terraces (Foot IK showcase!)
	_add_solid_box(root, Vector3(0.0, -0.5, 0.0), Vector3(76.0, 1.0, 76.0), pine_ground, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(0.0, 0.15, -18.0), Vector3(36.0, 0.50, 26.0), ridge_rock, Vector3.ZERO, true)
	_add_solid_box(root, Vector3(0.0, 0.05, -2.5), Vector3(14.0, 0.25, 6.5), ridge_rock, Vector3(6.5, 0.0, 0.0), true)

	# Tall layered alpine pine trees ringing the timberline
	var rng := RandomNumberGenerator.new()
	rng.seed = 30303
	for i in 28:
		var ang := (float(i) / 28.0) * TAU
		var r := rng.randf_range(18.0, 34.0)
		var tx := cos(ang) * r
		var tz := sin(ang) * r
		var h := rng.randf_range(8.5, 13.5)
		_add_solid_cyl(root, Vector3(tx, 1.8, tz), 0.30, 0.44, 3.6, trunk_mat, true)
		_add_solid_cyl(root, Vector3(tx, 4.4, tz), 0.15, 2.6, h * 0.45, pine_needles, false, 7)
		_add_solid_cyl(root, Vector3(tx, 6.8, tz), 0.08, 2.0, h * 0.40, pine_needles, false, 7)

	# Ruined Hunter Camp (torn canvas tents + glowing ember firepit + wooden log barricades)
	var fire_mat := StandardMaterial3D.new()
	fire_mat.albedo_color = Color(1.0, 0.56, 0.16)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color(1.0, 0.45, 0.10)
	fire_mat.emission_energy_multiplier = 3.2
	_add_solid_cyl(root, Vector3(-9.5, 0.25, 6.0), 0.85, 1.05, 0.5, fire_mat, false)
	_add_solid_box(root, Vector3(-13.5, 1.1, 4.0), Vector3(3.4, 2.2, 2.8), canvas_mat, Vector3(0.0, 22.0, 12.0), true)
	_add_solid_box(root, Vector3(11.5, 0.55, -8.0), Vector3(4.8, 1.1, 0.8), trunk_mat, Vector3(0.0, -28.0, 0.0), true)

	_add_boundary_ring(root, 36.0)

# ==============================================================================
# LEVEL 4 — SUNKEN BLOOD MARSH (Foggy Island Ruins, Crimson Altars & Sunken Bridges)
# ==============================================================================
func _build_level4_sunken_blood_marsh() -> void:
	var root := _create_biome_root(4, "Biome_L4_SunkenBloodMarsh")
	var vm := root.get_node("VisualMesh") as Node3D

	var bed_mat := HollowMaterials.make_riverbed_pebbles_material()
	var island_mat := StandardMaterial3D.new()
	island_mat.albedo_color = Color(0.24, 0.18, 0.20)
	island_mat.roughness = 0.94
	var crimson_stone := StandardMaterial3D.new()
	crimson_stone.albedo_color = Color(0.32, 0.14, 0.18)
	crimson_stone.roughness = 0.86
	var ruby_glow := StandardMaterial3D.new()
	ruby_glow.albedo_color = Color(1.0, 0.18, 0.34)
	ruby_glow.emission_enabled = true
	ruby_glow.emission = Color(1.0, 0.12, 0.28)
	ruby_glow.emission_energy_multiplier = 3.6
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.24, 0.16, 0.14)

	# Shallow wadeable bog floor & dark crimson-reflective marsh water!
	_add_solid_box(root, Vector3(0.0, -1.28, 0.0), Vector3(78.0, 1.0, 78.0), bed_mat, Vector3.ZERO, true)
	var water_mi := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(78.0, 78.0)
	wp.subdivide_width = 20
	wp.subdivide_depth = 20
	water_mi.mesh = wp
	water_mi.position = Vector3(0.0, -0.22, 0.0)
	var wmat := HollowMaterials.make_river_material(Vector2(-0.20, 0.15), 0.08, false)
	wmat.set_shader_parameter("edge_fade_enabled", 0.0)
	wmat.set_shader_parameter("shallow_color", Color(0.22, 0.06, 0.10, 0.72))
	wmat.set_shader_parameter("deep_color", Color(0.08, 0.02, 0.04, 0.92))
	water_mi.material_override = wmat
	vm.add_child(water_mi)

	# Foggy Marsh Islands & Sunken Wooden Bridges
	for isl in [
		{"p": Vector3(0.0, -0.18, 24.0),  "s": Vector3(14.0, 0.72, 12.0)},
		{"p": Vector3(-7.0, -0.18, 2.0),  "s": Vector3(13.0, 0.72, 13.0)},
		{"p": Vector3(8.5, -0.18, -6.0),  "s": Vector3(13.0, 0.72, 13.0)},
		{"p": Vector3(0.0, -0.14, -24.0), "s": Vector3(18.0, 0.80, 16.0)},
	]:
		_add_solid_box(root, isl["p"], isl["s"], island_mat, Vector3.ZERO, true)

	_add_solid_box(root, Vector3(-3.0, 0.10, 13.0), Vector3(3.6, 0.16, 11.0), wood_mat, Vector3(0.0, 14.0, 0.0), true)
	_add_solid_box(root, Vector3(1.5, 0.10, -14.5), Vector3(3.8, 0.16, 11.5), wood_mat, Vector3(0.0, -16.0, 0.0), true)

	# 3 Glowing Crimson Ritual Altars!
	for ap in [Vector3(-9.5, 0.25, 2.0), Vector3(10.5, 0.25, -6.0), Vector3(0.0, 0.30, -30.5)]:
		_add_solid_cyl(root, ap + Vector3(0.0, 0.35, 0.0), 1.4, 1.8, 0.7, crimson_stone, true, 6)
		_add_solid_cyl(root, ap + Vector3(0.0, 1.55, 0.0), 0.32, 0.52, 1.8, ruby_glow, false, 6)

	for tp in [Vector3(-19.0, -0.4, 10.0), Vector3(19.0, -0.4, 10.0), Vector3(-20.0, -0.4, -18.0), Vector3(20.0, -0.4, -18.0)]:
		HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/cursed_dead_tree.glb", 10.5, 1, tp.x * 5.0, tp)

	_add_boundary_ring(root, 36.0)

# ==============================================================================
# LEVEL 5 — ROCKY BOSS BASIN (Boss Arena Reference: hKr37tyAhRCd667f.mp4)
# Wide sun-baked canyon clearing ringed by giant stepped rocks, boulders & ancient archways!
# ==============================================================================
func _build_level5_rocky_boss_basin() -> void:
	var root := _create_biome_root(5, "Biome_L5_RockyBossBasin")
	var vm := root.get_node("VisualMesh") as Node3D

	var canyon_sand := StandardMaterial3D.new()
	canyon_sand.albedo_color = Color(0.74, 0.60, 0.38)
	canyon_sand.roughness = 0.90
	HollowMaterials.apply_dirt_track_pbr(canyon_sand)
	canyon_sand.albedo_color = Color(0.86, 0.72, 0.48)

	var grassy_rim := StandardMaterial3D.new()
	grassy_rim.albedo_color = Color(0.42, 0.64, 0.27)
	grassy_rim.roughness = 0.90

	var cliff_mat := StandardMaterial3D.new()
	cliff_mat.albedo_color = Color(0.54, 0.40, 0.30)
	cliff_mat.roughness = 0.92
	HollowMaterials.apply_hill_rock_pbr(cliff_mat)

	var arch_stone := StandardMaterial3D.new()
	arch_stone.albedo_color = Color(0.68, 0.64, 0.56)
	arch_stone.roughness = 0.88

	# Reference arena (hKr37tyAhRCd667f.mp4): lush green clearing with a worn DIRT
	# boss patch at its centre — not an ochre tile field. Dirt stays modest so the
	# grass, mushrooms and flowers carry the frame.
	_add_solid_box(root, Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0), grassy_rim, Vector3.ZERO, true)
	_add_solid_cyl(root, Vector3(0.0, 0.03, -8.0), 13.0, 14.0, 0.08, canyon_sand, false, 24)

	# Towering stepped canyon cliff monoliths ringing the entire Boss Basin!
	var rng := RandomNumberGenerator.new()
	rng.seed = 50505
	for i in 18:
		var ang := (float(i) / 18.0) * TAU
		if absf(sin(ang) - 1.0) < 0.08: # Leave entrance clear at +Z!
			continue
		var r := rng.randf_range(29.0, 35.0)
		var cx := cos(ang) * r
		var cz := sin(ang) * r - 4.0
		var ch := rng.randf_range(11.0, 21.0)
		var cw := rng.randf_range(8.0, 13.5)
		_add_solid_box(root, Vector3(cx, ch * 0.5, cz), Vector3(cw, ch, cw * 0.82), cliff_mat, Vector3(0.0, rad_to_deg(-ang), 0.0), true)

	# Ancient weathered stone archways framing the boss clearing!
	for ap in [Vector3(-16.0, 0.0, -24.0), Vector3(16.0, 0.0, -24.0), Vector3(0.0, 0.0, 16.0)]:
		var arch := HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/archway_mesh.res", "res://assets/ruins/archway_albedo_0.jpg", 7.8, 1, 0.0, ap, Color(0.92, 0.86, 0.74))
		if arch == null:
			_add_solid_box(root, ap + Vector3(-2.6, 3.0, 0.0), Vector3(1.1, 6.0, 1.1), arch_stone, Vector3.ZERO, true)
			_add_solid_box(root, ap + Vector3(2.6, 3.0, 0.0), Vector3(1.1, 6.0, 1.1), arch_stone, Vector3.ZERO, true)
			_add_solid_box(root, ap + Vector3(0.0, 6.2, 0.0), Vector3(6.8, 1.1, 1.3), arch_stone, Vector3.ZERO, false)

	# Mushroom clusters, flower drifts and grass tufts ringing the boss circle
	# (hKr37 reference dressing: cream/red toadstools + saturated flower patches).
	var mush_stem := StandardMaterial3D.new()
	mush_stem.albedo_color = Color(0.92, 0.86, 0.72)
	mush_stem.roughness = 0.85
	var mush_cap_red := StandardMaterial3D.new()
	mush_cap_red.albedo_color = Color(0.82, 0.30, 0.20)
	mush_cap_red.roughness = 0.7
	var mush_cap_cream := StandardMaterial3D.new()
	mush_cap_cream.albedo_color = Color(0.95, 0.88, 0.70)
	mush_cap_cream.roughness = 0.75
	var flower_mats: Array = []
	for fc in [Color(0.95, 0.30, 0.28), Color(0.98, 0.75, 0.20), Color(0.72, 0.45, 0.95), Color(0.98, 0.55, 0.75)]:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = fc
		fm.emission_enabled = true
		fm.emission = fc
		fm.emission_energy_multiplier = 0.55
		fm.roughness = 0.8
		flower_mats.append(fm)
	var tuft_mat := StandardMaterial3D.new()
	tuft_mat.albedo_color = Color(0.30, 0.55, 0.20)
	tuft_mat.roughness = 0.95
	var rng5 := RandomNumberGenerator.new()
	rng5.seed = 70707
	for i in 24:
		var mang := rng5.randf_range(0.0, TAU)
		var mrad := rng5.randf_range(14.5, 21.0)
		var mbase := Vector3(cos(mang) * mrad, 0.0, -8.0 + sin(mang) * mrad)
		var cap_mat: Material = mush_cap_red if i % 3 == 0 else mush_cap_cream
		for k in 3:
			var mp := mbase + Vector3(rng5.randf_range(-0.7, 0.7), 0.0, rng5.randf_range(-0.7, 0.7))
			var mh := rng5.randf_range(0.3, 0.62)
			_add_solid_cyl(root, mp + Vector3(0.0, mh * 0.5, 0.0), 0.09, 0.14, mh, mush_stem, false, 8)
			_add_solid_cyl(root, mp + Vector3(0.0, mh + 0.08, 0.0), 0.05, rng5.randf_range(0.26, 0.4), 0.16, cap_mat, false, 10)
	for i in 90:
		var fang := rng5.randf_range(0.0, TAU)
		var frad := rng5.randf_range(13.5, 26.0)
		var fpos := Vector3(cos(fang) * frad, 0.14, -8.0 + sin(fang) * frad)
		_add_solid_cyl(root, fpos, 0.13, 0.15, 0.1, flower_mats[i % flower_mats.size()], false, 6)
	for i in 70:
		var tang := rng5.randf_range(0.0, TAU)
		var trad := rng5.randf_range(13.0, 27.0)
		var tpos := Vector3(cos(tang) * trad, 0.24, -8.0 + sin(tang) * trad)
		_add_solid_cyl(root, tpos, 0.02, 0.17, 0.48, tuft_mat, false, 6)

	_add_boundary_ring(root, 36.0)
