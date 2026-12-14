extends Node3D
## Builds the fixed (seeded) haunted forest: terrain, winding trail, dense chunked tree MultiMeshes,
## altar clearing and the castle on the skyline. Everything is deterministic so the map never changes.

const HALF := 150.0            # playable half-size (300 x 300 m)
const EXT := 175.0             # visual extent beyond the walls
const GRID := 2.5              # terrain vertex spacing
const CHUNK := 25.0
const CELL := 4.6              # tree grid cell -> trunks ~3-6 m apart after jitter
const TRAIL_W := 1.4           # trail half-width
const NEAR_RANGE := 20.0       # full-detail tree distance (chunk centre)
const MID_RANGE := 38.0        # 1900-tri trees out to here
const FAR_RANGE := 64.0        # 600-tri trees out to here (fog hides the rest)
const SEED := 1666

const TRAIL_POINTS := [
	Vector2(0, 132), Vector2(-6, 112), Vector2(-16, 96), Vector2(-4, 78), Vector2(18, 62), Vector2(24, 44),
	Vector2(10, 26), Vector2(-14, 12), Vector2(-30, -6), Vector2(-26, -28), Vector2(-6, -44), Vector2(16, -58),
	Vector2(22, -78), Vector2(10, -96), Vector2(4, -104)]
const ALTAR_POS := Vector2(4, -116)
const CLEARING_R := 15.0
const SPAWN := Vector2(0, 128)

# ---------- the swamp (western edge of the forest) ----------
const SWAMP_C := Vector2(-80, 26)      # middle of the marsh: the river widens here
const SWAMP_R := 30.0                  # half-size of the marsh flat
const SWAMP_BOWL := 40.0               # the ground sinks over this radius
const POND_R := 11.0                   # the open water in the middle: deep(ish), no reeds
const SWAMP_ENTRY := Vector2(-30, -6)   # where the muddy path leaves the trail
const DEN_POS := Vector2(52, -46)      # the wolves' den in the north-east woods
## The river: a slow channel that comes down out of the northern woods, widens into the marsh and goes on south.
const RIVER := [Vector2(-95, 104), Vector2(-90, 78), Vector2(-84, 52), Vector2(-80, 26), Vector2(-74, 2),
	Vector2(-66, -26), Vector2(-62, -52), Vector2(-70, -78)]
const RIVER_HALF := 3.0               # half-width of the open channel
const RIVER_WIDE := 4.0               # ... where it runs through the marsh
const RIVER_BANK := 10.0              # how far past the water the ground climbs out of it

var noise := FastNoiseLite.new()
var build_ms := 0
var trail: PackedVector2Array            # dense samples along the trail (~1 m)
var _mask: PackedFloat32Array            # distance-to-trail grid (1 m cells, clamped)
var _mask_n := 0
var obstacles: ObstacleField
var trail_logs: Array = []               # [Vector2 centre, yaw] of the logs lying across the trail
var trader_pos := Vector2.ZERO           # the trader's camp, a little way along the trail
var trader_yaw := 0.0
var trader_flat_y := 0.0                 # its terrace height (the camp ground is flattened)
var swamp_floor := 0.0                   # the bottom of the river channel
var water_y := 0.0                       # the surface of the standing water
var river: PackedVector2Array = []       # the river centreline, sampled about a metre apart
var river_bb := Rect2()                  # its bounds, so most of the world skips the distance test
var den_flat_y := 0.0                    # the wolves' den terrace
var grass: MultiMeshInstance3D           # the grass that grows back as relics come home
var _ground_mat: StandardMaterial3D      # the terrain material (tinted by the heal level)
var _grass_mat: StandardMaterial3D

func _ready() -> void:
	var _t0 := Time.get_ticks_msec()
	noise.seed = SEED
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	_build_trail()
	_build_terrain()
	_build_trail_mesh()
	obstacles = ObstacleField.new(); obstacles.name = "Obstacles"; add_child(obstacles)
	_build_trees()
	_build_debris()
	_build_props()
	_build_decay()
	_build_den()
	_build_grass()
	obstacles.build_nav(Vector2(-HALF, -HALF), Vector2(HALF, HALF), 0.45)
	build_ms = Time.get_ticks_msec() - _t0
	print("[world] built in %d ms" % build_ms)
	_build_walls()

# ---------- area interface (used by game.gd) ----------
func entrance() -> Array:
	var f := trail[6] - trail[0]
	return [ground_point(SPAWN), atan2(-f.x, -f.y)]

func altar_position() -> Vector2:
	return ALTAR_POS

## Lanterns along the trail every ~30 m (not too close to the altar), alternating sides, arm over the trail.
func lantern_spots() -> Array:
	var out: Array = []
	var acc := 0.0
	var next := 14.0
	var side := 1.0
	for i in range(1, trail.size() - 1):
		acc += trail[i].distance_to(trail[i - 1])
		if acc < next or trail[i].distance_to(ALTAR_POS) < 30.0: continue
		next += 30.0
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		var off := Vector2(-fwd.y, fwd.x) * (TRAIL_W + 0.9) * side
		side = -side
		out.append([trail[i] + off, atan2(-off.x, -off.y) + PI * 0.5])
	return out

