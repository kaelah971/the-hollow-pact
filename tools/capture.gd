extends SceneTree
# Play the scene and save a sequence of frames, so a walk can be watched rather than guessed at.
#   godot --path . -s tools/capture.gd -- res://scenes/main.tscn out/frames 48 4 "pos=-80,44" "yaw=141" "walk=1"
# The last argument before the metas is how many frames to skip between captures.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 4:
		print("usage: capture.gd <scene> <out_dir> <count> <stride> [key=value...]")
		quit(2)
		return
	var scene_path := a[0]
	var out := a[1]
	var count := int(a[2])
	var stride := maxi(int(a[3]), 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset()
	GameState.intro_done = true
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(sc)
	for i in a.size() - 4:
		var kv: PackedStringArray = a[4 + i].split("=")
		sc.set_meta(kv[0], kv[1])
	await process_frame
	if sc.get("warming"):
		await sc.warmed
	if sc.has_method("_shot_setup"):
		sc.call("_shot_setup")
	# a clip, not a status readout: the counter would be showing the capture stall rate
	var hud := sc.get_node_or_null("HUD")
	if hud and str(sc.get_meta("hud", "1")) == "0":
		hud.visible = false
	# let the scene settle and the normal maps bake before the first frame
	for i in 30:
		await process_frame
	# slow time down for short animations: a 0.7 s draw is over before the first image is grabbed
	if sc.has_meta("slow"):
		Engine.time_scale = float(sc.get_meta("slow"))
	# a named action to trigger right before recording (action=_draw_sword, action=slash ...)
	var act := str(sc.get_meta("action", ""))
	if act != "":
		for i in 180:
			if sc.get("survival") != null:
				break
			await process_frame
		print("[capture] action=%s survival=%s" % [act, str(sc.get("survival") != null)])
		if sc.get("survival") != null:
			sc.survival.call(act)
	for i in count:
		for j in stride:
			await process_frame
		var img := root.get_texture().get_image()
		if img == null:
			print("no image at frame %d" % i)
			continue
		img.save_png("%s/f_%04d.png" % [out, i])
		if i % 10 == 0:
			print("  frame %d/%d  fps=%.0f" % [i, count, Engine.get_frames_per_second()])
	print("captured %d frames to %s" % [count, out])
	quit()
