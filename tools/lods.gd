extends SceneTree
func _init() -> void:
	for p in ["res://assets/trees/dark_tree_1.glb","res://assets/trees/dark_tree_2.glb","res://assets/trees/dead_tree.glb"]:
		var n := (load(p) as PackedScene).instantiate()
		var m: ArrayMesh = n.get_node("Mesh_0").mesh
		print(p, " lods=", m.surface_get_lods(0) if m.has_method("surface_get_lods") else "?")
		n.free()
	quit()
