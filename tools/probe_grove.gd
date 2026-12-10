extends SceneTree
## Walk her through the woods for a while and count every moment she is inside a trunk.
## The single-trunk test passed while the user still saw her pass through trees, so this walks a path.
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
	var obs = g.world.obstacles
	var inside := 0
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var t := 0.0
	var dirs := [0.0, PI * 0.5, PI, PI * 1.5]
	for d in dirs:
		p.teleport(g.world.ground_point(Vector2(-30, 0)) + Vector3(0, 0.5, 0))
		p.yaw = d
		p.auto_input = Vector2(0, -1)
		p.auto_sprint = false
		t = 0.0
		while t < 14.0:
			await process_frame
			t += 0.016
			var q := Vector2(p.global_position.x, p.global_position.z)
			for o in obs.query(q, 4.0):
				var dist: float = Vector2(o.x - q.x, o.y - q.y).length()
				if dist < o.z - 0.05:
					inside += 1
					var pen: float = o.z - dist
					if pen > worst:
						worst = pen
						worst_at = p.global_position
					break
	p.auto_input = Vector2.ZERO
	print("frames inside a trunk: %d, deepest overlap %.2f m at %s" % [inside, worst, str(worst_at.snapped(Vector3.ONE * 0.1))])
	print("RESULT: %s" % ("FAIL she passes through trunks" if inside > 30 else "PASS trees are solid"))
	quit(0)
