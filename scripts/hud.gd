extends CanvasLayer
## HUD: fps, phase/time, hints near the altar, danger vignette, fade-to-black title cards.

var boss: Control
var fps_label: Label
var phase_label: Label
var hint_label: Label
var vignette: ColorRect
var fade: ColorRect
var title: Label
var subtitle: Label
var _vig_mat: ShaderMaterial
var _danger := 0.0
var _hit_flash := 0.0
var eye: Control
var objective: Label
var legend: Label
var loading: Control
var _loading_bar: ColorRect
var _loading_fill: ColorRect
var prompt: Label
var banner: Label
var marker: Control
var stats: Control
var hand_box: Control
var coin_box: Control
var crosshair: Control
var _popups: Array = []

## Health and hunger bars (bottom left).
class StatBars extends Control:
	var health := 100.0
	var hunger := 100.0
	var resting := false
	var sitting := false
	var _t := 0.0
	func _bar(y: float, label: String, v: float, col: Color, low: bool) -> void:
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, y + 11), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.82, 0.74, 0.85))
		var r := Rect2(70, y, 200, 12)
		draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v / 100.0, 0, 1), r.size.y)), col if not low or fmod(_t, 0.8) < 0.5 else col.lightened(0.4))
		draw_rect(r.grow(2), Color(0.55, 0.48, 0.36, 0.8), false, 1.0)
	func _draw() -> void:
		_bar(0, "HEALTH", health, Color(0.72, 0.16, 0.14), health < 25)
		_bar(20, "HUNGER", hunger, Color(0.78, 0.55, 0.2), hunger < 20)
		var note := ""
		if resting: note = "resting by the fire: healing fast, time passes quicker"
		elif sitting: note = "resting"
		if note != "":
			draw_string(ThemeDB.fallback_font, Vector2(280, 30), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.8, 0.5, 0.85))
	func _process(d: float) -> void:
		_t += d
		if health < 25 or hunger < 20: queue_redraw()

## What she holds (bottom right): icon + name.
class HandBox extends Control:
	var id := "knife"
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(56, 56)), Color(0.07, 0.065, 0.055, 0.75))
		draw_rect(Rect2(Vector2.ZERO, Vector2(56, 56)), Color(0.62, 0.52, 0.36, 0.9), false, 1.5)
		if id != "": Items.draw_icon(self, id, Vector2(4, 4), 48)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(64, 22), "IN HAND", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.82, 0.74, 0.6))
		draw_string(f, Vector2(64, 44), Items.item_name(id) if id != "" else "Bare hands", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.9, 0.8))

## Coins (bottom right, above the hand box) and the ammo of what she holds.
class CoinBox extends Control:
	var coins := 0
	var ammo := ""
	func _draw() -> void:
		var f := ThemeDB.fallback_font
		Items.draw_coin(self, Vector2(size.x - 16, 14), 10)
		var t := str(coins)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(f, Vector2(size.x - 32 - w, 21), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.9, 0.6))
		if ammo != "":
			var w2 := f.get_string_size(ammo, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string(f, Vector2(size.x - 4 - w2, 46), ammo, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.95, 0.9, 0.8))

## Screen-space quest marker: a diamond with the distance; clamps to the screen edge with an arrow when off-screen.
class QuestMarker extends Control:
	var screen_pos := Vector2.ZERO
	var on_screen := true
	var dist := 0.0
	var angle := 0.0
	func _draw() -> void:
		if not visible: return
		var col := Color(0.95, 0.85, 0.55, 0.9)
		var p := screen_pos
		if on_screen:
			var d := PackedVector2Array([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)])
			draw_colored_polygon(d, Color(col, 0.35))
			d.append(d[0])
			draw_polyline(d, col, 2.0, true)
		else:
			var dir := Vector2(cos(angle), sin(angle))
			var tip := p + dir * 12.0
			draw_colored_polygon(PackedVector2Array([tip, p - dir * 6.0 + dir.orthogonal() * 8.0, p - dir * 6.0 - dir.orthogonal() * 8.0]), col)
		var f := ThemeDB.fallback_font
		var txt := "%d m" % int(dist)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, p + Vector2(-w * 0.5, 26), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

