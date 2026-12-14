extends Node3D
## Living in the forest: health and hunger, forage (sticks, branches, withered leaves that grow back), bush pigs and
## hyena packs, the knife (LMB), carrying a kill (E) and butchering it at camp (E), campfires (build from the backpack,
## E to light, add wood, cook raw meat), sitting (X), the backpack (Tab / I) and the hand item. One per area scene,
## created by game.gd. Inventory, stats and campfires live in GameState and are saved with the game.

const AnimalScript := preload("res://scripts/animal.gd")
const CampfireScript := preload("res://scripts/campfire.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")
const LootScript := preload("res://scripts/loot.gd")
const ShopUI := preload("res://scripts/shop_ui.gd")
const TentScript := preload("res://scripts/tent.gd")
const WeaponsScript := preload("res://scripts/weapons.gd")
const ZombieScript := preload("res://scripts/zombie.gd")
const FishingScript := preload("res://scripts/fishing.gd")
const SpellsScript := preload("res://scripts/spells.gd")
const TENT_BRANCHES := 6
const TENT_LEAVES := 8

const REACH := 1.7               # E range for forage, drops and bodies
const FIRE_REACH := 2.6
const CAMP_RANGE := 4.0           # "at camp": butcher here
const FORAGE_COUNT := 90
const FORAGE_RESPAWN := 240.0
const ANIMAL_RESPAWN := 200.0
const HUNGER_DRAIN := 100.0 / 840.0   # full -> empty in ~14 minutes
const CARRY_SPEED := 0.62
const SLASH_RANGE := 2.7      # a greatsword reaches past a wolf's snap
const FIRE_REAL_LIGHT := false    # an omni light costs a pass per lit object on the web: glow pool + warm fill instead

var game: Node
var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var forage_on := false
var fires: Array = []
var animals: Array = []
var groups: Array = []            # {"kind", "home": Vector3, "size": int, "respawn": float}
var drops: Array = []             # [{"id", "n", "node"}]
var carrying: Node3D = null
var sitting := false
var prompt_text := ""
var inventory_ui: CanvasLayer
var shop_ui: CanvasLayer
var weapons: Node3D
var fishing: Node3D
var spells: Node3D
var action_busy := false          # a pickup / slash / light / butcher animation holds her
var loot: Node3D
var tent: Node3D

var _forage: Array = []           # {"id", "pos": Vector3, "xf": Transform3D, "mm": MultiMesh, "i": int, "t": float}
var _mm := {}                     # id -> MultiMesh
var _slash_cd := 0.0
var _sit_phase := ""
var _starve_note := 0.0
var _knife: Node3D
var _sword_hand: BoneAttachment3D
var _scabbard: Node3D
var _blade_vfx := {}               # {"root", "mat", "embers"} from CombatVFX.attach_blade_flames
var _flame_level := 0.0
# the draw: real AnimationPlayer clip (draw_sword / sheathe_sword) where her right arm visibly reaches up
# behind her shoulder, grabs the hilt, and pulls the blade clear of the back-harness scabbard
var _draw_t := -1.0
var _draw_stage := 0
var _reach_done := false
var _sheathing := false
var _sword_drawn := false
var _manual_drawn := false
var _sword_stance := "forward"   # "forward" (guard/ref-video carry) or "drag" (Viking low floor-drag)
var _drag_spark_t := 0.0
var _combo_step := 0             # 0..2 for 3-hit LMB combo (slash_1 -> slash_2 -> slash_3)
var _combo_window := 0.0
var _sheathe_idle_t := -1.0
const DRAW_TIME := 0.85
const AUTO_SHEATHE_DELAY := 6.5
const GRIP_LOCAL_POS := Vector3(0.002, 0.078, 0.010)
const GRIP_LOCAL_ROT := Vector3(0.0, 0.0, deg_to_rad(107.0))
var _sword_back: BoneAttachment3D
var _time_speed_set := false
var _respawn_t := 0.0
var _cook_note := false

static var _meshes := {}

func _ready() -> void:
	process_priority = 100   # our posed bones must land after the AnimationPlayer's
	var t0 := Time.get_ticks_msec()
	forage_on = "trail" in world
	_build_knife()
	_restore_fires()
	if forage_on:
		_build_forage()
		_spawn_groups()
	loot = LootScript.new(); loot.name = "Loot"
	loot.game = game; loot.world = world; loot.player = player; loot.hud = hud; loot.survival = self
	add_child(loot)
	hud.set_coins(GameState.coins)
	_restore_tent()
	weapons = WeaponsScript.new()
	weapons.name = "Weapons"
	weapons.game = game; weapons.world = world; weapons.player = player; weapons.hud = hud; weapons.survival = self
	add_child(weapons)
	fishing = FishingScript.new()
	fishing.name = "Fishing"
	fishing.game = game; fishing.world = world; fishing.player = player; fishing.survival = self; fishing.hud = hud; fishing.weapons = weapons
	add_child(fishing)
	spells = SpellsScript.new()
	spells.name = "Spells"
	spells.game = game; spells.world = world; spells.player = player; spells.survival = self; spells.hud = hud
	add_child(spells)
	_update_knife()
	print("[survival] ready in %d ms" % (Time.get_ticks_msec() - t0))

# =====================================================================================================  forage
static func forage_mesh(id: String) -> Mesh:
	if _meshes.has(id): return _meshes[id]
	var mesh: Mesh
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.36, 0.25, 0.15); wood.roughness = 1.0
	match id:
		"stick":
			var c := CylinderMesh.new(); c.top_radius = 0.018; c.bottom_radius = 0.025; c.height = 0.7; c.radial_segments = 5; c.rings = 1
			c.material = wood
			mesh = _laid(c, 0.025)
		"branch":
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var c := CylinderMesh.new(); c.top_radius = 0.03; c.bottom_radius = 0.05; c.height = 1.3; c.radial_segments = 6; c.rings = 1
			var t := CylinderMesh.new(); t.top_radius = 0.012; t.bottom_radius = 0.025; t.height = 0.5; t.radial_segments = 5; t.rings = 1
			st.append_from(_am(c), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.05, 0)))
			st.append_from(_am(t), 0, Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.12, 0.05, 0.25)))
			st.append_from(_am(t), 0, Transform3D(Basis(Vector3.UP, -0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.1, 0.05, -0.2)))
			st.set_material(wood)
			mesh = st.commit()
		"leaves":
			var s := SphereMesh.new(); s.radius = 0.28; s.height = 0.14; s.radial_segments = 8; s.rings = 3
			var m := StandardMaterial3D.new(); m.albedo_color = Color(0.45, 0.3, 0.12); m.roughness = 1.0
			s.material = m
			mesh = s
		_:
			var b := BoxMesh.new(); b.size = Vector3(0.22, 0.1, 0.16)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.7, 0.2, 0.2) if id == "raw_meat" else (Color(0.45, 0.25, 0.1) if id == "cooked_meat" else Color(0.5, 0.5, 0.5))
			b.material = m
			mesh = b
	_meshes[id] = mesh
	return mesh

static func _am(p: PrimitiveMesh) -> ArrayMesh:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p.get_mesh_arrays())
	return m

static func _laid(c: PrimitiveMesh, y: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_am(c), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0)))
	st.set_material(c.material)
	return st.commit()

