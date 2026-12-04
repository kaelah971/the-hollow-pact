extends Node3D
## What she holds and how she hurts things with it. The number keys 1-4 take the knife, the bow, the rifle or the
## fishing rod in hand (only what her backpack actually contains).
##   Bow  : hold the right mouse button to aim (camera zooms over her shoulder, crosshair), left click looses an
##          arrow on an arc. Arrows stick where they land and can often be picked back up.
##   Rifle: one loud, heavy shot. Hits instantly, kills a zombie, and the noise carries: the dead and the stalker
##          come to look.
##   Knife: handled by survival.slash().
## Ammo of the weapon in hand shows in the HUD (arrows / bullets / bait).

const BOW_DAMAGE := 2
const BOW_SPEED := 30.0
const ARROW_GRAVITY := 9.0
const ARROW_LIFE := 6.0
const BOW_COOLDOWN := 0.55
const GUN_DAMAGE := 6
const GUN_RANGE := 70.0
const GUN_COOLDOWN := 1.1
const AIM_SPRING := 1.15
const AIM_FOV := 52.0
const AIM_SPEED := 0.55
const NOISE_RADIUS := 65.0        # a rifle shot is heard this far

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node
var hud: CanvasLayer

var aiming := false
var _cd := 0.0
var _props := {}                  # "bow" / "gun" / "rod" -> Node3D in her hand
var _spring0 := 2.5
var _fov0 := 70.0
var _muzzle: Sprite3D
var _shot_player: AudioStreamPlayer3D
var _snd := {}

static var _arrow_mesh: ArrayMesh
static var _wav := {}

func _ready() -> void:
	_spring0 = player.spring.spring_length
	_fov0 = player.camera.fov
	_snd["gun"] = _noise_burst(0.45, 0.35, 900.0, 0.55)
	_snd["bow"] = _noise_burst(0.16, 0.9, 2600.0, 0.28)
	_shot_player = AudioStreamPlayer3D.new()
	_shot_player.max_distance = 60.0
	_shot_player.unit_size = 6.0
	_shot_player.position.y = 1.4
	add_child(_shot_player)
	_build_props()
	sync_hand()

# --------------------------------------------------------------------------------------------- the things in her hand
## Attaches a baked Meshy prop to her right hand, centred on the grip and scaled to a real size.
func _prop(id: String, mesh_path: String, tex_path: String, len: float, rot: Vector3, off: Vector3, grip: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.name = id
	var mi := MeshInstance3D.new()
	mi.mesh = load(mesh_path)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex_path)
	m.roughness = 0.8
	mi.material_override = m
	var aabb: AABB = mi.mesh.get_aabb()
	var k := len / maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	mi.scale = Vector3.ONE * k
	mi.position = -aabb.get_center() * k
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | 2               # she is lit by the night fill light: her weapons are too
	pivot.add_child(mi)
	pivot.rotation = rot
	pivot.position = off
	var holder := Node3D.new()
	holder.position = grip
	pivot.add_child(holder)
	hand.add_child(pivot)
	pivot.visible = false
	_props[id] = pivot
	print("[weapons] %s held: aabb %s scale %.2f" % [id, str(aabb), k])

var hand: Node3D                  # follows her right hand, but stays upright (so the props are easy to place)
var _bone: BoneAttachment3D
var _aim_lift := 0.0              # the bow comes up to her chest when she draws

func _build_props() -> void:
	var skel: Skeleton3D = player.model.find_child("GeneralSkeleton", true, false)
	_bone = BoneAttachment3D.new()
	_bone.bone_name = "RightHand"
	skel.add_child(_bone)
	hand = Node3D.new()
	add_child(hand)
	# the bow is held upright in the fist, its belly towards her
	_prop("bow", "res://assets/weapons/bow_mesh.res", "res://assets/weapons/bow_albedo.png", 1.15,
		Vector3(0, 0, 0), Vector3(-0.06, 0.12, 0.08), Vector3.ZERO)
	# the rifle lies forward along +Z, the stock in her fist
	_prop("gun", "res://assets/weapons/gun_mesh.res", "res://assets/weapons/gun_albedo.png", 1.0,
		Vector3(0, PI * 0.5, 0), Vector3(0.04, 0.02, 0.16), Vector3.ZERO)
	# the rod points forward and up
	_build_rod()
	# muzzle flash sprite on the rifle
	_muzzle = Sprite3D.new()
	_muzzle.texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	_muzzle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_muzzle.pixel_size = 0.02
	_muzzle.modulate = Color(1.0, 0.8, 0.4, 0.0)
	_muzzle.shaded = false
	_muzzle.transparent = true
	_muzzle.position = Vector3(0, 0, 0.55)
	_muzzle.visible = false
	_props["gun"].add_child(_muzzle)

