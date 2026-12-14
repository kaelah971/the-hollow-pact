extends Node3D
## Map B, the Ruins: a fixed (seeded) 200 x 200 m ruin field. Broken stone walls, collapsed houses, the ruined
## tower that holds the relic, rubble, dead trees, tall grass and heavy fog. Darker and more dangerous than the
## forest: few lanterns, none near the tower.

const HALF := 100.0
const EXT := 120.0
const GRID := 2.5
const SEED := 4242
const ROAD_W := 1.8
const ENTRANCE := Vector2(0, 86)
const TOWER_POS := Vector2(0, -58)
const HALL_POS := Vector2(-20.0, 42.0)   # Enterable storm-wrecked Abandoned Keep Hall right off the main road!
const PLAZA_R := 17.0
const ROAD_POINTS := [Vector2(0, 92), Vector2(3, 74), Vector2(-6, 56), Vector2(-4, 36), Vector2(7, 18),
	Vector2(5, -2), Vector2(-5, -20), Vector2(-2, -36), Vector2(0, -46)]
const TOWER_SCALE := 6.5       # Meshy tower is 1.8 x 1.3 units -> ~11.7 m wide, 8.4 m tall
const HOUSE_SCALE := 4.5        # ~7.5 x 6 x 8.4 m
const WALL_SCALE := 1.0

var noise := FastNoiseLite.new()
var build_ms := 0
var road: PackedVector2Array
var obstacles: ObstacleField
var flat_zones: Array = []            # [Vector2 centre, radius] where structures sit
var grass_patches: Array = []         # [Vector2 centre, radius]
var _road_mask := {}                  # Vector2i(1 m) -> distance to road (<= 8)
var _house_plan: Array = []           # [Vector2 pos, yaw, scale]

func _ready() -> void:
	var _t0 := Time.get_ticks_msec()
	noise.seed = SEED
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	obstacles = ObstacleField.new(); obstacles.name = "Obstacles"; add_child(obstacles)
	_build_road()
	flat_zones.append([TOWER_POS, PLAZA_R + 4.0])
	flat_zones.append([HALL_POS, 16.5])
	_plan_houses()
	TerrainBuilder.build(self, EXT, GRID, 14, height, _ground_color, load("res://materials/ruins_ground.tres"))
	_build_road_mesh()
	_build_tower()
	_build_abandoned_hall()
	_build_houses()
	_build_walls()
	_build_trees()
	_build_rubble()
	_build_grass()
	_build_bounds()
	obstacles.build_nav(Vector2(-HALF, -HALF), Vector2(HALF, HALF), 0.45)
	# the tower doorway (south side): keep a clear walkway from outside to the pedestal
	obstacles.carve(TOWER_POS + Vector2(-0.9, 1.2), TOWER_POS + Vector2(0.9, 8.0))
	# the abandoned hall: keep approach road -> main entrance doorway -> main hall -> back chamber completely clear
	obstacles.carve(HALL_POS + Vector2(6.5, -2.0), HALL_POS + Vector2(18.0, 2.0))
	obstacles.carve(HALL_POS + Vector2(-7.0, -5.0), HALL_POS + Vector2(7.0, 5.0))
	build_ms = Time.get_ticks_msec() - _t0
	print("[world] built in %d ms" % build_ms)

# ---------- area interface ----------
func entrance() -> Array:
	return [ground_point(ENTRANCE), 0.0]

func lantern_spots() -> Array:
	var out: Array = []
	for f in [0.04, 0.3, 0.52]:  # entrance, first street, mid road: the tower plaza stays dark
		var i := int(f * (road.size() - 1))
		var fwd := (road[mini(i + 1, road.size() - 1)] - road[maxi(i - 1, 0)]).normalized()
		var off := Vector2(-fwd.y, fwd.x) * (ROAD_W + 0.9)
		out.append([road[i] + off, atan2(-off.x, -off.y) + PI * 0.5])
	return out

func relic_position() -> Vector3:
	return ground_point(TOWER_POS) + Vector3(0, 0.0, -0.6)

## Points around the plaza where zombies start (Step 3).
func zombie_spawns() -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 3
	# spread over the plaza but leave the southern approach (road -> doorway, +Z) open enough to sneak
	for i in 7:
		var a := deg_to_rad(90.0 + 35.0 + (360.0 - 70.0) * (i + 0.5) / 7.0) + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(12.0, 24.0)
		var p := TOWER_POS + Vector2(cos(a), sin(a)) * r
		if obstacles.is_blocked(p, 0.8): p = TOWER_POS + Vector2(cos(a), sin(a)) * (r + 3.0)
		out.append(p)
	return out

func in_tall_grass(p: Vector3) -> bool:
	for g in grass_patches:
		if Vector2(p.x, p.z).distance_to(g[0]) < g[1]: return true
	return false

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 1.6 + noise.get_noise_2d(x * 4.0, z * 4.0) * 0.25
	var w := 1.0
	for fz in flat_zones:
		w = minf(w, clampf((Vector2(x, z).distance_to(fz[0]) - fz[1]) / 8.0, 0.0, 1.0))
	var rd := _road_dist(x, z)
	w = minf(w, clampf((rd - ROAD_W) / 5.0, 0.35, 1.0))
	return h * w

func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, height(p.x, p.y), p.y)

func _road_dist(x: float, z: float) -> float:
	return _road_mask.get(Vector2i(int(floor(x)), int(floor(z))), 99.0)

