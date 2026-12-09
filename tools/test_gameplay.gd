extends SceneTree
## Headless behaviour tests for the stalker + lanterns + respawn.
## godot --headless --path . -s tools/test_stalker.gd

var game: Node
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  " + info if info != "" else ""))
	if not ok: fails += 1

func _wait(sec: float) -> void:
	await create_timer(sec, true, false, false).timeout  # game time

func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset(); GameState.intro_done = true
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	Engine.time_scale = 4.0
	var dn: Node = game.day_night
	var st: Node3D = game.stalker
	var pl: CharacterBody3D = game.player
	var w: Node3D = game.world

	# --- day: inactive ---
	dn.set_phase(1)
	await _wait(0.5)
	_check("stalker inactive by day", not st.active and not st.visible)
	_check("lanterns off by day", not game.lanterns[0].lit)

	# --- twilight: active, lanterns lit ---
	dn.set_phase(3)
	await _wait(0.5)
	_check("stalker active at twilight", st.active and st.visible)
	_check("lanterns lit at twilight", game.lanterns[0].lit)

	# --- watched creep speed (> 15 m, in view) ---
	dn.set_phase(4)
	var tr: PackedVector2Array = w.trail
	pl.teleport(w.ground_point(tr[60]) + Vector3(0, 0.2, 0))
	pl.yaw = 0.0
	await _wait(0.3)
	var f: Vector3 = -pl.camera.global_transform.basis.z; f.y = 0; f = f.normalized()
	var sp: Vector3 = pl.global_position + f * 30.0
	st.global_position = w.ground_point(Vector2(sp.x, sp.z)); st.grace = 0.0
	var d0: float = st.distance_to_player()
	await _wait(2.0)
	var d1: float = st.distance_to_player()
	var v_seen := (d0 - d1) / 2.0
	_check("creeps slowly while watched", st.seen and v_seen < 1.0, "speed=%.2f m/s seen=%s" % [v_seen, st.seen])

	# --- unwatched: closes fast and catches; respawn at last lantern ---
	pl.yaw = PI  # look away
	await _wait(0.2)
	st.global_position = w.ground_point(Vector2(sp.x, sp.z)); st.grace = 0.0
	d0 = st.distance_to_player()
	await _wait(1.0)
	d1 = st.distance_to_player()
	var v_unseen := (d0 - d1) / 1.0
	_check("closes fast while unwatched", not st.seen and v_unseen > 3.5, "speed=%.2f m/s" % v_unseen)
	GameState.respawn["forest"] = 1
	var caught := [false]
	st.caught.connect(func(): caught[0] = true)
	var t := 0.0
	while not caught[0] and t < 20.0:
		await _wait(0.25); t += 0.25
	_check("catches the player when unwatched", caught[0], "after %.1fs" % t)
	await _wait(7.0)  # card + respawn (~5.5 s sequence)
	var lp: Vector3 = game.lanterns[1].global_position
	var dl := Vector2(pl.global_position.x - lp.x, pl.global_position.z - lp.z).length()
	_check("respawned at last lantern", dl < 6.0, "dist to lantern=%.1f" % dl)
	_check("controls restored", pl.controls_enabled and not game.busy)

	# --- safe zone: never caught inside lantern light, stalker stays outside ---
	var lan: Node3D = game.lanterns[4]
	pl.teleport(lan.global_position + Vector3(1.5, 0.3, 0))
	pl.yaw = PI
	caught[0] = false
	st.relocate(20.0); st.grace = 0.0
	var min_d := INF
	t = 0.0
	while t < 15.0:
		await _wait(0.25); t += 0.25
		var dd := Vector2(st.global_position.x - lan.global_position.x, st.global_position.z - lan.global_position.z).length()
		min_d = minf(min_d, dd)
	_check("never caught inside lantern light", not caught[0])
	_check("stalker never enters the light", min_d >= 6.0, "closest to lantern=%.2f m" % min_d)

	# --- dawn: stalker leaves ---
	dn.set_phase(0)
	await _wait(0.3)
	_check("stalker gone at dawn", not st.active)
	# --- altar: daylight does nothing; at night it needs the relic; with it, the ending ---
	GameState.relic_held = false
	dn.set_phase(2)
	pl.teleport(w.ground_point(w.ALTAR_POS + Vector2(0, 2.0)) + Vector3(0, 0.2, 0))
	await _wait(1.0)
	_check("no win in daylight", not game.won)
	_check("daylight hint shown", game.hud.hint_label.text == "It only answers in the dark." and game.hud.hint_label.modulate.a > 0.5)
	dn.set_phase(4)
	await _wait(1.0)
	_check("night without the relic: no win", not game.won)
	_check("night hint: it needs what was taken", game.hud.hint_label.text == "It needs what was taken.")
	# a relic comes home: the land heals one step, the game goes on
	GameState.relics_returned = []
	GameState.relics_held = ["pond"]
	GameState.relic_held = true
	await _wait(4.5)
	_check("a relic returns: the land heals, the game goes on", Relics.returned() == 1 and not game.won and dn.heal > 0.3, "heal=%.2f won=%s" % [dn.heal, game.won])
	_check("the altar is ready for the next relic", game.hud.hint_label.text == "It needs what was taken.")
	# the last of three
	GameState.relics_returned = ["tower", "pond"]
	GameState.relics_held = ["den"]
	GameState.relic_held = true
	await _wait(4.5)
	_check("with the last relic at night: the ending starts", game.won and not pl.controls_enabled)
	await _wait(15.0)
	_check("ending card text", game.hud.title.text == "THE VALLEY REMEMBERS" and game.hud.subtitle.text.begins_with("THE FORGOTTEN"), "%s / %s" % [game.hud.title.text, game.hud.subtitle.text])
	print("RESULT: %d failure(s)" % fails)
	Engine.time_scale = 1.0
	quit(fails)
