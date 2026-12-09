extends SceneTree
## The curse, in one suite: the full moon on every second night, the wolves called at midnight, their hunt, fire and
## lantern light holding them off, a wolf going down to the rifle, and the dawn turning them back.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.8)
	var g: Node = current_scene
	var dn: Node = g.day_night
	var pl: CharacterBody3D = g.player
	# ---------------------------------------------------------------- the moon
	dn.day = 1
	dn.set_phase(1)
	await _wait(0.4)
	_check("no moon by day", dn.moon_fullness() == 0.0)
	dn.day = 2
	dn.set_phase(4)
	await _wait(0.5)
	_check("a full moon on the second night", dn.is_full_moon() and dn.moon_fullness() == 1.0)
	_check("the moon disc is in the sky", g._moon != null and g._moon.visible)
	dn.day = 1
	await _wait(0.4)
	_check("an ordinary night is not full", not dn.is_full_moon() and dn.moon_fullness() < 0.5)
	# ---------------------------------------------------------------- midnight: the change
	dn.day = 2
	dn.set_phase(5)
	await _wait(1.4)
	_check("midnight under the full moon calls the wolves", g.werewolves.size() == 2, str(g.werewolves.size()))
	_check("the player is warned", g.hud.banner.text.contains("THE HOWLING BEGINS"), g.hud.banner.text)
	var w: Node3D = g.werewolves[0]
	_check("a wolf stands on the ground", absf(w.global_position.y - g.world.height(w.global_position.x, w.global_position.z)) < 1.2,
		"y=%.2f" % w.global_position.y)
	_check("the wolves are monsters to the HUD", g.monsters().has(w))
	# ---------------------------------------------------------------- it hunts her down
	g.day_night.set_phase(4)
	pl.teleport(g.world.ground_point(g.world.trail[20]) + Vector3(0, 0.2, 0))
	await _wait(0.3)
	var d0: float = w.distance_to_player()
	await _wait(3.0)
	var d1: float = w.distance_to_player()
	_check("the wolf closes on her", d1 < d0 - 3.0, "%.1f -> %.1f" % [d0, d1])
	# ---------------------------------------------------------------- light holds it off
	var lan: Node3D = g.lanterns[2]
	pl.teleport(lan.global_position + Vector3(1.0, 0.3, 0))
	w.global_position = pl.global_position + Vector3(14.0, 0.2, 0.0)
	await _wait(0.5)
	var closest := INF
	for i in 40:
		await _wait(0.25)
		closest = minf(closest, w.distance_to_player())
	_check("the wolf will not cross the light", closest > 6.0, "closest=%.1f" % closest)
	_check("it prowls at the edge instead", w.state == 1, "state=%d" % w.state)
	# ---------------------------------------------------------------- the rifle puts one down
	var w1: Node3D = g.werewolves[0]
	var hp0: int = w1.hp
	w1.take_damage(6, pl.global_position)
	_check("one rifle round wounds a wolf", w1.hp < hp0 and not w1.dead)
	await _wait(0.3)
	w1.take_damage(6, pl.global_position)
	await _wait(0.4)
	_check("two rounds put it down", w1.dead and not g.werewolves.has(w1))
	# ---------------------------------------------------------------- dawn
	var other: Node3D = g.werewolves[g.werewolves.size() - 1] if g.werewolves.size() > 0 else null
	dn.set_phase(0)
	await _wait(0.6)
	_check("dawn turns the rest back", other == null or other.state == 3, "state=%s" % (other.state if other else "none"))
	await _wait(3.0)
	_check("they are gone by full daylight", g.werewolves.size() <= 1, str(g.werewolves.size()))
	await _thieves(g)
	await _spells(g)
	# ---------------------------------------------------------------- a new night is ordinary again
	dn.day = 3
	dn.set_phase(5)
	await _wait(1.0)
	_check("no wolves on an ordinary midnight", g.werewolves.size() <= 1, str(g.werewolves.size()))
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)

