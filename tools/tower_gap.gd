extends SceneTree
func _init() -> void:
	GameState.reset()
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	var w: Node3D = g.world
	var line := ""
	for deg in range(0, 360, 10):
		var a := deg_to_rad(deg)
		var free := 0
		for r in [4.5, 5.0, 5.5, 6.0]:
			var p: Vector2 = w.TOWER_POS + Vector2(cos(a), sin(a)) * r
			if not w.obstacles.is_blocked(p, 0.3): free += 1
		line += "%d:%d " % [deg, free]
	print("GAP ", line)
	var inner := 0
	for i in 20:
		var a := TAU * i / 20.0
		if not w.obstacles.is_blocked(w.TOWER_POS + Vector2(cos(a), sin(a)) * 2.5, 0.3): inner += 1
	print("INNER free samples at r=2.5: ", inner, "/20  centre blocked=", w.obstacles.is_blocked(w.TOWER_POS, 0.3))
	quit()
