extends SceneTree
## Rebuilds the complete animation suite onto the flat-boot, upright female.glb GeneralSkeleton,
## using Meshy's native mocap Walking & Running cycles for fluid human legs/feet and matching
## the reference video (trZnaDHe-MjwmHpX.mp4) for:
##   - Sheathed locomotion: idle, walk (Meshy Walking), jog_fwd & sprint (Meshy Running), crouch_*, squeeze
##   - Unsheathed sword locomotion:
##       * Forward Combat Ready: sword_idle (guard), sword_walk (low side-front carry on Meshy walk),
##         sword_run (athletic swept-side sword run on Meshy run, matching ref video!)
##       * Viking Floor-Drag: sword_drag_idle, sword_drag_walk, sword_drag_run
##   - Over-shoulder draw & sheathe: draw_sword, sheathe_sword
##   - Full-body dynamic sword combat actions (ref video 3-hit combo + heavy dash-slash):
##       slash_1 (wide right->left cleave), slash_2 (fast reverse backhand), slash_3 (heavy overhead finisher),
##       dash_slash (lunging heavy dash cleave), and slash (= slash_1)

const GRIP_LOCAL_POS := Vector3(0.002, 0.078, 0.010)
const GRIP_LOCAL_ROT := Vector3(0.0, 0.0, deg_to_rad(107.0))
const BLADE_TIP_LOCAL := Vector3(0.0, -0.88, 0.0)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var qsc: Node = (load("res://assets/anim/quaternius_anims.glb") as PackedScene).instantiate()
	var qap: AnimationPlayer = qsc.find_children("*", "AnimationPlayer", true, false)[0]

	# 1. Reuse already-extracted native Meshy walk.res & sprint.res if meshy_*.glb were cleaned, else extract fresh
	var walk_anim: Animation
	var run_anim: Animation
	if ResourceLoader.exists("res://assets/anim/meshy_walk.glb"):
		var mw_sc: Node = (load("res://assets/anim/meshy_walk.glb") as PackedScene).instantiate()
		var mw_ap: AnimationPlayer = mw_sc.find_children("*", "AnimationPlayer", true, false)[0]
		walk_anim = mw_ap.get_animation(mw_ap.get_animation_list()[0]).duplicate(true)
		_clean_meshy_clip(walk_anim)
		walk_anim.loop_mode = Animation.LOOP_LINEAR
		ResourceSaver.save(walk_anim, "res://anim/walk.res")
		mw_sc.free()
		print("Saved res://anim/walk.res (native Meshy Walking, len=%.2fs)" % walk_anim.length)
	else:
		walk_anim = load("res://anim/walk.res")
		print("Loaded existing native Meshy res://anim/walk.res (len=%.2fs)" % walk_anim.length)

	if ResourceLoader.exists("res://assets/anim/meshy_run.glb"):
		var mr_sc: Node = (load("res://assets/anim/meshy_run.glb") as PackedScene).instantiate()
		var mr_ap: AnimationPlayer = mr_sc.find_children("*", "AnimationPlayer", true, false)[0]
		run_anim = mr_ap.get_animation(mr_ap.get_animation_list()[0]).duplicate(true)
		_clean_meshy_clip(run_anim)
		run_anim.loop_mode = Animation.LOOP_LINEAR
		ResourceSaver.save(run_anim, "res://anim/jog_fwd.res")
		ResourceSaver.save(run_anim, "res://anim/sprint.res")
		mr_sc.free()
		print("Saved res://anim/jog_fwd.res & sprint.res (native Meshy Running, len=%.2fs)" % run_anim.length)
	else:
		run_anim = load("res://anim/sprint.res")
		print("Loaded existing native Meshy res://anim/sprint.res (len=%.2fs)" % run_anim.length)

	# 2. Extract clean Idle, Crouch, and Squeeze from Quaternius (no destructive leg scaling!)
	var q_map := {
		"Idle": "idle",
		"Crouch_Idle": "crouch_idle",
		"Crouch_Fwd": "crouch_fwd",
		"Push": "squeeze",
	}
	for src_name in q_map:
		var dst_name: String = q_map[src_name]
		var a: Animation = qap.get_animation(src_name).duplicate(true)
		_normalize_tracks(a)
		a.loop_mode = Animation.LOOP_LINEAR
		ResourceSaver.save(a, "res://anim/%s.res" % dst_name)
		print("Saved res://anim/%s.res (from Quaternius %s, len=%.2fs)" % [dst_name, src_name, a.length])

	var idle_base: Animation = load("res://anim/idle.res")
	await _build_sword_and_combat_clips(idle_base, walk_anim, run_anim)

	qsc.free()
	quit()