## 3. thieves: one follows her relic, grabs it, dies for it and drops it again.
func _thieves(g: Node) -> void:
	var pl: CharacterBody3D = g.player
	g.day_night.set_phase(1)
	pl.teleport(g.world.ground_point(g.world.trail[30]) + Vector3(0, 0.2, 0))
	GameState.relics_held = ["pond"]
	GameState.relic_held = true
	g._thief_t = 0.0
	g._update_thieves(0.1)
	await _wait(0.5)
	_check("a thief starts following", g.thieves.size() == 1, str(g.thieves.size()))
	if g.thieves.is_empty(): return
	var t: Node3D = g.thieves[0]
	_check("he keeps his distance", t.distance_to_player() > 20.0, "d=%.1f" % t.distance_to_player())
	# walk up to him: he rushes in and takes it
	pl.teleport(t.global_position + Vector3(1.2, 0.2, 0))
	await _wait(1.2)
	_check("he takes the relic she carries", GameState.relic_stolen == "pond" and GameState.relics_held.is_empty(), GameState.relic_stolen)
	_check("the player is told", g.hud.banner.text.contains("THE RELIC IS TAKEN"), g.hud.banner.text)
	_check("the objective says to hunt him", g.hud.objective.text.contains("A thief has taken"), g.hud.objective.text)
	# cut him down: the relic falls
	t.take_damage(9, pl.global_position)
	await _wait(0.8)
	_check("killing him clears the theft", GameState.relic_stolen == "")
	var loose: Node3D = null
	for r in g.relics:
		if is_instance_valid(r) and String(r.get_meta("site", "")) == "pond": loose = r
	_check("the relic lies where he fell", loose != null)
	if loose:
		pl.teleport(loose.global_position + Vector3(0, 0.2, 1.2))
		await _wait(0.4)
		g.take_relic()
		await _wait(2.0)
		_check("she takes it back", GameState.relics_held == ["pond"] and GameState.relic_held, str(GameState.relics_held))
	GameState.relics_held = []; GameState.relic_held = false; GameState.relic_stolen = ""

## 4. spells: locked until relics come home, the ward throws a wolf back, mending closes her wounds.
func _spells(g: Node) -> void:
	var pl: CharacterBody3D = g.player
	var sp: Node = g.survival.spells
	g.day_night.set_phase(1)
	pl.teleport(g.world.ground_point(g.world.trail[36]) + Vector3(0, 0.2, 0))
	GameState.relics_returned = []
	await _wait(0.3)
	_check("no spells before a relic is home", not sp.unlocked("ward") and not sp.unlocked("mend"))
	var before: int = sp.wards
	sp.cast_ward()
	_check("casting a locked ward does nothing", sp.wards == before)
	GameState.relics_returned = ["tower"]
	_check("the first relic unlocks the ward", sp.unlocked("ward") and not sp.unlocked("mend"))
	# a wolf at her shoulder is thrown back and dazed
	var w: CharacterBody3D = load("res://scripts/werewolf.gd").new()
	w.game = g; w.world = g.world; w.player = pl
	w.position = g.world.ground_point(Vector2(pl.global_position.x, pl.global_position.z - 5.0))
	g.add_child(w)
	g.werewolves.append(w)
	await _wait(0.5)
	var d0: float = w.distance_to_player()
	sp.cast_ward()
	await _wait(0.4)
	_check("the ward throws it back", w.distance_to_player() > d0 + 6.0, "%.1f -> %.1f" % [d0, w.distance_to_player()])
	_check("and leaves it dazed", w._stun > 1.0, "stun=%.1f" % w._stun)
	_check("the charge is spent", sp.wards == before - 1, str(sp.wards))
	g.werewolves.erase(w)
	w.queue_free()
	# mending
	GameState.relics_returned = ["tower", "pond"]
	_check("the second relic unlocks mending", sp.unlocked("mend"))
	GameState.health = 40.0
	sp.cast_mend()
	await _wait(3.6)
	_check("mending closes her wounds", GameState.health > 60.0, "health=%.0f" % GameState.health)
	# charges come back when a relic comes home
	sp.wards = 0; sp.mends = 0
	sp.refill()
	_check("charges come back", sp.wards == sp.WARD_MAX and sp.mends == sp.MEND_MAX)
	GameState.relics_returned = []