## Aiming crosshair: four short ticks around a dot.
class Crosshair extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.95, 0.93, 0.85, 0.85)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(c + d * 7.0, c + d * 15.0, col, 2.0, true)
		draw_circle(c, 1.6, col)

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
uniform float hit = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.25, 1.0)) * 1.4;          // 0 centre .. ~1 corners
	float edge = smoothstep(0.75 - 0.35 * intensity, 1.05, d);
	float a = edge * clamp(intensity * (0.8 + 0.2 * pulse), 0.0, 1.0);
	vec3 c = mix(vec3(0.22, 0.0, 0.01), vec3(0.75, 0.06, 0.03), clamp(hit, 0.0, 1.0));
	COLOR = vec4(c, a);
}"

func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta * 2.4, 0.0)
		_vig_mat.set_shader_parameter("intensity", maxf(_danger, _hit_flash * 0.85))
		_vig_mat.set_shader_parameter("hit", _hit_flash)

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
	legend = _label(14, Vector2.ZERO)
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	legend.offset_left = 12; legend.offset_top = -30; legend.offset_right = 1120; legend.offset_bottom = -8
	legend.text = "WASD move   Mouse/Scroll look & zoom   Shift run   Ctrl/C crouch   Space jump   G draw/sheath   H stance   LMB slash combo   RMB heavy dash/aim   1-4 weapons   E interact   M map"
	legend.modulate = Color(0.8, 0.8, 0.8, 0.55)
	objective = _label(17, Vector2(12, 34))
	objective.modulate = Color(0.92, 0.88, 0.75)
	prompt = _label(22, Vector2.ZERO)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.offset_left = -300; prompt.offset_right = 300; prompt.offset_top = 70; prompt.offset_bottom = 110
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner = _label(30, Vector2.ZERO)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -700; banner.offset_right = 700; banner.offset_top = 110; banner.offset_bottom = 160
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate = Color(0.75, 0.92, 1.0, 0.0)
	stats = StatBars.new()
	stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stats.offset_left = 14; stats.offset_top = -86; stats.offset_right = 700; stats.offset_bottom = -40
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stats)
	hand_box = HandBox.new()
	hand_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hand_box.offset_left = -230; hand_box.offset_top = -76; hand_box.offset_right = -14; hand_box.offset_bottom = -14
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)
	coin_box = CoinBox.new()
	coin_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	coin_box.offset_left = -230; coin_box.offset_top = -134; coin_box.offset_right = -14; coin_box.offset_bottom = -80
	coin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(coin_box)
	marker = QuestMarker.new()
	marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marker)
	crosshair = Crosshair.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -20; crosshair.offset_right = 20; crosshair.offset_top = -20; crosshair.offset_bottom = 20
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.visible = false
	add_child(crosshair)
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

func set_objective(text: String) -> void:
	objective.text = ("Objective: " + text) if text != "" else ""

func set_prompt(text: String) -> void:
	prompt.text = text

## Big line that fades in, holds, fades out.
func show_banner(text: String, hold: float) -> void:
	banner.text = text
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.6)
	tw.tween_interval(hold)
	tw.tween_property(banner, "modulate:a", 0.0, 1.2)

## Quest marker target in world space (null hides it).
func set_marker(target, cam: Camera3D) -> void:
	marker.visible = target != null and cam != null and fade.color.a < 0.5 and cam.global_position.distance_to(target) > 5.0
	if not marker.visible:
		marker.queue_redraw()
		return
	var vs := marker.get_viewport_rect().size
	var t: Vector3 = target
	var behind := cam.is_position_behind(t)
	var sp := cam.unproject_position(t)
	if behind: sp = vs - sp
	var margin := 40.0
	var inside := not behind and sp.x > margin and sp.x < vs.x - margin and sp.y > margin and sp.y < vs.y - margin
	marker.on_screen = inside
	if not inside:
		var c := vs * 0.5
		var d := sp - c
		var k := minf((vs.x * 0.5 - margin) / maxf(absf(d.x), 0.001), (vs.y * 0.5 - margin) / maxf(absf(d.y), 0.001))
		sp = c + d * k
		marker.angle = d.angle()
	marker.screen_pos = sp
	marker.dist = cam.global_position.distance_to(t)
	marker.queue_redraw()

## Small line under the title card (e.g. restart hint).
func show_footer(text: String) -> void:
	var l := _label(20, Vector2.ZERO)
	_center(l, 120)
	l.text = text
	l.modulate = Color(0.8, 0.8, 0.8, 0.0)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 1.0)

