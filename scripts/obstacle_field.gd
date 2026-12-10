class_name ObstacleField
extends Node3D
## Solid obstacles for an area (tree trunks, rocks, wall segments).
## - Physics: shapes live in chunked StaticBody3Ds; only chunks within ACTIVE_RANGE of an anchor
##   (player, monsters) are in the physics space, so thousands of trunks stay cheap on the web.
## - Steering: every obstacle is also stored as a circle (x, z, r) in a grid for fast avoidance queries.

const PHYS_CHUNK := 20.0
const GRID_CELL := 6.0
const ACTIVE_RANGE := 40.0

var _chunks := {}        # Vector2i -> StaticBody3D (in tree only while active)
var _active := {}        # Vector2i -> true
var _grid := {}          # Vector2i -> Array[Vector3(x, z, r)]
var _timer := 0.0
var anchors: Array = []  # Node3D list kept up to date by the area
var nav: AStarGrid2D     # monster pathfinding grid (1 m cells), built once after all obstacles are added
var nav_origin := Vector2.ZERO
const NAV_CELL := 1.0

## Builds the pathfinding grid over [lo, hi]; cells within (obstacle r + inflate) are solid.
func build_nav(lo: Vector2, hi: Vector2, inflate := 0.45) -> void:
	nav = AStarGrid2D.new()
	nav_origin = lo
	nav.region = Rect2i(0, 0, int(ceil((hi.x - lo.x) / NAV_CELL)), int(ceil((hi.y - lo.y) / NAV_CELL)))
	nav.cell_size = Vector2.ONE * NAV_CELL
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for key in _grid:
		for o in _grid[key]:
			var rr: float = o.z + inflate
			var c0 := _to_cell(Vector2(o.x - rr, o.y - rr)); var c1 := _to_cell(Vector2(o.x + rr, o.y + rr))
			for cy in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var cc := Vector2i(cx, cy)
					if not nav.is_in_boundsv(cc): continue
					var centre := _cell_centre(cc)
					if centre.distance_to(Vector2(o.x, o.y)) < rr: nav.set_point_solid(cc, true)

func _to_cell(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x - nav_origin.x) / NAV_CELL)), int(floor((p.y - nav_origin.y) / NAV_CELL)))

func _cell_centre(c: Vector2i) -> Vector2:
	return nav_origin + (Vector2(c) + Vector2(0.5, 0.5)) * NAV_CELL

## Closest walkable cell to world point p (by real distance, so it is on p's side of an obstacle).
func _nearest_free(p: Vector2) -> Vector2i:
	var c := _to_cell(p)
	if nav.is_in_boundsv(c) and not nav.is_point_solid(c): return c
	var best := c
	var best_d := INF
	for r in range(1, 7):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var n := c + Vector2i(dx, dy)
				if not nav.is_in_boundsv(n) or nav.is_point_solid(n): continue
				var d := _cell_centre(n).distance_to(p)
				if d < best_d: best_d = d; best = n
		if best_d < INF: return best
	return c

## Opens a walkway (e.g. a doorway the footprint sampling closed): frees nav cells and drops steering circles
## whose centres lie inside [lo, hi].
func carve(lo: Vector2, hi: Vector2) -> void:
	var r := Rect2(lo, hi - lo)
	for key in _grid:
		var keep: Array = []
		for o in _grid[key]:
			if not r.has_point(Vector2(o.x, o.y)): keep.append(o)
		_grid[key] = keep
	if nav == null: return
	var c0 := _to_cell(lo); var c1 := _to_cell(hi)
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			if nav.is_in_boundsv(Vector2i(cx, cy)): nav.set_point_solid(Vector2i(cx, cy), false)

## World-space waypoints (x, z) from a to b around obstacles; empty if no grid.
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if nav == null: return out
	var ca := _nearest_free(a); var cb := _nearest_free(b)
	if not nav.is_in_boundsv(ca) or not nav.is_in_boundsv(cb): return out
	var ids := nav.get_id_path(ca, cb, true)
	for id in ids: out.append(_cell_centre(id))
	if out.size() > 0: out[out.size() - 1] = b
	return out

## True if a straight walk of the given radius from a to b hits no obstacle circle.
## An obstacle the walker already touches at a only blocks if the walk heads into it.
func segment_clear(a: Vector2, b: Vector2, r: float) -> bool:
	var mid := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 0.0001)
	for o in query(mid, half + r):
		var c := Vector2(o.x, o.y)
		var rr: float = o.z + r
		if c.distance_to(a) < rr:
			if ab.dot(c - a) > 0.0: return false
			continue
		var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
		if c.distance_to(a + ab * t) < rr: return false
	return true

