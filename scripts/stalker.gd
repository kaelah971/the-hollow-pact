extends CharacterBody3D
## The stalker. Active from twilight until dawn. Closes fast while off screen, creeps while watched,
## chases inside CHASE_RANGE, never enters a lit lantern's safe zone. Solid: collides with trunks and walls
## and steers around them (Steering). Loses the player when she hides (crouched, line of sight blocked)
## and then searches her last known position.

signal caught

const CHASE_RANGE := 15.0
const CATCH_RANGE := 1.25
const SIGHT_RANGE := 70.0
const SPEED_SEEN_STALK := 0.45
const SPEED_UNSEEN_STALK := 4.6
const SPEED_SEEN_CHASE := 1.3
const SPEED_UNSEEN_CHASE := 6.3
const SPEED_SEARCH := 2.2
const SPAWN_DIST := 48.0
const LEASH := 80.0
const SENSE_PERIOD := 25.0        # while searching, it "feels" her direction this often (keeps the night tense)

enum { HUNT, SEARCH }

var game: Node
var world: Node3D
var player: Node3D
var camera: Camera3D
var active := false
var grace := 0.0
var seen := false                  # the player's camera sees it
var detects := false               # it can sense the player right now
var state := HUNT
var last_known := Vector3.ZERO
var speed_now := 0.0
var steer := Steering.new()
var _search_t := 0.0
var _wander_target := Vector3.ZERO

const THINK_RATE := 10.0
var _think_t := randf() * 0.1
var _want := Vector3.ZERO

var model: Node3D
var anim: AnimationPlayer
var _cur := ""

func _ready() -> void:
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 2.0; cs.shape = cap; cs.position.y = 1.0
	add_child(cs)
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
	process_mode = Node.PROCESS_MODE_PAUSABLE

func set_active(on: bool) -> void:
	if on == active: return
	active = on
	visible = on
	if on:
		relocate(SPAWN_DIST)
		grace = 6.0
		state = HUNT
	else:
		global_position = Vector3(0, -200, 0)

## Somewhere behind the player, off screen, outside safe zones and not inside an obstacle.
func relocate(dist: float) -> void:
	var back: Vector3 = camera.global_transform.basis.z
	back.y = 0
	back = back.normalized()
	var lim: float = world.HALF - 5.0
	for attempt in 24:
		var ang := randf_range(-0.9, 0.9) + (0.0 if attempt < 12 else randf_range(-2.0, 2.0))
		var p: Vector3 = player.global_position + back.rotated(Vector3.UP, ang) * dist
		p.x = clampf(p.x, -lim, lim); p.z = clampf(p.z, -lim, lim)
		if game.is_in_safe_zone(p) or camera.is_position_in_frustum(p + Vector3.UP): continue
		if world.obstacles.is_blocked(Vector2(p.x, p.z), 0.6): continue
		_place(Vector2(p.x, p.z))
		return
	var p2: Vector3 = player.global_position + back * dist
	_place(Vector2(clampf(p2.x, -lim, lim), clampf(p2.z, -lim, lim)))

func _place(p: Vector2) -> void:
	global_position = world.ground_point(p) + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	steer.reset()

func distance_to_player() -> float:
	if not active: return INF
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

## Distance over which the danger vignette/heartbeat ramps up.
func danger_range() -> float:
	return 26.0

func eye_position() -> Vector3:
	return global_position + Vector3(0, 1.75, 0)

func _is_seen() -> bool:
	var head := global_position + Vector3(0, 1.6, 0)
	if not camera.is_position_in_frustum(head) and not camera.is_position_in_frustum(global_position + Vector3.UP * 0.5):
		return false
	return camera.global_position.distance_to(head) < 70.0

func _physics_process(delta: float) -> void:
	if not active: return
	grace = maxf(grace - delta, 0.0)
	var pp: Vector3 = player.global_position
	var to := pp - global_position; to.y = 0
	var dist := to.length()
	if dist > LEASH:
		relocate(SPAWN_DIST * 0.8)
		return
	seen = _is_seen()
	# senses + path planning run at THINK_RATE (GDScript on wasm is the cost); movement runs every frame
	_think_t -= delta
	var think := _think_t <= 0.0
	if think:
		_think_t = 1.0 / THINK_RATE
		detects = game.monster_detects(self, SIGHT_RANGE, 10.0, true)
	if detects:
		state = HUNT
		last_known = pp
		_search_t = 0.0
	elif state == HUNT:
		state = SEARCH
		_wander_target = last_known
	var target := pp
	var base_speed: float
	if state == HUNT:
		var chasing := dist <= CHASE_RANGE
		if chasing: base_speed = SPEED_SEEN_CHASE if seen else SPEED_UNSEEN_CHASE
		else: base_speed = SPEED_SEEN_STALK if seen else SPEED_UNSEEN_STALK
	else:
		_search_t += delta
		if Vector2(global_position.x - _wander_target.x, global_position.z - _wander_target.z).length() < 1.5:
			var r := 4.0 + minf(_search_t, 20.0) * 0.6  # widening search around the last known spot
			var a := randf() * TAU
			_wander_target = last_known + Vector3(cos(a) * r, 0, sin(a) * r)
		if _search_t > SENSE_PERIOD:     # it never gives up for long
			_search_t = 0.0
			last_known = pp + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
			_wander_target = last_known
		target = _wander_target
		base_speed = SPEED_SEEN_STALK if seen else SPEED_SEARCH
	if grace > 0.0: base_speed = minf(base_speed, 1.0)
	var player_safe: bool = game.is_in_safe_zone(pp)
	if player_safe and dist < 9.0 and state == HUNT: base_speed = 0.0  # lurks at the edge of the light
	if think:
		_want = steer.direction(global_position, target, world.obstacles, 0.32, 1.0 / THINK_RATE, speed_now, base_speed)
	var want := _avoid_light(_want)
	var v := want * base_speed
	if state == HUNT and dist < 0.9: v = Vector3.ZERO
	velocity.x = v.x; velocity.z = v.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	StepUp.try_step(self, v, 0.3)
	speed_now = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	var face := (to if state == HUNT else v)
	if face.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), clampf(8.0 * delta, 0.0, 1.0))
	if speed_now < 0.15: _play("idle", 0.6)
	elif speed_now < 3.0: _play("walk", maxf(speed_now / 1.6, 0.35))
	else: _play("sprint", speed_now / 5.6)
	if grace <= 0.0 and dist < CATCH_RANGE and not player_safe and detects:
		caught.emit()

## Removes any velocity component that would carry it into a lit lantern's light; pushes it out if inside.
func _avoid_light(dir: Vector3) -> Vector3:
	for l in game.lanterns:
		if not l.lit: continue
		var lp: Vector3 = l.global_position
		var off := Vector3(global_position.x - lp.x, 0, global_position.z - lp.z)
		var d := off.length()
		var r: float = l.SAFE_RADIUS + 0.4
		if d < r + 1.0:
			var n := off / maxf(d, 0.01)
			if d < r: return n                         # inside: leave the light
			var inward := -dir.dot(n)
			if inward > 0.0:
				dir = (dir + n * inward).normalized() * dir.length()
	return dir

func _play(n: String, spd: float) -> void:
	anim.speed_scale = spd
	if _cur != n:
		_cur = n
		anim.play(n, 0.3)
