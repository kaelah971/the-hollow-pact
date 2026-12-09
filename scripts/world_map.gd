extends CanvasLayer
## M: the world map, an old hand-drawn parchment. Click an unlocked place to travel: a marker walks the dotted
## path, the screen fades and the area loads. The game is paused while the map is open.

signal closed

const INK := Color(0.23, 0.14, 0.07)
const INK_FADED := Color(0.23, 0.14, 0.07, 0.35)
const RED := Color(0.55, 0.08, 0.05)
const PLACES := {
	"forest": {"pos": Vector2(0.30, 0.66), "label": "The Forest", "sub": "the altar, the lantern trail"},
	"swamp": {"pos": Vector2(0.13, 0.80), "label": "The Swamp", "sub": "the drowned pond", "local": true},
	"ruins": {"pos": Vector2(0.67, 0.40), "label": "The Ruins", "sub": "broken walls, the ruined tower"},
	"howling": {"pos": Vector2(0.84, 0.18), "label": "The Howling", "sub": "sealed"},
	"keep": {"pos": Vector2(0.46, 0.15), "label": "The Keep", "sub": "the thieves stronghold"},
}
const PARCHMENT := "shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
void fragment() {
	vec2 uv = UV;
	float fibre = fbm(uv * vec2(9.0, 6.0));
	vec3 col = mix(vec3(0.86, 0.77, 0.58), vec3(0.73, 0.61, 0.42), fibre);
	col *= 1.0 - smoothstep(0.55, 0.85, fbm(uv * 3.0 + 7.0)) * 0.22;   // stains
	col *= 0.94 + 0.06 * noise(uv * 220.0);                            // grain
	vec2 c = uv - 0.5;
	float rag = (fbm(uv * 14.0) - 0.5) * 0.06;
	float edge = max(abs(c.x) * 1.0, abs(c.y) * 1.0) + rag;
	col = mix(col, vec3(0.33, 0.2, 0.09), smoothstep(0.38, 0.49, edge) * 0.9);  // burnt rim
	COLOR = vec4(col, 1.0 - smoothstep(0.485, 0.5, edge));
}"

var game: Node
var current := "forest"
var at_swamp := false             # she is standing in the swamp: "you are here" follows her there
var _paper: Control
var _ink: Control
var _hint: Label
var _hover := ""
var _travel_to := ""
var _travel_t := -1.0
var _fade: ColorRect
const TRAVEL_TIME := 2.6

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_paper = ColorRect.new()
	var sm := ShaderMaterial.new(); var sh := Shader.new(); sh.code = PARCHMENT; sm.shader = sh
	_paper.material = sm
	add_child(_paper)
	_ink = Control.new()
	_ink.draw.connect(_draw_map)
	_ink.gui_input.connect(_on_input)
	_ink.mouse_filter = Control.MOUSE_FILTER_STOP
	_paper.add_child(_ink)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(0.85, 0.78, 0.6))
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -500; _hint.offset_right = 500; _hint.offset_top = -44; _hint.offset_bottom = -14
	_hint.text = "Click a place to travel.   M / Esc: close"
	add_child(_hint)
	_fade = ColorRect.new(); _fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	get_viewport().size_changed.connect(_layout)
	_layout()
	print("[map] open; screen positions: %s" % _screen_positions())
	if game: game.event("map " + _screen_positions())
	_publish_places.call_deferred()

## Test builds: where each place sits on screen (CSS pixels), so the harness can really click the parchment.
func _publish_places() -> void:
	if not (game and game.test_hooks_enabled() and OS.has_feature("web")): return
	await get_tree().process_frame
	var scale := 1.0 / get_viewport().get_visible_rect().size.x * float(JavaScriptBridge.eval("document.querySelector('canvas').getBoundingClientRect().width", true))
	var out := {}
	for k in PLACES:
		var v: Vector2 = _paper.position + _p(k)
		out[k] = [v.x * scale, v.y * scale, _unlocked(k)]
	JavaScriptBridge.eval("window.__map = %s" % JSON.stringify(out))

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var h := minf(vs.y * 0.86, vs.x * 0.86 / 1.45)
	var w := h * 1.45
	_paper.position = (vs - Vector2(w, h)) * 0.5 - Vector2(0, 14)
	_paper.size = Vector2(w, h)
	_ink.position = Vector2.ZERO
	_ink.size = _paper.size
	_ink.queue_redraw()

