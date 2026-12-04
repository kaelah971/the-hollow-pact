extends Node3D
## Fishing at the swamp pond. With the rod in hand (key 4) and bait in the pack, left click casts towards the
## crosshair: the float arcs out and lands on open water, the line runs from the rod tip. After a few seconds the
## float dips; click in that moment to hook the fish. Then the fight: hold the left mouse button to reel, release to
## let it run, and keep the marker inside the green band until the fish is landed. Perch, carp and catfish are
## cookable on a fire and sellable to the trader.

enum { IDLE, CAST, WAIT, BITE, FIGHT, LANDED }

const CAST_RANGE := 26.0
const CAST_TIME := 0.9
const HOOK_WINDOW := 1.4
const MIN_WAIT := 2.5
const MAX_WAIT := 6.5
const REEL_UP := 0.95          # tension gained per second holding the button
const REEL_DOWN := 0.85        # ... and lost per second letting go
const BAND_LO := 0.34
const BAND_HI := 0.66
const FIGHT_TIME := 2.4        # seconds inside the band to land the fish
const SLIP_TIME := 2.6         # seconds outside it before the fish throws the hook
const FISH := [["perch", 0.62], ["carp", 0.27], ["catfish", 0.11]]

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node
var hud: CanvasLayer
var weapons: Node3D

var state := IDLE
var _t := 0.0
var _wait := 0.0
var _hook := 0.0
var _tension := 0.5
var _fight := 0.0
var _slip := 0.0
var _water := Vector3.ZERO
var _float: Node3D
var _line: MeshInstance3D
var _ui: Control
var _splash: CPUParticles3D
var _snd: AudioStreamPlayer3D
var _plop: AudioStreamWAV

func _ready() -> void:
	_build_float()
	_build_line()
	_ui = TensionBar.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ui.offset_left = -90; _ui.offset_right = 90; _ui.offset_top = 40; _ui.offset_bottom = 210
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.visible = false
	(_ui as TensionBar).fish = self
	hud.add_child(_ui)
	_snd = AudioStreamPlayer3D.new()
	_plop = _plop_wav()
	_snd.stream = _plop
	_snd.max_distance = 30.0
	_snd.unit_size = 4.0
	add_child(_snd)
	print("[fishing] ready")

class TensionBar extends Control:
	var fish
	func _draw() -> void:
		if not visible: return
		var w := 26.0
		var h := 150.0
		var x := size.x * 0.5 - w * 0.5
		var y := 0.0
		draw_rect(Rect2(x - 3, y - 3, w + 6, h + 6), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x, y, w, h), Color(0.12, 0.12, 0.1, 0.9))
		# the green band she must keep the marker in
		var lo: float = 1.0 - fish.BAND_HI
		var hi: float = 1.0 - fish.BAND_LO
		draw_rect(Rect2(x, y + h * lo, w, h * (hi - lo)), Color(0.25, 0.62, 0.3, 0.85))
		# the marker
		var my: float = y + h * (1.0 - fish._tension)
		draw_rect(Rect2(x - 4, my - 3, w + 8, 6), Color(0.95, 0.92, 0.8))
		# progress
		draw_rect(Rect2(x - 3, y + h + 6, w + 6, 5), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(x - 3, y + h + 6, (w + 6) * clampf(fish._fight / fish.FIGHT_TIME, 0.0, 1.0), 5), Color(0.95, 0.8, 0.4))
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(x - 40, y + h + 30), "hold to reel", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.88, 0.8, 0.8))

## The float: a small red-and-cream bobber.
func _build_float() -> void:
	_float = Node3D.new()
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.07; sm.height = 0.14; sm.radial_segments = 8; sm.rings = 4
	b.mesh = sm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.2, 0.15); m.roughness = 0.6
	b.material_override = m
	_float.add_child(b)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new(); tm.top_radius = 0.012; tm.bottom_radius = 0.012; tm.height = 0.16; tm.radial_segments = 5
	top.mesh = tm; top.position.y = 0.12
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.95, 0.93, 0.85)
	top.material_override = wm
	_float.add_child(top)
	_float.visible = false
	add_child(_float)

