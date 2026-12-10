extends Node3D
## Area controller (one per area scene): wires the world, player, lanterns, monsters, HUD and day/night.
## The world script provides: HALF, height(x, z), ground_point(v2), obstacles, entrance() -> [pos, yaw],
## lantern_spots() -> [[v2, yaw], ...]; optionally altar_position(), relic_position(), zombie_spawns().

@export var area_id := "forest"

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var day_night: Node = $DayNight

const REAL_LIGHTS := 0          # nearest lit lanterns that get a real OmniLight (Compatibility = per-light passes)
const LanternScript := preload("res://scripts/lantern.gd")
const StalkerScript := preload("res://scripts/stalker.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")
const ZombieScript := preload("res://scripts/zombie.gd")
const HITS_TO_KNOCKDOWN := 2
var zombies: Array = []
var hits_taken := 0
const RelicScript := preload("res://scripts/relic.gd")
const SurvivalScript := preload("res://scripts/survival.gd")
const TraderScript := preload("res://scripts/trader.gd")
const SwampScript := preload("res://scripts/swamp.gd")
const AmbienceScript := preload("res://scripts/ambience.gd")
const MinimapScript := preload("res://scripts/minimap.gd")
const DragonScript := preload("res://scripts/dragon.gd")
const WerewolfScript := preload("res://scripts/werewolf.gd")
const ThiefScript := preload("res://scripts/thief.gd")
const ThiefLordScript := preload("res://scripts/thief_lord.gd")
var survival: Node3D
var trader: Node3D              # the trader's camp by the trail (forest only)
var swamp: Node3D               # the waterlogged western edge (forest only)
var werewolves: Array = []      # what the full moon brings out
var thieves: Array = []        # the ones who come for a relic she is carrying
var _thief_t := 25.0
var _wolves_tonight := false
var _moon: Sprite3D             # the moon disc in the sky (full on every third night)
const RELIC_REACH := 1.9
var relics: Array = []          # relic nodes waiting in this area (each carries its site id)
var carried_relic: Node3D       # on her back once held
var _pickup_busy := false
var _hit_heal_t := 0.0
var world_map: CanvasLayer
const ALTAR_REACH := 2.8
const ALTAR_HINT_RANGE := 14.0

var lanterns: Array = []
var stalker: Node3D
var heartbeat: AudioStreamPlayer
var ambience: Node
var minimap: Control
var dragon: Node3D
var _beat_timer := 0.0
var _pulse := 0.0
var busy := false                # a catch / win / travel sequence is playing
signal warm_step(progress: float)
signal warmed
signal activated
var preloading := false          # set by the title screen: warm up behind it, start only when activated
var warming := false
var warm_progress := 0.0
const LOADING_TEXT := {"forest": "The forest is waking...", "ruins": "The stones remember..."}
var won := false
var _save_timer := 0.0

func _ready() -> void:
	var t_ready := Time.get_ticks_msec() - GameState.t_begin
	GameState.area = area_id
	_setup_player_light()
	_place_lanterns()
	_spawn_trader()
	_spawn_swamp()
	_build_moon()
	stalker = StalkerScript.new()
	stalker.name = "Stalker"
	stalker.game = self; stalker.world = world; stalker.player = player; stalker.camera = player.camera
	add_child(stalker)
	stalker.caught.connect(_on_caught)
	_spawn_zombies()
	_setup_relics()
	_spawn_guards()
	survival = SurvivalScript.new()
	survival.name = "Survival"
	survival.game = self; survival.world = world; survival.player = player; survival.hud = hud
	add_child(survival)
	world.obstacles.anchors = [player, stalker] + zombies   # animals sleep beyond 45 m, inside the player's 40 m + chunk radius
	heartbeat = AudioStreamPlayer.new()
	heartbeat.stream = _make_heartbeat()
	add_child(heartbeat)
	ambience = AmbienceScript.new()
	ambience.name = "Ambience"
	ambience.game = self; ambience.world = world; ambience.player = player
	add_child(ambience)
	minimap = MinimapScript.new()
	minimap.name = "Minimap"
	minimap.game = self; minimap.player = player
	hud.add_child(minimap)
	day_night.day = GameState.day
	day_night.heal = Relics.heal_level()
	if world.has_method("set_heal"): world.set_heal(Relics.heal_level())
	day_night.time = GameState.time
	day_night._apply()
	player.teleport(respawn_point())
	_face_respawn()
	world.obstacles.refresh()
	day_night.phase_changed.connect(_on_phase_changed)
	_spawn_dragon()   # after she is placed, so it can be put in front of her
	_on_phase_changed(day_night.phase, day_night.phase_name())
	if DisplayServer.get_name() != "headless":
		await _warmup()
	if preloading:
		await activated
	_start_play(t_ready)

## Begins play once the area is ready (warmed, and activated if the title screen preloaded it).
func _start_play(t_ready: int) -> void:
	# look around straight away: the mouse is captured as play begins, Esc lets go, a click takes it back
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if GameState.arrival == "travel": _arrival_card()
	elif not GameState.intro_done and area_id == "forest": play_intro()
	if test_hooks_enabled():
		_apply_url_params()
		_setup_js_commands()
		event("timing scene_ready_ms=%d world_build_ms=%d" % [t_ready, world.build_ms])
		await get_tree().process_frame
		await get_tree().process_frame
		event("timing first_frames_ms=%d" % (Time.get_ticks_msec() - GameState.t_begin))

## Called by the title screen when the player presses Begin / Continue on a preloaded area.
func activate() -> void:
	preloading = false
	activated.emit()

# ---------- warm-up: compile every shader variant up front, one group per frame, with progress ----------
## WebGL compiles shaders on first draw (seconds on Windows/ANGLE). Instead of one long black first frame,
## reveal the area group by group behind a loading screen, and draw the things that only appear later
## (lit lanterns, the stalker, zombies, the relic, the altar beam, particles, night lighting, the map).
func _warmup() -> void:
	warming = true
	busy = true
	var frozen: Array = [world, player, stalker, day_night, survival]
	if trader: frozen.append(trader)
	if swamp: frozen.append(swamp)
	frozen.append_array(zombies)
	var modes := {}
	for n in frozen:
		modes[n] = n.process_mode
		n.process_mode = Node.PROCESS_MODE_DISABLED
	if not preloading:
		hud.show_loading(LOADING_TEXT.get(area_id, "..."))
	var cam: Camera3D = player.camera
	var front := func(d: float) -> Vector3:
		var f: Vector3 = -cam.global_transform.basis.z
		f.y = 0
		f = f.normalized()
		var p: Vector3 = player.global_position + f * d
		return world.ground_point(Vector2(p.x, p.z))
	var steps: Array = []   # [Callable do, Callable undo]
	var groups: Array = []
	for c in world.get_children():
		if c is Node3D and c.visible and c != world.obstacles:
			groups.append(c)
	for g in groups: g.visible = false
	var lantern_holder: Node3D = get_node_or_null("Lanterns")
	if lantern_holder: lantern_holder.visible = false
	player.visible = false
	for g in groups: steps.append([func(): g.visible = true, Callable()])
	if lantern_holder:
		var was_lit: Array = []
		for l in lanterns: was_lit.append(l.lit)
		steps.append([func():
			lantern_holder.visible = true
			for l in lanterns: l.lit = true; l._level = 1.0; l._process(0.0)
		, func():
			for i in lanterns.size():
				lanterns[i].lit = was_lit[i]
				if not was_lit[i]: lanterns[i]._level = 0.0
		])
	steps.append([func(): player.visible = true, Callable()])
	var st_state := [stalker.visible, stalker.global_position]
	steps.append([func():
		stalker.visible = true
		stalker.global_position = front.call(5.0)
	, func():
		stalker.visible = st_state[0]
		stalker.global_position = st_state[1]
	])
	if zombies.size() > 0:
		var z: Node3D = zombies[0]
		var zp: Vector3 = z.global_position
		steps.append([func(): z.global_position = front.call(4.0), func(): z.global_position = zp])
	var rig := Node3D.new()
	steps.append([func():
		add_child(rig)
		var r: Node3D = RelicScript.new()
		rig.add_child(r)
		r.global_position = front.call(3.0) + Vector3(0, 1.4, 0)
		var before := get_child_count()
		_altar_beam(front.call(6.0))
		_relic_burst(front.call(3.0) + Vector3(0, 1.2, 0))
		var made: Array = []
		for i in range(before, get_child_count()): made.append(get_child(i))
		for n in made: n.reparent(rig)
	, func(): rig.queue_free()])
	var surv_undo := [Callable()]
	steps.append([func(): surv_undo[0] = survival.warm_begin(front.call(3.5)), func(): if surv_undo[0].is_valid(): surv_undo[0].call()])
	var sun: DirectionalLight3D = $Sun
	var shadow_was: bool = sun.shadow_enabled
	steps.append([func(): sun.shadow_enabled = not shadow_was, func(): sun.shadow_enabled = shadow_was])
	var fill: OmniLight3D = day_night.night_light
	steps.append([func():
		if fill: fill.visible = true; fill.light_energy = 0.3
	, Callable()])
	var parchment := ColorRect.new()
	steps.append([func():
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = WorldMapScript.PARCHMENT
		sm.shader = sh
		parchment.material = sm
		parchment.size = Vector2(64, 64)
		hud.add_child(parchment)
		hud.move_child(parchment, 0)
	, func(): parchment.queue_free()])
	var step_ms: Array = []
	for i in steps.size():
		var ts := Time.get_ticks_msec()
		steps[i][0].call()
		await get_tree().process_frame
		await get_tree().process_frame
		step_ms.append(Time.get_ticks_msec() - ts)
		warm_progress = float(i + 1) / steps.size()
		warm_step.emit(warm_progress)
		if not preloading: hud.set_loading(warm_progress)
	print("[warmup] step ms: %s (groups: %s)" % [str(step_ms), ", ".join(groups.map(func(g): return String(g.name)))])
	if OS.has_feature("web") and test_hooks_enabled():
		JavaScriptBridge.eval("window.__warm_steps = %s" % JSON.stringify(step_ms))
	for s in steps:
		if s[1].is_valid(): s[1].call()
	for n in frozen: n.process_mode = modes[n]
	day_night._apply()
	_on_phase_changed(day_night.phase, day_night.phase_name())
	await get_tree().process_frame
	if not preloading: hud.hide_loading()
	busy = false
	warming = false
	warmed.emit()

