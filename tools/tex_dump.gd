extends SceneTree
# Save the procedural marsh textures so their art can be inspected.
#   godot --headless --path . -s tools/tex_dump.gd -- screenshots
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0] if a.size() > 0 else "screenshots"
	var T := load("res://scripts/marsh_tex.gd")
	var sets := {"blades": T.blade_atlas(), "leaf": T.leaf_cluster(), "moss": T.moss(), "mist": T.mist(), "sun": T.sun()}
	for k in sets:
		var t: Texture2D = sets[k]
		var img := t.get_image()
		img.save_png("%s/tex_%s.png" % [dir, k])
		# and a composite view, so a bright texture can be judged when it is meant to be transparent
		var comp := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var bg := Color(0.9, 0.15, 0.5)      # magenta: nothing is magenta by accident
				comp.set_pixel(x, y, bg.lerp(Color(c.r, c.g, c.b), c.a))
		comp.save_png("%s/tex_%s_comp.png" % [dir, k])
		print("saved %s/tex_%s.png %dx%d" % [dir, k, img.get_width(), img.get_height()])
	quit()
