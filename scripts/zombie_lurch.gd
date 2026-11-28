extends SkeletonModifier3D
## Turns a normal walk into a zombie lurch: hunched forward-leaning spine, a lolling head, arms reaching forward,
## a limp and a heavy side-to-side sway. Rotations are applied in model space so bone axis conventions don't matter.
## The model faces +Z.

var amount := 1.0          # 0..1 blend
var reach := 1.0           # arms forward (lower while attacking, the punch clip drives the arm)
var phase := 0.0           # gait phase, advanced by the owner from its speed
var seed_v := 0.0

func _bone(skel: Skeleton3D, name: String) -> int:
	return skel.find_bone(name)

## Rotation of bone `i` in skeleton space, from the current local poses (never stale, unlike cached globals).
func _global_basis(skel: Skeleton3D, i: int) -> Basis:
	var b := Basis(skel.get_bone_pose_rotation(i))
	var p := skel.get_bone_parent(i)
	while p >= 0:
		b = Basis(skel.get_bone_pose_rotation(p)) * b
		p = skel.get_bone_parent(p)
	return b

## Rotate bone `i` by skeleton-space rotation `r` about the bone's own origin.
func _rotate_model(skel: Skeleton3D, i: int, r: Basis) -> void:
	if i < 0: return
	var parent := skel.get_bone_parent(i)
	var pg := _global_basis(skel, parent) if parent >= 0 else Basis()
	var g := pg * Basis(skel.get_bone_pose_rotation(i))
	var local := pg.inverse() * (r * g)
	skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())

func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or amount <= 0.001: return
	apply(skel)

## Bakes clip + lurch into a new looping clip (rotation tracks for every animated bone), so zombies need no
## per-frame script. Samples the clip at `fps`; one gait cycle of the lurch per clip loop.
static func bake(anim: AnimationPlayer, skel: Skeleton3D, clip: String, out_name: String, fps := 20.0) -> Animation:
	var src: Animation = anim.get_animation(clip)
	var baked := Animation.new()
	baked.length = src.length
	baked.loop_mode = Animation.LOOP_LINEAR
	var lurch_inst = load("res://scripts/zombie_lurch.gd").new()
	var skel_path := String(anim.get_node(anim.root_node).get_path_to(skel))
	var bones: Array = []
	for i in skel.get_bone_count(): bones.append(i)
	var tracks := {}
	for i in bones:
		var tr := baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(tr, NodePath("%s:%s" % [skel_path, skel.get_bone_name(i)]))
		tracks[i] = tr
	# keep the clip's hips height motion
	for t in src.get_track_count():
		if src.track_get_type(t) == Animation.TYPE_POSITION_3D:
			var nt := baked.add_track(Animation.TYPE_POSITION_3D)
			baked.track_set_path(nt, src.track_get_path(t))
			for k in src.track_get_key_count(t):
				baked.position_track_insert_key(nt, src.track_get_key_time(t, k), src.track_get_key_value(t, k))
	# map bone -> source rotation track (sampled directly, so every sample starts from the clean clip pose)
	var src_rot := {}
	for tt in src.get_track_count():
		if src.track_get_type(tt) != Animation.TYPE_ROTATION_3D: continue
		var bn := String(src.track_get_path(tt)).get_slice(":", 1)
		var bi := skel.find_bone(bn)
		if bi >= 0: src_rot[bi] = tt
	var steps := int(ceil(src.length * fps))
	for s in steps + 1:
		var time := minf(float(s) / fps, src.length)
		for i in bones:
			if src_rot.has(i): skel.set_bone_pose_rotation(i, src.rotation_track_interpolate(src_rot[i], time))
			else: skel.set_bone_pose_rotation(i, skel.get_bone_rest(i).basis.get_rotation_quaternion())
		lurch_inst.phase = TAU * time / src.length
		lurch_inst.apply(skel)
		for i in bones:
			baked.rotation_track_insert_key(tracks[i], time, skel.get_bone_pose_rotation(i))
	lurch_inst.free()
	return baked

## Applies the lurch on top of the current pose.
func apply(skel: Skeleton3D) -> void:
	var a := amount
	var sway := sin(phase) * 0.16 * a
	var bob := sin(phase * 2.0)
	_rotate_model(skel, _bone(skel, "Spine"), Basis(Vector3.RIGHT, 0.22 * a) * Basis(Vector3.BACK, sway))
	_rotate_model(skel, _bone(skel, "Chest"), Basis(Vector3.RIGHT, 0.12 * a) * Basis(Vector3.UP, sin(phase + 0.6) * 0.12 * a))
	_rotate_model(skel, _bone(skel, "Head"), Basis(Vector3.BACK, (0.35 + sin(phase * 0.5 + seed_v) * 0.12) * a) * Basis(Vector3.RIGHT, -0.15 * a))
	# arms reach forward (toward +Z), slightly uneven
	var rr := reach * a
	_rotate_model(skel, _bone(skel, "LeftUpperArm"), Basis(Vector3.RIGHT, -(1.05 + sin(phase) * 0.12) * rr))
	_rotate_model(skel, _bone(skel, "RightUpperArm"), Basis(Vector3.RIGHT, -(0.8 + sin(phase + 1.3) * 0.15) * rr))
	_rotate_model(skel, _bone(skel, "LeftLowerArm"), Basis(Vector3.RIGHT, -0.25 * rr))
	_rotate_model(skel, _bone(skel, "RightLowerArm"), Basis(Vector3.RIGHT, -0.4 * rr))
	# limp: the right leg drags (less knee lift), hips dip on that side
	_rotate_model(skel, _bone(skel, "Hips"), Basis(Vector3.BACK, bob * 0.06 * a))
	_rotate_model(skel, _bone(skel, "RightLowerLeg"), Basis(Vector3.RIGHT, absf(sin(phase)) * 0.25 * a))
