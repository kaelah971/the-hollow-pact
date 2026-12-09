extends "res://scripts/thief.gd"
## The thief lord: the man who scattered the relics and kept the last one for himself. Bigger, harder to put down
## (three bullets, six arrows, twelve knife blows), and marked with a red lantern-glow so he reads as the one to kill.

func _ready() -> void:
	super()
	hp = 14
	model.scale = Vector3.ONE * 1.12
	_mat.albedo_color = Color(0.3, 0.22, 0.2)
	var glow := Sprite3D.new()
	glow.texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = 0.02
	glow.modulate = Color(1.0, 0.35, 0.25, 0.5)
	glow.shaded = false
	glow.transparent = true
	glow.position = Vector3(0, 1.5, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
