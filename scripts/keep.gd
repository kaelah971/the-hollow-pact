extends Node3D
## The Keep on the ridge: the thieves' stronghold, where the last relic is kept. A walled courtyard with a gate at
## the south, a tall keep at the north, broken houses and a stone dais in the middle with the howling relic on it.
## The thief lord and his men hold it; there are no zombies here - the living are the danger.

const HALF := 80.0
const EXT := 96.0
const GRID := 2.5
const SEED := 5150
const WALL_R := 34.0             # the courtyard wall sits on this square
const GATE_W := 9.0              # the gap in the south wall
const ENTRANCE := Vector2(0, 66)
const TOWER_POS := Vector2(0, -28)
const TOWER_SCALE := 7.5
const HOUSE_SCALE := 4.2
const WALL_SCALE := 2.15
const DAIS_POS := Vector2(0, 2)

var noise := FastNoiseLite.new()
var build_ms := 0
var obstacles: ObstacleField
var flat_zones: Array = []
var _mat_cache := {}
var _shape_cache := {}
var _foot_cache := {}

func _ready() -> void:
	var _t0 := Time.get_ticks_msec()
	noise.seed = SEED
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	obstacles = ObstacleField.new(); obstacles.name = "Obstacles"; add_child(obstacles)
	flat_zones.append([Vector2.ZERO, 40.0])
	flat_zones.append([TOWER_POS, 16.0])
	TerrainBuilder.build(self, EXT, GRID, 14, height, _ground_color, load("res://materials/ruins_ground.tres"))
	_build_approach()
	_build_walls()
	_place_model("res://assets/ruins/tower.glb", TOWER_POS, 0.0, TOWER_SCALE)
	_build_houses()
	_build_dais()
	_build_trees()
	_build_rubble()
	_build_bounds()
	obstacles.build_nav(Vector2(-HALF, -HALF), Vector2(HALF, HALF), 0.45)
	# keep the gate and the walk to the dais clear
	obstacles.carve(Vector2(-GATE_W * 0.4, WALL_R + 2.0), Vector2(GATE_W * 0.4, 6.0))
	obstacles.carve(Vector2(-2.0, WALL_R - 2.0), Vector2(2.0, DAIS_POS.y + 4.0))
	build_ms = Time.get_ticks_msec() - _t0
	print("[world] keep built in %d ms" % build_ms)

# ---------- area interface ----------
func entrance() -> Array:
	return [ground_point(ENTRANCE), 0.0]

func lantern_spots() -> Array:
	return [[Vector2(-5.5, WALL_R + 1.2), 0.6], [Vector2(5.5, WALL_R + 1.2), -0.6],
		[Vector2(-1.5, DAIS_POS.y + 5.0), 0.0], [Vector2(1.5, DAIS_POS.y + 5.0), PI]]

## The howling relic, on the dais in the middle of the courtyard.
func relic_positions() -> Array:
	return [{"id": "howling", "pos": ground_point(DAIS_POS) + Vector3(0, 1.25, 0)}]

## Where the thief lord's men stand when she comes in.
func thief_sites() -> Array:
	return [[Vector2(-14, 10), 1], [Vector2(15, 6), 0], [Vector2(-9, -12), 0], [Vector2(11, -14), 0], [Vector2(0, -6), 2]]

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 1.4 + noise.get_noise_2d(x * 4.0, z * 4.0) * 0.2
	var w := 1.0
	for fz in flat_zones:
		w = minf(w, clampf((Vector2(x, z).distance_to(fz[0]) - fz[1]) / 8.0, 0.0, 1.0))
	var rd := Vector2(x, z).distance_to(Vector2(clampf(x, -6.0, 6.0), clampf(z, 0.0, ENTRANCE.y)))  # the approach is worn flat
	w = minf(w, clampf((rd - 2.0) / 5.0, 0.35, 1.0))
	return h * w

func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, height(p.x, p.y), p.y)

func in_tall_grass(_p: Vector3) -> bool:
	return false