func _normalize_tracks(a: Animation) -> void:
	for i in range(a.get_track_count() - 1, -1, -1):
		if a.track_get_type(i) == Animation.TYPE_SCALE_3D:
			a.remove_track(i)
			continue
		var p := String(a.track_get_path(i))
		if not p.begins_with("%GeneralSkeleton:"):
			a.track_set_path(i, NodePath("%GeneralSkeleton:" + p.get_slice(":", 1)))


func _clean_meshy_clip(a: Animation) -> void:
	_normalize_tracks(a)
	# Keep Hips vertical bounce & subtle sway, zero any accidental forward drift
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			var bn := String(a.track_get_path(i)).get_slice(":", 1)
			if bn == "Hips":
				var keys := a.track_get_key_count(i)
				if keys > 0:
					var mean_z := 0.0
					for k in keys:
						mean_z += (a.track_get_key_value(i, k) as Vector3).z
					mean_z /= float(keys)
					for k in keys:
						var v: Vector3 = a.track_get_key_value(i, k)
						v.z -= mean_z
						a.track_set_key_value(i, k, v)


## Right-hand closed fist rotations for gripping the broadsword leather handle tightly.
func _fist_pose() -> Dictionary:
	var q_prox := Quaternion(Vector3.RIGHT, deg_to_rad(72.0))
	var q_inter := Quaternion(Vector3.RIGHT, deg_to_rad(82.0))
	var q_dist := Quaternion(Vector3.RIGHT, deg_to_rad(55.0))
	return {
		"RightThumbMetacarpal": Quaternion.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(-55.0), deg_to_rad(28.0))),
		"RightThumbProximal": Quaternion(Vector3.FORWARD, deg_to_rad(38.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(25.0)),
		"RightThumbDistal": Quaternion(Vector3.FORWARD, deg_to_rad(42.0)),
		"RightIndexProximal": q_prox,
		"RightIndexIntermediate": q_inter,
		"RightIndexDistal": q_dist,
		"RightMiddleProximal": q_prox,
		"RightMiddleIntermediate": q_inter,
		"RightMiddleDistal": q_dist,
		"RightRingProximal": q_prox,
		"RightRingIntermediate": q_inter,
		"RightRingDistal": q_dist,
		"RightLittleProximal": q_prox,
		"RightLittleIntermediate": q_inter,
		"RightLittleDistal": q_dist,
	}


func _apply_fist_tracks(a: Animation, dur: float) -> void:
	var fist := _fist_pose()
	for bn in fist:
		var np := NodePath("%GeneralSkeleton:" + bn)
		var existing := a.find_track(np, Animation.TYPE_ROTATION_3D)
		if existing >= 0:
			a.remove_track(existing)
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, np)
		a.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		a.track_insert_key(ti, 0.0, fist[bn])
		a.track_insert_key(ti, dur, fist[bn])