func _arrival_card() -> void:
	var t: String = GameState.AREAS[area_id]["title"].to_upper()
	hud.title.text = t; hud.subtitle.text = ""
	hud.fade.color.a = 1.0
	hud.title.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(hud.fade, "color:a", 0.0, 1.2)
	tw.tween_interval(1.0)
	tw.tween_property(hud.title, "modulate:a", 0.0, 1.0)

func _spawn_zombies() -> void:
	if not world.has_method("zombie_spawns"): return
	var holder := Node3D.new(); holder.name = "Zombies"; add_child(holder)
	for p in world.zombie_spawns():
		var z: CharacterBody3D = ZombieScript.new()
		z.game = self; z.world = world; z.player = player
		z.position = world.ground_point(p) + Vector3(0, 0.1, 0)
		z.rotation.y = randf() * TAU
		holder.add_child(z)
		z.hit_player.connect(_on_zombie_hit.bind(z))
		z.died.connect(_on_zombie_died.bind(z))
		zombies.append(z)
	print("[game] zombies: %d" % zombies.size())

func _on_zombie_died(z: Node3D) -> void:
	zombies.erase(z)
	event("zombie down")

# ---------- the full moon and the werewolves ----------
## A pale disc in the sky that is only whole on every third night; at midnight on those nights the wolves change.
func _build_moon() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.80, 0.88])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.96, 0.97, 1.0, 1), Color(0.9, 0.94, 1.0, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	t.width = 128; t.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = t
	m.albedo_color = Color(0.92, 0.95, 1.0, 0.0)
	m.disable_fog = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	_moon = Sprite3D.new()
	_moon.material_override = m
	_moon.no_depth_test = true
	_moon.visible = false
	_moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_moon)

func _update_moon() -> void:
	if _moon:
		var f: float = day_night.moon_fullness()
		_moon.visible = f > 0.02
		if _moon.visible:
			var cam: Camera3D = player.camera
			var fwd: Vector3 = -cam.global_transform.basis.z
			fwd.y = 0
			fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3(0, 0, -1)
			_moon.global_position = player.global_position + fwd * 500.0 + Vector3(60.0, 260.0, 0)
			var size := lerpf(46.0, 74.0, f)
			_moon.scale = Vector3.ONE * size
			var col: Color = (day_night.env.fog_light_color as Color).lerp(Color(1, 1, 1), 0.55)
			(_moon.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, f)
	if day_night.is_full_moon() and day_night.phase == 5 and not _wolves_tonight:
		_wolves_tonight = true
		_summon_werewolves()
	elif day_night.phase == 0 and _wolves_tonight:
		_wolves_tonight = false
		event("dawn: the wolves turn back")
		for w in werewolves.duplicate():
			if is_instance_valid(w) and not w.dead: w.flee_at_dawn()

## Two wolves out of the dark, far enough away to be heard before they are seen.
func _summon_werewolves() -> void:
	hud.show_banner("THE MOON IS FULL.  THE HOWLING BEGINS.", 5.0)
	event("werewolves")
	print("[game] the howling begins")
	for i in 2:
		var p := _wolf_spawn_point()
		if p == Vector3.ZERO: continue
		var w: CharacterBody3D = WerewolfScript.new()
		w.game = self; w.world = world; w.player = player
		w.position = p
		add_child(w)
		w.bit.connect(_on_wolf_bite.bind(w))
		w.died.connect(_on_wolf_died.bind(w))
		w.appear(p)
		werewolves.append(w)
	world.obstacles.anchors = [player, stalker] + zombies + werewolves

func _wolf_spawn_point() -> Vector3:
	for i in 24:
		var a := randf() * TAU
		var d := randf_range(34.0, 48.0)
		var p := player.global_position + Vector3(cos(a), 0, sin(a)) * d
		if absf(p.x) > world.HALF - 8 or absf(p.z) > world.HALF - 8: continue
		if world.obstacles.is_blocked(Vector2(p.x, p.z), 1.0): continue
		var gp: Vector3 = world.ground_point(Vector2(p.x, p.z))
		if is_in_safe_zone(gp): continue
		return gp
	return Vector3.ZERO

func _on_wolf_bite(dmg: float, w: Node3D) -> void:
	if busy: return
	hud.flash_hit()
	player.take_hit(w.global_position)
	survival.damage(dmg)
	event("clawed")

func _on_wolf_died(w: Node3D) -> void:
	werewolves.erase(w)
	event("werewolf down")

## The Keep's garrison: his men at their posts, and the lord himself by the dais.
## The dragon is not at every relic: it is in the ruins, in the plaza below the tower, where she has to
## walk to reach the tower relic. One fight, in one place, unannounced.
func _spawn_dragon() -> void:
	if area_id != "ruins": return
	dragon = DragonScript.new()
	dragon.name = "Dragon"
	dragon.game = self; dragon.world = world; dragon.player = player
	# a long way down her own path, so it is a walk away and asleep when she arrives. It does not need a
	# collider under it: the creature pins itself to the drawn ground every frame.
	var fwd := Vector3(-sin(player.yaw), 0.0, -cos(player.yaw))
	var p2 := player.global_position + fwd * 26.0
	var at: Vector3 = world.ground_point(Vector2(p2.x, p2.z))
	add_child(dragon)
	dragon.global_position = at + Vector3(0, 0.05, 0)
	print("[game] dragon at %s (player spawn %s)" % [str(at.snapped(Vector3.ONE*0.1)), str(player.global_position.snapped(Vector3.ONE*0.1))])


func on_dragon_slain() -> void:
	hud.popup("Draalyyr is dead. The tower is yours.", Color(0.9, 0.8, 0.6))

func _spawn_guards() -> void:
	if not world.has_method("thief_sites"): return
	var sites: Array = world.thief_sites()
	for i in sites.size():
		var p: Vector2 = sites[i][0]
		var is_lord: bool = int(sites[i][1]) == 2
		var t: CharacterBody3D = (ThiefLordScript if is_lord else ThiefScript).new()
		t.game = self; t.world = world; t.player = player
		t.position = world.ground_point(p)
		add_child(t)
		t.stole.connect(_on_relic_stolen.bind(t))
		t.dropped.connect(_on_relic_dropped.bind(t))
		t.escaped.connect(_on_thief_escaped.bind(t))
		thieves.append(t)
		if is_lord:
			event("the thief lord")
			print("[game] the thief lord is here")

# ---------- the thieves who come for the relic ----------
## While she carries a relic, someone starts following her. He keeps his distance, rushes when he sees a chance and
## runs once he has it. Kill him and it falls; if he gets clean away it turns up back where it was found.
func _update_thieves(delta: float) -> void:
	for t in thieves.duplicate():
		if not is_instance_valid(t): thieves.erase(t)
	if GameState.relic_held and GameState.relic_stolen == "":
		_thief_t -= delta
		if _thief_t <= 0.0:
			_thief_t = randf_range(45.0, 80.0)
			_spawn_thief()
	else:
		_thief_t = maxf(_thief_t, 15.0)

