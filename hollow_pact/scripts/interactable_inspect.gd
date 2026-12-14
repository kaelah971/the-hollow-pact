class_name InteractableInspect
extends Interactable
## Inspectable world object: readable notes/ledgers, directional signposts, tavern seats, or Tower pedestals.

@export var inspect_title: String = "Note"
@export_multiline var inspect_body: String = ""
@export var grants_flag: String = ""
@export var mesh_size: Vector3 = Vector3(0.6, 0.4, 0.5)
@export var primitive_color: Color = Color(0.76, 0.68, 0.50)
@export var has_collider: bool = false
@export var model_path: String = ""

func _ready() -> void:
	super._ready()
	if action_verb == "Interact":
		action_verb = "Inspect"
	interact_range = 3.2
	_build_visual()

func _build_visual() -> void:
	if has_collider:
		var body := StaticBody3D.new()
		body.name = "InspectCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = mesh_size
		col.shape = shape
		col.position = Vector3(0.0, mesh_size.y * 0.5, 0.0)
		body.add_child(col)
		add_child(body)

	var bm := BoxMesh.new()
	bm.size = mesh_size
	setup_greybox_visual(
		bm,
		primitive_color,
		"[E] %s" % display_name,
		mesh_size.y + 0.55,
		Vector3(0.0, mesh_size.y * 0.5, 0.0),
		true
	)

	# Phase 2 3D Inspectable Prop swap inside VisualMesh (pedestals handle their own model)
	if self is InteractablePedestal:
		return
	var vm := _ensure_visual_mesh_node()
	var id_low := interaction_id.to_lower()
	var mounted: Node3D = null
	if not model_path.is_empty():
		mounted = HollowVisuals.mount_scene(vm, model_path, maxf(mesh_size.x, maxf(mesh_size.y, mesh_size.z)), -1, 0.0, Vector3.ZERO)
	elif id_low.contains("table"):
		mounted = HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/table_mesh.res", "res://assets/ruins/table_albedo.jpg", mesh_size.x, 0, 0.0, Vector3.ZERO)
	elif id_low.contains("box") or id_low.contains("lockbox") or id_low.contains("chest"):
		mounted = HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/lockbox_chest.glb", maxf(mesh_size.x, 0.75), 0, 0.0, Vector3.ZERO)
	elif id_low.contains("sign") or id_low.contains("board") or id_low.contains("marker"):
		mounted = HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/crossroads_signpost.glb", maxf(mesh_size.y, 2.0), 1, 0.0, Vector3.ZERO)
	elif id_low.contains("ledger") or id_low.contains("note") or id_low.contains("journal") or id_low.contains("map"):
		var book_y := 0.0 if not has_collider else maxf(0.0, mesh_size.y - 0.16)
		if has_collider:
			# Mount wooden table base underneath notes/journals sitting on the floor
			HollowVisuals.mount_mesh_res(vm, "res://assets/ruins/table_mesh.res", "res://assets/ruins/table_albedo.jpg", maxf(mesh_size.y, 0.72), 1, 0.0, Vector3.ZERO)
		mounted = HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/ledger_book.glb", 0.52, -1, 15.0, Vector3(0.0, book_y, 0.0))
	if mounted != null:
		HollowVisuals.clear_primitive_meshes(vm)

func _on_interact(_actor: Node) -> Dictionary:
	if not grants_flag.is_empty():
		HollowWorldState.set_flag(grants_flag, true)
	return {
		"ok": true,
		"inspect": true,
		"title": inspect_title,
		"body": inspect_body,
		"message": "%s: %s" % [inspect_title, inspect_body.split("\n")[0]],
	}
