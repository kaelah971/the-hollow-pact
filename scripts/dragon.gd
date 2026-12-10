extends CharacterBody3D
## Draalyyr, the Twin-Maw: a thing that should not be in the ruins, and is.
##
## It has no skeleton, so its movement is sold with the body instead of a rig: it surges forward on the
## strike, rears back on the wind-up, and settles when it dies.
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
var _probed := false
var _age := 0.0

var _mats: Array = []
var _tools: Array = []
var _mat_index := {}
var _counts := [0, 0, 0]


func _ready() -> void:
	# it must stand on the world like anything else: with layer 0 the physics server never paired it with the
	# terrain, so it sank through the ground and its body followed it out of sight
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.LOW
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


## Draalyyr's body, built from primitives and merged into one mesh.
##
## The visual is parented to the scene root, not to this body, and is created a frame after the creature
## spawns. A mesh added anywhere under this CharacterBody3D - or added during its _ready - is never handed
## to the renderer: it reports itself visible, on layer 1, inside the camera frustum, and contributes no
## primitives at all. The identical mesh parented to the root a frame later draws perfectly, so it lives
## there and follows the body every frame. It faces -Z.
func _build_body() -> void:
	model = Node3D.new()
	model.name = "Body"
	add_child(model)
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.22, 0.195, 0.175)
	hide.roughness = 0.72
	var belly := StandardMaterial3D.new()
	belly.albedo_color = Color(0.36, 0.125, 0.095)
	belly.roughness = 0.82
	var horn := StandardMaterial3D.new()
	horn.albedo_color = Color(0.55, 0.50, 0.42)
	horn.roughness = 0.55
	_mats = [hide, belly, horn]
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(st)
	_mat_index = {hide: 0, belly: 1, horn: 2}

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

	# the Meshy wyrm, baked to a native mesh resource (the .glb instanced directly never draws in this
	# renderer); the primitives stay as a fallback if it is missing
	var baked: Mesh = load("res://assets/dragon/dragon_mesh.res")
	if baked != null:
		_add_mesh.call_deferred(baked, 2.6)   # 1.9 m as authored: a five-metre wyrm
		return

	# merge the whole creature into one mesh, one surface per material
	var merged := ArrayMesh.new()
	for i in 3:
		var tb: SurfaceTool = _tools[i]
		if _counts[i] == 0:
			continue
		tb.set_material(_mats[i])
		merged = tb.commit(merged)
	_add_mesh.call_deferred(merged, 0.78)


## The finished body is added a frame later. A MeshInstance3D created during this node's _ready is never
## handed to the renderer - it reports itself visible, on layer 1, inside the frustum and contributes no
## primitives at all - while the identical node added one frame later draws perfectly.
func _add_mesh(merged: Mesh, scl := 1.0) -> void:
	await get_tree().process_frame
	if not is_inside_tree() or model == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "BodyMesh"
	mi.mesh = merged
	mi.scale = Vector3.ONE * scl
	# its origin is at the centre of the body, so lift it by half its height or it stands buried to the
	# shoulders and all that shows is the top of its head
	var ab := merged.get_aabb()
	mi.position.y = -ab.position.y * scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # it has to sit in the light
	model.add_child(mi)

func _add(mat: Material, mesh: Mesh, xf: Transform3D) -> void:
	var i: int = _mat_index.get(mat, 0)
	var st: SurfaceTool = _tools[i]
	st.append_from(mesh, 0, xf)
	_counts[i] += 1


func _ball(scale_v: Vector3, mat: Material, pos: Vector3) -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 12
	s.rings = 6
	_add(mat, s, Transform3D(Basis().scaled(scale_v), pos))


func _box(size_v: Vector3, mat: Material, pos: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size_v
	_add(mat, b, Transform3D(Basis(), pos))


func _limb(r0: float, r1: float, h: float, mat: Material, pos: Vector3, rot: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = 8
	_add(mat, c, Transform3D(Basis.from_euler(rot), pos))


func _cone(r: float, h: float, mat: Material, pos: Vector3, rot: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	_add(mat, c, Transform3D(Basis.from_euler(rot), pos))


# ------------------------------------------------------------------------------------------------- state
func _physics_process(delta: float) -> void:
	if player == null:
		return
	state_t += delta
	_bob += delta
	_pin_to_ground(delta)
	_age += delta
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


## It stands on the ground as drawn, not on whatever colliders happen to be under it: a boss that falls
## through a gap in the ruins and follows its own body underground is a bug that cost two rounds.
func _pin_to_ground(delta: float) -> void:
	if world == null or not world.has_method("ground_point"):
		return
	var g: Vector3 = world.ground_point(Vector2(global_position.x, global_position.z))
	global_position.y = lerpf(global_position.y, g.y + 0.06, clampf(12.0 * delta, 0.0, 1.0))
	velocity.y = 0.0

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
	if model:
		model.position.y = sin(_bob * 0.9) * 0.04
		model.rotation.z = sin(_bob * 0.7) * 0.015   # breathing, not a statue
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
	if to.length() < 0.1 or model == null:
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
	if model:
		model.position.y = absf(sin(_bob * 3.2)) * 0.12
		model.rotation.z = sin(_bob * 3.2) * 0.03
	if d > AGGRO * 2.2:
		# she has run far enough: it settles and the bar goes away
		_enter(DORMANT)
		awakened = false
		if game.hud and game.hud.has_method("hide_boss"):
			game.hud.hide_boss()


func _bite() -> void:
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
	if game.hud:
		game.hud.flash_hit()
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
	if not awakened:
		wake()


func _apply_flash() -> void:
	var on := _flash > 0.0
	for m in _mats:
		var sm := m as StandardMaterial3D
		if sm == null:
			continue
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
