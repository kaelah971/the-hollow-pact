extends SceneTree
## Save/load: GameState v2 round trip (area, time, relic, lanterns, deaths), v1 migration, restore into an area.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1

func _init() -> void:
	GameState.clear()
	GameState.reset()
	GameState.area = "ruins"; GameState.time = 400.0; GameState.relic_held = true; GameState.intro_done = true
	GameState.deaths = 2; GameState.respawn = {"forest": 3, "ruins": 1}
	GameState.save()
	_check("save file written", GameState.has_save(), FileAccess.get_file_as_string("user://save.json"))
	# the map is part of her kit from the first minute, not something to find
	_check("she starts with the folded map", Inventory.count("map") == 1, "x%d" % Inventory.count("map"))
	_check("and it has a name in the pack", String(Items.DEFS["map"]["name"]) == "Folded map")
	GameState.reset()
	_check("load restores", GameState.load_save())
	_check("area", GameState.area == "ruins")
	_check("time", absf(GameState.time - 400.0) < 0.01)
	_check("relic held", GameState.relic_held)
	_check("intro done", GameState.intro_done)
	_check("deaths", GameState.deaths == 2)
	_check("lanterns per area", GameState.respawn["forest"] == 3 and GameState.respawn["ruins"] == 1)
	# the ruins scene puts her at its saved lantern, in Twilight
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var lp: Vector3 = g.lanterns[1].global_position
	var d := Vector2(g.player.global_position.x - lp.x, g.player.global_position.z - lp.z).length()
	_check("ruins: placed at saved lantern", d < 6.0, "dist=%.1f" % d)
	_check("ruins: twilight restored, lanterns lit", g.day_night.phase_name() == "Twilight" and g.lanterns[0].lit)
	g.queue_free()
	await process_frame
	# v1 (forest-only) saves migrate
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string('{"version":1,"time":480.0,"lantern":2,"deaths":5,"won":false}'); f.close()
	GameState.load_save()
	_check("v1 save migrates", GameState.area == "forest" and GameState.respawn["forest"] == 2 and GameState.deaths == 5 and GameState.intro_done)
	GameState.clear()
	_check("clear removes save", not GameState.has_save())
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
