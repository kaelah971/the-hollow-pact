extends SceneTree
## The Keep (the last area): it is its own scene with walls and a gate, the thief lord's garrison holds the
## courtyard, the howling relic waits on the dais, and carrying it back to the altar ends the chapter.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	GameState.relics_returned = ["tower", "pond"]        # two relics home: the Keep opens
	change_scene_to_file("res://scenes/keep.tscn")
	var g: Node = null
	for i in 200:
		await _wait(0.25)
		g = current_scene
		if g != null and g.get("busy") == false: break
	await _wait(0.4)
	_check("the keep is its own area", g.area_id == "keep")
	var ent: Vector3 = g.world.entrance()[0]
	var pp := Vector2(g.player.global_position.x, g.player.global_position.z)
	_check("she starts outside the gate", pp.distance_to(Vector2(ent.x, ent.z)) < 2.5, str(g.player.global_position))
	_check("the garrison is here", g.thieves.size() == 5, str(g.thieves.size()))
	var lord: Node3D = null
	for t in g.thieves:
		if String(t.get_script().resource_path).ends_with("thief_lord.gd"): lord = t
	_check("the thief lord holds the courtyard", lord != null and lord.hp >= 12, "hp=%s" % (lord.hp if lord else "-"))
	_check("the howling relic is on the dais", g.relics.size() == 1 and String(g.relics[0].get_meta("site")) == "howling",
		str(g.relics.size()))
	_check("the objective names the keep", g.hud.objective.text.contains("the Keep"), g.hud.objective.text)
	# take it
	g.player.teleport(g.relics[0].global_position + Vector3(0, 0.2, 1.2))
	await _wait(0.5)
	g.take_relic()
	await _wait(2.6)
	_check("she takes the last relic", GameState.relics_held == ["howling"], str(GameState.relics_held))
	_check("carried on her back", g.carried_relic != null)
	# the map knows the Keep now
	g.open_map()
	await _wait(0.5)
	_check("the keep is unsealed on the map", g.world_map._unlocked("keep"))
	g.world_map.close()
	await _wait(0.4)
	# back to the altar: the third relic ends the chapter
	change_scene_to_file("res://scenes/main.tscn")
	var f: Node = null
	for i in 200:
		await _wait(0.25)
		f = current_scene
		if f != null and f.get("busy") == false: break
	await _wait(0.4)
	f.day_night.set_phase(4)
	f.player.teleport(f.world.ground_point(f.world.ALTAR_POS + Vector2(0, 2.0)) + Vector3(0, 0.2, 0))
	await _wait(6.0)
	_check("the third relic ends the chapter", f.won, "won=%s returned=%d" % [f.won, Relics.returned()])
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
