extends SceneTree
## Relic: prompt near the pedestal, E takes it (held + saved, banner, carried on her back, zombies stir),
## stays taken on reload, objective + marker switch to the altar in the forest.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/ruins.tscn")
	await _wait(1.0)
	var g: Node = current_scene
	g.day_night.set_phase(2)
	await process_frame
	await process_frame
	_check("relic on its pedestal in the tower", g.relic != null and Vector2(g.relic.global_position.x, g.relic.global_position.z).distance_to(g.world.TOWER_POS) < 1.5)
	_check("objective: find the relic", g.hud.objective.text.contains("Find the relic"), "%s busy=%s won=%s" % [g.hud.objective.text, g.busy, g.won])
	_check("marker points at the relic", g.hud.marker.visible)
	g.take_relic()
	_check("E does nothing from afar", not GameState.relic_held)
	var rp: Vector3 = g.relic.global_position
	g.player.teleport(g.world.ground_point(Vector2(rp.x, rp.z + 1.4)) + Vector3(0, 0.2, 0))
	await _wait(0.3)
	_check("prompt shows near the pedestal", g.hud.prompt.text.contains("Take the relic"))
	g.take_relic()
	await _wait(2.5)
	_check("relic held", GameState.relic_held and g.relic == null)
	_check("carried on her back", g.carried_relic != null and g.carried_relic.carried)
	_check("banner text", g.hud.banner.text == "THE RELIC IS YOURS. RETURN IT TO THE ALTAR.")
	_check("zombies stir toward the tower", g.zombies.all(func(z): return z.state == z.INVESTIGATE or z.state == z.CHASE))
	_check("controls back after pickup", g.player.controls_enabled)
	GameState.load_save()
	_check("relic saved", GameState.relic_held)
	_check("objective: return it", g.hud.objective.text.contains("Return the relic"))
	change_scene_to_file("res://scenes/ruins.tscn")
	await _wait(1.0)
	var g2: Node = current_scene
	_check("reload: pedestal empty, relic on her back", g2.relic == null and g2.carried_relic != null)
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var f: Node = current_scene
	f.day_night.set_phase(2)
	await _wait(0.2)
	_check("forest: marker to the altar", f.hud.objective.text.contains("Return the relic") and f.hud.marker.dist > 50.0, "dist=%.0f" % f.hud.marker.dist)
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
