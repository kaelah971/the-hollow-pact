extends SceneTree
# godot --headless -s tools/inspect.gd -- res://a.glb ...
func _dump(n: Node, d: int) -> void:
	var s := "  ".repeat(d) + n.name + " <" + n.get_class() + ">"
	if n is MeshInstance3D: s += " aabb=" + str(n.get_aabb()) + " surf=" + str(n.mesh.get_surface_count())
	if n is Skeleton3D: s += " bones=" + str(n.get_bone_count())
	if n is AnimationPlayer: s += " anims=" + str(n.get_animation_list())
	if n is Node3D: s += " xf_basis_scale=" + str((n as Node3D).transform.basis.get_scale())
	print(s)
	if d < 4:
		for c in n.get_children(): _dump(c, d + 1)
func _init() -> void:
	for p in OS.get_cmdline_user_args():
		var ps: PackedScene = load(p)
		print("== ", p); _dump(ps.instantiate(), 0)
	quit()
