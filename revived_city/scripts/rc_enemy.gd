class_name RCEnemy
extends CharacterBody3D
## Decoupled Phase 1 Greybox Enemy & Boss Controller (GDD v2.0):
## - Parent handles physics, AI, shallow river combat, ground attack telegraphs, hitstop & stagger.
## - Child `VisualMesh` holds exact GDD Section 6 primitives, color codes, Night glowing eyes & Label3D.
## Kinds: "wild_beast" (Orange low box), "zombie" (Dark olive cylinder), "alpha_boss" (Giant Crimson Red Pyramid/Box).

signal defeated(enemy: RCEnemy)

const GRAVITY := 18.0
const PRESETS := {
	"wild_beast": {
		"label": "WILD BEAST",
		"color": Color(0.918, 0.345, 0.047), # #EA580C Orange
		"hp": 62.0,
		"speed": 4.4,
		"dmg": 14.0,
		"aggro": 15.0,
		"attack_range": 4.6,
		"telegraph": "yellow_cone",
		"windup": 0.95,
		"coins": 18,
		"xp": 30,
	},
	"zombie": {
		"label": "ZOMBIE",
		"color": Color(0.212, 0.325, 0.078), # #365314 Dark Olive
		"hp": 80.0,
		"speed": 2.8,
		"dmg": 18.0,
		"aggro": 13.0,
		"attack_range": 3.4,
		"telegraph": "orange_circle",
		"windup": 1.10,
		"coins": 22,
		"xp": 35,
	},
	"alpha_boss": {
		"label": "BOSS: ALPHA PACK BEAST",
		"color": Color(0.863, 0.149, 0.149), # #DC2626 Crimson Red
		"hp": 420.0,
		"speed": 4.8,
		"dmg": 28.0,
		"aggro": 24.0,
		"attack_range": 6.2,
		"telegraph": "orange_circle",
		"windup": 1.15,
		"coins": 140,
		"xp": 220,
	},
}

@export var kind: String = "wild_beast"
@export var is_wagon_ambusher: bool = false

var world_ref: RCWorld = null
var player_ref: Node3D = null
var home_pos: Vector3 = Vector3.ZERO
var hp: float = 60.0
var max_hp: float = 60.0
var is_dead: bool = false
var aggro_active: bool = false

var _speed: float = 4.0
var _dmg: float = 15.0
var _aggro_range: float = 15.0
var _attack_range: float = 4.2
var _telegraph_kind: String = "yellow_cone"
var _windup_dur: float = 1.0
var _base_col: Color = Color.ORANGE

var _visual_mesh: Node3D
var _body_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _label: Label3D
var _telegraph_root: Node3D
var _telegraph_fill: MeshInstance3D
var _telegraph_active: bool = false
var _telegraph_timer: float = 0.0
var _telegraph_entry: Dictionary = {}
var _telegraph_target_pos: Vector3 = Vector3.ZERO
var _telegraph_yaw: float = 0.0
var _telegraph_radius: float = 3.2
var _telegraph_len: float = 5.4
var _telegraph_half_angle: float = deg_to_rad(32.0)

var _attack_cd: float = 0.0
var _stagger_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _splash_cd: float = 0.0
var _boss_attack_cycle: int = 0

func _ready() -> void:
	add_to_group("rc_enemies")
	collision_layer = 4
	collision_mask = 1
	var p: Dictionary = PRESETS.get(kind, PRESETS["wild_beast"])
	max_hp = float(p["hp"])
	hp = max_hp
	_speed = float(p["speed"])
	_dmg = float(p["dmg"])
	_aggro_range = float(p["aggro"])
	_attack_range = float(p["attack_range"])
	_telegraph_kind = String(p["telegraph"])
	_windup_dur = float(p["windup"])
	_base_col = p["color"]
	if home_pos == Vector3.ZERO:
		home_pos = global_position
	_build_structure(String(p["label"]))
	sync_night_visuals(RCState.is_night)

