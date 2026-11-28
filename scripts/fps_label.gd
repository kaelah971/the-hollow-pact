extends Label

func _process(_d: float) -> void:
	text = "FPS: %d" % Engine.get_frames_per_second()