## Sticks, branches and withered leaves scattered beside the trail and in the clearing (seeded), one MultiMesh per kind.
func _build_forage() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var tr: PackedVector2Array = world.trail
	var spots: Array = []
	var tries := 0
	while spots.size() < FORAGE_COUNT and tries < 2000:
		tries += 1
		var i := rng.randi_range(2, tr.size() - 3)
		var fwd := (tr[i + 1] - tr[i - 1]).normalized()
		var side := Vector2(-fwd.y, fwd.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p := tr[i] + side * rng.randf_range(2.2, 16.0) + fwd * rng.randf_range(-2.0, 2.0)
		if world.obstacles.is_blocked(p, 0.6) or absf(p.x) > world.HALF - 3 or absf(p.y) > world.HALF - 3: continue
		var r := rng.randf()
		var id := "stick" if r < 0.45 else ("branch" if r < 0.75 else "leaves")
		spots.append([id, p, rng.randf() * TAU])
	var by_id := {"stick": [], "branch": [], "leaves": []}
	for s in spots: by_id[s[0]].append(s)
	for id in by_id:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = forage_mesh(id)
		mm.instance_count = by_id[id].size()
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Forage_" + id
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mm[id] = mm
		for k in by_id[id].size():
			var s: Array = by_id[id][k]
			var gp: Vector3 = world.ground_point(s[1])
			var xf := Transform3D(Basis(Vector3.UP, s[2]), gp)
			mm.set_instance_transform(k, xf)
			_forage.append({"id": id, "pos": gp, "xf": xf, "mm": mm, "i": k, "t": 0.0})
	print("[survival] forage: %d" % _forage.size())

func _nearest_forage(max_d: float) -> Dictionary:
	var best := {}
	var bd := max_d
	var pp := player.global_position
	for f in _forage:
		if f["t"] > 0.0: continue
		var d := Vector2(pp.x - f["pos"].x, pp.z - f["pos"].z).length()
		if d < bd: bd = d; best = f
	return best

func _update_forage(delta: float) -> void:
	for f in _forage:
		if f["t"] <= 0.0: continue
		f["t"] -= delta
		if f["t"] <= 0.0:
			var pp := player.global_position
			if Vector2(pp.x - f["pos"].x, pp.z - f["pos"].z).length() < 20.0:
				f["t"] = 10.0     # grow back out of sight
			else:
				f["mm"].set_instance_transform(f["i"], f["xf"])

func _pick_forage(f: Dictionary) -> void:
	if Inventory.add(f["id"], 1) == 0:
		hud.popup("Backpack full", Color(1.0, 0.6, 0.5))
		return
	await _crouch_pick(f["pos"])
	f["t"] = FORAGE_RESPAWN
	f["mm"].set_instance_transform(f["i"], Transform3D(Basis.from_scale(Vector3.ZERO), f["pos"]))
	hud.popup("+1 " + Items.item_name(f["id"]).to_lower())
	game.event("picked " + f["id"])

## The short crouch-and-pick: she faces the item, bends down (pickup clip, sped up), and stands back up.
func _crouch_pick(at: Vector3) -> void:
	action_busy = true
	_face(at)
	player.speed_mult = 0.0
	player.play_override("pickup", 2.0)
	await get_tree().create_timer(0.62).timeout
	player.clear_override()
	player.speed_mult = _carry_mult()
	action_busy = false

func _face(at: Vector3) -> void:
	var to := at - player.global_position
	if Vector2(to.x, to.z).length() > 0.05:
		player.model.rotation.y = atan2(to.x, to.z)

# =====================================================================================================  drops
func drop_item(id: String, n := 1) -> void:
	var k := Inventory.remove(id, n)
	if k == 0: return
	var mi := MeshInstance3D.new()
	mi.mesh = forage_mesh(id)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var fwd: Vector3 = player.model.global_transform.basis.z; fwd.y = 0
	var p: Vector3 = player.global_position + fwd.normalized() * 0.7
	mi.global_position = world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.03, 0)
	mi.rotation.y = randf() * TAU
	drops.append({"id": id, "n": k, "node": mi})
	hud.popup("Dropped %s" % Items.item_name(id).to_lower(), Color(0.8, 0.8, 0.8))
	_update_knife()

## An item that ends up in the world for her to pick up again (a spent arrow that stuck in the ground).
func add_world_drop(id: String, node: Node3D) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.append({"id": id, "n": 1, "node": node})

func _nearest_drop(max_d: float) -> Dictionary:
	var best := {}
	var bd := max_d
	var pp := player.global_position
	for d in drops:
		var q: Vector3 = d["node"].global_position
		var dd := Vector2(pp.x - q.x, pp.z - q.z).length()
		if dd < bd: bd = dd; best = d
	return best

func _pick_drop(d: Dictionary) -> void:
	var got := Inventory.add(d["id"], d["n"])
	if got == 0:
		hud.popup("Backpack full", Color(1.0, 0.6, 0.5)); return
	await _crouch_pick(d["node"].global_position)
	d["n"] -= got
	hud.popup("+%d %s" % [got, Items.item_name(d["id"]).to_lower()])
	if d["n"] <= 0:
		d["node"].queue_free()
		drops.erase(d)

# =====================================================================================================  animals
## Herd and pack homes: deterministic spots 14-30 m off the trail (pigs: 3 herds, hyenas: 2 packs).
func _spawn_groups() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 919
	var tr: PackedVector2Array = world.trail
	var plan := [["pig", 3, 0.18], ["pig", 2, 0.4], ["pig", 4, 0.62], ["hyena", 3, 0.5], ["hyena", 2, 0.82]]
	for g in plan:
		var i := clampi(int(tr.size() * g[2]), 2, tr.size() - 3)
		var fwd := (tr[i + 1] - tr[i - 1]).normalized()
		var home := tr[i]
		for k in 20:
			var side := Vector2(-fwd.y, fwd.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := tr[i] + side * rng.randf_range(14.0, 30.0)
			if not world.obstacles.is_blocked(p, 1.5) and absf(p.x) < world.HALF - 8 and absf(p.y) < world.HALF - 8:
				home = p; break
		groups.append({"kind": g[0], "home": world.ground_point(home), "size": g[1], "respawn": 0.0})
	for gi in groups.size():
		for k in groups[gi]["size"]: _spawn_animal(gi, k)
	print("[survival] animals: %d in %d groups" % [animals.size(), groups.size()])

func _spawn_animal(gi: int, k: int) -> Node3D:
	var g: Dictionary = groups[gi]
	var a: CharacterBody3D = AnimalScript.new()
	a.kind = g["kind"]
	a.game = game; a.world = world; a.player = player; a.survival = self
	a.group_id = gi; a.pack_index = k
	var p: Vector3 = g["home"]
	for t in 10:
		var o := Vector2(randf_range(-3.5, 3.5), randf_range(-3.5, 3.5))
		if not world.obstacles.is_blocked(Vector2(p.x, p.z) + o, 0.6):
			p = world.ground_point(Vector2(p.x, p.z) + o); break
	a.position = p + Vector3(0, 0.15, 0)
	a.rotation.y = randf() * TAU
	add_child(a)
	a.home = g["home"]
	a.bite.connect(_on_bite.bind(a))
	a.alarmed.connect(_on_alarmed.bind(a))
	a.died.connect(_on_animal_died.bind(a))
	animals.append(a)
	return a

func _on_alarmed(a: Node3D) -> void:
	if a.kind != "pig": return
	for o in animals:
		if o != a and o.group_id == a.group_id and o.kind == "pig" and not o.is_dead() and o.state in [o.WANDER, o.GRAZE]:
			o.flee_with(player.global_position, randf_range(5.0, 7.0))

func _on_animal_died(a: Node3D) -> void:

	# behaviour first. The HUD's popup animates, and if that tween cannot start it used to abort this
	# handler - so the herd never bolted and the pack never broke on a kill.
	if a.kind == "hyena":
		_break_pack(a.group_id, player.global_position)   # losing one breaks the pack
	else:
		# a death scatters the whole herd, not only the pigs that happened to be grazing: one greatsword
		# blow can drop several at once, and the survivors still bolt
		for o in animals:
			if o == a or o.kind != "pig" or o.is_dead() or o.state == o.FLEE: continue
			if o.global_position.distance_to(a.global_position) < 60.0:
				o.flee_with(player.global_position, randf_range(5.0, 7.0))
	if groups.has(a.group_id):
		groups[a.group_id]["respawn"] = ANIMAL_RESPAWN
	game.event("killed " + a.kind)
	if hud and hud.is_inside_tree():
		hud.popup("The %s is dead" % a.display_name(), Color(0.95, 0.85, 0.6))

var _pack_hits := {}
## Pack morale: three knife wounds (or a death) and the whole pack breaks and runs.
func pack_hurt(gi: int, from: Vector3) -> void:
	_pack_hits[gi] = int(_pack_hits.get(gi, 0)) + 1
	if _pack_hits[gi] >= 3: _break_pack(gi, from)

func _break_pack(gi: int, from: Vector3) -> void:
	_pack_hits[gi] = 0
	var any := false
	for o in animals:
		if o.group_id == gi and not o.is_dead() and o.state != o.FLEE:
			o._flee_from(from, 40.0); any = true
	if any:
		hud.popup("The pack breaks and runs", Color(0.95, 0.85, 0.6))
		game.event("pack breaks")

## Only one hyena of a pack darts at a time.
func pack_can_dart(gi: int) -> bool:
	for o in animals:
		if o.group_id == gi and o.state == o.DART: return false
	return true

func _on_bite(dmg: float, a: Node3D) -> void:
	if game.busy: return
	hud.flash_hit()
	player.take_hit(a.global_position)
	game.event("bitten")
	if sitting: _stand_now()
	damage(dmg)

func damage(dmg: float) -> void:
	GameState.health = maxf(GameState.health - dmg, 0.0)
	if GameState.health <= 0.0 and not game.busy:
		_drop_carried()
		game.knock_down("YOU COLLAPSED")

## Called by game.gd after a knock-down respawn.
func on_respawn() -> void:
	GameState.health = maxf(GameState.health, 60.0)
	GameState.hunger = maxf(GameState.hunger, 35.0)
	_stand_now()
	for a in animals:
		if a.kind == "hyena" and not a.is_dead() and not a.carried:
			a.state = a.WANDER; a._target = a.home

func _update_animals(delta: float) -> void:
	_respawn_t -= delta
	if _respawn_t > 0.0: return
	_respawn_t = 1.0
	var pp := player.global_position
	for a in animals.duplicate():
		if not is_instance_valid(a):
			animals.erase(a); continue
		# bodies left lying out of sight rot away
		if a.is_dead() and not a.carried and a._dead_t > 0.0 and a.distance_to_player() > 45.0:
			a._dead_t += 1.0
			if a._dead_t > 300.0: animals.erase(a); a.queue_free()
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		if g["respawn"] <= 0.0: continue
		g["respawn"] -= 1.0
		if g["respawn"] > 0.0: continue
		var h: Vector3 = g["home"]
		if Vector2(pp.x - h.x, pp.z - h.z).length() < 50.0:
			g["respawn"] = 20.0; continue
		var alive := 0
		for a in animals:
			if a.group_id == gi and not a.is_dead(): alive += 1
		for k in range(alive, g["size"]): _spawn_animal(gi, k)

func _nearest_body(max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for a in animals:
		if a.is_dead() and not a.carried and is_instance_valid(a):
			var d: float = a.distance_to_player()
			if d < bd: bd = d; best = a
	return best

# =====================================================================================================  sword
## A greatsword rather than a knife: long enough to reach past a wolf's snap, heavy enough that a swing is a
## commitment. Built from a diamond-section blade so it catches the light down its fuller.
func _build_knife() -> void:
	var skel: Skeleton3D = player.model.find_child("GeneralSkeleton", true, false)
	_sword_hand = BoneAttachment3D.new(); _sword_hand.bone_name = "RightHand"
	skel.add_child(_sword_hand)
	_sword_back = BoneAttachment3D.new()
	for bn in ["UpperChest", "Chest", "Spine2", "Spine1", "Spine", "Hips"]:
		if skel.find_bone(bn) >= 0:
			_sword_back.bone_name = bn
			break
	skel.add_child(_sword_back)
	_knife = Node3D.new()
	_sword_back.add_child(_knife)

	# Custom Meshy Viking broadsword (from reference photo): authored vertical along Y (pommel UP, blade DOWN).
	# Scaled to 1.06m with the ribbed leather grip centered at origin (y=+0.625 * 0.56 = 0.35 -> offset -0.35)
	# so her closed palm wraps snugly around the leather grip with zero floating.
	var mesh: Mesh = load("res://assets/weapons/sword_mesh.res")
	if mesh != null:
		var blade := MeshInstance3D.new()
		blade.mesh = mesh
		blade.scale = Vector3.ONE * 0.56
		blade.rotation = Vector3.ZERO
		blade.position = Vector3(0.0, -0.35, 0.0)
		_knife.add_child(blade)
	else:
		_fallback_blade()

	_blade_vfx = CombatVFX.attach_blade_flames(_knife)
	_build_harness(_sword_back)
	_place_sheathed()
	for gi in _knife.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(gi as GeometryInstance3D).layers = 1 | 2

## A plain blade, used only if the Meshy mesh is missing.
func _fallback_blade() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.66, 0.68, 0.72); steel.metallic = 0.75; steel.roughness = 0.28
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.07, 1.0, 0.02)
	blade.mesh = bm
	blade.material_override = steel
	blade.position = Vector3(0.0, 0.7, 0.0)
	_knife.add_child(blade)

