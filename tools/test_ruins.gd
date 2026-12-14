extends SceneTree
## Ruins: loads, player walks the road, can enter the tower through its doorway; nav reaches the tower.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, false).timeout

func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var w: Node3D = g.world; var p: CharacterBody3D = g.player
	g.day_night.set_phase(1)
	_check("spawns at the ruins entrance", Vector2(p.global_position.x, p.global_position.z).distance_to(w.ENTRANCE) < 1.5)
	_check("3 lanterns, none near the tower", g.lanterns.size() == 3 and g.lanterns.all(func(l): return Vector2(l.global_position.x, l.global_position.z).distance_to(w.TOWER_POS) > 40.0))
	var path: PackedVector2Array = w.obstacles.find_path(w.ENTRANCE, w.TOWER_POS)
	_check("nav path entrance -> tower centre", path.size() > 10 and path[path.size() - 1].distance_to(w.TOWER_POS) < 1.0, "points=%d" % path.size())
	# walk straight through the Abandoned Hall's open double doors into the banquet hall (before waking tower zombies!)
	p.teleport(w.ground_point(w.HALL_POS + Vector2(12.0, 0.0)) + Vector3(0, 0.3, 0))
	p.yaw = PI * 0.5   # look West (-X) straight through the East entrance doors
	await _wait(0.3)
	p.auto_input = Vector2(0, -1)
	await _wait(6.5)
	p.auto_input = Vector2.ZERO
	var hd := Vector2(p.global_position.x, p.global_position.z).distance_to(w.HALL_POS)
	_check("walks through open doors into Abandoned Hall", hd < 4.5, "dist to hall centre=%.2f pos=%s" % [hd, str(Vector2(p.global_position.x, p.global_position.z).snapped(Vector2.ONE*0.1))])
	# Abandoned Hall north stone wall blocks from outside
	p.teleport(w.ground_point(w.HALL_POS + Vector2(0.0, -9.5)) + Vector3(0, 0.3, 0))
	p.yaw = PI          # look South (+Z) into the solid North stone wall
	await _wait(0.3)
	p.auto_input = Vector2(0, -1)
	await _wait(3.5)
	p.auto_input = Vector2.ZERO
	_check("Abandoned Hall outer wall is solid", p.global_position.z < w.HALL_POS.y - 5.5, "z=%.2f wall_z=%.2f" % [p.global_position.z, w.HALL_POS.y - 6.0])
	# walk in through the doorway from the south
	p.teleport(w.ground_point(w.TOWER_POS + Vector2(0, 12)) + Vector3(0, 0.3, 0))
	p.yaw = 0.0
	await _wait(0.3)
	p.auto_input = Vector2(0, -1)
	await _wait(7.0)   # her walk is 1.85 m/s to match the animation, so the crossing takes longer than it did
	p.auto_input = Vector2.ZERO
	var d := Vector2(p.global_position.x, p.global_position.z).distance_to(w.TOWER_POS)
	_check("walks through the doorway into the tower", d < 2.5, "dist to centre=%.2f" % d)
	# tower walls are solid from outside (east side)
	p.teleport(w.ground_point(w.TOWER_POS + Vector2(12, 0)) + Vector3(0, 0.3, 0))
	p.yaw = PI * 0.5
	await _wait(0.3)
	p.auto_input = Vector2(0, -1)
	await _wait(5.0)
	p.auto_input = Vector2.ZERO
	d = Vector2(p.global_position.x, p.global_position.z).distance_to(w.TOWER_POS)
	_check("tower wall blocks from the side", d > 4.0, "dist to centre=%.2f" % d)
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