# ---------- queries ----------
func height(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	# the marsh: a wide shallow flat of standing water
	var sd := Vector2(x, z).distance_to(SWAMP_C)
	if sd < SWAMP_BOWL:
		var target := water_y - _marsh_profile(sd)
		var blend := 1.0 - clampf((sd - SWAMP_R) / (SWAMP_BOWL - SWAMP_R), 0.0, 1.0)
		h = lerpf(h, target, smoothstep(0.0, 1.0, blend))
	# and the river cut through it and on past it: a deep channel, banks climbing out either side
	var rd := _river_dist(Vector2(x, z))
	if rd < 900.0:
		var hw := _river_half(Vector2(x, z))
		if rd < hw + RIVER_BANK:
			var t := clampf((rd - hw) / RIVER_BANK, 0.0, 1.0)
			# the channel is deep enough to come up to her thighs in the middle and shallows out to the bank,
			# so wading is a real traversal rather than a puddle: she sinks, she slows, she has to commit
			var depth := lerpf(0.92, 0.03, pow(t, 1.5))
			# the bank still climbs out where it used to: the carve blends back to the terrain faster than
			# the depth falls away, so deepening the channel did not move the waterline up the shore
			h = minf(h, lerpf(water_y - depth, h, pow(t, 0.55)))
	# the trader's camp sits on a small flat terrace so his cart and crates stand level
	var cd := Vector2(x, z).distance_to(trader_pos)
	if cd < 12.0:
		h = lerpf(trader_flat_y, h, clampf((cd - 5.0) / 5.0, 0.0, 1.0))
	# the wolves' den is a worn, stamped-flat clearing
	var dd := Vector2(x, z).distance_to(DEN_POS)
	if dd < 12.0:
		h = lerpf(den_flat_y, h, clampf((dd - 5.0) / 5.0, 0.0, 1.0))
	return h

## How deep the marsh flat is at that distance from its middle: shallow at the reeds, a little deeper in the open.
func _marsh_profile(sd: float) -> float:
	if sd >= SWAMP_R: return 0.0
	var k := 1.0 - sd / SWAMP_R
	return 0.18 + 0.32 * pow(k, 1.3)

## Distance from a point to the river centreline (999 when it is nowhere near).
func _river_dist(p: Vector2) -> float:
	if river.is_empty(): return 999.0
	if not river_bb.has_point(p): return 999.0
	var best := 1e9
	for i in range(1, river.size()):
		var a := river[i - 1]
		var b := river[i]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

## Half-width of the water at that point: narrow in the channel, wide through the marsh.
func _river_half(p: Vector2) -> float:
	var d := p.distance_to(SWAMP_C)
	return lerpf(RIVER_WIDE, RIVER_HALF, clampf((d - 16.0) / 30.0, 0.0, 1.0))

## The river centreline (a dense polyline) for the water mesh and the reeds.
func river_points() -> PackedVector2Array:
	return river

## How deep the water is at that point (0 on dry ground). Everything wading, fishing and pitching tents uses this.
func water_depth(p: Vector3) -> float:
	var v := Vector2(p.x, p.z)
	var rd := _river_dist(v)
	if rd > _river_half(v) + RIVER_BANK and v.distance_to(SWAMP_C) > SWAMP_BOWL: return 0.0
	return maxf(0.0, water_y - height(v.x, v.y))

func in_swamp(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	return v.distance_to(SWAMP_C) < SWAMP_BOWL or _river_dist(v) < _river_half(v) + RIVER_BANK + 6.0

## The open pond in the middle of the swamp (the fishing spot).
func pond_center() -> Vector2:
	return SWAMP_C

func pond_radius() -> float:
	return POND_R

func swamp_center() -> Vector2:
	return SWAMP_C

func swamp_entry() -> Vector2:
	return SWAMP_ENTRY

## Where this area keeps relics: [{"id", "pos": Vector3}] (the tower relic lives in the Ruins, not here).
func relic_positions() -> Array:
	return [{"id": "pond", "pos": Vector3(SWAMP_C.x, water_y + 0.35, SWAMP_C.y)}]

## Where the werewolves come from.
func den_position() -> Vector2:
	return DEN_POS

## 0..1: how much of the land the returned relics have healed (grass, colour, the smell of green).
func set_heal(h: float) -> void:
	h = clampf(h, 0.0, 1.0)
	if grass:
		grass.visible = h > 0.02
		if _grass_mat:
			_grass_mat.albedo_color = Color(0.2, 0.31, 0.13).lerp(Color(0.24, 0.37, 0.15), h)
			_grass_mat.roughness = 1.0 - 0.1 * h
	if _ground_mat:
		_ground_mat.albedo_color = Color(1, 1, 1).lerp(Color(0.86, 1.12, 0.74), h * 0.85)

func _raw_height(x: float, z: float) -> float:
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

## Distance from a point to the muddy path that leaves the trail for the swamp.
func _path_dist(p: Vector2) -> float:
	var a := SWAMP_ENTRY
	var b: Vector2 = SWAMP_C - (SWAMP_C - SWAMP_ENTRY).normalized() * SWAMP_R
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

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
	_choose_trader_camp()
	_choose_swamp()

## The trader's camp: beside the trail, a fifth of the way from the spawn to the altar, on whichever side is
## clearest. It sits well off the path (his lantern is a safe zone at night, and it must not wall off the trail)
## and gets a flat terrace (height()).
func _choose_trader_camp() -> void:
	var i := clampi(int(trail.size() * 0.20), 3, trail.size() - 4)
	var fwd := (trail[i + 1] - trail[i - 1]).normalized()
	var side := Vector2(-fwd.y, fwd.x)
	trader_pos = trail[i] + side * 9.0
	trader_yaw = atan2(-side.x, -side.y)   # the camp faces the trail
	for s in [1.0, -1.0]:
		var q: Vector2 = trail[i] + side * 9.0 * s
		trader_pos = q
		trader_yaw = atan2(-side.x * s, -side.y * s)
		if absf(q.x) < HALF - 8 and absf(q.y) < HALF - 8: break
	trader_flat_y = _raw_height(trader_pos.x, trader_pos.y)

## [Vector2 spot, yaw] of the trader's camp (used by game.gd to place him).
func trader_spot() -> Array:
	return [trader_pos, trader_yaw]

## The swamp bottom and the water line: the marsh sinks a little under the surrounding ground and the river is cut
## a metre deeper through the middle of it.
func _choose_swamp() -> void:
	water_y = _raw_height(SWAMP_C.x, SWAMP_C.y) - 1.55
	swamp_floor = water_y - 0.45
	den_flat_y = _raw_height(DEN_POS.x, DEN_POS.y)
	# sample the centreline about a metre apart, for the water mesh, the distance tests and the reeds
	river = PackedVector2Array()
	for i in range(1, RIVER.size()):
		var a: Vector2 = RIVER[i - 1]
		var b: Vector2 = RIVER[i]
		var steps := int(ceil(a.distance_to(b)))
		for s in steps:
			river.append(a.lerp(b, float(s) / steps))
	river.append(RIVER[RIVER.size() - 1])
	var lo := river[0]
	var hi := river[0]
	for p in river:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	river_bb = Rect2(lo - Vector2(RIVER_WIDE + RIVER_BANK, RIVER_WIDE + RIVER_BANK), (hi - lo) + Vector2(2, 2) * (RIVER_WIDE + RIVER_BANK))

# ---------- terrain ----------
func _build_terrain() -> void:
	_ground_mat = (load("res://materials/ground.tres") as StandardMaterial3D).duplicate() as StandardMaterial3D
	TerrainBuilder.build(self, EXT, GRID, 14, height, _ground_color, _ground_mat)

func _ground_color(x: float, z: float) -> Color:
	var td := _trail_dist(x, z)
	var dirt := 1.0 - clampf((td - TRAIL_W) / 2.5, 0.0, 1.0)
	var clear := 1.0 - clampf((Vector2(x, z).distance_to(ALTAR_POS) - 8.0) / 8.0, 0.0, 1.0)
	var camp := 1.0 - clampf((Vector2(x, z).distance_to(trader_pos) - 3.0) / 4.0, 0.0, 1.0)
	var moss := Color(0.16, 0.19, 0.12).lerp(Color(0.11, 0.12, 0.09), noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5)
	var col := moss.lerp(Color(0.24, 0.2, 0.16), maxf(maxf(dirt, clear * 0.6), camp * 0.8))
	# the swamp: wet black-brown mud, darkest where the water stands
	var sd := Vector2(x, z).distance_to(SWAMP_C)
	var path := 1.0 - clampf((_path_dist(Vector2(x, z)) - 1.4) / 2.0, 0.0, 1.0)
	if path > 0.0: col = col.lerp(Color(0.22, 0.19, 0.14), path * 0.85)
	if sd < SWAMP_BOWL:
		var k := 1.0 - clampf((sd - POND_R) / (SWAMP_BOWL - POND_R), 0.0, 1.0)
		col = col.lerp(Color(0.13, 0.12, 0.08), clampf(k * 1.3, 0.0, 1.0))
	return col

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
	# Exact measured trunk & root-flare radii (tools/_probe_diag.gd):
	#   steer_r: pathing/nav clearance (keeps trails and monster paths open)
	#   trunk_r: solid chest-to-canopy trunk cylinder
	#   base_r:  solid flared root-buttress lower cylinder (y <= 0.75 m) so she can NEVER step inside bark!
	var steer_r := [0.85, 3.5, 0.50]
	var trunk_r := [1.18, 4.65, 0.72]
	var base_r := [1.68, 5.95, 0.90]
	var rng := RandomNumberGenerator.new(); rng.seed = SEED
	var holder := Node3D.new(); holder.name = "Trees"; add_child(holder)
	# pass 1: candidates on a jittered grid
	var cand: Array = []  # [x, z, kind, yaw, scale]
	var cells := int((EXT - 8.0) * 2 / CELL)
	for gz in cells:
		for gx in cells:
			var x := -EXT + 8.0 + (gx + 0.5) * CELL + rng.randf_range(-1.3, 1.3)
			var z := -EXT + 8.0 + (gz + 0.5) * CELL + rng.randf_range(-1.3, 1.3)
			var r := rng.randf()
			var yaw := rng.randf() * TAU
			var s := rng.randf_range(0.8, 1.2)
			var td := _trail_dist(x, z)
			if td < TRAIL_W + 2.6 or Vector2(x, z).distance_to(ALTAR_POS) < CLEARING_R or Vector2(x, z).distance_to(SPAWN) < 7.0 or Vector2(x, z).distance_to(trader_pos) < 11.5: continue
			if Vector2(x, z).distance_to(SWAMP_C) < SWAMP_R + 4.0 or _path_dist(Vector2(x, z)) < 3.4: continue
			if _river_dist(Vector2(x, z)) < _river_half(Vector2(x, z)) + 2.8: continue
			if Vector2(x, z).distance_to(DEN_POS) < 10.0: continue
			if r < 0.12 and td > 8.0: continue  # natural gaps
			var kind := 0 if r < 0.56 else (1 if r < 0.65 else 2)
			if kind == 1 and (td < 6.0 * s + TRAIL_W + 2.0 or Vector2(x, z).distance_to(ALTAR_POS) < CLEARING_R + 7.0): kind = 0
			cand.append([x, z, kind, yaw, s])
	# pass 2: the giant trunks claim their space; drop anything that would grow inside one
	var giants: Array = []
	for c in cand:
		if c[2] != 1: continue
		var ok := true
		for g in giants:
			if Vector2(c[0], c[1]).distance_to(Vector2(g[0], g[1])) < 5.6 * (c[4] + g[4]) + 1.5: ok = false; break
		if ok: giants.append(c)
		else: c[2] = 0
	var placed: Array = []
	for c in cand:
		if c[2] == 1:
			if giants.has(c): placed.append(c)
			continue
		var ok := true
		for g in giants:
			if Vector2(c[0], c[1]).distance_to(Vector2(g[0], g[1])) < 5.8 * g[4] + base_r[c[2]] * c[4] + 0.8: ok = false; break
		if ok: placed.append(c)
	# build MultiMesh buckets + solid two-tier trunk & root-flare obstacles
	var buckets := {}
	for c in placed:
		var x: float = c[0]; var z: float = c[1]; var kind: int = c[2]; var s: float = c[4]
		var key := Vector2i(int((x + EXT) / CHUNK), int((z + EXT) / CHUNK))
		if not buckets.has(key): buckets[key] = [[], [], []]
		var gy := height(x, z)
		var base := Transform3D(Basis(Vector3.UP, c[3]).scaled(Vector3.ONE * s), Vector3(x, gy - 0.15, z))
		buckets[key][kind].append(base * (kinds[kind][1] as Transform3D))
		if absf(x) < HALF + 6 and absf(z) < HALF + 6:
			# Solid flared root collar (blocks legs from clipping into roots) + tall solid trunk cylinder
			var root_h := 1.45 if kind == 1 else 1.15
			obstacles.add_cylinder(x, z, gy - 0.5, base_r[kind] * s, root_h, Layers.WORLD, steer_r[kind] * s)
			obstacles.add_cylinder(x, z, gy - 0.5, trunk_r[kind] * s, 10.0, Layers.WORLD, steer_r[kind] * s)
	# HLOD: per chunk, full detail up close, then two decimated levels.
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
				mmi.layers = 4  # trees: render layer 3, skipped by lantern lights (per-light passes are costly)
				holder.add_child(mmi)
	print("[world] trees: ", placed.size(), " (giants ", giants.size(), ") chunks: ", buckets.size())

## Fallen logs (some across the trail, to jump) and boulders. Fixed seed.
func _build_debris() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 7
	var bark: Material = load("res://materials/bark.tres")
	var stone: Material = load("res://materials/stone.tres")
	var holder := Node3D.new(); holder.name = "Debris"; add_child(holder)
	# logs across the trail at fixed fractions, plus scattered ones in the woods
	var spots: Array = []
	for f in [0.06, 0.3, 0.55, 0.8]:
		var i := int(f * (trail.size() - 1))
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		spots.append([trail[i], atan2(fwd.x, fwd.y) + rng.randf_range(-0.25, 0.25), 6.0])  # local X is across the trail
		trail_logs.append(trail[i])
	for n in 40:
		var p := Vector2(rng.randf_range(-HALF + 5, HALF - 5), rng.randf_range(-HALF + 5, HALF - 5))
		if _trail_dist(p.x, p.y) < 4.0 or obstacles.is_blocked(p, 3.0) or p.distance_to(ALTAR_POS) < CLEARING_R or p.distance_to(trader_pos) < 11.0: continue
		if p.distance_to(SWAMP_C) < SWAMP_R + 6.0 or _path_dist(p) < 3.0: continue
		if _river_dist(p) < _river_half(p) + 3.0: continue
		spots.append([p, rng.randf() * TAU, rng.randf_range(3.5, 6.0)])
	for sp in spots:
		var p: Vector2 = sp[0]; var yaw: float = sp[1]; var length: float = sp[2]
		var rad := 0.24
		var lg := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = rad * 0.85; cm.bottom_radius = rad; cm.height = length; cm.radial_segments = 10; cm.rings = 1
		lg.mesh = cm; lg.material_override = bark
		var y := height(p.x, p.y) + rad * 0.55
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(p.x, y, p.y))
		lg.transform = xf
		holder.add_child(lg)
		var shape := BoxShape3D.new(); shape.size = Vector3(rad * 1.8, length, rad * 1.8)  # flat sides: a log must be jumped, not climbed
		obstacles.add_static(shape, xf, Layers.LOW)
	for n in 70:
		var p := Vector2(rng.randf_range(-HALF + 3, HALF - 3), rng.randf_range(-HALF + 3, HALF - 3))
		if _trail_dist(p.x, p.y) < 3.5 or obstacles.is_blocked(p, 1.5) or p.distance_to(SPAWN) < 8.0 or p.distance_to(trader_pos) < 10.0: continue
		if p.distance_to(SWAMP_C) < SWAMP_R + 4.0 or _path_dist(p) < 2.6: continue
		if _river_dist(p) < _river_half(p) + 2.0: continue
		var r := rng.randf_range(0.5, 1.3)
		var rock := MeshInstance3D.new(); var sm := SphereMesh.new()
		sm.radius = r; sm.height = r * 1.3; sm.radial_segments = 9; sm.rings = 5
		rock.mesh = sm; rock.material_override = stone
		rock.position = Vector3(p.x, height(p.x, p.y) + r * 0.25, p.y)
		rock.rotation.y = rng.randf() * TAU; rock.scale = Vector3(1.0, 1.0, rng.randf_range(0.7, 1.2))
		holder.add_child(rock)
		obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.3, r * 0.85, r * 0.9 + 0.3, Layers.WORLD)

