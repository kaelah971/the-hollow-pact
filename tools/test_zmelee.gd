extends SceneTree
## Stress: the zombie melee scenario N times; dumps the zombie state whenever a round produces no hit.
var g: Node
func _wait(s: float) -> void:
	await create_timer(s, true, false, false).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	g = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.day_night.set_phase(1)
	g.day_night.speed = 0.0
	Engine.time_scale = 2.0
	var w: Node3D = g.world; var p: CharacterBody3D = g.player
	var tr: PackedVector2Array = w.road
	var c: Vector2 = tr[int(tr.size() * 0.75)]
	var spot: Vector3 = w.ground_point(c)
	var z: CharacterBody3D = g.zombies[0]
	for o in g.zombies:
		if o != z: o.global_position = Vector3(90, 0, 90); o.set_physics_process(false)
	var fails := 0
	var rounds := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 15
	for r in rounds:
		p.teleport(w.ground_point(w.ENTRANCE))
		await _wait(randf_range(0.2, 3.0))     # vary the phase of the zombie's think timer / wander state
		z.home = spot; z.reset_home(); z.rotation.y = 0.0
		var hits := [0]
		var cb := func(): hits[0] += 1
		z.hit_player.connect(cb)
		p.teleport(spot + Vector3(0, 0.3, 7.0))
		p.yaw = 0.0
		p.auto_input = Vector2(0, -1)
		await _wait(1.6)
		p.auto_input = Vector2.ZERO
		var t := 0.0
		var log := []
		while t < 10.0 and not g.busy:
			await _wait(0.25); t += 0.25
			if int(t * 4) % 4 == 0: log.append("t=%.1f st=%d det=%s d=%.2f atk_t=%.2f cd=%.2f sleep=%s spd=%.2f pz=%.2f" % [t, z.state, z.detects, z.distance_to_player(), z._attack_t, z._attack_cd, z._sleeping, z.speed_now, p.global_position.z - spot.z])
		z.hit_player.disconnect(cb)
		var ok: bool = hits[0] >= 2 and g.busy
		print("round %d: hits=%d knocked=%s" % [r, hits[0], g.busy])
		if not ok:
			fails += 1
			for l in log: print("   " + l)
		while g.busy: await _wait(0.5)
		GameState.respawn["ruins"] = -1
	print("RESULT: %d failure(s) of %d" % [fails, rounds])
	quit(fails)