func _ground_color(x: float, z: float) -> Color:
	var n := noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5
	var c := Color(0.13, 0.12, 0.1).lerp(Color(0.09, 0.09, 0.08), n)
	var rd := _road_dist(x, z)
	var road_k := 1.0 - clampf((rd - ROAD_W) / 2.0, 0.0, 1.0)
	var plaza := 1.0 - clampf((Vector2(x, z).distance_to(TOWER_POS) - PLAZA_R + 4.0) / 6.0, 0.0, 1.0)
	return c.lerp(Color(0.2, 0.2, 0.19), maxf(road_k, plaza * 0.8))

# ---------- road ----------
func _build_road() -> void:
	var pts: Array = ROAD_POINTS.duplicate()
	pts.push_front(pts[0]); pts.push_back(pts[-1])
	road = PackedVector2Array()
	for i in range(1, pts.size() - 2):
		var p0: Vector2 = pts[i - 1]; var p1: Vector2 = pts[i]; var p2: Vector2 = pts[i + 1]; var p3: Vector2 = pts[i + 2]
		var steps := int(ceil(p1.distance_to(p2)))
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t; var t3 := t2 * t
			road.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	road.append(pts[-2])
	for p in road:
		for dz in range(-8, 9):
			for dx in range(-8, 9):
				var k := Vector2i(int(floor(p.x)) + dx, int(floor(p.y)) + dz)
				var d := Vector2(k.x + 0.5, k.y + 0.5).distance_to(p)
				if d < _road_mask.get(k, 99.0): _road_mask[k] = d

func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along := 0.0
	for i in road.size():
		var p := road[i]
		var fwd := (road[mini(i + 1, road.size() - 1)] - road[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * ROAD_W
		if i > 0: along += p.distance_to(road[i - 1])
		for s in [1.0, -1.0]:
			var q: Vector2 = p + side * s
			st.set_uv(Vector2(s * 0.5 + 0.5, along * 0.25))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x, height(q.x, q.y) + 0.12, q.y))
	var mi := MeshInstance3D.new(); mi.name = "Road"
	mi.mesh = st.commit()
	mi.material_override = load("res://materials/cobble.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------- Meshy pieces ----------
## Instances a Meshy GLB with a trimesh collider and footprint circles for monster steering.
func _place_model(path: String, p: Vector2, yaw: float, scale_f: float, layer := Layers.WORLD) -> Node3D:
	var root: Node3D = (load(path) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	mi.material_override = _stone_material(path, mi.mesh.surface_get_material(0))
	var aabb := mi.get_aabb()
	var y := height(p.x, p.y) - aabb.position.y * scale_f - 0.15
	root.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_f), Vector3(p.x, y, p.y))
	add_child(root)
	var xf: Transform3D = root.global_transform * mi.transform
	if not _shape_cache.has(path):
		_shape_cache[path] = mi.mesh.create_trimesh_shape()
		_foot_cache[path] = _footprint_local(mi.mesh, aabb.position.y, scale_f)
	obstacles._add_shape(_shape_cache[path], xf, layer)   # one shared concave shape per model (uniform scale)
	for lp in _foot_cache[path]:
		var w: Vector3 = xf * Vector3(lp.x, 0.0, lp.y)
		obstacles._add_circle(w.x, w.z, 0.45)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root

var _mat_cache := {}

## Meshy exports these with metallicFactor 1 + a metallic map: stone would mirror the sky. Make it matte stone.
func _stone_material(key: String, src: Material) -> Material:
	if _mat_cache.has(key): return _mat_cache[key]
	var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.metallic = 0.0
	m.metallic_texture = null
	m.metallic_specular = 0.2
	m.roughness = 1.0
	m.albedo_color = Color(0.85, 0.85, 0.85)
	_mat_cache[key] = m
	return m

## Marks steering circles wherever the mesh has surface between 0.2 and 1.8 m above its base.
var _shape_cache := {}   # model path -> ConcavePolygonShape3D (built once)
var _foot_cache := {}    # model path -> PackedVector2Array of footprint cell centres in mesh-local x/z

## Mesh-local footprint: cell centres (0.7 m at the reference scale) where the mesh has surface 0.25-1.8 m above
## its base. Computed once per model, then transformed per instance.
func _footprint_local(mesh: Mesh, base_local_y: float, ref_scale: float) -> PackedVector2Array:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cell := 0.7 / ref_scale
	var lo := base_local_y + 0.25 / ref_scale
	var hi := base_local_y + 1.8 / ref_scale
	var cells := {}
	var ws := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.34, 0.33, 0.33), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5)]
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]; var b := v[idx[t + 1]]; var c := v[idx[t + 2]]
		for w: Vector3 in ws:
			var q: Vector3 = a * w.x + b * w.y + c * w.z
			if q.y < lo or q.y > hi: continue
			cells[Vector2i(int(floor(q.x / cell)), int(floor(q.z / cell)))] = true
	var out := PackedVector2Array()
	for k in cells: out.append(Vector2((k.x + 0.5) * cell, (k.y + 0.5) * cell))
	return out

