extends Node
## Entry scene: the title screen. While it is up, the area the player will most likely enter (the saved area, or the
## forest for a new game) is loaded and its shaders are compiled behind it, with a progress bar and a line of
## atmosphere. Begin / Continue then switch to the warmed area at once. The click is also the user gesture the
## browser needs before audio and pointer lock.
## Test builds only: ?area=ruins starts in that area, ?fresh=1 deletes the save first, ?autostart=1 skips the title.

const LOADING_TEXT := {"forest": "The forest is waking...", "ruins": "The stones remember..."}

var _target := ""
var _autostart := false
var _ui: CanvasLayer
var _box: VBoxContainer
var _bar_fill: ColorRect
var _bar_text: Label
var _loading_box: Control
var _started := false
var _game: Node            # the preloaded area scene (warming under the title)
var _game_is_new := false  # preloaded for a new game (true) or from the save (false)

func _ready() -> void:
	if (OS.is_debug_build() or OS.has_feature("test_hooks")) and OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("window.location.search", true))
		for kv in q.trim_prefix("?").split("&"):
			if kv.begins_with("area="): _target = kv.substr(5)
			if kv == "fresh=1": GameState.clear()
			if kv == "autostart=1": _autostart = true
			if kv == "nosave=1": GameState.saving_disabled = true
	if _target != "" or _autostart:
		_start_direct(GameState.has_save())
		return
	_build_title()
	await get_tree().process_frame
	await get_tree().process_frame
	_preload(not GameState.has_save())

# ---------- title UI ----------
func _build_title() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	var bg := ColorRect.new(); bg.color = Color(0.02, 0.02, 0.025)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	top.offset_left = -400; top.offset_right = 400; top.offset_top = -170; top.offset_bottom = -60
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 18)
	_ui.add_child(top)
	top.add_child(_text("THE FORGOTTEN", 64, Color(0.85, 0.82, 0.75)))
	top.add_child(_text("Chapter I — The Relic and the Altar", 22, Color(0.6, 0.6, 0.62)))
	# loading line + bar (shown while the area warms)
	_loading_box = Control.new()
	_loading_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_loading_box.offset_left = -300; _loading_box.offset_right = 300; _loading_box.offset_top = 0; _loading_box.offset_bottom = 60
	_ui.add_child(_loading_box)
	_bar_text = _text("", 20, Color(0.65, 0.62, 0.56))
	_bar_text.size = Vector2(600, 30)
	_loading_box.add_child(_bar_text)
	var bar := ColorRect.new(); bar.color = Color(0.15, 0.14, 0.13)
	bar.position = Vector2(100, 40); bar.size = Vector2(400, 6)
	_loading_box.add_child(bar)
	_bar_fill = ColorRect.new(); _bar_fill.color = Color(0.75, 0.62, 0.4)
	_bar_fill.size = Vector2(0, 6)
	bar.add_child(_bar_fill)
	# buttons (shown once ready)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.offset_left = -400; _box.offset_right = 400; _box.offset_top = 0; _box.offset_bottom = 200
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.add_theme_constant_override("separation", 18)
	_box.visible = false
	_ui.add_child(_box)
	if GameState.has_save():
		_box.add_child(_button("Continue", func(): _choose(false)))
		_box.add_child(_button("New game", func(): _choose(true)))
	else:
		_box.add_child(_button("Begin", func(): _choose(true)))
	_box.add_child(_text("WASD move, mouse look, Shift sprint, Ctrl/C crouch, Space jump, E use, M map", 15, Color(0.45, 0.45, 0.48)))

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
	b.pressed.connect(cb)
	return b

func _show_loading(area: String) -> void:
	_box.visible = false
	_loading_box.visible = true
	_bar_text.text = LOADING_TEXT.get(area, "...")
	_bar_fill.size.x = 0.0

## Loads + warms the area under the title (new game: forest, fresh state; continue: the saved area and state).
func _preload(new_game: bool) -> void:
	if new_game:
		GameState.clear()
		GameState.reset()
		GameState.arrival = "new"
	else:
		GameState.load_save()
		GameState.arrival = "load"
	_game_is_new = new_game
	_show_loading(GameState.area)
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	var ps: PackedScene = load(GameState.AREAS[GameState.area]["scene"])
	_game = ps.instantiate()
	_game.preloading = true
	_game.warm_step.connect(func(f: float): _bar_fill.size.x = 400.0 * f)
	get_tree().root.add_child(_game)
	await _game.warmed
	print("[boot] %s ready behind the title in %d ms" % [GameState.area, Time.get_ticks_msec() - t0])
	if OS.has_feature("web") and (OS.is_debug_build() or OS.has_feature("test_hooks")):
		JavaScriptBridge.eval("window.__title_ready = %d" % (Time.get_ticks_msec() - t0))
	_loading_box.visible = false
	_box.visible = true
	if OS.has_feature("web") and (OS.is_debug_build() or OS.has_feature("test_hooks")):
		await get_tree().process_frame
		var b: Button = _box.get_child(0)
		var c := b.get_global_rect().get_center()
		JavaScriptBridge.eval("window.__begin = [%d, %d]" % [int(c.x), int(c.y)])

func _unhandled_input(e: InputEvent) -> void:
	if _started or _ui == null or not _box.visible: return
	if e is InputEventKey and e.pressed and (e.physical_keycode == KEY_ENTER or e.physical_keycode == KEY_SPACE):
		_choose(not GameState.has_save())

## Begin / Continue / New game.
func _choose(new_game: bool) -> void:
	if _started: return
	if new_game != _game_is_new:
		# the warmed area does not match the choice (New game over a save): warm a fresh forest instead
		_box.visible = false
		_game.queue_free()
		_game = null
		await get_tree().process_frame
		await _preload(new_game)
		return
	_started = true
	GameState.t_begin = Time.get_ticks_msec()
	print("[boot] start area=%s arrival=%s" % [GameState.area, GameState.arrival])
	get_tree().current_scene = _game
	_game.activate()
	queue_free()

## Test hooks: no title, load the area directly (it shows its own loading screen while it warms).
func _start_direct(cont: bool) -> void:
	_started = true
	GameState.t_begin = Time.get_ticks_msec()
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
	get_tree().change_scene_to_file.call_deferred(GameState.AREAS[GameState.area]["scene"])
