extends CanvasLayer
## The backpack (Tab / I): a 4x4 grid of slots with item icons and counts, a detail panel (big icon, name, short
## description) and the actions for the selected item: Hold, Eat, Use as firewood, Build campfire, Drop.
## The game is paused while it is open. Test builds publish slot / button rectangles to window.__inv.

signal closed

const SLOT := 78.0
const GAP := 8.0
const COLS := 4
const PANEL := Vector2(780, 440)
const C_BG := Color(0.07, 0.065, 0.055, 0.94)
const C_EDGE := Color(0.62, 0.52, 0.36)
const C_SLOT := Color(0.13, 0.12, 0.1)
const C_SEL := Color(0.95, 0.8, 0.5)
const C_TEXT := Color(0.9, 0.86, 0.76)

var survival: Node
var selected := 0
var _root: Control
var _slots: Array = []
var _icon: Control
var _name: Label
var _desc: Label
var _count: Label
var _buttons: VBoxContainer
var _hint: Label

class Slot extends Control:
	var idx := 0
	var ui
	func _draw() -> void:
		var s = GameState.inventory[idx]
		var sel: bool = ui.selected == idx
		draw_rect(Rect2(Vector2.ZERO, size), ui.C_SLOT)
		draw_rect(Rect2(Vector2.ZERO, size), ui.C_SEL if sel else Color(0.35, 0.3, 0.22), false, 3.0 if sel else 1.5)
		if s == null: return
		Items.draw_icon(self, s["id"], Vector2(6, 4), size.x - 12)
		if s["id"] == GameState.hand:
			draw_circle(Vector2(12, 12), 5, Color(0.6, 0.9, 0.6))
		if s["n"] > 1:
			var f := ThemeDB.fallback_font
			var t := str(s["n"])
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(f, Vector2(size.x - w - 6, size.y - 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0, 0, 0, 0.8))
			draw_string(f, Vector2(size.x - w - 7, size.y - 8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.97, 0.9))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			ui.select(idx)
			accept_event()

class CoinRow extends Control:
	func _draw() -> void:
		Items.draw_coin(self, Vector2(size.x - 14, 15), 11)
		var f := ThemeDB.fallback_font
		var t := "%d coins" % GameState.coins
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(f, Vector2(size.x - 32 - w, 22), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.9, 0.6))

class BigIcon extends Control:
	var id := ""
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.1, 0.085))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.38, 0.27), false, 1.5)
		if id != "": Items.draw_icon(self, id, Vector2(8, 8), size.x - 16)

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_root = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG; sb.border_color = C_EDGE
	sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.6); sb.shadow_size = 12
	_root.add_theme_stylebox_override("panel", sb)
	_root.set_anchors_preset(Control.PRESET_CENTER)
	_root.size = PANEL
	_root.position = -PANEL * 0.5
	_root.anchor_left = 0.5; _root.anchor_top = 0.5; _root.anchor_right = 0.5; _root.anchor_bottom = 0.5
	_root.offset_left = -PANEL.x * 0.5; _root.offset_top = -PANEL.y * 0.5
	_root.offset_right = PANEL.x * 0.5; _root.offset_bottom = PANEL.y * 0.5
	add_child(_root)
	var title := _label("BACKPACK", 24, Vector2(24, 14))
	title.add_theme_color_override("font_color", C_SEL)
	_label("Tab / I  close", 14, Vector2(PANEL.x - 140, 22)).modulate.a = 0.6
	for i in Items.SLOTS:
		var s := Slot.new()
		s.idx = i; s.ui = self
		s.position = Vector2(24 + (i % COLS) * (SLOT + GAP), 58 + (i / COLS) * (SLOT + GAP))
		s.size = Vector2(SLOT, SLOT)
		s.mouse_filter = Control.MOUSE_FILTER_STOP
		_root.add_child(s)
		_slots.append(s)
	var dx := 24 + COLS * (SLOT + GAP) + 16
	var sep := ColorRect.new(); sep.color = Color(0.45, 0.38, 0.27, 0.6)
	sep.position = Vector2(dx - 10, 58); sep.size = Vector2(1.5, 4 * (SLOT + GAP) - GAP)
	_root.add_child(sep)
	_icon = BigIcon.new(); _icon.position = Vector2(dx + 6, 58); _icon.size = Vector2(96, 96)
	_root.add_child(_icon)
	_name = _label("", 22, Vector2(dx + 116, 62))
	_name.add_theme_color_override("font_color", C_SEL)
	_count = _label("", 15, Vector2(dx + 116, 94))
	_count.modulate.a = 0.75
	_desc = _label("", 15, Vector2(dx + 6, 166))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.size = Vector2(PANEL.x - dx - 30, 60)
	_buttons = VBoxContainer.new()
	_buttons.position = Vector2(dx + 6, 236)
	_buttons.size = Vector2(250, 150)
	_buttons.add_theme_constant_override("separation", 6)
	_root.add_child(_buttons)
	_hint = _label("", 14, Vector2(24, PANEL.y - 30))
	_hint.modulate.a = 0.7
	_hint.text = _hint_text()
	var coin := CoinRow.new(); coin.position = Vector2(PANEL.x - 300, 14); coin.size = Vector2(126, 30)
	_root.add_child(coin)
	# select the first non-empty slot
	for i in Items.SLOTS:
		if GameState.inventory[i] != null and GameState.inventory[i]["id"] == GameState.hand: selected = i; break
	select(selected)

