extends Node3D
## Builds the fixed (seeded) haunted forest: terrain, winding trail, dense chunked tree MultiMeshes,
## altar clearing and the castle on the skyline. Everything is deterministic so the map never changes.

const HALF := 150.0            # playable half-size (300 x 300 m)
const EXT := 175.0             # visual extent beyond the walls
const GRID := 2.5              # terrain vertex spacing
const CHUNK := 25.0
const CELL := 4.6              # tree grid cell -> trunks ~3-6 m apart after jitter
const TRAIL_W := 1.4           # trail half-width
const NEAR_RANGE := 26.0       # full-detail tree distance (chunk centre)
const MID_RANGE := 45.0        # 1900-tri trees out to here
const FAR_RANGE := 68.0        # 600-tri trees out to here (fog hides the rest)
const SEED := 1666

const TRAIL_POINTS := [
	Vector2(0, 132), Vector2(-6, 112), Vector2(-16, 96), Vector2(-4, 78), Vector2(18, 62), Vector2(24, 44),
	Vector2(10, 26), Vector2(-14, 12), Vector2(-30, -6), Vector2(-26, -28), Vector2(-6, -44), Vector2(16, -58),
	Vector2(22, -78), Vector2(10, -96), Vector2(4, -104)]
const ALTAR_POS := Vector2(4, -116)
const CLEARING_R := 15.0
const SPAWN := Vector2(0, 128)

var noise := FastNoiseLite.new()
var trail: PackedVector2Array            # dense samples along the trail (~1 m)
var _mask: PackedFloat32Array            # distance-to-trail grid (1 m cells, clamped)
var _mask_n := 0

func _ready() -> void:
	noise.seed = SEED
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	_build_trail()
	_build_terrain()
	_build_trail_mesh()
	_build_trees()
	_build_props()
	_build_walls()

# ---------- queries ----------
func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 3.2
	var t := clampf(_trail_dist(x, z) / 6.0, 0.0, 1.0)  # flatten the trail a little
	var c := clampf((Vector2(x, z).distance_to(ALTAR_POS) - 10.0) / 10.0, 0.0, 1.0)
	var flat := noise.get_noise_2d(ALTAR_POS.x, ALTAR_POS.y) * 3.2
	return lerpf(flat, lerpf(h * 0.6, h, t), c)

func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, height(p.x, p.y), p.y)

func _trail_dist(x: float, z: float) -> float:
	var ix := int(floor(x + EXT)); var iz := int(floor(z + EXT))
	if ix < 0 or iz < 0 or ix >= _mask_n or iz >= _mask_n: return 99.0
	return _mask[iz * _mask_n + ix]

# ---------- trail ----------
func _build_trail() -> void:
	var pts: Array = TRAIL_POINTS.duplicate()
	pts.push_front(pts[0]); pts.push_back(pts[-1])
	trail = PackedVector2Array()
	for i in range(1, pts.size() - 2):
		var p0: Vector2 = pts[i - 1]; var p1: Vector2 = pts[i]; var p2: Vector2 = pts[i + 1]; var p3: Vector2 = pts[i + 2]
		var steps := int(ceil(p1.distance_to(p2)))
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t; var t3 := t2 * t
			trail.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	trail.append(pts[-2])
	# stamp distance mask (1 m cells, radius 10)
	_mask_n = int(EXT * 2)
	_mask = PackedFloat32Array(); _mask.resize(_mask_n * _mask_n); _mask.fill(99.0)
	for p in trail:
		var cx := int(floor(p.x + EXT)); var cz := int(floor(p.y + EXT))
		for dz in range(-10, 11):
			for dx in range(-10, 11):
				var ix := cx + dx; var iz := cz + dz
				if ix < 0 or iz < 0 or ix >= _mask_n or iz >= _mask_n: continue
				var d := Vector2(ix + 0.5 - EXT, iz + 0.5 - EXT).distance_to(p)
				var k := iz * _mask_n + ix
				if d < _mask[k]: _mask[k] = d

