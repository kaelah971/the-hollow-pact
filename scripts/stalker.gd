extends Node3D
## The stalker. Active from twilight until dawn. Closes fast while off screen, creeps while watched,
## chases inside CHASE_RANGE, and can never enter a lit lantern's safe zone.
## It glides through trunks (no tree collision) so it never snags; height follows the terrain.

signal caught

const CHASE_RANGE := 15.0
const CATCH_RANGE := 1.25
const SPEED_SEEN_STALK := 0.45     # creeping while watched (> 15 m)
const SPEED_UNSEEN_STALK := 4.6    # closing in while unwatched (> 15 m)
const SPEED_SEEN_CHASE := 1.3      # inside chase range, while watched
const SPEED_UNSEEN_CHASE := 6.3    # inside chase range, unwatched (faster than a sprint)
const SPAWN_DIST := 48.0
const LEASH := 80.0                # further than this -> relocate behind the player

var game: Node            # game.gd (safe zones, world, player)
var world: Node3D
var player: Node3D
var camera: Camera3D
var active := false
var grace := 0.0          # seconds the stalker holds back (after spawn/respawn)
var seen := false
var speed_now := 0.0

var model: Node3D
var anim: AnimationPlayer
var _cur := ""

func _ready() -> void:
	model = (load("res://assets/stalker/stalker.glb") as PackedScene).instantiate()
	add_child(model)
	var mi: MeshInstance3D = model.find_child("output_unwrapped", true, false)
	mi.material_override = load("res://materials/stalker_skin.tres")
	anim = AnimationPlayer.new()
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim.add_animation_library("", AnimUtil.build_library(anim, skel, ["idle", "walk", "sprint"]))
	visible = false

func set_active(on: bool) -> void:
	if on == active: return
	active = on
	if on:
		relocate(SPAWN_DIST)
		grace = 6.0
	visible = on

## Put the stalker somewhere behind the player, off screen and outside any safe zone.
func relocate(dist: float) -> void:
	var back: Vector3 = camera.global_transform.basis.z  # camera looks along -Z, so +Z is behind
	back.y = 0
	back = back.normalized()
	for attempt in 12:
		var ang := randf_range(-0.9, 0.9) + (0.0 if attempt < 6 else randf_range(-2.0, 2.0))
		var d := back.rotated(Vector3.UP, ang) * dist
		var p := player.global_position + d
		p.x = clampf(p.x, -145.0, 145.0); p.z = clampf(p.z, -145.0, 145.0)
		if not game.is_in_safe_zone(p) and not camera.is_position_in_frustum(p + Vector3.UP):
			_place(Vector2(p.x, p.z))
			return
	var p2 := player.global_position + back * dist
	_place(Vector2(clampf(p2.x, -145, 145), clampf(p2.z, -145, 145)))

func _place(p: Vector2) -> void:
	global_position = world.ground_point(p)

func distance_to_player() -> float:
	if not active: return INF
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

func _is_seen() -> bool:
	var head := global_position + Vector3(0, 1.6, 0)
	if not camera.is_position_in_frustum(head) and not camera.is_position_in_frustum(global_position + Vector3.UP * 0.5):
		return false
	return camera.global_position.distance_to(head) < 70.0  # lost in the fog beyond this

func _process(delta: float) -> void:
	if not active: return
	grace = maxf(grace - delta, 0.0)
	var to := player.global_position - global_position
	to.y = 0
	var dist := to.length()
	if dist > LEASH:
		relocate(SPAWN_DIST * 0.8)
		return
	seen = _is_seen()
	var chasing := dist <= CHASE_RANGE
	var speed: float
	if chasing: speed = SPEED_SEEN_CHASE if seen else SPEED_UNSEEN_CHASE
	else: speed = SPEED_SEEN_STALK if seen else SPEED_UNSEEN_STALK
	if grace > 0.0: speed = minf(speed, 1.0)
	var player_safe: bool = game.is_in_safe_zone(player.global_position)
	if player_safe and dist < 9.0: speed = 0.0  # lurks at the edge of the light
	var dir := to / maxf(dist, 0.001)
	var step := minf(speed * delta, maxf(dist - 0.6, 0.0))
	var np := global_position + dir * step
	np = _push_out_of_light(np)
	_place(Vector2(np.x, np.z))
	speed_now = step / maxf(delta, 0.0001)
	# face the player
	if dist > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(8.0 * delta, 0.0, 1.0))
	# animation
	if speed_now < 0.15: _play("idle", 0.6)
	elif speed_now < 3.0: _play("walk", maxf(speed_now / 1.6, 0.35))
	else: _play("sprint", speed_now / 5.6)
	# catch
	if grace <= 0.0 and dist < CATCH_RANGE and not player_safe:
		caught.emit()

func _push_out_of_light(p: Vector3) -> Vector3:
	for l in game.lanterns:
		if not l.lit: continue
		var lp: Vector3 = l.global_position
		var off := Vector2(p.x - lp.x, p.z - lp.z)
		var r: float = l.SAFE_RADIUS + 0.4
		if off.length() < r:
			off = (off if off.length() > 0.01 else Vector2(1, 0)).normalized() * r
			p.x = lp.x + off.x; p.z = lp.z + off.y
	return p

func _play(n: String, spd: float) -> void:
	anim.speed_scale = spd
	if _cur != n:
		_cur = n
		anim.play(n, 0.3)