func _build_sword_and_combat_clips(idle_base: Animation, walk_base: Animation, run_base: Animation) -> void:
	var fsc: Node3D = (load("res://assets/player/female.glb") as PackedScene).instantiate()
	root.add_child(fsc)
	await process_frame
	var skel: Skeleton3D = fsc.find_child("GeneralSkeleton", true, false)

	var rest_rot := {}
	for i in idle_base.get_track_count():
		if idle_base.track_get_type(i) == Animation.TYPE_ROTATION_3D and idle_base.track_get_key_count(i) > 0:
			var bone := String(idle_base.track_get_path(i)).get_slice(":", 1)
			rest_rot[bone] = idle_base.track_get_key_value(i, 0) as Quaternion

	var apply_base_pose := func(base_anim: Animation, t: float) -> Dictionary:
		var d := {}
		for i in base_anim.get_track_count():
			if base_anim.track_get_type(i) == Animation.TYPE_ROTATION_3D and base_anim.track_get_key_count(i) > 0:
				var bn := String(base_anim.track_get_path(i)).get_slice(":", 1)
				var q := base_anim.rotation_track_interpolate(i, t)
				d[bn] = q
				var bi := skel.find_bone(bn)
				if bi >= 0:
					skel.set_bone_pose_rotation(bi, q)
		skel.force_update_all_bone_transforms()
		return d

	apply_base_pose.call(idle_base, 0.0)

	var idx_sp := skel.find_bone("Spine")
	var idx_ch := skel.find_bone("Chest")
	var idx_uc := skel.find_bone("UpperChest")
	var idx_rs := skel.find_bone("RightShoulder")
	var idx_ru := skel.find_bone("RightUpperArm")
	var idx_rl := skel.find_bone("RightLowerArm")
	var idx_rh := skel.find_bone("RightHand")

	var uc_pos := skel.get_bone_global_pose(idx_uc).origin
	var grip_xf := Transform3D(Basis.from_euler(GRIP_LOCAL_ROT), GRIP_LOCAL_POS)

	var eval_sword := func() -> Dictionary:
		var rh_g := skel.get_bone_global_pose(idx_rh)
		var knife_g := rh_g * grip_xf
		var grip_w := knife_g.origin
		var tip_w := knife_g * BLADE_TIP_LOCAL
		return {"grip": grip_w, "tip": tip_w, "dir": (tip_w - grip_w).normalized()}

	# Solve RightUpperArm + RightLowerArm + RightHand (+ Spine/UpperChest twist & pitch)
	var solve_pose := func(
		hand_target: Vector3,
		want_blade_dir: Vector3,
		elbow_pref: String, # "high", "side_down", "back_straight", "wide_right", "cross_left", "overhead"
		chest_yaw_deg: float,
		spine_pitch_deg := 0.0
	) -> Dictionary:
		apply_base_pose.call(idle_base, 0.0)
		var sp_q: Quaternion = (rest_rot.get("Spine", Quaternion.IDENTITY) as Quaternion) * Quaternion(Vector3.RIGHT, deg_to_rad(spine_pitch_deg * 0.55)) * Quaternion(Vector3.UP, deg_to_rad(chest_yaw_deg * 0.40))
		var ch_q: Quaternion = (rest_rot.get("Chest", Quaternion.IDENTITY) as Quaternion) * Quaternion(Vector3.RIGHT, deg_to_rad(spine_pitch_deg * 0.45)) * Quaternion(Vector3.UP, deg_to_rad(chest_yaw_deg * 0.30))
		var uc_q: Quaternion = (rest_rot.get("UpperChest", Quaternion.IDENTITY) as Quaternion) * Quaternion(Vector3.UP, deg_to_rad(chest_yaw_deg * 0.30))
		var rs_q: Quaternion = rest_rot.get("RightShoulder", Quaternion.IDENTITY) as Quaternion
		skel.set_bone_pose_rotation(idx_sp, sp_q)
		skel.set_bone_pose_rotation(idx_ch, ch_q)
		skel.set_bone_pose_rotation(idx_uc, uc_q)
		skel.set_bone_pose_rotation(idx_rs, rs_q)
		var best_score := 1e9
		var best_ru := rest_rot.get("RightUpperArm", Quaternion.IDENTITY) as Quaternion
		var best_rl := rest_rot.get("RightLowerArm", Quaternion.IDENTITY) as Quaternion
		for ax in range(-180, 180, 20):
			for ay in range(-180, 180, 30):
				for az in range(-140, 141, 20):
					var qru := Quaternion.from_euler(Vector3(deg_to_rad(ax), deg_to_rad(ay), deg_to_rad(az)))
					skel.set_bone_pose_rotation(idx_ru, qru)
					for ex in range(-140, 141, 25):
						for ey in [-60, 0, 60]:
							var qrl := Quaternion.from_euler(Vector3(deg_to_rad(ex), deg_to_rad(ey), 0))
							skel.set_bone_pose_rotation(idx_rl, qrl)
							skel.force_update_all_bone_transforms()
							var hpos := skel.get_bone_global_pose(idx_rh).origin
							var epos := skel.get_bone_global_pose(idx_rl).origin
							var score := hpos.distance_to(hand_target)
							if elbow_pref != "cross_left" and epos.x > -0.14:
								score += 0.35
							if elbow_pref == "high" and epos.y < uc_pos.y + 0.08:
								score += 0.25
							elif elbow_pref == "overhead":
								if epos.y < uc_pos.y + 0.14:
									score += 0.30
							elif elbow_pref == "side_down":
								if epos.y > uc_pos.y - 0.12:
									score += 0.25
								if epos.z > 0.12:
									score += 0.12
							elif elbow_pref == "back_straight":
								if epos.y > uc_pos.y - 0.18:
									score += 0.30
								if epos.z > -0.02:
									score += 0.20
								score += absf(float(ex)) * 0.0008
							elif elbow_pref == "wide_right":
								if epos.x > -0.24:
									score += 0.28
							elif elbow_pref == "cross_left":
								if epos.z < 0.05:
									score += 0.28
							if score < best_score:
								best_score = score
								best_ru = qru
								best_rl = qrl
		# Fine pass
		var e0 := best_ru.get_euler()
		var l0 := best_rl.get_euler()
		for dax in range(-15, 16, 5):
			for day in range(-20, 21, 5):
				for daz in range(-15, 16, 5):
					var qru := Quaternion.from_euler(e0 + Vector3(deg_to_rad(dax), deg_to_rad(day), deg_to_rad(daz)))
					skel.set_bone_pose_rotation(idx_ru, qru)
					for dex in range(-15, 16, 5):
						for dey in range(-20, 21, 10):
							var qrl := Quaternion.from_euler(l0 + Vector3(deg_to_rad(dex), deg_to_rad(dey), 0))
							skel.set_bone_pose_rotation(idx_rl, qrl)
							skel.force_update_all_bone_transforms()
							var hpos := skel.get_bone_global_pose(idx_rh).origin
							var epos := skel.get_bone_global_pose(idx_rl).origin
							var score := hpos.distance_to(hand_target)
							if elbow_pref != "cross_left" and epos.x > -0.14:
								score += 0.35
							if elbow_pref == "high" and epos.y < uc_pos.y + 0.08:
								score += 0.25
							elif elbow_pref == "overhead" and epos.y < uc_pos.y + 0.14:
								score += 0.30
							elif elbow_pref == "side_down":
								if epos.y > uc_pos.y - 0.12: score += 0.25
								if epos.z > 0.12: score += 0.12
							elif elbow_pref == "back_straight":
								if epos.y > uc_pos.y - 0.18: score += 0.30
								if epos.z > -0.02: score += 0.20
								score += absf(l0.x + deg_to_rad(dex)) * 0.04
							elif elbow_pref == "wide_right" and epos.x > -0.24:
								score += 0.28
							elif elbow_pref == "cross_left" and epos.z < 0.05:
								score += 0.28
							if score < best_score:
								best_score = score
								best_ru = qru
								best_rl = qrl

		skel.set_bone_pose_rotation(idx_ru, best_ru)
		skel.set_bone_pose_rotation(idx_rl, best_rl)

		var best_rh: Quaternion = rest_rot.get("RightHand", Quaternion.IDENTITY) as Quaternion
		if want_blade_dir.length() > 0.1:
			var want_d := want_blade_dir.normalized()
			var best_w := 1e9
			for wx in range(-95, 96, 15):
				for wy in range(-140, 141, 20):
					for wz in range(-95, 96, 15):
						var qrh := Quaternion.from_euler(Vector3(deg_to_rad(wx), deg_to_rad(wy), deg_to_rad(wz)))
						skel.set_bone_pose_rotation(idx_rh, qrh)
						skel.force_update_all_bone_transforms()
						var sw: Dictionary = eval_sword.call()
						var sc := (1.0 - (sw["dir"] as Vector3).dot(want_d)) + (absf(wx) + absf(wz)) * 0.0005 + absf(wy) * 0.0003
						if sc < best_w:
							best_w = sc
							best_rh = qrh
			var w0 := best_rh.get_euler()
			for dwx in range(-12, 13, 4):
				for dwy in range(-16, 17, 4):
					for dwz in range(-12, 13, 4):
						var qrh := Quaternion.from_euler(w0 + Vector3(deg_to_rad(dwx), deg_to_rad(dwy), deg_to_rad(dwz)))
						skel.set_bone_pose_rotation(idx_rh, qrh)
						skel.force_update_all_bone_transforms()
						var sw: Dictionary = eval_sword.call()
						var sc := (1.0 - (sw["dir"] as Vector3).dot(want_d)) + (absf(rad_to_deg(w0.x) + dwx) + absf(rad_to_deg(w0.z) + dwz)) * 0.0004
						if sc < best_w:
							best_w = sc
							best_rh = qrh

		skel.set_bone_pose_rotation(idx_rh, best_rh)
		skel.force_update_all_bone_transforms()
		var hp := skel.get_bone_global_pose(idx_rh).origin
		var swf: Dictionary = eval_sword.call()
		print("  hand=%s err=%.3fm | tip=%s dir=%s" % [
			str(hp.snapped(Vector3.ONE*0.01)), hp.distance_to(hand_target),
			str((swf["tip"] as Vector3).snapped(Vector3.ONE*0.01)),
			str((swf["dir"] as Vector3).snapped(Vector3.ONE*0.01))])
		return {
			"Spine": sp_q,
			"Chest": ch_q,
			"UpperChest": uc_q,
			"RightShoulder": rs_q,
			"RightUpperArm": best_ru,
			"RightLowerArm": best_rl,
			"RightHand": best_rh,
		}

	var pose_rest := {
		"Spine": rest_rot.get("Spine", Quaternion.IDENTITY),
		"Chest": rest_rot.get("Chest", Quaternion.IDENTITY),
		"UpperChest": rest_rot.get("UpperChest", Quaternion.IDENTITY),
		"RightShoulder": rest_rot.get("RightShoulder", Quaternion.IDENTITY),
		"RightUpperArm": rest_rot.get("RightUpperArm", Quaternion.IDENTITY),
		"RightLowerArm": rest_rot.get("RightLowerArm", Quaternion.IDENTITY),
		"RightHand": rest_rot.get("RightHand", Quaternion.IDENTITY),
	}

	print("=== Solving Sword Stances (matching trZnaDHe-MjwmHpX.mp4) ===")
	# 1. Standing Forward Combat Guard: blade held cleanly IN FRONT & angled up-forward
	print("[sword_idle guard]")
	var pose_guard: Dictionary = solve_pose.call(uc_pos + Vector3(-0.22, -0.22, 0.34), Vector3(0.18, 0.50, 0.85), "side_down", -6.0, 0.0)
	# 2. Walking with Sword (ref video 00:10, 00:25, 00:38): relaxed low right-side carry, blade angled forward-up clear of legs!
	print("[sword_walk carry]")
	var pose_walk_carry: Dictionary = solve_pose.call(uc_pos + Vector3(-0.30, -0.40, 0.16), Vector3(-0.26, 0.44, 0.86), "side_down", 0.0, 0.0)
	# 3. Running with Sword (ref video 00:34, 00:42, 01:06): right arm extended low-out at right hip, blade swept cleanly out-and-up (zero sleeve pinch!)
	print("[sword_run carry]")
	var pose_run_carry: Dictionary = solve_pose.call(uc_pos + Vector3(-0.34, -0.42, 0.06), Vector3(-0.45, 0.50, 0.74), "side_down", 0.0, 0.0)
	# 4. Viking Floor-Drag: arm straight down-back behind hip, sword straight down-back touching floor (y ~= 0.05m)!
	print("[viking floor-drag]")
	var pose_drag: Dictionary = solve_pose.call(uc_pos + Vector3(-0.23, -0.46, -0.14), Vector3(-0.04, -0.92, -0.39), "back_straight", 4.0, 0.0)

	# Save sword locomotion clips grafted onto native Meshy Walking & Running!
	var sw_idle := _graft_right_arm_onto_clip(idle_base, pose_guard, true, 3.0)
	sw_idle.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(sw_idle, "res://anim/sword_idle.res")

	var sw_walk := _graft_right_arm_onto_clip(walk_base, pose_walk_carry, false, 6.5)
	sw_walk.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(sw_walk, "res://anim/sword_walk.res")

	var sw_run := _graft_right_arm_onto_clip(run_base, pose_run_carry, false, 10.0)
	sw_run.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(sw_run, "res://anim/sword_run.res")

	var dg_idle := _graft_right_arm_onto_clip(idle_base, pose_drag, true, 2.0)
	dg_idle.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(dg_idle, "res://anim/sword_drag_idle.res")

	var dg_walk := _graft_right_arm_onto_clip(walk_base, pose_drag, false, 4.0)
	dg_walk.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(dg_walk, "res://anim/sword_drag_walk.res")

	var dg_run := _graft_right_arm_onto_clip(run_base, pose_drag, false, 6.0)
	dg_run.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(dg_run, "res://anim/sword_drag_run.res")
	print("Saved sword_{idle,walk,run}.res and sword_drag_{idle,walk,run}.res")

	# 5. Over-shoulder Draw & Sheathe
	print("=== Solving Draw & Sheathe ===")
	var pose_hilt: Dictionary = solve_pose.call(uc_pos + Vector3(-0.10, 0.24, -0.17), Vector3.ZERO, "high", 12.0, 0.0)
	var pose_lift: Dictionary = solve_pose.call(uc_pos + Vector3(-0.24, 0.42, -0.02), Vector3(0.15, 0.88, 0.45), "high", 6.0, 0.0)
	var pose_pull: Dictionary = solve_pose.call(uc_pos + Vector3(-0.34, 0.16, 0.22), Vector3(0.10, 0.65, 0.75), "side_down", -4.0, 0.0)

	var draw_anim := Animation.new()
	draw_anim.length = 0.85
	draw_anim.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(draw_anim, idle_base, [
		[0.00, pose_rest],
		[0.24, pose_lift],
		[0.39, pose_hilt],
		[0.47, pose_hilt],
		[0.62, pose_lift],
		[0.74, pose_pull],
		[0.85, pose_guard],
	], 0.39, 0.85)
	ResourceSaver.save(draw_anim, "res://anim/draw_sword.res")

	var sheathe_anim := Animation.new()
	sheathe_anim.length = 0.85
	sheathe_anim.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(sheathe_anim, idle_base, [
		[0.00, pose_guard],
		[0.14, pose_pull],
		[0.31, pose_lift],
		[0.46, pose_hilt],
		[0.55, pose_hilt],
		[0.69, pose_lift],
		[0.85, pose_rest],
	], 0.0, 0.48)
	ResourceSaver.save(sheathe_anim, "res://anim/sheathe_sword.res")
	print("Saved draw_sword.res & sheathe_sword.res")

	# 6. Dynamic 3-Hit Slash Combo + Heavy Dash-Slash (matching trZnaDHe-MjwmHpX.mp4!)
	print("=== Solving 3-Hit Combo + Heavy Dash-Slash ===")
	var p_wind_r: Dictionary = solve_pose.call(uc_pos + Vector3(-0.46, 0.06, -0.18), Vector3(-0.78, 0.35, -0.52), "wide_right", -34.0, 6.0)
	var p_mid_fwd: Dictionary = solve_pose.call(uc_pos + Vector3(-0.08, -0.06, 0.46), Vector3(0.12, 0.14, 0.98), "side_down", 8.0, 14.0)
	var p_follow_l: Dictionary = solve_pose.call(uc_pos + Vector3(0.26, -0.12, 0.32), Vector3(0.84, -0.16, 0.52), "cross_left", 38.0, 12.0)

	var p_rev_mid: Dictionary = solve_pose.call(uc_pos + Vector3(-0.05, 0.02, 0.48), Vector3(-0.22, 0.26, 0.94), "side_down", -6.0, 12.0)
	var p_rev_end: Dictionary = solve_pose.call(uc_pos + Vector3(-0.48, 0.18, 0.18), Vector3(-0.82, 0.42, 0.38), "wide_right", -36.0, 8.0)

	var p_over_hi: Dictionary = solve_pose.call(uc_pos + Vector3(-0.18, 0.46, -0.04), Vector3(0.05, 0.72, -0.69), "overhead", -18.0, -8.0)
	var p_over_mid: Dictionary = solve_pose.call(uc_pos + Vector3(-0.14, 0.16, 0.48), Vector3(0.08, 0.25, 0.96), "side_down", 12.0, 16.0)
	var p_over_slam: Dictionary = solve_pose.call(uc_pos + Vector3(0.14, -0.34, 0.38), Vector3(0.28, -0.64, 0.72), "cross_left", 28.0, 24.0)

	var p_dash_coil: Dictionary = solve_pose.call(uc_pos + Vector3(-0.44, -0.22, -0.24), Vector3(-0.55, -0.15, -0.82), "back_straight", -32.0, 22.0)
	var p_dash_cut: Dictionary = solve_pose.call(uc_pos + Vector3(0.22, -0.14, 0.42), Vector3(0.76, 0.12, 0.64), "cross_left", 42.0, 22.0)

	# Hit 1: Wide horizontal-diagonal Right -> Left cleave (0.58s)
	var s1 := Animation.new(); s1.length = 0.58; s1.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(s1, idle_base, [
		[0.00, pose_guard],
		[0.14, p_wind_r],
		[0.24, p_mid_fwd],
		[0.36, p_follow_l],
		[0.48, p_follow_l],
		[0.58, pose_guard],
	], 0.0, 0.58)
	ResourceSaver.save(s1, "res://anim/slash_1.res")
	ResourceSaver.save(s1, "res://anim/slash.res")

	# Hit 2: Fast reverse Left -> Right backhand cut (0.56s)
	var s2 := Animation.new(); s2.length = 0.56; s2.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(s2, idle_base, [
		[0.00, p_follow_l],
		[0.12, p_follow_l],
		[0.22, p_rev_mid],
		[0.34, p_rev_end],
		[0.46, p_rev_end],
		[0.56, pose_guard],
	], 0.0, 0.56)
	ResourceSaver.save(s2, "res://anim/slash_2.res")

	# Hit 3: Heavy Overhead Finisher Cleave (0.74s)
	var s3 := Animation.new(); s3.length = 0.74; s3.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(s3, idle_base, [
		[0.00, pose_guard],
		[0.20, p_over_hi],
		[0.32, p_over_mid],
		[0.44, p_over_slam],
		[0.58, p_over_slam],
		[0.74, pose_guard],
	], 0.0, 0.74)
	ResourceSaver.save(s3, "res://anim/slash_3.res")

	# Heavy Dash-Slash (RMB while sword equipped, 0.68s)
	var sd := Animation.new(); sd.length = 0.68; sd.loop_mode = Animation.LOOP_NONE
	_build_staged_anim(sd, idle_base, [
		[0.00, pose_guard],
		[0.16, p_dash_coil],
		[0.28, p_mid_fwd],
		[0.40, p_dash_cut],
		[0.54, p_dash_cut],
		[0.68, pose_guard],
	], 0.0, 0.68)
	ResourceSaver.save(sd, "res://anim/dash_slash.res")
	print("Saved slash_1.res, slash_2.res, slash_3.res, dash_slash.res")

	fsc.free()


