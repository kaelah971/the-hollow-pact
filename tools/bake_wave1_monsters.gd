extends SceneTree
## Wave 1 monster bake: Meshy GLB (outside Godot's import, read with GLTFDocument)
## -> lean runtime assets for STATIC monsters in assets/hollow_pact/monsters/<kind>/:
##      <kind>_mesh.res   (ArrayMesh: vertex/normal/uv/index only, no materials) 
##      <kind>_albedo.png (albedo texture, downscaled)
## Skinned/rigged kinds are reported and skipped here (they go through the rigged bake path).
##   godot --headless --path . -s tools/bake_wave1_monsters.gd [-- kind1 kind2 ...] [--px=1024]

const KINDS := ["skullhorn_satyr", "abyssal_lurker", "void_reaper", "void_sorceress", "dusksaw_assassin", "blade_summoner",
	"jaw_stalker", "forest_colossus", "infernal_ravager", "tusked_behemoth", "smoke_wraith", "gorgon", "blue_tail_ninja", "storm_ape",
	"dark_ring_angel", "lantern_moth_fae", "obsidian_brute", "frost_yeti"]

func _init() -> void:
	var want: Array = []
	var px := 1024
	for arg in OS.get_cmdline_user_args():
		var s := String(arg)
		if s.begins_with("--px="):
			px = int(s.substr(5))
		else:
			want.append(s)
	var kinds: Array = want if not want.is_empty() else KINDS
	for kind in kinds:
		var src_abs := ProjectSettings.globalize_path("res://assets/hollow_pact/monsters/%s/src/%s.glb" % [kind, kind])
		if not FileAccess.file_exists(src_abs):
			print(kind, ": no source glb yet, skipping")
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(src_abs, st) != OK:
			print(kind, ": GLTF load failed")
			continue
		var sc := doc.generate_scene(st)
		var mis := sc.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			print(kind, ": no MeshInstance3D")
			sc.free()
			continue
		var skels := sc.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			print(kind, ": RIGGED scene (%d skeleton(s)) — static bake skipped; use the rigged path" % skels.size())
			sc.free()
			continue
		var out_dir := "res://assets/hollow_pact/monsters/%s/" % kind
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
		var mi := mis[0] as MeshInstance3D
		var src := mi.mesh as ArrayMesh
		if src == null:
			print(kind, ": mesh is not ArrayMesh")
			sc.free()
			continue
		# Albedo: first surface material with an albedo texture -> downscaled PNG
		var albedo_saved := false
		for s in src.get_surface_count():
			var mat := src.surface_get_material(s) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null or albedo_saved:
				continue
			var img: Image = mat.albedo_texture.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			if img.get_width() != px or img.get_height() != px:
				img.resize(px, px, Image.INTERPOLATE_LANCZOS)
			img.save_png(ProjectSettings.globalize_path(out_dir + kind + "_albedo.png"))
			albedo_saved = true
		# Lean mesh: keep only geometry arrays (no materials/textures baked in)
		var m := ArrayMesh.new()
		for s in src.get_surface_count():
			var arr := src.surface_get_arrays(s)
			var keep := []
			keep.resize(Mesh.ARRAY_MAX)
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				keep[k] = arr[k]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, keep)
		var err := ResourceSaver.save(m, out_dir + kind + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
		var ab := m.get_aabb()
		print("%s: surfaces=%d aabb pos=%s size=%s albedo=%s save=%d" % [kind, m.get_surface_count(), str(ab.position.snapped(Vector3.ONE * 0.001)), str(ab.size.snapped(Vector3.ONE * 0.001)), str(albedo_saved), err])
		sc.free()
	quit()
