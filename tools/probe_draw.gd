extends SceneTree
## Drive the draw headlessly and report what the state machine does each frame.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	var s = g.survival
	print("knife parent before: %s" % s._knife.get_parent().name)
	s._draw_sword()
	for i in 90:
		await process_frame
		if i % 6 == 0:
			print("f%02d t=%.2f stage=%d parent=%s" % [i, s._draw_t, s._draw_stage, s._knife.get_parent().name])
		if s._draw_t < 0.0:
			print("done at frame %d, parent=%s pos=%s" % [i, s._knife.get_parent().name, str(s._knife.position)])
			break
	quit(0)
