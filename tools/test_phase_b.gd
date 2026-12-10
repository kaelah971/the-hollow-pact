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
func _phase_b_more(g: Node, sv: Node) -> void:	# ---------------------------------------------------------------- 2. tent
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
	# ---------------------------------------------------------------- 3. the trader
	_check("trader camp placed", g.trader != null)
	sv.test_cmd(["toshop"]); await _wait(0.4)
	_check("prompt: talk to the trader", sv.prompt_text.begins_with("E   Talk to the trader"), sv.prompt_text)
	g.day_night.set_phase(4)
	_check("camp is a safe zone at night", g.is_in_safe_zone(g.trader.global_position + Vector3(1.5, 0, 0)))
	_check("the trail itself is not walled off", not g.is_in_safe_zone(g.world.ground_point(g.world.trail[60])))
	g.day_night.set_phase(1)
	_check("he is not on the trail", Vector2(g.trader.global_position.x, g.trader.global_position.z).distance_to(g.world.trail[0]) > 1.0)
	var man: Node3D = g.trader.man
	_check("trader model + idle clip", man != null and g.trader.anim != null and g.trader.anim.get_animation_list().has("idle") and man.find_child("GeneralSkeleton", true, false) != null)
	sv.interact(); await _wait(0.4)
	_check("E opens the shop", sv.shop_ui != null)
	GameState.coins = 200; sv.hud.set_coins(GameState.coins)
	sv.shop_ui._buy_item("bow", 1, Items.SELLS["bow"])
	_check("buy the bow", Inventory.count("bow") == 1 and GameState.coins == 170, "%d coins, %s" % [GameState.coins, Inventory.summary()])
	sv.shop_ui._buy_item("arrow", 10, Items.SELLS["arrow"] * 10)
	_check("buy arrows in bundles", Inventory.count("arrow") == 10 and GameState.coins == 150)
	sv.shop_ui._buy_item("gun", 1, Items.SELLS["gun"])
	_check("buy the rifle (expensive)", Inventory.count("gun") == 1 and GameState.coins == 30, "%d coins" % GameState.coins)
	sv.shop_ui._buy_item("bullet", 5, Items.SELLS["bullet"] * 5)
	_check("buy bullets in bundles", Inventory.count("bullet") == 5 and GameState.coins == 0, "%d coins" % GameState.coins)
	Inventory.add("raw_meat", 2)
	var meat0 := Inventory.count("raw_meat")
	sv.shop_ui._sell_item("raw_meat", Items.BUYS["raw_meat"])
	_check("sell meat", Inventory.count("raw_meat") == meat0 - 1 and GameState.coins == 4, "%d coins" % GameState.coins)
	sv.shop_ui._buy_item("bait", 5, Items.SELLS["bait"] * 5)
	_check("refuses when the coin runs out", Inventory.count("bait") == 0 and GameState.coins == 4)
	sv.shop_ui.close(); await _wait(0.3)
	_check("shop closes", sv.shop_ui == null)
	await _weapons(g, sv)
	await _swamp(g, sv)
	await _fishing(g, sv)
	await _map(g, sv)
	await _marsh(g, sv)
	g.save_progress()