func _update_knife() -> void:
	var show_sword := GameState.hand == "knife" and carrying == null
	if _knife: _knife.visible = show_sword
	if not show_sword:
		if _sword_drawn:
			_place_sheathed()
			_set_blade_flames(0.0, false)
		player.sword_stance = ""
	else:
		player.sword_stance = _sword_stance if _sword_drawn else ""
	hud.set_hand(GameState.hand)
	if weapons: weapons.sync_hand()

## LMB: 3-hit sword slash combo (matching reference video: wide right->left cleave -> fast reverse backhand
## -> heavy overhead finisher). If sheathed on her back, she visibly draws it over her shoulder first!
func slash() -> void:
	if action_busy or sitting or carrying or game.busy or _slash_cd > 0.0 or not player.controls_enabled: return
	if GameState.hand != "knife":
		if Items.DEFS.get(GameState.hand, {}).get("eat", false): eat(GameState.hand)
		return
	if _draw_t >= 0.0: return
	var step := _combo_step if _combo_window > 0.0 else 0
	_combo_step = (step + 1) % 3
	var clips := ["slash_1", "slash_2", "slash_3"]
	var tilts := [-14.0, 22.0, -72.0]
	var step_speeds := [3.2, 3.6, 4.0]
	var dmg_bonus := 1 if step == 2 else 0
	await _execute_sword_strike(clips[step], tilts[step], step_speeds[step], 0.16, 0.50 if step < 2 else 0.64, dmg_bonus, false)
	_combo_window = 1.15 if step < 2 else 0.0

## RMB (when sword is equipped): Heavy Lunging Dash-Slash (matching reference video's RMB heavy dash while running).
func heavy_dash_slash() -> void:
	if action_busy or sitting or carrying or game.busy or _slash_cd > 0.0 or not player.controls_enabled: return
	if GameState.hand != "knife" or _draw_t >= 0.0: return
	_combo_step = 0
	_combo_window = 0.0
	await _execute_sword_strike("dash_slash", -10.0, 11.5, 0.28, 0.64, 1, true)

func _execute_sword_strike(clip: String, arc_tilt: float, lunge_speed: float, lunge_dur: float, total_dur: float, bonus_dmg: int, is_heavy: bool) -> void:
	action_busy = true
	_sheathe_idle_t = -1.0
	if not _sword_drawn:
		_draw_sword()
		while _draw_t >= 0.0 and is_inside_tree():
			await get_tree().process_frame
		if not is_inside_tree():
			action_busy = false
			return
	_slash_cd = 0.36 if not is_heavy else 0.80
	# Strike where the camera looks & lunge forward cleanly into the cut
	player.model.rotation.y = player.yaw + PI
	var fwd: Vector3 = Vector3(sin(player.model.rotation.y), 0.0, cos(player.model.rotation.y)).normalized()
	player.speed_mult = 0.30
	player.apply_dash(fwd, lunge_speed, lunge_dur)
	_set_blade_flames(2.35 if is_heavy or bonus_dmg > 0 else 2.0, true)
	player.play_override(clip, 1.12)
	game.event("dash slash" if is_heavy else "slash")
	await get_tree().create_timer(0.14).timeout
	if is_inside_tree():
		var arc_pos: Vector3 = player.global_position + Vector3(0, 1.18, 0) + fwd * (0.35 if is_heavy else 0.15)
		CombatVFX.play_slash_arc(self, arc_pos, player.model.rotation.y, arc_tilt)
	await get_tree().create_timer(0.14).timeout
	if not is_inside_tree():
		action_busy = false
		return
	var reach := SLASH_RANGE + (0.9 if is_heavy else 0.35)
	var hit_any := false
	for a in animals:
		if a.is_dead() or a.carried: continue
		var to: Vector3 = a.global_position - player.global_position; to.y = 0
		var d := to.length()
		if d > reach or (d > 0.6 and fwd.dot(to / d) < 0.20): continue
		var unaware: bool = a.state in [a.WANDER, a.GRAZE]
		a.take_damage((2 if unaware else 1) + bonus_dmg, player.global_position)
		CombatVFX.play_impact(self, a.global_position + Vector3(0, 0.65, 0))
		hit_any = true
		game.event("hit " + a.kind + (" (sneak)" if unaware else ""))
	for z in game.zombies:
		if not is_instance_valid(z) or z.dead: continue
		var zt: Vector3 = z.global_position - player.global_position; zt.y = 0
		var zd := zt.length()
		if zd > reach + 0.15 or (zd > 0.6 and fwd.dot(zt / zd) < 0.20): continue
		z.take_damage(1 + bonus_dmg, player.global_position)
		CombatVFX.play_impact(self, z.global_position + Vector3(0, 1.15, 0))
		hit_any = true
		game.event("knife hit zombie")
	if game.dragon and is_instance_valid(game.dragon) and not game.dragon.is_dead():
		var dt: Vector3 = game.dragon.global_position - player.global_position
		dt.y = 0
		var dd := dt.length()
		if dd < reach + 2.6 and (dd < 1.8 or fwd.dot(dt / maxf(dd, 0.01)) > 0.02):
			game.dragon.take_damage(2 + bonus_dmg, player.global_position)
			var impact_pt: Vector3 = player.global_position + fwd * minf(dd * 0.72, reach) + Vector3(0, 1.45, 0)
			CombatVFX.play_impact(self, impact_pt)
			hit_any = true
	if hit_any: _swish(true)
	await get_tree().create_timer(maxf(total_dur - 0.28, 0.16)).timeout
	if player.anim_override == clip: player.clear_override()
	player.speed_mult = _carry_mult()
	if _sword_drawn:
		_set_blade_flames(1.05, true)
		player.sword_stance = _sword_stance
	action_busy = false
	_sheathe_idle_t = -1.0 if _manual_drawn else AUTO_SHEATHE_DELAY

