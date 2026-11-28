extends CanvasLayer
## HUD: fps, phase/time, hints near the altar, danger vignette, fade-to-black title cards.

var fps_label: Label
var phase_label: Label
var hint_label: Label
var vignette: ColorRect
var fade: ColorRect
var title: Label
var subtitle: Label
var _vig_mat: ShaderMaterial
var eye: Control

## Small "hidden" eye: a closed, lidded eye with a slash, drawn so the web font is not needed.
class EyeIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.8, 0.85, 0.9, 0.85)
		var pts := PackedVector2Array()
		for i in 25:
			var a := PI * float(i) / 24.0
			pts.append(c + Vector2(cos(a) * -20.0, sin(a) * 9.0))
		for i in 25:
			var a := PI * float(i) / 24.0
			pts.append(c + Vector2(cos(a) * 20.0, -sin(a) * 9.0))
		draw_polyline(pts, col, 2.0, true)
		draw_circle(c, 4.0, col)
		draw_line(c + Vector2(-16, 12), c + Vector2(16, -12), col, 2.5, true)

const VIGNETTE_SHADER := "shader_type canvas_item;
uniform float intensity = 0.0;
uniform float pulse = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.25, 1.0)) * 1.4;          // 0 centre .. ~1 corners
	float edge = smoothstep(0.75 - 0.35 * intensity, 1.05, d);
	float a = edge * clamp(intensity * (0.8 + 0.2 * pulse), 0.0, 1.0);
	COLOR = vec4(0.22, 0.0, 0.01, a);
}"

func _ready() -> void:
	layer = 5
	fps_label = _label(16, Vector2(12, 8))
	fps_label.set_script(load("res://scripts/fps_label.gd"))
	fps_label.set_process(true)
	phase_label = _label(22, Vector2.ZERO)
	phase_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	phase_label.offset_left = -320; phase_label.offset_right = -16; phase_label.offset_top = 10
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label = _label(24, Vector2.ZERO)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.offset_left = -400; hint_label.offset_right = 400; hint_label.offset_top = -120; hint_label.offset_bottom = -80
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.modulate.a = 0.0
	eye = EyeIcon.new()
	eye.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	eye.offset_left = -24; eye.offset_right = 24; eye.offset_top = -64; eye.offset_bottom = -34
	eye.modulate.a = 0.0
	eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(eye)
	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = ShaderMaterial.new(); var sh := Shader.new(); sh.code = VIGNETTE_SHADER; _vig_mat.shader = sh
	vignette.material = _vig_mat
	add_child(vignette); move_child(vignette, 0)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	title = _label(54, Vector2.ZERO); _center(title, -40)
	subtitle = _label(22, Vector2.ZERO); _center(subtitle, 40)
	title.modulate.a = 0.0; subtitle.modulate.a = 0.0

func _label(size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2); l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _center(l: Label, y: float) -> void:
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.offset_left = -600; l.offset_right = 600; l.offset_top = y - 40; l.offset_bottom = y + 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func set_phase(phase_name: String, progress: float) -> void:
	var left := int((1.0 - progress) * 120.0)  # 2-minute phases; ASCII only (web font has no block glyphs)
	phase_label.text = "%s   %d:%02d" % [phase_name.to_upper(), left / 60, left % 60]

func set_hidden(on: bool) -> void:
	eye.modulate.a = move_toward(eye.modulate.a, 0.85 if on else 0.0, 0.08)

func set_hint(text: String, visible_amount: float) -> void:
	hint_label.text = text
	hint_label.modulate.a = move_toward(hint_label.modulate.a, visible_amount, 0.05)

## Brief red flash when she is struck.
func flash_hit() -> void:
	var r := ColorRect.new(); r.color = Color(0.6, 0.0, 0.0, 0.45)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween(); tw.tween_property(r, "color:a", 0.0, 0.45); tw.tween_callback(r.queue_free)

func set_danger(amount: float, pulse: float) -> void:
	_vig_mat.set_shader_parameter("intensity", amount)
	_vig_mat.set_shader_parameter("pulse", pulse)

## Fade to black and show a title card. Returns the tween so callers can await it.
func show_card(t: String, sub: String, fade_time := 1.2) -> Tween:
	title.text = t; subtitle.text = sub
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, fade_time)
	tw.tween_property(title, "modulate:a", 1.0, 0.8)
	tw.parallel().tween_property(subtitle, "modulate:a", 1.0, 0.8)
	return tw

func hide_card(fade_time := 1.0) -> Tween:
	var tw := create_tween()
	tw.tween_property(title, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(subtitle, "modulate:a", 0.0, 0.5)
	tw.tween_property(fade, "color:a", 0.0, fade_time)
	return tw
