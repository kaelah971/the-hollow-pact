extends Node3D
func _shot_setup() -> void:
	var p := $Player
	match String(get_meta("mode", "idle")):
		"walk": p.auto_input = Vector2(0, -1)
		"run": p.auto_input = Vector2(0, -1); p.auto_sprint = true
		"front": p.yaw = PI; p.pitch = -0.1
