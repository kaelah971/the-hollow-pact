extends SceneTree
func _init() -> void:
	GameState.clear(); GameState.reset()
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	for i in g.lanterns.size():
		GameState.respawn["ruins"] = i
		var rp: Vector3 = g.respawn_point()
		print("LANTERN %d at %s respawn %s blocked=%s" % [i, g.lanterns[i].global_position.snapped(Vector3.ONE * 0.1), rp.snapped(Vector3.ONE * 0.1), g.world.obstacles.is_blocked(Vector2(rp.x, rp.z), 0.35)])
		g.player.teleport(rp)
		await create_timer(1.0).timeout
		print("   after 1s: moved %.2f" % Vector2(g.player.global_position.x - rp.x, g.player.global_position.z - rp.z).length())
	quit()
