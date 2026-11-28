extends Node3D
## Top-level game controller: wires world, player, HUD.

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var day_night: Node = $DayNight

const LANTERN_SPACING := 30.0   # metres of trail between lanterns
const REAL_LIGHTS := 3          # nearest lit lanterns that get a real OmniLight (Compatibility = per-light passes)
const LanternScript := preload("res://scripts/lantern.gd")

var lanterns: Array = []
var respawn_lantern := -1       # index of the last lantern the player reached (-1 = spawn)

func _ready() -> void:
	player.teleport(world.ground_point(world.SPAWN) + Vector3(0, 0.2, 0))
	var fill := OmniLight3D.new()  # faint cool fill so the player stays readable at night
	fill.light_color = Color(0.6, 0.7, 1.0); fill.omni_range = 7.0; fill.light_energy = 0.0
	fill.position = Vector3(0, 2.2, 0.6); fill.shadow_enabled = false
	player.add_child(fill)
	day_night.night_light = fill
	_place_lanterns()
	day_night.phase_changed.connect(_on_phase_changed)
	_on_phase_changed(day_night.phase, day_night.phase_name())

func _place_lanterns() -> void:
	var holder := Node3D.new(); holder.name = "Lanterns"; add_child(holder)
	var tr: PackedVector2Array = world.trail
	var acc := 0.0
	var next := 14.0
	var side := 1.0
	for i in range(1, tr.size() - 1):
		acc += tr[i].distance_to(tr[i - 1])
		if acc < next or tr[i].distance_to(world.ALTAR_POS) < 30.0: continue
		next += LANTERN_SPACING
		var fwd := (tr[i + 1] - tr[i - 1]).normalized()
		var off: Vector2 = Vector2(-fwd.y, fwd.x) * (float(world.TRAIL_W) + 0.9) * side
		side = -side
		var l: Node3D = LanternScript.new()
		l.index = lanterns.size()
		l.name = "Lantern%d" % l.index
		holder.add_child(l)
		var p: Vector2 = tr[i] + off
		l.position = world.ground_point(p)
		l.rotation.y = atan2(-off.x, -off.y) + PI * 0.5  # arm leans over the trail
		lanterns.append(l)
	print("[game] lanterns: ", lanterns.size())

func _on_phase_changed(i: int, _n: String) -> void:
	var on: bool = i >= 3  # lit from twilight until dawn
	for l in lanterns: l.set_lit(on)

func is_in_safe_zone(p: Vector3) -> bool:
	for l in lanterns:
		if l.is_safe(p): return true
	return false

func respawn_point() -> Vector3:
	if respawn_lantern < 0:
		return world.ground_point(world.SPAWN) + Vector3(0, 0.2, 0)
	var l: Node3D = lanterns[respawn_lantern]
	# stand on the trail beside the lantern, inside its light
	var fwd: Vector3 = -l.global_transform.basis.x
	var p := l.global_position + fwd * 1.8
	return world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0)

func _update_lanterns() -> void:
	var pp := player.global_position
	var lit_sorted: Array = []
	for l in lanterns:
		var d := Vector2(pp.x - l.global_position.x, pp.z - l.global_position.z).length()
		if d < LanternScript.SAFE_RADIUS and respawn_lantern != l.index:
			respawn_lantern = l.index  # touching a lantern makes it the respawn point
		if l.lit: lit_sorted.append([d, l])
		else: l.set_real_light(false)
	lit_sorted.sort_custom(func(a, b): return a[0] < b[0])
	for k in lit_sorted.size():
		lit_sorted[k][1].set_real_light(k < REAL_LIGHTS and lit_sorted[k][0] < 60.0)

func _process(_delta: float) -> void:
	hud.set_phase(day_night.phase_name(), day_night.phase_progress())
	_update_lanterns()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		day_night.skip_phase()  # debug/test: jump to the next phase

# ---- automated screenshot hooks (tools/shot.gd sets metas) ----
func _shot_setup() -> void:
	var pos := String(get_meta("pos", ""))
	if pos != "":
		var v := pos.split(",")
		player.teleport(world.ground_point(Vector2(float(v[0]), float(v[1]))) + Vector3(0, 0.2, 0))
	if has_meta("phase"): day_night.set_phase(int(get_meta("phase")))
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