func _build_structure(lbl_text: String) -> void:
	# Collider on parent
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	if kind == "alpha_boss":
		cap.radius = 1.45; cap.height = 3.2
		cs.position = Vector3(0.0, 1.6, 0.0)
	elif kind == "wild_beast":
		cap.radius = 0.62; cap.height = 1.25
		cs.position = Vector3(0.0, 0.65, 0.0)
	else:
		cap.radius = 0.50; cap.height = 1.85
		cs.position = Vector3(0.0, 0.925, 0.0)
	cs.shape = cap
	add_child(cs)

	# Swappable VisualMesh child (exact GDD Section 6 primitives!)
	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _base_col
	_body_mat.roughness = 0.62

	var body := MeshInstance3D.new()
	body.name = "PrimitiveBody"
	var eye_y := 1.0
	var eye_z := -0.6
	var eye_dx := 0.22
	var lbl_y := 2.4

	if kind == "wild_beast":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.85, 1.75) # Low Horizontal Box (Orange #EA580C)
		body.mesh = bm
		body.position = Vector3(0.0, 0.50, 0.0)
		eye_y = 0.72; eye_z = -0.88; eye_dx = 0.22; lbl_y = 1.75
	elif kind == "zombie":
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42; cm.bottom_radius = 0.46; cm.height = 1.85 # Cylinder (Dark Olive #365314)
		body.mesh = cm
		body.position = Vector3(0.0, 0.925, 0.0)
		eye_y = 1.56; eye_z = -0.43; eye_dx = 0.16; lbl_y = 2.45
	else:
		# Alpha Pack Beast Boss: Scaled Giant Crimson Pyramid + Core Box (#DC2626)!
		var bm := BoxMesh.new()
		bm.size = Vector3(2.4, 2.1, 3.2)
		body.mesh = bm
		body.position = Vector3(0.0, 1.15, 0.0)
		var crest := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(2.6, 1.9, 2.8)
		crest.mesh = pm
		crest.position = Vector3(0.0, 2.85, 0.0)
		crest.material_override = _body_mat
		_visual_mesh.add_child(crest)
		eye_y = 1.75; eye_z = -1.62; eye_dx = 0.48; lbl_y = 4.65

	body.material_override = _body_mat
	_visual_mesh.add_child(body)

	# Glowing Monster Eyes (ignite intensely in Night Mode!)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(1.0, 0.92, 0.25)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.25, 0.12)
	_eye_mat.emission_energy_multiplier = 0.5
	for sx in [-eye_dx, eye_dx]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var er := 0.16 if kind == "alpha_boss" else 0.08
		sm.radius = er; sm.height = er * 2.0
		eye.mesh = sm
		eye.position = Vector3(sx, eye_y, eye_z)
		eye.material_override = _eye_mat
		_visual_mesh.add_child(eye)

	var lcol := Color(1.0, 0.42, 0.42) if kind == "alpha_boss" else Color(1.0, 0.94, 0.80)
	_label = RCInteractable.create_label(_visual_mesh, lbl_text, Vector3(0.0, lbl_y, 0.0), lcol, 0.015 if kind == "alpha_boss" else 0.010)

func sync_night_visuals(is_night: bool) -> void:
	if _eye_mat != null:
		_eye_mat.emission_energy_multiplier = 4.2 if is_night else 0.45
		_eye_mat.emission = Color(1.0, 0.18, 0.10) if is_night else Color(1.0, 0.82, 0.25)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and _body_mat != null:
			_body_mat.albedo_color = _base_col
			_body_mat.emission_enabled = false

	if _attack_cd > 0.0:
		_attack_cd -= delta
	if _stagger_timer > 0.0:
		_stagger_timer -= delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	# Active Ground Telegraph Windup -> Execute Attack!
	if _telegraph_active:
		_update_telegraph(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	if player_ref == null or not is_instance_valid(player_ref):
		return

	# Never chase player inside the safe Revived City Hub!
	var player_in_city := world_ref != null and world_ref.is_in_city_hub(player_ref.global_position)
	var to_player := player_ref.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var eff_aggro := _aggro_range * (1.35 if RCState.is_night else 1.0)
	if not player_in_city and dist <= eff_aggro:
		aggro_active = true
	elif player_in_city or dist > eff_aggro * 1.9:
		aggro_active = false

	var water_d := world_ref.get_water_depth_at(global_position) if world_ref != null else 0.0
	var speed_mult := (0.80 if water_d > 0.1 else 1.0) * (1.22 if RCState.is_night else 1.0)

	if aggro_active:
		var dir := to_player.normalized() if dist > 0.01 else Vector3.FORWARD
		_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 10.0, 0.0, 1.0))
		if dist <= _attack_range and _attack_cd <= 0.0:
			_start_telegraphed_attack(dir)
		else:
			velocity.x = dir.x * _speed * speed_mult
			velocity.z = dir.z * _speed * speed_mult
	else:
		# Return gently toward home patrol spot
		var to_home := home_pos - global_position
		to_home.y = 0.0
		if to_home.length() > 1.2:
			var hdir := to_home.normalized()
			_visual_mesh.rotation.y = lerp_angle(_visual_mesh.rotation.y, atan2(-hdir.x, -hdir.z), clampf(delta * 6.0, 0.0, 1.0))
			velocity.x = hdir.x * _speed * 0.55
			velocity.z = hdir.z * _speed * 0.55
		else:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# Shallow river splash particles when enemies move/fight in the river!
	if water_d > 0.1 and Vector2(velocity.x, velocity.z).length() > 1.0:
		_splash_cd -= delta
		if _splash_cd <= 0.0:
			_splash_cd = 0.42
			RCVFX.spawn_water_splash(get_parent(), global_position, 5)

