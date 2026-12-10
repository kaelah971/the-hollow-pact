extends SceneTree
## How much do the arms actually swing in each candidate walk, and in the one she uses?
func _init() -> void:
	var n: Node = (load("res://assets/anim/quaternius_anims.glb") as PackedScene).instantiate()
	root.add_child(n)
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	print("available: %s" % str(ap.get_animation_list()))
	for name in ap.get_animation_list():
		if String(name).contains("Walk") or String(name).contains("Sprint") or String(name).contains("Jog"):
			_report(String(name), ap.get_animation(name))
	for f in ["walk", "sprint", "idle", "jog_fwd"]:
		var a: Animation = load("res://anim/%s.res" % f)
		if a:
			_report("res://anim/%s.res" % f, a)
	quit()

func _report(label: String, a: Animation) -> void:
	var parts := []
	for bone in ["LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"]:
		var amp := _swing(a, bone)
		if amp >= 0.0:
			parts.append("%s %.0f deg" % [bone.replace("Upper", ""), amp])
	print("%-26s len=%.2fs  %s" % [label, a.length, ", ".join(parts)])

## Total angular travel of one bone over the clip: the angle between its extreme keys.
func _swing(a: Animation, bone: String) -> float:
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var p := String(a.track_get_path(i))
		if not p.ends_with(":" + bone):
			continue
		var n := a.track_get_key_count(i)
		if n < 2:
			return -1.0
		var lo: Quaternion = a.track_get_key_value(i, 0)
		var hi: Quaternion = lo
		var maxd := 0.0
		for k in n:
			var q: Quaternion = a.track_get_key_value(i, k)
			for j in n:
				var q2: Quaternion = a.track_get_key_value(i, j)
				maxd = maxf(maxd, rad_to_deg(absf(q.angle_to(q2))))
		return maxd
	return -1.0
