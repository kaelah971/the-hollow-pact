extends SceneTree
## Visual check (windowed, desktop): load an area, run test commands, screenshot.
##   godot --path . -s tools/vis.gd -- out.png "surv toloot;wait 2;surv give branch 6" [area]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset(); GameState.intro_done = true
	var scene := "res://scenes/ruins.tscn" if a.size() > 2 and a[2] == "ruins" else "res://scenes/main.tscn"
	var sc: Node = (load(scene) as PackedScene).instantiate()
	root.add_child(sc)
	await process_frame
	if sc.get("warming"): await sc.warmed
	for c in a[1].split(";"):
		c = c.strip_edges()
		if c.begins_with("wait "):
			await create_timer(float(c.substr(5))).timeout
		elif c.begins_with("phase "):
			sc.day_night.set_phase(int(c.substr(6)))
		elif c.begins_with("call "):   # call survival method
			sc.survival.call(c.substr(5))
		elif c.begins_with("eval "):
			var e := Expression.new(); e.parse(c.substr(5), ["g", "sv"]); e.execute([sc, sc.survival])
		else:
			sc._on_js_cmd([c])
	for i in 20: await process_frame
	root.get_texture().get_image().save_png(a[0])
	print("saved ", a[0])
	quit()