func _set_blade_flames(level: float, emit: bool) -> void:
	_flame_level = level
	if _blade_vfx.is_empty(): return
	var m: ShaderMaterial = _blade_vfx["mat"]
	if m: m.set_shader_parameter("intensity", level)
	var em: CPUParticles3D = _blade_vfx["embers"]
	if em: em.emitting = emit and level > 0.05

## Toggle drawing or sheathing the sword on demand (key G, or pressing 1 while sword is selected).
func toggle_sword() -> void:
	if action_busy or sitting or carrying or game.busy or _draw_t >= 0.0 or not player.controls_enabled: return
	if GameState.hand != "knife":
		if weapons: weapons.equip("knife")
	if _sword_drawn:
		_manual_drawn = false
		_sheathe_sword()
	else:
		_manual_drawn = true
		_draw_sword()
		_sheathe_idle_t = -1.0   # manually drawn: keep it out until she sheaths or switches

## Switch between Forward Combat Guard (sword held cleanly in front of her) and Viking Floor-Drag Carry
## (arm straight down-back behind her hip with the flaming blade straight and dragging against the floor).
func toggle_sword_stance() -> void:
	if action_busy or sitting or carrying or game.busy or _draw_t >= 0.0 or not player.controls_enabled: return
	if GameState.hand != "knife":
		if weapons: weapons.equip("knife")
	_sword_stance = "drag" if _sword_stance == "forward" else "forward"
	if not _sword_drawn:
		_manual_drawn = true
		_draw_sword()
	else:
		player.sword_stance = _sword_stance
	hud.popup("Sword stance: Viking floor-drag" if _sword_stance == "drag" else "Sword stance: Forward guard", Color(1.0, 0.85, 0.55))
	game.event("sword stance " + _sword_stance)

## Reaches up over her right shoulder behind her back, grabs the sword hilt, and pulls it free using
## the native AnimationPlayer clip draw_sword.res so the full arm-and-shoulder motion visibly plays.
func _draw_sword() -> void:
	if _knife == null or _sword_hand == null: return
	if _draw_t >= 0.0: return
	if _knife.get_parent() == _sword_hand and _sword_drawn: return
	_sheathing = false
	_draw_t = 0.0
	_draw_stage = 0
	_reach_done = false
	_sheathe_idle_t = -1.0
	player.play_override("draw_sword", 1.0)
	game.event("draw sword")

func _update_draw(delta: float) -> void:
	if _draw_t < 0.0:
		if _sword_drawn and _sword_stance == "drag" and not action_busy and _knife != null and _knife.visible:
			var hs := Vector2(player.velocity.x, player.velocity.z).length()
			if hs > 0.45 and player.is_on_floor() and not player.crouched:
				_drag_spark_t -= delta
				if _drag_spark_t <= 0.0:
					_drag_spark_t = 0.11
					var tip_w: Vector3 = _knife.global_transform * Vector3(0.0, -0.88, 0.0)
					tip_w.y = maxf(tip_w.y, player.global_position.y + 0.03)
					var trail_d := Vector3(-player.velocity.x, 0.0, -player.velocity.z)
					CombatVFX.play_drag_spark(self, tip_w, trail_d)
		if _sword_drawn and _sheathe_idle_t > 0.0 and not action_busy:
			_sheathe_idle_t -= delta
			if _sheathe_idle_t <= 0.0:
				_sheathe_idle_t = -1.0
				_sheathe_sword()
		return
	_draw_t += delta
	var k := clampf(_draw_t / DRAW_TIME, 0.0, 1.0)
	if _sheathing:
		# Hand arrives at the back scabbard mouth at k ~= 0.52 -> release sword back onto her back & extinguish flames
		if _draw_stage == 0 and k >= 0.52:
			_draw_stage = 1
			_place_sheathed()
			_set_blade_flames(0.0, false)
	else:
		# Hand physically grips the hilt behind her right shoulder at k ~= 0.46 -> pull blade clear & ignite flames!
		if _draw_stage == 0 and k >= 0.46:
			_draw_stage = 1
			_knife.get_parent().remove_child(_knife)
			_sword_hand.add_child(_knife)
			_knife.position = GRIP_LOCAL_POS
			_knife.rotation = GRIP_LOCAL_ROT
			_set_blade_flames(1.85, true)
			CombatVFX.play_draw_burst(self, _sword_hand.global_position)
	if _draw_stage == 1 and k > 0.72:
		_draw_stage = 2
		if not _sheathing:
			_set_blade_flames(1.15, true)
	if k >= 1.0:
		if not _sheathing:
			_knife.position = GRIP_LOCAL_POS
			_knife.rotation = GRIP_LOCAL_ROT
			_sword_drawn = true
			player.sword_stance = _sword_stance
			_set_blade_flames(1.05, true)
		else:
			_sword_drawn = false
			player.sword_stance = ""
			_set_blade_flames(0.0, false)
		_draw_t = -1.0
		_reach_done = not _sheathing
		_draw_stage = 3
		_sheathing = false
		if player.anim_override == "draw_sword" or player.anim_override == "sheathe_sword":
			player.clear_override()

## Puts the blade away the same way it came out: her right arm visibly reaches up behind her shoulder
## and slides the blade back into the leather scabbard across her back.
func _sheathe_sword() -> void:
	if _knife == null or _sword_back == null: return
	if _knife.get_parent() == _sword_back and not _sword_drawn: return
	if _draw_t >= 0.0: return
	_sheathing = true
	_draw_t = 0.0
	_draw_stage = 0
	_reach_done = false
	_sheathe_idle_t = -1.0
	player.play_override("sheathe_sword", 1.0)
	game.event("sheathe sword")

## Where the blade rests diagonally across her upper back when sheathed (hilt behind right shoulder,
## steel blade angling down-left across her back through the leather cuff — matching the reference photo).
func _place_sheathed() -> void:
	if _knife.get_parent() != _sword_back:
		_knife.get_parent().remove_child(_knife)
		_sword_back.add_child(_knife)
	_sword_drawn = false
	# UpperChest local space: -X is right shoulder, +Y is up, -Z is behind her back.
	# +Z rotation tilts +Y (hilt) toward -X (right shoulder) and -Y (blade) toward +X (left hip).
	_knife.position = Vector3(-0.10, 0.22, -0.125)
	_knife.rotation = Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(30.0))