## The fishing rod, built from primitives: a tapered cane, a cork grip and a reel.
func _build_rod() -> void:
	var pivot := Node3D.new()
	pivot.name = "rod"
	var cane := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006; cm.bottom_radius = 0.016; cm.height = 1.7; cm.radial_segments = 5; cm.rings = 1
	cane.mesh = cm
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.42, 0.3, 0.16); wood.roughness = 0.9
	cane.material_override = wood
	cane.rotation.x = -0.55                      # angled up and forward
	cane.position = Vector3(0, 0.55, 0.35)
	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new(); gm.top_radius = 0.022; gm.bottom_radius = 0.024; gm.height = 0.26; gm.radial_segments = 6
	grip.mesh = gm
	var cork := StandardMaterial3D.new(); cork.albedo_color = Color(0.55, 0.42, 0.27); cork.roughness = 1.0
	grip.material_override = cork
	grip.rotation.x = -0.55
	grip.position = Vector3(0, 0.06, 0.02)
	var reel := MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 0.05; rm.bottom_radius = 0.05; rm.height = 0.03; rm.radial_segments = 8
	reel.mesh = rm
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.3, 0.31, 0.33); iron.metallic = 0.5; iron.roughness = 0.45
	reel.material_override = iron
	reel.rotation.z = PI * 0.5
	reel.position = Vector3(0.02, 0.02, 0.1)
	for m in [cane, grip, reel]:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(m as MeshInstance3D).layers = 1 | 2
		pivot.add_child(m)
	pivot.visible = false
	hand.add_child(pivot)
	_props["rod"] = pivot

## Show the prop for the item in hand (and hide the others); update the HUD ammo.
func sync_hand() -> void:
	var id: String = GameState.hand
	for k in _props: (_props[k] as Node3D).visible = (k == id)
	if id != "bow" and aiming: stop_aim()
	_update_ammo()

func _update_ammo() -> void:
	match GameState.hand:
		"bow": hud.set_ammo("Arrows   %d" % Inventory.count("arrow"))
		"gun": hud.set_ammo("Bullets   %d" % Inventory.count("bullet"))
		"rod": hud.set_ammo("Bait   %d" % Inventory.count("bait"))
		_: hud.set_ammo("")

## 1-4: take the weapon in hand if she carries one.
func equip(id: String) -> void:
	if GameState.hand == id: return
	if Inventory.count(id) <= 0:
		hud.popup("She has no %s" % Items.item_name(id).to_lower(), Color(1.0, 0.6, 0.5))
		return
	GameState.hand = id
	sync_hand()
	hud.set_hand(id)
	game.event("hand " + id)

# --------------------------------------------------------------------------------------------- aiming with the bow
func start_aim() -> void:
	if aiming or GameState.hand != "bow" or game.busy or survival.action_busy or not player.controls_enabled: return
	if survival.carrying != null or survival.sitting: return
	aiming = true
	hud.show_crosshair(true)
	player.aim_mult = AIM_SPEED
	player.play_override("interact", 0.7)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(player.spring, "spring_length", AIM_SPRING, 0.22)
	tw.tween_property(player.camera, "fov", AIM_FOV, 0.25)
	tw.tween_property(self, "_aim_lift", 0.42, 0.25)
	game.event("aim")

func stop_aim() -> void:
	if not aiming: return
	aiming = false
	hud.show_crosshair(false)
	player.aim_mult = 1.0
	player.clear_override()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(player.spring, "spring_length", _spring0, 0.25)
	tw.tween_property(player.camera, "fov", _fov0, 0.25)
	tw.tween_property(self, "_aim_lift", 0.0, 0.25)

