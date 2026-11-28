extends SceneTree
## Step 0: solid trees, sliding, jump, hiding, monster pathing, collider pooling.
var fails := 0
var g: Node
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, false).timeout
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
func _face(p: CharacterBody3D, target: Vector3) -> void:
	var d := target - p.global_position
	p.yaw = atan2(-d.x, -d.z)

func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset(); GameState.intro_done = true
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var w: Node3D = g.world; var p: CharacterBody3D = g.player; var st: CharacterBody3D = g.stalker
	var tr: PackedVector2Array = w.trail
	g.day_night.set_phase(1)
	# --- pooling ---
	await _wait(0.5)
	var total: int = w.obstacles._chunks.size()
	_check("collider chunks pooled", w.obstacles.active_chunk_count() < total / 4, "%d active of %d" % [w.obstacles.active_chunk_count(), total])
	# --- find a normal trunk near the trail ---
	var tp := tr[int(tr.size() * 0.42)]
	var trunk := Vector3.ZERO
	for o in w.obstacles.query(tp, 12.0):
		if o.z > 0.6 and o.z < 1.1: trunk = o; break
	var tc: Vector3 = w.ground_point(Vector2(trunk.x, trunk.y))
	var dir_out := (Vector3(tp.x, 0, tp.y) - Vector3(trunk.x, 0, trunk.y)); dir_out.y = 0; dir_out = dir_out.normalized()
	var start: Vector3 = tc + dir_out * (trunk.z + 3.0)
	p.teleport(w.ground_point(Vector2(start.x, start.z)) + Vector3(0, 0.3, 0))
	await _wait(0.3)
	_face(p, tc)
	p.auto_input = Vector2(0, -1)
	await _wait(2.5)
	var d := _flat(p.global_position, tc)
	_check("stops at the trunk (no pass-through)", d > trunk.z + 0.25, "dist=%.2f trunk r=%.2f" % [d, trunk.z])
	var samples: Array = []
	for i in 20:
		await process_frame
		samples.append(p.global_position)
	var jit := 0.0
	for i in range(1, samples.size()): jit = maxf(jit, (samples[i] - samples[i - 1]).length())
	_check("no jitter pressed against trunk", jit < 0.02, "max step=%.4f" % jit)
	# slide: push diagonally into the trunk
	var before := p.global_position
	p.yaw += 0.6
	await _wait(1.5)
	var moved := _flat(p.global_position, before)
	d = _flat(p.global_position, tc)
	_check("slides along the trunk", moved > 1.0 and d > trunk.z + 0.25, "moved=%.2f dist=%.2f" % [moved, d])
	p.auto_input = Vector2.ZERO
	# --- can't jump over a tree ---
	p.teleport(w.ground_point(Vector2(start.x, start.z)) + Vector3(0, 0.3, 0))
	await _wait(0.3)
	_face(p, tc)
	p.auto_input = Vector2(0, -1)
	for i in 8:
		p.auto_jump = true
		await _wait(0.4)
	var behind := (Vector3(p.global_position.x, 0, p.global_position.z) - Vector3(tc.x, 0, tc.z)).dot(dir_out) < 0.0 and _flat(p.global_position, tc) > trunk.z
	_check("cannot jump over a tree", not behind, "dist=%.2f" % _flat(p.global_position, tc))
	p.auto_input = Vector2.ZERO
	# --- log across the trail: blocks walking, jumpable ---
	var lg: Vector2 = w.trail_logs[1]
	var li := 0
	for i in tr.size():
		if tr[i].distance_to(lg) < 0.6: li = i; break
	var before_log := tr[li - 4]
	var after_dir := (tr[li + 4] - tr[li - 4]).normalized()
	p.teleport(w.ground_point(before_log) + Vector3(0, 0.3, 0))
	await _wait(0.3)
	_face(p, w.ground_point(tr[li + 6]))
	p.auto_input = Vector2(0, -1)
	await _wait(3.0)
	var prog := (Vector2(p.global_position.x, p.global_position.z) - lg).dot(after_dir)
	_check("log blocks walking", prog < 0.0, "progress past log=%.2f" % prog)
	p.teleport(w.ground_point(before_log) + Vector3(0, 0.3, 0))
	await _wait(0.3)
	_face(p, w.ground_point(tr[li + 6]))
	var jumped := false
	for i in 100:
		await _wait(0.04)
		var pr := (Vector2(p.global_position.x, p.global_position.z) - lg).dot(after_dir)
		if not jumped and pr > -1.0: p.auto_jump = true; jumped = true
		p.auto_input = Vector2(0, -1)
	prog = (Vector2(p.global_position.x, p.global_position.z) - lg).dot(after_dir)
	_check("jumps the log", prog > 0.8, "progress past log=%.2f" % prog)
	p.auto_input = Vector2.ZERO
	# --- hiding behind a trunk at night ---
	g.day_night.set_phase(4)
	await _wait(0.3)
	var hide: Vector3 = tc + dir_out * (trunk.z + 0.7)
	p.teleport(w.ground_point(Vector2(hide.x, hide.z)) + Vector3(0, 0.2, 0))
	p.auto_crouch = true
	var sp: Vector3 = tc - dir_out * (trunk.z + 14.0)
	st.global_position = w.ground_point(Vector2(sp.x, sp.z)) + Vector3(0, 0.1, 0)
	st.grace = 999.0
	st.state = st.HUNT
	await _wait(0.6)
	_check("crouched behind trunk: stalker loses her", not st.detects and st.state == st.SEARCH, "detects=%s state=%d" % [st.detects, st.state])
	_check("HUD hidden while concealed", g.player_hidden())
	# open ground crouched within 21 m at night -> still seen
	var open_p: Vector3 = tc + dir_out.rotated(Vector3.UP, PI * 0.5) * 30.0
	for k in 12:
		if not w.obstacles.is_blocked(Vector2(open_p.x, open_p.z), 1.0): break
		open_p += dir_out * 1.5
	p.teleport(w.ground_point(Vector2(open_p.x, open_p.z)) + Vector3(0, 0.2, 0))
	var sp2: Vector3 = open_p + Vector3(6, 0, 0)
	st.global_position = w.ground_point(Vector2(sp2.x, sp2.z)) + Vector3(0, 0.1, 0)
	await _wait(0.4)
	_check("crouched in the open close by: seen", st.detects)
	p.auto_crouch = false
	# --- stalker paths around trees to reach her ---
	st.grace = 0.0
	p.teleport(w.ground_point(tr[int(tr.size() * 0.6)]) + Vector3(0, 0.2, 0))
	p.controls_enabled = true
	p.yaw = 0.0
	await _wait(0.3)
	var fwd: Vector3 = -p.camera.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var spos: Vector3 = p.global_position - fwd.rotated(Vector3.UP, 0.4) * 30.0
	for k in 20:
		if not w.obstacles.is_blocked(Vector2(spos.x, spos.z), 0.8): break
		spos += fwd * 1.0
	st.global_position = w.ground_point(Vector2(spos.x, spos.z)) + Vector3(0, 0.1, 0)
	st.state = st.HUNT
	var caught := [false]
	st.caught.connect(func(): caught[0] = true)
	var t := 0.0
	while t < 25.0 and not caught[0]:
		await _wait(0.25); t += 0.25
	var ok: bool = caught[0] or st.distance_to_player() < 3.0
	_check("stalker paths around trees and reaches her", ok, "t=%.1fs dist=%.1f" % [t, st.distance_to_player()])
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
