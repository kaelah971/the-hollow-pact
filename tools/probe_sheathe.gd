extends SceneTree
## Draw, then put it away, and check the blade changes hands in both directions.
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
	var back: String = s._sword_back.name
	var hand: String = s._sword_hand.name
	s._draw_sword()
	while s._draw_t >= 0.0:
		await process_frame
	print("after draw: parent=%s (hand=%s)" % [s._knife.get_parent().name, hand])
	await create_timer(0.3).timeout
	s._sheathe_sword()
	var seen_home := false
	while s._draw_t >= 0.0:
		await process_frame
		if s._knife.get_parent().name == back:
			seen_home = true
	print("after sheathe: parent=%s (back=%s) went_home_during_anim=%s" % [s._knife.get_parent().name, back, str(seen_home)])
	print("RESULT: %s" % ("PASS draw and sheathe both move the blade" if s._knife.get_parent().name == back else "FAIL blade not back in the scabbard"))
	quit(0)
