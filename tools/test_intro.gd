extends SceneTree
## Intro: a new game plays the wake-up once (black, text, she stands), then the objective; not replayed on reload.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.arrival = "new"
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.0)
	var g: Node = current_scene
	_check("new game starts at dawn", g.day_night.phase_name() == "Dawn")
	_check("intro: black screen, controls locked", g.busy and not g.player.controls_enabled and g.hud.fade.color.a > 0.95)
	for i in 40:   # the text fades in ~2 s after the intro starts (scene load time varies)
		if g.hud.subtitle.modulate.a > 0.5: break
		await _wait(0.1)
	_check("intro text", g.hud.subtitle.text == "You don't remember how you got here." and g.hud.subtitle.modulate.a > 0.5, "[%s] a=%.2f" % [g.hud.subtitle.text, g.hud.subtitle.modulate.a])
	await _wait(3.0)
	_check("lying on the forest floor (fall clip held)", g.player.anim_override == "death")
	await _wait(9.0)
	_check("she is up, controls back", not g.busy and g.player.controls_enabled and g.player.anim_override == "")
	_check("first objective", g.hud.banner.text.begins_with("Find the tower") and g.hud.objective.text.contains("Find the tower"), g.hud.banner.text)
	GameState.load_save()
	_check("intro_done saved", GameState.intro_done)
	GameState.arrival = "load"
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.0)
	_check("not replayed on reload", not current_scene.busy and current_scene.player.controls_enabled)
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)
