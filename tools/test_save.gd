extends SceneTree
## Save/load round trip: progress written by one session is restored by the next.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1

func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.respawn_lantern = 3
	g.deaths = 2
	g.day_night.time = 400.0  # inside Twilight
	g.save_progress()
	_check("save file written", FileAccess.file_exists("user://save.json"), FileAccess.get_file_as_string("user://save.json"))
	g.queue_free()
	await process_frame
	await process_frame
	var g2: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g2)
	await process_frame
	await process_frame
	_check("lantern restored", g2.respawn_lantern == 3)
	_check("deaths restored", g2.deaths == 2)
	_check("time restored", absf(g2.day_night.time - 400.0) < 2.0, "time=%.1f phase=%s" % [g2.day_night.time, g2.day_night.phase_name()])
	_check("lanterns lit for restored twilight", g2.lanterns[0].lit)
	var lp: Vector3 = g2.lanterns[3].global_position
	var d := Vector2(g2.player.global_position.x - lp.x, g2.player.global_position.z - lp.z).length()
	_check("player placed at saved lantern", d < 6.0, "dist=%.1f" % d)
	g2.clear_progress()
	_check("clear_progress removes save", not FileAccess.file_exists("user://save.json"))
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