func _spawn_thief() -> void:
	for i in 20:
		var a := randf() * TAU
		var d := randf_range(24.0, 34.0)
		var p := player.global_position + Vector3(cos(a), 0, sin(a)) * d
		if absf(p.x) > world.HALF - 8 or absf(p.z) > world.HALF - 8: continue
		if world.obstacles.is_blocked(Vector2(p.x, p.z), 0.8): continue
		var gp: Vector3 = world.ground_point(Vector2(p.x, p.z))
		if is_in_safe_zone(gp): continue
		var t: CharacterBody3D = ThiefScript.new()
		t.game = self; t.world = world; t.player = player
		t.position = gp
		add_child(t)
		t.stole.connect(_on_relic_stolen.bind(t))
		t.dropped.connect(_on_relic_dropped.bind(t))
		t.escaped.connect(_on_thief_escaped.bind(t))
		thieves.append(t)
		hud.popup("Someone is following her", Color(0.95, 0.8, 0.6))
		event("thief follows")
		return

func _on_relic_stolen(id: String, t: Node3D) -> void:
	GameState.relics_held = []
	GameState.relic_held = false
	GameState.relic_stolen = id
	if carried_relic:
		carried_relic.queue_free()
		carried_relic = null
	hud.show_banner("THE RELIC IS TAKEN.  HUNT HIM DOWN.", 4.5)
	save_progress()

func _on_relic_dropped(id: String, t: Node3D) -> void:
	GameState.relic_stolen = ""
	_place_relic_at(id, t.global_position + Vector3(0, 0.5, 0))
	hud.show_banner("THE RELIC FALLS.  TAKE IT BACK.", 4.0)
	event("relic recovered")

func _on_thief_escaped(id: String) -> void:
	GameState.relic_stolen = ""
	var at: Vector3 = _site_position(id) + Vector3(0, 0.6, 0)
	_place_relic_at(id, at)
	hud.show_banner("HE GOT AWAY.  IT WILL TURN UP WHERE IT WAS.", 4.5)
	event("thief escaped")

## Puts a loose relic back in the world (dropped by a thief, or returned to its site after he escapes).
func _place_relic_at(id: String, pos: Vector3) -> void:
	var r: Node3D = RelicScript.new()
	r.name = "Relic_" + id
	r.set_meta("site", id)
	add_child(r)
	r.global_position = pos
	r.float_y = pos.y
	relics.append(r)
	save_progress()

func _site_position(id: String) -> Vector3:
	if world.has_method("relic_positions"):
		for s in world.relic_positions():
			if String(s["id"]) == id: return s["pos"]
	if world.has_method("relic_position"): return world.relic_position()
	return player.global_position

# ---------- the relics: three of them, scattered across the valley ----------
## Places the relics this area still holds (the ones not yet returned or carried). The tower relic gets its
## pedestal; the drowned relic floats on the pond; the howling relic waits on the wolves' den slab.
func _setup_relics() -> void:
	if GameState.relic_held:
		_attach_relic_to_back()
	var sites: Array = []
	if world.has_method("relic_positions"):
		sites = world.relic_positions()
	elif world.has_method("relic_position"):
		sites = [{"id": "tower", "pos": world.relic_position() + Vector3(0, 1.35, 0)}]
	for s in sites:
		var id := String(s["id"])
		if Relics.is_returned(id) or Relics.is_held(id): continue
		var r: Node3D = RelicScript.new()
		r.name = "Relic_" + id
		r.set_meta("site", id)
		add_child(r)
		var pos: Vector3 = s["pos"]
		if id == "tower":
			var ped := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.32; cm.bottom_radius = 0.45; cm.height = 1.05; cm.radial_segments = 10
			ped.mesh = cm
			ped.material_override = load("res://materials/stone.tres")
			ped.position = pos + Vector3(0, -0.83, 0)
			ped.name = "Pedestal"
			add_child(ped)
			world.obstacles.add_cylinder(pos.x, pos.z, pos.y - 1.05, 0.45, 1.25, Layers.WORLD)
		r.global_position = pos
		r.float_y = pos.y
		# nothing hangs in the air: every relic is in the ground, and has to be dug out. If its site is in
		# the water, the dig spot is the nearest dry ground, because you cannot dig a river bed.
		var spot := _dry_ground_near(pos)
		r.bury(spot)
		relics.append(r)
		print("[game] relic buried: %s at %s" % [id, str(spot.snapped(Vector3.ONE * 0.1))])

## Dry ground close to a point, for burying something where she can actually reach it.
func _dry_ground_near(p: Vector3) -> Vector3:
	if not world.has_method("water_depth") or not world.has_method("ground_point"):
		return p
	if world.water_depth(p) < 0.04:
		return world.ground_point(Vector2(p.x, p.z))
	for ring in [3.0, 5.0, 7.0, 9.0, 12.0, 16.0, 22.0, 28.0, 32.0, 36.0, 42.0]:
		for i in 20:
			var a := TAU * i / 20.0
			var q := Vector2(p.x + cos(a) * ring, p.z + sin(a) * ring)
			var g: Vector3 = world.ground_point(q)
			if world.water_depth(g) < 0.04:
				return g
	return world.ground_point(Vector2(p.x, p.z))

func _attach_relic_to_back() -> void:
	var skel: Skeleton3D = player.model.find_child("GeneralSkeleton", true, false)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "UpperChest"
	skel.add_child(ba)
	carried_relic = RelicScript.new()
	carried_relic.set_carried(true)
	carried_relic.position = Vector3(0.0, 0.08, -0.2)   # model faces +Z, so her back is -Z
	ba.add_child(carried_relic)

## The nearest relic she could take right now (null if none is in reach).
func _nearest_relic() -> Node3D:
	var best: Node3D = null
	var bd := RELIC_REACH
	for r in relics:
		if not is_instance_valid(r): continue
		var d := Vector2(player.global_position.x - r.global_position.x, player.global_position.z - r.global_position.z).length()
		if d < bd: bd = d; best = r
	return best

func _relic_distance() -> float:
	var r := _nearest_relic()
	if r == null: return INF
	return Vector2(player.global_position.x - r.global_position.x, player.global_position.z - r.global_position.z).length()

func _update_relic_prompt() -> void:
	var near := _nearest_relic()
	var text := ""
	if near != null and not _pickup_busy and not busy:
		if near.buried:
			text = "E   Dig here" + ("" if near.digs == 0 else "   (%d/%d)" % [near.digs, near.DIG_PRESSES])
		else:
			text = "E   Take the relic"
	if text == "" and survival and not busy:
		text = survival.prompt_text
	hud.set_prompt(text)

## E on a buried relic: she kneels and digs. Three blows and it comes out of the earth.
var _dig_cd := 0.0

func dig_relic(r: Node3D) -> void:
	if r == null or _pickup_busy or busy or _dig_cd > 0.0: return
	# the wyrm is the gate on this relic: she cannot simply walk around it
	if dragon != null and is_instance_valid(dragon) and not dragon.is_dead():
		_dig_cd = 0.45
		hud.popup("Not while the wyrm lives.", Color(0.9, 0.45, 0.35))
		return
	_dig_cd = 0.45
	player.play_override("kneel", 1.4)
	var done: bool = r.dig_once()
	if done:
		hud.popup("Something was buried here", Color(0.62, 0.86, 1.0))
		event("relic dug up")
	else:
		hud.popup("Digging...", Color(0.78, 0.74, 0.62))
	await get_tree().create_timer(0.3).timeout
	if player.anim_override == "kneel": player.clear_override()

