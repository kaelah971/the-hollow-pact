extends SceneTree
## Compare the rest pose of the rig the clips were authored on with hers, bone by bone.
## If they differ, every clip inherits that difference as a constant lean.
func _init() -> void:
	_run.call_deferred()

func _rest_of(path: String, hint: String) -> Dictionary:
	var n: Node = (load(path) as PackedScene).instantiate()
	root.add_child(n)
	var sk: Skeleton3D = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		if hint == "" or String(s.name).contains(hint):
			sk = s
			break
	if sk == null:
		n.queue_free()
		return {}
	var out := {}
	for i in sk.get_bone_count():
		out[sk.get_bone_name(i)] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
	print("%s: %d bones" % [path, out.size()])
	n.queue_free()
	return out

func _run() -> void:
	var src := _rest_of("res://assets/anim/quaternius_anims.glb", "")
	var tgt := _rest_of("res://assets/player/female.glb", "")
	if src.is_empty() or tgt.is_empty():
		print("could not read both rigs")
		quit(1)
		return
	var common := 0
	var worst := []
	for b in tgt:
		if not src.has(b):
			continue
		common += 1
		var a: Quaternion = src[b]
		var c: Quaternion = tgt[b]
		var ang := rad_to_deg(a.angle_to(c))
		if ang > 5.0:
			worst.append("%s %.0f deg" % [b, ang])
	worst.sort()
	print("bones in common: %d, of which %d differ by more than 5 degrees" % [common, worst.size()])
	var shown := 0
	for w in worst:
		print("   %s" % w)
		shown += 1
		if shown >= 12:
			break
	quit(0)
