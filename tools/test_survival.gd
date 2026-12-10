extends SceneTree
## Phase A survival: backpack (knife, stacking, firewood), forage pickup, pigs + hyenas, knife kill, carry, butcher at
## a campfire, light, cook, eat, hunger/health, hyena bites + safe fire, sitting, save/reload.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var g: Node = current_scene
	var sv: Node = g.survival
	g.day_night.set_phase(1)
	_check("starts with a knife in hand", Inventory.count("knife") == 1 and GameState.hand == "knife")
	# stacks fill to 20 and overflow into the next free slot, wherever that is
	var added := Inventory.add("stick", 25)
	var sticks: Array = GameState.inventory.filter(func(s): return s != null and s["id"] == "stick").map(func(s): return s["n"])
	_check("stacking", added == 25 and sticks == [20, 5], str(sticks))
	Inventory.remove("stick", 25)
	_check("forage scattered", sv._forage.size() > 60, str(sv._forage.size()))
	_check("animals spawned", sv.animals.filter(func(a): return a.kind == "pig").size() == 9 and sv.animals.filter(func(a): return a.kind == "hyena").size() == 5)
	# --- gather
	sv.test_cmd(["toforage"])
	await _wait(0.3)
	_check("prompt: pick up", sv.prompt_text.begins_with("E   Pick up"), sv.prompt_text)
	var before := Inventory.wood_total() + Inventory.count("leaves")
	g._unhandled_input(_key(KEY_E))
	await _wait(1.0)
	_check("picked up one item", Inventory.wood_total() + Inventory.count("leaves") == before + 1, Inventory.summary())
	for i in 4:
		sv.test_cmd(["toforage"]); await _wait(0.2)
		sv.interact(); await _wait(0.8)
	Inventory.add("branch", 3)
	# --- use as firewood away from a fire: converts
	var fw := Inventory.count("firewood")
	sv.use_as_firewood("branch")
	_check("branch -> 2 firewood", Inventory.count("firewood") == fw + 2)
	# --- hunt a pig: sneak attack from behind kills it
	sv.test_cmd(["herd", "12"])
	await _wait(0.3)
	g.player.auto_crouch = true
	await _wait(0.2)
	sv.test_cmd(["behind", "pig"])
	await _wait(0.4)
	sv.slash()
	await _wait(1.0)
	g.player.auto_crouch = false
	var dead: Array = sv.animals.filter(func(a): return a.is_dead())
	_check("knife kills an unaware pig", dead.size() >= 1)
	_check("herd bolts", sv.animals.filter(func(a): return a.kind == "pig" and a.state == a.FLEE).size() >= 1)
	# --- carry
	sv.test_cmd(["tobody"])
	await _wait(0.3)
	_check("prompt: carry", sv.prompt_text.begins_with("E   Carry"), sv.prompt_text)
	sv.interact()
	await _wait(1.0)
	_check("carrying slows her", sv.carrying != null and is_equal_approx(g.player.speed_mult, sv.CARRY_SPEED))
	# --- campfire
	var wood := Inventory.wood_total()
	_check("build campfire", sv.build_campfire() and Inventory.wood_total() == wood - 3 and sv.fires.size() == 1)
	sv.test_cmd(["tofire"])
	await _wait(0.3)
	_check("prompt: butcher at camp", sv.prompt_text.begins_with("E   Butcher"), sv.prompt_text)
	sv.interact()
	await _wait(3.2)
	_check("butchered into 3 raw meat", Inventory.count("raw_meat") == 3 and sv.carrying == null, Inventory.summary())
	_check("prompt: light", sv.prompt_text == "E   Light the fire", sv.prompt_text)
	sv.interact()
	await _wait(3.5)
	var fire: Node = sv.fires[0]
	_check("fire lit and growing", fire.is_burning() and fire.level > 0.2, "level=%.2f" % fire.level)
	_check("fire is a safe zone", g.is_in_safe_zone(fire.global_position + Vector3(2, 0, 0)))
	_check("prompt: cook", sv.prompt_text == "E   Cook the raw meat", sv.prompt_text)
	sv.interact()
	await _wait(fire.COOK_TIME + 0.5)
	_check("meat cooked", fire.cooked_ready)
	sv.interact()
	_check("took cooked meat", Inventory.count("cooked_meat") == 1)
	GameState.health = 50.0; GameState.hunger = 40.0
	sv.eat("cooked_meat")
	_check("eating restores health + hunger", GameState.health >= 70.0 and GameState.hunger >= 80.0)
	fire.fuel = 40.0
	var fuel: float = fire.fuel
	sv.interact()   # add wood
	_check("add wood", fire.fuel > fuel + 50.0, "%.0f -> %.0f" % [fuel, fire.fuel])
	# --- rest
	sv.toggle_sit()
	await _wait(1.3)
	_check("sitting", sv.sitting and g.player.anim_override == "sit_idle")
	_check("by the fire: heals fast, time faster", sv.resting_by_fire() and g.day_night.speed == 3.0)
	var h0 := GameState.health
	await _wait(2.0)
	_check("heals while resting", GameState.health > h0 + 1.0, "%.1f -> %.1f" % [h0, GameState.health])
	sv.toggle_sit()
	await _wait(1.0)
	_check("stands up", not sv.sitting and g.player.controls_enabled and g.day_night.speed == 1.0)
	# --- hunger drains
	var hg := GameState.hunger
	await _wait(2.0)
	_check("hunger drains", GameState.hunger < hg)
	# --- hyena pack away from the fire, at night
	g.day_night.set_phase(4)
	var away: Vector3 = fire.global_position + Vector3(0, 0, 0)
	for o in [Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30)]:
		var p: Vector2 = Vector2(away.x, away.z) + o
		if not g.world.obstacles.is_blocked(p, 1.5):
			g.player.teleport(g.world.ground_point(p) + Vector3(0, 0.2, 0)); break
	GameState.health = 100.0
	sv.test_cmd(["pack", "14"])
	await _wait(0.2)
	for a in sv.animals: if a.kind == "hyena": a._attack_cd = 0.5
	await _wait(9.0)
	var circling: int = sv.animals.filter(func(a): return a.kind == "hyena" and a.state in [a.CIRCLE, a.DART, a.RETREAT]).size()
	_check("hyenas circle and attack at night", circling >= 2 and GameState.health < 100.0, "circling=%d health=%.0f" % [circling, GameState.health])
	# fight back: kill one -> the pack breaks
	var hy: Node = sv.animals.filter(func(a): return a.kind == "hyena" and not a.is_dead() and a.state != a.FLEE)[0]
	hy.take_damage(3, g.player.global_position)
	await _wait(0.3)
	_check("pack breaks when one dies", sv.animals.filter(func(a): return a.kind == "hyena" and not a.is_dead() and a.group_id == hy.group_id and a.state == a.FLEE).size() >= 1)
	# --- hyenas keep out of fire light
	# --- save + reload
	Inventory.add("stick", 2)
	var inv := Inventory.summary()
	g.save_progress()
	var hp := GameState.health
	GameState.reset()
	GameState.load_save()
	_check("save keeps inventory", Inventory.summary() == inv, Inventory.summary())
	_check("save keeps health + fire", absf(GameState.health - hp) < 0.5 and GameState.campfires.size() == 1)
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var g2: Node = current_scene
	_check("reload: campfire restored and burning", g2.survival.fires.size() == 1 and g2.survival.fires[0].is_burning())
	GameState.clear()
	print("RESULT: %d failure(s)" % fails)
	quit(fails)

func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true
	return e
