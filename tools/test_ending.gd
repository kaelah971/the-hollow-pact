extends SceneTree
## Reproduces the web ending flow: restored night save -> altar hook -> walk forward.
func _init() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string('{"version":1,"time":480.0,"lantern":0,"deaths":0,"won":false}'); f.close()
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_meta("phase", "4"); g.set_meta("altar", "5")
	g._shot_setup()
	var p: CharacterBody3D = g.player
	print("start altar dist=%.2f stalker dist=%.1f grace=%.1f" % [g._altar_distance(), g.stalker.distance_to_player(), g.stalker.grace])
	p.auto_input = Vector2(0, -1)
	for i in 40:
		await create_timer(0.1).timeout
		if i % 5 == 0:
			print("t=%.1f altar=%.2f pos=%s vel=%.2f stalker=%.1f won=%s busy=%s ctl=%s" % [i * 0.1, g._altar_distance(), p.global_position.snapped(Vector3.ONE * 0.1), p.velocity.length(), g.stalker.distance_to_player(), g.won, g.busy, p.controls_enabled])
	g.clear_progress()
	quit()
