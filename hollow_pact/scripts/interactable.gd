class_name Interactable
extends Node3D
## Universal World Interaction contract (GDD Section 4.2 - IInteractable).
## Every interactable keeps gameplay logic on this parent node and isolates
## primitive visuals + floating labels inside a child node named `VisualMesh`.

signal interacted(actor: Node, result: Dictionary)

const GROUP_NAME := "hp_interactable"
const HIGHLIGHT_COLOR := Color(0.98, 0.80, 0.08, 1.0)  # Bright yellow outline/cue (GDD Section 9)

@export var interaction_id: String = ""
@export var display_name: String = "Object"
@export var action_verb: String = "Interact"
@export var interact_range: float = 3.2
@export var interaction_enabled: bool = true
@export var required_flag: String = ""
@export var required_item: String = ""
@export var locked_hint: String = "Locked"

var _focused: bool = false
var _highlight_mesh: MeshInstance3D = null
var _label_3d: Label3D = null

func _ready() -> void:
	add_to_group(GROUP_NAME)
	_ensure_visual_mesh_node()

func _ensure_visual_mesh_node() -> Node3D:
	var vm := get_node_or_null("VisualMesh") as Node3D
	if vm == null:
		vm = Node3D.new()
		vm.name = "VisualMesh"
		add_child(vm)
	return vm

## Helper for greybox builders to attach a primitive mesh + optional highlight outline + 3D label inside VisualMesh.
func setup_greybox_visual(
	mesh: Mesh,
	color: Color,
	label_text: String = "",
	label_height: float = 1.4,
	mesh_offset: Vector3 = Vector3.ZERO,
	add_outline: bool = true
) -> MeshInstance3D:
	var vm := _ensure_visual_mesh_node()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.position = mesh_offset
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	vm.add_child(mi)

	if add_outline:
		var hi := MeshInstance3D.new()
		hi.name = "HighlightOutline"
		hi.mesh = mesh
		hi.position = mesh_offset
		hi.scale = Vector3.ONE * 1.08
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(HIGHLIGHT_COLOR.r, HIGHLIGHT_COLOR.g, HIGHLIGHT_COLOR.b, 0.35)
		hmat.emission_enabled = true
		hmat.emission = HIGHLIGHT_COLOR
		hmat.emission_energy_multiplier = 1.2
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.cull_mode = BaseMaterial3D.CULL_FRONT
		hi.material_override = hmat
		hi.visible = false
		vm.add_child(hi)
		_highlight_mesh = hi

	if not label_text.is_empty():
		_label_3d = create_floating_label(vm, label_text, Vector3(0.0, label_height, 0.0), Color(1.0, 0.96, 0.72))
	return mi

static func create_floating_label(parent: Node3D, text: String, offset: Vector3, color: Color = Color.WHITE, pixel_size: float = 0.0065, max_dist: float = 16.0) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = "WorldLabel"
	lbl.text = text
	lbl.position = offset
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.font_size = 34
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.04, 0.06, 0.95)
	lbl.modulate = color
	lbl.pixel_size = pixel_size
	if max_dist > 0.0:
		lbl.visibility_range_end = max_dist
		lbl.visibility_range_end_margin = 4.0
		lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(lbl)
	return lbl

func set_focused(focused: bool) -> void:
	if _focused == focused:
		return
	_focused = focused
	if _highlight_mesh != null:
		_highlight_mesh.visible = focused
	if _label_3d != null:
		_label_3d.modulate = HIGHLIGHT_COLOR if focused else Color(1.0, 0.96, 0.72)

func is_locked() -> bool:
	if not required_flag.is_empty() and not HollowWorldState.has_flag(required_flag):
		return true
	if not required_item.is_empty() and not HollowWorldState.has_item(required_item):
		return true
	return false

func get_interaction_point() -> Vector3:
	return global_position

func can_interact(_actor: Node) -> bool:
	return interaction_enabled and is_visible_in_tree()

func get_prompt(_actor: Node) -> String:
	if is_locked():
		return "[E] %s (%s)" % [display_name, locked_hint]
	return "[E] %s %s" % [action_verb, display_name] if not display_name.is_empty() else "[E] %s" % action_verb

func interact(actor: Node) -> Dictionary:
	if not can_interact(actor):
		return {"ok": false, "message": ""}
	if is_locked():
		HollowAudio.play_3d("door_locked", global_position, -2.5, 25.0)
		var res_locked := {"ok": false, "locked": true, "message": "%s is locked (%s)." % [display_name, locked_hint]}
		interacted.emit(actor, res_locked)
		return res_locked
	var res := _on_interact(actor)
	interacted.emit(actor, res)
	return res

## Override in subclasses.
func _on_interact(_actor: Node) -> Dictionary:
	if has_meta("toggle_day_night"):
		return {"ok": true, "toggle_day_night": true}
	if has_meta("expedition_action"):
		return {"ok": true, "expedition_action": String(get_meta("expedition_action")), "source_node": self}
	return {"ok": true, "message": "Interacted with %s." % display_name}
