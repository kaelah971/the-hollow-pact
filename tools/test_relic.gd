extends SceneTree
## Relics: prompt near a relic, E takes it (held + saved, banner, carried on her back, zombies stir), it stays taken
## on reload, the objective points at the altar, and the forest holds the other two sites (the pond and the den).
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _node(g: Node) -> Node3D:
	return g.relics[0] if g.relics.size() > 0 else null

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/ruins.tscn")
	await _wait(1.0)
	var g: Node = current_scene
	g.day_night.set_phase(2)
	await process_frame
	await process_frame
	var r := _node(g)
	_check("relic on its pedestal in the tower", r != null and Vector2(r.global_position.x, r.global_position.z).distance_to(g.world.TOWER_POS) < 1.5)
	_check("objective: find the tower's relic", g.hud.objective.text.contains("Find the tower's relic"), g.hud.objective.text)
	_check("marker points at the relic", g.hud.marker.visible)
	g.take_relic()
	_check("E does nothing from afar", not GameState.relic_held)
	var rp: Vector3 = r.global_position
	g.player.teleport(g.world.ground_point(Vector2(rp.x, rp.z + 1.4)) + Vector3(0, 0.2, 0))
	await _wait(0.3)
	_check("prompt offers to dig", g.hud.prompt.text.contains("Dig"), g.hud.prompt.text)
	# the wyrm guards the tower relic: put it down first, this test is about the relic
	if "dragon" in g and g.dragon != null:
		g.dragon.take_damage(999, g.player.global_position)
		await _wait(0.2)
	# nothing floats: three blows in the earth and only then can she lift it
	for i in 3:
		g.dig_relic(r)
		await _wait(0.55)
	_check("prompt offers to take it once dug up", g.hud.prompt.text.contains("Take the relic"), g.hud.prompt.text)
	g.take_relic()
	await _wait(2.5)
	_check("relic held", GameState.relic_held and GameState.relics_held == ["tower"] and g.relics.is_empty())
	_check("carried on her back", g.carried_relic != null and g.carried_relic.carried)
	_check("banner text", g.hud.banner.text == "THE TOWER'S RELIC IS YOURS. RETURN IT TO THE ALTAR.", g.hud.banner.text)
	_check("zombies stir toward the tower", g.zombies.all(func(z): return z.state == z.INVESTIGATE or z.state == z.CHASE))
	_check("controls back after pickup", g.player.controls_enabled)
	GameState.load_save()
	_check("relic saved", GameState.relic_held and GameState.relics_held == ["tower"])
	_check("objective: return it", g.hud.objective.text.contains("Return the tower's relic"), g.hud.objective.text)
	change_scene_to_file("res://scenes/ruins.tscn")
	await _wait(1.0)
	var g2: Node = current_scene
	_check("reload: pedestal empty, relic on her back", g2.relics.is_empty() and g2.carried_relic != null)
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.6)
	var f: Node = current_scene
	f.day_night.set_phase(2)
	await _wait(0.3)
	_check("forest: marker to the altar", f.hud.objective.text.contains("Return the tower's relic") and f.hud.marker.dist > 50.0, "dist=%.0f" % f.hud.marker.dist)
	# the forest keeps the drowned relic; the howling one waits in the Keep
	_check("the forest holds the drowned relic", f.relics.size() == 1 and String(f.relics[0].get_meta("site")) == "pond", str(f.relics.size()))
	var pond: Vector3 = f.world.relic_positions()[0]["pos"]
	_check("the drowned relic floats on the pond", absf(pond.y - f.world.water_y) < 1.0 and f.world.water_depth(pond) > 0.3, "y=%.2f" % pond.y)
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