# ---------- props ----------

## The abandoned layer: dead leaves underfoot, broken carvings, fallen masonry and a wall that was never
## finished. The reference is a dead forest around a roofless keep - everything grey, damp and left
## half-done - so the decay is scattered rather than arranged, and nothing is square to anything else.
func _build_decay() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = SEED + 31
	var stone: Material = load("res://materials/stone.tres")
	var holder := Node3D.new(); holder.name = "Decay"; add_child(holder)
	_seed_leaves(holder, rng)
	_seed_dead_brush(holder, rng)
	_scatter_rubble(holder, rng, stone)
	_abandoned_ruins_structures(holder, rng)
	_broken_carvings(holder, rng, stone)

## Realistic dried autumn/oak dead leaf texture: pointed lobes, stem, dark veins.
func _leaf_texture() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) / (n - 1)) * 2.0 - 1.0
			var v := (float(y) / (n - 1)) * 2.0 - 1.0
			# Tapered oak/forest leaf silhouette with wavy margins
			var taper := clampf(1.0 - absf(v) * 0.92, 0.0, 1.0)
			var lobe := 0.72 + 0.24 * sin(v * 9.5) * taper
			var half_w := 0.62 * pow(taper, 0.65) * lobe
			var inside := absf(u) < half_w and v > -0.92 and v < 0.88
			# Thin stem at bottom
			if v >= 0.84 and v <= 0.98 and absf(u) < 0.05:
				inside = true
			var a := 1.0 if inside else 0.0
			var midrib := 1.0 - 0.38 * exp(-absf(u) * 14.0)
			var veins := 1.0 - 0.16 * exp(-absf(sin((v * 5.0 - absf(u) * 4.5) * PI)) * 8.0)
			var edge_curl := 0.82 + 0.18 * clampf(1.0 - absf(u) / maxf(half_w, 0.05), 0.0, 1.0)
			var shade := clampf(midrib * veins * edge_curl, 0.35, 1.0)
			img.set_pixel(x, y, Color(shade, shade * 0.96, shade * 0.9, a))
	return ImageTexture.create_from_image(img)

