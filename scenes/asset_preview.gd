extends Node3D
# Lines up every imported asset at world scale for a visual check.
const ITEMS := [
	["res://scenes/props/tree_dark_1.tscn", Vector3(-30, 0, -14), "dark_tree_1"],
	["res://scenes/props/tree_dark_2.tscn", Vector3(-14, 0, -10), "dark_tree_2"],
	["res://scenes/props/tree_dead.tscn", Vector3(-5, 0, -8), "dead_tree"],
	["res://scenes/props/altar.tscn", Vector3(3, 0, 0), "altar"],
	["res://scenes/props/lantern_model.tscn", Vector3(6, 1.2, 0), "lantern"],
	["res://assets/player/female.glb", Vector3(-1, 0, 2), "player"],
	["res://assets/stalker/stalker.glb", Vector3(-3, 0, 1), "stalker"],
	["res://scenes/props/castle.tscn", Vector3(40, 0, -90), "castle"],
]
func _ready() -> void:
	for it in ITEMS:
		var n: Node3D = (load(it[0]) as PackedScene).instantiate()
		add_child(n); n.position = it[1]
		if it[2] == "stalker":
			var m := n.find_child("output_unwrapped", true, false) as MeshInstance3D
			m.material_override = load("res://materials/stalker_skin.tres")
		var l := Label3D.new(); l.text = it[2]; l.pixel_size = 0.01; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = it[1] + Vector3(0, -0.3, 1.5); l.font_size = 48; add_child(l)
