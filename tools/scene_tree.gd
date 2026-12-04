extends SceneTree
## Prints the node tree of a scene/resource: godot --headless --path . -s tools/scene_tree.gd -- <path>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var ps: PackedScene = load(a[0])
	if ps == null:
		print("not a PackedScene: ", a[0]); quit(1); return
	_dump(ps.instantiate(), 0)
	quit()

func _dump(n: Node, d: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var m: Mesh = (n as MeshInstance3D).mesh
		extra = " mesh=%s surfaces=%d skin=%s mat0=%s" % [m.get_class(), m.get_surface_count() if m else -1,
			str((n as MeshInstance3D).skin != null), str(m.surface_get_material(0)) if m else "-"]
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		extra = " bones=%d first=%s" % [sk.get_bone_count(), sk.get_bone_name(0) if sk.get_bone_count() > 0 else "-"]
	print("  ".repeat(d), n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children(): _dump(c, d + 1)
