class_name InteractableShop
extends Interactable
## Shop counter / stall interactable that opens the Buy/Sell Commerce UI for a given shop_id.

@export var shop_id: String = "trader"
@export var primitive_color: Color = Color(0.76, 0.56, 0.22)
@export var mesh_size: Vector3 = Vector3(0.75, 0.45, 0.55)

func _ready() -> void:
	super._ready()
	action_verb = "Trade at"
	interact_range = 3.4
	var bm := BoxMesh.new()
	bm.size = mesh_size
	setup_greybox_visual(bm, primitive_color, "[E] Trade: %s" % display_name, mesh_size.y + 0.65, Vector3(0.0, mesh_size.y * 0.5, 0.0), true)

func get_prompt(_actor: Node) -> String:
	return "[E] Trade at %s" % display_name

func _on_interact(_actor: Node) -> Dictionary:
	return {
		"ok": true,
		"open_shop": shop_id,
		"message": "",
	}
