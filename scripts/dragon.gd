extends CharacterBody3D
## Draalyyr, the Twin-Maw: a thing that should not be in the ruins, and is.
##
## It has no skeleton - the Meshy model is a single static mesh - so its movement is sold with the body
## instead of a rig: it surges forward on the strike, rears back on the wind-up, and settles when it dies.
##
## The fight is deliberately unfair to begin with: it sees her from a long way off, closes fast, and its
## bite takes a quarter of her health. It only becomes winnable because the strike leaves it open - for
## just over a second after it bites it is slow and takes half again as much damage. The intended loop is
## to bait the bite, step out of it, and cut it while it is recovering.

var game: Node
var world: Node3D
var player: CharacterBody3D

const MAX_HP := 26.0        # about a dozen sword blows, fewer if she takes the openings
const AGGRO := 24.0
const WALK := 3.4
const BITE_RANGE := 5.2
const BITE_ARC := 0.45          # dot() against the facing: about 60 degrees either side
const BITE_DAMAGE := 26.0
const WINDUP_TIME := 0.62
const BITE_TIME := 0.20
const RECOVER_TIME := 1.35
const ROAR_TIME := 1.1

enum { DORMANT, ROAR, CHASE, WINDUP, BITE, RECOVER, DEAD }

var hp := MAX_HP
var state := DORMANT
var state_t := 0.0
var dead := false
var awakened := false

var model: Node3D
var _flash := 0.0
var _bob := 0.0
var _home := Vector3.ZERO

const DRAGON := preload("res://assets/dragon/dragon.glb")

var _mats: Array = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1          # the world, so it does not walk through walls
	_home = global_position
	_build_body()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.5
	cyl.height = 2.6
	shape.shape = cyl
	shape.position.y = 1.3
	add_child(shape)
	state = DORMANT


## Draalyyr's body, in primitives. The Meshy mesh will not submit in the Compatibility renderer - it
## uploads, reports a sane AABB, and never draws, even rebuilt from its own vertex arrays - so rather than
## ship an invisible boss it is built here out of the same shapes the rest of the game uses. It faces -Z.
func _build_body() -> void:
	model = Node3D.new()
	model.name = "Body"
	add_child(model)
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.21, 0.185, 0.165)
	hide.roughness = 0.72
	var belly := StandardMaterial3D.new()
	belly.albedo_color = Color(0.36, 0.125, 0.095)
	belly.roughness = 0.82
	var horn := StandardMaterial3D.new()
	horn.albedo_color = Color(0.55, 0.50, 0.42)
	horn.roughness = 0.55
	_mats = [hide, belly, horn]

	# torso: hips and chest, the chest heavier
	_ball(Vector3(1.55, 1.20, 1.85), hide, Vector3(0, 1.55, 0.85))
	_ball(Vector3(1.50, 1.32, 1.75), hide, Vector3(0, 1.72, -0.65))
	_ball(Vector3(1.25, 1.05, 1.15), belly, Vector3(0, 1.35, -0.30))
	# neck, reaching forward and up
	_limb(0.55, 0.42, 1.30, hide, Vector3(0, 1.95, -1.65), Vector3(-0.55, 0, 0))
	_limb(0.42, 0.33, 1.20, hide, Vector3(0, 2.42, -2.42), Vector3(-0.30, 0, 0))
	# head: a long skull with a low jaw
	_box(Vector3(0.86, 0.60, 1.35), hide, Vector3(0, 2.62, -3.15))
	_box(Vector3(0.74, 0.26, 1.05), belly, Vector3(0, 2.36, -3.30))
	# horns, swept back
	_cone(0.13, 0.95, horn, Vector3(0.34, 2.92, -2.95), Vector3(-0.9, 0, 0.25))
	_cone(0.13, 0.95, horn, Vector3(-0.34, 2.92, -2.95), Vector3(-0.9, 0, -0.25))
	# teeth
	for i in 4:
		var z := -3.62 + i * 0.20
		_cone(0.045, 0.22, horn, Vector3(0.30, 2.40, z), Vector3(PI, 0, 0))
		_cone(0.045, 0.22, horn, Vector3(-0.30, 2.40, z), Vector3(PI, 0, 0))
	# neck and back spikes
	for i in 6:
		var t := float(i) / 5.0
		var p := Vector3(0, lerpf(2.55, 2.05, t), lerpf(-2.75, -0.15, t))
		_cone(0.10, 0.55, horn, p, Vector3(-0.35, 0, 0))
	# tail, four tapering lengths sweeping behind
	_limb(0.62, 0.46, 1.25, hide, Vector3(0, 1.45, 2.10), Vector3(1.35, 0, 0))
	_limb(0.46, 0.32, 1.25, hide, Vector3(0, 1.05, 3.15), Vector3(1.55, 0, 0))
	_limb(0.32, 0.18, 1.20, hide, Vector3(0, 0.62, 4.15), Vector3(1.72, 0, 0))
	_limb(0.18, 0.05, 1.00, hide, Vector3(0, 0.30, 5.05), Vector3(1.85, 0, 0))
	# legs, with feet
	for side in [-1.0, 1.0]:
		_limb(0.30, 0.24, 1.30, hide, Vector3(side * 0.92, 0.75, -1.05), Vector3(0, 0, side * 0.12))
		_box(Vector3(0.46, 0.22, 0.72), hide, Vector3(side * 0.96, 0.11, -1.15))
		_limb(0.34, 0.27, 1.35, hide, Vector3(side * 1.00, 0.80, 1.35), Vector3(0, 0, side * 0.10))
		_box(Vector3(0.50, 0.22, 0.78), hide, Vector3(side * 1.04, 0.11, 1.45))
		# claws
		for k in 3:
			_cone(0.05, 0.28, horn, Vector3(side * 1.04, 0.10, -1.48 + k * 0.30), Vector3(1.4, 0, 0))