func _build_tower() -> void:
	# doorway faces south, toward the road
	_place_model("res://assets/ruins/tower.glb", TOWER_POS, 0.0, TOWER_SCALE)  # doorway faces +Z (south), toward the road
	# Crumbling mossy stone archway gate framing the southern entrance to the ruined keep plaza (matching reference video!)
	var arch_mesh: Mesh = load("res://assets/ruins/archway_mesh.res")
	if arch_mesh != null:
		var ab := arch_mesh.get_aabb()
		var ap := TOWER_POS + Vector2(0.0, PLAZA_R + 9.0)
		var scl := 7.2
		var ami := MeshInstance3D.new()
		ami.name = "PlazaArchway"
		ami.mesh = arch_mesh
		ami.scale = Vector3.ONE * scl
		ami.position = Vector3(ap.x, height(ap.x, ap.y) - ab.position.y * scl - 0.18, ap.y)
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(ami)
		for s_dir in [-1.0, 1.0]:
			var pil := ap + Vector2(2.75 * s_dir, 0.0)
			obstacles.add_cylinder(pil.x, pil.y, height(pil.x, pil.y) - 0.4, 1.0, 6.5, Layers.WORLD, 0.9)
	# Broken fallen medieval stone statue inside the ruined keep courtyard
	var st_mesh: Mesh = load("res://assets/ruins/statue_mesh.res")
	if st_mesh != null:
		var sab := st_mesh.get_aabb()
		for sp in [[TOWER_POS + Vector2(6.5, 13.0), -0.5, 2.8], [Vector2(5.2, 68.0), -1.1, 2.5]]:
			var p: Vector2 = sp[0]
			var scl: float = float(sp[2])
			var smi := MeshInstance3D.new()
			smi.name = "FallenStatue"
			smi.mesh = st_mesh
			smi.scale = Vector3.ONE * scl
			smi.rotation.y = float(sp[1])
			smi.position = Vector3(p.x, height(p.x, p.y) - sab.position.y * scl - 0.14, p.y)
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(smi)
			obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.3, 1.0, 1.8, Layers.WORLD)

