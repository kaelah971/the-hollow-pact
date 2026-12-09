extends SceneTree
## Meshy rigged GLB (outside the import, read with GLTFDocument) -> a lean skinned scene (.scn: skeleton +
## skinned mesh, every material stripped so no 2k PBR texture ships inside it) + one albedo PNG.
## Bones are renamed to the Godot humanoid profile through a BoneMap, and the skeleton is called GeneralSkeleton,
## so the same retargeted Mixamo clips drive him as drive her.
##   godot --headless --path . -s tools/bake_rigged.gd -- <src.glb> <out_base> [tex_px] [bonemap]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(a[0], st) != OK:
		print("load failed"); quit(1); return
	var sc := doc.generate_scene(st)
	var mis := sc.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		print("no mesh"); quit(1); return
	var px := int(a[2]) if a.size() > 2 else 512
	print("[bake] scene loaded")
	# ---- bones: Mixamo names -> the humanoid profile names the clips use
	var skels := sc.find_children("*", "Skeleton3D", true, false)
	if a.size() > 3 and ResourceLoader.exists(a[3]):
		var bm: BoneMap = load(a[3])
		for s in skels:
			var sk := s as Skeleton3D
			var renamed := 0
			for b in sk.get_bone_count():
				var src := sk.get_bone_name(b)
				var prof := String(bm.find_profile_bone_name(src))
				if prof != "" and prof != src:
					sk.set_bone_name(b, prof)
					renamed += 1
			print("[bake] skeleton ", sk.name, ": renamed ", renamed, " of ", sk.get_bone_count(), " bones")
			sk.name = "GeneralSkeleton"
			# the skin binds bones by name: keep the names in step with the renamed bones
			for mi in mis:
				var skin: Skin = (mi as MeshInstance3D).skin
				if skin == null: continue
				for b in skin.get_bind_count():
					var bone := skin.get_bind_bone(b)
					if bone >= 0 and bone < sk.get_bone_count(): skin.set_bind_name(b, sk.get_bone_name(bone))
	var saved_tex := false
	for mi in mis:
		var mesh0: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh0.get_surface_count():
			var mat := mesh0.surface_get_material(s) as StandardMaterial3D
			if saved_tex or mat == null or mat.albedo_texture == null: continue
			var img: Image = mat.albedo_texture.get_image()
			if img == null: continue
			if img.is_compressed(): img.decompress()
			img.clear_mipmaps()
			img.resize(px, px, Image.INTERPOLATE_LANCZOS)
			img.save_png(a[1] + "_albedo.png")
			saved_tex = true
	# strip every material so the scene carries geometry and skinning only
	var tris := 0
	var lod_target := int(a[4]) if a.size() > 4 else 0     # optional: simplify to about this many triangles
	for mi in mis:
		var m := mi as MeshInstance3D
		m.material_override = null
		var mesh: ArrayMesh = (m.mesh as ArrayMesh).duplicate() as ArrayMesh
		var simp := ArrayMesh.new()
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
			if lod_target > 0:
				var lod_tool := SurfaceTool.new()
				lod_tool.create_from(mesh, s)
				var keep := maxi(lod_target / mesh.get_surface_count(), 100) * 3
				var new_idx: PackedInt32Array = lod_tool.generate_lod(8.0, keep)
				var out := lod_tool.commit_to_arrays()
				out[Mesh.ARRAY_INDEX] = new_idx
				simp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			mesh.surface_set_material(s, null)
		m.mesh = simp if lod_target > 0 else mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ps := PackedScene.new()
	if ps.pack(sc) != OK:
		print("pack failed"); quit(1); return
	if ResourceSaver.save(ps, a[1] + ".scn", ResourceSaver.FLAG_COMPRESS) != OK:
		print("save failed"); quit(1); return
	var final_tris := 0
	for mi in mis:
		var fmesh: Mesh = (mi as MeshInstance3D).mesh
		for s in fmesh.get_surface_count(): final_tris += (fmesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print(a[1], ".scn meshes=", mis.size(), " skeletons=", skels.size(), " source tris=", tris, " final tris=", final_tris, " tex=", saved_tex)
	sc.free()
	quit()