func _build_line() -> void:
	_line = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006; cm.bottom_radius = 0.006; cm.height = 1.0; cm.radial_segments = 3; cm.rings = 1
	_line.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.92, 0.88, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.material_override = m
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	add_child(_line)

func _splash_particles() -> CPUParticles3D:
	if _splash: return _splash
	var p := CPUParticles3D.new()
	p.amount = 16; p.lifetime = 0.6; p.one_shot = true; p.emitting = false
	var qm := QuadMesh.new(); qm.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.75, 0.85, 0.8, 0.55)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 40.0
	p.initial_velocity_min = 0.6; p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, -7.0, 0)
	add_child(p)
	_splash = p
	return p

## Left click with the rod: cast, hook, or reel. Returns true when the rod used the click.
func click(pressed: bool) -> bool:
	if GameState.hand != "rod": return false
	match state:
		IDLE:
			if pressed:
				cast()
				return true
		WAIT:
			if pressed:
				_reel_in("She reels the line back in.")
				return true
		BITE:
			if pressed:
				_hook_fish()
				return true
		FIGHT:
			_holding = pressed
			return true
		LANDED:
			if pressed:
				_reset()
				return true
	return true

var _holding := false

## Throws the float towards the crosshair; only open water within range takes it.
func cast() -> void:
	if Inventory.count("bait") <= 0:
		hud.popup("No bait left (the trader sells worms)", Color(1.0, 0.6, 0.5)); return
	var cam: Camera3D = player.camera
	var fwd: Vector3 = -cam.global_transform.basis.z
	var from: Vector3 = player.global_position + Vector3(0, 1.4, 0) + fwd * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * CAST_RANGE, Layers.WORLD | Layers.LOW)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var target: Vector3
	if hit.is_empty():
		target = from + fwd * CAST_RANGE
	else:
		target = hit["position"]
	var depth: float = world.water_depth(target)
	if depth < 0.15:
		# aiming a touch low? walk the cast out over the water before giving up
		var found := false
		for d in range(4, int(CAST_RANGE) + 1, 2):
			var p := from + fwd * float(d)
			if world.water_depth(p) >= 0.15:
				target = p
				found = true
				break
		if not found:
			hud.popup("Cast into the water", Color(1.0, 0.75, 0.55))
			game.event("cast refused: dry")
			return
	Inventory.remove("bait", 1)
	weapons._update_ammo()
	state = CAST
	_t = 0.0
	_water = Vector3(target.x, world.water_y, target.z)
	_float.visible = true
	_float.global_position = from
	_line.visible = true
	player.play_override("slash", 1.8)
	game.event("cast")
	_snd.pitch_scale = 1.3
	_snd.play()
	get_tree().create_timer(0.35).timeout.connect(func():
		if player.anim_override == "slash": player.clear_override())
	var tw := create_tween()
	tw.tween_method(_arc_to.bind(from, _water), 0.0, 1.0, CAST_TIME).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_on_landed)

func _arc_to(t: float, from: Vector3, to: Vector3) -> void:
	var p := from.lerp(to, t)
	p.y += sin(t * PI) * 1.6
	_float.global_position = p
	_draw_line()

func _on_landed() -> void:
	_float.global_position = _water + Vector3(0, 0.02, 0)
	_splash_particles().global_position = _water
	_splash_particles().restart()
	_splash_particles().emitting = true
	game.event("float on the water")
	state = WAIT
	_t = 0.0
	_wait = randf_range(MIN_WAIT, MAX_WAIT)

## The float dips: click now.
func _bite() -> void:
	state = BITE
	_hook = 0.0
	_snd.pitch_scale = 0.85
	_snd.play()
	game.event("bite")

func _hook_fish() -> void:
	state = FIGHT
	_fight = 0.0
	_slip = 0.0
	_tension = 0.5
	_ui.visible = true
	game.event("hooked")
	hud.popup("A fish! Keep it in the green", Color(0.85, 0.95, 0.8))

