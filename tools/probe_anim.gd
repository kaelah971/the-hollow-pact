extends SceneTree
## Which skeleton actually deforms her mesh, and does posing its bones change anything?
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await create_timer(0.4).timeout
	var p: Node = g.player
	print("model=%s" % str(p.model))
	for sk in p.model.find_children("*", "Skeleton3D", true, false):
		print("SKEL %s bones=%d parent=%s" % [sk.get_path(), sk.get_bone_count(), sk.get_parent().name])
	# which node does the skinned mesh point at?
	for mi in p.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var skel_path := ""
		if m.skin != null:
			skel_path = str(m.skeleton)
		print("MESH %s skin=%s skeleton=%s" % [m.get_path(), str(m.skin != null), skel_path])
	var ap: AnimationPlayer = p.anim
	print("anim root=%s current=%s mode=%d" % [ap.root_node, ap.current_animation, ap.callback_mode_process])
	quit(0)
