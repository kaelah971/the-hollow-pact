class_name SwampBoat
extends Interactable
## Drivable & rideable swamp boat (GDD Section 4.2 & Milestone 1).
## Parent handles buoyancy, steering, water/island bounds, and dock disembarkation;
## child `VisualMesh` holds the greybox hull primitives and floating label.

signal boarded(actor: Node)
signal disembarked(actor: Node)

@export var water_y: float = -0.35
@export var max_speed: float = 8.0
@export var turn_speed: float = 2.1
@export var drag: float = 2.4

## Navigable swamp water rectangle in world XZ (x_min, z_min, width, depth)
var water_bounds: Rect2 = Rect2(-132.0, -92.0, 82.0, 92.0)
## Solid island footprint to keep boat outside the dry island center: Array of {"center": Vector2, "radius": float}
var solid_islands: Array = []
## Safe dock / shore disembark positions: Array of Vector3
var disembark_points: Array = []

var rider: Node3D = null
var velocity_xz: Vector2 = Vector2.ZERO
var _bob_t: float = 0.0
var _seat_marker: Node3D

func _ready() -> void:
	super._ready()
	action_verb = "Board"
	if display_name == "Object":
		display_name = "Swamp Boat"
	interact_range = 4.2
	_build_boat()

func _build_boat() -> void:
	# Seat anchor on parent
	_seat_marker = Node3D.new()
	_seat_marker.name = "SeatPoint"
	_seat_marker.position = Vector3(0.0, 0.55, 0.15)
	add_child(_seat_marker)

	# VisualMesh: Phase 2 Meshy wooden skiff boat (auto-aligned so hull length runs along local Z)
	var vm := _ensure_visual_mesh_node()
	var boat_3d := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/swamp_boat.glb", 4.1, -1, 0.0, Vector3(0.0, -0.05, 0.0))
	if boat_3d != null:
		var b_aabb := HollowVisuals.compute_mesh_aabb(boat_3d)
		if b_aabb.size.x > b_aabb.size.z:
			boat_3d.rotation_degrees.y = 90.0
		_label_3d = create_floating_label(vm, "[E] Board Boat", Vector3(0.0, 1.55, 0.0), Color(1.0, 0.96, 0.72))
		return

	var hull := BoxMesh.new()
	hull.size = Vector3(1.65, 0.48, 3.6)
	setup_greybox_visual(hull, Color(0.42, 0.28, 0.16), "[E] Board Boat", 1.55, Vector3(0.0, 0.24, 0.0), true)

func get_seat_global_position() -> Vector3:
	return _seat_marker.global_position

func get_interaction_point() -> Vector3:
	return global_position + Vector3(0.0, 0.75, 0.0)

func can_interact(actor: Node) -> bool:
	if rider != null and rider != actor:
		return false
	return super.can_interact(actor)

func get_prompt(actor: Node) -> String:
	if rider == actor:
		return "[E] Disembark Boat"
	return "[E] Board %s" % display_name

func _on_interact(actor: Node) -> Dictionary:
	if rider == null:
		if actor != null and actor.has_method("board_boat"):
			rider = actor
			actor.board_boat(self)
			set_focused(false)
			if _label_3d != null:
				_label_3d.visible = false
			boarded.emit(actor)
			HollowAudio.play_3d("water_splash", global_position, -4.5, 28.0, 0.90)
			return {
				"ok": true,
				"boarded": true,
				"message": "Boarded %s. Use W/S to row, A/D to steer, [E] to disembark." % display_name,
			}
	elif rider == actor:
		return try_disembark(actor)
	return {"ok": false, "message": "Boat is occupied."}

func try_disembark(actor: Node) -> Dictionary:
	if rider != actor:
		return {"ok": false, "message": ""}
	var drop_pos := _find_safe_disembark_position()
	rider = null
	velocity_xz = Vector2.ZERO
	if _label_3d != null:
		_label_3d.visible = true
	if actor != null and actor.has_method("exit_boat"):
		actor.exit_boat(drop_pos)
	disembarked.emit(actor)
	HollowAudio.play_3d("water_splash", global_position, -5.0, 28.0, 1.05)
	return {
		"ok": true,
		"disembarked": true,
		"position": drop_pos,
		"message": "Disembarked at nearest dock/shore.",
	}

func _find_safe_disembark_position() -> Vector3:
	var best_pos := global_position + Vector3(2.2, 0.9, 0.0)
	var best_dist := INF
	for p in disembark_points:
		var pt: Vector3 = p
		var d := Vector2(pt.x - global_position.x, pt.z - global_position.z).length()
		if d < best_dist:
			best_dist = d
			best_pos = pt
	if best_dist <= 16.0:
		return best_pos
	# Otherwise step toward the closest water boundary bank
	var x := global_position.x
	var z := global_position.z
	var east_edge := water_bounds.position.x + water_bounds.size.x + 2.2
	return Vector3(east_edge, 0.35, clampf(z, water_bounds.position.y + 4.0, water_bounds.position.y + water_bounds.size.y - 4.0))

func drive(forward_input: float, turn_input: float, delta: float) -> void:
	if absf(turn_input) > 0.01:
		rotation.y -= turn_input * turn_speed * delta
	var fwd := -global_transform.basis.z
	var fwd_xz := Vector2(fwd.x, fwd.z).normalized()
	if absf(forward_input) > 0.01:
		velocity_xz += fwd_xz * forward_input * 22.0 * delta
	velocity_xz = velocity_xz.lerp(Vector2.ZERO, clampf(drag * delta, 0.0, 1.0))
	if velocity_xz.length() > max_speed:
		velocity_xz = velocity_xz.normalized() * max_speed

	var next_x := clampf(global_position.x + velocity_xz.x * delta, water_bounds.position.x + 2.2, water_bounds.position.x + water_bounds.size.x - 2.2)
	var next_z := clampf(global_position.z + velocity_xz.y * delta, water_bounds.position.y + 2.2, water_bounds.position.y + water_bounds.size.y - 2.2)

	# Keep boat outside solid island landmass circles so it docks cleanly along the island perimeter
	for isl in solid_islands:
		var c: Vector2 = isl["center"]
		var r: float = float(isl["radius"]) + 1.8
		var off := Vector2(next_x, next_z) - c
		var dist := off.length()
		if dist < r and dist > 0.001:
			var pushed := c + off.normalized() * r
			next_x = pushed.x
			next_z = pushed.y

	global_position.x = next_x
	global_position.z = next_z

func _physics_process(delta: float) -> void:
	_bob_t += delta
	global_position.y = water_y + sin(_bob_t * 2.1 + global_position.x * 0.2) * 0.04
	if rider == null and velocity_xz.length() > 0.01:
		velocity_xz = velocity_xz.lerp(Vector2.ZERO, clampf(drag * delta, 0.0, 1.0))