func _seed_leaves(holder: Node3D, rng: RandomNumberGenerator) -> void:
	var tex := _leaf_texture()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.85, 0.78, 0.68)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Use a horizontal PlaneMesh (lies FLAT on the ground, never standing upright like a vertical disc!)
	var leaf_mesh := PlaneMesh.new()
	leaf_mesh.size = Vector2(0.24, 0.30)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = leaf_mesh
	var want := 22000
	mm.instance_count = want
	var placed := 0
	var tries := 0
	while placed < want and tries < want * 8:
		tries += 1
		var p := Vector2(rng.randf_range(-HALF + 6, HALF - 6), rng.randf_range(-HALF + 6, HALF - 6))
		var td := _trail_dist(p.x, p.y)
		var keep_p := 0.95 if td < 12.0 else (0.50 if td < 24.0 else 0.15)
		if rng.randf() > keep_p:
			continue
		if _river_dist(p) < _river_half(p) + 1.0 or p.distance_to(SWAMP_C) < SWAMP_R:
			continue
		var gy := height(p.x, p.y)
		# Estimate terrain normal so flat leaves hug slopes cleanly without poking up
		var hx := height(p.x + 0.5, p.y) - gy
		var hz := height(p.x, p.y + 0.5) - gy
		var nrm := Vector3(-hx, 0.5, -hz).normalized()
		var up_q := Quaternion(Vector3.UP, nrm)
		var b := Basis(up_q) * Basis(Vector3.UP, rng.randf() * TAU)
		b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.10, 0.10)) * Basis(Vector3.FORWARD, rng.randf_range(-0.10, 0.10))
		b = b.scaled(Vector3.ONE * rng.randf_range(0.55, 1.35))
		var xf := Transform3D(b, Vector3(p.x, gy + 0.045 + rng.randf() * 0.025, p.y))
		mm.set_instance_transform(placed, xf)
		var t := rng.randf()
		var col := Color(0.24, 0.16, 0.09).lerp(Color(0.42, 0.28, 0.14), t)
		if rng.randf() < 0.35:
			col = col.lerp(Color(0.14, 0.11, 0.08), 0.72)   # damp decaying dark leaves
		elif rng.randf() < 0.18:
			col = col.lerp(Color(0.36, 0.30, 0.20), 0.55)   # bleached withered dry leaves
		mm.set_instance_color(placed, col)
		placed += 1
	mm.instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LeafLitter"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)
	print("[world] leaf litter: ", placed)

