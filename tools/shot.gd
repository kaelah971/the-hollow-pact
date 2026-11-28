extends SceneTree
# Run a scene windowed, wait N frames, save a screenshot, quit.
# godot --path . -s tools/shot.gd -- res://scene.tscn out.png [frames] [key=value setup calls...]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))  # deterministic runs
	GameState.reset()
	GameState.intro_done = not a.has("intro=1")
	var sc: Node = (load(a[0]) as PackedScene).instantiate()
	root.add_child(sc)
	var frames := int(a[2]) if a.size() > 2 else 60
	for i in a.size() - 3:
		var kv: PackedStringArray = a[3 + i].split("=")
		sc.set_meta(kv[0], kv[1])
	await process_frame
	if sc.get("warming"): await sc.warmed
	if sc.has_method("_shot_setup"): sc.call("_shot_setup")
	for i in frames: await process_frame
	var img := root.get_texture().get_image()
	img.save_png(a[1])
	print("saved ", a[1], " fps=", Engine.get_frames_per_second(), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objs=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	quit()