func _graft_right_arm_onto_clip(base: Animation, arm_pose: Dictionary, override_chest: bool, swing_deg: float) -> Animation:
	var out: Animation = base.duplicate(true)
	var replace_bones := ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
	if override_chest:
		replace_bones.append("UpperChest")
	for bn in replace_bones:
		var np := NodePath("%GeneralSkeleton:" + bn)
		var existing := out.find_track(np, Animation.TYPE_ROTATION_3D)
		if existing >= 0:
			out.remove_track(existing)
		var ti := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(ti, np)
		out.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		var q: Quaternion = (arm_pose[bn] as Quaternion).normalized()
		if bn == "RightUpperArm":
			var q_a := (q * Quaternion(Vector3.RIGHT, deg_to_rad(swing_deg))).normalized()
			var q_b := (q * Quaternion(Vector3.RIGHT, deg_to_rad(-swing_deg * 0.6))).normalized()
			out.track_insert_key(ti, 0.0, q)
			out.track_insert_key(ti, out.length * 0.25, q_a)
			out.track_insert_key(ti, out.length * 0.75, q_b)
			out.track_insert_key(ti, out.length, q)
		else:
			out.track_insert_key(ti, 0.0, q)
			out.track_insert_key(ti, out.length, q)
	_apply_fist_tracks(out, out.length)
	return out


