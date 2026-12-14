class_name InteractableCampfire
extends Interactable
## Campfire interactable: cooks raw hunted meat or caught swamp fish into hearty meals.

func _ready() -> void:
	super._ready()
	action_verb = "Cook at"
	if display_name == "Object":
		display_name = "Campfire"
	interact_range = 3.2
	_build_campfire()

func _build_campfire() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.65
	shape.height = 0.5
	col.shape = shape
	col.position = Vector3(0.0, 0.25, 0.0)
	body.add_child(col)
	add_child(body)

	var base := CylinderMesh.new()
	base.top_radius = 0.55
	base.bottom_radius = 0.72
	base.height = 0.42
	var mi := setup_greybox_visual(base, Color(0.88, 0.40, 0.10), "[E] Cook Food", 1.35, Vector3(0.0, 0.21, 0.0), true)
	if mi.material_override is StandardMaterial3D:
		var m := mi.material_override as StandardMaterial3D
		m.emission_enabled = true
		m.emission = Color(0.95, 0.42, 0.08)
		m.emission_energy_multiplier = 1.1

	# Phase 2 3D Campfire Hearth replacement inside VisualMesh
	var vm := _ensure_visual_mesh_node()
	var model := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/campfire_hearth.glb", 1.55, -1, 0.0, Vector3.ZERO)
	if model != null:
		HollowVisuals.clear_primitive_meshes(vm)
		var flame := MeshInstance3D.new()
		flame.name = "FlameCore"
		var fm := SphereMesh.new()
		fm.radius = 0.22
		fm.height = 0.44
		flame.mesh = fm
		flame.position = Vector3(0.0, 0.36, 0.0)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.62, 0.14, 0.85)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.48, 0.08)
		fmat.emission_energy_multiplier = 2.6
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flame.material_override = fmat
		vm.add_child(flame)
		var light := OmniLight3D.new()
		light.name = "CampfireGlow"
		light.position = Vector3(0.0, 0.85, 0.0)
		light.light_color = Color(1.0, 0.64, 0.26)
		light.light_energy = 1.6
		light.omni_range = 7.5
		vm.add_child(light)

func get_prompt(_actor: Node) -> String:
	if HollowWorldState.has_item("raw_meat") or HollowWorldState.has_item("fish_perch") or HollowWorldState.has_item("fish_catfish"):
		return "[E] Cook Raw Meat / Fish"
	return "[E] Campfire (Need Raw Meat or Fish)"

func _on_interact(_actor: Node) -> Dictionary:
	return {
		"ok": true,
		"cook": true,
		"message": "",
	}
