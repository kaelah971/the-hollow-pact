extends Node3D
## Money in the world: ruined chests and fallen travellers with a few coins on them. Fixed spots per area
## (seeded off the trail / lanterns); once searched they stay searched (GameState.looted, saved).

const REACH := 1.9
var game: Node
var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var survival: Node
var spots: Array = []      # {"id", "kind": "chest"|"body", "pos": Vector3, "yaw", "coins", "node", "lid"}

static var _mats := {}

func _ready() -> void:
	_place()

static func _mat(key: String, col: Color, rough := 0.9) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough
		_mats[key] = m
	return _mats[key]

func _place() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4242 + game.area_id.length()
	var cands: Array = []   # Vector2 spots near lanterns, off the path
	for ls in world.lantern_spots():
		cands.append(ls[0])
	var plan: Array = []
	if game.area_id == "forest":
		plan = [["chest", 9], ["body", 6], ["chest", 7], ["body", 5], ["chest", 12], ["body", 8], ["chest", 6]]
	else:
		plan = [["chest", 14], ["body", 7], ["chest", 10]]
	var k := 0
	for i in range(1, cands.size(), maxi(1, cands.size() / maxi(plan.size(), 1))):
		if k >= plan.size(): break
		var base: Vector2 = cands[i]
		for t in 24:
			var a := rng.randf() * TAU
			var p := base + Vector2(cos(a), sin(a)) * rng.randf_range(5.0, 9.0)
			if world.obstacles.is_blocked(p, 1.0): continue
			if absf(p.x) > world.HALF - 4 or absf(p.y) > world.HALF - 4: continue
			_add(plan[k][0], "%s:%s:%d" % [game.area_id, plan[k][0], k], world.ground_point(p), rng.randf() * TAU, plan[k][1])
			k += 1
			break
	print("[loot] %d spots (%d searched)" % [spots.size(), spots.filter(func(s): return GameState.looted.has(s["id"])).size()])

func _add(kind: String, id: String, pos: Vector3, yaw: float, coins: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos
	n.rotation.y = yaw
	var sp := {"id": id, "kind": kind, "pos": pos, "yaw": yaw, "coins": coins, "node": n, "lid": null}
	var done := GameState.looted.has(id)
	if kind == "chest":
		var wood := _mat("chest", Color(0.3, 0.2, 0.12))
		var iron := _mat("iron", Color(0.22, 0.22, 0.24), 0.6)
		var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.9, 0.48, 0.55)
		box.mesh = bm; box.material_override = wood; box.position.y = 0.2; box.rotation.z = 0.06
		n.add_child(box)
		for x in [-0.36, 0.36]:
			var band := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.06, 0.5, 0.57)
			band.mesh = bb; band.material_override = iron; band.position = Vector3(x, 0.2, 0); band.rotation.z = 0.06
			n.add_child(band)
		var hinge := Node3D.new(); hinge.position = Vector3(0, 0.44, -0.27); n.add_child(hinge)
		var lid := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(0.92, 0.12, 0.57)
		lid.mesh = lm; lid.material_override = wood; lid.position = Vector3(0, 0.06, 0.27)
		hinge.add_child(lid)
		hinge.rotation.x = -1.9 if done else -0.08
		sp["lid"] = hinge
		var coin := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.18; cm.bottom_radius = 0.2; cm.height = 0.06; cm.radial_segments = 8
		coin.mesh = cm; coin.material_override = _mat("gold", Color(0.85, 0.66, 0.25), 0.4); coin.position.y = 0.42
		coin.name = "Gold"; coin.visible = not done
		n.add_child(coin)
	else:
		# a fallen traveller: a cloaked shape face-down, a skull, a satchel
		var cloak := MeshInstance3D.new(); var cap: CapsuleMesh = CapsuleMesh.new(); cap.radius = 0.24; cap.height = 1.55; cap.radial_segments = 8; cap.rings = 3
		cloak.mesh = cap; cloak.material_override = _mat("cloak", Color(0.17, 0.15, 0.13))
		cloak.rotation = Vector3(0, 0, PI * 0.5); cloak.position.y = 0.14; cloak.scale = Vector3(1, 1, 0.65)
		n.add_child(cloak)
		var skull := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.11; sm.height = 0.22; sm.radial_segments = 8; sm.rings = 4
		skull.mesh = sm; skull.material_override = _mat("bone", Color(0.7, 0.66, 0.56)); skull.position = Vector3(0.88, 0.1, 0.05)
		n.add_child(skull)
		var bag := MeshInstance3D.new(); var bgm := BoxMesh.new(); bgm.size = Vector3(0.3, 0.14, 0.22)
		bag.mesh = bgm; bag.material_override = _mat("satchel", Color(0.36, 0.25, 0.15)); bag.position = Vector3(-0.3, 0.07, 0.45)
		bag.rotation.y = 0.5; bag.name = "Gold"; bag.visible = not done
		n.add_child(bag)
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new(); body.collision_layer = Layers.LOW; body.collision_mask = 0
	var cs := CollisionShape3D.new(); var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(0.9, 0.5, 0.55) if kind == "chest" else Vector3(1.6, 0.25, 0.5)
	cs.shape = sh; cs.position.y = sh.size.y * 0.5
	body.add_child(cs); n.add_child(body)
	spots.append(sp)

func nearest(max_d: float) -> Dictionary:
	var best := {}
	var bd := max_d
	var pp := player.global_position
	for s in spots:
		if GameState.looted.has(s["id"]): continue
		var q: Vector3 = s["pos"]
		var d := Vector2(pp.x - q.x, pp.z - q.z).length()
		if d < bd: bd = d; best = s
	return best

## [prompt, Callable] for survival's E handling.
func interaction() -> Array:
	var s := nearest(REACH)
	if s.is_empty(): return ["", Callable()]
	return ["E   Search the chest" if s["kind"] == "chest" else "E   Search the fallen traveller", search.bind(s)]

func search(s: Dictionary) -> void:
	survival.action_busy = true
	player.speed_mult = 0.0
	survival._face(s["pos"])
	player.play_override("kneel", 1.6)
	if s["lid"]: create_tween().tween_property(s["lid"], "rotation:x", -1.9, 0.7).set_delay(0.3)
	game.event("searching " + s["kind"])
	await get_tree().create_timer(1.4).timeout
	GameState.looted.append(s["id"])
	add_coins(s["coins"])
	var g: Node3D = s["node"].get_node_or_null("Gold")
	if g: g.visible = false
	player.clear_override()
	player.speed_mult = survival._carry_mult()
	survival.action_busy = false
	game.save_progress()

func add_coins(n: int) -> void:
	GameState.coins += n
	hud.popup("+%d coins" % n, Color(1.0, 0.85, 0.4))
	hud.set_coins(GameState.coins)
	game.event("coins +%d" % n)