# ---------- building ----------
func _ground_color(x: float, z: float) -> Color:
	var stone := Color(0.19, 0.18, 0.17)
	var dirt := Color(0.24, 0.21, 0.17)
	var d := Vector2(x, z).distance_to(Vector2.ZERO)
	var courtyard := 1.0 - clampf((d - WALL_R) / 6.0, 0.0, 1.0)
	var n := noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5
	var col := Color(0.17, 0.17, 0.14).lerp(Color(0.12, 0.13, 0.1), n)
	col = col.lerp(stone, courtyard * 0.7)
	col = col.lerp(dirt, clampf((6.0 - absf(x)) / 6.0, 0.0, 1.0) * clampf((z - 20.0) / 40.0, 0.0, 1.0) * 0.8)
	return col

## A worn road up to the gate.
func _build_approach() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var z: float = 66.0
	while z > WALL_R + 0.5:
		for s in [1.0, -1.0]:
			var x: float = s * 3.2
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s * 0.5 + 0.5, (66.0 - z) * 0.12))
			st.add_vertex(Vector3(x, height(x, z) + 0.12, z))
		z -= 1.5
	var mi := MeshInstance3D.new()
	mi.name = "Approach"
	mi.mesh = st.commit()
	mi.material_override = load("res://materials/trail.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Four sides of wall with a gate gap in the south one.
func _build_walls() -> void:
	var side_len := WALL_R * 2.0
	var n := 9
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var cx := -WALL_R + side_len * t
		_wall(Vector2(cx, -WALL_R), 0.0)
		if absf(cx) > GATE_W * 0.5:   # leave the gate open
			_wall(Vector2(cx, WALL_R), PI)
		var cz := -WALL_R + side_len * t
		_wall(Vector2(-WALL_R, cz), PI * 0.5)
		_wall(Vector2(WALL_R, cz), -PI * 0.5)

func _build_houses() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 4
	for p in [Vector2(-19, 8), Vector2(18, -4), Vector2(-16, -20)]:
		_place_model("res://assets/ruins/house.glb", p + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5)), rng.randf() * TAU, HOUSE_SCALE * rng.randf_range(0.85, 1.05))

## The stone dais the relic stands on.
func _build_dais() -> void:
	var base: Vector3 = ground_point(DAIS_POS)
	var stone: Material = load("res://materials/stone.tres")
	for i in 3:
		var step := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.2 - i * 0.45; cm.bottom_radius = 2.5 - i * 0.45; cm.height = 0.22; cm.radial_segments = 12
		step.mesh = cm
		step.material_override = stone
		step.position = base + Vector3(0, 0.11 + i * 0.22, 0)
		step.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(step)
	var body := StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0
	var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new(); cyl.radius = 2.4; cyl.height = 0.66
	cs.shape = cyl; cs.position = base + Vector3(0, 0.33, 0)
	body.add_child(cs); add_child(body)

func _build_lanterns() -> void:
	for spot in lantern_spots():
		var lm: Node3D = (load("res://scenes/props/lantern_model.tscn") as PackedScene).instantiate()
		lm.position = ground_point(spot[0]) + Vector3(0, 2.35, 0)
		lm.rotation.y = spot[1]
		add_child(lm)
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 0.05; pm.bottom_radius = 0.07; pm.height = 2.4; pm.radial_segments = 6
		pole.mesh = pm
		var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.16, 0.12, 0.09); wood.roughness = 1.0
		pole.material_override = wood
		pole.position = ground_point(spot[0]) + Vector3(0, 1.2, 0)
		add_child(pole)

func _build_trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 7
	var holder := Node3D.new(); holder.name = "Trees"; add_child(holder)
	var kinds := ["res://scenes/props/tree_dead.tscn", "res://scenes/props/tree_dark_1.tscn"]
	for i in 90:
		var a := rng.randf() * TAU
		var d := rng.randf_range(WALL_R + 6.0, HALF - 4.0)
		var p := Vector2(cos(a), sin(a)) * d
		if absf(p.x) < 12.0 and absf(p.y) > WALL_R: continue          # keep the approach open
		if obstacles.is_blocked(p, 1.2): continue
		var sc: Node3D = (load(kinds[i % 2]) as PackedScene).instantiate()
		var mi: MeshInstance3D = sc.get_node("model/Mesh_0")
		mi.material_override = load("res://materials/bark.tres")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sc)
		sc.position = ground_point(p) - Vector3(0, 0.15, 0)
		sc.rotation.y = rng.randf() * TAU
		sc.scale = Vector3.ONE * rng.randf_range(0.8, 1.15)
		obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.4, 0.8, 8.0, Layers.WORLD)