func _p(k: String) -> Vector2:
	return PLACES[k]["pos"] * _ink.size

## Map positions in viewport pixels (for automated tests).
func _screen_positions() -> String:
	var s := ""
	for k in PLACES:
		var v: Vector2 = _paper.position + _p(k)
		s += "%s=%d,%d " % [k, int(v.x), int(v.y)]
	return s.strip_edges()

func _unlocked(k: String) -> bool:
	if PLACES.has(k) and PLACES[k].get("local", false): return true   # the swamp is part of the forest
	if k == "keep": return Relics.returned() >= 2                    # the thieves hole up there once two relics are home
	return GameState.unlocked.has(k)

# ---------- drawing ----------
func _wobble(pts: PackedVector2Array, amp: float, seed_v: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var t := float(i)
		out.append(pts[i] + Vector2(sin(t * 1.7 + seed_v) * amp, cos(t * 2.3 + seed_v * 1.3) * amp))
	return out

func _path_points(a: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * (a.distance_to(b) * 0.18)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	return out

func _draw_map() -> void:
	var c := _ink
	var s := c.size
	var f := ThemeDB.fallback_font
	# frame and title
	var frame := PackedVector2Array([Vector2(0.06, 0.07) * s, Vector2(0.94, 0.07) * s, Vector2(0.94, 0.93) * s, Vector2(0.06, 0.93) * s, Vector2(0.06, 0.07) * s])
	c.draw_polyline(_wobble(frame, 1.5, 3.0), INK, 2.0, true)
	c.draw_string(f, Vector2(0.06, 0.055) * s + Vector2(0, -4), "THE VALLEY OF THE FORGOTTEN", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.04), INK)
	# river
	var river := PackedVector2Array()
	for i in 40:
		var t := float(i) / 39.0
		river.append(Vector2(0.08 + t * 0.84, 0.55 + sin(t * 7.0) * 0.06 - t * 0.25) * s)
	c.draw_polyline(river, Color(INK, 0.45), 3.0, true)
	c.draw_polyline(_wobble(river, 1.0, 9.0), Color(INK, 0.25), 1.5, true)
	# the forest: many small tree glyphs
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var fp := _p("forest")
	for i in 70:
		var q := fp + Vector2(rng.randf_range(-0.17, 0.17) * s.x, rng.randf_range(-0.12, 0.14) * s.y)
		if q.distance_to(fp) < s.y * 0.06: continue
		if absf(q.x - fp.x) < s.x * 0.1 and q.y > fp.y + s.y * 0.02 and q.y < fp.y + s.y * 0.15: continue  # label
		if absf(q.x - fp.x) < s.x * 0.04 and q.y < fp.y: continue  # trail
		_tree_glyph(q, s.y * rng.randf_range(0.022, 0.032))
	# the lantern trail and the altar
	var trail := PackedVector2Array()
	for i in 12:
		var t := float(i) / 11.0
		trail.append(fp + Vector2(sin(t * 6.0) * 0.03 * s.x, (0.12 - t * 0.2) * s.y))
	c.draw_polyline(trail, Color(INK, 0.7), 1.5, true)
	c.draw_rect(Rect2(trail[trail.size() - 1] - Vector2(6, 4), Vector2(12, 8)), INK, false, 2.0)
	c.draw_string(f, trail[trail.size() - 1] + Vector2(10, 4), "altar", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.026), Color(INK, 0.8))
	# the ruins: broken walls and the tower
	var rp := _p("ruins")
	for i in 14:
		var q := rp + Vector2(rng.randf_range(-0.1, 0.1) * s.x, rng.randf_range(-0.08, 0.09) * s.y)
		if q.distance_to(rp) < s.y * 0.05: continue
		var a := rng.randf() * PI
		var d := Vector2(cos(a), sin(a)) * s.y * rng.randf_range(0.012, 0.028)
		c.draw_line(q - d, q + d, INK, 3.0, true)
	var tw := rp + Vector2(0, -s.y * 0.07)
	c.draw_rect(Rect2(tw - Vector2(7, 0), Vector2(14, 22)), INK, false, 2.0)
	for k in 3: c.draw_rect(Rect2(tw + Vector2(-7 + k * 5, -5), Vector2(4, 5)), INK, true)
	# the swamp: marsh hatching, reeds and the dark pond
	var wp := _p("swamp")
	for i in 10:
		var q := wp + Vector2(rng.randf_range(-0.1, 0.1) * s.x, rng.randf_range(-0.05, 0.05) * s.y)
		c.draw_line(q + Vector2(-6, 0), q + Vector2(6, 0), Color(INK, 0.45), 1.2, true)
	for i in 7:
		var q2 := wp + Vector2(rng.randf_range(-0.08, 0.08) * s.x, rng.randf_range(-0.045, 0.045) * s.y)
		c.draw_line(q2, q2 + Vector2(2, -8), Color(INK, 0.4), 1.0, true)
	c.draw_arc(wp, s.y * 0.034, 0, TAU, 28, Color(INK, 0.75), 1.6, true)
	# the keep on the ridge (sealed) and the howling lands (sealed)
	var kp := _p("keep")
	var ridge := PackedVector2Array([kp + Vector2(-0.12, 0.05) * s, kp + Vector2(-0.04, -0.01) * s, kp + Vector2(0.0, 0.02) * s, kp + Vector2(0.05, -0.02) * s, kp + Vector2(0.13, 0.05) * s])
	c.draw_polyline(ridge, INK_FADED, 2.0, true)
	c.draw_rect(Rect2(kp - Vector2(10, 18), Vector2(20, 18)), INK_FADED, false, 2.0)
	var hp := _p("howling")
	for i in 6:
		var q := hp + Vector2(rng.randf_range(-0.06, 0.06) * s.x, rng.randf_range(-0.04, 0.05) * s.y)
		c.draw_line(q, q + Vector2(8, -10), INK_FADED, 2.0, true)  # torn ground
	# dotted path between the unlocked places
	var path := _path_points(_p("forest"), _p("ruins"), 60)
	var dot_every := 3
	for i in range(0, path.size(), dot_every):
		var done := _travel_t >= 0.0 and float(i) / path.size() <= _travel_progress_along()
		c.draw_circle(path[i], 2.6 if done else 2.0, RED if done else INK)
	var kpath := _path_points(_p("forest"), _p("keep"), 40)
	for i in range(0, kpath.size(), 2):
		c.draw_circle(kpath[i], 1.7, Color(INK, 0.5))
	var mpath := _path_points(_p("forest"), _p("swamp"), 30)
	for i in range(0, mpath.size(), 2):
		c.draw_circle(mpath[i], 1.7, Color(INK, 0.55))
	# places
	for k in PLACES:
		var p := _p(k)
		var open := _unlocked(k)
		var col := INK if open else INK_FADED
		var r := s.y * (0.05 if k == _hover and open else 0.042)
		c.draw_arc(p, r, 0, TAU, 40, col, 2.5 if open else 1.5, true)
		var lbl: String = PLACES[k]["label"]
		var fs := int(s.y * 0.042)
		var tw2 := f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, p + Vector2(-tw2 * 0.5, r + fs * 1.05), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var sub: String = PLACES[k]["sub"] if open else "- sealed -"
		var fs2 := int(s.y * 0.026)
		var tw3 := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		c.draw_string(f, p + Vector2(-tw3 * 0.5, r + fs * 1.05 + fs2 * 1.3), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(col, col.a * 0.8))
		if not open:
			c.draw_string(f, p + Vector2(-6, 8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.05), INK_FADED)
	# "you are here"
	var here := _travel_marker_pos()
	c.draw_circle(here, 7.0, RED)
	c.draw_line(here + Vector2(-10, -10), here + Vector2(10, 10), RED, 3.0, true)
	c.draw_line(here + Vector2(-10, 10), here + Vector2(10, -10), RED, 3.0, true)
	if _travel_t < 0.0:
		var yfs := int(s.y * 0.026)
		var yw := f.get_string_size("you are here", HORIZONTAL_ALIGNMENT_LEFT, -1, yfs).x
		c.draw_string(f, here + Vector2(-yw - 16, 4), "you are here", HORIZONTAL_ALIGNMENT_LEFT, -1, yfs, RED)
	# compass rose
	var cp := Vector2(0.88, 0.82) * s
	var cr := s.y * 0.06
	c.draw_line(cp + Vector2(0, cr), cp - Vector2(0, cr), INK, 2.0, true)
	c.draw_line(cp + Vector2(cr, 0), cp - Vector2(cr, 0), INK, 2.0, true)
	c.draw_colored_polygon(PackedVector2Array([cp - Vector2(0, cr), cp + Vector2(5, -6), cp + Vector2(-5, -6)]), INK)
	c.draw_string(f, cp - Vector2(5, cr + 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.03), INK)

