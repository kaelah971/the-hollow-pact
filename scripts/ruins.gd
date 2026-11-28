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
	_plan_houses()
	TerrainBuilder.build(self, EXT, GRID, 14, height, _ground_color, load("res://materials/ruins_ground.tres"))
	_build_road_mesh()
	_build_tower()
	_build_houses()
	_build_walls()
	_build_trees()
	_build_rubble()
	_build_grass()
	_build_bounds()
	obstacles.build_nav(Vector2(-HALF, -HALF), Vector2(HALF, HALF), 0.45)
	# the tower doorway (south side): keep a clear walkway from outside to the pedestal
	obstacles.carve(TOWER_POS + Vector2(-0.9, 1.2), TOWER_POS + Vector2(0.9, 8.0))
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

func _plan_houses() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 1
	var spots := [[0.12, 1], [0.22, -1], [0.38, 1], [0.47, -1], [0.62, 1], [0.7, -1], [0.82, 1]]
	for s in spots:
		var i := int(s[0] * (road.size() - 1))
		var fwd := (road[mini(i + 2, road.size() - 1)] - road[maxi(i - 2, 0)]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * float(s[1])
		var p: Vector2 = road[i] + side * rng.randf_range(11.0, 14.0)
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
			if _road_dist(p.x, p.y) < ROAD_W + 3.0 or p.distance_to(TOWER_POS) < PLAZA_R + 12.0 or p.distance_to(ENTRANCE) < 8.0: continue
			if obstacles.is_blocked(p, 2.0): continue
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, height(p.x, p.y) - 0.2, p.y)) * off)
			if absf(p.x) < HALF + 4 and absf(p.y) < HALF + 4:
				obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.5, 0.45 * s, 9.0, Layers.WORLD)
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
		if _road_dist(p.x, p.y) < ROAD_W + 0.5 or p.distance_to(TOWER_POS) < 7.0: continue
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
