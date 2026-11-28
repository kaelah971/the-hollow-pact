class_name Steering
extends RefCounted
## Monster movement: A* path over the area's ObstacleField grid (repathed as the target moves),
## string-pulled to the farthest visible waypoint, plus light local avoidance and a stuck breaker.

const REPATH_TIME := 0.6
var _path := PackedVector2Array()
var _idx := 0
var _repath_t := 0.0
var _goal := Vector2(INF, INF)
var _win_t := 0.0
var _win_pos := Vector2(INF, INF)
var _force_path_t := 0.0

func reset() -> void:
	_path = PackedVector2Array(); _idx = 0; _repath_t = 0.0; _goal = Vector2(INF, INF)
	_win_t = 0.0; _win_pos = Vector2(INF, INF); _force_path_t = 0.0

## Horizontal unit direction to move in this frame.
func direction(pos: Vector3, target: Vector3, field: ObstacleField, radius: float, delta: float, actual_speed: float, wanted_speed: float) -> Vector3:
	var p := Vector2(pos.x, pos.z)
	var goal := Vector2(target.x, target.z)
	if p.distance_to(goal) < 0.05: return Vector3.ZERO
	_repath_t -= delta
	_force_path_t -= delta
	# progress window: if it barely moved in 0.6 s while trying, trust the A* path for a while
	_win_t += delta
	if _win_pos.x == INF: _win_pos = p
	if _win_t >= 0.6:
		if wanted_speed > 0.5 and p.distance_to(_win_pos) < wanted_speed * 0.6 * 0.25:
			_force_path_t = 2.0; _repath_t = 0.0
		_win_t = 0.0; _win_pos = p
	var aim := goal
	# go straight when the line is clearly open; while a path is being followed, demand a wider margin
	var margin := 0.1 if _path.is_empty() else 0.35
	if _force_path_t <= 0.0 and field.segment_clear(p, goal, radius + margin):
		_path = PackedVector2Array()
	else:
		if _path.is_empty() or _repath_t <= 0.0 or goal.distance_to(_goal) > 2.0:
			_path = field.find_path(p, goal); _idx = 0; _repath_t = REPATH_TIME; _goal = goal
		while _idx < _path.size() - 1 and p.distance_to(_path[_idx]) < 0.9: _idx += 1
		# string pulling: aim at the farthest waypoint still in clear view (look a few ahead)
		if _idx < _path.size():
			aim = _path[_idx]
			for j in range(mini(_idx + 6, _path.size() - 1), _idx, -1):
				if field.segment_clear(p, _path[j], radius + 0.05): aim = _path[j]; break
	var d := Vector3(aim.x - p.x, 0, aim.y - p.y)
	if d.length() < 0.01: return Vector3.ZERO
	d = d.normalized()
	return d
