extends SceneTree
## Meshy GLB -> lean runtime assets: the mesh (.res, no materials) + a 512 px albedo PNG.
func _init() -> void:
	for n in ["bushpig", "hyena"]:
		var sc := (load("res://assets/animals/src/%s.glb" % n) as PackedScene).instantiate()
		var mi: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
		var src: ArrayMesh = mi.mesh
		var mat := src.surface_get_material(0) as StandardMaterial3D
		var img: Image = mat.albedo_texture.get_image()
		if img.is_compressed(): img.decompress()
		img.clear_mipmaps()
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/animals/%s_albedo.png" % n)
		var arr := src.surface_get_arrays(0)
		var m := ArrayMesh.new()
		var keep := []
		keep.resize(Mesh.ARRAY_MAX)
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]: keep[k] = arr[k]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, keep)
		ResourceSaver.save(m, "res://assets/animals/%s_mesh.res" % n, ResourceSaver.FLAG_COMPRESS)
		print(n, " verts=", (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " aabb=", m.get_aabb())
		sc.free()
	quit()
