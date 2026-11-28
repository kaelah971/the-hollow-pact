extends SceneTree
func _init() -> void:
	for p in ["res://assets/zombie/zombie_Image_0.jpg", "res://assets/ruins/tower_0.jpg", "res://assets/player/female_normal.png", "res://assets/player/female_texture_0.png"]:
		var t: Texture2D = load(p)
		var img := t.get_image()
		print(p, " size=", t.get_size(), " fmt=", img.get_format() if img else -1, " mips=", img.has_mipmaps() if img else false)
	quit()
