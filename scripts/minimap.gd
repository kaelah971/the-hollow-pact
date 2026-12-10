extends Control
## The pocket map, always up in the corner: a scrap of parchment that turns with her, so forward is always
## up. It shows the land she has walked and the things she is looking for, and nothing else - no icons for
## creatures, no fog of war, just the shape of where she is going.

var game: Node
var player: CharacterBody3D

const SIZE := 136.0
const RANGE := 55.0          # metres from the centre to the rim
const INK := Color(0.22, 0.14, 0.07, 0.92)
const INK_SOFT := Color(0.28, 0.19, 0.10, 0.30)
const PAPER := Color(0.78, 0.68, 0.50, 0.68)
const PLAYER := Color(0.42, 0.10, 0.06, 0.95)
const RELIC := Color(0.35, 0.62, 0.80, 0.95)
const ALTAR := Color(0.55, 0.20, 0.10, 0.9)

var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIZE - 18
	offset_top = 62
	offset_right = -18
	offset_bottom = 62 + SIZE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _world_marker(w: Vector2, yaw: float) -> Vector2:
	# world offsets into map pixels, rotated so the way she faces is up
	var d := w - Vector2(player.global_position.x, player.global_position.z)
	var c := cos(-yaw)
	var s := sin(-yaw)
	var r := Vector2(d.x * c - d.y * s, d.x * s + d.y * c)
	return r


func _plot(w: Vector2, yaw: float) -> Vector2:
	var p := _world_marker(w, yaw) * (SIZE * 0.5 / RANGE)
	# clamp to the rim so far things still point the right way
	if p.length() > SIZE * 0.46:
		p = p.normalized() * SIZE * 0.46
	return size * 0.5 + p


func _draw() -> void:
	var centre := size * 0.5
	var rad := SIZE * 0.5 - 4.0
	if player == null or game == null:
		return

	# the paper: a torn square with a burnt edge
	draw_circle(centre, rad + 2.0, Color(0.16, 0.10, 0.05, 0.38))
	draw_circle(centre, rad, PAPER)
	# contours of the ground she is on, drawn as two rings and a cross
	draw_arc(centre, rad * 0.66, 0, TAU, 40, INK_SOFT, 1.0, true)
	draw_arc(centre, rad * 0.33, 0, TAU, 32, INK_SOFT, 1.0, true)
	draw_line(centre - Vector2(rad * 0.9, 0), centre + Vector2(rad * 0.9, 0), INK_SOFT, 1.0)
	draw_line(centre - Vector2(0, rad * 0.9), centre + Vector2(0, rad * 0.9), INK_SOFT, 1.0)

	var yaw: float = player.yaw

	# where she is going: the altar, or the relic she is carrying it back to
	var altar: Vector2 = Vector2.ZERO
	if game.world and game.world.has_method("altar_position"):
		altar = game.world.altar_position()
	if altar != Vector2.ZERO:
		var a := _plot(altar, yaw)
		draw_circle(a, 3.4, ALTAR)
		draw_arc(a, 6.0, 0, TAU, 16, ALTAR, 1.2, true)

	# relics still in the ground
	if game.relics:
		for r in game.relics:
			if not is_instance_valid(r):
				continue
			var p := _plot(Vector2(r.global_position.x, r.global_position.z), yaw)
			var pulse := 0.55 + 0.45 * sin(_t * 2.4)
			draw_circle(p, 2.6 + pulse, RELIC)

	# north, so she can tell which way the map is turned
	var n := centre + Vector2(0, -rad * 0.82).rotated(-yaw)
	draw_line(centre + Vector2(0, -rad * 0.82).rotated(-yaw) * 0.86, n, INK, 1.4)
	draw_circle(n, 2.0, INK)
	var font := get_theme_default_font()
	draw_string(font, n + Vector2(-5, -7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK)

	# her, at the centre, as an arrow
	var pts := PackedVector2Array([centre + Vector2(0, -7), centre + Vector2(5, 6), centre + Vector2(0, 3), centre + Vector2(-5, 6)])
	draw_colored_polygon(pts, PLAYER)

	# the rim
	draw_arc(centre, rad, 0, TAU, 48, INK, 1.6, true)
