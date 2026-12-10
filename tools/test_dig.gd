extends SceneTree
## Relics are in the ground and have to be dug out: nothing hangs in the air, the dig spot is dry ground,
## three blows bring it up, and only then can she take it.
func _init() -> void:
	_run.call_deferred()

var failures := 0


func _check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print("%s %s  %s" % ["PASS" if ok else "FAIL", name, detail])


func _wait(secs: float) -> void:
	await create_timer(secs).timeout


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.json"))
	GameState.reset()
	GameState.intro_done = true
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await _wait(0.5)

	var relics: Array = g.relics
	_check("there is a relic to find", relics.size() >= 1, "%d" % relics.size())
	if relics.is_empty():
		print("RESULT: %d failure(s)" % failures)
		quit(1)
		return
	var r: Node3D = relics[0]
	_check("it starts buried", r.buried)
	_check("the crystal is out of sight while buried", not r.crystal.visible)
	_check("there is a mound of earth over it", r.mound != null and r.mound.visible)
	# it must not be under water, or she could never dig it
	var wet: float = g.world.water_depth(r.global_position) if g.world.has_method("water_depth") else 0.0
	_check("the dig spot is dry ground", wet < 0.05, "%.2f m deep" % wet)

	# stand next to it
	g.player.teleport(r.global_position + Vector3(1.1, 0.4, 1.1))
	await _wait(0.6)
	_check("she is in reach of it", g._nearest_relic() == r)

	# three blows
	for i in 3:
		g.dig_relic(r)
		await _wait(0.55)
	_check("it is out of the ground after three", not r.buried, "%d digs" % r.digs)
	_check("the crystal is showing again", r.crystal.visible)
	_check("the mound is gone", r.mound == null or not r.mound.visible)

	# and now it can be taken
	g.take_relic()
	await _wait(1.2)
	_check("she can take it once it is dug up", GameState.relic_held)
	_check("carrying a relic weighs on her", g.player.relic_mult < 1.0, "x%.2f" % g.player.relic_mult)

	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
