extends Control
## The boss bar: a name and a long red bar across the top of the screen, the way a game announces that
## something has noticed you and is not going to stop.

const BAR_W := 560.0
const BAR_H := 13.0

var title := ""
var frac := 1.0
var _t := 0.0
var _fade := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_left = 0
	offset_right = 0
	offset_top = 56
	offset_bottom = 128
	visible = false


func show_for(n: String) -> void:
	title = n
	frac = 1.0
	_fade = 1.0
	visible = true
	queue_redraw()


func set_frac(f: float) -> void:
	frac = clampf(f, 0.0, 1.0)
	queue_redraw()


func fade_out() -> void:
	visible = false


func _process(delta: float) -> void:
	_t += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	if title == "":
		return
	var w := BAR_W
	var x := (size.x - w) * 0.5
	var y := 34.0
	var font := get_theme_default_font()

	# the name, letter-spaced a little, in the colour of old parchment
	draw_string(font, Vector2(x + 2, y - 8), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.93, 0.88, 0.76, 0.95))

	# a dark trough, then the blood
	draw_rect(Rect2(x - 1, y - 1, w + 2, BAR_H + 2), Color(0.05, 0.04, 0.04, 0.85))
	draw_rect(Rect2(x, y, w, BAR_H), Color(0.14, 0.10, 0.09, 0.9))
	var fill := Rect2(x, y, w * frac, BAR_H)
	draw_rect(fill, Color(0.52, 0.10, 0.08, 0.95))
	draw_rect(Rect2(x, y, w * frac, BAR_H * 0.42), Color(0.72, 0.20, 0.14, 0.85))
	# a pale leading edge so the top of the bar reads at a glance
	if frac > 0.02 and frac < 0.999:
		draw_rect(Rect2(x + w * frac - 1.5, y, 1.5, BAR_H), Color(0.95, 0.85, 0.7, 0.8))
	# quarter ticks
	for i in range(1, 4):
		var tx := x + w * (i / 4.0)
		draw_line(Vector2(tx, y), Vector2(tx, y + BAR_H), Color(0.05, 0.04, 0.04, 0.5), 1.0)
	# a thin gold rim
	draw_rect(Rect2(x - 2, y - 2, w + 4, BAR_H + 4), Color(0.55, 0.45, 0.28, 0.55), false, 1.0)
