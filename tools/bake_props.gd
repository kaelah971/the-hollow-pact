extends SceneTree
## Meshy GLB (outside the import, read with GLTFDocument) -> lean runtime mesh (.res, no materials) + albedo PNG.
##   godot --headless --path . -s tools/bake_props.gd -- <src.glb> <out_base> [tex_px]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(a[0]) if a[0].begins_with("res://") else a[0], st) != OK:
		print("load failed"); quit(1); return
	var sc := doc.generate_scene(st)
	var mi: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var src: ArrayMesh = mi.mesh
	var px := int(a[2]) if a.size() > 2 else 512
	var mat := src.surface_get_material(0) as StandardMaterial3D
	var img: Image = mat.albedo_texture.get_image()
	if img.is_compressed(): img.decompress()
	img.clear_mipmaps()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	img.save_png(a[1] + "_albedo.png")
	var arr := src.surface_get_arrays(0)
	var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else mi.transform
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		verts[i] = xf * verts[i]; norms[i] = (xf.basis * norms[i]).normalized()
	var keep := []
	keep.resize(Mesh.ARRAY_MAX)
	keep[Mesh.ARRAY_VERTEX] = verts; keep[Mesh.ARRAY_NORMAL] = norms
	keep[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]; keep[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, keep)
	ResourceSaver.save(m, a[1] + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
	print(a[1], " verts=", verts.size(), " tris=", (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " aabb=", m.get_aabb())
	sc.free()
	quit()
