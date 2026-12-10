extends SceneTree
## Bakes a glb's mesh into a native .res and reports its bounds, so a model can be oriented and sized
## before it is planted in the scene.
##   godot --headless --path . -s tools/bake_mesh.gd -- res://assets/weapons/sword.glb res://assets/weapons/sword_mesh.res
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		print("usage: bake_mesh.gd <glb> <res>")
		quit(2)
		return
	var n: Node = (load(a[0]) as PackedScene).instantiate()
	root.add_child(n)
	var mi: MeshInstance3D = null
	for m in n.find_children("*", "MeshInstance3D", true, false):
		mi = m
		break
	if mi == null:
		print("no mesh")
		quit(1)
		return
	var src: Mesh = mi.mesh
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := src.surface_get_material(s)
		if mat == null:
			mat = mi.get_active_material(s)
		if mat:
			out.surface_set_material(out.get_surface_count() - 1, mat.duplicate())
	var ab := out.get_aabb()
	print("baked %d surface(s) aabb pos=%s size=%s" % [out.get_surface_count(), str(ab.position.snapped(Vector3.ONE * 0.001)), str(ab.size.snapped(Vector3.ONE * 0.001))])
	print("save: %d" % ResourceSaver.save(out, a[1]))
	n.queue_free()
	quit()
