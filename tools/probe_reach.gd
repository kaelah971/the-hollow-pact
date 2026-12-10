extends SceneTree
## Find the arm angles that put her hand on the sword's grip.
## Guessing Euler angles against renders is slow and blind; the skeleton can just tell us where the hand
## ends up, so this searches the angles and reports the best.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	var p: Node = g.player
	var surv = g.survival
	var skel: Skeleton3D = p.model.find_child("GeneralSkeleton", true, false)
	var up := skel.find_bone("RightUpperArm")
	var lo := skel.find_bone("RightLowerArm")
	var hd := skel.find_bone("RightHand")
	var target_world: Vector3 = surv._sword_back.global_transform.origin + surv._sword_back.global_transform.basis * Vector3(0.04, 0.16, -0.13)
	var target: Vector3 = skel.global_transform.affine_inverse() * target_world
	print("grip target %s  shoulder %s" % [str(target.snapped(Vector3.ONE * 0.01)), str(skel.get_bone_global_pose(up).origin.snapped(Vector3.ONE * 0.01))])
	var base_up := skel.get_bone_pose_rotation(up)
	var base_lo := skel.get_bone_pose_rotation(lo)
	var best := 1e9
	var best_a := Vector3.ZERO
	var best_b := 0.0
	for ax in range(-185, -139, 5):
		for az in range(-105, -54, 5):
			for ex in range(-145, -99, 5):
				skel.set_bone_pose_rotation(up, Quaternion.from_euler(Vector3(deg_to_rad(ax), 0, deg_to_rad(az))))
				skel.set_bone_pose_rotation(lo, Quaternion.from_euler(Vector3(deg_to_rad(ex), 0, 0)))
				skel.force_update_all_bone_transforms()
				var d: float = skel.get_bone_global_pose(hd).origin.distance_to(target)
				if d < best:
					best = d
					best_a = Vector3(ax, 0, az)
					best_b = ex
	skel.set_bone_pose_rotation(up, base_up)
	skel.set_bone_pose_rotation(lo, base_lo)
	print("BEST upper=%s elbow_x=%.0f  distance=%.3f m" % [str(best_a), best_b, best])
	quit(0)
