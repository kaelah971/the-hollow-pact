class_name InteractablePickup
extends Interactable
## Pickable world prop (supplies, tools, clues, keys, Relic Ornaments) via IInteractable.

@export var item_id: String = "supply"
@export var item_amount: int = 1
@export var grants_flag: String = ""
@export var mesh_kind: String = "box"      # "box" or "sphere" (gold sphere for Relic Ornaments)
@export var primitive_color: Color = Color(0.85, 0.72, 0.28)
@export var primitive_size: Vector3 = Vector3(0.45, 0.45, 0.45)
@export var pickup_note: String = ""
@export var model_path: String = ""

var picked_up: bool = false
var _spin_model: Node3D = null

func _ready() -> void:
	super._ready()
	action_verb = "Pick Up"
	interact_range = 3.0
	_build_visual()

func _build_visual() -> void:
	var mesh: Mesh
	if mesh_kind == "sphere":
		var sm := SphereMesh.new()
		sm.radius = primitive_size.x * 0.5
		sm.height = primitive_size.x
		mesh = sm
	else:
		var bm := BoxMesh.new()
		bm.size = primitive_size
		mesh = bm

	var mi := setup_greybox_visual(
		mesh,
		primitive_color,
		"[E] %s" % display_name,
		primitive_size.y + 0.55,
		Vector3(0.0, primitive_size.y * 0.5, 0.0),
		true
	)
	if mesh_kind == "sphere" and mi.material_override is StandardMaterial3D:
		var mat := mi.material_override as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = primitive_color
		mat.emission_energy_multiplier = 0.85

	# Phase 2 3D Hero Prop swap inside VisualMesh
	var vm := _ensure_visual_mesh_node()
	var resolved_path := model_path
	var target_sz := maxf(primitive_size.x, maxf(primitive_size.y, primitive_size.z))
	if resolved_path.is_empty():
		if mesh_kind == "sphere" or item_id.begins_with("relic_"):
			resolved_path = "res://assets/hollow_pact/props/relic_ornament.glb"
			target_sz = maxf(0.72, target_sz * 1.25)
		elif item_id.contains("knife"):
			resolved_path = "res://assets/hollow_pact/props/hunting_knife.glb"
			target_sz = 0.65
		elif item_id == "supply_crate":
			resolved_path = "res://assets/hollow_pact/props/lockbox_chest.glb"
			target_sz = 0.68
	if not resolved_path.is_empty():
		var model := HollowVisuals.mount_scene(vm, resolved_path, target_sz, -1, 0.0, Vector3.ZERO)
		if model != null:
			HollowVisuals.clear_primitive_meshes(vm)
			if mesh_kind == "sphere" or item_id.begins_with("relic_"):
				HollowVisuals.add_emissive_glow(model, primitive_color, 0.95)
				_spin_model = model

func _process(delta: float) -> void:
	if _spin_model != null and not picked_up:
		_spin_model.rotation.y += delta * 1.15

func can_interact(actor: Node) -> bool:
	return not picked_up and super.can_interact(actor)

func _on_interact(_actor: Node) -> Dictionary:
	picked_up = true
	interaction_enabled = false
	set_focused(false)
	visible = false
	if not interaction_id.is_empty():
		HollowWorldState.collected_ids[interaction_id] = true
	HollowWorldState.add_item(item_id, item_amount)
	HollowAudio.play("relic_place" if item_id.begins_with("relic_") else "pickup_item", -3.0)
	if not grants_flag.is_empty():
		HollowWorldState.set_flag(grants_flag, true)
	var msg := "Picked up %s (x%d)." % [display_name, item_amount]
	if not pickup_note.is_empty():
		msg += " " + pickup_note
	return {
		"ok": true,
		"picked_up": true,
		"item_id": item_id,
		"amount": item_amount,
		"message": msg,
	}