## Cross-back leather harness & open-blade upper scabbard cuff matching the reference photo:
## diagonal leather straps with brass rivets across her shoulders and a leather sleeve holding the
## upper third of the blade so the bare steel blade & fuller show cleanly down her back.
func _build_harness(parent: Node3D) -> void:
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.18, 0.11, 0.075)
	leather.roughness = 0.85
	var dark_leather := StandardMaterial3D.new()
	dark_leather.albedo_color = Color(0.12, 0.075, 0.05)
	dark_leather.roughness = 0.88
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.62, 0.48, 0.20); brass.metallic = 0.78; brass.roughness = 0.36
	# Crossed diagonal harness straps on her back (X-pattern like the reference)
	for side in [-1.0, 1.0]:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.042, 0.56, 0.016)
		strap.mesh = sm
		strap.material_override = leather
		strap.position = Vector3(side * 0.055, -0.02, -0.102)
		strap.rotation = Vector3(deg_to_rad(-4.0), 0.0, side * deg_to_rad(32.0))
		parent.add_child(strap)
		# Brass grommets/rivets along the strap
		for r in 4:
			var rivet := MeshInstance3D.new()
			var rm := CylinderMesh.new(); rm.top_radius = 0.008; rm.bottom_radius = 0.008; rm.height = 0.022; rm.radial_segments = 8
			rivet.mesh = rm; rivet.material_override = brass
			rivet.rotation.x = PI * 0.5
			rivet.position = Vector3(0, -0.18 + r * 0.11, -0.002)
			strap.add_child(rivet)
	# Central brass harness ring where the straps cross
	var ring := MeshInstance3D.new()
	var rng_m := CylinderMesh.new(); rng_m.top_radius = 0.024; rng_m.bottom_radius = 0.024; rng_m.height = 0.018; rng_m.radial_segments = 12
	ring.mesh = rng_m; ring.material_override = brass
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0.0, -0.04, -0.112)
	parent.add_child(ring)
	# Open-ended leather back-scabbard cuff (matches reference: holds upper blade, exposes polished steel below)
	var sheath := Node3D.new()
	sheath.position = Vector3(-0.10, 0.22, -0.125)
	sheath.rotation = Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(30.0))
	parent.add_child(sheath)
	var cuff := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(0.092, 0.26, 0.042)
	cuff.mesh = cm; cuff.material_override = leather
	cuff.position = Vector3(0.0, -0.25, 0.0)
	sheath.add_child(cuff)
	# Reinforced center wrap band with brass stud
	var band := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.102, 0.075, 0.050)
	band.mesh = bm; band.material_override = dark_leather
	band.position = Vector3(0.0, -0.25, 0.0)
	sheath.add_child(band)
	var stud := MeshInstance3D.new()
	var stm := SphereMesh.new(); stm.radius = 0.013; stm.height = 0.018; stm.radial_segments = 8; stm.rings = 4
	stud.mesh = stm; stud.material_override = brass
	stud.position = Vector3(0.0, -0.25, -0.026)
	sheath.add_child(stud)
	# Brass throat & lower cuff rivets
	for ry in [-0.135, -0.365]:
		for rx in [-0.032, 0.032]:
			var rv := MeshInstance3D.new()
			var rvm := SphereMesh.new(); rvm.radius = 0.007; rvm.height = 0.012; rvm.radial_segments = 6; rvm.rings = 3
			rv.mesh = rvm; rv.material_override = brass
			rv.position = Vector3(rx, ry, -0.022)
			sheath.add_child(rv)
	_scabbard = sheath

func _swish(_hit: bool) -> void:
	pass

# =====================================================================================================  carry + butcher
func _carry_mult() -> float:
	return CARRY_SPEED if carrying else 1.0

func _pick_body(a: Node3D) -> void:
	await _crouch_pick(a.global_position)
	carrying = a
	a.carried = true
	a.set_physics_process(false)
	(a.get_node("Shape") as CollisionShape3D).disabled = true
	player.speed_mult = CARRY_SPEED
	_update_knife()
	hud.popup("Carrying the %s" % a.display_name(), Color(0.9, 0.85, 0.7))
	game.event("carrying " + a.kind)

func _place_carried() -> void:
	if carrying == null or not is_instance_valid(carrying): return
	var mb: Basis = player.model.global_transform.basis
	var back := -mb.z.normalized()
	var s: float = float(carrying.def["scale"]) / 0.62
	carrying.global_position = player.global_position + Vector3(0, (1.3 if not player.crouched else 0.9) - 0.08 * s, 0) + back * (0.16 + 0.06 * s)
	carrying.global_transform.basis = mb.orthonormalized() * Basis(Vector3.UP, PI * 0.5)

func _drop_carried() -> void:
	if carrying == null: return
	var a := carrying
	carrying = null
	a.carried = false
	var fwd: Vector3 = player.model.global_transform.basis.z; fwd.y = 0
	var p: Vector3 = player.global_position + fwd.normalized() * 0.9
	a.global_position = world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.05, 0)
	a.rotation = Vector3(0, player.model.rotation.y + PI * 0.5, 0)
	a._dead_t = 0.01
	player.speed_mult = 1.0
	_update_knife()

func _butcher() -> void:
	var a := carrying
	if a == null: return
	action_busy = true
	player.speed_mult = 0.0
	_drop_carried()
	player.speed_mult = 0.0
	_face(a.global_position)
	if _knife: _knife.visible = true
	player.play_override("kneel", 1.4)
	game.event("butchering " + a.kind)
	await get_tree().create_timer(2.6).timeout
	var n: int = a.def["meat"]
	Inventory.add("raw_meat", n)
	Inventory.add("hide", 1)
	animals.erase(a)
	a.queue_free()
	player.clear_override()
	player.speed_mult = 1.0
	hud.popup("+%d raw meat   +1 hide" % n, Color(1.0, 0.75, 0.7))
	game.event("butchered")
	_update_knife()
	action_busy = false

# =====================================================================================================  fires
func _restore_fires() -> void:
	for f in GameState.campfires:
		if String(f.get("area", "forest")) != game.area_id: continue
		var c := _make_fire(world.ground_point(Vector2(float(f["x"]), float(f["z"]))))
		c.fuel = float(f.get("fuel", 0.0))
		if bool(f.get("lit", false)) and c.fuel > 0.0:
			c.lit = true; c.level = 1.0

func _make_fire(at: Vector3) -> Node3D:
	var c: Node3D = CampfireScript.new()
	add_child(c)
	c.global_position = at
	c.cooked.connect(func(): hud.popup("The meat is cooked", Color(1.0, 0.85, 0.55)); game.event("cooked"))
	fires.append(c)
	return c

func sync_state() -> void:
	var keep: Array = []
	for f in GameState.campfires:
		if String(f.get("area", "forest")) != game.area_id: keep.append(f)
	for c in fires:
		keep.append({"area": game.area_id, "x": snappedf(c.global_position.x, 0.01), "z": snappedf(c.global_position.z, 0.01),
			"fuel": snappedf(c.fuel, 0.1), "lit": c.lit})
	GameState.campfires = keep

## From the backpack: 3 wood -> a campfire on the ground in front of her (unlit).
func build_campfire() -> bool:
	if Inventory.wood_total() < Items.FIRE_COST:
		hud.popup("Need %d wood" % Items.FIRE_COST, Color(1.0, 0.6, 0.5)); return false
	var fwd: Vector3 = player.model.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var p: Vector3 = player.global_position + fwd * 1.4
	var v := Vector2(p.x, p.z)
	if world.obstacles.is_blocked(v, 0.75):
		hud.popup("No room for a fire here", Color(1.0, 0.6, 0.5)); return false
	for c in fires:
		if Vector2(c.global_position.x, c.global_position.z).distance_to(v) < 3.0:
			hud.popup("There is a fire here already", Color(1.0, 0.6, 0.5)); return false
	Inventory.take_wood(Items.FIRE_COST)
	var c := _make_fire(world.ground_point(v))
	c.add_wood(Items.FIRE_COST)
	hud.popup("Campfire built", Color(1.0, 0.85, 0.55))
	game.event("campfire built")
	game.save_progress()
	return true

