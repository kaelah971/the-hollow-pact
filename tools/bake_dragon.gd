extends SceneTree
## Bakes the Meshy dragon's mesh (and its material) into a native .res.
## The .glb instanced directly never draws in the Compatibility renderer; a mesh saved as a resource may.
func _init() -> void:
	var n: Node = (load("res://assets/dragon/dragon.glb") as PackedScene).instantiate()
	root.add_child(n)
	var mi: MeshInstance3D = null
	for m in n.find_children("*", "MeshInstance3D", true, false):
		mi = m
		break
	if mi == null:
		print("no mesh in the glb")
		quit(1)
		return
	var mesh: Mesh = mi.mesh
	print("source mesh surfaces=%d aabb=%s" % [mesh.get_surface_count(), str(mesh.get_aabb().size)])
	# rebuild into a plain ArrayMesh so nothing from the importer rides along
	var rebuilt := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := mesh.surface_get_material(s)
		if mat == null:
			mat = mi.get_active_material(s)
		if mat:
			var copy := mat.duplicate()
			if copy is BaseMaterial3D:
				(copy as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, copy)
	print("rebuilt surfaces=%d aabb=%s" % [rebuilt.get_surface_count(), str(rebuilt.get_aabb().size)])
	var err := ResourceSaver.save(rebuilt, "res://assets/dragon/dragon_mesh.res")
	print("save: %d" % err)
	n.queue_free()
	quit()
