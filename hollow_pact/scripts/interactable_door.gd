class_name InteractableDoor
extends Interactable
## Swinging house / interior door with solid collision and optional flag/key lock.
## Parent node handles hinge pivot & collision; child `VisualMesh` holds the greybox door panel.

@export var door_width: float = 1.3
@export var door_height: float = 2.4
@export var door_thickness: float = 0.14
@export var open_angle_deg: float = 95.0
@export var start_open: bool = false

var is_open: bool = false
var _hinge: Node3D
var _body: StaticBody3D
var _target_yaw: float = 0.0

func _ready() -> void:
	super._ready()
	is_open = start_open
	_target_yaw = deg_to_rad(open_angle_deg) if is_open else 0.0
	_build_door()
	_hinge.rotation.y = _target_yaw

func _build_door() -> void:
	# Hinge sits at local origin (left edge of doorway). Door panel extends +X.
	_hinge = Node3D.new()
	_hinge.name = "DoorHinge"
	add_child(_hinge)

	_body = StaticBody3D.new()
	_body.name = "DoorCollision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(door_width, door_height, door_thickness)
	col.shape = box_shape
	col.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	_body.add_child(col)
	_hinge.add_child(_body)

	# Keep VisualMesh under the hinge so swapping the door model rotates cleanly with the hinge.
	var old_vm := get_node_or_null("VisualMesh")
	if old_vm != null:
		remove_child(old_vm)
		old_vm.queue_free()

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	_hinge.add_child(vm)

	var panel := MeshInstance3D.new()
	panel.name = "DoorPanel"
	var bm := BoxMesh.new()
	bm.size = Vector3(door_width, door_height, door_thickness)
	panel.mesh = bm
	panel.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.30, 0.18) if required_flag.is_empty() and required_item.is_empty() else Color(0.42, 0.18, 0.18)
	mat.roughness = 0.85
	panel.material_override = mat
	vm.add_child(panel)

	# Simple doorknob cue
	var knob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	knob.mesh = sm
	knob.position = Vector3(door_width - 0.18, 1.05, door_thickness * 0.65)
	var kmat := StandardMaterial3D.new()
	kmat.albedo_color = Color(0.92, 0.78, 0.25)
	knob.material_override = kmat
	vm.add_child(knob)

	# Phase 2 3D Medieval Wood/Iron Door mesh fitted cleanly to doorway dimensions
	var door_tint := Color(1.0, 0.96, 0.90) if (required_flag.is_empty() and required_item.is_empty()) else Color(0.85, 0.52, 0.48)
	var door_3d := HollowVisuals.mount_mesh_res_box(
		vm,
		"res://assets/ruins/door_mesh.res",
		"res://assets/ruins/door_albedo.jpg",
		Vector3(door_width, door_height, door_thickness * 1.15),
		Vector3(door_width * 0.5, 0.0, 0.0),
		door_tint
	)
	if door_3d != null:
		panel.visible = false
		knob.visible = false

	# Highlight outline
	var hi := MeshInstance3D.new()
	hi.name = "HighlightOutline"
	hi.mesh = bm
	hi.position = panel.position
	hi.scale = Vector3(1.04, 1.03, 1.35)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(HIGHLIGHT_COLOR.r, HIGHLIGHT_COLOR.g, HIGHLIGHT_COLOR.b, 0.35)
	hmat.emission_enabled = true
	hmat.emission = HIGHLIGHT_COLOR
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.cull_mode = BaseMaterial3D.CULL_FRONT
	hi.material_override = hmat
	hi.visible = false
	vm.add_child(hi)
	_highlight_mesh = hi

	var lbl_text := "[E] %s" % display_name
	_label_3d = create_floating_label(vm, lbl_text, Vector3(door_width * 0.5, door_height + 0.35, 0.0), Color(1.0, 0.95, 0.75), 0.0055)

func _physics_process(delta: float) -> void:
	if _hinge == null:
		return
	var diff := _target_yaw - _hinge.rotation.y
	if absf(diff) > 0.002:
		_hinge.rotation.y = lerpf(_hinge.rotation.y, _target_yaw, clampf(delta * 9.0, 0.0, 1.0))
	else:
		_hinge.rotation.y = _target_yaw

func get_interaction_point() -> Vector3:
	if _hinge != null:
		return _hinge.to_global(Vector3(door_width * 0.5, 1.1, 0.0))
	return global_position

func get_prompt(_actor: Node) -> String:
	if is_locked():
		return "[E] %s (%s)" % [display_name, locked_hint]
	return "[E] Close %s" % display_name if is_open else "[E] Open %s" % display_name

func _on_interact(_actor: Node) -> Dictionary:
	is_open = not is_open
	_target_yaw = deg_to_rad(open_angle_deg) if is_open else 0.0
	HollowAudio.play_3d("door_open" if is_open else "door_close", global_position, -2.5, 28.0)
	return {
		"ok": true,
		"is_open": is_open,
		"message": "%s %s." % ["Opened" if is_open else "Closed", display_name],
	}