## E near the pedestal: she reaches out, the relic flies to her hand in a burst of light, then rides on her back.
## E near a relic: she reaches out, it flies to her hand in a burst of light, then rides on her back.
func take_relic() -> void:
	var r := _nearest_relic()
	if r == null or _pickup_busy or busy: return
	var id := String(r.get_meta("site", "tower"))
	_pickup_busy = true
	print("[game] relic taken: %s" % id)
	event("relic taken")
	event("relic taken " + id)
	player.controls_enabled = false
	player.auto_input = Vector2.ZERO
	var to := r.global_position - player.global_position
	player.model.rotation.y = atan2(to.x, to.z)
	player.play_override("pickup", 1.5)
	await get_tree().create_timer(0.55).timeout
	var hand: Vector3 = player.global_position + Vector3(0, 1.0, 0) + player.model.global_transform.basis.z * 0.35
	var tw := create_tween()
	tw.tween_property(r, "global_position", hand, 0.35).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_relic_burst(hand)
	hud.flash_white()
	var where := r.global_position
	relics.erase(r)
	r.queue_free()
	GameState.relics_held = [id]
	GameState.relic_held = true
	_attach_relic_to_back()
	save_progress()
	hud.show_banner("%s IS YOURS. RETURN IT TO THE ALTAR." % String(Relics.site(id).get("name", "the relic")).to_upper(), 5.0)
	# the dead stir: every zombie comes to see what woke them
	for z in zombies:
		z.state = z.INVESTIGATE
		z.last_known = where
		z._target = z.last_known
		z._lost_t = 0.0
	# and on a full-moon night, something howls back
	if day_night.is_full_moon(): event("howl answers")
	await get_tree().create_timer(0.7).timeout
	player.clear_override()
	player.controls_enabled = true
	_pickup_busy = false

func _relic_burst(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 48; p.lifetime = 1.1; p.explosiveness = 0.95
	var qm := QuadMesh.new(); qm.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.7, 0.92, 1.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 180.0
	p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1)); grad.set_color(1, Color(0.5, 0.8, 1.0, 0))
	p.color_ramp = grad
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

# ---------- objective + quest marker ----------
func _update_objective() -> void:
	var text := ""
	var target = null
	if won or busy:
		text = ""
	else:
		text = Relics.objective()
		var c := Relics.carried()
		if not c.is_empty():
			if world.has_method("altar_position"):
				target = world.ground_point(world.altar_position()) + Vector3(0, 1.2, 0)
			else:
				text += "   (M: map)"
		else:
			var n := Relics.next_site()
			if not n.is_empty():
				if String(n["area"]) == area_id:
					for r in relics:
						if is_instance_valid(r) and String(r.get_meta("site", "")) == String(n["id"]): target = r.global_position
				else:
					text += "   (M: map)"
		if Relics.returned() > 0 and text != "":
			text += "   [relics %d/%d]" % [Relics.returned(), Relics.count()]
	hud.set_objective(text)
	hud.set_marker(target, player.camera)

## A zombie's blow landed: stagger + red flash; the second hit knocks her down.
func _on_zombie_hit(z: Node3D) -> void:
	if busy: return
	hits_taken += 1
	_hit_heal_t = 25.0
	print("[game] zombie hit (%d/%d)" % [hits_taken, HITS_TO_KNOCKDOWN])
	hud.flash_hit()
	player.take_hit(z.global_position)
	survival.damage(20.0)
	if busy: return
	if hits_taken >= HITS_TO_KNOCKDOWN:
		hits_taken = 0
		await get_tree().create_timer(0.5).timeout
		knock_down("THEY DRAGGED YOU DOWN")

## New game: black screen, a line of text, then she wakes on the forest floor and stands as the camera rises.
func play_intro() -> void:
	busy = true
	print("[game] intro")
	player.controls_enabled = false
	player.auto_input = Vector2.ZERO
	hud.fade.color = Color(0, 0, 0, 1)
	hud.title.modulate.a = 0.0
	hud.subtitle.modulate.a = 0.0
	# she lies on the forest floor: the fall clip held on its last frame
	player.play_override("death", 1.0)
	player.anim.seek(player.anim.current_animation_length, true)
	player.anim.pause()
	player.cam_height_override = 0.45
	player.spring.spring_length = 1.6
	player.pitch = -1.05
	player.yaw = player.model.rotation.y + PI * 0.85
	await get_tree().create_timer(1.5).timeout
	print("[intro] text")
	hud.subtitle.text = "You don't remember how you got here."
	var tw := create_tween()
	tw.tween_property(hud.subtitle, "modulate:a", 1.0, 1.2)
	tw.tween_interval(2.4)
	tw.tween_property(hud.subtitle, "modulate:a", 0.0, 1.0)
	await tw.finished
	# fade in on her lying there, then she stands while the camera rises behind her
	var fade_in := create_tween()
	fade_in.tween_property(hud.fade, "color:a", 0.0, 2.2)
	await get_tree().create_timer(1.4).timeout
	print("[intro] stand")
	player.anim.play_backwards("death")
	var stand_time: float = player.anim.current_animation_length
	var cam := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam.tween_property(player, "cam_height_override", player.CAM_STAND, stand_time + 0.6)
	cam.tween_property(player.spring, "spring_length", 2.5, stand_time + 0.6)
	cam.tween_property(player, "pitch", -0.15, stand_time + 0.6)
	cam.tween_property(player, "yaw", player.model.rotation.y + PI, stand_time + 0.6)
	await get_tree().create_timer(stand_time).timeout
	player.clear_override()
	await cam.finished
	player.cam_height_override = -1.0
	GameState.intro_done = true
	print("[intro] done")
	event("intro done")
	if test_hooks_enabled() and OS.has_feature("web"): JavaScriptBridge.eval("window.__intro_done = true")
	save_progress()
	hud.show_banner(Relics.objective(), 3.5)
	player.controls_enabled = true
	busy = false

## M: open the parchment world map (pauses the game).
func open_map() -> void:
	if world_map or busy: return
	world_map = WorldMapScript.new()
	world_map.game = self
	world_map.current = area_id
	world_map.at_swamp = world.has_method("in_swamp") and world.in_swamp(player.global_position)
	if world_map.at_swamp: world_map.current = "swamp"
	world_map.closed.connect(func(): world_map = null; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	add_child(world_map)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

static func test_hooks_enabled() -> bool:
	return OS.is_debug_build() or OS.has_feature("test_hooks")

func _setup_player_light() -> void:
	var fill := OmniLight3D.new()  # faint cool fill so the player stays readable at night
	fill.light_color = Color(0.6, 0.7, 1.0); fill.omni_range = 7.0; fill.light_energy = 0.0
	fill.position = Vector3(0, 2.2, 0.6); fill.shadow_enabled = false
	fill.light_cull_mask = 2  # only lights the player model (layer 2) - no extra pass over the world
	for gi in player.model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).layers = 1 | 2
	player.add_child(fill)
	day_night.night_light = fill

## Web test hooks: index.html?phase=4&trail=0.2&stalker=8 reuse the screenshot hooks.
func _apply_url_params() -> void:
	if not OS.has_feature("web"): return
	var q := str(JavaScriptBridge.eval("window.location.search", true))
	if q.length() < 2: return
	for kv in q.substr(1).split("&"):
		var parts := kv.split("=")
		if parts.size() == 2: set_meta(parts[0], parts[1].uri_decode())
	await get_tree().process_frame
	_shot_setup()

func _place_lanterns() -> void:
	var holder := Node3D.new(); holder.name = "Lanterns"; add_child(holder)
	for spot in world.lantern_spots():
		var l: Node3D = LanternScript.new()
		l.index = lanterns.size()
		l.name = "Lantern%d" % l.index
		holder.add_child(l)
		l.position = world.ground_point(spot[0])
		l.rotation.y = spot[1]
		world.obstacles.add_cylinder(spot[0].x, spot[0].y, l.position.y - 0.2, 0.18, 2.8, Layers.WORLD)
		lanterns.append(l)
	print("[game] %s lanterns: %d" % [area_id, lanterns.size()])

## The trader's camp (forest only): his cart, crates, lantern and the man himself, a little way along the trail.
func _spawn_trader() -> void:
	if not world.has_method("trader_spot"): return
	var spot: Array = world.trader_spot()
	var t: Node3D = TraderScript.new()
	t.name = "Trader"
	t.game = self; t.world = world; t.player = player
	t.position = world.ground_point(spot[0])
	t.rotation.y = spot[1]
	add_child(t)
	trader = t
	print("[game] trader camp at %s" % str(t.global_position))

## The swamp on the western edge (forest only): water, reeds, mist, frogs and the wading rules.
func _spawn_swamp() -> void:
	if not world.has_method("swamp_center"): return
	swamp = SwampScript.new()
	swamp.name = "Swamp"
	swamp.game = self; swamp.world = world; swamp.player = player
	add_child(swamp)

func _on_phase_changed(i: int, _n: String) -> void:
	var on: bool = i >= 3  # lit from twilight until dawn
	for l in lanterns: l.set_lit(on)
	if stalker: stalker.set_active(on and not won)
	save_progress()

func is_in_safe_zone(p: Vector3) -> bool:
	for l in lanterns:
		if l.is_safe(p): return true
	if trader and trader.is_safe(p): return true
	return survival != null and survival.is_safe(p)