## Fully enterable storm-damaged Abandoned Keep Hall right off the main Ruins road (west side, facing East toward the road).
## Features solid wall-by-wall stone masonry with open doorways & broken arched windows, ajar weathered wooden doors,
## broken/warped banquet tables, spoilt & overturned wooden chairs, damp flagstone floors with rain puddles & blown-in
## dead leaves, collapsed timber roof rafters, cold hearth, and tattered wall banners that survived the rains and storms.
func _build_abandoned_hall() -> void:
	var hall := Node3D.new()
	hall.name = "AbandonedHall"
	var floor_y: float = height(HALL_POS.x, HALL_POS.y)
	hall.position = Vector3(HALL_POS.x, floor_y, HALL_POS.y)
	add_child(hall)

	# Local coordinates inside hall:
	#   X: -8.0 (West back wall) .. +8.0 (East front facade facing road!)
	#   Z: -6.0 (North wall)     .. +6.0 (South wall)
	#   Inner stone partition at X = -2.8 with a wide open chamber doorway (Z: -1.35..+1.35)
	#   Main front entrance doorway at X = +8.0 (Z: -1.75..+1.75, height 3.5m)
	var stone_mat: Material = load("res://materials/stone.tres")
	var dark_stone: Material = stone_mat.duplicate()
	if dark_stone is StandardMaterial3D:
		(dark_stone as StandardMaterial3D).albedo_color = Color(0.58, 0.56, 0.53)
		(dark_stone as StandardMaterial3D).roughness = 0.96
	var floor_mat: Material = load("res://materials/cobble.tres")
	var timber_mat: Material = load("res://materials/bark.tres")
	var slate_mat: Material = stone_mat.duplicate()
	if slate_mat is StandardMaterial3D:
		(slate_mat as StandardMaterial3D).albedo_color = Color(0.38, 0.40, 0.44)
		(slate_mat as StandardMaterial3D).roughness = 0.88
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.05, 0.07, 0.09, 0.48)
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.05
	puddle_mat.metallic = 0.35
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.28, 0.09, 0.08)
	banner_mat.roughness = 0.95
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Helper to add a solid architectural stone block (visual + optional static collision)
	var add_block := func(pos: Vector3, sz: Vector3, mat: Material, solid := true, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.rotation = rot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hall.add_child(mi)
		if solid:
			var sh := BoxShape3D.new()
			sh.size = sz
			var xf := Transform3D(Basis.from_euler(rot), hall.position + pos)
			obstacles.add_static(sh, xf, Layers.WORLD)
		return mi

	# 1. Flagstone floor + cobblestone courtyard approach connecting directly to the main Ruins road (+X)
	var floor_mi := MeshInstance3D.new()
	var floor_bm := BoxMesh.new()
	floor_bm.size = Vector3(16.6, 0.22, 12.6)
	floor_mi.mesh = floor_bm
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0.0, -0.06, 0.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(floor_mi)

	var path_mi := MeshInstance3D.new()
	var path_bm := BoxMesh.new()
	path_bm.size = Vector3(11.0, 0.14, 4.4)
	path_mi.mesh = path_bm
	path_mi.material_override = floor_mat
	path_mi.position = Vector3(13.2, -0.04, 0.0)
	path_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(path_mi)

	# 2. East Front Facade (X = +8.0): wide 3.5m open entrance doorway (Z: -1.75..+1.75) + flanking window walls
	var wall_t := 0.72
	var wall_h := 5.2
	# South & North front wall piers with open storm-shattered windows (y: 1.5..3.4)
	for s_z: float in [-1.0, 1.0]:
		# Solid lower sill below window (Z: 1.75..6.0 -> center 3.875, width 4.25)
		add_block.call(Vector3(8.0, 0.75, s_z * 3.875), Vector3(wall_t, 1.5, 4.25), stone_mat, true)
		# Doorway jamb pillar (Z: 1.75..2.75)
		add_block.call(Vector3(8.0, 2.6, s_z * 2.25), Vector3(wall_t + 0.16, 5.2, 1.0), stone_mat, true)
		# Corner pier (Z: 4.95..6.0)
		add_block.call(Vector3(8.0, 2.6, s_z * 5.475), Vector3(wall_t + 0.18, 5.2, 1.05), stone_mat, true)
		# Upper wall header above front window (y: 3.4..5.2)
		add_block.call(Vector3(8.0, 4.3, s_z * 3.85), Vector3(wall_t, 1.8, 2.3), stone_mat, false)
	# Grand stone lintel + crumbling jagged ruin parapet & Meshy stone portal arch framing the entrance!
	add_block.call(Vector3(8.0, 4.45, 0.0), Vector3(wall_t + 0.24, 1.7, 4.6), stone_mat, false)
	for crenel in [
		[Vector3(8.0, 5.65, -4.8), Vector3(0.76, 1.1, 1.7), Vector3(0, 0, 0.04)],
		[Vector3(8.0, 5.40, -2.1), Vector3(0.72, 0.75, 1.4), Vector3(0.05, 0, -0.03)],
		[Vector3(8.0, 5.95, 0.2), Vector3(0.76, 1.45, 1.8), Vector3(-0.04, 0, 0.02)],
		[Vector3(8.0, 5.45, 2.7), Vector3(0.72, 0.85, 1.5), Vector3(0.06, 0, 0.0)],
		[Vector3(8.0, 5.75, 5.1), Vector3(0.76, 1.25, 1.6), Vector3(-0.05, 0, -0.04)],
	]:
		add_block.call(crenel[0], crenel[1], dark_stone, false, crenel[2])
	# Ruined Gothic stone archway framing the front entrance approach
	var hall_arch: Mesh = load("res://assets/ruins/archway_mesh.res")
	if hall_arch != null:
		var hab := hall_arch.get_aabb()
		var hscl := 5.6
		var hami := MeshInstance3D.new()
		hami.mesh = hall_arch
		hami.scale = Vector3.ONE * hscl
		hami.rotation.y = PI * 0.5
		hami.position = Vector3(9.55, -hab.position.y * hscl - 0.12, 0.0)
		hami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hall.add_child(hami)
	# Fallen masonry corner rubble flanking the front entrance
	for rb in [
		[Vector3(8.9, 0.35, -5.6), Vector3(1.1, 0.7, 1.2), Vector3(0.1, 0.4, -0.2)],
		[Vector3(9.4, 0.22, -4.5), Vector3(0.7, 0.45, 0.65), Vector3(-0.2, 1.1, 0.1)],
		[Vector3(8.8, 0.32, 5.5), Vector3(1.0, 0.65, 1.1), Vector3(-0.1, -0.5, 0.15)],
	]:
		add_block.call(rb[0], rb[1], dark_stone, false, rb[2])

	# 3. North & South Long Side Walls (Z = -6.0 and Z = +6.0) with tall broken window openings & solid buttresses
	for s_z: float in [-1.0, 1.0]:
		var wz: float = s_z * 6.0
		# Continuous solid lower masonry wall (height 1.45m, full 16m length)
		add_block.call(Vector3(0.0, 0.725, wz), Vector3(16.0, 1.45, wall_t), stone_mat, true)
		# Solid stone piers spaced along the length leaving 3 tall shattered windows on each side
		for px: float in [-7.6, -2.8, 2.4, 7.6]:
			add_block.call(Vector3(px, 2.65, wz), Vector3(1.15, 5.3, wall_t + 0.18), stone_mat, true)
		# Crumbling upper wall beam (partial—broken open near the east storm breach on south side)
		add_block.call(Vector3(-5.2, 4.45, wz), Vector3(5.2, 1.5, wall_t), stone_mat, false)
		add_block.call(Vector3(-0.2, 4.35, wz), Vector3(4.8, 1.3, wall_t), stone_mat, false)
		if s_z < 0.0:
			add_block.call(Vector3(5.0, 4.25, wz), Vector3(4.6, 1.2, wall_t), stone_mat, false)

	# 4. West Back Wall (X = -8.0): solid stone with one narrow high slit window
	add_block.call(Vector3(-8.0, 0.95, 0.0), Vector3(wall_t, 1.9, 12.2), stone_mat, true)
	add_block.call(Vector3(-8.0, 3.6, -3.5), Vector3(wall_t, 3.6, 5.0), stone_mat, true)
	add_block.call(Vector3(-8.0, 3.6, 3.5), Vector3(wall_t, 3.6, 5.0), stone_mat, true)
	add_block.call(Vector3(-8.0, 4.85, 0.0), Vector3(wall_t, 1.1, 2.4), stone_mat, false)

	# 5. Inner Stone Partition Wall (X = -2.8) separating the Main Banquet Hall from the West Study Chamber,
	#    with a wide open 2.7m interior doorway (Z: -1.35..+1.35)!
	for s_z: float in [-1.0, 1.0]:
		add_block.call(Vector3(-2.8, 2.4, s_z * 3.65), Vector3(0.55, 4.8, 4.6), dark_stone, true)
	add_block.call(Vector3(-2.8, 4.15, 0.0), Vector3(0.60, 1.3, 3.0), dark_stone, false)

	# 6. Cold Ruined Stone Hearth / Fireplace along the North Wall (X = 2.4, Z = -5.3)
	add_block.call(Vector3(1.15, 1.25, -5.25), Vector3(0.55, 2.5, 1.1), dark_stone, true)
	add_block.call(Vector3(3.65, 1.25, -5.25), Vector3(0.55, 2.5, 1.1), dark_stone, true)
	add_block.call(Vector3(2.4, 2.4, -5.25), Vector3(3.1, 0.45, 1.2), stone_mat, false)
	add_block.call(Vector3(2.4, 4.6, -5.45), Vector3(2.2, 4.1, 0.9), dark_stone, false) # chimney breast

	# 7. Storm-Damaged Roof Rafters & Partial Collapsed Roof (western half sheltered, eastern half ripped open to rain!)
	for rx: float in [-6.8, -4.6, -2.4, -0.2, 2.2, 4.6, 6.8]:
		if rx > 1.5 and rx < 3.0:
			# Snapped sagging timber rafter hanging down from storm damage
			add_block.call(Vector3(rx, 4.25, -2.5), Vector3(0.28, 0.32, 6.2), timber_mat, false, Vector3(deg_to_rad(18.0), 0.0, deg_to_rad(-6.0)))
			add_block.call(Vector3(rx + 0.3, 4.55, 3.2), Vector3(0.26, 0.30, 5.0), timber_mat, false, Vector3(deg_to_rad(-14.0), 0.0, 0.0))
		else:
			add_block.call(Vector3(rx, 5.05, 0.0), Vector3(0.28, 0.32, 12.2), timber_mat, false)
	# Partial mossy slate roof deck covering the western study & half of main hall (eastern skylight open!)
	add_block.call(Vector3(-4.8, 5.45, -2.8), Vector3(6.8, 0.20, 6.6), slate_mat, false, Vector3(deg_to_rad(-10.0), 0.0, 0.0))
	add_block.call(Vector3(-4.8, 5.45, 2.8), Vector3(6.8, 0.20, 6.6), slate_mat, false, Vector3(deg_to_rad(10.0), 0.0, 0.0))
	add_block.call(Vector3(0.6, 5.38, -3.2), Vector3(4.2, 0.18, 5.6), slate_mat, false, Vector3(deg_to_rad(-10.0), 0.0, deg_to_rad(4.0)))

	# 8. Organic Rainwater Puddles & Wind-Blown Leaf-Shaped Dead Leaves on the Storm-Swept Flagstone Floor
	var puddle_mesh := CylinderMesh.new()
	puddle_mesh.top_radius = 1.0
	puddle_mesh.bottom_radius = 1.05
	puddle_mesh.height = 0.014
	puddle_mesh.radial_segments = 14
	puddle_mesh.rings = 1
	for pd in [
		[Vector3(4.4, 0.055, 0.3), Vector3(1.55, 1.0, 1.15), 0.25],
		[Vector3(1.8, 0.055, 2.7), Vector3(1.30, 1.0, 0.92), -0.45],
		[Vector3(6.6, 0.055, -0.4), Vector3(1.10, 1.0, 0.82), 0.6],
		[Vector3(-0.6, 0.055, -1.8), Vector3(0.95, 1.0, 0.72), -0.2],
	]:
		var pmi := MeshInstance3D.new()
		pmi.mesh = puddle_mesh
		pmi.material_override = puddle_mat
		pmi.position = pd[0]
		pmi.scale = pd[1]
		pmi.rotation.y = float(pd[2])
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.add_child(pmi)

	# Wind-blown autumn dead leaves (pointed diamond leaf silhouette, varied muted autumn tints!)
	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaf_st.set_normal(Vector3.UP)
	leaf_st.add_vertex(Vector3(0.0, 0.0, -0.095))
	leaf_st.add_vertex(Vector3(0.052, 0.008, 0.0))
	leaf_st.add_vertex(Vector3(0.0, 0.0, 0.095))
	leaf_st.add_vertex(Vector3(0.0, 0.0, -0.095))
	leaf_st.add_vertex(Vector3(0.0, 0.0, 0.095))
	leaf_st.add_vertex(Vector3(-0.052, 0.008, 0.0))
	var leaf_mesh := leaf_st.commit()
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.24, 0.14, 0.07)
	leaf_mat.roughness = 0.96
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.mesh = leaf_mesh
	lmm.instance_count = 180
	var lrng := RandomNumberGenerator.new()
	lrng.seed = SEED + 88
	for li in 180:
		var lx := lrng.randf_range(-7.0, 9.5)
		var lz := lrng.randf_range(-5.2, 5.2)
		var ly := 0.064 + lrng.randf_range(0.0, 0.012)
		var ls := lrng.randf_range(0.75, 1.55)
		var lb := Basis(Vector3.UP, lrng.randf() * TAU) * Basis(Vector3.RIGHT, lrng.randf_range(-0.18, 0.18))
		lmm.set_instance_transform(li, Transform3D(lb.scaled(Vector3.ONE * ls), Vector3(lx, ly, lz)))
	var lmmi := MultiMeshInstance3D.new()
	lmmi.multimesh = lmm
	lmmi.material_override = leaf_mat
	lmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(lmmi)

	# Tattered swallowtail dark-crimson banners hanging weathered along the inner stone walls
	var ban_st := SurfaceTool.new()
	ban_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ban_st.set_normal(Vector3.BACK)
	# Top-left, top-right, bottom-left tip, center notch, bottom-right tip (ragged medieval swallowtail!)
	var b_tl := Vector3(-0.50, 1.15, 0.0)
	var b_tr := Vector3(0.50, 1.15, 0.0)
	var b_bl := Vector3(-0.46, -1.15, 0.03)
	var b_mid := Vector3(0.02, -0.58, -0.02)
	var b_br := Vector3(0.45, -1.02, 0.04)
	for tri in [[b_tl, b_tr, b_mid], [b_tl, b_mid, b_bl], [b_tr, b_br, b_mid]]:
		for v: Vector3 in tri:
			ban_st.add_vertex(v)
	var ban_mesh := ban_st.commit()
	for bp in [
		[Vector3(-7.52, 3.2, -3.1), PI * 0.5],
		[Vector3(-7.52, 3.2, 3.1), PI * 0.5],
		[Vector3(-0.2, 3.3, -5.52), 0.0],
		[Vector3(5.0, 3.3, -5.52), 0.0],
	]:
		var bmi := MeshInstance3D.new()
		bmi.mesh = ban_mesh
		bmi.material_override = banner_mat
		bmi.position = bp[0]
		bmi.rotation = Vector3(deg_to_rad(2.0), float(bp[1]), deg_to_rad(lrng.randf_range(-4.0, 4.0)))
		hall.add_child(bmi)

	# 9. Meshy Weathered Wooden Doors (door_mesh.res) — hanging ajar & storm-battered at both doorways!
	var door_mesh: Mesh = load("res://assets/ruins/door_mesh.res")
	if door_mesh != null:
		# Main entrance double doors (X = +8.0, hinges at Z = -1.72 and Z = +1.72), swung WIDE open inward so player walks right in!
		var place_door := func(hinge_pos: Vector3, leaf_dir_z: float, swing_deg: float, tilt_deg: float) -> void:
			var pivot := Node3D.new()
			pivot.position = hinge_pos
			pivot.rotation = Vector3(deg_to_rad(tilt_deg), deg_to_rad(swing_deg), 0.0)
			hall.add_child(pivot)
			var dmi := MeshInstance3D.new()
			dmi.mesh = door_mesh
			# door_mesh local width is X (1.0), height is Y (1.0), thickness is Z (0.166)
			dmi.scale = Vector3(1.58, 2.85, 1.35)
			# Rotate 90 deg around Y so the door face spans along Z when closed, offset half-width from hinge
			dmi.rotation.y = PI * 0.5
			dmi.position = Vector3(0.0, 1.44, leaf_dir_z * 0.79)
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			pivot.add_child(dmi)
			var dsh := BoxShape3D.new()
			dsh.size = Vector3(0.24, 2.85, 1.52)
			var dxf := Transform3D(pivot.basis, hall.position + pivot.position + pivot.basis * Vector3(0.0, 1.44, leaf_dir_z * 0.79))
			obstacles.add_static(dsh, dxf, Layers.WORLD)
		# North leaf swung half-open inward (+55 deg); South leaf storm-wrenched wide ajar (-78 deg) with crooked tilt
		place_door.call(Vector3(7.95, 0.04, -1.72), 1.0, 58.0, 2.0)
		place_door.call(Vector3(7.95, 0.04, 1.72), -1.0, -76.0, -5.5)
		# Interior partition door (X = -2.8) swung open into the back study chamber so player walks cleanly through
		place_door.call(Vector3(-2.8, 0.04, -1.32), 1.0, 68.0, 3.0)

	# 10. Meshy Broken / Warped Wooden Banquet Tables (table_mesh.res)
	var table_mesh: Mesh = load("res://assets/ruins/table_mesh.res")
	if table_mesh != null:
		# Main hall banquet table (upright, slightly crooked from years of storms), overturned barricade table, & study desk
		for td in [
			# [pos, scale, rot_deg, solid_box]
			[Vector3(1.8, 0.44, -1.4), Vector3(2.9, 1.58, 1.35), Vector3(0.0, 8.0, 1.5), Vector3(2.8, 0.85, 1.3)],
			[Vector3(2.6, 0.58, 3.4), Vector3(2.4, 1.50, 1.25), Vector3(68.0, -24.0, 6.0), Vector3(2.3, 1.1, 0.9)],
			[Vector3(-5.6, 0.43, -2.4), Vector3(2.0, 1.52, 1.15), Vector3(0.0, 92.0, -2.0), Vector3(1.15, 0.82, 2.0)],
		]:
			var tmi := MeshInstance3D.new()
			tmi.mesh = table_mesh
			tmi.position = td[0]
			tmi.scale = td[1]
			var rd: Vector3 = td[2]
			tmi.rotation = Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))
			tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			hall.add_child(tmi)
			var tsh := BoxShape3D.new()
			tsh.size = td[3]
			var txf := Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(rd.y), 0.0)), hall.position + Vector3((td[0] as Vector3).x, 0.45, (td[0] as Vector3).z))
			obstacles.add_static(tsh, txf, Layers.LOW)

	# 11. Meshy Spoilt / Broken Wooden Chairs (chair_mesh.res) — upright, pushed crooked, and toppled by storms!
	var chair_mesh: Mesh = load("res://assets/ruins/chair_mesh.res")
	if chair_mesh != null:
		for cd in [
			# Around main banquet table (upright & pushed askew)
			[Vector3(0.9, 0.54, -2.55), Vector3(0.0, 18.0, 0.0)],
			[Vector3(2.5, 0.54, -2.65), Vector3(0.0, -14.0, 0.0)],
			[Vector3(1.2, 0.54, -0.25), Vector3(0.0, 165.0, 0.0)],
			# Fallen/overturned spoilt chairs knocked down across the damp flagstones
			[Vector3(3.4, 0.36, -0.6), Vector3(84.0, 42.0, 10.0)],
			[Vector3(4.8, 0.36, 2.1), Vector3(-82.0, -58.0, -8.0)],
			[Vector3(0.4, 0.36, 3.2), Vector3(86.0, 125.0, 0.0)],
			# Inside the back study chamber (one upright behind desk, one fallen near west wall)
			[Vector3(-6.6, 0.54, -2.2), Vector3(0.0, 82.0, 0.0)],
			[Vector3(-5.2, 0.36, 2.7), Vector3(82.0, -35.0, 14.0)],
		]:
			var cmi := MeshInstance3D.new()
			cmi.mesh = chair_mesh
			cmi.position = cd[0]
			cmi.scale = Vector3.ONE * 1.06
			var rd: Vector3 = cd[1]
			cmi.rotation = Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			hall.add_child(cmi)

	# 12. Subtle atmospheric interior fill lighting (moonlight through broken roof + dim warm hearth ember glow)
	#     so every weathered door, spoilt chair, broken table, and rain puddle reads clearly day & night!
	var moon_fill := OmniLight3D.new()
	moon_fill.position = Vector3(3.2, 4.4, 0.0)
	moon_fill.light_color = Color(0.82, 0.88, 1.0)
	moon_fill.light_energy = 2.35
	moon_fill.omni_range = 16.0
	moon_fill.shadow_enabled = false
	hall.add_child(moon_fill)

	var warm_fill := OmniLight3D.new()
	warm_fill.position = Vector3(-4.2, 3.2, 0.0)
	warm_fill.light_color = Color(1.0, 0.78, 0.52)
	warm_fill.light_energy = 1.85
	warm_fill.omni_range = 13.5
	warm_fill.shadow_enabled = false
	hall.add_child(warm_fill)

	print("[ruins] built enterable AbandonedHall at ", HALL_POS)