func _label(t: String, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", C_TEXT)
	l.position = pos
	_root.add_child(l)
	return l

func select(i: int) -> void:
	selected = i
	for s in _slots: s.queue_redraw()
	var s = GameState.inventory[i]
	_icon.id = s["id"] if s != null else ""
	_icon.queue_redraw()
	for b in _buttons.get_children(): b.queue_free()
	if s == null:
		_name.text = "Empty"; _count.text = ""; _desc.text = "Nothing here."
		_publish.call_deferred()
		return
	var id: String = s["id"]
	var d: Dictionary = Items.DEFS[id]
	_name.text = d["name"]
	_count.text = "x %d%s" % [Inventory.count(id), "   (in hand)" if GameState.hand == id else ""]
	_desc.text = d["desc"]
	if GameState.hand != id:
		_button("Hold in hand", func(): GameState.hand = id; select(selected))
	if d.get("eat", false):
		_button("Eat" if id.begins_with("cooked") else "Eat raw", func(): survival.eat(id); _refresh())
	if Items.is_wood(id):
		if id != "firewood" or survival.nearest_fire(survival.FIRE_REACH + 1.0) != null:
			var near: bool = survival.nearest_fire(survival.FIRE_REACH + 1.0) != null
			_button("Use as firewood" + ("  (feed the fire)" if near else ""), func(): survival.use_as_firewood(id); _refresh())
		var b := _button("Build campfire  (3 wood)", func():
			if survival.build_campfire(): close())
		b.disabled = Inventory.wood_total() < Items.FIRE_COST
	if id == "branch" or id == "leaves":
		var tb := _button("Build tent  (6 branches, 8 leaves)", func():
			if survival.build_tent(): close())
		tb.disabled = not survival.can_build_tent() or not GameState.tent.is_empty()
	if id != "knife":
		_button("Drop", func(): survival.drop_item(id, 1); _refresh())
	_publish.call_deferred()

func _refresh() -> void:
	_hint.text = _hint_text()
	select(selected)

func _hint_text() -> String:
	return "Click a slot.   %d wood carried (3 make a campfire)." % Inventory.wood_total()

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(250, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	var n := StyleBoxFlat.new(); n.bg_color = Color(0.17, 0.15, 0.12); n.border_color = Color(0.45, 0.38, 0.27)
	n.set_border_width_all(1); n.set_corner_radius_all(4); n.content_margin_left = 12
	var h := n.duplicate() as StyleBoxFlat; h.bg_color = Color(0.27, 0.22, 0.15); h.border_color = C_SEL
	var dis := n.duplicate() as StyleBoxFlat; dis.bg_color = Color(0.1, 0.1, 0.09)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.48, 0.42))
	b.pressed.connect(cb)
	_buttons.add_child(b)
	return b

func close() -> void:
	get_tree().paused = false
	closed.emit()
	if OS.has_feature("web") and survival.game.test_hooks_enabled(): JavaScriptBridge.eval("window.__inv = null")
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_TAB, KEY_I, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()

## Test builds: where the slots and buttons are on screen (CSS pixels), for real mouse clicks.
func _publish() -> void:
	if not (OS.has_feature("web") and survival.game.test_hooks_enabled()): return
	await get_tree().process_frame
	var scale := 1.0 / get_viewport().get_visible_rect().size.x * float(JavaScriptBridge.eval("document.querySelector('canvas').getBoundingClientRect().width", true))
	var slots: Array = []
	for s in _slots:
		var r: Rect2 = s.get_global_rect()
		slots.append([(r.position.x + r.size.x * 0.5) * scale, (r.position.y + r.size.y * 0.5) * scale])
	var btns := {}
	for b in _buttons.get_children():
		if b is Button and not b.is_queued_for_deletion():
			var r: Rect2 = b.get_global_rect()
			btns[b.text] = [(r.position.x + r.size.x * 0.5) * scale, (r.position.y + r.size.y * 0.5) * scale]
	JavaScriptBridge.eval("window.__inv = %s" % JSON.stringify({"slots": slots, "buttons": btns, "selected": selected}))
