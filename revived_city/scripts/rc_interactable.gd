class_name RCInteractable
extends Node3D
## Decoupled IInteractable base for Revived City Action-RPG Phase 1 Greybox Prototype.
## Parent node holds interaction logic & range; child `VisualMesh` holds swappable primitives & Label3D.

const GROUP_NAME := "rc_interactables"

signal interacted(inter: RCInteractable, actor: Node3D)

@export var interact_id: String = ""
@export var prompt_text: String = "[E] Interact"
@export var interact_range: float = 4.0
@export var enabled: bool = true

var visual_mesh: Node3D
var label_3d: Label3D
var _highlight_ring: MeshInstance3D

func _ready() -> void:
	add_to_group(GROUP_NAME)
	if visual_mesh == null:
		visual_mesh = get_node_or_null("VisualMesh") as Node3D
		if visual_mesh == null:
			visual_mesh = Node3D.new()
			visual_mesh.name = "VisualMesh"
			add_child(visual_mesh)

func setup_placeholder(shape: String, sz: Vector3, col: Color, label_text: String, label_y: float = 2.4, label_col: Color = Color(1.0, 0.96, 0.78)) -> void:
	if visual_mesh == null:
		visual_mesh = Node3D.new()
		visual_mesh.name = "VisualMesh"
		add_child(visual_mesh)

	var mi := MeshInstance3D.new()
	mi.name = "PrimitiveMesh"
	match shape:
		"capsule":
			var cm := CapsuleMesh.new()
			cm.radius = sz.x * 0.5
			cm.height = sz.y
			mi.mesh = cm
			mi.position = Vector3(0.0, sz.y * 0.5, 0.0)
		"cylinder":
			var cyl := CylinderMesh.new()
			cyl.top_radius = sz.x * 0.5
			cyl.bottom_radius = sz.x * 0.5
			cyl.height = sz.y
			mi.mesh = cyl
			mi.position = Vector3(0.0, sz.y * 0.5, 0.0)
		"sphere":
			var sp := SphereMesh.new()
			sp.radius = sz.x * 0.5
			sp.height = sz.x
			mi.mesh = sp
			mi.position = Vector3(0.0, sz.y * 0.5, 0.0)
		_:
			var bm := BoxMesh.new()
			bm.size = sz
			mi.mesh = bm
			mi.position = Vector3(0.0, sz.y * 0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.65
	mi.material_override = mat
	visual_mesh.add_child(mi)

	# Focus highlight ring at base
	_highlight_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(sz.x, sz.z) * 0.62
	tm.outer_radius = maxf(sz.x, sz.z) * 0.74
	_highlight_ring.mesh = tm
	_highlight_ring.scale = Vector3(1.0, 0.14, 1.0)
	_highlight_ring.position = Vector3(0.0, 0.08, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.90, 0.30, 0.90)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.85, 0.25)
	rmat.emission_energy_multiplier = 1.4
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_ring.material_override = rmat
	_highlight_ring.visible = false
	visual_mesh.add_child(_highlight_ring)

	if not label_text.is_empty():
		label_3d = create_label(visual_mesh, label_text, Vector3(0.0, label_y, 0.0), label_col)

static func create_label(parent: Node3D, text: String, pos: Vector3, col: Color = Color.WHITE, px: float = 0.011) -> Label3D:
	var l := Label3D.new()
	l.name = "FloatingLabel"
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 38
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 9
	l.outline_modulate = Color(0.04, 0.04, 0.06, 0.92)
	parent.add_child(l)
	return l

func set_focused(f: bool) -> void:
	if _highlight_ring != null:
		_highlight_ring.visible = f and enabled

func trigger(actor: Node3D) -> void:
	if not enabled:
		return
	interacted.emit(self, actor)
