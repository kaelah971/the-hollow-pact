extends SceneTree
# Bake the water normal map and save it, so the spectrum can be looked at directly.
#   godot --path . -s tools/bake_test.gd -- screenshots
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0] if a.size() > 0 else "screenshots"
	await process_frame
	var host := Node.new()
	root.add_child(host)
	var WN := load("res://scripts/water_normals.gd")
	var tex = await WN.bake(host, 1.0)
	if tex == null:
		print("BAKE FAILED: null")
	else:
		var img: Image = tex.get_image()
		img.save_png("%s/water_nor.png" % dir)
		var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		print("baked %s  centre=%s  mips=%d" % [str(img.get_size()), str(c), img.get_mipmap_count()])
	quit()
