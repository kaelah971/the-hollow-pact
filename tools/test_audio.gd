extends SceneTree
## Footsteps and birdsong: does she make a sound when she walks, is it the right sound for what is under
## her feet, and is the valley alive.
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
	var amb: Node = g.ambience
	var p: CharacterBody3D = g.player
	_check("ambience node exists", amb != null)
	if amb == null:
		print("RESULT: %d failure(s)" % failures)
		quit(1)
		return

	# the streams are synthesised, not loaded: they must be real audio with some length
	_check("footstep streams generated", amb._land.size() == 3 and amb._water.size() == 3)
	var wav: AudioStreamWAV = amb._water[0]
	_check("water step has audio data", wav != null and wav.data.size() > 2000, "%d bytes" % (wav.data.size() if wav else 0))

	# --- dry ground: she spawns on the trail, so use where she is
	await _wait(1.0)
	var dry0: int = amb.steps_played
	var water0: int = amb.water_steps
	p.auto_input = Vector2(0, -1)
	await _wait(2.2)
	p.auto_input = Vector2.ZERO
	var dry_steps: int = amb.steps_played - dry0
	var dry_water: int = amb.water_steps - water0
	_check("footsteps on dry ground", dry_steps >= 2, "%d steps" % dry_steps)
	_check("dry ground steps are not splashes", dry_water == 0, "%d water" % dry_water)

	# --- in the river
	p.teleport(g.world.ground_point(Vector2(-82, 46)) + Vector3(0, 0.6, 0))
	await _wait(0.8)
	var depth: float = g.world.water_depth(p.global_position)
	_check("the test spot is in the water", depth > 0.15, "%.2f m" % depth)
	var w0: int = amb.water_steps
	p.auto_input = Vector2(0, -1)
	await _wait(3.5)
	p.auto_input = Vector2.ZERO
	var wet_steps: int = amb.water_steps - w0
	_check("footsteps in water", wet_steps >= 2, "%d splash steps" % wet_steps)

	# --- the valley is alive
	var calls0: int = amb.bird_calls
	await _wait(6.0)
	_check("birdsong in the daytime", amb.bird_calls > calls0, "%d calls" % (amb.bird_calls - calls0))

	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
