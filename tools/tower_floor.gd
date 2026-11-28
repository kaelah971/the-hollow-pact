extends SceneTree
func _init() -> void:
	GameState.reset()
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await physics_frame
	await physics_frame
	var w: Node3D = g.world
	w.obstacles.anchors = [g.player]
	g.player.teleport(w.ground_point(w.TOWER_POS))
	w.obstacles.refresh()
	await physics_frame
	await physics_frame
	var q := PhysicsRayQueryParameters3D.new()
	for off in [Vector2(0, 0), Vector2(0, 3), Vector2(0, 5.2), Vector2(0, 6.5)]:
		var p: Vector2 = w.TOWER_POS + off
		q.from = Vector3(p.x, 30, p.y); q.to = Vector3(p.x, -30, p.y); q.collision_mask = 1
		q.exclude = [g.player.get_rid()]
		var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(q)
		print("FLOOR off=", off, " hit_y=", hit.get("position", Vector3.ZERO).y, " terrain=", w.height(p.x, p.y), " collider=", hit.get("collider"))
	quit()
