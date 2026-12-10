extends SceneTree
## What is actually inside the walk clip, and does the skeleton have the bones it drives?
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await create_timer(0.5).timeout
	var p: Node = g.player
	var skel: Skeleton3D = p.model.find_child("GeneralSkeleton", true, false)
	for ap in p.find_children("*", "AnimationPlayer", true, false):
		print("AnimationPlayer at %s playing=%s speed=%.2f autoplay=%s" % [ap.get_path(), str(ap.current_animation) if ap.has_method("get_current_animation") else "?", ap.speed_scale, str(ap.autoplay)])
	for anim_node in p.find_children("*", "AnimationTree", true, false):
		print("AnimationTree at %s active=%s" % [anim_node.get_path(), str(anim_node.active)])
	var anim: AnimationPlayer = p.anim
	print("skeleton bones: %d" % skel.get_bone_count())
	var names := []
	for i in skel.get_bone_count():
		names.append(skel.get_bone_name(i))
	print("bones: %s" % str(names))
	for clip in ["walk", "sprint", "idle"]:
		var a: Animation = anim.get_animation(clip) if anim.has_animation(clip) else null
		if a == null:
			print("[%s] MISSING" % clip)
			continue
		print("[%s] length=%.2fs tracks=%d loop=%d" % [clip, a.length, a.get_track_count(), a.loop_mode])
		var bones := []
		for i in a.get_track_count():
			var path := String(a.track_get_path(i))
			bones.append(path.get_slice(":", 1))
		print("   drives: %s" % str(bones))
	p.auto_input = Vector2(0, -1)
	await create_timer(0.8).timeout
	print("[walking] clip=%s crouched=%s speed=%.2f sprinting=%s" % [p.anim.current_animation, str(p.crouched), Vector2(p.velocity.x, p.velocity.z).length(), str(p.sprinting)])
	p.auto_sprint = true
	await create_timer(0.8).timeout
	print("[running] clip=%s crouched=%s speed=%.2f sprinting=%s" % [p.anim.current_animation, str(p.crouched), Vector2(p.velocity.x, p.velocity.z).length(), str(p.sprinting)])
	p.auto_input = Vector2.ZERO
	await create_timer(0.8).timeout
	print("[idle] clip=%s" % p.anim.current_animation)
	quit(0)
