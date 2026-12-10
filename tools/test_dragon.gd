extends SceneTree
## Draalyyr: it is in the ruins, it wakes when she comes near, the bar comes up, the sword hurts it, it
## hurts her, and it dies.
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
	# straight into the ruins: that is where it lives
	var g: Node = (load("res://scenes/ruins.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	await _wait(0.6)

	var d: Node3D = g.dragon
	_check("the dragon is in the ruins", d != null)
	if d == null:
		print("RESULT: %d failure(s)" % failures)
		quit(1)
		return
	_check("it starts asleep", d.state == d.DORMANT and not d.awakened)
	_check("it has a body", d.model != null)
	_check("the bar is down to begin with", g.hud.boss == null or not g.hud.boss.visible)

	# she walks up to it
	g.player.teleport(d.global_position + Vector3(6.0, 0.4, 6.0))
	await _wait(0.9)
	_check("it wakes when she comes near", d.awakened, "state=%d" % d.state)
	_check("the bar comes up", g.hud.boss != null and g.hud.boss.visible)
	_check("with its name on it", g.hud.boss != null and String(g.hud.boss.title).begins_with("Draalyyr"), String(g.hud.boss.title) if g.hud.boss else "")

	# the sword
	var hp0: float = d.hp
	d.take_damage(2, g.player.global_position)
	_check("the sword draws blood", d.hp < hp0, "%.1f -> %.1f" % [hp0, d.hp])
	_check("the bar follows the damage", g.hud.boss.frac < 1.0, "%.2f" % g.hud.boss.frac)

	# it bites: put her right in front of its face and make it strike
	var health0: float = GameState.health
	g.player.teleport(d.global_position + Vector3(0, 0.4, 3.0))
	await _wait(0.4)
	d._bite()
	await _wait(0.3)
	_check("a bite hurts her", GameState.health < health0, "%.0f -> %.0f" % [health0, GameState.health])

	# the relic cannot be dug while it lives
	g.player.teleport(g.relics[0].global_position + Vector3(1.0, 0.3, 1.0)) if g.relics.size() > 0 else null
	await _wait(0.4)
	if g.relics.size() > 0:
		var digs0: int = g.relics[0].digs
		g.dig_relic(g.relics[0])
		await _wait(0.3)
		_check("its relic cannot be dug while it lives", g.relics[0].digs == digs0, "digs %d" % g.relics[0].digs)

	# and it dies
	for i in 30:
		if d.is_dead():
			break
		d.take_damage(4, g.player.global_position)
		await process_frame
	_check("it can be killed", d.is_dead(), "hp=%.1f" % d.hp)
	_check("the bar goes away when it dies", g.hud.boss == null or not g.hud.boss.visible)

	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
