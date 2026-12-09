extends CharacterBody3D
## A relic thief: one of the people who scattered the relics across the valley. He follows her when she is carrying
## one, rushes in when he thinks he can, grabs the relic and bolts for the trees. Cut him down (4 knife blows, 2
## arrows, 1 bullet) and the relic falls where he does. If he gets clean away, the relic turns up back at its site.

signal stole(id: String)
signal dropped(id: String)
signal escaped(id: String)

enum { STALK, RUSH, GRAB, FLEE, DEAD }

const STALK_DIST := 14.0
const RUSH_DIST := 7.5
const GRAB_DIST := 2.0
const WALK_SPEED := 2.5
const RUN_SPEED := 5.0
const HP := 4
const ESCAPE_DIST := 90.0

var game: Node
var world: Node3D
var player: CharacterBody3D
var state := STALK
var hp := HP
var dead := false
var carrying := ""            # the relic site id he has taken, empty while he has nothing
var steer := Steering.new()
var model: Node3D
var anim: AnimationPlayer
var _mat: StandardMaterial3D
var _target := Vector3.ZERO
var _want := Vector3.ZERO
var _cur := ""
var _think_t := 0.0
var _flash_t := 0.0
var _t := 0.0
var _stun := 0.0

func _ready() -> void:
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.LOW | Layers.MONSTER
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new(); cs.name = "Shape"
	var cap := CapsuleShape3D.new(); cap.radius = 0.36; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	# the same rigged man as the trader, but dressed in the dark
	model = (load("res://assets/trader/trader.scn") as PackedScene).instantiate()
	add_child(model)
	var mi: MeshInstance3D = model.find_child("Mesh_0", true, false)
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = load("res://assets/trader/trader_albedo.png")
	_mat.albedo_color = Color(0.34, 0.33, 0.36)
	_mat.roughness = 1.0
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	anim = AnimationPlayer.new()
	add_child(anim)
	anim.root_node = anim.get_path_to(model)
	anim.add_animation_library("", AnimUtil.build_library(anim, skel, ["idle", "walk", "sprint", "punch"], ["punch"]))
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_play("walk", 0.8)

func distance_to_player() -> float:
	return Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()

func take_damage(dmg: int, from: Vector3) -> void:
	if dead: return
	hp -= dmg
	_flash_t = 0.12
	_mat.albedo_color = Color(1.7, 0.45, 0.4)
	var away := global_position - from; away.y = 0
	if away.length() > 0.01:
		velocity.x = away.normalized().x * 3.0
		velocity.z = away.normalized().z * 3.0
	game.event("thief hurt")
	if hp <= 0: _die()

func _die() -> void:
	if dead: return
	dead = true
	state = DEAD
	set_physics_process(false)
	var shape := get_node_or_null("Shape") as CollisionShape3D
	if shape: shape.set_deferred("disabled", true)
	anim.stop()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model, "rotation:z", -PI * 0.5, 0.5)
	tw.tween_property(model, "position:y", 0.3, 0.5)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tw.chain().tween_property(_mat, "albedo_color:a", 0.0, 1.8).set_delay(3.0)
	tw.chain().tween_callback(queue_free)
	if carrying != "":
		dropped.emit(carrying)
		carrying = ""

## Grabs the relic she is carrying and runs.
func _grab() -> void:
	if carrying != "": return
	if GameState.relics_held.is_empty(): return
	carrying = String(GameState.relics_held[0])
	state = FLEE
	stole.emit(carrying)
	game.event("relic stolen")
	_play("sprint", 1.0)

## Dazed by a ward: it cannot move for a moment.
func stun(seconds: float) -> void:
	_stun = maxf(_stun, seconds)
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	if dead: return
	if _stun > 0.0:
		_stun -= delta
		velocity.x = 0; velocity.z = 0
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		return
	_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0: _mat.albedo_color = Color(0.34, 0.33, 0.36)
	var dist := distance_to_player()
	var speed := 0.0
	if carrying != "":
		# run for the trees, away from her
		state = FLEE
		var away := global_position - player.global_position; away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
		_target = global_position + away * 25.0
		speed = RUN_SPEED
		if dist > ESCAPE_DIST:
			var id := carrying
			carrying = ""
			escaped.emit(id)
			queue_free()
			return
	else:
		if dist < GRAB_DIST and not GameState.relics_held.is_empty():
			_grab()
			return
		if dist < RUSH_DIST:
			state = RUSH
			_target = player.global_position
			speed = RUN_SPEED
		elif dist > STALK_DIST + 4.0 or dist < STALK_DIST - 2.0:
			state = STALK
			var to := global_position - player.global_position; to.y = 0
			to = to.normalized() if to.length() > 0.1 else Vector3(1, 0, 0)
			_target = player.global_position + to * STALK_DIST
			speed = WALK_SPEED
		else:
			state = STALK
			_target = global_position
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 0.15
		_want = steer.direction(global_position, _target, world.obstacles, 0.38, 0.15, speed_now(), speed)
	var v := _want * speed
	velocity.x = v.x; velocity.z = v.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	StepUp.try_step(self, velocity, 0.3)
	var facing := v if speed > 0.2 else (player.global_position - global_position)
	if Vector2(facing.x, facing.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), clampf(6.0 * delta, 0.0, 1.0))
	if speed_now() < 0.3: _play("idle", 0.6)
	else: _play("sprint" if speed >= RUN_SPEED - 0.1 else "walk", clampf(speed_now() / 3.2, 0.6, 1.3))

func speed_now() -> float:
	return Vector2(get_real_velocity().x, get_real_velocity().z).length()

func _play(n: String, spd: float) -> void:
	anim.speed_scale = spd
	if _cur != n:
		_cur = n
		anim.play(n, 0.3)