# --------------------------------------------------------------------------------------------- firing
func fire() -> void:
	if _cd > 0.0 or game.busy or survival.action_busy or not player.controls_enabled: return
	if survival.carrying != null or survival.sitting: return
	match GameState.hand:
		"bow":
			if not aiming: start_aim(); return       # the first click only draws
			if Inventory.count("arrow") <= 0:
				hud.popup("No arrows left", Color(1.0, 0.6, 0.5)); return
			Inventory.remove("arrow", 1)
			_cd = BOW_COOLDOWN
			_loose_arrow()
		"gun":
			if Inventory.count("bullet") <= 0:
				hud.popup("No bullets left", Color(1.0, 0.6, 0.5)); return
			Inventory.remove("bullet", 1)
			_cd = GUN_COOLDOWN
			_fire_gun()
	_update_ammo()
	if survival.inventory_ui: survival.inventory_ui._refresh()

## The arrow leaves the bow along the crosshair with a little spread, then falls on an arc.
func _loose_arrow() -> void:
	player.play_override("slash", 2.4)
	_snd_play("bow")
	game.event("arrow loosed")
	var cam: Camera3D = player.camera
	var from: Vector3 = player.global_position + Vector3(0, 1.35, 0) - cam.global_transform.basis.z * 0.35
	var dir: Vector3 = -cam.global_transform.basis.z
	dir = (dir + Vector3(randf_range(-0.012, 0.012), randf_range(-0.012, 0.012), randf_range(-0.012, 0.012))).normalized()
	_spawn_arrow(from, dir * BOW_SPEED)
	get_tree().create_timer(0.22).timeout.connect(func():
		if player.anim_override == "slash": player.clear_override()
		if aiming: player.play_override("interact", 0.7))

func _fire_gun() -> void:
	player.play_override("hit", 3.0)   # a hard kick, no custom clip
	_snd_play("gun")
	_muzzle.visible = true
	_muzzle.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_muzzle, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func(): _muzzle.visible = false)
	player.pitch = minf(player.pitch + 0.055, 0.5)
	game.event("gunshot")
	var cam: Camera3D = player.camera
	# fired from her shoulder along the crosshair (a ray from the camera itself can clip a trunk behind her)
	var fwd: Vector3 = -cam.global_transform.basis.z
	var from: Vector3 = player.global_position + Vector3(0, 1.35 if not player.crouched else 1.0, 0) + fwd * 0.5
	var to: Vector3 = from + fwd * GUN_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.LOW | Layers.MONSTER)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if not hit.is_empty():
		end = hit["position"]
		var col = hit["collider"]
		if col is Node3D and col.has_method("take_damage"):
			col.take_damage(GUN_DAMAGE, player.global_position)
			game.event("gun hit")
	_puff(end)
	_loud_noise(player.global_position, NOISE_RADIUS)
	get_tree().create_timer(0.3).timeout.connect(func():
		if player.anim_override == "hit": player.clear_override())

# --------------------------------------------------------------------------------------------- arrows
func _make_arrow_mesh() -> Mesh:
	if _arrow_mesh: return _arrow_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.008; shaft.bottom_radius = 0.008; shaft.height = 0.62; shaft.radial_segments = 5; shaft.rings = 1
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.55, 0.4, 0.22); wood.roughness = 1.0
	st.append_from(_am(shaft), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	st.set_material(wood)
	var mesh: ArrayMesh = st.commit()
	var head := SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := PrismMesh.new(); tip.size = Vector3(0.02, 0.09, 0.02)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.65, 0.67, 0.7); steel.metallic = 0.5; steel.roughness = 0.4
	head.append_from(_am(tip), 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0.33)))
	head.set_material(steel)
	head.commit(mesh)
	_arrow_mesh = mesh
	return mesh

static func _am(p: PrimitiveMesh) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p.get_mesh_arrays())
	return m

