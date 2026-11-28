extends SceneTree
func _init() -> void:
	var n := (load("res://assets/trees/dark_tree_2.glb") as PackedScene).instantiate()
	var m: ArrayMesh = n.get_node("Mesh_0").mesh
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.index()
	for nd in [1.0, 3.0, 25.0, 180.0]:
		var target := 2000
		var idx: PackedInt32Array = st.generate_lod(nd, target * 3)
		print("nd ", nd, " -> tris ", idx.size() / 3)
	n.free(); quit()