## Desolate dead wild grass & dry dark weeds blanketing the abandoned grounds (matching the reference video).
func _seed_dead_brush(holder: Node3D, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brng := RandomNumberGenerator.new(); brng.seed = 771
	for b in 7:
		var a := brng.randf() * TAU
		var r0 := brng.randf_range(0.02, 0.18)
		var base := Vector3(cos(a) * r0, 0.0, sin(a) * r0)
		var lean := Vector3(cos(a + brng.randf_range(-0.4, 0.4)), 0.0, sin(a + brng.randf_range(-0.4, 0.4))) * brng.randf_range(0.12, 0.34)
		var hgt := brng.randf_range(0.32, 0.72)
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.038
		st.set_color(Color(0.11, 0.09, 0.065)); st.add_vertex(base - side)
		st.set_color(Color(0.11, 0.09, 0.065)); st.add_vertex(base + side)
		st.set_color(Color(0.34, 0.28, 0.18)); st.add_vertex(base + lean + Vector3(0, hgt, 0))
	st.generate_normals()
	var clump := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.96
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = clump
	var want := 9500
	mm.instance_count = want
	var placed := 0
	var tries := 0
	while placed < want and tries < want * 6:
		tries += 1
		var p := Vector2(rng.randf_range(-HALF + 6, HALF - 6), rng.randf_range(-HALF + 6, HALF - 6))
		var td := _trail_dist(p.x, p.y)
		if td < TRAIL_W + 0.45: continue
		if td > 32.0 and rng.randf() > 0.25: continue
		if _river_dist(p) < _river_half(p) + 1.5 or p.distance_to(SWAMP_C) < SWAMP_R + 2.0: continue
		if obstacles.is_blocked(p, 0.5): continue
		var gy := height(p.x, p.y)
		var sc := rng.randf_range(0.65, 1.45)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.75, 1.35), sc))
		mm.set_instance_transform(placed, Transform3D(b, Vector3(p.x, gy - 0.02, p.y)))
		var k := rng.randf()
		mm.set_instance_color(placed, Color(0.68, 0.62, 0.50).lerp(Color(1.0, 0.92, 0.78), k))
		placed += 1
	mm.instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DeadBrush"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)
	print("[world] dead brush: ", placed)