func _start_telegraphed_attack(dir: Vector3) -> void:
	_telegraph_active = true
	_telegraph_timer = 0.0
	_telegraph_yaw = atan2(-dir.x, -dir.z)
	_visual_mesh.rotation.y = _telegraph_yaw

	# Boss alternates between giant Orange Leap-Slam Circle & Yellow Lunge Cone!
	var active_kind := _telegraph_kind
	if kind == "alpha_boss":
		_boss_attack_cycle += 1
		active_kind = "orange_circle" if (_boss_attack_cycle % 2 == 1) else "yellow_cone"

	var ground_y := maxf(RCWorld.RIVER_BED_Y + 0.08, global_position.y + 0.08)
	if active_kind == "orange_circle":
		_telegraph_radius = 5.4 if kind == "alpha_boss" else 3.0
		_telegraph_target_pos = player_ref.global_position if kind == "alpha_boss" else (global_position + dir * 1.4)
		_telegraph_target_pos.y = ground_y
		_spawn_circle_telegraph(_telegraph_target_pos, _telegraph_radius)
	else:
		_telegraph_len = 7.4 if kind == "alpha_boss" else 5.2
		_telegraph_half_angle = deg_to_rad(30.0)
		_telegraph_target_pos = Vector3(global_position.x, ground_y, global_position.z)
		_spawn_cone_telegraph(_telegraph_target_pos, _telegraph_yaw, _telegraph_len, _telegraph_half_angle)

	_telegraph_entry = {
		"enemy": self,
		"kind": active_kind,
		"pos": _telegraph_target_pos,
		"yaw": _telegraph_yaw,
		"radius": _telegraph_radius,
		"length": _telegraph_len,
		"half_angle": _telegraph_half_angle,
		"progress": 0.0,
	}
	RCState.active_telegraphs.append(_telegraph_entry)

func _spawn_circle_telegraph(pos: Vector3, radius: float) -> void:
	_clear_telegraph_mesh()
	_telegraph_root = Node3D.new()
	_telegraph_root.position = pos
	get_parent().add_child(_telegraph_root)

	# Outer glowing Orange Ring (#F97316)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.16; tm.outer_radius = radius
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.08, 1.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.976, 0.451, 0.086, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.45, 0.05)
	rmat.emission_energy_multiplier = 2.0
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	_telegraph_root.add_child(ring)

	# Expanding Inner Fill Disc
	_telegraph_fill = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius; cm.bottom_radius = radius; cm.height = 0.03
	_telegraph_fill.mesh = cm
	_telegraph_fill.scale = Vector3(0.05, 1.0, 0.05)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.976, 0.451, 0.086, 0.36)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.42, 0.05)
	fmat.emission_energy_multiplier = 1.2
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_fill.material_override = fmat
	_telegraph_root.add_child(_telegraph_fill)

func _spawn_cone_telegraph(pos: Vector3, yaw: float, length: float, half_ang: float) -> void:
	_clear_telegraph_mesh()
	_telegraph_root = Node3D.new()
	_telegraph_root.position = pos
	_telegraph_root.rotation.y = yaw
	get_parent().add_child(_telegraph_root)

	var make_cone := func(r: float, alpha: float) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 10
		for i in segs:
			var a0 := -half_ang + (float(i) / float(segs)) * (half_ang * 2.0)
			var a1 := -half_ang + (float(i + 1) / float(segs)) * (half_ang * 2.0)
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(Vector3(sin(a0) * r, 0.0, -cos(a0) * r))
			st.add_vertex(Vector3(sin(a1) * r, 0.0, -cos(a1) * r))
		st.generate_normals()
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.98, 0.80, 0.08, alpha) # Yellow Cone #FACC15
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.82, 0.10)
		mat.emission_energy_multiplier = 1.8
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		return mi

	var outline: MeshInstance3D = make_cone.call(length, 0.24)
	_telegraph_root.add_child(outline)
	_telegraph_fill = make_cone.call(length, 0.52) as MeshInstance3D
	_telegraph_fill.position.y = 0.02
	_telegraph_fill.scale = Vector3(0.05, 1.0, 0.05)
	_telegraph_root.add_child(_telegraph_fill)

