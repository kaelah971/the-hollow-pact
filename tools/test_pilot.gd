extends SceneTree
## Test autopilot: walks the whole forest trail to the altar (logs jumped) and the ruins road to the relic.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, false).timeout

func _run(scene: String, target_fn: Callable, sprint: bool, limit: float, crouch := false) -> Array:
	var g: Node = (load(scene) as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.day_night.set_phase(1)
	var p: CharacterBody3D = g.player
	# this is a navigation test, not a combat one: the boss guards the road to the relic and the autopilot
	# cannot fight, so it is put down before the walk starts
	if "dragon" in g and g.dragon != null:
		g.dragon.take_damage(999, g.player.global_position)
		await process_frame
	p.pilot_field = g.world.obstacles
	p.pilot_sprint = sprint
	p.pilot_crouch = crouch
	if crouch:
		p.pilot_hold = g._pilot_should_hold
		p.pilot_arrived.connect(g._on_pilot_arrived)
	var tgt: Vector3 = target_fn.call(g)
	p.pilot_target = tgt
	var t := 0.0
	while (p.pilot_target != null or g.get("_pilot_goal") != null) and t < limit:
		await _wait(1.0); t += 1.0
		if "zombies" in g and g.zombies.size() > 0 and int(t) % 5 == 0:
			var best: Node3D = null; var bd := INF
			for z in g.zombies:
				var dz: float = z.distance_to_player()
				if dz < bd: bd = dz; best = z
			print("  t=%d p=(%.0f,%.0f) near_z=%.1f st=%d det=%s hold=%s crouch=%s hits=%d deaths=%d" % [t, p.global_position.x, p.global_position.z, bd, best.state, best.detects, g._pilot_should_hold(), p.crouched, g.hits_taken, GameState.deaths])
	var d := Vector2(p.global_position.x - tgt.x, p.global_position.z - tgt.z).length()
	var res := [p.pilot_target == null, t, d, p.jump_count, GameState.deaths]
	g.queue_free()
	await process_frame
	return res

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	Engine.time_scale = 4.0
	var r: Array
	if not OS.get_cmdline_user_args().has("ruins_only"):
		r = await _run("res://scenes/main.tscn", func(g): return g.world.ground_point(g.world.altar_position() + Vector2(0, 1.5)), true, 160.0)
		_check("forest: autopilot reaches the altar", r[0], "t=%.0fs dist=%.1f jumps=%d" % [r[1], r[2], r[3]])
	GameState.reset(); GameState.intro_done = true
	r = await _run("res://scenes/ruins.tscn", func(g): return g.world.relic_position() + Vector3(0, 0, 1.3), false, 400.0, true)
	_check("ruins: sneaking (crouched) reaches the relic", r[0], "t=%.0fs dist=%.1f knockdowns=%d" % [r[1], r[2], r[4]])
	Engine.time_scale = 1.0
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