func _plan_houses() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 1
	var spots := [[0.12, 1], [0.22, -1], [0.38, 1], [0.47, -1], [0.62, 1], [0.7, -1], [0.82, 1]]
	for s in spots:
		var i := int(s[0] * (road.size() - 1))
		var fwd := (road[mini(i + 2, road.size() - 1)] - road[maxi(i - 2, 0)]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * float(s[1])
		var p: Vector2 = road[i] + side * rng.randf_range(11.0, 14.0)
		if p.distance_to(HALL_POS) < 20.0: continue
		_house_plan.append([p, atan2(side.x, side.y) + rng.randf_range(-0.3, 0.3), HOUSE_SCALE * rng.randf_range(0.9, 1.1)])
	for p: Vector2 in [Vector2(-38, 20), Vector2(36, -18)]:
		_house_plan.append([p, rng.randf() * TAU, HOUSE_SCALE])
	for h in _house_plan: flat_zones.append([h[0], 8.0])

func _build_houses() -> void:
	for h in _house_plan:
		_place_model("res://assets/ruins/house.glb", h[0], h[1], h[2])

## Broken walls: a ring around the plaza (gaps for the road and two side breaches) and street walls along the road.
func _build_walls() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 2
	var seg := 4.0 * WALL_SCALE
	# plaza ring
	var ring_r := PLAZA_R + 9.0
	var n := int(TAU * ring_r / seg)
	for i in n:
		var a := TAU * (i + 0.5) / n
		var p := TOWER_POS + Vector2(cos(a), sin(a)) * ring_r
		var deg := fposmod(rad_to_deg(a), 360.0)
		if absf(deg - 90.0) < 14.0: continue           # road gap (south)
		if absf(deg - 200.0) < 9.0 or absf(deg - 335.0) < 9.0: continue  # breaches
		if rng.randf() < 0.18: continue                 # collapsed sections
		_wall_piece(p, -a + PI * 0.5, rng)
	# street walls along the road, broken often
	for i in range(8, road.size() - 30, 5):
		for side_s: float in [-1.0, 1.0]:
			if rng.randf() < 0.45: continue
			var fwd := (road[mini(i + 2, road.size() - 1)] - road[maxi(i - 2, 0)]).normalized()
			var p := road[i] + Vector2(-fwd.y, fwd.x) * side_s * 6.5
			if p.distance_to(HALL_POS) < 19.0: continue
			if obstacles.is_blocked(p, 2.0): continue
			_wall_piece(p, atan2(fwd.x, fwd.y) + PI * 0.5, rng)

func _wall_piece(p: Vector2, yaw: float, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.3:
		# low rubble wall: jumpable, blocks sight only when she crouches behind it
		var lw := MeshInstance3D.new(); var bm := BoxMesh.new()
		bm.size = Vector3(3.6, 0.55, 0.7)
		lw.mesh = bm; lw.material_override = load("res://materials/stone.tres")
		var xf := Transform3D(Basis(Vector3.UP, yaw), ground_point(p) + Vector3(0, 0.22, 0))
		lw.transform = xf
		add_child(lw)
		var sh := BoxShape3D.new(); sh.size = bm.size
		obstacles.add_static(sh, xf, Layers.LOW)
		return
	_place_model("res://assets/ruins/wall.glb", p, yaw, WALL_SCALE * rng.randf_range(2.0, 2.3))

# ---------- dead trees (one kind, two detail levels) ----------
func _build_trees() -> void:
	var sc: Node3D = (load("res://scenes/props/tree_dead.tscn") as PackedScene).instantiate()
	var model: Node3D = sc.get_node("model")
	var mesh: Mesh = (model.get_node("Mesh_0") as MeshInstance3D).mesh
	var off: Transform3D = model.transform
	sc.free()
	var low := _decimate(mesh, 1500)
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 5
	var xfs: Array = []
	var cell := 9.0
	var cells := int(EXT * 2 / cell)
	for gz in cells:
		for gx in cells:
			var p := Vector2(-EXT + (gx + 0.5) * cell + rng.randf_range(-3, 3), -EXT + (gz + 0.5) * cell + rng.randf_range(-3, 3))
			var s := rng.randf_range(0.8, 1.3)
			if rng.randf() < 0.35: continue
			if _road_dist(p.x, p.y) < ROAD_W + 3.0 or p.distance_to(TOWER_POS) < PLAZA_R + 12.0 or p.distance_to(ENTRANCE) < 8.0 or p.distance_to(HALL_POS) < 16.5: continue
			if obstacles.is_blocked(p, 2.0): continue
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, height(p.x, p.y) - 0.2, p.y)) * off)
			if absf(p.x) < HALF + 4 and absf(p.y) < HALF + 4:
				var gy := height(p.x, p.y)
				# Solid lower root flare + tall upper trunk so she can hide behind dead trees, never clip through them
				obstacles.add_cylinder(p.x, p.y, gy - 0.5, 0.90 * s, 1.15, Layers.WORLD, 0.55 * s)
				obstacles.add_cylinder(p.x, p.y, gy - 0.5, 0.72 * s, 9.0, Layers.WORLD, 0.55 * s)
	var mat: Material = load("res://materials/deadwood.tres")
	var buckets := {}
	for xf in xfs:
		var k := Vector2i(int(floor(xf.origin.x / 30.0)), int(floor(xf.origin.z / 30.0)))
		if not buckets.has(k): buckets[k] = []
		buckets[k].append(xf)
	for k in buckets:
		for lvl in 2:
			var arr: Array = buckets[k]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh if lvl == 0 else low
			mm.instance_count = arr.size()
			for i in arr.size(): mm.set_instance_transform(i, arr[i])
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_begin = 0.0 if lvl == 0 else 28.0
			mmi.visibility_range_end = 28.0 if lvl == 0 else 70.0
			mmi.layers = 4  # trees: skipped by lantern lights
			add_child(mmi)
	print("[ruins] dead trees: ", xfs.size())