func _spawn_arrow(from: Vector3, vel: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _make_arrow_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = from
	mi.look_at(from + vel.normalized(), Vector3.UP)
	var a := {"node": mi, "pos": from, "vel": vel, "life": ARROW_LIFE}
	_arrows.append(a)

var _arrows: Array = []
var _ray := PhysicsRayQueryParameters3D.new()

func _process(delta: float) -> void:
	if _bone == null or hand == null: return
	hand.global_position = _bone.global_position + Vector3(0, _aim_lift, 0)
	hand.rotation = Vector3(0, player.model.rotation.y, 0)

func _physics_process(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	for a in _arrows.duplicate():
		a["life"] -= delta
		if a["life"] <= 0.0:
			_lands(a, true); continue
		a["vel"] += Vector3(0, -ARROW_GRAVITY, 0) * delta
		var p0: Vector3 = a["pos"]
		var p1: Vector3 = p0 + a["vel"] * delta
		_ray.from = p0; _ray.to = p1
		_ray.collision_mask = Layers.WORLD | Layers.LOW | Layers.MONSTER
		_ray.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		var node: Node3D = a["node"]
		if not hit.is_empty():
			var col = hit["collider"]
			node.global_position = hit["position"]
			a["pos"] = hit["position"]
			if col is Node3D and col.has_method("take_damage"):
				col.take_damage(BOW_DAMAGE, player.global_position)
				game.event("arrow hit")
			_lands(a, false)
			continue
		node.global_position = p1
		a["pos"] = p1
		node.look_at(p1 + (a["vel"] as Vector3).normalized(), Vector3.UP)

## An arrow that hit something (or timed out): usually stays in the ground to be picked up again.
func _lands(a: Dictionary, missed: bool) -> void:
	_arrows.erase(a)
	var node: Node3D = a["node"]
	if randf() < (0.35 if missed else 0.75):
		survival.add_world_drop("arrow", node)
		node.set_physics_process(false)
	else:
		node.queue_free()

# --------------------------------------------------------------------------------------------- noise + effects
## A shot is heard across the forest: the dead turn and shamble towards it, and the stalker comes to look.
func _loud_noise(pos: Vector3, radius: float) -> void:
	var n := 0
	for z in game.zombies:
		if not is_instance_valid(z) or z.dead: continue
		if z.global_position.distance_to(pos) < radius:
			z.state = z.INVESTIGATE
			z.last_known = pos
			z._target = pos
			z._lost_t = 0.0
			z._wait = 0.0
			n += 1
	var st = game.stalker
	if st and st.active and st.global_position.distance_to(pos) < radius + 20.0:
		st.last_known = pos
		st.state = st.SEARCH
		st._wander_target = pos
		st._search_t = 0.0
		n += 1
	game.event("noise drew %d" % n)
	hud.popup("The shot rolls out over the trees", Color(0.95, 0.8, 0.6))

func _puff(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 10; p.lifetime = 0.5; p.explosiveness = 0.9
	var qm := QuadMesh.new(); qm.size = Vector2(0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.8, 0.75, 0.65, 0.5)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 80.0
	p.initial_velocity_min = 0.4; p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 1.2, 0)
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _snd_play(k: String) -> void:
	_shot_player.stream = _snd[k]
	_shot_player.pitch_scale = randf_range(0.94, 1.06)
	_shot_player.play()

## A filtered noise burst: a gunshot, a bow release (no audio files).
static func _noise_burst(secs: float, decay: float, cut: float, tone: float) -> AudioStreamWAV:
	var key := "%s:%s" % [secs, cut]
	if _wav.has(key): return _wav[key]
	var rate := 22050
	var n := int(rate * secs)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = int(cut)
	var lp := 0.0
	var k := clampf(cut / rate, 0.02, 0.9)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * (1.0 / maxf(decay, 0.02)) * 3.0) * minf(t * 900.0, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		var s := lp * env + sin(TAU * 90.0 * t) * env * tone
		data.encode_s16(i * 2, int(clampf(s * 0.9, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	_wav[key] = w
	return w

# --------------------------------------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if game.busy or not player.controls_enabled: return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			if e.pressed: start_aim()
			else: stop_aim()
			return
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if GameState.hand == "bow" or GameState.hand == "gun":
				get_viewport().set_input_as_handled()
				fire()

func status() -> Dictionary:
	return {"hand": GameState.hand, "aiming": aiming, "arrows": Inventory.count("arrow"),
		"bullets": Inventory.count("bullet"), "arrows_in_world": _arrows.size()}