func nearest_fire(max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	var pp := player.global_position
	for c in fires:
		var d := Vector2(pp.x - c.global_position.x, pp.z - c.global_position.z).length()
		if d < bd: bd = d; best = c
	return best

## "Use as firewood": next to a fire it feeds the fire, otherwise the wood is broken up into firewood.
func use_as_firewood(id: String) -> void:
	var c := nearest_fire(FIRE_REACH + 1.0)
	if c:
		if Inventory.remove(id, 1) == 0: return
		c.add_wood(1)
		hud.popup("+%d s of fire" % int(c.FUEL_PER_WOOD), Color(1.0, 0.8, 0.5))
		game.event("fed fire")
	else:
		if id == "firewood": hud.popup("Build a fire first (3 wood)", Color(1.0, 0.6, 0.5)); return
		if Inventory.remove(id, 1) == 0: return
		var n := 2 if id == "branch" else 1
		Inventory.add("firewood", n)
		hud.popup("+%d firewood" % n, Color(0.95, 0.85, 0.65))

func _light_fire(c: Node3D) -> void:
	action_busy = true
	player.speed_mult = 0.0
	_face(c.global_position)
	player.play_override("kneel", 1.3)
	var tinder := Inventory.remove("leaves", 1) > 0
	game.event("lighting fire")
	await get_tree().create_timer(1.0 if tinder else 1.8).timeout
	c.ignite()
	hud.popup("The fire catches" if tinder else "The fire catches, slowly", Color(1.0, 0.8, 0.45))
	await get_tree().create_timer(1.1).timeout
	player.clear_override()
	player.speed_mult = _carry_mult()
	game.event("fire lit")
	game.save_progress()
	action_busy = false

func is_safe(p: Vector3) -> bool:
	if tent and tent.is_safe(p): return true
	for c in fires:
		if c.is_safe(p): return true
	return false

## 0..1 warmth of the nearest burning fire (warms the player's fill light like a lantern does).
func fire_warmth() -> float:
	var best := 0.0
	var pp := player.global_position
	for c in fires:
		if c.level <= 0.02: continue
		var d := Vector2(pp.x - c.global_position.x, pp.z - c.global_position.z).length()
		best = maxf(best, clampf(1.0 - (d - 2.0) / 5.0, 0.0, 1.0) * c.level)
	return best

func _update_fire_lights() -> void:
	var pp := player.global_position
	var best: Node3D = null
	var bd := 28.0
	for c in fires:
		var d := Vector2(pp.x - c.global_position.x, pp.z - c.global_position.z).length()
		if c.level > 0.02 and d < bd: bd = d; best = c
	for c in fires: c.set_real_light(FIRE_REAL_LIGHT and c == best)

# =====================================================================================================  tent
func _restore_tent() -> void:
	var t: Dictionary = GameState.tent
	if t.is_empty() or String(t.get("area", "")) != game.area_id: return
	tent = TentScript.new()
	tent.stage = 3.0
	add_child(tent)
	tent.global_position = world.ground_point(Vector2(float(t["x"]), float(t["z"])))
	tent.rotation.y = float(t.get("yaw", 0.0))

func can_build_tent() -> bool:
	return Inventory.count("branch") >= TENT_BRANCHES and Inventory.count("leaves") >= TENT_LEAVES

## From the backpack: 6 branches + 8 withered leaves -> a tent a few steps ahead, raised in stages while she works.
func build_tent() -> bool:
	if not GameState.tent.is_empty():
		hud.popup("She already has a tent: pack it up first (Move tent)", Color(1.0, 0.6, 0.5)); return false
	if not can_build_tent():
		hud.popup("Need %d branches and %d withered leaves" % [TENT_BRANCHES, TENT_LEAVES], Color(1.0, 0.6, 0.5)); return false
	var fwd0: Vector3 = player.model.global_transform.basis.z; fwd0.y = 0; fwd0 = fwd0.normalized()
	var fwd := Vector3.ZERO
	var v := Vector2.ZERO
	for k in 8:   # in front of her if there is room, else the nearest free side
		var f := fwd0.rotated(Vector3.UP, (k + 1) / 2 * (1 if k % 2 else -1) * PI / 4.0)
		var p: Vector3 = player.global_position + f * 2.4
		if _tent_spot_ok(Vector2(p.x, p.z)): fwd = f; v = Vector2(p.x, p.z); break
	if fwd == Vector3.ZERO:
		hud.popup("No room for a tent here", Color(1.0, 0.6, 0.5)); return false
	Inventory.remove("branch", TENT_BRANCHES); Inventory.remove("leaves", TENT_LEAVES)
	tent = TentScript.new()
	add_child(tent)
	tent.global_position = world.ground_point(v)
	tent.rotation.y = atan2(-fwd.x, -fwd.z)   # door towards her
	GameState.tent = {"area": game.area_id, "x": snappedf(v.x, 0.01), "z": snappedf(v.y, 0.01), "yaw": snappedf(tent.rotation.y, 0.001)}
	_raise_tent()
	return true

func _tent_spot_ok(v: Vector2) -> bool:
	if world.obstacles.is_blocked(v, 1.15): return false
	if world.has_method("water_depth") and world.water_depth(Vector3(v.x, 0, v.y)) > 0.02: return false
	for c in fires:
		if Vector2(c.global_position.x, c.global_position.z).distance_to(v) < 2.6: return false
	return true

func _raise_tent() -> void:
	action_busy = true
	player.speed_mult = 0.0
	_face(tent.global_position)
	game.event("building tent")
	var tw: Tween = tent.raise(4.2)
	for i in 4:
		player.play_override("kneel" if i % 2 == 0 else "interact", 1.2)
		await get_tree().create_timer(1.05).timeout
	if tw.is_running(): await tw.finished
	player.clear_override()
	player.speed_mult = _carry_mult()
	action_busy = false
	hud.popup("The tent stands", Color(0.9, 0.95, 0.8))
	game.event("tent built")
	game.save_progress()

## E inside: fade out, sleep until dawn (at night) or dusk (by day), wake healed. The tent becomes her waking place.
func sleep_in_tent() -> void:
	if game.busy: return
	game.busy = true
	action_busy = true
	player.controls_enabled = false
	var to_dawn: bool = game.day_night.is_dark()
	game.event("sleeping")
	await hud.show_card("", "She sleeps until %s..." % ("dawn" if to_dawn else "dusk"), 1.2).finished
	await get_tree().create_timer(1.4).timeout
	game.day_night.set_phase(0 if to_dawn else 3)
	GameState.health = 100.0
	GameState.hunger = maxf(GameState.hunger - 18.0, 8.0)
	GameState.respawn_tent = true
	if spells: spells.refill()
	player.teleport(tent.bed_point() + Vector3(0, 0.2, 0))
	game.save_progress()
	await hud.hide_card(1.2).finished
	player.controls_enabled = true
	action_busy = false
	game.busy = false
	hud.popup("Rested  (health restored, the game is saved)", Color(0.8, 1.0, 0.8))
	game.event("slept until " + ("dawn" if to_dawn else "dusk"))

## E beside the empty tent: take it down; most of the materials come back.
func pack_tent() -> void:
	if tent == null: return
	action_busy = true
	player.speed_mult = 0.0
	_face(tent.global_position)
	player.play_override("kneel", 1.2)
	game.event("packing tent")
	var tw := create_tween(); tw.tween_method(tent.set_stage, 3.0, 0.0, 1.8)
	await tw.finished
	tent.queue_free(); tent = null
	GameState.tent = {}
	GameState.respawn_tent = false
	var b := Inventory.add("branch", TENT_BRANCHES - 1); var l := Inventory.add("leaves", TENT_LEAVES - 2)
	player.clear_override()
	player.speed_mult = _carry_mult()
	action_busy = false
	hud.popup("Tent packed  (+%d branches, +%d leaves)" % [b, l], Color(0.9, 0.9, 0.8))
	game.event("tent packed")
	game.save_progress()

# =====================================================================================================  eat + rest
func eat(id: String) -> void:
	if Inventory.remove(id, 1) == 0: return
	if id == "cooked_meat" or id == "cooked_fish":
		GameState.hunger = minf(GameState.hunger + (40.0 if id == "cooked_meat" else 32.0), 100.0)
		GameState.health = minf(GameState.health + 20.0, 100.0)
		hud.popup("Hot and good  (+hunger +health)", Color(0.8, 1.0, 0.7))
	else:
		GameState.hunger = minf(GameState.hunger + 12.0, 100.0)
		GameState.health = maxf(GameState.health - 8.0, 1.0)
		hud.popup("Raw... she feels sick", Color(1.0, 0.7, 0.5))
	game.event("ate " + id)
	_update_knife()

## X: sit down (anywhere), X / moving stands her up. By a burning fire she heals faster and time passes quicker.
func toggle_sit() -> void:
	if sitting:
		_stand_up()
	elif not action_busy and not carrying and not game.busy and player.is_on_floor() and player.controls_enabled:
		_sit_down()

func _sit_down() -> void:
	sitting = true
	_sit_phase = "enter"
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	var c := nearest_fire(CAMP_RANGE + 1.0)
	if c: _face(c.global_position)
	player.play_override("sit_enter", 1.3)
	game.event("sit")
	await get_tree().create_timer(0.95).timeout
	if sitting and _sit_phase == "enter":
		_sit_phase = "idle"
		player.play_override("sit_idle", 1.0)

func _stand_up() -> void:
	if not sitting or _sit_phase == "exit": return
	_sit_phase = "exit"
	player.play_override("sit_exit", 1.4)
	await get_tree().create_timer(0.72).timeout
	_stand_now()

func _stand_now() -> void:
	if not sitting: return
	sitting = false
	_sit_phase = ""
	player.clear_override()
	if not game.busy: player.controls_enabled = true
	game.event("stand")

func resting_by_fire() -> bool:
	if not sitting: return false
	var c := nearest_fire(CAMP_RANGE + 0.5)
	return c != null and c.is_burning()

func _update_stats(delta: float) -> void:
	if game.busy: return
	var drain := HUNGER_DRAIN
	if player.sprinting: drain *= 1.8
	if sitting: drain *= 0.6
	GameState.hunger = maxf(GameState.hunger - drain * delta, 0.0)
	var heal := 0.0
	if GameState.hunger > 30.0:
		heal = 0.08
		if sitting: heal = 0.35
		if resting_by_fire(): heal = 0.9
	if GameState.hunger <= 0.0:
		heal = -0.35
		_starve_note -= delta
		if _starve_note <= 0.0:
			_starve_note = 20.0
			hud.popup("She is starving", Color(1.0, 0.55, 0.45))
	if heal < 0.0: damage(-heal * delta)
	else: GameState.health = minf(GameState.health + heal * delta, 100.0)
	# time passes faster resting by the fire
	var fast := resting_by_fire()
	if fast != _time_speed_set:
		_time_speed_set = fast
		game.day_night.speed = 3.0 if fast else 1.0

# =====================================================================================================  interaction
## The best E action here, as [text, Callable] (empty text = nothing).
func _interaction() -> Array:
	if action_busy or game.busy or sitting: return ["", Callable()]
	if carrying:
		var c := nearest_fire(CAMP_RANGE)
		if c: return ["E   Butcher the %s" % carrying.display_name(), _butcher]
		return ["E   Put the %s down   (butcher it at a campfire)" % carrying.display_name(), _drop_carried]
	var f := nearest_fire(FIRE_REACH)
	if f:
		if f.cooked_ready: return ["E   Take the %s" % Items.item_name(f.cooked_id).to_lower(), func(): f.take_cooked(); Inventory.add(f.cooked_id, 1); hud.popup("+1 %s" % Items.item_name(f.cooked_id).to_lower(), Color(1.0, 0.85, 0.55)); game.event("took cooked food")]
		if not f.lit and f.fuel > 0.0: return ["E   Light the fire", _light_fire.bind(f)]
		var low: bool = f.fuel < 60.0 and Inventory.wood_total() > 0
		var food := _cookable()
		if f.is_burning() and f.cooking <= 0.0 and food != "" and not low:
			return ["E   Cook the %s" % Items.item_name(food).to_lower(), func(): Inventory.remove(food, 1); f.start_cooking(food); hud.popup("Cooking...", Color(1.0, 0.85, 0.6)); game.event("cooking " + food)]
		if Inventory.wood_total() > 0 and f.fuel < f.MAX_FUEL - f.FUEL_PER_WOOD:
			var label := "E   Add wood to the fire   (%d s left)" % int(f.fuel) if f.lit else "E   Add wood   (fire is out)"
			return [label, func(): Inventory.take_wood(1); f.add_wood(1); hud.popup("+1 wood on the fire", Color(1.0, 0.8, 0.5)); game.event("fed fire")]
		if f.cooking > 0.0: return ["Cooking...  %d s" % int(ceil(f.cooking)), Callable()]
	if game.trader and game.trader.near(player.global_position):
		return ["E   Talk to the trader", open_shop]
	if tent and tent.stage >= 3.0:
		if tent.inside(player.global_position):
			return ["E   Sleep in the tent   (until %s)" % ("dawn" if game.day_night.is_dark() else "dusk"), sleep_in_tent]
		if Vector2(player.global_position.x - tent.global_position.x, player.global_position.z - tent.global_position.z).length() < 2.6:
			return ["E   Move tent   (pack it up)", pack_tent]
	var lt: Array = loot.interaction()
	if lt[1].is_valid(): return lt
	var b := _nearest_body(REACH + 0.3)
	if b: return ["E   Carry the %s" % b.display_name(), _pick_body.bind(b)]
	var d := _nearest_drop(REACH)
	if not d.is_empty(): return ["E   Pick up %s" % Items.item_name(d["id"]).to_lower(), _pick_drop.bind(d)]
	if forage_on:
		var fo := _nearest_forage(REACH)
		if not fo.is_empty(): return ["E   Pick up %s" % Items.item_name(fo["id"]).to_lower(), _pick_forage.bind(fo)]
	return ["", Callable()]

## The first raw thing in her pack a fire can cook (meat, then fish).
func _cookable() -> String:
	for id in ["raw_meat", "perch", "carp", "catfish"]:
		if Inventory.count(id) > 0: return id
	return ""

## E pressed: returns true if survival used it.
func interact() -> bool:
	var it := _interaction()
	if it[1].is_valid():
		it[1].call()
		return true
	return false

func open_inventory() -> void:
	if inventory_ui or shop_ui or game.busy or game.world_map: return
	if sitting and _sit_phase != "idle": return
	inventory_ui = InventoryUI.new()
	inventory_ui.survival = self
	inventory_ui.closed.connect(func(): inventory_ui = null; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _update_knife())
	game.add_child(inventory_ui)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	game.event("inventory open")

## E at the trader: his greeting, the lore of the curse, and his shop (pauses the game).
func open_shop() -> void:
	if shop_ui or inventory_ui or game.busy or game.world_map: return
	if game.trader: game.trader.gesture()
	shop_ui = ShopUI.new()
	shop_ui.survival = self
	shop_ui.trader = game.trader
	shop_ui.closed.connect(func(): shop_ui = null; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _update_knife())
	game.add_child(shop_ui)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	game.event("shop open")

func _process(delta: float) -> void:
	_update_draw(delta)
	_slash_cd = maxf(_slash_cd - delta, 0.0)
	_combo_window = maxf(_combo_window - delta, 0.0)
	if forage_on: _update_forage(delta)
	_update_animals(delta)
	_update_stats(delta)
	_update_fire_lights()
	if carrying: _place_carried()
	if sitting and _sit_phase == "idle":
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D):
			_stand_up()
	prompt_text = _interaction()[0]
	hud.set_stats(GameState.health, GameState.hunger, resting_by_fire(), sitting)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB, KEY_I:
				open_inventory()
				get_viewport().set_input_as_handled()
			KEY_X:
				toggle_sit()
			KEY_G:
				toggle_sword()
				get_viewport().set_input_as_handled()
			KEY_H:
				toggle_sword_stance()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4:
				var i: int = int(event.physical_keycode) - int(KEY_1)
				if i == 0 and GameState.hand == "knife":
					toggle_sword()
				elif weapons:
					weapons.equip(Items.WEAPON_KEYS[i])
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		slash()   # UI (backpack, map) consumes its own clicks before they get here
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if GameState.hand == "knife" and (weapons == null or not weapons.aiming):
			heavy_dash_slash()