func respawn_point() -> Vector3:
	if GameState.respawn_tent and survival and survival.tent:
		return survival.tent.bed_point() + Vector3(0, 0.2, 0)
	var idx: int = GameState.respawn.get(area_id, -1)
	if idx < 0 or idx >= lanterns.size():
		return world.entrance()[0] + Vector3(0, 0.2, 0)
	var l: Node3D = lanterns[idx]
	var fwd: Vector3 = -l.global_transform.basis.x  # beside the lantern, inside its light
	var p := l.global_position + fwd * 1.8
	return world.ground_point(Vector2(p.x, p.z)) + Vector3(0, 0.2, 0)

func _face_respawn() -> void:
	if GameState.respawn_tent and survival and survival.tent:
		player.yaw = survival.tent.rotation.y + PI; player.model.rotation.y = player.yaw + PI
		return
	var idx: int = GameState.respawn.get(area_id, -1)
	var yaw: float = world.entrance()[1] if idx < 0 else lanterns[idx].rotation.y
	player.yaw = yaw
	player.model.rotation.y = yaw + PI

func _update_lanterns() -> void:
	if has_meta("_nolights"): return
	var pp := player.global_position
	var lit_sorted: Array = []
	for l in lanterns:
		var d := Vector2(pp.x - l.global_position.x, pp.z - l.global_position.z).length()
		if d < LanternScript.SAFE_RADIUS and GameState.respawn.get(area_id, -1) != l.index and not busy:
			GameState.respawn[area_id] = l.index  # touching a lantern makes it the respawn point
			GameState.respawn_tent = false
			save_progress()
		if l.lit: lit_sorted.append([d, l])
		else: l.set_real_light(false)
	lit_sorted.sort_custom(func(a, b): return a[0] < b[0])
	for k in lit_sorted.size():
		lit_sorted[k][1].set_real_light(k < REAL_LIGHTS and lit_sorted[k][0] < 30.0)
	# no real lantern lights (each omni costs ~10 fps on the web): warm the player's own fill light instead
	var warm := 0.0
	if lit_sorted.size() > 0: warm = clampf(1.0 - (lit_sorted[0][0] - 3.0) / 5.0, 0.0, 1.0)
	if survival: warm = maxf(warm, survival.fire_warmth())
	day_night.lantern_warmth = warm

func _process(delta: float) -> void:
	GameState.time = day_night.time
	GameState.day = day_night.day
	hud.set_phase(day_night.phase_name() + ("   FULL MOON" if day_night.is_full_moon() and day_night.is_dark() else ""), day_night.phase_progress())
	_update_lanterns()
	_update_danger(delta)
	_update_altar()
	_update_moon()
	_update_thieves(delta)
	hud.set_hidden(player_hidden())
	_dig_cd = maxf(_dig_cd - delta, 0.0)
	# a relic on her back is a weight: the walk back to the altar is the price of it
	player.relic_mult = 0.82 if GameState.relic_held else 1.0
	_update_relic_prompt()
	_update_objective()
	if hits_taken > 0:
		_hit_heal_t -= delta
		if _hit_heal_t <= 0.0: hits_taken = 0
	if _trace_on: _trace(delta)
	if _js_cb != null: _publish_status(delta)
	if player.pilot_target != null: _pilot_evade()
	_save_timer += delta
	if _save_timer > 20.0: save_progress()

func save_progress() -> void:
	_save_timer = 0.0
	if not is_inside_tree() or won: return
	GameState.time = day_night.time
	GameState.day = day_night.day
	if survival: survival.sync_state()
	GameState.save()

# ---------- the altar (forest only) ----------
func _altar_distance() -> float:
	var a: Vector2 = world.altar_position()
	return Vector2(player.global_position.x - a.x, player.global_position.z - a.y).length()

func _update_altar() -> void:
	if won or not world.has_method("altar_position"): return
	var d := _altar_distance()
	var day: bool = not day_night.is_dark()
	var hint := ""
	if d < ALTAR_HINT_RANGE and not busy:
		if day: hint = "It only answers in the dark."
		elif not GameState.relic_held:
			if Relics.returned() >= Relics.count(): hint = "The valley is whole."
			else: hint = "It needs what was taken."
	hud.set_hint(hint, 1.0 if hint != "" else 0.0)
	if not day and not busy and d < ALTAR_REACH and GameState.relic_held:
		_return_relic()

## A relic comes home: it leaves her back and settles on the altar, light rises, the land heals a little more.
func _return_relic() -> void:
	if busy or not GameState.relic_held: return
	busy = true
	var site := Relics.carried()
	var id := String(site.get("id", "tower"))
	print("[game] relic returned: %s (%d/%d)" % [id, Relics.returned() + 1, Relics.count()])
	event("relic returned " + id)
	player.controls_enabled = false
	player.auto_input = Vector2.ZERO
	stalker.set_active(false)
	for z in zombies: z.set_physics_process(false)
	hud.set_hint("", 0.0)
	var altar_top: Vector3 = world.ground_point(world.altar_position()) + Vector3(0, 1.45, 0)
	var to := altar_top - player.global_position
	player.model.rotation.y = atan2(to.x, to.z)
	player.play_override("interact", 0.8)
	var r: Node3D = RelicScript.new()
	add_child(r)
	r.global_position = carried_relic.global_position if carried_relic else player.global_position + Vector3(0, 1.4, 0)
	if carried_relic: carried_relic.visible = false
	r.set_process(false)
	var tw := create_tween()
	tw.tween_property(r, "global_position", altar_top, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	r.set_process(true)
	r.position = altar_top
	var beam := _altar_beam(altar_top - Vector3(0, 0.6, 0))
	var rise := create_tween().set_parallel(true)
	rise.tween_method(func(v): beam.material_override.set_shader_parameter("rise", v), 0.0, 1.0, 2.6)
	rise.tween_property(beam, "scale", Vector3(1.5, 1.0, 1.5), 2.6)
	# the land answers at once: grass, colour, a little more life in the air
	GameState.relics_held = []
	GameState.relic_held = false
	GameState.relics_returned.append(id)
	if carried_relic:
		carried_relic.queue_free()
		carried_relic = null
	world.set_heal(Relics.heal_level())
	day_night.heal = Relics.heal_level()
	if survival and survival.spells: survival.spells.refill()
	save_progress()
	hud.flash_white()
	var n := Relics.returned()
	hud.show_banner(Relics.HEAL_LINES[mini(n, Relics.HEAL_LINES.size()) - 1], 5.0)
	game_heal_burst(altar_top)
	await get_tree().create_timer(2.8).timeout
	if Relics.returned() >= Relics.count():
		_win()
		return
	player.clear_override()
	player.controls_enabled = true
	stalker.set_active(day_night.is_dark())
	for z in zombies: z.set_physics_process(true)
	busy = false

## A small green-and-white burst of life around a relic coming home.
func game_heal_burst(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 60; p.lifetime = 2.2; p.explosiveness = 0.7
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.6, 1.0, 0.55)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 120.0
	p.initial_velocity_min = 0.8; p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, 1.2, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.6
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)

## The ending: the last relic is home, the land comes back all at once, and the valley remembers.
func _win() -> void:
	won = true
	busy = true
	print("[game] the valley remembers")
	event("won")
	player.controls_enabled = false
	player.auto_input = Vector2.ZERO
	stalker.set_active(false)
	for z in zombies: z.set_physics_process(false)
	hud.set_hint("", 0.0)
	hud.set_objective("")
	GameState.clear()
	GameState.won = true
	world.set_heal(1.0)
	day_night.heal = 1.0
	await get_tree().create_timer(2.2).timeout
	var white := ColorRect.new()
	white.color = Color(0.9, 0.95, 1.0, 0.0)
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(white)
	hud.move_child(white, hud.fade.get_index())
	var wt := create_tween()
	wt.tween_property(white, "color:a", 1.0, 1.8)
	await wt.finished
	hud.fade.color = Color(0, 0, 0, 0)
	await hud.show_card("THE VALLEY REMEMBERS", "THE FORGOTTEN \u2014 CHAPTER I COMPLETE", 1.8).finished
	hud.show_footer("Press R to restart")

