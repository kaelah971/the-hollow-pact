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
func _phase_b_more(_g: Node, _sv: Node) -> void:
	pass
