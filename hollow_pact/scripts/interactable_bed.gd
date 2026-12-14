class_name InteractableBed
extends Interactable
## House bed interactable: restores fatigue & HP, advances in-game time, and sets respawn point (GDD 4.1 & 4.2).

@export var rest_hours: float = 6.0
@export var wake_at_morning_if_night: bool = true

func _ready() -> void:
	super._ready()
	action_verb = "Sleep in"
	if display_name == "Object":
		display_name = "Bed"
	interact_range = 3.0
	_build_bed()

func _build_bed() -> void:
	# Solid frame collider on parent
	var body := StaticBody3D.new()
	body.name = "BedCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.25, 0.55, 2.15)
	col.shape = shape
	col.position = Vector3(0.0, 0.275, 0.0)
	body.add_child(col)
	add_child(body)

	# VisualMesh greybox primitives
	var frame := BoxMesh.new()
	frame.size = Vector3(1.25, 0.45, 2.15)
	setup_greybox_visual(frame, Color(0.46, 0.34, 0.22), "[E] Sleep", 1.25, Vector3(0.0, 0.225, 0.0), true)

	var vm := _ensure_visual_mesh_node()
	var blanket := MeshInstance3D.new()
	var bl_mesh := BoxMesh.new()
	bl_mesh.size = Vector3(1.16, 0.16, 1.55)
	blanket.mesh = bl_mesh
	blanket.position = Vector3(0.0, 0.50, 0.22)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.28, 0.42, 0.56)
	blanket.material_override = bmat
	vm.add_child(blanket)

	var pillow := MeshInstance3D.new()
	var pi_mesh := BoxMesh.new()
	pi_mesh.size = Vector3(0.85, 0.16, 0.42)
	pillow.mesh = pi_mesh
	pillow.position = Vector3(0.0, 0.52, -0.76)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.86, 0.84, 0.78)
	pillow.material_override = pmat
	vm.add_child(pillow)

	# Phase 2 3D Bed / Hunter Tent replacement inside VisualMesh (collision untouched)
	var model_path := "res://assets/hollow_pact/props/village_bed.glb"
	var fit_axis := 2
	var target_len := 2.15
	if interaction_id.contains("bedroll") or interaction_id.contains("camp"):
		model_path = "res://assets/hollow_pact/props/hunter_tent.glb"
		fit_axis = 1
		target_len = 2.05
	var model := HollowVisuals.mount_scene(vm, model_path, target_len, fit_axis, 0.0, Vector3.ZERO)
	if model != null:
		HollowVisuals.clear_primitive_meshes(vm)

func get_prompt(_actor: Node) -> String:
	return "[E] Sleep (%s)" % display_name

func _on_interact(actor: Node) -> Dictionary:
	var advanced := rest_hours
	if wake_at_morning_if_night and HollowWorldState.is_night:
		if HollowWorldState.time_of_day >= 20.0:
			advanced = (24.0 - HollowWorldState.time_of_day) + 7.0
		else:
			advanced = maxf(2.0, 7.0 - HollowWorldState.time_of_day)
	HollowWorldState.advance_time(advanced)
	HollowWorldState.fatigue = 0.0
	HollowWorldState.hp = minf(HollowWorldState.max_hp, HollowWorldState.hp + 35.0)
	HollowWorldState.stamina = HollowWorldState.max_stamina
	HollowWorldState.last_bed_pos = global_position + Vector3(1.3, 0.15, 0.0)
	HollowWorldState.set_flag("slept_in_bed", true)
	HollowAudio.play("sleep_rest", -2.5)
	if actor != null and actor.has_method("on_slept"):
		actor.on_slept(self, advanced)
	return {
		"ok": true,
		"slept": true,
		"hours": advanced,
		"message": "Slept for %.1f hours. Fatigue cleared. Now %s." % [advanced, HollowWorldState.format_clock()],
	}