func _tree_glyph(p: Vector2, h: float) -> void:
	_ink.draw_line(p, p + Vector2(0, -h * 0.35), INK, 1.5, true)
	_ink.draw_polyline(PackedVector2Array([p + Vector2(-h * 0.3, -h * 0.3), p + Vector2(0, -h), p + Vector2(h * 0.3, -h * 0.3)]), INK, 1.5, true)

func _travel_progress_along() -> float:
	if _travel_t < 0.0: return 0.0
	var t := clampf(_travel_t / TRAVEL_TIME, 0.0, 1.0)
	var k := t * t * (3.0 - 2.0 * t)
	return k if current == "forest" else 1.0 - k

func _travel_marker_pos() -> Vector2:
	if _travel_t < 0.0: return _p("swamp") if at_swamp else _p(current)
	var path := _path_points(_p("forest"), _p("ruins"), 60)
	var u := _travel_progress_along()
	return path[clampi(int(u * (path.size() - 1)), 0, path.size() - 1)]

# ---------- input ----------
func _place_at(pos: Vector2) -> String:
	for k in PLACES:
		if pos.distance_to(_p(k)) < _ink.size.y * 0.07: return k
	return ""

func _on_input(e: InputEvent) -> void:
	if _travel_t >= 0.0: return
	if e is InputEventMouseMotion:
		var h := _place_at(e.position)
		if h != _hover:
			_hover = h
			_ink.queue_redraw()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var k := _place_at(e.position)
		if k == "": return
		try_travel(k)

