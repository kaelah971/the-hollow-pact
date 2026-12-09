extends Node3D
## Spells, woven from the light of the relics already brought home.
##   Ward   (Q) - after the first relic: a burst of relic-light that throws everything near her back and leaves it
##                dazed for a moment. Three charges.
##   Mending(F) - after the second relic: the green of the healed land, closing her wounds over a few seconds.
##                Two charges.
## Charges come back when a relic comes home and when she sleeps in the tent.

const WARD_RADIUS := 13.0
const WARD_PUSH := 14.0
const WARD_STUN := 3.0
const MEND_AMOUNT := 34.0
const MEND_TIME := 3.0
const WARD_MAX := 3
const MEND_MAX := 2

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node
var hud: CanvasLayer

var wards := WARD_MAX
var mends := MEND_MAX
var _mend_t := 0.0
var _mend_left := 0.0
var _ui: Control
var _snd: AudioStreamPlayer3D

func _ready() -> void:
	_ui = SpellBar.new()
	_ui.spell = self
	_ui.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_ui.offset_left = 14; _ui.offset_top = -140; _ui.offset_right = 300; _ui.offset_bottom = -96
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_ui)
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = _chime()
	_snd.max_distance = 30.0
	_snd.unit_size = 5.0
	add_child(_snd)
	_refresh()

class SpellBar extends Control:
	var spell
	func _draw() -> void:
		var f := ThemeDB.fallback_font
		var x := 0.0
		for row in [["ward", "Q", "WARD", spell.unlocked("ward"), spell.wards, spell.WARD_MAX],
				["mend", "F", "MENDING", spell.unlocked("mend"), spell.mends, spell.MEND_MAX]]:
			var on: bool = row[3]
			var col: Color = Color(0.75, 0.9, 1.0) if row[0] == "ward" else Color(0.7, 1.0, 0.72)
			if not on: col = Color(0.45, 0.45, 0.45)
			draw_rect(Rect2(x, 0, 34, 34), Color(0.07, 0.065, 0.055, 0.75))
			draw_rect(Rect2(x, 0, 34, 34), Color(col, 0.85), false, 1.5)
			if row[0] == "ward":
				draw_arc(Vector2(x + 17, 17), 9.0, 0, TAU, 20, col, 2.0, true)
				draw_line(Vector2(x + 17, 7), Vector2(x + 17, 27), col, 2.0, true)
				draw_line(Vector2(x + 7, 17), Vector2(x + 27, 17), col, 2.0, true)
			else:
				var pts := PackedVector2Array()
				for i in 12:
					var a := TAU * i / 12.0
					pts.append(Vector2(x + 17, 17) + Vector2(cos(a) * 10.0, sin(a) * 10.0 - (3.0 if i < 2 else 0.0)))
				draw_colored_polygon(pts, col)
			draw_string(f, Vector2(x + 4, 46), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
			var label: String = row[2] + ("" if on else " - locked")
			draw_string(f, Vector2(x + 40, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.9))
			draw_string(f, Vector2(x + 40, 30), "%d/%d" % [row[4], row[5]], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.75 if on else 0.4))
			x += 132.0

## Ward comes with the first relic home, mending with the second.
func unlocked(which: String) -> bool:
	if which == "ward": return Relics.returned() >= 1
	return Relics.returned() >= 2

func charges(which: String) -> int:
	return wards if which == "ward" else mends

## Every relic home, and a sleep in the tent, bring the spells back.
func refill() -> void:
	wards = WARD_MAX
	mends = MEND_MAX
	_refresh()
	game.event("spells refilled")

func _refresh() -> void:
	if _ui: _ui.queue_redraw()

func cast_ward() -> void:
	if not unlocked("ward") or wards <= 0 or game.busy or not player.controls_enabled: return
	wards -= 1
	_refresh()
	game.event("spell ward")
	_snd.pitch_scale = 1.25
	_snd.play()
	# the burst: a pale ring of light and sparks at her feet
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 70; p.lifetime = 1.0; p.explosiveness = 1.0
	var qm := QuadMesh.new(); qm.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.72, 0.9, 1.0)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 180.0
	p.initial_velocity_min = 3.0; p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -2.0, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	add_child(p)
	p.global_position = player.global_position + Vector3(0, 0.8, 0)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	hud.flash_white()
	# everything near her is thrown back and dazed
	var n := 0
	for mo in game.monsters():
		if not is_instance_valid(mo): continue
		var d: float = mo.global_position.distance_to(player.global_position)
		if d > WARD_RADIUS: continue
		var dir: Vector3 = mo.global_position - player.global_position; dir.y = 0
		dir = dir.normalized() if dir.length() > 0.1 else Vector3(1, 0, 0)
		var to: Vector3 = mo.global_position + dir * WARD_PUSH
		mo.global_position = game.world.ground_point(Vector2(to.x, to.z)) + Vector3(0, 0.2, 0)
		if mo.has_method("stun"): mo.stun(WARD_STUN)
		elif mo.has_method("relocate"):      # the stalker: send it back into the dark
			mo.relocate(40.0)
			mo.grace = WARD_STUN + 1.0
		n += 1
	for t in game.thieves:
		if not is_instance_valid(t): continue
		if t.global_position.distance_to(player.global_position) < WARD_RADIUS and t.has_method("stun"):
			t.stun(WARD_STUN)
			n += 1
	hud.popup("WARD  -  %d thrown back" % n, Color(0.75, 0.9, 1.0))
	game.event("ward pushed %d" % n)

func cast_mend() -> void:
	if not unlocked("mend") or mends <= 0 or game.busy or not player.controls_enabled: return
	mends -= 1
	_refresh()
	_mend_t = MEND_TIME
	_mend_left = MEND_AMOUNT
	game.event("spell mend")
	_snd.pitch_scale = 0.8
	_snd.play()
	hud.popup("MENDING", Color(0.72, 1.0, 0.75))
	var p := CPUParticles3D.new()
	p.amount = 26; p.lifetime = 1.6
	var qm := QuadMesh.new(); qm.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.6, 1.0, 0.6)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 25.0
	p.initial_velocity_min = 0.2; p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, 0.6, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.local_coords = false
	add_child(p)
	p.global_position = player.global_position + Vector3(0, 0.3, 0)
	p.emitting = true
	get_tree().create_timer(MEND_TIME + 1.0).timeout.connect(p.queue_free)

func _process(delta: float) -> void:
	if _mend_t > 0.0:
		_mend_t -= delta
		var step: float = MEND_AMOUNT / MEND_TIME * delta
		GameState.health = minf(GameState.health + step, 100.0)
		_mend_left = maxf(_mend_left - step, 0.0)

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo: return
	if game.busy or not player.controls_enabled: return
	match e.physical_keycode:
		KEY_Q: cast_ward(); get_viewport().set_input_as_handled()
		KEY_F: cast_mend(); get_viewport().set_input_as_handled()

func status() -> Dictionary:
	return {"wards": wards, "mends": mends, "ward_unlocked": unlocked("ward"), "mend_unlocked": unlocked("mend"), "mending": _mend_t > 0.0}

## A clear rising chime (no audio files).
static func _chime() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.9)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph1 := 0.0; var ph2 := 0.0
	for i in n:
		var t := float(i) / rate
		var env := minf(t * 40.0, 1.0) * exp(-t * 3.2)
		var f := 520.0 + 260.0 * minf(t * 2.0, 1.0)
		ph1 += f / rate; ph2 += f * 1.5 / rate
		var s := sin(ph1 * TAU) * 0.6 + sin(ph2 * TAU) * 0.25
		data.encode_s16(i * 2, int(clampf(s * env, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w
