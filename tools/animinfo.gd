extends SceneTree
func _init() -> void:
	for p in ["res://anim/idle.res", "res://anim/walk.res", "res://anim/sprint.res", "res://anim/jog_fwd.res"]:
		var a: Animation = load(p)
		print(p, " len=", a.length, " loop=", a.loop_mode, " tracks=", a.get_track_count())
	var a: Animation = load("res://anim/walk.res")
	for i in min(5, a.get_track_count()): print(a.track_get_path(i), " type=", a.track_get_type(i))
	var n := (load("res://assets/player/female.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = n.find_child("GeneralSkeleton", true, false)
	print("player skel: ", sk.get_bone_count(), " ", sk.get_bone_name(0), ",", sk.get_bone_name(1), ",", sk.get_bone_name(5))
	n.free(); quit()
