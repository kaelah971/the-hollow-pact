extends SceneTree
# Print an imported model's size and orientation, so a creature can be scaled and turned correctly.
#   godot --headless --path . -s tools/model_bounds.gd -- res://assets/dragon/dragon.glb
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 1:
		print("usage: model_bounds.gd <res://path.glb>")
		quit(2)
		return
	var ps: PackedScene = load(a[0])
	var n: Node3D = ps.instantiate()
	root.add_child(n)
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var meshes := 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var w: Vector3 = mi.global_transform * v
				lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
				hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
		meshes += 1
	print("meshes=%d  aabb min=%s max=%s  size=%s" % [meshes, str(lo.snapped(Vector3.ONE * 0.01)), str(hi.snapped(Vector3.ONE * 0.01)), str((hi - lo).snapped(Vector3.ONE * 0.01))])
	var skel := n.find_child("*", true, false)
	print("has_skeleton=%s" % str(n.find_children("*", "Skeleton3D", true, false).size() > 0))
	quit()