## 4. weapons: the bow (aim, loose, arrow in flight, lands), the rifle (one shot kills, the noise draws the dead),
##    the knife hurting the dead, and the number keys.
func _weapons(g: Node, sv: Node) -> void:
	var pl: CharacterBody3D = g.player
	g.day_night.set_phase(1)
	sv.test_cmd(["trail", "0.62"])
	await _wait(0.4)
	sv.test_cmd(["give", "bow", "1"]); sv.test_cmd(["give", "arrow", "6"])
	sv.test_cmd(["hand", "bow"])
	await _wait(0.2)
	_check("bow in hand", GameState.hand == "bow" and sv.weapons._props["bow"].visible and not sv.weapons._props["gun"].visible)
	_check("ammo in the HUD", sv.hud.coin_box.ammo.begins_with("Arrows"), sv.hud.coin_box.ammo)
	sv.weapons.start_aim()
	await _wait(0.5)
	_check("aim zooms in and shows the crosshair", sv.weapons.aiming and sv.hud.crosshair.visible and pl.spring.spring_length < 2.0,
		"spring=%.2f fov=%.0f" % [pl.spring.spring_length, pl.camera.fov])
	pl.pitch = -0.02
	var a0 := Inventory.count("arrow")
	sv.weapons.fire()
	await _wait(0.08)
	_check("arrow loosed, one arrow spent", Inventory.count("arrow") == a0 - 1 and sv.weapons._arrows.size() == 1,
		"%d arrows, %d in the air" % [Inventory.count("arrow"), sv.weapons._arrows.size()])
	await _wait(3.0)
	_check("the arrow lands and is gone from the air", sv.weapons._arrows.size() == 0)
	sv.weapons.stop_aim()
	await _wait(0.5)
	_check("aim released: crosshair hidden, camera back", not sv.hud.crosshair.visible and pl.spring.spring_length > 2.0)
	# ---- the rifle: one shot drops a zombie, and the noise wakes the rest
	sv.test_cmd(["give", "gun", "1"]); sv.test_cmd(["give", "bullet", "5"])
	sv.test_cmd(["hand", "gun"])
	_check("riffle in hand", GameState.hand == "gun" and sv.weapons._props["gun"].visible)
	sv.test_cmd(["zombie", "5"])
	var z: Node3D = g.zombies[g.zombies.size() - 1]
	sv.test_cmd(["zombie", "30"])
	var far: Node3D = g.zombies[g.zombies.size() - 1]
	# face the near one, level the camera
	var to: Vector3 = z.global_position - pl.global_position
	pl.yaw = atan2(-to.x, -to.z); pl.model.rotation.y = pl.yaw + PI
	pl.pitch = 0.0
	await _wait(0.4)
	var b0 := Inventory.count("bullet")
	sv.weapons.fire()
	await _wait(0.5)
	_check("one rifle shot kills a zombie", z.dead and Inventory.count("bullet") == b0 - 1, "dead=%s bullets=%d" % [str(z.dead), Inventory.count("bullet")])
	_check("the shot is heard: the dead turn towards it", far.state == far.INVESTIGATE, "state=%d" % far.state)
	# ---- the knife hurts the dead too
	sv.test_cmd(["hand", "knife"])
	sv.test_cmd(["zombie", "1.6"])
	var z2: Node3D = g.zombies[g.zombies.size() - 1]
	var to2: Vector3 = z2.global_position - pl.global_position
	pl.yaw = atan2(-to2.x, -to2.z); pl.model.rotation.y = pl.yaw + PI
	await _wait(0.3)
	var hp0: int = z2.hp
	sv.slash()
	await _wait(0.9)
	_check("the knife cuts the dead", z2.hp < hp0, "%d -> %d" % [hp0, z2.hp])
	for zz in g.zombies.duplicate(): zz.queue_free()
	g.zombies.clear()
	# ---- number keys
	sv.test_cmd(["hand", "1"])
	_check("key 1 takes the knife", GameState.hand == "knife")
	sv.test_cmd(["hand", "2"])
	_check("key 2 takes the bow", GameState.hand == "bow")
	sv.test_cmd(["hand", "4"])
	_check("key 4: she has no rod yet, so it stays", GameState.hand == "bow")

