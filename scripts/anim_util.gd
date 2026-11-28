class_name AnimUtil
## Builds an AnimationLibrary from the humanoid-retargeted clips (res://anim/*.res, tracks "%GeneralSkeleton:<Bone>")
## re-pointed at a concrete skeleton. Root motion is removed (Root position zeroed, Hips XZ flattened) so clips
## play in place, and tracks for bones the skeleton lacks (e.g. fingers on the stalker) are dropped.

static func build_library(anim: AnimationPlayer, skeleton: Skeleton3D, clips: Array, oneshots: Array = []) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var skel_path := String(anim.get_node(anim.root_node).get_path_to(skeleton))
	for n in clips:
		var a: Animation = (load("res://anim/%s.res" % n) as Animation).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			var p := String(a.track_get_path(i))
			var bone := p.get_slice(":", 1)
			if skeleton.find_bone(bone) < 0:
				a.remove_track(i)
				continue
			a.track_set_path(i, NodePath(p.replace("%GeneralSkeleton", skel_path)))
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				if bone == "Root":
					a.remove_track(i)
				elif bone == "Hips":
					for k in a.track_get_key_count(i):
						var v: Vector3 = a.track_get_key_value(i, k)
						a.track_set_key_value(i, k, Vector3(0, v.y, 0))
		a.loop_mode = Animation.LOOP_NONE if oneshots.has(n) else Animation.LOOP_LINEAR
		lib.add_animation(n, a)
	return lib