## White flash (relic pickup).
func flash_white() -> void:
	var r := ColorRect.new()
	r.color = Color(0.85, 0.95, 1.0, 0.85)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.9)
	tw.tween_callback(r.queue_free)

## Opaque loading screen with an atmosphere line and a progress bar (shaders compile underneath).
func show_loading(text: String) -> void:
	if loading == null:
		loading = Control.new()
		loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := ColorRect.new(); bg.color = Color(0.02, 0.02, 0.025)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading.add_child(bg)
		var l := Label.new(); l.name = "Text"
		l.add_theme_font_size_override("font_size", 26)
		l.add_theme_color_override("font_color", Color(0.72, 0.7, 0.64))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		l.offset_left = -500; l.offset_right = 500; l.offset_top = -50; l.offset_bottom = -10
		loading.add_child(l)
		_loading_bar = ColorRect.new(); _loading_bar.color = Color(0.15, 0.14, 0.13)
		_loading_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_loading_bar.offset_left = -200; _loading_bar.offset_right = 200; _loading_bar.offset_top = 10; _loading_bar.offset_bottom = 16
		loading.add_child(_loading_bar)
		_loading_fill = ColorRect.new(); _loading_fill.color = Color(0.75, 0.62, 0.4)
		_loading_fill.position = Vector2.ZERO; _loading_fill.size = Vector2(0, 6)
		_loading_bar.add_child(_loading_fill)
		add_child(loading)
	(loading.get_node("Text") as Label).text = text
	loading.visible = true
	set_loading(0.0)

func set_loading(f: float) -> void:
	if _loading_fill: _loading_fill.size = Vector2(400.0 * clampf(f, 0.0, 1.0), 6)

func hide_loading() -> void:
	if loading: loading.visible = false

## Brief red flash when she is struck.
## Struck: the edges of the frame bleed red for a moment. This drives the danger vignette that already
## exists rather than laying a red rectangle over everything - that washed out the whole screen and hid the
## very thing that had just hit her.
func flash_hit() -> void:
	_hit_flash = 1.0

func set_danger(amount: float, pulse: float) -> void:
	_danger = amount
	_vig_mat.set_shader_parameter("pulse", pulse)
	_vig_mat.set_shader_parameter("intensity", maxf(amount, _hit_flash * 0.85))
	_vig_mat.set_shader_parameter("hit", _hit_flash)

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

func set_stats(health: float, hunger: float, resting: bool, sitting: bool) -> void:
	if absf(stats.health - health) > 0.05 or absf(stats.hunger - hunger) > 0.05 or stats.resting != resting or stats.sitting != sitting:
		stats.health = health; stats.hunger = hunger; stats.resting = resting; stats.sitting = sitting
		stats.queue_redraw()

func set_coins(n: int) -> void:
	coin_box.coins = n
	coin_box.queue_redraw()

func set_ammo(text: String) -> void:
	if coin_box.ammo != text:
		coin_box.ammo = text
		coin_box.queue_redraw()

## The boss bar: shown when something wakes up and wants her dead.
func show_boss(n: String, frac: float) -> void:
	if boss == null:
		boss = load("res://scripts/boss_bar.gd").new()
		add_child(boss)
	boss.show_for(n)
	boss.set_frac(frac)

func set_boss_health(frac: float) -> void:
	if boss: boss.set_frac(frac)

func hide_boss() -> void:
	if boss: boss.fade_out()

func set_hand(id: String) -> void:
	hand_box.id = id
	hand_box.queue_redraw()

## The aiming crosshair (bow / rod).
func show_crosshair(on: bool) -> void:
	if crosshair == null: return
	crosshair.visible = on
	crosshair.queue_redraw()

## A short line ("+1 stick") that rises from just above the prompt and fades.
func popup(text: String, col := Color(0.95, 0.92, 0.8)) -> void:
	print("[popup] " + text)
	var l := _label(20, Vector2.ZERO)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var k := _popups.size()
	l.offset_left = -300; l.offset_right = 300; l.offset_top = 20 - 28 * k; l.offset_bottom = 50 - 28 * k
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = text
	l.modulate = col
	_popups.append(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "offset_top", l.offset_top - 40, 1.6)
	tw.tween_property(l, "offset_bottom", l.offset_bottom - 40, 1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(1.0)
	tw.chain().tween_callback(func(): _popups.erase(l); l.queue_free())