## Adds a vertical cylinder obstacle (trunk, post, rock core).
## A cylinder obstacle. steer_r lets the physics be wider than the steering circle: a tree's trunk core is
## several metres across, but telling the pathfinder it is that wide seals the trail. Collide against the
## wood, steer around a post.
func add_cylinder(x: float, z: float, ground_y: float, r: float, h: float, layer := 1, steer_r := -1.0) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r; shape.height = h
	_add_shape(shape, Transform3D(Basis(), Vector3(x, ground_y + h * 0.5, z)), layer)
	_add_circle(x, z, r if steer_r < 0.0 else steer_r)

## Adds an oriented box obstacle (wall segment, slab); steering gets a chain of circles along it.
func add_box(center: Vector3, size: Vector3, yaw: float, layer := 1, steer := true) -> void:
	var shape := BoxShape3D.new(); shape.size = size
	_add_shape(shape, Transform3D(Basis(Vector3.UP, yaw), center), layer)
	if steer:
		var long_axis := size.x >= size.z
		var length := size.x if long_axis else size.z
		var thick := size.z if long_axis else size.x
		var axis := Vector3(cos(yaw), 0, -sin(yaw)) if long_axis else Vector3(sin(yaw), 0, cos(yaw))
		var n := maxi(1, int(ceil(length / maxf(thick, 0.6))))
		for i in n + 1:
			var p := center + axis * (-length * 0.5 + length * float(i) / n)
			_add_circle(p.x, p.z, maxf(thick * 0.5, 0.3) + 0.15)

## Adds an always-on shape (few, important obstacles like logs) without chunking.
func add_static(shape: Shape3D, xf: Transform3D, layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer; b.collision_mask = 0
	var cs := CollisionShape3D.new(); cs.shape = shape; cs.transform = xf
	b.add_child(cs); add_child(b)
	return b

func _add_shape(shape: Shape3D, xf: Transform3D, layer: int) -> void:
	var key := Vector2i(int(floor(xf.origin.x / PHYS_CHUNK)), int(floor(xf.origin.z / PHYS_CHUNK)))
	var body: StaticBody3D = _chunks.get(key)
	if body == null:
		body = StaticBody3D.new()
		body.name = "Obstacles_%d_%d" % [key.x, key.y]
		body.collision_layer = layer; body.collision_mask = 0
		_chunks[key] = body
	var cs := CollisionShape3D.new(); cs.shape = shape; cs.transform = xf
	body.add_child(cs)

func _add_circle(x: float, z: float, r: float) -> void:
	var key := Vector2i(int(floor(x / GRID_CELL)), int(floor(z / GRID_CELL)))
	if not _grid.has(key): _grid[key] = []
	_grid[key].append(Vector3(x, z, r))

## Circles whose edge is within `radius` of p.
func query(p: Vector2, radius: float) -> Array:
	var out: Array = []
	var span := int(ceil((radius + 4.0) / GRID_CELL))
	var c := Vector2i(int(floor(p.x / GRID_CELL)), int(floor(p.y / GRID_CELL)))
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var arr: Array = _grid.get(Vector2i(c.x + dx, c.y + dz), [])
			for o in arr:
				if Vector2(o.x - p.x, o.y - p.y).length() - o.z < radius:
					out.append(o)
	return out

## True if a circle of radius r at p overlaps any obstacle.
func is_blocked(p: Vector2, r: float) -> bool:
	for o in query(p, r):
		if Vector2(o.x - p.x, o.y - p.y).length() < o.z + r: return true
	return false

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0: return
	_timer = 0.2
	refresh()

## Puts chunks near any anchor into the physics space, removes the rest.
func refresh() -> void:
	var want := {}
	var span := int(ceil(ACTIVE_RANGE / PHYS_CHUNK))
	for a in anchors:
		if not is_instance_valid(a) or not a.is_inside_tree(): continue
		var p: Vector3 = a.global_position
		var c := Vector2i(int(floor(p.x / PHYS_CHUNK)), int(floor(p.z / PHYS_CHUNK)))
		for dz in range(-span, span + 1):
			for dx in range(-span, span + 1):
				var k := Vector2i(c.x + dx, c.y + dz)
				if not _chunks.has(k): continue
				var cc := Vector2((k.x + 0.5) * PHYS_CHUNK, (k.y + 0.5) * PHYS_CHUNK)
				if cc.distance_to(Vector2(p.x, p.z)) < ACTIVE_RANGE + PHYS_CHUNK * 0.71:
					want[k] = true
	for k in _active.keys():
		if not want.has(k):
			remove_child(_chunks[k]); _active.erase(k)
	for k in want:
		if not _active.has(k):
			add_child(_chunks[k]); _active[k] = true

func active_chunk_count() -> int:
	return _active.size()

func _exit_tree() -> void:
	for k in _chunks:  # free bodies that are not in the tree
		if not _active.has(k): _chunks[k].free()
	_chunks.clear()
