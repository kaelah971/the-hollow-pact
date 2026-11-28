extends Node
## Entry scene: the title screen. A click or key starts the game (the browser needs that user gesture before audio,
## pointer lock and the intro can run). Continue restores the save; New game starts over with the intro.
## Test builds only: ?area=ruins starts in that area, ?fresh=1 deletes the save first, ?autostart=1 skips the title.

var _target := ""
var _autostart := false
var _ui: CanvasLayer
var _started := false

func _ready() -> void:
	if (OS.is_debug_build() or OS.has_feature("test_hooks")) and OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("window.location.search", true))
		for kv in q.trim_prefix("?").split("&"):
			if kv.begins_with("area="): _target = kv.substr(5)
			if kv == "fresh=1": GameState.clear()
			if kv == "autostart=1": _autostart = true
			if kv == "nosave=1": GameState.saving_disabled = true
	if _target != "" or _autostart:
		_start(GameState.has_save())
		return
	_build_title()

func _build_title() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var bg := ColorRect.new(); bg.color = Color(0.02, 0.02, 0.025)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -400; box.offset_right = 400; box.offset_top = -170; box.offset_bottom = 200
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	_ui.add_child(box)
	box.add_child(_text("THE FORGOTTEN", 64, Color(0.85, 0.82, 0.75)))
	box.add_child(_text("Chapter I — The Relic and the Altar", 22, Color(0.6, 0.6, 0.62)))
	var spacer := Control.new(); spacer.custom_minimum_size = Vector2(0, 30); box.add_child(spacer)
	if GameState.has_save():
		box.add_child(_button("Continue", func(): _start(true)))
		box.add_child(_button("New game", func(): _start(false)))
	else:
		box.add_child(_button("Begin", func(): _start(false)))
	box.add_child(_text("Click to begin.  WASD move, mouse look, Shift sprint, Ctrl/C crouch, Space jump, E use, M map", 15, Color(0.45, 0.45, 0.48)))
	await get_tree().process_frame
	await get_tree().process_frame
	for b in box.get_children():
		if b is Button: print("[boot] button %s at %d,%d" % [b.text, int(b.get_global_rect().get_center().x), int(b.get_global_rect().get_center().y)])

func _text(s: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _button(s: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(260, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	b.flat = false
	b.pressed.connect(cb)
	return b

func _unhandled_input(e: InputEvent) -> void:
	if _started or _ui == null: return
	if e is InputEventKey and e.pressed and (e.physical_keycode == KEY_ENTER or e.physical_keycode == KEY_SPACE):
		_start(GameState.has_save())

## Restores the save (continue) or resets for a new game, then loads the area.
func _start(cont: bool) -> void:
	if _started: return
	_started = true
	if cont and GameState.load_save():
		GameState.arrival = "load"
	else:
		GameState.clear()
		GameState.reset()
		GameState.arrival = "new"
	if _target != "" and GameState.AREAS.has(_target):
		GameState.area = _target
		GameState.intro_done = true
	print("[boot] start area=%s arrival=%s" % [GameState.area, GameState.arrival])
	# show a loading line and let it render before the heavy area build blocks the main thread
	if _ui:
		for c in _ui.get_children(): if c is Container: c.queue_free()
		var l := _text("%s ..." % GameState.AREAS[GameState.area]["title"], 26, Color(0.7, 0.68, 0.62))
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		l.offset_left = -400; l.offset_right = 400; l.offset_top = -20; l.offset_bottom = 20
		_ui.add_child(l)
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().change_scene_to_file.call_deferred(GameState.AREAS[GameState.area]["scene"])