# =====================================================================================================  warm-up + tests
## Loading screen: draw an animal of each kind, a burning fire with steam and the forage in front, then undo.
func warm_begin(at: Vector3) -> Callable:
	var made: Array = []
	for k in ["pig", "hyena"]:
		var a: CharacterBody3D = AnimalScript.new()
		a.kind = k; a.game = game; a.world = world; a.player = player; a.survival = self
		add_child(a)
		a.set_physics_process(false)
		a.global_position = at + Vector3(1.5 if k == "pig" else -1.5, 0, 0)
		a._hit = 0.5
		made.append(a)
	var c: Node3D = CampfireScript.new()
	add_child(c)
	c.global_position = at + Vector3(0, 0, 1.5)
	c.lit = true; c.fuel = 100.0; c.level = 1.0; c.real_light = FIRE_REAL_LIGHT
	c.start_cooking()
	c.ignite()
	made.append(c)
	for id in ["stick", "branch", "leaves", "raw_meat"]:
		var mi := MeshInstance3D.new(); mi.mesh = forage_mesh(id); add_child(mi)
		mi.global_position = at + Vector3(randf_range(-1, 1), 0.05, randf_range(-1, 1))
		made.append(mi)
	return func():
		for n in made: n.queue_free()

func status() -> Dictionary:
	var s := {"health": snappedf(GameState.health, 0.1), "hunger": snappedf(GameState.hunger, 0.1), "inv": Inventory.summary(),
		"hand": GameState.hand, "carrying": carrying.kind if carrying else "", "sitting": sitting, "fires": fires.size(),
		"fire_lit": fires.any(func(c): return c.is_burning()), "coins": GameState.coins, "tent": tent.stage if tent else -1.0, "tent_respawn": GameState.respawn_tent, "prompt": prompt_text, "inv_open": inventory_ui != null}
	var near := []
	for a in animals:
		if is_instance_valid(a) and a.distance_to_player() < 30.0:
			near.append("%s:%d:%.1f:%d" % [a.kind, a.state, a.distance_to_player(), a.hp])
	s["animals"] = near
	if weapons: s.merge(weapons.status())
	if fishing: s.merge(fishing.status())
	if spells: s.merge(spells.status())
	return s

