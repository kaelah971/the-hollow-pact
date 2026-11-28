extends SceneTree
func _init() -> void:
	for p in ["res://scenes/props/tree_dark_2.tscn", "res://scenes/props/tree_dark_1.tscn", "res://scenes/props/tree_dead.tscn"]:
		var sc: Node3D = (load(p) as PackedScene).instantiate()
		var model: Node3D = sc.get_node("model")
		var mi: MeshInstance3D = model.get_node("Mesh_0")
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for band in [[0.4, 0.9], [1.0, 1.6], [2.0, 2.6]]:
			var ds: Array = []
			for q in v:
				var w: Vector3 = model.transform * q
				if w.y > band[0] and w.y < band[1] and Vector2(w.x, w.z).length() < 4.0:
					ds.append(Vector2(w.x, w.z).length())
			ds.sort()
			if ds.size() > 0:
				print(p.get_file(), " y", band, " n=", ds.size(), " r50=%.2f r85=%.2f r95=%.2f" % [ds[ds.size() / 2], ds[int(ds.size() * 0.85)], ds[int(ds.size() * 0.95)]])
		sc.free()
	quit()