# ---------- terrain ----------
func _build_terrain() -> void:
	var n := int(EXT * 2 / GRID) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights := PackedFloat32Array(); heights.resize(n * n)
	for iz in n:
		for ix in n:
			var x := -EXT + ix * GRID; var z := -EXT + iz * GRID
			var h := height(x, z)
			heights[iz * n + ix] = h
			var td := _trail_dist(x, z)
			var dirt := 1.0 - clampf((td - TRAIL_W) / 2.5, 0.0, 1.0)
			var clear := 1.0 - clampf((Vector2(x, z).distance_to(ALTAR_POS) - 8.0) / 8.0, 0.0, 1.0)
			var moss := Color(0.16, 0.19, 0.12).lerp(Color(0.11, 0.12, 0.09), noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5)
			var c := moss.lerp(Color(0.24, 0.2, 0.16), max(dirt, clear * 0.6))
			st.set_color(c)
			st.set_uv(Vector2(x, z) * 0.25)
			st.add_vertex(Vector3(x, h, z))
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			st.add_index(a); st.add_index(a + 1); st.add_index(a + n)
			st.add_index(a + 1); st.add_index(a + n + 1); st.add_index(a + n)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = load("res://materials/ground.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new(); body.name = "TerrainBody"
	var shape := HeightMapShape3D.new()
	shape.map_width = n; shape.map_depth = n; shape.map_data = heights
	var cs := CollisionShape3D.new(); cs.shape = shape
	cs.scale = Vector3(GRID, 1, GRID)
	body.add_child(cs); add_child(body)

func _build_trail_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along := 0.0
	for i in trail.size():
		var p := trail[i]
		var fwd := (trail[min(i + 1, trail.size() - 1)] - trail[max(i - 1, 0)]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * TRAIL_W
		if i > 0: along += p.distance_to(trail[i - 1])
		for s in [1.0, -1.0]:
			var q: Vector2 = p + side * s
			st.set_uv(Vector2(s * 0.5 + 0.5, along * 0.3))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x, height(q.x, q.y) + 0.14, q.y))
	var mi := MeshInstance3D.new(); mi.name = "Trail"
	mi.mesh = st.commit()
	mi.material_override = load("res://materials/trail.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------- trees ----------
func _tree_mesh(path: String, mat: String) -> Array:  # [mesh, offset transform, material]
	var sc: Node3D = (load(path) as PackedScene).instantiate()
	var model: Node3D = sc.get_node("model")
	var mi: MeshInstance3D = model.get_node("Mesh_0")
	var res := [mi.mesh, model.transform, load(mat)]
	sc.free()
	return res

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

func _build_trees() -> void:
	var kinds := [_tree_mesh("res://scenes/props/tree_dark_2.tscn", "res://materials/bark.tres"), _tree_mesh("res://scenes/props/tree_dark_1.tscn", "res://materials/bark.tres"), _tree_mesh("res://scenes/props/tree_dead.tscn", "res://materials/deadwood.tres")]
	var radius := [0.55, 0.9, 0.45]
	var rng := RandomNumberGenerator.new(); rng.seed = SEED
	var buckets := {}  # chunk key -> [ [xforms kind0], [kind1], [kind2] ]
	var holder := Node3D.new(); holder.name = "Trees"; add_child(holder)
	var body := StaticBody3D.new(); body.name = "TreeBodies"; holder.add_child(body)
	var cells := int((EXT - 8.0) * 2 / CELL)
	var count := 0
	for gz in cells:
		for gx in cells:
			var x := -EXT + 8.0 + (gx + 0.5) * CELL + rng.randf_range(-1.3, 1.3)
			var z := -EXT + 8.0 + (gz + 0.5) * CELL + rng.randf_range(-1.3, 1.3)
			var r := rng.randf()
			var yaw := rng.randf() * TAU
			var s := rng.randf_range(0.8, 1.25)
			var td := _trail_dist(x, z)
			var ad := Vector2(x, z).distance_to(ALTAR_POS)
			var sd := Vector2(x, z).distance_to(SPAWN)
			if td < TRAIL_W + 2.2 or ad < CLEARING_R or sd < 6.0: continue
			if r < 0.12 and td > 8.0: continue  # a few natural gaps away from the trail
			var kind := 0 if r < 0.55 else (1 if r < 0.72 else 2)
			if kind == 1 and td < 7.0: kind = 0  # the root-spread giant stays off the trail edge
			var key := Vector2i(int((x + EXT) / CHUNK), int((z + EXT) / CHUNK))
			if not buckets.has(key): buckets[key] = [[], [], []]
			var base := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, height(x, z) - 0.15, z))
			buckets[key][kind].append(base * (kinds[kind][1] as Transform3D))
			count += 1
			if absf(x) < HALF + 2 and absf(z) < HALF + 2:
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new(); cyl.radius = radius[kind] * s; cyl.height = 6.0
				cs.shape = cyl; cs.position = Vector3(x, height(x, z) + 3.0, z)
				body.add_child(cs)
	# HLOD: per chunk, a full-detail MultiMesh up close and a decimated one further out.
	var lods := []
	for k in 3: lods.append([kinds[k][0], _decimate(kinds[k][0], 1900), _decimate(kinds[k][0], 600)])
	var ranges := [[0.0, NEAR_RANGE], [NEAR_RANGE, MID_RANGE], [MID_RANGE, FAR_RANGE]]
	for key in buckets:
		for k in 3:
			var arr: Array = buckets[key][k]
			if arr.is_empty(): continue
			for lvl in 3:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = lods[k][lvl]
				mm.instance_count = arr.size()
				for i in arr.size(): mm.set_instance_transform(i, arr[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.material_override = kinds[k][2]
				mmi.visibility_range_begin = ranges[lvl][0]
				mmi.visibility_range_end = ranges[lvl][1]
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.lod_bias = 0.2
				holder.add_child(mmi)
	print("[world] trees: ", count, " chunks: ", buckets.size())

# ---------- props ----------
func _build_props() -> void:
	var altar: Node3D = (load("res://scenes/props/altar.tscn") as PackedScene).instantiate()
	altar.name = "Altar"
	altar.position = ground_point(ALTAR_POS)
	altar.rotation.y = PI * 0.1
	(altar.get_node("model/Mesh_0") as MeshInstance3D).material_override = load("res://materials/stone.tres")
	add_child(altar)
	var ab := StaticBody3D.new(); var acs := CollisionShape3D.new(); var abox := BoxShape3D.new()
	abox.size = Vector3(2.2, 1.3, 1.3); acs.shape = abox; acs.position = Vector3(0, 0.65, 0)
	ab.add_child(acs); altar.add_child(ab)
	# castle silhouette on the northern skyline (outside the playable area, never fogged out)
	var castle: Node3D = (load("res://scenes/props/castle.tscn") as PackedScene).instantiate()
	castle.name = "Castle"
	castle.position = Vector3(70, -4, -340)
	castle.scale = Vector3.ONE * 1.7
	castle.rotation.y = -0.5
	var cmi: MeshInstance3D = castle.get_node("model/Mesh_0")
	cmi.material_override = load("res://materials/castle_silhouette.tres")
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(castle)
	# far ground plane so the skyline castle stands on land, not on sky
	var far := MeshInstance3D.new(); far.name = "FarGround"
	var pm := PlaneMesh.new(); pm.size = Vector2(1400, 1400); far.mesh = pm
	far.position = Vector3(0, -2.5, 0)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.06, 0.065, 0.06); fm.roughness = 1.0
	far.material_override = fm; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)

func _build_walls() -> void:
	var body := StaticBody3D.new(); body.name = "Walls"
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
		b.size = Vector3(2 if d.x != 0 else HALF * 2, 60, 2 if d.z != 0 else HALF * 2)
		cs.shape = b; cs.position = d * (HALF + 1) + Vector3(0, 20, 0)
		body.add_child(cs)
	add_child(body)
