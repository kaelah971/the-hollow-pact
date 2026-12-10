extends SceneTree
## How wide is a tree at the ground, where she actually collides with it?
## worlds.gd measures 0.85 m "at chest height"; the roots flare far wider, and that gap is what makes her
## look like she walks into the bark.
func _init() -> void:
	for f in ["res://assets/trees/dark_tree_1.glb", "res://assets/trees/dark_tree_2.glb", "res://assets/trees/dead_tree.glb"]:
		var n: Node = (load(f) as PackedScene).instantiate()
		root.add_child(n)
		var base_r := 0.0
		var chest_r := 0.0
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		var height := 0.0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				var v: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for p in v:
					var w: Vector3 = m.global_transform * p
					lo.x = minf(lo.x, w.x); lo.y = minf(lo.y, w.z)
					hi.x = maxf(hi.x, w.x); hi.y = maxf(hi.y, w.z)
					height = maxf(height, w.y)
					var d := Vector2(w.x, w.z).length()
					if w.y < 0.8: base_r = maxf(base_r, d)
					if absf(w.y - 1.4) < 0.25: chest_r = maxf(chest_r, d)
		print("%s  height %.2f  radius at the base %.2f m, at chest height %.2f m" % [
			f.get_file(), height, base_r, chest_r])
		n.queue_free()
	quit()