func _decimate(mesh: Mesh, tris: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.index()
	var idx: PackedInt32Array = st.generate_lod(25.0, tris * 3)
	var arrays := st.commit_to_arrays()
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

# ---------- rubble ----------
func _build_rubble() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 6
	var stone: Material = load("res://materials/stone.tres")
	var mm_xf: Array = []
	for n in 260:
		var p := Vector2(rng.randf_range(-HALF + 3, HALF - 3), rng.randf_range(-HALF + 3, HALF - 3))
		if n < 120: p = TOWER_POS + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30))  # denser near the tower
		if _road_dist(p.x, p.y) < ROAD_W + 0.5 or p.distance_to(TOWER_POS) < 7.0 or p.distance_to(HALL_POS) < 15.0: continue
		var r := rng.randf_range(0.25, 0.9)
		mm_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * rng.randf_range(0.5, 0.9), r * rng.randf_range(0.7, 1.2))), ground_point(p) + Vector3(0, r * 0.2, 0)))
		if r > 0.45:
			obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.3, r * 0.8, r * 0.7 + 0.3, Layers.LOW)
	var rock := SphereMesh.new(); rock.radius = 0.8; rock.height = 1.0; rock.radial_segments = 6; rock.rings = 3
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = rock
	mm.instance_count = mm_xf.size()
	for i in mm_xf.size(): mm.set_instance_transform(i, mm_xf[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = stone; mmi.name = "Rubble"
	add_child(mmi)

# ---------- tall grass (crouch concealment) ----------
func _build_grass() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 7
	var centres := [Vector2(-14, -30), Vector2(16, -38), Vector2(-20, -70), Vector2(18, -72), Vector2(-10, 8), Vector2(12, 30)]
	var clump := _grass_clump()
	var xfs: Array = []
	for c in centres:
		var r := rng.randf_range(5.0, 7.5)
		grass_patches.append([c, r])
		var count := int(PI * r * r * 1.6)
		for i in count:
			var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * r
			var p: Vector2 = c + Vector2(cos(a), sin(a)) * d
			if obstacles.is_blocked(p, 0.3): continue
			var s := rng.randf_range(0.8, 1.25)
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s)), ground_point(p)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = clump
	mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.name = "TallGrass"
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 1.0
	mmi.material_override = m
	add_child(mmi)

## A clump of eight thin, bent blades (no texture needed).
func _grass_clump() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	for b in 8:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.25)
		var lean := Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * rng.randf_range(0.15, 0.4)
		var hgt := rng.randf_range(0.8, 1.3)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.05
		var tip := base + lean + Vector3(0, hgt, 0)
		st.set_color(Color(0.1, 0.11, 0.07)); st.add_vertex(base - side)
		st.set_color(Color(0.1, 0.11, 0.07)); st.add_vertex(base + side)
		st.set_color(Color(0.24, 0.25, 0.15)); st.add_vertex(tip)
	st.generate_normals()
	return st.commit()

func _build_bounds() -> void:
	var body := StaticBody3D.new(); body.name = "Bounds"
	body.collision_layer = Layers.WORLD
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
		b.size = Vector3(2 if d.x != 0 else HALF * 2, 60, 2 if d.z != 0 else HALF * 2)
		cs.shape = b; cs.position = d * (HALF + 1) + Vector3(0, 20, 0)
		body.add_child(cs)
	add_child(body)
	# far ground so the fog has something to swallow
	var far := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(900, 900); far.mesh = pm
	far.position = Vector3(0, -2.0, 0)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.05, 0.05, 0.05)
	far.material_override = fm; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