## Starts the travel animation to an unlocked area (false + hint if not possible). The swamp is a place inside the
## forest: travelling there just walks her down the muddy path (no scene change).
func try_travel(k: String) -> bool:
	if not _unlocked(k):
		_hint.text = "%s is sealed. Not yet." % PLACES[k]["label"]
		return false
	if k == current:
		_hint.text = "You are already here."
		return false
	if game and game.danger_level() > 0.45:
		_hint.text = "Not while something is this close."
		return false
	if PLACES[k].get("local", false):
		if current != "forest" and current != "swamp":
			_hint.text = "%s lies at the western edge of the forest." % PLACES[k]["label"]
			return false
		_local = k
		_travel_to = k
		_travel_t = 0.0
		_hint.text = "Down the muddy path to %s..." % PLACES[k]["label"]
		print("[map] local travel -> %s" % k)
		if game: game.event("travel " + k)
		return true
	_travel_to = k
	_travel_t = 0.0
	_hint.text = "Travelling to %s..." % PLACES[k]["label"]
	print("[map] travel %s -> %s" % [current, k])
	if game: game.event("travel " + k)
	return true

var _local := ""

func _process(delta: float) -> void:
	if _travel_t < 0.0: return
	_travel_t += delta
	_ink.queue_redraw()
	if _travel_t > TRAVEL_TIME:
		_fade.color.a = clampf((_travel_t - TRAVEL_TIME) / 0.8, 0.0, 1.0)
	if _travel_t > TRAVEL_TIME + 0.9:
		_travel_t = -100.0
		get_tree().paused = false
		if _local != "":
			_walk_to_swamp()
			_local = ""
			close()
			return
		GameState.travel_to(_travel_to)

## The swamp is inside the forest: put her on the muddy path, looking down it at the water.
func _walk_to_swamp() -> void:
	var w = game.world
	if not w.has_method("swamp_entry"):
		game.player.teleport(w.entrance()[0])
		return
	var entry: Vector2 = w.swamp_entry()
	var mid: Vector2 = w.swamp_center()
	var p: Vector2 = mid - (mid - entry).normalized() * (w.SWAMP_R * 0.85)   # the water's edge
	game.player.teleport(w.ground_point(p) + Vector3(0, 0.2, 0))
	var f := (mid - p).normalized()
	game.player.yaw = atan2(-f.x, -f.y)
	game.player.model.rotation.y = game.player.yaw + PI
	current = "swamp"
	game.hud.show_banner("THE SWAMP", 3.0)

func _unhandled_input(e: InputEvent) -> void:
	if _travel_t >= 0.0: return
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_M or e.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	get_tree().paused = false
	closed.emit()
	queue_free()
