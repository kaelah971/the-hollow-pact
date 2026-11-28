extends SceneTree
## Zombies: wander near home, sight cone + LOS (12 m), noise when sprinting, slow steady chase (outrun by sprint),
## melee: two hits knock her down -> respawn at the lantern/entrance, zombies reset; sneaking and luring work.
var fails := 0
var g: Node
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, false).timeout
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Open spot: 20 m of clear ground north and south, no lantern within 18 m.
func _open_spot(w: Node3D) -> Vector3:
	var tr: PackedVector2Array = w.road
	for f in range(40, 95, 3):
		var c: Vector2 = tr[int(tr.size() * f / 100.0)]
		var ok: bool = w.obstacles.segment_clear(c + Vector2(0, -20), c + Vector2(0, 22), 0.8)
		for l in g.lanterns:
			if Vector2(l.global_position.x, l.global_position.z).distance_to(c) < 18.0: ok = false
		if ok: return w.ground_point(c)
	return w.ground_point(tr[int(tr.size() * 0.75)])

func _isolate(z: CharacterBody3D, at: Vector3, facing: float) -> void:
	for o in g.zombies:
		if o != z:
			o.global_position = Vector3(90, 0, 90)
			o.set_physics_process(false)
	z.home = at
	z.reset_home()
	z.rotation.y = facing

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	g = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.day_night.set_phase(1)  # daytime: no stalker
	Engine.time_scale = 2.0
	var w: Node3D = g.world; var p: CharacterBody3D = g.player
	_check("7 zombies placed around the relic", g.zombies.size() >= 5 and g.zombies.size() <= 8, "n=%d" % g.zombies.size())
	var z: CharacterBody3D = g.zombies[0]
	var spot := _open_spot(w)
	_isolate(z, spot, 0.0)   # facing +Z
	# --- wander: player far away, stays near home ---
	p.teleport(w.ground_point(w.ENTRANCE))
	var maxd := 0.0
	for i in 20:
		await _wait(0.5)
		maxd = maxf(maxd, _flat(z.global_position, spot))
	_check("wanders near home while unaware", maxd < 9.0 and z.state == z.WANDER, "max dist from home=%.1f" % maxd)
	# --- crouch-walking behind it at 8 m: not noticed ---
	z.reset_home(); z.rotation.y = 0.0
	p.teleport(spot + Vector3(0, 0.3, -8.0))     # behind (zombie faces +Z)
	p.auto_crouch = true
	p.auto_input = Vector2(1, 0)
	await _wait(2.5)
	p.auto_input = Vector2.ZERO
	_check("sneaking behind it (crouched) goes unnoticed", not z.detects and z.state == z.WANDER)
	p.auto_crouch = false
	# --- standing in front at 10 m: seen ---
	z.reset_home(); z.rotation.y = 0.0
	p.teleport(spot + Vector3(0, 0.3, 10.0))
	await _wait(1.0)
	_check("notices her in front within 12 m", z.state == z.CHASE)
	# --- sprinting behind at 18 m: heard ---
	z.reset_home(); z.rotation.y = 0.0
	p.teleport(spot + Vector3(0, 0.3, -18.0))
	p.auto_input = Vector2(1, 0); p.auto_sprint = true
	await _wait(1.2)
	_check("hears her sprinting at 18 m", z.state == z.CHASE)
	p.auto_input = Vector2.ZERO; p.auto_sprint = false
	# --- chase speed + outrun ---
	z.reset_home(); z.rotation.y = 0.0
	p.teleport(spot + Vector3(0, 0.3, 9.0))
	p.yaw = PI  # camera looks +Z: forward input runs away from the zombie
	await _wait(0.5)
	var d0 := _flat(z.global_position, p.global_position)
	var zp0 := z.global_position
	await _wait(2.0)
	var zspeed := _flat(z.global_position, zp0) / 2.0
	_check("chases slow but steady (2-3 m/s)", zspeed > 1.8 and zspeed < 3.0, "speed=%.2f" % zspeed)
	p.auto_input = Vector2(0, -1); p.auto_sprint = true
	await _wait(3.0)
	var d1 := _flat(z.global_position, p.global_position)
	p.auto_input = Vector2.ZERO; p.auto_sprint = false
	_check("sprinting outruns it", d1 > d0 + 4.0, "gap %.1f -> %.1f" % [d0, d1])
	# --- luring: it follows away from home, loses her, then returns home ---
	var lured_from := _flat(z.global_position, spot)
	p.teleport(w.ground_point(w.ENTRANCE))   # gone
	var t := 0.0
	while t < 60.0 and z.state != z.WANDER:
		await _wait(0.5); t += 0.5
	await _wait(6.0)
	_check("lured away, loses her, goes home", lured_from > 5.0 and z.state == z.WANDER and _flat(z.global_position, spot) < 9.0, "lured %.1f m, back after %.0fs, now %.1f m from home" % [lured_from, t, _flat(z.global_position, spot)])
	# --- melee: two hits knock her down, respawn, zombies reset ---
	GameState.respawn["ruins"] = -1
	z.reset_home(); z.rotation.y = 0.0
	# walk up to it (walking is heard within 6 m, from any side), then stand and take the blows
	p.teleport(spot + Vector3(0, 0.3, 7.0))
	p.yaw = 0.0
	p.auto_input = Vector2(0, -1)
	await _wait(1.6)
	p.auto_input = Vector2.ZERO
	var hits := [0]
	z.hit_player.connect(func(): hits[0] += 1)
	t = 0.0
	var dlog := []
	while t < 12.0 and not g.busy:
		await _wait(0.25); t += 0.25
		dlog.append("t=%.2f st=%d det=%s d=%.2f atk_t=%.2f cd=%.2f sleep=%s spd=%.2f wait=%.1f zpos=%s home=%s ppos=%s phase=%s busy=%s" % [t, z.state, z.detects, z.distance_to_player(), z._attack_t, z._attack_cd, z._sleeping, z.speed_now, z._wait, z.global_position.snapped(Vector3.ONE * 0.1), z.home.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1), g.day_night.phase_name(), g.busy])
	if hits[0] < 2:
		for l in dlog: print("   DIAG " + l)
	_check("two zombie hits knock her down", hits[0] >= 2 and g.busy, "hits=%d busy=%s" % [hits[0], g.busy])
	var expect: Vector3 = g.respawn_point()  # where she must come back (the respawn lantern may change once she stands there)
	await _wait(6.0)
	var de := _flat(p.global_position, expect)
	_check("respawned at the last lantern / ruins entrance", de < 1.5 and not g.busy, "dist to respawn point=%.1f (lantern %d)" % [de, GameState.respawn.get("ruins", -1)])
	_check("zombie back at its post", _flat(z.global_position, spot) < 2.0 and z.state == z.WANDER)
	print("RESULT: %d failure(s)" % fails)
	Engine.time_scale = 1.0
	quit(fails)