## Weathered mossy Meshy ruined stone walls, half-collapsed structures and crumbling towers scattered
## through the abandoned woods (replacing primitive grey boxes with genuine weathered stonework).
var _ruin_mat_cache := {}
var _ruin_shape_cache := {}

func _place_forest_ruin(holder: Node3D, path: String, p: Vector2, yaw: float, scale_f: float) -> void:
	var root_n: Node3D = (load(path) as PackedScene).instantiate()
	var meshes := root_n.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		root_n.free()
		return
	var mi: MeshInstance3D = meshes[0]
	if not _ruin_mat_cache.has(path):
		var src := mi.mesh.surface_get_material(0)
		var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D if src is StandardMaterial3D else StandardMaterial3D.new()
		m.metallic = 0.0
		m.metallic_texture = null
		m.metallic_specular = 0.18
		m.roughness = 0.96
		m.albedo_color = Color(0.78, 0.79, 0.74)
		_ruin_mat_cache[path] = m
	mi.material_override = _ruin_mat_cache[path]
	var aabb := mi.get_aabb()
	var gy := height(p.x, p.y)
	var y := gy - aabb.position.y * scale_f - 0.22
	root_n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_f), Vector3(p.x, y, p.y))
	holder.add_child(root_n)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not _ruin_shape_cache.has(path):
		_ruin_shape_cache[path] = mi.mesh.create_trimesh_shape()
	obstacles._add_shape(_ruin_shape_cache[path], root_n.transform * mi.transform, Layers.WORLD)
	var half_span := maxf(aabb.size.x, aabb.size.z) * scale_f * 0.42
	obstacles._add_circle(p.x, p.y, half_span)

func _abandoned_ruins_structures(holder: Node3D, rng: RandomNumberGenerator) -> void:
	# Uncompleted / collapsed cottages and ruined stone walls flanking the trail like an abandoned keep approach
	var wall_sites := [0.10, 0.26, 0.48, 0.62, 0.78]
	for idx in wall_sites.size():
		var f: float = wall_sites[idx]
		var i := clampi(int(f * (trail.size() - 1)), 3, trail.size() - 4)
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		var side_s := 1.0 if idx % 2 == 0 else -1.0
		var side := Vector2(-fwd.y, fwd.x) * rng.randf_range(7.0, 10.5) * side_s
		var p: Vector2 = trail[i] + side
		if p.distance_to(trader_pos) < 13.0 or p.distance_to(ALTAR_POS) < CLEARING_R + 4.0:
			continue
		if p.distance_to(SWAMP_C) < SWAMP_R + 6.0:
			continue
		_place_forest_ruin(holder, "res://assets/ruins/wall.glb", p, atan2(fwd.x, fwd.y) + rng.randf_range(-0.35, 0.35), rng.randf_range(2.1, 2.7))
	# Two abandoned half-collapsed ruined buildings visible along the journey
	var bldg_sites := [[0.34, -1.0, "res://assets/ruins/house.glb", 3.8], [0.72, 1.0, "res://assets/ruins/tower.glb", 4.6]]
	for bs in bldg_sites:
		var i := clampi(int(float(bs[0]) * (trail.size() - 1)), 4, trail.size() - 5)
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * 14.5 * float(bs[1])
		var p: Vector2 = trail[i] + side
		if p.distance_to(trader_pos) < 15.0 or p.distance_to(SWAMP_C) < SWAMP_R + 8.0:
			continue
		_place_forest_ruin(holder, String(bs[2]), p, atan2(-side.x, -side.y) + rng.randf_range(-0.4, 0.4), float(bs[3]))