## 5. the swamp: standing water, a deep pond, wading slows her, no tent in the water.
func _swamp(g: Node, sv: Node) -> void:
	var w: Node3D = g.world
	var c: Vector2 = w.pond_center()
	var pond := Vector3(c.x, 0, c.y)
	_check("the swamp has a pond in the middle", w.water_depth(pond) > 0.25, "depth=%.2f" % w.water_depth(pond))
	_check("dry ground away from it", w.water_depth(w.ground_point(w.trail[10])) == 0.0)
	_check("the flat around the channel is shallow", w.water_depth(w.ground_point(c + Vector2(22.0, 0))) < 0.4,
		"depth=%.2f" % w.water_depth(w.ground_point(c + Vector2(22.0, 0))))
	_check("the altar is not in the swamp", not w.in_swamp(w.ground_point(w.altar_position())))
	sv.test_cmd(["pos", str(c.x + 0.5), str(c.y + w.pond_radius() + 5.0)])
	await _wait(0.6)
	var depth: float = w.water_depth(g.player.global_position)
	_check("she stands in water near the pond", depth > 0.05, "depth=%.2f" % depth)
	_check("wading slows her", g.player.wade_mult < 0.9, "wade=%.2f" % g.player.wade_mult)
	_check("no tent standing in water", not sv._tent_spot_ok(c))
	_check("the swamp has its own node", g.swamp != null and g.swamp.get_node_or_null("Water") != null)
	g.player.wade_mult = 1.0

## 6. fishing: cast, bite, the tension fight, a fish in the pack, cooked on the fire and sold.
func _fishing(g: Node, sv: Node) -> void:
	sv.test_cmd(["give", "rod", "1"]); sv.test_cmd(["give", "bait", "5"])
	sv.test_cmd(["hand", "4"])
	await _wait(0.2)
	_check("the rod in hand", GameState.hand == "rod" and sv.weapons._props["rod"].visible)
	_check("bait shows in the HUD", sv.hud.coin_box.ammo.begins_with("Bait"), sv.hud.coin_box.ammo)
	var c: Vector2 = g.world.pond_center()
	var stand := Vector2(c.x, c.y + g.world.pond_radius() + 4.0)
	sv.test_cmd(["pos", str(stand.x), str(stand.y)])
	var to := Vector3(c.x - stand.x, 0, c.y - stand.y)
	g.player.yaw = atan2(-to.x, -to.z); g.player.model.rotation.y = g.player.yaw + PI
	g.player.pitch = -0.35
	await _wait(0.5)
	var bait0 := Inventory.count("bait")
	sv.fishing.cast()
	await _wait(0.2)
	_check("cast: one bait spent, the float is in the air", Inventory.count("bait") == bait0 - 1 and sv.fishing.state == sv.fishing.CAST,
		"state=%d" % sv.fishing.state)
	await _wait(1.3)
	_check("the float lands on the water", sv.fishing.state == sv.fishing.WAIT, "state=%d" % sv.fishing.state)
	sv.fishing._t = 99.0
	await _wait(0.3)
	_check("the float dips (a bite)", sv.fishing.state == sv.fishing.BITE, "state=%d" % sv.fishing.state)
	sv.fishing.click(true)
	await _wait(0.2)
	_check("hooked: the fight starts", sv.fishing.state == sv.fishing.FIGHT and sv.fishing._ui.visible)
	for i in 70:
		sv.fishing._holding = sv.fishing._tension < 0.45
		await _wait(0.1)
		if sv.fishing.state != sv.fishing.FIGHT: break
	var fish_n := Inventory.count("perch") + Inventory.count("carp") + Inventory.count("catfish")
	_check("a fish is landed", sv.fishing.state == sv.fishing.LANDED and fish_n == 1, "state=%d fish=%d" % [sv.fishing.state, fish_n])
	# cook it on a fire and take it off
	sv.test_cmd(["trail", "0.7"])
	await _wait(0.3)
	Inventory.add("branch", 4)
	_check("build a fire", sv.build_campfire())
	await _wait(0.2)
	sv.test_cmd(["tofire"]); await _wait(0.3)
	Inventory.remove("raw_meat", Inventory.count("raw_meat"))   # so the fire picks the fish
	sv.test_cmd(["tofire"]); await _wait(0.3)
	sv.interact()      # light it
	await _wait(3.8)
	_check("the fire offers to cook the fish", sv.prompt_text.begins_with("E   Cook the") and not sv.prompt_text.contains("raw meat"), sv.prompt_text)
	sv.interact()      # cook
	await _wait(0.5)
	await _wait(8.0)
	var fire: Node3D = sv.nearest_fire(3.0)
	_check("the fish is cooked on the spit", fire != null and fire.cooked_ready, "ready=%s" % str(fire.cooked_ready if fire else false))
	sv.interact()      # take it off
	await _wait(0.6)
	_check("cooked fish in her pack", Inventory.count("cooked_fish") == 1, Inventory.summary())
	# selling fish to the trader is part of the shop (checked above for meat); just check the price exists
	_check("fish sell to the trader", Items.BUYS.has("perch") and Items.BUYS.has("carp") and Items.BUYS.has("catfish"))

