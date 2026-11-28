extends SceneTree
func _init() -> void:
	for p in OS.get_cmdline_user_args():
		var n := (load(p) as PackedScene).instantiate()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m: Material = mi.mesh.surface_get_material(0)
			print(p, " ", mi.name, " mat=", m, " override=", mi.get_surface_override_material(0))
			if m is BaseMaterial3D:
				print("   albedo_tex=", m.albedo_texture, " normal=", m.normal_texture, " rough_tex=", m.roughness_texture, " col=", m.albedo_color)
		n.free()
	quit()
