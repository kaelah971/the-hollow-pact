extends Node3D
## Top-level game controller: wires world, player, HUD.

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD

func _ready() -> void:
	player.teleport(world.ground_point(world.SPAWN) + Vector3(0, 0.2, 0))

# ---- automated screenshot hooks (tools/shot.gd sets metas) ----
func _shot_setup() -> void:
	var pos := String(get_meta("pos", ""))
	if pos != "":
		var v := pos.split(",")
		player.teleport(world.ground_point(Vector2(float(v[0]), float(v[1]))) + Vector3(0, 0.2, 0))
	if has_meta("yaw"): player.yaw = deg_to_rad(float(get_meta("yaw")))
	if has_meta("pitch"): player.pitch = deg_to_rad(float(get_meta("pitch")))
	if has_meta("walk"): player.auto_input = Vector2(0, -1)
	if has_meta("overview"):
		var c := Camera3D.new(); add_child(c)
		var o := String(get_meta("overview")).split(",")
		c.position = Vector3(float(o[0]), float(o[1]), float(o[2]))
		c.look_at(Vector3(float(o[3]), float(o[4]), float(o[5])))
		c.far = 900.0; c.current = true
	if has_meta("hide"):
		for nm in String(get_meta("hide")).split("+"):
			var nd := find_child(nm, true, false)
			if nd: nd.visible = false
	if has_meta("level"):  # 0 = only near trees, 1 = only far trees
		for m in world.get_node("Trees").get_children():
			if m is MultiMeshInstance3D: m.visible = (m.visibility_range_begin == 0.0) == (get_meta("level") == "0")
	if has_meta("nofog"): $WorldEnvironment.environment.fog_enabled = false
	if has_meta("novis"):
		for m in world.get_node("Trees").get_children():
			if m is GeometryInstance3D: m.visibility_range_end = 0.0
