extends SceneTree
## Map + travel: M opens the map (paused), sealed places refuse, travel animates, loads the Ruins at its entrance,
## the area is saved, and travel back to the Forest works.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var g: Node = current_scene
	_check("starts in the forest", g.area_id == "forest")
	g.open_map()
	await process_frame
	_check("map opens and pauses", g.world_map != null and paused)
	_check("sealed area refuses", not g.world_map.try_travel("keep"))
	_check("current area refuses", not g.world_map.try_travel("forest"))
	_check("ruins accepted", g.world_map.try_travel("ruins"))
	for i in 240:
		await process_frame
		if g.world_map == null or g.world_map._travel_t > 1.0: break
	_check("marker moving along the path", g.world_map._travel_progress_along() > 0.1 and g.world_map._travel_progress_along() < 1.0, "u=%.2f" % g.world_map._travel_progress_along())
	await _wait(4.0)
	var r: Node = current_scene
	_check("ruins scene loaded", r != null and r.get("area_id") == "ruins")
	_check("not paused after travel", not paused)
	var ent: Vector2 = r.world.ENTRANCE
	_check("arrives at ruins entrance", Vector2(r.player.global_position.x, r.player.global_position.z).distance_to(ent) < 1.5)
	GameState.load_save()
	_check("area saved", GameState.area == "ruins")
	r.open_map()
	r.world_map.try_travel("forest")
	await _wait(5.5)
	_check("back in the forest", current_scene.get("area_id") == "forest")
	print("RESULT: %d failure(s)" % fails)
	GameState.clear()
	quit(fails)