## A column of pale light that climbs out of the altar into the sky (additive, ignores fog).
func _altar_beam(base: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4; cm.bottom_radius = 0.55; cm.height = 60.0; cm.radial_segments = 24; cm.cap_top = false; cm.cap_bottom = false
	mi.mesh = cm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;\nuniform float rise = 0.0;\nvoid fragment() {\n\tfloat h = 1.0 - UV.y;\n\tfloat front = smoothstep(rise + 0.02, rise - 0.08, h);\n\tfloat fall = pow(1.0 - h, 1.6);\n\tfloat edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);\n\tfloat flick = 0.85 + 0.15 * sin(TIME * 9.0 + UV.y * 40.0);\n\tALBEDO = vec3(0.65, 0.85, 1.0) * (0.25 + 0.75 * (1.0 - edge)) * flick;\n\tALPHA = front * fall * 0.9;\n}"
	sm.shader = sh
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = base + Vector3(0, 30.0, 0)
	# motes rising with it
	var p := CPUParticles3D.new()
	p.amount = 90; p.lifetime = 3.5
	var qm := QuadMesh.new(); qm.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.75, 0.9, 1.0)
	qm.material = m
	p.mesh = qm
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.2
	p.direction = Vector3.UP; p.spread = 12.0
	p.initial_velocity_min = 2.0; p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, 1.0, 0)
	add_child(p)
	p.global_position = base
	return mi

# ---------- senses: can a monster notice the player? ----------
var _ray := PhysicsRayQueryParameters3D.new()

## Concealment multiplier on sight range: crouching helps; crouching in the dark (no lantern) or in tall grass helps more.
func concealment() -> float:
	if not player.crouched: return 1.0
	if world.has_method("in_tall_grass") and world.in_tall_grass(player.global_position): return 0.3
	if day_night.is_dark() and not _in_lantern_light(player.global_position): return 0.3
	return 0.55

func _in_lantern_light(p: Vector3) -> bool:
	for l in lanterns:
		if l.lit and Vector2(p.x - l.global_position.x, p.z - l.global_position.z).length() < l.SAFE_RADIUS + 3.0: return true
	return false

const HUNTER_STANDING := 35.0   # the stalker senses an upright player (standing or walking) this far, through trees
const HUNTER_CROUCHED := 20.0   # crouched and moving slowly: only with a clear line of sight (less in the dark)

## True if the monster hears her (noise radius) or sees her (range x concealment, unobstructed ray to her chest;
## standing she is also seen over low cover via a head ray).
## The stalker (hunter): an upright player within 35 m is sensed even through trees; crouched, it needs a clear
## line within 20 m (about 11 m in the dark); crouched in cover she is never sensed.
func monster_detects(monster: Node3D, sight_range: float, hear_scale := 1.0, hunter := false) -> bool:
	if busy: return false
	var eye: Vector3 = monster.eye_position()
	var chest: Vector3 = player.chest_position()
	var d := eye.distance_to(chest)
	if d < 2.0: return true
	if d < player.noise_radius() * hear_scale: return true
	if hunter:
		if not player.crouched: return d < HUNTER_STANDING
		return d < HUNTER_CROUCHED * concealment() / 0.55 and _clear_line(eye, chest, monster)
	if d > sight_range * concealment(): return false
	if _clear_line(eye, chest, monster): return true
	if not player.crouched and _clear_line(eye, player.global_position + Vector3(0, 1.6, 0), monster): return true
	return false

