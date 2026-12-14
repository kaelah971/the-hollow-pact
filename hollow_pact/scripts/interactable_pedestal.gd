class_name InteractablePedestal
extends InteractableInspect
## Interactive Tower Relic Ornament Pedestal (GDD Sections 3, 6, 9 & Milestone 5).
## Supports inspecting when empty (MQ1), triggering the MQ4 Tower Siege for Pedestal 3,
## and placing Relic Ornaments 1, 2, or 3 with glowing gold VisualMesh spheres.

signal relic_placed(pedestal_index: int)
signal siege_requested()

const GOLD_COLOR := Color(0.918, 0.702, 0.031)  # #EAB308 (GDD Section 9)

@export var pedestal_index: int = 1
@export var required_relic_id: String = "relic_1"

var is_placed: bool = false
var _orb_mesh: MeshInstance3D = null
var _beam_mesh: MeshInstance3D = null

func _ready() -> void:
	super._ready()
	_build_relic_socket_visuals()

func _build_relic_socket_visuals() -> void:
	var vm := _ensure_visual_mesh_node()

	# Phase 2 3D Carved Stone Pedestal
	var ped_model := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/relic_pedestal.glb", mesh_size.y, 1, 0.0, Vector3.ZERO)
	if ped_model != null:
		HollowVisuals.clear_primitive_meshes(vm)

	_orb_mesh = MeshInstance3D.new()
	_orb_mesh.name = "PlacedRelicOrb"
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	_orb_mesh.mesh = sm
	_orb_mesh.position = Vector3(0.0, mesh_size.y + 0.18, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GOLD_COLOR
	mat.emission_enabled = true
	mat.emission = GOLD_COLOR
	mat.emission_energy_multiplier = 2.4
	_orb_mesh.material_override = mat
	_orb_mesh.visible = false
	vm.add_child(_orb_mesh)

	# Mount ornate 3D Golden Relic Ornament inside the orb container
	var relic_3d := HollowVisuals.mount_scene(_orb_mesh, "res://assets/hollow_pact/props/relic_ornament.glb", 0.72, 1, 0.0, Vector3(0.0, -0.18, 0.0))
	if relic_3d != null:
		HollowVisuals.add_emissive_glow(relic_3d, GOLD_COLOR, 0.9)

	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "RitualBeam"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.28
	cm.height = 18.0
	_beam_mesh.mesh = cm
	_beam_mesh.position = Vector3(0.0, mesh_size.y + 9.2, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.88, 0.35, 0.28)
	bmat.emission_enabled = true
	bmat.emission = GOLD_COLOR
	bmat.emission_energy_multiplier = 1.6
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mesh.material_override = bmat
	_beam_mesh.visible = false
	vm.add_child(_beam_mesh)

func get_prompt(_actor: Node) -> String:
	if is_placed:
		return "[E] Inspect Restored Relic Pedestal %d" % pedestal_index
	if HollowWorldState.has_item(required_relic_id):
		if pedestal_index == 3 and not HollowWorldState.has_flag("tower_siege_cleared"):
			return "[E] Begin Tower Siege & Place Final Relic 3"
		return "[E] Place Relic Ornament %d" % pedestal_index
	return "[E] Inspect Relic Pedestal %d" % pedestal_index

func _on_interact(actor: Node) -> Dictionary:
	if is_placed:
		return {
			"ok": true,
			"inspect": true,
			"title": "RELIC PEDESTAL %d (RESTORED)" % pedestal_index,
			"body": "Relic Ornament %d shines with warm golden light, pushing back the valley's blight." % pedestal_index,
		}

	if HollowWorldState.has_item(required_relic_id):
		# Pedestal 1: reaching the Tower with Relic 1 also satisfies SURVIVE_OR_DEFEAT for the swamp ambush
		if pedestal_index == 1 and not HollowWorldState.has_flag("vampire_ambush_survived"):
			HollowWorldState.set_flag("vampire_ambush_survived", true)

		# Pedestal 3: must survive/clear the MQ4 Tower Siege first!
		if pedestal_index == 3 and not HollowWorldState.has_flag("tower_siege_cleared"):
			siege_requested.emit()
			return {
				"ok": true,
				"siege_started": true,
				"message": "The curse lashes out! Survive the Tower Finale Siege to place the Final Relic!",
			}

		return place_relic()

	return super._on_interact(actor)

func place_relic() -> Dictionary:
	if is_placed:
		return {"ok": false, "message": "Relic already placed."}
	HollowWorldState.remove_item(required_relic_id, 1)
	is_placed = true
	HollowWorldState.relics_placed = mini(3, HollowWorldState.relics_placed + 1)
	HollowWorldState.set_flag("relic_%d_placed" % pedestal_index, true)

	if _orb_mesh != null:
		_orb_mesh.visible = true
	if _beam_mesh != null:
		_beam_mesh.visible = true
	if _label_3d != null:
		_label_3d.text = "RELIC %d RESTORED" % pedestal_index
		_label_3d.modulate = GOLD_COLOR

	relic_placed.emit(pedestal_index)
	return {
		"ok": true,
		"relic_placed": pedestal_index,
		"message": "Placed Relic Ornament %d at The Tower! (%d/3 Relics Restored)" % [pedestal_index, HollowWorldState.relics_placed],
	}
