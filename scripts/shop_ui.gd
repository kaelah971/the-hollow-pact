extends CanvasLayer
## The trader (E at his camp): his greeting, what he knows about the curse, and his shop. He sells a bow,
## arrows, a hunting rifle and bullets, a fishing rod and bait; he buys meat, hides and fish. Two columns of
## rows, each with the item icon, its name and the price, and a button. The game is paused while it is open.
## Test builds publish the button rectangles to window.__shop so the browser harness can click them.

signal closed

const PANEL := Vector2(900, 560)
const C_BG := Color(0.07, 0.065, 0.055, 0.95)
const C_EDGE := Color(0.62, 0.52, 0.36)
const C_TEXT := Color(0.9, 0.86, 0.76)
const C_GOLD := Color(1.0, 0.88, 0.55)
const C_DIM := Color(0.62, 0.58, 0.5)
const COL := 400.0

const GREETING := "You came out of the trees with blood on your hands and nothing in your pack. Sit. I sell what keeps a hunter breathing."
const LORE := [
	"The valley went grey the year they took the relics. Three of them, and the altar has starved without them.",
	"One the tower swallowed. One the water keeps, down in the swamp. The third the wolves guard, and they do not sleep.",
	"On the full moon, halfway to midnight, the ones who stayed out too long get down on four legs. Bar your door, or be one of them.",
	"Carry a relic back to the altar and watch it: the green comes back into whatever it touches.",
	"Thieves hear about a thing like that. They will come for what you carry, and they will not ask.",
]

var survival: Node
var trader: Node
var _root: Panel
var _coins: Control
var _lore: Label
var _lore_i := 0
var _buy: VBoxContainer
var _sell: VBoxContainer
var _hint: Label

class CoinLine extends Control:
	func _draw() -> void:
		Items.draw_coin(self, Vector2(size.x - 14, 16), 11)
		var f := ThemeDB.fallback_font
		var t := "%d coins" % GameState.coins
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(f, Vector2(size.x - 32 - w, 23), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.9, 0.6))

class IconBox extends Control:
	var id := ""
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.1, 0.085))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 0.34, 0.24), false, 1.0)
		if id != "": Items.draw_icon(self, id, Vector2(3, 3), size.x - 6)

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_root = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG; sb.border_color = C_EDGE
	sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.6); sb.shadow_size = 12
	_root.add_theme_stylebox_override("panel", sb)
	_root.anchor_left = 0.5; _root.anchor_top = 0.5; _root.anchor_right = 0.5; _root.anchor_bottom = 0.5
	_root.offset_left = -PANEL.x * 0.5; _root.offset_top = -PANEL.y * 0.5
	_root.offset_right = PANEL.x * 0.5; _root.offset_bottom = PANEL.y * 0.5
	add_child(_root)
	var title := _label("THE TRADER", 26, Vector2(26, 16))
	title.add_theme_color_override("font_color", C_GOLD)
	_label("E / Esc  leave", 14, Vector2(PANEL.x - 130, 24)).modulate.a = 0.6
	var greet := _label(GREETING, 15, Vector2(26, 56))
	greet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	greet.size = Vector2(PANEL.x - 60, 40)
	greet.modulate = Color(0.85, 0.8, 0.68)
	_lore = _label("", 15, Vector2(26, 104))
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.size = Vector2(PANEL.x - 200, 40)
	_lore.add_theme_color_override("font_color", Color(0.78, 0.82, 0.72))
	_lore_i = 0
	_lore.text = "\"" + LORE[0] + "\""
	var ask := _button("Ask about the curse  >", Color(0.17, 0.15, 0.12), 210)
	ask.position = Vector2(PANEL.x - 248, 100)
	_root.add_child(ask)
	ask.pressed.connect(func(): _lore_i = (_lore_i + 1) % LORE.size(); _lore.text = "\"" + LORE[_lore_i] + "\"")
	var sep := ColorRect.new(); sep.color = Color(0.45, 0.38, 0.27, 0.5)
	sep.position = Vector2(24, 156); sep.size = Vector2(PANEL.x - 48, 1.5)
	_root.add_child(sep)
	_label("HE SELLS", 15, Vector2(26, 168)).add_theme_color_override("font_color", C_DIM)
	_label("HE BUYS", 15, Vector2(26 + COL + 40, 168)).add_theme_color_override("font_color", C_DIM)
	_buy = VBoxContainer.new()
	_buy.position = Vector2(24, 192); _buy.size = Vector2(COL, 320)
	_buy.add_theme_constant_override("separation", 5)
	_root.add_child(_buy)
	_sell = VBoxContainer.new()
	_sell.position = Vector2(24 + COL + 40, 192); _sell.size = Vector2(COL, 320)
	_sell.add_theme_constant_override("separation", 5)
	_root.add_child(_sell)
	_coins = CoinLine.new()
	_coins.position = Vector2(PANEL.x - 260, 12); _coins.size = Vector2(150, 32)
	_coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_coins)
	_hint = _label("", 14, Vector2(26, PANEL.y - 30))
	_hint.modulate.a = 0.72
	_refresh()