## Fallen masonry: blocks and offcuts strewn around, mostly off the path.
func _scatter_rubble(holder: Node3D, rng: RandomNumberGenerator, stone: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new(); box.size = Vector3(0.55, 0.32, 0.42)
	mm.mesh = box
	var want := 260
	mm.instance_count = want
	var placed := 0
	var tries := 0
	while placed < want and tries < want * 10:
		tries += 1
		var p := Vector2(rng.randf_range(-HALF + 8, HALF - 8), rng.randf_range(-HALF + 8, HALF - 8))
		if _trail_dist(p.x, p.y) < 2.2: continue
		if p.distance_to(ALTAR_POS) < CLEARING_R or p.distance_to(trader_pos) < 12.0: continue
		if _river_dist(p) < _river_half(p) + 2.0 or p.distance_to(SWAMP_C) < SWAMP_R + 3.0: continue
		if rng.randf() > 0.45 and _trail_dist(p.x, p.y) > 10.0: continue   # most of it near the road
		var gy := height(p.x, p.y)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		b = b.scaled(Vector3(rng.randf_range(0.5, 1.6), rng.randf_range(0.4, 1.0), rng.randf_range(0.5, 1.6)))
		mm.set_instance_transform(placed, Transform3D(b, Vector3(p.x, gy + 0.08, p.y)))
		var g := rng.randf_range(0.30, 0.46)
		mm.set_instance_color(placed, Color(g, g * 0.97, g * 0.92))
		placed += 1
	mm.instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Rubble"
	mmi.multimesh = mm
	mmi.material_override = stone
	holder.add_child(mmi)
	print("[world] rubble: ", placed)

	# Two dramatic crumbling mossy stone archway gates straddling the abandoned trail (wide open passage!)
	var arch_mesh: Mesh = load("res://assets/ruins/archway_mesh.res")
	if arch_mesh != null:
		var arch_ab := arch_mesh.get_aabb()
		for f in [0.09, 0.84]:
			var i := clampi(int(f * (trail.size() - 1)), 4, trail.size() - 5)
			var fwd := (trail[i + 1] - trail[i - 1]).normalized()
			var p: Vector2 = trail[i]
			var yaw := atan2(fwd.x, fwd.y)
			var scl := 6.6
			var mi := MeshInstance3D.new()
			mi.name = "RuinedArchway"
			mi.mesh = arch_mesh
			mi.scale = Vector3.ONE * scl
			mi.rotation.y = yaw
			mi.position = Vector3(p.x, height(p.x, p.y) - arch_ab.position.y * scl - 0.18, p.y)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(mi)
			# Solid side pillars only so the wide arched doorway stays cleanly walkable for player & stalker
			var right := Vector2(-fwd.y, fwd.x)
			for s_dir: float in [-1.0, 1.0]:
				var pil: Vector2 = p + right * (2.85 * s_dir)
				obstacles.add_cylinder(pil.x, pil.y, height(pil.x, pil.y) - 0.4, 0.85, 6.0, Layers.WORLD, 0.55)

## Broken fallen medieval stone sculptures (Meshy statue_mesh.res) left along the abandoned road.
func _broken_carvings(holder: Node3D, rng: RandomNumberGenerator, _stone: Material) -> void:
	var statue_mesh: Mesh = load("res://assets/ruins/statue_mesh.res")
	if statue_mesh == null:
		return
	var ab := statue_mesh.get_aabb()
	var sites := [0.14, 0.42, 0.68, 0.88]
	for idx in sites.size():
		var f: float = sites[idx]
		var i := clampi(int(f * (trail.size() - 1)), 2, trail.size() - 3)
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * rng.randf_range(3.6, 5.8) * (1.0 if idx % 2 == 0 else -1.0)
		var p: Vector2 = trail[i] + side
		var scl := rng.randf_range(2.2, 2.8)
		var mi := MeshInstance3D.new()
		mi.name = "FallenStatue"
		mi.mesh = statue_mesh
		mi.scale = Vector3.ONE * scl
		mi.rotation.y = atan2(-side.x, -side.y) + rng.randf_range(-0.5, 0.5)
		mi.position = Vector3(p.x, height(p.x, p.y) - ab.position.y * scl - 0.14, p.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(mi)
		obstacles.add_cylinder(p.x, p.y, height(p.x, p.y) - 0.3, 0.85, 1.8, Layers.WORLD, 0.60)

## A run of masonry that was never finished: courses laid, then abandoned, the top ragged.
func _unfinished_wall(holder: Node3D, rng: RandomNumberGenerator, stone: Material) -> void:
	for f in [0.26, 0.62]:
		var i := clampi(int(f * (trail.size() - 1)), 3, trail.size() - 3)
		var fwd := (trail[i + 1] - trail[i - 1]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * rng.randf_range(9.0, 13.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p: Vector2 = trail[i] + side
		var gy := height(p.x, p.y)
		var root := Node3D.new()
		root.name = "UnfinishedWall"
		root.position = Vector3(p.x, gy, p.y)
		root.rotation.y = atan2(fwd.x, fwd.y) + rng.randf_range(-0.3, 0.3)
		holder.add_child(root)
		var courses := 5
		var length := rng.randf_range(5.0, 7.5)
		var blocks := 7
		for c in courses:
			# the higher the course, the more of it is missing
			var keep := 1.0 - float(c) / float(courses) * rng.randf_range(0.2, 0.55)
			for b in blocks:
				if rng.randf() > keep: continue
				var blk := MeshInstance3D.new()
				var bm := BoxMesh.new(); bm.size = Vector3(length / blocks * 0.94, 0.42, 0.55)
				blk.mesh = bm
				blk.material_override = stone
				var x := -length * 0.5 + (b + 0.5) * (length / blocks)
				blk.position = Vector3(x, 0.21 + c * 0.44, rng.randf_range(-0.05, 0.05))
				blk.rotation = Vector3(0, deg_to_rad(rng.randf_range(-4, 4)), deg_to_rad(rng.randf_range(-2, 2)))
				blk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(blk)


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

## The wolves' den: a stamped-flat clearing with a stone slab, bones and a black pit, north-east of the trail.
func _build_den() -> void:
	var stone: Material = load("res://materials/stone.tres")
	var base: Vector3 = ground_point(DEN_POS)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(2.0, 0.5, 1.2)
	slab.mesh = sm; slab.material_override = stone
	slab.position = base + Vector3(0, 0.2, 0)
	slab.rotation.y = 0.3
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slab)
	var pedestal := StaticBody3D.new(); pedestal.collision_layer = Layers.WORLD; pedestal.collision_mask = 0
	var pcs := CollisionShape3D.new(); var pbox := BoxShape3D.new(); pbox.size = Vector3(2.0, 0.55, 1.2)
	pcs.shape = pbox; pcs.position = base + Vector3(0, 0.27, 0); pcs.rotation.y = 0.3
	pedestal.add_child(pcs); add_child(pedestal)
	# bones and skulls scattered in the dirt
	var rng := RandomNumberGenerator.new(); rng.seed = 808
	var bone := StandardMaterial3D.new(); bone.albedo_color = Color(0.72, 0.68, 0.58); bone.roughness = 0.9
	for i in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.4, 8.0)
		var p: Vector3 = base + Vector3(cos(a) * d, 0.04, sin(a) * d)
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(0.02, 0.045); cm.bottom_radius = cm.top_radius
		cm.height = rng.randf_range(0.18, 0.5); cm.radial_segments = 5; cm.rings = 1
		b.mesh = cm; b.material_override = bone
		b.position = p
		b.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, PI * 0.5 + rng.randf_range(-0.3, 0.3))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
	for i in 4:
		var a := rng.randf() * TAU
		var p: Vector3 = base + Vector3(cos(a) * rng.randf_range(2.0, 6.0), 0.08, sin(a) * rng.randf_range(2.0, 6.0))
		var skull := MeshInstance3D.new()
		var sp := SphereMesh.new(); sp.radius = 0.11; sp.height = 0.2; sp.radial_segments = 8; sp.rings = 4
		skull.mesh = sp; skull.material_override = bone
		skull.position = p
		skull.rotation.y = rng.randf() * TAU
		skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(skull)
	# claw marks: dark streaks in the clearing
	var mark := StandardMaterial3D.new()
	mark.albedo_color = Color(0.1, 0.09, 0.08); mark.roughness = 1.0
	for i in 9:
		var a := rng.randf() * TAU
		var p: Vector3 = base + Vector3(cos(a) * rng.randf_range(1.0, 5.0), 0.02, sin(a) * rng.randf_range(1.0, 5.0))
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(rng.randf_range(0.6, 1.4), 0.01, 0.05)
		m.mesh = bm; m.material_override = mark
		m.position = p; m.rotation.y = rng.randf() * TAU
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	print("[world] den at %s" % str(base))

## Grass that grows back as relics come home: one MultiMesh of tufts around the altar and along the trail.
func _build_grass() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4321
	_grass_mat = StandardMaterial3D.new()
	_grass_mat.albedo_color = Color(0.2, 0.31, 0.13)
	_grass_mat.roughness = 1.0
	_grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# a tuft: three thin tapered blades
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var tip := Vector3(cos(a) * 0.06, 0.34, sin(a) * 0.06)
		var l := Vector3(cos(a + 1.6) * 0.035, 0.0, sin(a + 1.6) * 0.035)
		var r := Vector3(cos(a - 1.6) * 0.035, 0.0, sin(a - 1.6) * 0.035)
		st.set_normal(Vector3.UP)
		st.add_vertex(l); st.add_vertex(tip); st.add_vertex(r)
	var tuft: ArrayMesh = st.commit()
	tuft.surface_set_material(0, _grass_mat)
	var xf: Array = []
	var tries := 0
	while xf.size() < 1400 and tries < 12000:
		tries += 1
		var p: Vector2
		if rng.randf() < 0.55:   # around the altar clearing
			var a := rng.randf() * TAU
			p = ALTAR_POS + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 34.0
		else:                    # along the trail
			var i := rng.randi_range(2, trail.size() - 3)
			var fwd := (trail[i + 1] - trail[i - 1]).normalized()
			var side := Vector2(-fwd.y, fwd.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			p = trail[i] + side * rng.randf_range(1.6, 12.0)
		if _trail_dist(p.x, p.y) < TRAIL_W * 0.8: continue
		if obstacles.is_blocked(p, 0.3): continue
		if absf(p.x) > HALF - 3 or absf(p.y) > HALF - 3: continue
		var gp: Vector3 = ground_point(p)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), gp))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	grass = MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.multimesh = mm
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.visible = false
	add_child(grass)
	print("[world] grass tufts: %d" % xf.size())

func _build_walls() -> void:
	var body := StaticBody3D.new(); body.name = "Walls"
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
		b.size = Vector3(2 if d.x != 0 else HALF * 2, 60, 2 if d.z != 0 else HALF * 2)
		cs.shape = b; cs.position = d * (HALF + 1) + Vector3(0, 20, 0)
		body.add_child(cs)
	add_child(body)