func _ball(scale_v: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 12
	s.rings = 6
	return _attach(s, mat, pos, Vector3.ZERO, scale_v)


func _box(size_v: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_v
	return _attach(b, mat, pos)


func _limb(r0: float, r1: float, h: float, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = 8
	return _attach(c, mat, pos, rot)


func _cone(r: float, h: float, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	return _attach(c, mat, pos, rot)


func _attach(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)
	return mi


# ------------------------------------------------------------------------------------------------- state
func _physics_process(delta: float) -> void:
	if player == null:
		return
	state_t += delta
	_bob += delta
	if _flash > 0.0:
		_flash -= delta
		_apply_flash()
	match state:
		DORMANT:
			_idle(delta)
		ROAR:
			_face(delta, 2.5)
			if state_t > ROAR_TIME:
				_enter(CHASE)
		CHASE:
			_chase(delta)
		WINDUP:
			_face(delta, 1.6)
			# it rears back before it comes down
			if state_t < 0.05:
				game.event("dragon winds up")
			if state_t > WINDUP_TIME:
				_enter(BITE)
				_bite()
		BITE:
			if state_t > BITE_TIME:
				_enter(RECOVER)
		RECOVER:
			if state_t > RECOVER_TIME:
				_enter(CHASE)
		DEAD:
			pass


func _enter(s: int) -> void:
	state = s
	state_t = 0.0


func _idle(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	model.position.y = sin(_bob * 0.9) * 0.04
	if player and global_position.distance_to(player.global_position) < AGGRO:
		wake()


## It notices her. The bar comes up, and the fight is on.
func wake() -> void:
	if awakened or dead:
		return
	awakened = true
	_enter(ROAR)
	game.event("dragon wakes")
	if game.hud and game.hud.has_method("show_boss"):
		game.hud.show_boss("Draalyyr, the Twin-Maw", 1.0)


func _face(delta: float, rate: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	if to.length() < 0.1:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z) + PI, clampf(rate * delta, 0.0, 1.0))


func _chase(delta: float) -> void:
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	_face(delta, 3.4)
	if d < BITE_RANGE * 0.85:
		_enter(WINDUP)
		return
	var dir := to.normalized() if d > 0.01 else Vector3.ZERO
	velocity.x = dir.x * WALK
	velocity.z = dir.z * WALK
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	# a heavy, rolling gait
	model.position.y = absf(sin(_bob * 3.2)) * 0.12
	model.rotation.z = sin(_bob * 3.2) * 0.03
	if d > AGGRO * 2.2:
		# she has run far enough: it settles and the bar goes away
		_enter(DORMANT)
		awakened = false
		if game.hud and game.hud.has_method("hide_boss"):
			game.hud.hide_boss()


func _bite() -> void:
	# lunge
	var fwd := -model.global_transform.basis.z
	fwd.y = 0.0
	velocity = fwd.normalized() * 6.5
	move_and_slide()
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var facing := (-model.global_transform.basis.z)
	facing.y = 0.0
	facing = facing.normalized()
	if d < BITE_RANGE + 0.8 and (d < 1.2 or facing.dot(to.normalized()) > BITE_ARC):
		_hit_player()


func _hit_player() -> void:
	if game.busy or player == null:
		return
	player.take_hit(global_position)
	if game.survival:
		game.survival.damage(BITE_DAMAGE)
	game.event("dragon bite")


# ------------------------------------------------------------------------------------------------- damage
## The sword finds it. While it is recovering from a bite the blow lands harder - that is the whole fight.
func take_damage(dmg: int, from: Vector3) -> void:
	if dead:
		return
	var amount := float(dmg)
	if state == RECOVER:
		amount *= 1.6
	hp -= amount
	_flash = 0.16
	if game.hud and awakened:
		game.hud.set_boss_health(maxf(hp, 0.0) / MAX_HP)
	game.event("dragon hit %.0f" % amount)
	if hp <= 0.0:
		_die()
		return
	# it turns on whoever cut it
	if not awakened:
		wake()


func _apply_flash() -> void:
	var on := _flash > 0.0
	for m in _mats:
		var sm := m as StandardMaterial3D
		if sm == null: continue
		sm.emission_enabled = on
		sm.emission = Color(0.9, 0.2, 0.15)
		sm.emission_energy_multiplier = 1.4 if on else 0.0


func _die() -> void:
	dead = true
	_enter(DEAD)
	velocity = Vector3.ZERO
	if game.hud and game.hud.has_method("hide_boss"):
		game.hud.hide_boss()
	game.event("dragon slain")
	if game.has_method("on_dragon_slain"):
		game.on_dragon_slain()
	# it folds where it stands
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "rotation:z", 1.35, 1.2)
	tw.tween_property(model, "position:y", -0.55, 1.2)
	tw.tween_property(model, "scale", Vector3(1.0, 0.7, 1.0), 1.2)


func is_dead() -> bool:
	return dead
