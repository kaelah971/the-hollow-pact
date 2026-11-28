extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://assets/zombie/zombie.glb") as PackedScene).instantiate()
	root.add_child(m)
	var skel: Skeleton3D = m.find_child("GeneralSkeleton", true, false)
	var names := []
	for i in skel.get_bone_count(): names.append(skel.get_bone_name(i))
	print("ZBONES ", names)
	var ap := AnimationPlayer.new(); root.add_child(ap); ap.root_node = ap.get_path_to(m)
	var lib := AnimUtil.build_library(ap, skel, ["walk"])
	var a: Animation = lib.get_animation("walk")
	print("ZTRACKS ", a.get_track_count(), " first=", a.track_get_path(0) if a.get_track_count() > 0 else "")
	print("ZSKELPATH ", ap.get_node(ap.root_node).get_path_to(skel))
	var lurch = load("res://scripts/zombie_lurch.gd").new()
	print("ZLURCH has method: ", lurch.has_method("_process_modification_with_delta"), " class=", lurch.get_class())
	quit()
