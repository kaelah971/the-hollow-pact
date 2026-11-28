class_name StepUp
## Lets a CharacterBody3D walk up small ledges (thresholds, slabs) that it would otherwise stop at.
## Kept below log / low-wall height so those still need a jump.

## Call right after move_and_slide(). Returns true if the body was lifted onto a step.
static func try_step(body: CharacterBody3D, wish_dir: Vector3, max_step: float, probe := 0.25) -> bool:
	if not body.is_on_floor() or not body.is_on_wall() or wish_dir.length() < 0.1:
		return false
	var dir := Vector3(wish_dir.x, 0, wish_dir.z).normalized()
	var xf := body.global_transform
	var up := Vector3(0, max_step, 0)
	if body.test_move(xf, up): return false                       # no headroom
	var raised := xf.translated(up)
	if body.test_move(raised, dir * probe): return false          # still blocked at step height: a real wall
	var forward := raised.translated(dir * probe)
	var col := KinematicCollision3D.new()
	if not body.test_move(forward, -up * 1.2, col): return false  # nothing to stand on
	var normal := col.get_normal()
	if normal.angle_to(Vector3.UP) > body.floor_max_angle: return false
	body.global_position = forward.origin + col.get_travel()
	return true