func _clear_line(a: Vector3, b: Vector3, monster: Node3D) -> bool:
	_ray.from = a; _ray.to = b
	_ray.collision_mask = Layers.SIGHT
	_ray.exclude = [monster.get_rid(), player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()

## Hidden = crouched and no active monster can sense her.
func player_hidden() -> bool:
	if not player.crouched: return false
	for m in monsters():
		if m.detects: return false
	return true

func monsters() -> Array:
	var out: Array = []
	if stalker and stalker.active: out.append(stalker)
	out.append_array(zombies)
	for w in werewolves:
		if is_instance_valid(w) and not w.dead: out.append(w)
	return out

# ---------- danger feedback: vignette + heartbeat ----------
func danger_level() -> float:
	if busy: return 0.0
	var best := 0.0
	for m in monsters():
		var d: float = m.distance_to_player()
		best = maxf(best, clampf(1.0 - (d - 2.0) / m.danger_range(), 0.0, 1.0))
	if survival:
		for a in survival.animals:
			var r: float = a.danger_range()
			if r > 0.0: best = maxf(best, clampf(1.0 - (a.distance_to_player() - 2.0) / r, 0.0, 1.0) * 0.45)
	return best

func _update_danger(delta: float) -> void:
	var danger := danger_level()
	_beat_timer -= delta
	_pulse = maxf(_pulse - delta * 3.0, 0.0)
	if danger > 0.02 and _beat_timer <= 0.0:
		_beat_timer = lerpf(1.25, 0.42, danger)
		heartbeat.volume_db = linear_to_db(clampf(0.15 + danger * 0.85, 0.0, 1.0))
		heartbeat.pitch_scale = lerpf(0.9, 1.15, danger)
		heartbeat.play()
		_pulse = 1.0
	hud.set_danger(danger * 0.95, _pulse)

## Synthesised "lub-dub": two low decaying thumps (no audio files needed).
func _make_heartbeat() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.55)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for beat in [[0.0, 1.0, 55.0], [0.2, 0.7, 48.0]]:
			var bt: float = t - beat[0]
			if bt >= 0.0:
				s += beat[1] * sin(TAU * beat[2] * bt * (1.0 - bt * 0.8)) * exp(-bt * 18.0) * minf(bt * 400.0, 1.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.stereo = false; w.data = data
	return w

# ---------- caught / knocked down ----------
func _on_caught() -> void:
	await knock_down("YOU WERE FORGOTTEN")

## Fade out with a title, respawn at the last lantern (or the area entrance), fade back in.
func knock_down(title: String) -> void:
	if busy: return
	busy = true
	print("[game] %s (deaths=%d)" % [title.to_lower(), GameState.deaths + 1])
	event("knocked down: " + title.to_lower())
	player.controls_enabled = false
	player.auto_input = Vector2.ZERO
	await hud.show_card(title, "", 1.0).finished
	await get_tree().create_timer(2.0).timeout
	GameState.deaths += 1
	player.teleport(respawn_point())
	_face_respawn()
	save_progress()
	if stalker.active:
		stalker.relocate(stalker.SPAWN_DIST)
		stalker.grace = 8.0
	_after_respawn()
	survival.on_respawn()
	await hud.hide_card(1.2).finished
	player.controls_enabled = true
	busy = false

## After a respawn the zombies shamble back to their posts.
func _after_respawn() -> void:
	hits_taken = 0
	for z in zombies: z.reset_home()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_T and not busy and test_hooks_enabled():
			day_night.skip_phase()  # test builds only: jump to the next phase
		elif event.physical_keycode == KEY_R and won:
			restart()
		elif event.physical_keycode == KEY_M and not won:
			open_map()
		elif event.physical_keycode == KEY_E:
			if _nearest_relic() != null: take_relic()
			elif not busy: survival.interact()

func restart() -> void:
	print("[game] restart")
	GameState.new_game()

# ---- test-build JS bridge: window.__cmd("...") drives the autopilot, window.__status / __events report state ----
var _js_cb
var _status_t := 0.0

func _setup_js_commands() -> void:
	if not OS.has_feature("web"): return
	_js_cb = JavaScriptBridge.create_callback(_on_js_cmd)
	var win = JavaScriptBridge.get_interface("window")
	win.__cmd = _js_cb
	JavaScriptBridge.eval("window.__events = window.__events || []")
	event("ready " + area_id)

## Test builds: record a milestone for the browser harness (and print it).
func event(msg: String) -> void:
	print("[event] " + msg)
	if test_hooks_enabled() and OS.has_feature("web"):
		JavaScriptBridge.eval("(window.__events = window.__events || []).push(%s)" % JSON.stringify(msg))

func _on_js_cmd(args: Array) -> void:
	var parts := String(args[0]).split(" ", false)
	if parts.is_empty(): return
	match parts[0]:
		"pilot":
			var tgt := Vector3.ZERO
			match parts[1]:
				"relic": tgt = world.relic_position() + Vector3(0, 0, 1.3)
				"entrance": tgt = world.entrance()[0]
				"altar": tgt = world.ground_point(world.altar_position() + Vector2(0, 1.5))
				_:
					var v := parts[1].split(",")
					tgt = world.ground_point(Vector2(float(v[0]), float(v[1])))
			player.pilot_field = world.obstacles
			player.pilot_crouch = parts.has("crouch")
			player.pilot_sprint = parts.has("sprint")
			player.pilot_hold = _pilot_should_hold if parts.has("careful") else Callable()
			_pilot_goal = null
			player._pilot_steer.reset()
			player.pilot_target = tgt
			if not player.pilot_arrived.is_connected(_on_pilot_arrived): player.pilot_arrived.connect(_on_pilot_arrived)
		"stop": player.pilot_target = null
		"surv": survival.test_cmd(parts.slice(1))
		"save": save_progress()
		"tscale": day_night.speed = float(parts[1])

## Careful autopilot (sneaking like a player would): hold still while a zombie within 9 m faces her.
func _pilot_should_hold() -> bool:
	for z in zombies:
		var to: Vector3 = player.global_position - z.global_position; to.y = 0
		var d := to.length()
		if d > 7.5 or d < 0.01: continue
		var facing := Vector3(sin(z.rotation.y), 0, cos(z.rotation.y))
		if facing.dot(to / d) > 0.1: return true
	return false

## Careful autopilot: a zombie wandering within 4.5 m -> back away from it, then resume the goal.
var _pilot_goal = null
func _pilot_evade() -> void:
	if not player.pilot_hold.is_valid() or player.pilot_target == null: return
	if _pilot_goal != null: return
	for z in zombies:
		var to: Vector3 = player.global_position - z.global_position; to.y = 0
		var d := to.length()
		if d < 4.5 and d > 0.01:
			_pilot_goal = player.pilot_target
			var away: Vector3 = player.global_position + to / d * 9.0
			if world.obstacles.is_blocked(Vector2(away.x, away.z), 0.5):
				away = player.global_position + (to / d).rotated(Vector3.UP, PI * 0.5) * 9.0
			player._pilot_steer.reset()
			player.pilot_target = world.ground_point(Vector2(away.x, away.z))
			return

func _on_pilot_arrived() -> void:
	if _pilot_goal != null:
		player.pilot_target = _pilot_goal  # evaded: resume the goal
		_pilot_goal = null
		player._pilot_steer.reset()
		return
	event("arrived")

func _publish_status(delta: float) -> void:
	_status_t -= delta
	if _status_t > 0.0 or not OS.has_feature("web"): return
	_status_t = 0.25
	var pp := player.global_position
	var s := {"area": area_id, "phase": day_night.phase_name(), "relic": GameState.relic_held, "relics_returned": Relics.returned(), "heal": snappedf(Relics.heal_level(), 0.01), "busy": busy, "won": won,
		"x": snappedf(pp.x, 0.1), "z": snappedf(pp.z, 0.1), "hits": hits_taken, "deaths": GameState.deaths,
		"pilot": player.pilot_target != null, "stalker": snappedf(stalker.distance_to_player(), 0.1) if stalker.active else -1.0,
		"danger": snappedf(danger_level(), 0.01), "hidden": player_hidden(),
		"in_swamp": (world.has_method("in_swamp") and world.in_swamp(pp)), "coins": GameState.coins,
		"day": GameState.day, "full_moon": day_night.is_full_moon(), "wolves": werewolves.size()}
	s.merge(survival.status())
	JavaScriptBridge.eval("window.__status = %s" % JSON.stringify(s))

# ---- test scenes for browser checks (Step 0) ----
var _trace_on := false
var _trace_t := 0.0
var _peak_y := 0.0
var _test_trunk := Vector3.ZERO
var _test_log := Vector2.ZERO
var _test_dir := Vector2.ZERO

func _test_scene(which: String) -> void:
	if not "trail" in world: return
	var tr: PackedVector2Array = world.trail
	var tp := tr[int(tr.size() * 0.42)]
	for o in world.obstacles.query(tp, 12.0):
		if o.z > 0.6 and o.z < 1.1: _test_trunk = o; break
	var tc: Vector3 = world.ground_point(Vector2(_test_trunk.x, _test_trunk.y))
	var out := Vector3(tp.x - tc.x, 0, tp.y - tc.z).normalized()
	match which:
		"trunk":
			var s := tc + out * (_test_trunk.z + 2.5)
			player.teleport(world.ground_point(Vector2(s.x, s.z)) + Vector3(0, 0.2, 0))
			var d := tc - s
			player.yaw = atan2(-d.x, -d.z); player.model.rotation.y = player.yaw + PI
		"log":
			_test_log = world.trail_logs[1]
			var li := 0
			for i in tr.size():
				if tr[i].distance_to(_test_log) < 0.6: li = i; break
			_test_dir = (tr[li + 4] - tr[li - 4]).normalized()
			player.teleport(world.ground_point(tr[li - 5]) + Vector3(0, 0.2, 0))
			var f := tr[li + 6] - tr[li - 5]
			player.yaw = atan2(-f.x, -f.y); player.model.rotation.y = player.yaw + PI
		"hide":
			var h := tc + out * (_test_trunk.z + 0.7)
			player.teleport(world.ground_point(Vector2(h.x, h.z)) + Vector3(0, 0.2, 0))
			player.yaw = atan2(-out.x, -out.z) + PI * 0.75
			player.model.rotation.y = atan2(out.x, out.z) + PI
			var sp := tc - out * (_test_trunk.z + 14.0)
			stalker.global_position = world.ground_point(Vector2(sp.x, sp.z)) + Vector3(0, 0.1, 0)
			stalker.grace = 9999.0
			stalker.state = stalker.HUNT

func _trace(delta: float) -> void:
	_peak_y = maxf(_peak_y, player.global_position.y - world.height(player.global_position.x, player.global_position.z))
	_trace_t -= delta
	if _trace_t > 0.0: return
	_trace_t = 0.1
	var pp := player.global_position
	var trunk_d := Vector2(pp.x - _test_trunk.x, pp.z - _test_trunk.y).length()
	var log_p := 0.0
	if _test_dir != Vector2.ZERO: log_p = (Vector2(pp.x, pp.z) - _test_log).dot(_test_dir)
	print("[trace] area=%s peak=%.2f jumps=%d trunk_d=%.2f trunk_r=%.2f log_prog=%.2f y=%.2f crouch=%s hidden=%s st_state=%d st_detects=%s st_dist=%.1f px=%.1f pz=%.1f%s" % [
		area_id, _peak_y, player.jump_count, trunk_d, _test_trunk.z, log_p, pp.y - world.height(pp.x, pp.z), player.crouched, player_hidden(),
		stalker.state, stalker.detects, stalker.distance_to_player(), pp.x, pp.z, _trace_extra()])

## Extra trace fields: the first zombie's state/distance and hits taken.
func _trace_extra() -> String:
	if zombies.is_empty(): return ""
	var z: Node3D = zombies[0]
	return " z_state=%d z_detects=%s z_dist=%.1f hits=%d busy=%s" % [z.state, z.detects, z.distance_to_player(), hits_taken, busy]

# ---- automated screenshot hooks (tools/shot.gd sets metas; web URL params in test builds) ----
func _shot_setup() -> void:
	var pos := String(get_meta("pos", ""))
	if pos != "":
		var v := pos.split(",")
		player.teleport(world.ground_point(Vector2(float(v[0]), float(v[1]))) + Vector3(0, 0.2, 0))
	if world.has_method("water_depth"):
		print("[shot] player at %s water_depth=%.2f" % [player.global_position.snapped(Vector3.ONE * 0.1), world.water_depth(player.global_position)])
	else:
		print("[shot] player at %s" % str(player.global_position.snapped(Vector3.ONE * 0.1)))
	if has_meta("trail") and "trail" in world:  # stand on the trail at fraction t, facing along it
		var tr: PackedVector2Array = world.trail
		var i := clampi(int(float(get_meta("trail")) * (tr.size() - 1)), 1, tr.size() - 2)
		player.teleport(world.ground_point(tr[i]) + Vector3(0, 0.2, 0))
		var f := tr[i + 1] - tr[i - 1]
		player.yaw = atan2(-f.x, -f.y)
		player.model.rotation.y = player.yaw + PI
	if has_meta("phase"): day_night.set_phase(int(get_meta("phase")))
	if has_meta("yaw"): player.yaw = deg_to_rad(float(get_meta("yaw"))); player.model.rotation.y = player.yaw + PI
	if has_meta("front"):  # look at her from the front (weapon checks): her facing stays, the camera swings round
		player.yaw = player.model.rotation.y + deg_to_rad(float(get_meta("front")))
	if has_meta("pitch"): player.pitch = deg_to_rad(float(get_meta("pitch")))
	if has_meta("walk"): player.auto_input = Vector2(0, -1)
	if has_meta("sprint"): player.auto_sprint = true
	if has_meta("orbit"): player.cam_orbit = deg_to_rad(float(get_meta("orbit")))
	if has_meta("stalker"):  # place the stalker at distance d in front of the camera
		var d := float(get_meta("stalker"))
		var f: Vector3 = -player.camera.global_transform.basis.z; f.y = 0; f = f.normalized()
		var sp: Vector3 = player.global_position + f * d
		stalker.grace = 999.0
		stalker.global_position = world.ground_point(Vector2(sp.x, sp.z))
		stalker.rotation.y = atan2(-f.x, -f.z)
	if has_meta("caught"): _on_caught()
	if has_meta("scene"): _test_scene(String(get_meta("scene")))
	if has_meta("trace"): _trace_on = true
	if has_meta("perf"):  # perf experiments: comma list of nolights,noshadow,nostalker,noai,novig,nofill
		var f := String(get_meta("perf"))
		if "nolights" in f:
			for l in lanterns: l.light.visible = false; l.set_process(false)
			set_meta("_nolights", true)
		if "noshadow" in f: $Sun.shadow_enabled = false
		if "lampnoplayer" in f:
			for gi in player.model.find_children("*", "GeometryInstance3D", true, false): (gi as GeometryInstance3D).layers = 2
			for l in lanterns: l.light.light_cull_mask = 0xFFFFF & ~4 & ~2
		if "nostalker" in f: stalker.visible = false
		if "noai" in f: stalker.set_physics_process(false)
		if "novig" in f: hud.vignette.visible = false
		if "nosurv" in f:
			survival.process_mode = Node.PROCESS_MODE_DISABLED; survival.visible = false
		if "noanimals" in f:
			for a in survival.animals: a.process_mode = Node.PROCESS_MODE_DISABLED; a.visible = false
		if "noforage" in f:
			for c in survival.get_children():
				if c is MultiMeshInstance3D: c.visible = false
		if "nofill" in f: day_night.night_light.visible = false; day_night.night_light = null
	if has_meta("altar") and world.has_method("altar_position"):  # stand d metres south of the altar, facing it
		var d := float(get_meta("altar"))
		player.teleport(world.ground_point(world.altar_position() + Vector2(0, d)) + Vector3(0, 0.2, 0))
		player.yaw = 0.0; player.model.rotation.y = PI
	if has_meta("overview"):
		var c := Camera3D.new(); add_child(c)
		var o := String(get_meta("overview")).split(",")
		c.position = Vector3(float(o[0]), float(o[1]), float(o[2]))
		c.look_at(Vector3(float(o[3]), float(o[4]), float(o[5])))
		c.far = 900.0; c.current = true
	if has_meta("nofog"): $WorldEnvironment.environment.fog_enabled = false
	if has_meta("zombie") and zombies.size() > 0:  # pose check: zombie 0 at d metres in front, walking in place
		var d := float(get_meta("zombie"))
		var f: Vector3 = -player.camera.global_transform.basis.z; f.y = 0; f = f.normalized()
		var z: CharacterBody3D = zombies[0]
		var zp: Vector3 = player.global_position + f * d
		z.global_position = world.ground_point(Vector2(zp.x, zp.z))
		z.rotation.y = atan2(-f.x, -f.z) + float(get_meta("zyaw", "0"))
		z.set_physics_process(false)
		z._sleeping = false; z.anim.active = true
		z.anim.play("walk"); z.anim.speed_scale = 0.6
		z.set_process(true)
	if has_meta("zscene") and zombies.size() > 0:  # sneak test: zombie 0 alone on open road, player 8 m behind it
		var tr: PackedVector2Array = world.road
		var c: Vector2 = tr[int(tr.size() * 0.7)]
		for o in zombies.slice(1): o.global_position = Vector3(90, 0, 90); o.set_physics_process(false); o.visible = false
		var z: CharacterBody3D = zombies[0]
		z.home = world.ground_point(c); z.reset_home(); z.rotation.y = 0.0
		player.teleport(world.ground_point(c + Vector2(0, -8)) + Vector3(0, 0.2, 0))
		player.yaw = -PI * 0.5; player.model.rotation.y = player.yaw + PI   # camera looks +X: D/A strafe along the road
		player.yaw = PI * 0.75
	if has_meta("relic") and relics.size() > 0:  # stand in front of the first relic of this area, facing it
		var rp: Vector3 = (relics[0] as Node3D).global_position
		player.teleport(world.ground_point(Vector2(rp.x, rp.z + 1.4)) + Vector3(0, 0.2, 0))
		player.yaw = 0.0; player.model.rotation.y = PI
	if has_meta("take"): take_relic()
	if has_meta("held"):
		var hid := String(get_meta("held"))
		GameState.relics_held = ["tower" if hid == "1" else hid]
		GameState.relic_held = true
		if carried_relic == null: _attach_relic_to_back()
	if has_meta("intro"): play_intro()
	if has_meta("map"): open_map()
	if has_meta("give"):
		for kv in String(get_meta("give")).split(","):
			var p := kv.split(":")
			survival.test_cmd(["give", p[0], p[1] if p.size() > 1 else "1"])
	if has_meta("hand"):
		survival.test_cmd(["give", String(get_meta("hand")), "1"])
		survival.test_cmd(["hand", String(get_meta("hand"))])
	if has_meta("aim"): survival.weapons.start_aim()
	if has_meta("fishfight"): survival.test_cmd(["fishfight"])
	if has_meta("wolves"):  # put two wolves in front of her (screenshot checks)
		var wd := float(get_meta("wolves"))
		var wf: Vector3 = -player.camera.global_transform.basis.z
		wf.y = 0
		wf = wf.normalized()
		for i in 2:
			var wp: Vector3 = player.global_position + wf * (wd + i * 2.5) + wf.cross(Vector3.UP) * (i * 2.0 - 1.0)
			wp = world.ground_point(Vector2(wp.x, wp.z))
			var ww: CharacterBody3D = WerewolfScript.new()
			ww.game = self; ww.world = world; ww.player = player
			ww.position = wp
			add_child(ww)
			ww.bit.connect(_on_wolf_bite.bind(ww))
			ww.died.connect(_on_wolf_died.bind(ww))
			ww.appear(wp)
			werewolves.append(ww)
	if has_meta("heal"):  # pretend N relics are home (screenshots of the healing land)
		GameState.relics_returned = []
		for i in mini(int(get_meta("heal")), Relics.count()): GameState.relics_returned.append(String(Relics.ALL[i]["id"]))
		if world.has_method("set_heal"): world.set_heal(Relics.heal_level())
		day_night.heal = Relics.heal_level()
		day_night._apply()
	if has_meta("first"): player.set_camera_mode(true)
	if has_meta("inreeds"):  # stand inside a reed clump (screenshot checks of the bending grass)
		var reeds: MultiMeshInstance3D = swamp.get_node_or_null("Reeds") if swamp else null
		if reeds:
			var best := Vector3.ZERO
			var bd := INF
			for i in reeds.multimesh.instance_count:
				var xf: Transform3D = reeds.multimesh.get_instance_transform(i)
				var d: float = xf.origin.distance_to(player.global_position)
				if d < bd: bd = d; best = xf.origin
			player.teleport(best + Vector3(0.5, 0.25, 1.6))
			player.yaw = 0.0
			player.model.rotation.y = PI
	if has_meta("walk"): player.auto_input = Vector2(0, -1)
	if has_meta("ward"): survival.spells.cast_ward()
	if has_meta("freeze"):  # put the garrison back at its posts and hold it there (screenshot checks)
		if world.has_method("thief_sites"):
			var sites: Array = world.thief_sites()
			for i in mini(sites.size(), thieves.size()):
				var gt: Node3D = thieves[i]
				gt.set_physics_process(false)
				gt.global_position = world.ground_point(sites[i][0])
				gt.rotation.y = PI
	if has_meta("thief"):  # a thief standing d metres in front of her (screenshot checks)
		var td := float(get_meta("thief"))
		var tf: Vector3 = -player.camera.global_transform.basis.z
		tf.y = 0
		tf = tf.normalized()
		var tp: Vector3 = player.global_position + tf * td
		var tt: CharacterBody3D = ThiefScript.new()
		tt.game = self; tt.world = world; tt.player = player
		tt.position = world.ground_point(Vector2(tp.x, tp.z))
		add_child(tt)
		tt.set_physics_process(false)
		thieves.append(tt)
	if has_meta("herd"): survival.test_cmd(["herd", get_meta("herd")])
	if has_meta("carry"): survival.test_cmd(["carrynow"])
	if has_meta("pack"): survival.test_cmd(["pack", get_meta("pack")])
	if has_meta("travel"):
		open_map()
		world_map.try_travel(String(get_meta("travel")))
	_area_shot_setup()

## Areas add their own test hooks here.
func _area_shot_setup() -> void:
	pass