## Test helpers (test builds only): bring a herd/pack near, give items, stand next to things.
func test_cmd(parts: Array) -> void:
	match parts[0]:
		"give":
			Inventory.add(parts[1], int(parts[2]) if parts.size() > 2 else 1); _update_knife()
		"herd", "pack":
			var kind := "pig" if parts[0] == "herd" else "hyena"
			var d := float(parts[1]) if parts.size() > 1 else 14.0
			var f: Vector3 = -player.camera.global_transform.basis.z; f.y = 0; f = f.normalized()
			var c: Vector3 = player.global_position + f * d
			for gi in groups.size():
				if groups[gi]["kind"] != kind: continue
				var k := 0
				for a in animals:
					if a.group_id != gi or a.is_dead(): continue
					var o := f.cross(Vector3.UP) * (k - 1) * 1.6
					a.global_position = world.ground_point(Vector2(c.x + o.x, c.z + o.z)) + Vector3(0, 0.1, 0)
					a.home = a.global_position
					a.state = a.GRAZE; a._timer = 30.0; a._target = a.global_position; a.steer.reset()
					a.rotation.y = atan2(f.x, f.z)   # facing away from her
					k += 1
				break
		"behind":   # stand 1.6 m behind the nearest grazing animal of a kind, facing it
			var best: Node3D = null
			var bd := INF
			for a in animals:
				if a.kind == parts[1] and not a.is_dead() and a.distance_to_player() < bd: bd = a.distance_to_player(); best = a
			if best:
				var back := Vector3(-sin(best.rotation.y), 0, -cos(best.rotation.y))
				var p: Vector3 = best.global_position + back * 1.5
				player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
				var to: Vector3 = best.global_position - player.global_position
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.25
		"tobody":
			var b := _nearest_body(60.0)
			if b:
				var to: Vector3 = b.global_position - player.global_position; to.y = 0
				var p: Vector3 = b.global_position - to.normalized() * 1.0
				player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
		"tofire":
			var c := nearest_fire(200.0)
			if c:
				var to: Vector3 = c.global_position - player.global_position; to.y = 0
				var p: Vector3 = c.global_position - to.normalized() * 1.8
				player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.35
		"toforage":
			var fo := _nearest_forage(200.0)
			if not fo.is_empty():
				var fp: Vector3 = fo["pos"]
				var to: Vector3 = fp - player.global_position; to.y = 0
				var p: Vector3 = fp - to.normalized() * 1.0
				player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.45
		"away":   # step d metres away from the nearest fire
			var c := nearest_fire(400.0)
			var d := float(parts[1]) if parts.size() > 1 else 30.0
			if c:
				for k in 12:
					var a := TAU * k / 12.0
					var p: Vector3 = c.global_position + Vector3(cos(a), 0, sin(a)) * d
					if not world.obstacles.is_blocked(Vector2(p.x, p.z), 1.5):
						player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
						break
		"carrynow":   # a pig killed and on her back at once (screenshot checks)
			test_cmd(["herd", "3"])
			for a in animals:
				if a.kind == "pig" and not a.is_dead():
					a.take_damage(9, player.global_position)
					carrying = a; a.carried = true; a.set_physics_process(false)
					(a.get_node("Shape") as CollisionShape3D).disabled = true
					a.model.rotation.z = PI * 0.5
					_update_knife()
					break
		"litfire":   # a burning campfire right in front of her (fps checks)
			var fwd: Vector3 = player.model.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
			var p: Vector3 = player.global_position + fwd * 1.8
			var c := _make_fire(world.ground_point(Vector2(p.x, p.z)))
			c.add_wood(6); c.ignite(); c.level = 1.0
		"toloot":   # stand next to the nearest unsearched chest / body
			var sp: Dictionary = loot.nearest(400.0)
			if not sp.is_empty():
				var q: Vector3 = sp["pos"]
				var to: Vector3 = q - player.global_position; to.y = 0
				var p: Vector3 = q - to.normalized() * 1.2
				player.teleport(world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0))
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.4
		"totent":   # stand inside the tent (or 2 m in front of it with "front")
			if tent:
				var p: Vector3 = tent.bed_point() if parts.size() < 2 else tent.global_transform * Vector3(0, 0, 2.0)
				player.teleport(p + Vector3(0, 0.2, 0))
				player.yaw = tent.rotation.y + (PI if parts.size() < 2 else 0.0); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.3
		"coins":
			GameState.coins = int(parts[1]); hud.set_coins(GameState.coins)
		"hand":     # take a weapon in hand (test builds): "1".."4" or an item id
			if parts.size() > 1:
				var id: String = parts[1]
				if id.is_valid_int(): weapons.equip(Items.WEAPON_KEYS[clampi(int(id) - 1, 0, 3)])
				else: weapons.equip(id)
				_update_knife()
		"pos":      # teleport to x,z (test builds)
			player.teleport(world.ground_point(Vector2(float(parts[1]), float(parts[2]))) + Vector3(0, 0.2, 0))
		"trail":    # stand on the trail at fraction f, facing along it (clear line of fire for weapon tests)			if "trail" in world:
				var tr: PackedVector2Array = world.trail
				var ti := clampi(int(float(parts[1]) * (tr.size() - 1)), 1, tr.size() - 2)
				player.teleport(world.ground_point(tr[ti]) + Vector3(0, 0.2, 0))
				var tf := tr[ti + 1] - tr[ti - 1]
				player.yaw = atan2(-tf.x, -tf.y); player.model.rotation.y = player.yaw + PI
		"fire":
			weapons.fire()
		"facepond":    # look at the middle of the pond (browser fishing test)
			if "pond_center" in world:
				var pc: Vector2 = world.pond_center()
				var t: Vector3 = Vector3(pc.x - player.global_position.x, 0, pc.y - player.global_position.z)
				player.yaw = atan2(-t.x, -t.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.30
		"fishfight":   # a fish already on the line (screenshot checks)
			if fishing:
				var fw: Vector3 = player.model.global_transform.basis.z
				fishing._water = Vector3(player.global_position.x + fw.x * 6.0, world.water_y if "water_y" in world else player.global_position.y, player.global_position.z + fw.z * 6.0)
				fishing._float.visible = true
				fishing._float.global_position = fishing._water
				fishing._line.visible = true
				fishing._hook_fish()
		"zombie":   # a zombie d metres ahead (weapon tests)
			var zd := float(parts[1]) if parts.size() > 1 else 8.0
			var zf: Vector3 = -player.camera.global_transform.basis.z; zf.y = 0; zf = zf.normalized()
			var zp: Vector3 = player.global_position + zf * zd
			var z: CharacterBody3D = ZombieScript.new()
			z.game = game; z.world = world; z.player = player
			z.position = world.ground_point(Vector2(zp.x, zp.z)) + Vector3(0, 0.1, 0)
			add_child(z)
			z.hit_player.connect(game._on_zombie_hit.bind(z))
			z.died.connect(game._on_zombie_died.bind(z))
			game.zombies.append(z)
			game.world.obstacles.anchors = [player, game.stalker] + game.zombies
		"aim":
			if weapons.aiming: weapons.stop_aim()
			else: weapons.start_aim()
		"toshop":   # stand in front of the trader, facing him			if game.trader:
				var q: Vector3 = game.trader.talk_point()
				player.teleport(world.ground_point(Vector2(q.x, q.z)) + Vector3(0, 0.2, 0))
				var to: Vector3 = game.trader.global_position - player.global_position
				player.yaw = atan2(-to.x, -to.z); player.model.rotation.y = player.yaw + PI
				player.pitch = -0.15
		"stats":
			GameState.health = float(parts[1]); GameState.hunger = float(parts[2])
		"face":    # turn the camera to look at the nearest live animal of a kind
			for a in animals:
				if a.kind == parts[1] and not a.is_dead() and a.distance_to_player() < 30.0:
					var to: Vector3 = a.global_position - player.global_position
					player.yaw = atan2(-to.x, -to.z)
					player.model.rotation.y = player.yaw + PI
					break