func _build_rubble() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 9
	var stone: Material = load("res://materials/stone.tres")
	for i in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(4.0, WALL_R - 2.0)
		var p := Vector2(cos(a), sin(a)) * d
		if obstacles.is_blocked(p, 0.8): continue
		if p.distance_to(Vector2(clampf(p.x, -6.0, 6.0), clampf(p.y, 0.0, ENTRANCE.y))) < 7.0: continue   # keep the road clear
		if p.distance_to(DAIS_POS) < 4.0: continue
		var r := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(rng.randf_range(0.3, 1.0), rng.randf_range(0.15, 0.4), rng.randf_range(0.3, 0.9))
		r.mesh = sm; r.material_override = stone
		r.position = ground_point(p) + Vector3(0, 0.1, 0)
		r.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)

func _build_bounds() -> void:
	var body := StaticBody3D.new(); body.name = "Walls"
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
		b.size = Vector3(2 if d.x != 0 else HALF * 2, 60, 2 if d.z != 0 else HALF * 2)
		cs.shape = b; cs.position = d * (HALF + 1) + Vector3(0, 20, 0)
		body.add_child(cs)
	add_child(body)

# ---------- Meshy pieces ----------
## Instances a Meshy GLB with a trimesh collider and footprint circles for monster steering.
func _place_model(path: String, p: Vector2, yaw: float, scale_f: float, layer := Layers.WORLD, collide := true) -> Node3D:
	var root: Node3D = (load(path) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	mi.material_override = _stone_material(path, mi.mesh.surface_get_material(0))
	var aabb := mi.get_aabb()
	var y := height(p.x, p.y) - aabb.position.y * scale_f - 0.15
	root.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_f), Vector3(p.x, y, p.y))
	add_child(root)
	var xf: Transform3D = root.global_transform * mi.transform
	if collide and not _shape_cache.has(path):
		_shape_cache[path] = mi.mesh.create_trimesh_shape()
		_foot_cache[path] = _footprint_local(mi.mesh, aabb.position.y, scale_f)
	obstacles._add_shape(_shape_cache[path], xf, layer)
	for lp in _foot_cache[path]:
		var w: Vector3 = xf * Vector3(lp.x, 0.0, lp.y)
		obstacles._add_circle(w.x, w.z, 0.45)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root

## Meshy exports these with metallicFactor 1 + a metallic map: stone would mirror the sky. Make it matte stone.
func _stone_material(key: String, src: Material) -> Material:
	if _mat_cache.has(key): return _mat_cache[key]
	var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.metallic = 0.0
	m.metallic_texture = null
	m.metallic_specular = 0.2
	m.roughness = 1.0
	m.albedo_color = Color(0.8, 0.8, 0.8)
	_mat_cache[key] = m
	return m

## Mesh-local footprint: cell centres where the mesh has surface 0.25-1.8 m above its base.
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

## A wall segment: the mesh, plus one box collider instead of a trimesh and footprint circles (the Keep has 36 of
## them, and the trimesh work was most of its load time).
func _wall(p: Vector2, yaw: float) -> void:
	_place_model("res://assets/ruins/wall.glb", p, yaw, WALL_SCALE, Layers.WORLD, false)
	var base: Vector3 = ground_point(p)
	var body := StaticBody3D.new(); body.collision_layer = Layers.WORLD; body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(9.0, 2.6, 1.2)
	cs.shape = box
	cs.position = base + Vector3(0, 1.3, 0)
	cs.rotation.y = yaw
	body.add_child(cs); add_child(body)
	obstacles.add_cylinder(p.x, p.y, base.y - 0.3, 4.0, 5.0, Layers.WORLD)