func _label(t: String, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", C_TEXT)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l

## One row: icon, name and price on a button.
func _row(parent: VBoxContainer, id: String, text: String, cb: Callable, enabled: bool) -> Button:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	parent.add_child(line)
	var ic := IconBox.new()
	ic.id = id
	ic.custom_minimum_size = Vector2(38, 38)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(ic)
	var b := _button(text, Color(0.17, 0.15, 0.12), COL - 46)
	b.custom_minimum_size = Vector2(COL - 46, 38)
	b.disabled = not enabled
	b.pressed.connect(cb)
	line.add_child(b)
	return b

func _button(text: String, bg: Color, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	var n := StyleBoxFlat.new(); n.bg_color = bg; n.border_color = Color(0.45, 0.38, 0.27)
	n.set_border_width_all(1); n.set_corner_radius_all(4); n.content_margin_left = 12
	var h := n.duplicate() as StyleBoxFlat; h.bg_color = Color(0.27, 0.22, 0.15); h.border_color = C_GOLD
	var dis := n.duplicate() as StyleBoxFlat; dis.bg_color = Color(0.1, 0.1, 0.09)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.48, 0.42))
	return b

func _clear(c: VBoxContainer) -> void:
	for ch in c.get_children(): ch.queue_free()

func _refresh() -> void:
	_clear(_buy)
	_clear(_sell)
	for id in Items.SELLS:
		var price: int = Items.SELLS[id]
		var pack: int = Items.SELL_PACK.get(id, 1)
		var cost := price * pack
		var have := Inventory.count(id)
		var label := Items.item_name(id)
		if pack > 1: label += "  x%d" % pack
		_row(_buy, id, "%s   -  %d" % [label, cost], func(): _buy_item(id, pack, cost), GameState.coins >= cost)
	for id in Items.BUYS:
		var price: int = Items.BUYS[id]
		var have := Inventory.count(id)
		var label := Items.item_name(id)
		if have > 0: label += "  (%d in the pack)" % have
		_row(_sell, id, "%s   +  %d" % [label, price], func(): _sell_item(id, price), have > 0)
	_hint.text = "He pays for meat, hides and fish.   %d wood in the pack." % Inventory.wood_total()
	_coins.queue_redraw()
	_publish.call_deferred()

func _buy_item(id: String, n: int, cost: int) -> void:
	if GameState.coins < cost:
		_hint.text = "Not enough coin for that."
		return
	var got := Inventory.add(id, n)
	if got <= 0:
		_hint.text = "Her pack is full."
		return
	var paid := int(round(float(cost) * float(got) / float(n)))   # a partial bundle is charged pro rata
	GameState.coins -= paid
	survival.hud.set_coins(GameState.coins)
	survival.hud.popup("+%d %s  (-%d coins)" % [got, Items.item_name(id).to_lower(), paid], Color(1.0, 0.9, 0.6))
	survival.game.event("bought " + id)
	survival.game.save_progress()
	survival._update_knife()
	_refresh()

func _sell_item(id: String, price: int) -> void:
	if Inventory.remove(id, 1) == 0: return
	GameState.coins += price
	survival.hud.set_coins(GameState.coins)
	survival.hud.popup("+%d coins" % price, C_GOLD)
	survival.game.event("sold " + id)
	survival.game.save_progress()
	_refresh()

func close() -> void:
	get_tree().paused = false
	closed.emit()
	if OS.has_feature("web") and survival.game.test_hooks_enabled(): JavaScriptBridge.eval("window.__shop = null")
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if _open_t < 0.3: return       # the E that opened the shop must not close it again
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_E, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()

var _open_t := 0.0

func _process(delta: float) -> void:
	_open_t += delta

## Test builds: where the buttons are on screen (CSS pixels), for real mouse clicks.
func _publish() -> void:
	if not (OS.has_feature("web") and survival.game.test_hooks_enabled()): return
	await get_tree().process_frame
	var scale := 1.0 / get_viewport().get_visible_rect().size.x * float(JavaScriptBridge.eval("document.querySelector('canvas').getBoundingClientRect().width", true))
	var btns := {}
	for v in [_buy, _sell]:
		for b in v.find_children("*", "Button", true, false):
			if b is Button and not b.is_queued_for_deletion():
				var r: Rect2 = b.get_global_rect()
				btns[b.text] = [(r.position.x + r.size.x * 0.5) * scale, (r.position.y + r.size.y * 0.5) * scale]
	JavaScriptBridge.eval("window.__shop = %s" % JSON.stringify({"buttons": btns, "coins": GameState.coins, "inv": Inventory.summary()}))
