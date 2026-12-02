extends SceneTree
## Phase B: money (chests, bodies, hides), tents, the trader, weapons, the swamp, fishing, save/reload.
var fails := 0
func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout
func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	return e

func _init() -> void:
	GameState.clear(); GameState.reset(); GameState.intro_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var g: Node = current_scene
	var sv: Node = g.survival
	g.day_night.set_phase(1)
	# ---------------------------------------------------------------- 1. money
	_check("loot spots placed", sv.loot.spots.size() >= 6, str(sv.loot.spots.size()))
	sv.test_cmd(["toloot"])
	await _wait(0.3)
	_check("prompt: search", sv.prompt_text.begins_with("E   Search"), sv.prompt_text)
	var c0: int = GameState.coins
	sv.interact()
	await _wait(1.8)
	_check("searching gives coins", GameState.coins > c0, "%d -> %d" % [c0, GameState.coins])
	_check("searched spot stays searched", GameState.looted.size() == 1 and sv.loot.nearest(2.5).is_empty())
	sv.test_cmd(["carrynow"])
	sv.build_campfire() if Inventory.wood_total() >= 3 else (Inventory.add("branch", 3) and sv.build_campfire())
	sv.test_cmd(["tofire"]); await _wait(0.3)
	sv.interact(); await _wait(3.2)
	_check("butchering gives a hide", Inventory.count("hide") == 1, Inventory.summary())
	await _phase_b_more(g, sv)
	# ---------------------------------------------------------------- save + reload
	g.save_progress()
	var want := {"coins": GameState.coins, "looted": GameState.looted.size(), "inv": Inventory.summary(), "tent": GameState.tent.duplicate()}
	GameState.reset()
	_check("reload", GameState.load_save())
	_check("coins + searched spots persist", GameState.coins == want["coins"] and GameState.looted.size() == want["looted"])
	_check("inventory persists", Inventory.summary() == want["inv"], Inventory.summary())
	_check("tent persists", GameState.tent == want["tent"], str(GameState.tent))
	print("RESULT %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(fails)

## Later steps add their checks here.
func _phase_b_more(g: Node, sv: Node) -> void:
	# ---------------------------------------------------------------- 2. tent
	sv.test_cmd(["toloot"]); await _wait(0.2)
	Inventory.add("branch", 6); Inventory.add("leaves", 8)
	_check("tent materials", sv.can_build_tent())
	var built: bool = sv.build_tent()
	_check("build tent", built and sv.tent != null and not GameState.tent.is_empty())
	_check("only one tent", not sv.build_tent())
	await _wait(1.5)
	_check("tent rises in stages", sv.tent.stage > 0.5 and sv.tent.stage < 3.0, "stage=%.2f" % sv.tent.stage)
	await _wait(3.5)
	_check("tent stands", sv.tent.stage >= 3.0 and not sv.action_busy)
	_check("tent is a safe zone", g.is_in_safe_zone(sv.tent.global_position + Vector3(2, 0, 0)))
	sv.test_cmd(["totent"]); await _wait(0.3)
	_check("prompt: sleep", sv.prompt_text.begins_with("E   Sleep in the tent"), sv.prompt_text)
	GameState.health = 40.0
	g.day_night.set_phase(4)
	sv.interact()
	await _wait(5.5)
	_check("slept until dawn, healed", g.day_night.phase == 0 and GameState.health >= 99.0, "phase=%d health=%.0f" % [g.day_night.phase, GameState.health])
	_check("tent is the respawn point", GameState.respawn_tent and g.respawn_point().distance_to(sv.tent.bed_point()) < 0.5)
	sv.test_cmd(["totent", "front"]); await _wait(0.3)
	_check("prompt: move tent", sv.prompt_text.begins_with("E   Move tent"), sv.prompt_text)
	var b0 := Inventory.count("branch")
	sv.interact(); await _wait(2.5)
	_check("packed: tent gone, materials back", sv.tent == null and GameState.tent.is_empty() and Inventory.count("branch") == b0 + 5, Inventory.summary())
	Inventory.add("branch", 1); Inventory.add("leaves", 2)
	sv.test_cmd(["toloot"]); await _wait(0.2)
	_check("rebuild after packing", sv.build_tent())
	await _wait(4.8)
