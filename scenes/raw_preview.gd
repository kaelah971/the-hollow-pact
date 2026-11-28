extends Node3D
func _ready() -> void:
	var paths := ["res://assets/trees/dark_tree_1.glb","res://assets/trees/dark_tree_2.glb","res://assets/trees/dead_tree.glb","res://assets/props/altar.glb","res://assets/props/lantern.glb","res://assets/props/castle.glb"]
	for i in paths.size():
		var n: Node3D = (load(paths[i]) as PackedScene).instantiate(); add_child(n); n.position = Vector3(i * 2.5 - 6, 0, 0)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); add_child(l)
	var c := Camera3D.new(); c.position = Vector3(0, 1, 9); add_child(c)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color(0.4,0.4,0.4); add_child(we)