func _build_staged_anim(dst: Animation, idle_base: Animation, stages: Array, fist_start: float, fist_end: float) -> void:
	var animated := ["Spine", "Chest", "UpperChest", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
	for i in idle_base.get_track_count():
		var ttype := idle_base.track_get_type(i)
		var path := idle_base.track_get_path(i)
		var bone := String(path).get_slice(":", 1)
		if ttype == Animation.TYPE_ROTATION_3D and animated.has(bone):
			continue
		if ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_POSITION_3D:
			continue
		if idle_base.track_get_key_count(i) == 0:
			continue
		var ti := dst.add_track(ttype)
		dst.track_set_path(ti, path)
		dst.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		var v0 = idle_base.track_get_key_value(i, 0)
		dst.track_insert_key(ti, 0.0, v0)
		dst.track_insert_key(ti, dst.length, v0)
	for bone in animated:
		var ti := dst.add_track(Animation.TYPE_ROTATION_3D)
		dst.track_set_path(ti, NodePath("%GeneralSkeleton:" + bone))
		dst.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		var prev_q := Quaternion.IDENTITY
		var first := true
		for st in stages:
			var q: Quaternion = (st[1][bone] as Quaternion).normalized()
			if not first and prev_q.dot(q) < 0.0:
				q = Quaternion(-q.x, -q.y, -q.z, -q.w)
			prev_q = q
			first = false
			dst.track_insert_key(ti, float(st[0]), q)
	var fist := _fist_pose()
	for bn in fist:
		var ti := dst.add_track(Animation.TYPE_ROTATION_3D)
		dst.track_set_path(ti, NodePath("%GeneralSkeleton:" + bn))
		dst.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		var q_open := Quaternion.IDENTITY
		var q_closed: Quaternion = fist[bn]
		if fist_start <= 0.01 and fist_end >= dst.length - 0.01:
			dst.track_insert_key(ti, 0.0, q_closed)
			dst.track_insert_key(ti, dst.length, q_closed)
		elif fist_start <= 0.01:
			dst.track_insert_key(ti, 0.0, q_closed)
			dst.track_insert_key(ti, fist_end, q_closed)
			dst.track_insert_key(ti, minf(fist_end + 0.14, dst.length), q_open)
			dst.track_insert_key(ti, dst.length, q_open)
		else:
			dst.track_insert_key(ti, 0.0, q_open)
			dst.track_insert_key(ti, maxf(fist_start - 0.10, 0.0), q_open)
			dst.track_insert_key(ti, fist_start, q_closed)
			dst.track_insert_key(ti, dst.length, q_closed)
