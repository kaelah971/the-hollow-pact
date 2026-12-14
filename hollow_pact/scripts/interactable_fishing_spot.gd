class_name InteractableFishingSpot
extends Interactable
## Dock fishing spot interactable: triggers Swamp Fishing minigame via [E].

func _ready() -> void:
	super._ready()
	action_verb = "Fish at"
	if display_name == "Object":
		display_name = "Swamp Dock"
	interact_range = 3.5
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.55, 0.55)
	setup_greybox_visual(bm, Color(0.22, 0.56, 0.68), "[E] Fish Here", 1.35, Vector3(0.0, 0.275, 0.0), true)

	# Phase 2 3D Fishing Rod & Gear inside VisualMesh
	var vm := _ensure_visual_mesh_node()
	var rod := HollowVisuals.mount_scene(vm, "res://assets/hollow_pact/props/fishing_rod.glb", 1.85, -1, 35.0, Vector3.ZERO)
	if rod != null:
		HollowVisuals.clear_primitive_meshes(vm)

func get_prompt(_actor: Node) -> String:
	return "[E] Fish at %s" % display_name

func _on_interact(_actor: Node) -> Dictionary:
	return {
		"ok": true,
		"start_fishing": true,
		"message": "Cast line into the swamp...",
	}