## 7. the map: the swamp is on the parchment, travelling there walks her to the water, and the legend is complete.
func _map(g: Node, sv: Node) -> void:
	g.day_night.set_phase(1)
	sv.test_cmd(["trail", "0.2"])
	await _wait(0.3)
	g.open_map()
	await _wait(0.3)
	_check("the swamp is on the map", g.world_map != null and g.world_map._unlocked("swamp") and not g.world_map.at_swamp)
	_check("the map travels to the swamp", g.world_map.try_travel("swamp"))
	await _wait(5.2)
	_check("she is standing in the swamp", g.world.in_swamp(g.player.global_position), str(g.player.global_position))
	_check("the map closed itself", g.world_map == null)
	_check("the arrival banner shows", g.hud.banner.text == "THE SWAMP", g.hud.banner.text)
	g.open_map(); await _wait(0.4)
	_check("the map marks her in the swamp now", g.world_map.at_swamp)
	g.world_map.close(); await _wait(0.3)
	_check("the legend lists 1-4 and RMB", "1-4" in g.hud.legend.text and "RMB" in g.hud.legend.text, g.hud.legend.text)

## 9. the river and the marsh: water where the channel is, dry banks, dense reeds that read her position,
## and both camera modes.
func _marsh(g: Node, sv: Node) -> void:
	var w: Node3D = g.world
	var m: Node3D = g.swamp
	_check("the marsh is built", m != null and m.get_node_or_null("Water") != null)
	var c: Vector2 = w.pond_center()
	var deep: float = w.water_depth(Vector3(c.x, 0, c.y))
	_check("the river runs deep at the pond", deep > 0.3, "%.2f" % deep)
	var bank: Vector3 = w.ground_point(c + Vector2(0, w.SWAMP_R + 8.0))
	_check("dry ground on the bank", w.water_depth(bank) < 0.05, "%.2f" % w.water_depth(bank))
	# reeds come in a few mesh variants now (different blade shapes), so count the whole family
	var reeds: MultiMeshInstance3D = null
	var reed_total := 0
	for child in m.get_children():
		if not (child is MultiMeshInstance3D) or not String(child.name).begins_with("Reed"): continue
		if String(child.name).begins_with("ReedCards"): continue
		if reeds == null: reeds = child
		reed_total += (child as MultiMeshInstance3D).multimesh.instance_count
	_check("reeds stand in the shallows", reeds != null and reed_total > 2000, str(reed_total))
	_check("cattails too", m.get_node_or_null("Cattails") != null)
	var pl: CharacterBody3D = g.player
	sv.test_cmd(["pos", str(c.x + 5.0), str(c.y + 7.0)])
	await _wait(0.5)
	var pp = reeds.material_override.get_shader_parameter("player_pos")
	_check("the reeds follow her position", pp is Vector3 and (pp as Vector3).distance_to(pl.global_position) < 1.0, str(pp))
	var body: MeshInstance3D = pl.model.find_children("*", "MeshInstance3D", true, false)[0]
	pl.set_camera_mode(true)
	await _wait(0.3)
	_check("first person: at the eye, body hidden, wider lens", pl.spring.spring_length < 0.1 and not body.visible and pl.camera.fov > 74.0,
		"spring=%.1f fov=%.0f" % [pl.spring.spring_length, pl.camera.fov])
	pl.set_camera_mode(false)
	await _wait(0.3)
	_check("back over the shoulder", pl.spring.spring_length > 2.0 and body.visible, "spring=%.1f" % pl.spring.spring_length)
