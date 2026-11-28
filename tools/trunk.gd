extends SceneTree
func _init() -> void:
	for p in ["res://assets/trees/dark_tree_1.glb","res://assets/trees/dark_tree_2.glb","res://assets/trees/dead_tree.glb"]:
		var n: Node = (load(p) as PackedScene).instantiate()
		var mi: MeshInstance3D = n.get_node("Mesh_0")
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lo := INF
		for q in v: lo = min(lo, q.y)
		var s := Vector3(); var c := 0; var mx := 0.0
		for q in v:
			if q.y < lo + 1.2: s += q; c += 1
		s /= c
		for q in v:
			if q.y < lo + 1.2: mx = max(mx, Vector2(q.x - s.x, q.z - s.z).length())
		print(p, " base_y=", lo, " trunk_center=", s, " base_radius=", mx, " verts=", v.size(), " tris=", mi.mesh.surface_get_array_index_len(0)/3)
		n.free()
	quit()