func _update_telegraph(delta: float) -> void:
	var eff_windup := _windup_dur * (0.85 if RCState.is_night else 1.0)
	_telegraph_timer += delta
	var prog := clampf(_telegraph_timer / eff_windup, 0.0, 1.0)
	_telegraph_entry["progress"] = prog
	if _telegraph_fill != null:
		var s := maxf(0.05, prog)
		_telegraph_fill.scale = Vector3(s, 1.0, s)

	if prog >= 1.0:
		_execute_telegraphed_hit()
		_clear_telegraph_mesh()
		RCState.active_telegraphs.erase(_telegraph_entry)
		_telegraph_active = false
		_attack_cd = (1.65 if kind == "alpha_boss" else 1.90) * (0.82 if RCState.is_night else 1.0)

func _execute_telegraphed_hit() -> void:
	var t_kind := String(_telegraph_entry.get("kind", "orange_circle"))
	# Boss leap-slam moves forward onto target center + splashes river if in water!
	if t_kind == "orange_circle" and kind == "alpha_boss":
		global_position.x = lerpf(global_position.x, _telegraph_target_pos.x, 0.55)
		global_position.z = lerpf(global_position.z, _telegraph_target_pos.z, 0.55)
	elif t_kind == "yellow_cone":
		var fwd := Vector3(-sin(_telegraph_yaw), 0.0, -cos(_telegraph_yaw))
		global_position += fwd * 1.6

	if world_ref != null and world_ref.get_water_depth_at(global_position) > 0.1:
		RCVFX.spawn_water_splash(get_parent(), global_position, 14)

	if player_ref == null or not is_instance_valid(player_ref):
		return
	if is_point_inside_telegraph(player_ref.global_position, _telegraph_entry):
		if player_ref.has_method("apply_damage"):
			player_ref.apply_damage(_dmg * (1.20 if RCState.is_night else 1.0), self)

static func is_point_inside_telegraph(pt: Vector3, entry: Dictionary) -> bool:
	var t_kind := String(entry.get("kind", ""))
	var origin: Vector3 = entry.get("pos", Vector3.ZERO)
	var dv := Vector2(pt.x - origin.x, pt.z - origin.z)
	if t_kind == "orange_circle":
		return dv.length() <= float(entry.get("radius", 3.0))
	elif t_kind == "yellow_cone":
		var dist := dv.length()
		if dist > float(entry.get("length", 5.0)):
			return false
		if dist < 0.6:
			return true
		var yaw := float(entry.get("yaw", 0.0))
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var dot_v := fwd.dot(dv.normalized())
		return dot_v >= cos(float(entry.get("half_angle", deg_to_rad(32.0))))
	return false

func _clear_telegraph_mesh() -> void:
	if _telegraph_root != null and is_instance_valid(_telegraph_root):
		_telegraph_root.queue_free()
	_telegraph_root = null
	_telegraph_fill = null

func apply_damage(amount: float, knockback: Vector3 = Vector3.ZERO, is_crit: bool = false, stagger_sec: float = 0.0) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	aggro_active = true
	_hit_flash_timer = 0.14
	if _body_mat != null:
		_body_mat.albedo_color = Color(1.0, 0.96, 0.85)
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(1.0, 0.78, 0.35)
		_body_mat.emission_energy_multiplier = 1.6
	RCVFX.spawn_damage_number(get_parent(), global_position, int(round(amount)), is_crit)

	if stagger_sec > 0.0:
		_stagger_timer = maxf(_stagger_timer, stagger_sec * (0.55 if kind == "alpha_boss" else 1.0))
		if kind != "alpha_boss" and _telegraph_active:
			_clear_telegraph_mesh()
			RCState.active_telegraphs.erase(_telegraph_entry)
			_telegraph_active = false
	if knockback.length_squared() > 0.01:
		var kb_scale := 0.30 if kind == "alpha_boss" else 1.0
		velocity.x += knockback.x * kb_scale
		velocity.z += knockback.z * kb_scale

	if hp <= 0.0:
		_die()

func _die() -> void:
	is_dead = true
	_clear_telegraph_mesh()
	RCState.active_telegraphs.erase(_telegraph_entry)
	_telegraph_active = false
	var p: Dictionary = PRESETS.get(kind, PRESETS["wild_beast"])
	var mult := RCState.get_loot_multiplier()
	RCState.xp += int(p["xp"]) * mult

	# Drop Glowing Vertical Loot Beams (2x in Night Mode!)
	if get_parent() != null:
		RCVFX.spawn_loot_beam(get_parent(), global_position + Vector3(-0.6, 0.0, 0.0), "coins", int(p["coins"]) * mult)
		if kind == "alpha_boss" or randf() < (0.65 if RCState.is_night else 0.40):
			RCVFX.spawn_loot_beam(get_parent(), global_position + Vector3(0.7, 0.0, 0.4), "potion", mult)

	defeated.emit(self)
	queue_free()
