extends SceneTree
## Exaggerates a locomotion clip: the pack's walk swings the arms 32 degrees and pitches her forward, which
## reads as stiff. This scales each bone's deviation from its cycle mean, so the swing gets bigger without
## touching the pose it averages to, and lifts the spine so she stands up.
##
##   godot --headless --path . -s tools/exaggerate.gd

const ARM_BONES := ["LeftUpperArm", "RightUpperArm", "LeftForeArm", "RightForeArm"]
const LEG_BONES := ["LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]
const SPINE_BONES := ["Spine", "Spine1", "Spine2", "Chest", "UpperChest", "Neck", "Head"]

const ARM_GAIN := 1.45
const LEG_GAIN := 1.15
const LIFT_DEG := -5.0        # pitch the spine back to undo the hunch

func _init() -> void:
	for n in ["walk", "sprint"]:
		var path := "res://anim/%s.res" % n
		var a: Animation = (load(path) as Animation).duplicate(true)
		var touched := 0
		for i in a.get_track_count():
			if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var bone := String(a.track_get_path(i)).get_slice(":", 1)
			var gain := 1.0
			if ARM_BONES.has(bone): gain = ARM_GAIN
			elif LEG_BONES.has(bone): gain = LEG_GAIN
			var keys := a.track_get_key_count(i)
			if keys < 2: continue
			var mean := Quaternion.IDENTITY
			for k in keys:
				var q: Quaternion = a.track_get_key_value(i, k)
				if mean.dot(q) < 0.0: q = Quaternion(-q.x, -q.y, -q.z, -q.w)
				mean = mean + q
			if mean.length() < 0.0001: continue
			mean = mean.normalized()
			for k in keys:
				var q: Quaternion = a.track_get_key_value(i, k)
				var delta := mean.inverse() * q          # how far this key is from the cycle's average
				var bigger := Quaternion.IDENTITY.slerp(delta, gain)
				a.track_set_key_value(i, k, (mean * bigger).normalized())
			if SPINE_BONES.has(bone):
				for k in keys:
					var q2: Quaternion = a.track_get_key_value(i, k)
					a.track_set_key_value(i, k, (q2 * Quaternion(Vector3.RIGHT, deg_to_rad(LIFT_DEG))).normalized())
			touched += 1
		ResourceSaver.save(a, path)
		print("%s: %d tracks exaggerated" % [n, touched])
	quit()
