extends SceneTree
## The retargeted clips carry a constant pose offset: she leans forward with her arms held in front, which
## is the difference between the source rig's rest pose and hers, baked into every key.
##
## For a cyclic locomotion clip the *average* pose over the cycle is the neutral stance (a walk swings the
## arms both ways, so they average to hanging). Measuring that average and removing it puts her back on her
## own rest pose while leaving the swing intact.
##
##   godot --headless --path . -s tools/fix_clips.gd

const CLIPS := ["walk", "sprint", "idle", "crouch_fwd", "crouch_idle"]


func _init() -> void:
	for n in CLIPS:
		var path := "res://anim/%s.res" % n
		var a: Animation = (load(path) as Animation).duplicate(true)
		if a == null:
			print("%s missing" % n)
			continue
		var fixed := 0
		for i in a.get_track_count():
			if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var keys := a.track_get_key_count(i)
			if keys < 2:
				continue
			# average the cycle, keeping the quaternions on one hemisphere
			var mean := Quaternion.IDENTITY
			for k in keys:
				var q: Quaternion = a.track_get_key_value(i, k)
				if mean.dot(q) < 0.0:
					q = Quaternion(-q.x, -q.y, -q.z, -q.w)
				mean = mean + q
			if mean.length() < 0.0001:
				continue
			mean = mean.normalized()
			var fix := mean.inverse()
			for k in keys:
				var q: Quaternion = a.track_get_key_value(i, k)
				var nq := fix * q
				a.track_set_key_value(i, k, nq)
			fixed += 1
		ResourceSaver.save(a, path)
		print("%s: %d rotation tracks recentred" % [n, fixed])
	quit()
