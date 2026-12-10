extends SceneTree
## Walk her straight at a tree trunk and see whether it stops her.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await create_timer(1.0).timeout
	var p: CharacterBody3D = g.player
	var w = g.world
	var obs = w.obstacles
	# nearest trunk-sized obstacle to her
	var best = null
	var bd := 1e9
	for o in obs.query(Vector2(p.global_position.x, p.global_position.z), 30.0):
		var d := Vector2(o.x - p.global_position.x, o.y - p.global_position.z).length()
		if d < bd and o.z > 0.2:
			bd = d
			best = o
	if best == null:
		print("no obstacle found")
		quit(1)
		return
	print("nearest trunk at (%.1f, %.1f) r=%.2f, %.1f m away" % [best.x, best.y, best.z, bd])
	# stand 3 m from it and walk right at it
	var to := Vector2(best.x - p.global_position.x, best.y - p.global_position.z).normalized()
	var start := Vector2(best.x, best.y) - to * 3.0
	p.teleport(w.ground_point(start) + Vector3(0, 0.4, 0))
	await create_timer(0.5).timeout
	p.yaw = atan2(-to.x, -to.y)
	var before := Vector2(p.global_position.x - best.x, p.global_position.z - best.y).length()
	p.auto_input = Vector2(0, -1)
	p.auto_sprint = true
	await create_timer(2.5).timeout
	p.auto_input = Vector2.ZERO
	p.auto_sprint = false
	var after := Vector2(p.global_position.x - best.x, p.global_position.z - best.y).length()
	print("distance to trunk: %.2f m -> %.2f m (trunk radius %.2f)" % [before, after, best.z])
	# did she end up on the far side?
	var side_before := (Vector2(best.x, best.y) - Vector2(start.x, start.y)).normalized()
	var rel := Vector2(p.global_position.x - best.x, p.global_position.z - best.y)
	var passed := rel.dot(side_before) > 0.0
	print("passed through the trunk: %s" % str(passed))
	print("RESULT: %s" % ("FAIL she walks through trunks" if passed or after < best.z else "PASS the trunk stopped her"))
	quit(0)