func _land_fish() -> void:
	state = LANDED
	_ui.visible = false
	_line.visible = false
	_float.visible = false
	var roll := randf()
	var id := "perch"
	for f in FISH:
		if roll < f[1]: id = f[0]; break
		roll -= f[1]
	Inventory.add(id, 1)
	hud.popup("+1 %s   (cook it on a fire)" % Items.item_name(id).to_lower(), Color(0.8, 1.0, 0.85))
	game.event("caught " + id)
	game.save_progress()
	get_tree().create_timer(1.0).timeout.connect(_reset)

## The line broke or she gave up.
func _lose_fish(why: String) -> void:
	state = IDLE
	_ui.visible = false
	_line.visible = false
	_float.visible = false
	hud.popup(why, Color(1.0, 0.7, 0.55))
	game.event("fish lost")
	get_tree().create_timer(0.4).timeout.connect(_reset)

func _reel_in(msg: String) -> void:
	state = IDLE
	_line.visible = false
	_float.visible = false
	hud.popup(msg, Color(0.85, 0.85, 0.8))
	game.event("reeled in")

func _reset() -> void:
	state = IDLE
	_holding = false
	_ui.visible = false
	_line.visible = false
	_float.visible = false

## The rod tip, near her right hand.
func _rod_tip() -> Vector3:
	var fwd: Vector3 = player.model.global_transform.basis.z
	return player.global_position + Vector3(0, 1.5 if not player.crouched else 0.95, 0) + fwd.normalized() * 0.6

func _draw_line() -> void:
	if not _line.visible: return
	var a := _rod_tip()
	var b := _float.global_position
	var dir := b - a
	var len := maxf(dir.length(), 0.01)
	var y := dir / len
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	_line.global_transform = Transform3D(Basis(x, y, z).scaled(Vector3(1.0, len, 1.0)), (a + b) * 0.5)

func _process(delta: float) -> void:
	_t += delta
	match state:
		CAST:
			pass
		WAIT:
			_float.global_position = _water + Vector3(0, sin(_t * 2.6) * 0.012, 0)
			_draw_line()
			if _t > _wait: _bite()
		BITE:
			_hook += delta
			_float.global_position = _water + Vector3(0, -0.09 + sin(_t * 26.0) * 0.03, 0)
			if _hook > HOOK_WINDOW: _lose_fish("The fish took the bait and was gone.")
		FIGHT:
			_tension = clampf(_tension + (REEL_UP if _holding else -REEL_DOWN) * delta, 0.0, 1.0)
			var in_band: bool = _tension > BAND_LO and _tension < BAND_HI
			if in_band: _fight += delta
			else: _fight = maxf(_fight - delta * 0.3, 0.0)
			_slip = 0.0 if in_band else _slip + delta
			# the float is dragged about while she plays the fish
			_float.global_position = _water + Vector3(sin(_t * 7.0) * 0.12, -0.02 + sin(_t * 11.0) * 0.02, cos(_t * 5.5) * 0.12)
			_draw_line()
			if _fight >= FIGHT_TIME: _land_fish()
			elif _slip > SLIP_TIME: _lose_fish("The line went slack and the fish slipped off.")
		LANDED:
			pass
	if _ui.visible: _ui.queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if GameState.hand != "rod": return
	if game.busy or not player.controls_enabled or survival.sitting or survival.carrying != null: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if click(e.pressed): get_viewport().set_input_as_handled()

func status() -> Dictionary:
	return {"fishing": state, "tension": snappedf(_tension, 0.01), "fight": snappedf(_fight, 0.01), "bait": Inventory.count("bait")}

## A soft plop (no audio files).
func _plop_wav() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.24)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 20.0) * minf(t * 700.0, 1.0)
		var f := 420.0 - t * 900.0
		ph += maxf(f, 80.0) / rate
		var s := sin(ph * TAU) * 0.7 + rng.randf_range(-0.3, 0.3) * 0.4
		data.encode_s16(i * 2, int(clampf(s * env, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w
