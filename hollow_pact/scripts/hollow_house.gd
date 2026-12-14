class_name HollowHouse
extends Node3D
## Enterable stylized medieval cottage/tavern with real-time Cursed (Abandoned) <-> Restored visuals!
## Before the curse is lifted: weathered cracked ash-plaster, rotting charcoal slate roofs,
## dark mossy limestone plinths, unlit boarded-up windows & dimmed lanterns.
## After the curse is lifted: warm golden-ochre BotW stucco, terracotta roofs, sunlit stone & warm glowing windows!

@export var house_title: String = "HOUSE"
@export var house_size: Vector3 = Vector3(8.0, 3.6, 7.0)
@export var wall_thickness: float = 0.28
@export var door_width: float = 1.4
@export var door_height: float = 2.45
@export var wall_color: Color = Color(1.0, 0.96, 0.84)
@export var roof_color: Color = Color(1.0, 0.94, 0.86)
@export var floor_color: Color = Color(0.84, 0.76, 0.66)
@export var front_door_id: String = ""
@export var has_porch: bool = false
@export var is_stilt_house: bool = false
@export var is_tavern: bool = false
@export var has_locked_back_room: bool = false
@export var back_room_flag: String = ""
@export var back_room_hint: String = "Locked"

var front_door: InteractableDoor
var back_room_door: InteractableDoor
var _collider_body: StaticBody3D
var _visual_mesh: Node3D

# Dual-state visual registries for instant real-time World Transformation!
var _stucco_meshes: Array[MeshInstance3D] = []
var _roof_meshes: Array[MeshInstance3D] = []
var _stone_meshes: Array[MeshInstance3D] = []
var _window_glass_mats: Array[StandardMaterial3D] = []
var _abandoned_boards: Array[Node3D] = []
var _cursed_interior_props: Array[Node3D] = []
var _interior_rug_mat: StandardMaterial3D = null
var _interior_hearth_light: OmniLight3D = null
var _lantern_bulb_mat: StandardMaterial3D = null

var _restored_stucco_mat: StandardMaterial3D
var _restored_roof_mat: StandardMaterial3D
var _restored_stone_mat: StandardMaterial3D
var _cursed_stucco_mat: StandardMaterial3D
var _cursed_roof_mat: StandardMaterial3D
var _cursed_stone_mat: StandardMaterial3D

func build() -> void:
	_collider_body = StaticBody3D.new()
	_collider_body.name = "HouseCollision"
	_collider_body.collision_layer = 1
	_collider_body.collision_mask = 0
	add_child(_collider_body)

	_visual_mesh = Node3D.new()
	_visual_mesh.name = "VisualMesh"
	add_child(_visual_mesh)

	var w := house_size.x
	var h := house_size.y
	var d := house_size.z
	var t := wall_thickness

	# Restored BotW materials
	var stucco_tint := Color(1.0, 0.96, 0.84) if not is_stilt_house else Color(0.86, 0.82, 0.72)
	if is_tavern:
		stucco_tint = Color(1.0, 0.92, 0.78)
	_restored_stucco_mat = HollowMaterials.make_stucco_material(stucco_tint)
	_restored_roof_mat = HollowMaterials.make_terracotta_roof_material(Color(1.0, 0.94, 0.88) if not is_tavern else Color(0.95, 0.80, 0.72))
	_restored_stone_mat = HollowMaterials.make_stone_wall_material(Color(0.96, 0.94, 0.88))

	# Cursed / Abandoned dark-fantasy materials (active at start of game!)
	_cursed_stucco_mat = HollowMaterials.make_cursed_stucco_material()
	_cursed_roof_mat = HollowMaterials.make_cursed_roof_material()
	_cursed_stone_mat = HollowMaterials.make_cursed_stone_material()

	var timber_mat := HollowMaterials.make_dark_timber_material(Color(0.76, 0.72, 0.68))
	var floor_mat := HollowMaterials.make_dark_timber_material(Color(0.82, 0.76, 0.68))

	# Floor slab & entry stone step
	_add_box_mat(Vector3(0.0, 0.06, 0.0), Vector3(w, 0.12, d), floor_mat, true, "")
	_add_box_mat(Vector3(0.0, 0.05, d * 0.5 + 0.50), Vector3(door_width + 0.95, 0.10, 1.0), _cursed_stone_mat, true, "stone")

	if has_porch:
		_add_box_mat(Vector3(0.0, 0.06, d * 0.5 + 1.3), Vector3(w, 0.12, 2.4), floor_mat, true, "")
		_add_box_mat(Vector3(-w * 0.45, h * 0.5, d * 0.5 + 2.3), Vector3(0.26, h, 0.26), timber_mat, true, "")
		_add_box_mat(Vector3(w * 0.45, h * 0.5, d * 0.5 + 2.3), Vector3(0.26, h, 0.26), timber_mat, true, "")
		_add_box_mat(Vector3(0.0, h - 0.12, d * 0.5 + 2.3), Vector3(w + 0.3, 0.24, 0.26), timber_mat, false, "")
		var porch_roof := MeshInstance3D.new()
		var prm := BoxMesh.new()
		prm.size = Vector3(w + 0.6, 0.22, 2.85)
		porch_roof.mesh = prm
		porch_roof.position = Vector3(0.0, h + 0.05, d * 0.5 + 1.35)
		porch_roof.rotation.x = deg_to_rad(11.0)
		porch_roof.material_override = _cursed_roof_mat
		_visual_mesh.add_child(porch_roof)
		_roof_meshes.append(porch_roof)

	_add_box_mat(Vector3(0.0, h + 0.15, 0.0), Vector3(w + 0.4, 0.3, d + 0.4), timber_mat, true, "")

	# Hollow exterior walls (start cursed ash-stucco -> swap to warm BotW stucco!)
	_add_box_mat(Vector3(0.0, h * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h, t), _cursed_stucco_mat, true, "stucco")
	_add_box_mat(Vector3(-w * 0.5 + t * 0.5, h * 0.5, 0.0), Vector3(t, h, d - t * 2.0), _cursed_stucco_mat, true, "stucco")
	_add_box_mat(Vector3(w * 0.5 - t * 0.5, h * 0.5, 0.0), Vector3(t, h, d - t * 2.0), _cursed_stucco_mat, true, "stucco")

	var side_w := maxf(0.4, (w - door_width) * 0.5)
	_add_box_mat(Vector3(-door_width * 0.5 - side_w * 0.5, h * 0.5, d * 0.5 - t * 0.5), Vector3(side_w, h, t), _cursed_stucco_mat, true, "stucco")
	_add_box_mat(Vector3(door_width * 0.5 + side_w * 0.5, h * 0.5, d * 0.5 - t * 0.5), Vector3(side_w, h, t), _cursed_stucco_mat, true, "stucco")
	var lintel_h := maxf(0.25, h - door_height)
	_add_box_mat(Vector3(0.0, door_height + lintel_h * 0.5, d * 0.5 - t * 0.5), Vector3(door_width, lintel_h, t), _cursed_stucco_mat, true, "stucco")

	_build_medieval_exterior_trim(w, h, d, timber_mat)
	_build_lived_in_interior(w, h, d, timber_mat)

	front_door = InteractableDoor.new()
	front_door.name = "FrontDoor"
	front_door.interaction_id = front_door_id if not front_door_id.is_empty() else ("%s_front_door" % house_title.to_lower().replace(" ", "_"))
	front_door.display_name = "%s Door" % house_title.capitalize()
	front_door.door_width = door_width - 0.06
	front_door.door_height = door_height - 0.06
	front_door.open_angle_deg = 98.0
	front_door.position = Vector3(-door_width * 0.5 + 0.03, 0.12, d * 0.5 - t * 0.5)
	add_child(front_door)

	if has_locked_back_room:
		var part_z := -d * 0.12
		var inner_side := maxf(0.4, (w - t * 2.0 - door_width) * 0.5)
		_add_box_mat(Vector3(-door_width * 0.5 - inner_side * 0.5, h * 0.5, part_z), Vector3(inner_side, h, t), _cursed_stucco_mat, true, "stucco")
		_add_box_mat(Vector3(door_width * 0.5 + inner_side * 0.5, h * 0.5, part_z), Vector3(inner_side, h, t), _cursed_stucco_mat, true, "stucco")
		_add_box_mat(Vector3(0.0, door_height + lintel_h * 0.5, part_z), Vector3(door_width, lintel_h, t), _cursed_stucco_mat, true, "stucco")

		back_room_door = InteractableDoor.new()
		back_room_door.name = "BackRoomDoor"
		back_room_door.interaction_id = "%s_back_room_door" % house_title.to_lower().replace(" ", "_")
		back_room_door.display_name = "Back Room Door"
		back_room_door.door_width = door_width - 0.06
		back_room_door.door_height = door_height - 0.06
		back_room_door.required_flag = back_room_flag
		back_room_door.locked_hint = back_room_hint
		back_room_door.position = Vector3(-door_width * 0.5 + 0.03, 0.12, part_z)
		add_child(back_room_door)

	Interactable.create_floating_label(
		_visual_mesh,
		house_title,
		Vector3(0.0, h + 2.8, d * 0.5),
		Color(0.86, 0.84, 0.78),
		0.010
	)
	set_restored_visuals(false)

func set_restored_visuals(restored: bool) -> void:
	var s_mat := _restored_stucco_mat if restored else _cursed_stucco_mat
	var r_mat := _restored_roof_mat if restored else _cursed_roof_mat
	var st_mat := _restored_stone_mat if restored else _cursed_stone_mat
	for mi in _stucco_meshes:
		if is_instance_valid(mi):
			mi.material_override = s_mat
	for mi in _roof_meshes:
		if is_instance_valid(mi):
			mi.material_override = r_mat
	for mi in _stone_meshes:
		if is_instance_valid(mi):
			mi.material_override = st_mat
	for b in _abandoned_boards:
		if is_instance_valid(b):
			b.visible = not restored
	for cp in _cursed_interior_props:
		if is_instance_valid(cp):
			cp.visible = not restored
	if _interior_rug_mat != null:
		if restored:
			_interior_rug_mat.albedo_color = Color(0.58, 0.20, 0.16) if is_tavern else Color(0.48, 0.34, 0.22)
		else:
			_interior_rug_mat.albedo_color = Color(0.24, 0.18, 0.16) if is_tavern else Color(0.22, 0.21, 0.19)
	if _interior_hearth_light != null:
		_interior_hearth_light.light_energy = 1.55 if restored else (1.15 if is_tavern else 0.72)
	for wm in _window_glass_mats:
		if restored:
			wm.albedo_color = Color(0.95, 0.78, 0.42)
			wm.emission_enabled = true
			wm.emission = Color(0.98, 0.72, 0.26)
			wm.emission_energy_multiplier = 0.85
		else:
			# Abandoned dark dusty unlit windows (only Tavern keeps a tiny faint ember!)
			wm.albedo_color = Color(0.11, 0.12, 0.14)
			wm.emission_enabled = is_tavern
			wm.emission = Color(0.45, 0.28, 0.12)
			wm.emission_energy_multiplier = 0.22 if is_tavern else 0.0
	if _lantern_bulb_mat != null:
		if restored:
			_lantern_bulb_mat.albedo_color = Color(1.0, 0.86, 0.46)
			_lantern_bulb_mat.emission_enabled = true
			_lantern_bulb_mat.emission = Color(1.0, 0.72, 0.24)
			_lantern_bulb_mat.emission_energy_multiplier = 2.6
		else:
			# Abandoned dark unlit lantern glass (Tavern keeps a faint warm ember)
			_lantern_bulb_mat.albedo_color = Color(0.24, 0.25, 0.27)
			_lantern_bulb_mat.emission_enabled = is_tavern
			_lantern_bulb_mat.emission = Color(0.82, 0.52, 0.20)
			_lantern_bulb_mat.emission_energy_multiplier = 0.45 if is_tavern else 0.0

func _build_medieval_exterior_trim(w: float, h: float, d: float, timber_mat: Material) -> void:
	var plinth_h := 0.82
	var side_w := maxf(0.4, (w - door_width) * 0.5)
	_add_box_mat(Vector3(0.0, plinth_h * 0.5, -d * 0.5 - 0.05), Vector3(w + 0.24, plinth_h, 0.18), _cursed_stone_mat, false, "stone")
	_add_box_mat(Vector3(-w * 0.5 - 0.05, plinth_h * 0.5, 0.0), Vector3(0.18, plinth_h, d + 0.24), _cursed_stone_mat, false, "stone")
	_add_box_mat(Vector3(w * 0.5 + 0.05, plinth_h * 0.5, 0.0), Vector3(0.18, plinth_h, d + 0.24), _cursed_stone_mat, false, "stone")
	_add_box_mat(Vector3(-door_width * 0.5 - side_w * 0.5, plinth_h * 0.5, d * 0.5 + 0.05), Vector3(side_w + 0.12, plinth_h, 0.18), _cursed_stone_mat, false, "stone")
	_add_box_mat(Vector3(door_width * 0.5 + side_w * 0.5, plinth_h * 0.5, d * 0.5 + 0.05), Vector3(side_w + 0.12, plinth_h, 0.18), _cursed_stone_mat, false, "stone")

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box_mat(Vector3(sx * (w * 0.5 + 0.03), h * 0.5, sz * (d * 0.5 + 0.03)), Vector3(0.28, h + 0.12, 0.28), timber_mat, false, "")
	_add_box_mat(Vector3(0.0, h - 0.10, d * 0.5 + 0.06), Vector3(w + 0.35, 0.24, 0.16), timber_mat, false, "")
	_add_box_mat(Vector3(0.0, h - 0.10, -d * 0.5 - 0.06), Vector3(w + 0.35, 0.24, 0.16), timber_mat, false, "")
	_add_box_mat(Vector3(-w * 0.5 - 0.06, h - 0.10, 0.0), Vector3(0.16, 0.24, d + 0.35), timber_mat, false, "")
	_add_box_mat(Vector3(w * 0.5 + 0.06, h - 0.10, 0.0), Vector3(0.16, 0.24, d + 0.35), timber_mat, false, "")

	_add_box_mat(Vector3(-door_width * 0.5 - 0.10, door_height * 0.5, d * 0.5 + 0.06), Vector3(0.20, door_height + 0.12, 0.18), timber_mat, false, "")
	_add_box_mat(Vector3(door_width * 0.5 + 0.10, door_height * 0.5, d * 0.5 + 0.06), Vector3(0.20, door_height + 0.12, 0.18), timber_mat, false, "")
	_add_box_mat(Vector3(0.0, door_height + 0.12, d * 0.5 + 0.08), Vector3(door_width + 0.48, 0.24, 0.22), timber_mat, false, "")

	_add_window(Vector3(-door_width * 0.5 - side_w * 0.5, h * 0.58, d * 0.5 + 0.06), 0.0, timber_mat)
	_add_window(Vector3(door_width * 0.5 + side_w * 0.5, h * 0.58, d * 0.5 + 0.06), 0.0, timber_mat)
	_add_window(Vector3(-w * 0.5 - 0.06, h * 0.58, 0.0), PI * 0.5, timber_mat)
	_add_window(Vector3(w * 0.5 + 0.06, h * 0.58, 0.0), PI * 0.5, timber_mat)

	var ridge_h := clampf(w * 0.28, 1.65, 2.75)
	var half_span := w * 0.5 + 0.85
	var slope_len := sqrt(half_span * half_span + ridge_h * ridge_h)
	var slope_angle := atan2(ridge_h, half_span)
	var roof_d := d + 1.35
	for side in [-1.0, 1.0]:
		var slope := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(slope_len, 0.26, roof_d)
		slope.mesh = bm
		slope.position = Vector3(side * (half_span * 0.5), h + 0.18 + ridge_h * 0.5, 0.0)
		slope.rotation.z = -side * slope_angle
		slope.material_override = _cursed_roof_mat
		_visual_mesh.add_child(slope)
		_roof_meshes.append(slope)

	_add_box_mat(Vector3(0.0, h + 0.22 + ridge_h + 0.08, 0.0), Vector3(0.36, 0.30, roof_d + 0.18), timber_mat, false, "")
	for gz in [-d * 0.5 + 0.14, d * 0.5 - 0.14]:
		for step_i in range(5):
			var frac := (float(step_i) + 0.5) / 5.0
			var strip_w := w * (1.0 - frac * 0.92)
			var strip_h := ridge_h / 5.0 + 0.06
			_add_box_mat(Vector3(0.0, h + 0.16 + frac * ridge_h, gz), Vector3(strip_w, strip_h, 0.24), _cursed_stucco_mat, false, "stucco")

	_add_box_mat(Vector3(w * 0.30, h + ridge_h * 0.65 + 1.0, -d * 0.25), Vector3(0.95, ridge_h + 2.0, 0.95), _cursed_stucco_mat, false, "stucco")
	_add_box_mat(Vector3(w * 0.30, h + ridge_h + 1.65, -d * 0.25), Vector3(1.18, 0.28, 1.18), _cursed_stone_mat, false, "stone")
	_add_box_mat(Vector3(0.0, door_height + 0.34, d * 0.5 + 0.42), Vector3(door_width + 0.85, 0.14, 0.82), _cursed_roof_mat, false, "roof")

	if is_stilt_house:
		for px in [-w * 0.44, 0.0, w * 0.44]:
			for pz in [-d * 0.44, 0.0, d * 0.44, d * 0.5 + 2.2]:
				_add_box_mat(Vector3(px, -0.55, pz), Vector3(0.30, 1.25, 0.30), timber_mat, false, "")

	HollowVisuals.mount_scene(
		_visual_mesh,
		"res://assets/props/lantern.glb",
		0.55,
		1,
		0.0,
		Vector3(door_width * 0.5 + 0.40, 1.95, d * 0.5 + 0.24)
	)
	var glow_bulb := MeshInstance3D.new()
	var gbm := SphereMesh.new()
	gbm.radius = 0.10
	gbm.height = 0.20
	glow_bulb.mesh = gbm
	glow_bulb.position = Vector3(door_width * 0.5 + 0.40, 2.20, d * 0.5 + 0.24)
	_lantern_bulb_mat = StandardMaterial3D.new()
	_lantern_bulb_mat.albedo_color = Color(1.0, 0.82, 0.40)
	_lantern_bulb_mat.emission_enabled = true
	_lantern_bulb_mat.emission = Color(1.0, 0.68, 0.22)
	_lantern_bulb_mat.emission_energy_multiplier = 0.55
	glow_bulb.material_override = _lantern_bulb_mat
	_visual_mesh.add_child(glow_bulb)

func _add_window(pos: Vector3, yaw: float, frame_mat: Material) -> void:
	var win := Node3D.new()
	win.position = pos
	win.rotation.y = yaw
	_visual_mesh.add_child(win)

	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.88, 0.96, 0.08)
	glass.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.11, 0.12, 0.14)
	gmat.roughness = 0.25
	glass.material_override = gmat
	_window_glass_mats.append(gmat)
	win.add_child(glass)

	for bar in [
		{"p": Vector3(0.0, 0.50, 0.03), "s": Vector3(1.08, 0.13, 0.14)},
		{"p": Vector3(0.0, -0.50, 0.03), "s": Vector3(1.12, 0.15, 0.18)},
		{"p": Vector3(-0.47, 0.0, 0.03), "s": Vector3(0.12, 1.0, 0.14)},
		{"p": Vector3(0.47, 0.0, 0.03), "s": Vector3(0.12, 1.0, 0.14)},
		{"p": Vector3(0.0, 0.0, 0.04), "s": Vector3(0.07, 0.94, 0.08)},
		{"p": Vector3(0.0, 0.0, 0.04), "s": Vector3(0.86, 0.07, 0.08)},
		{"p": Vector3(-0.76, 0.0, 0.06), "s": Vector3(0.42, 0.96, 0.06)},
		{"p": Vector3(0.76, 0.0, 0.06), "s": Vector3(0.42, 0.96, 0.06)},
	]:
		var bi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bar["s"]
		bi.mesh = bm
		bi.position = bar["p"]
		bi.material_override = frame_mat
		win.add_child(bi)

	# Abandoned wooden barricade planks nailed diagonally across windows while cursed!
	var boards := Node3D.new()
	boards.name = "AbandonedPlanks"
	for b_rot in [deg_to_rad(14.0), deg_to_rad(-18.0)]:
		var plank := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(1.26, 0.17, 0.06)
		plank.mesh = pbm
		plank.position = Vector3(0.0, 0.14 if b_rot > 0.0 else -0.18, 0.10)
		plank.rotation.z = b_rot
		plank.material_override = frame_mat
		boards.add_child(plank)
	win.add_child(boards)
	_abandoned_boards.append(boards)

func _add_box_mat(pos: Vector3, sz: Vector3, mat: Material, with_collision: bool, kind: String) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	_visual_mesh.add_child(mi)
	if kind == "stucco":
		_stucco_meshes.append(mi)
	elif kind == "roof":
		_roof_meshes.append(mi)
	elif kind == "stone":
		_stone_meshes.append(mi)

	if with_collision:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		cs.position = pos
		_collider_body.add_child(cs)

## Furnishes every enterable house interior inside VisualMesh (100% collision-free so doors, beds & pickups never snag!)
func _build_lived_in_interior(w: float, h: float, d: float, timber_mat: Material) -> void:
	var root := Node3D.new()
	root.name = "InteriorFurnishings"
	_visual_mesh.add_child(root)

	var wood_warm := HollowMaterials.make_dark_timber_material(Color(0.95, 0.84, 0.72))
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.18, 0.19, 0.21)
	iron_mat.metallic = 0.75
	iron_mat.roughness = 0.48
	var ceramic_mat := StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.76, 0.68, 0.56)
	ceramic_mat.roughness = 0.65
	var parchment_mat := StandardMaterial3D.new()
	parchment_mat.albedo_color = Color(0.92, 0.86, 0.70)
	parchment_mat.roughness = 0.90

	# 1. Overhead exposed ceiling timber rafters
	for rz in [-d * 0.30, 0.0, d * 0.30]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w - 0.5, 0.18, 0.20)
		beam.mesh = bm
		beam.position = Vector3(0.0, h - 0.12, rz)
		beam.material_override = timber_mat
		root.add_child(beam)

	# 2. Woven Floor Rug centered in main living room (shifts dusty -> warm tapestry on World Transformation!)
	var rug_z := 0.85 if has_locked_back_room else 0.10
	var rug_w := minf(w * 0.44, 3.8)
	var rug_d := minf(d * 0.34, 2.8) if not has_locked_back_room else minf(d * 0.24, 1.9)
	var rug := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(rug_w, 0.024, rug_d)
	rug.mesh = rm
	rug.position = Vector3(0.0, 0.132, rug_z)
	_interior_rug_mat = StandardMaterial3D.new()
	_interior_rug_mat.albedo_color = Color(0.24, 0.18, 0.16) if is_tavern else Color(0.22, 0.21, 0.19)
	_interior_rug_mat.roughness = 0.95
	rug.material_override = _interior_rug_mat
	root.add_child(rug)

	# 3. Cozy Stone Hearth Fireplace flush against right interior wall with glowing flame & warm OmniLight3D!
	var hearth_z := 1.55 if has_locked_back_room else 0.05
	var hearth_x := w * 0.5 - 0.52
	var hearth := Node3D.new()
	hearth.name = "StoneHearth"
	hearth.position = Vector3(hearth_x, 0.12, hearth_z)
	root.add_child(hearth)

	for part in [
		{"p": Vector3(0.0, 0.85, -0.72), "s": Vector3(0.56, 1.70, 0.28)},
		{"p": Vector3(0.0, 0.85, 0.72),  "s": Vector3(0.56, 1.70, 0.28)},
		{"p": Vector3(0.0, 1.85, 0.0),   "s": Vector3(0.62, 0.42, 1.76)},
		{"p": Vector3(0.06, 2.65, 0.0),  "s": Vector3(0.48, 1.25, 1.12)},
		{"p": Vector3(-0.08, 0.08, 0.0), "s": Vector3(0.76, 0.16, 1.82)},
	]:
		var pi := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = part["s"]
		pi.mesh = pbm
		pi.position = part["p"]
		pi.material_override = _cursed_stone_mat
		hearth.add_child(pi)
		_stone_meshes.append(pi)

	# Wooden mantelpiece
	var mantel := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.72, 0.14, 1.94)
	mantel.mesh = mm
	mantel.position = Vector3(-0.06, 1.62, 0.0)
	mantel.material_override = timber_mat
	hearth.add_child(mantel)

	# Firewood logs + warm glowing hearth flame sprite
	for lz in [-0.18, 0.16]:
		var log_m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.08
		cm.height = 0.72
		log_m.mesh = cm
		log_m.rotation = Vector3(PI * 0.5, 0.28 * signf(lz), 0.0)
		log_m.position = Vector3(-0.04, 0.22, lz)
		log_m.material_override = timber_mat
		hearth.add_child(log_m)

	var flame := MeshInstance3D.new()
	var fqm := QuadMesh.new()
	fqm.size = Vector2(0.78, 0.92)
	flame.mesh = fqm
	flame.position = Vector3(-0.10, 0.62, 0.0)
	flame.rotation_degrees.y = -90.0
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists("res://assets/hollow_pact/vfx/vfx_dragon_fire.png"):
		fmat.albedo_texture = load("res://assets/hollow_pact/vfx/vfx_dragon_fire.png") as Texture2D
	fmat.albedo_color = Color(1.0, 0.85, 0.50, 0.92)
	flame.material_override = fmat
	hearth.add_child(flame)

	_interior_hearth_light = OmniLight3D.new()
	_interior_hearth_light.position = Vector3(-0.65, 1.15, 0.0)
	_interior_hearth_light.light_color = Color(1.0, 0.72, 0.36)
	_interior_hearth_light.light_energy = 1.15 if is_tavern else 0.72
	_interior_hearth_light.omni_range = maxf(w, d) * 1.15
	_interior_hearth_light.omni_attenuation = 1.35
	_interior_hearth_light.shadow_enabled = false
	hearth.add_child(_interior_hearth_light)

	# 4. Hanging central iron-and-wood ceiling lantern
	HollowVisuals.mount_scene(root, "res://assets/props/lantern.glb", 0.52, 1, 0.0, Vector3(0.0, h - 0.82, rug_z))

	# 5. Tavern-specific furnishings vs. Cozy Cottage/Cabin furnishings!
	if is_tavern:
		# Heavy Oak Bar Counter along the back taproom
		var bar_z := -d * 0.5 + 1.85
		var bar := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(w * 0.52, 1.05, 0.72)
		bar.mesh = bbm
		bar.position = Vector3(0.0, 0.64, bar_z)
		bar.material_override = wood_warm
		root.add_child(bar)

		var bar_top := MeshInstance3D.new()
		var btm := BoxMesh.new()
		btm.size = Vector3(w * 0.54, 0.10, 0.88)
		bar_top.mesh = btm
		bar_top.position = Vector3(0.0, 1.18, bar_z)
		bar_top.material_override = timber_mat
		root.add_child(bar_top)

		# Tankard mugs & ale bottles along the bar counter
		for mx in [-1.6, -0.7, 0.4, 1.3]:
			var mug := MeshInstance3D.new()
			var cym := CylinderMesh.new()
			cym.top_radius = 0.075
			cym.bottom_radius = 0.065
			cym.height = 0.22
			mug.mesh = cym
			mug.position = Vector3(mx, 1.34, bar_z + 0.12)
			mug.material_override = ceramic_mat
			root.add_child(mug)

		# Banded Oak Ale Barrels stacked in back corners
		for bp in [
			Vector3(-w * 0.5 + 0.95, 0.52, -d * 0.5 + 0.95),
			Vector3(-w * 0.5 + 1.85, 0.52, -d * 0.5 + 0.95),
			Vector3(w * 0.5 - 0.95,  0.52, -d * 0.5 + 0.95),
			Vector3(w * 0.5 - 1.85,  0.52, -d * 0.5 + 0.95),
		]:
			_add_interior_barrel(root, bp, wood_warm, iron_mat)

		# Tavern dining table + 2 stools on the right side
		_add_interior_table_and_stools(root, Vector3(2.4, 0.12, 1.6), wood_warm, ceramic_mat, parchment_mat)
		# Wall bottle shelf behind bar
		_add_wall_shelf(root, Vector3(0.0, 2.05, -d * 0.5 + 0.36), 0.0, 3.2, timber_mat, ceramic_mat)
	else:
		# Cottage / Cabin writing table & stool tucked cleanly in front-right corner (never blocks door or bed!)
		var tbl_pos := Vector3(w * 0.5 - 1.25, 0.12, d * 0.5 - 1.45)
		_add_interior_table_and_stools(root, tbl_pos, wood_warm, ceramic_mat, parchment_mat)
		# Wall storage shelf on left interior wall
		_add_wall_shelf(root, Vector3(-w * 0.5 + 0.34, 1.92, 0.45 if not has_locked_back_room else 1.55), PI * 0.5, 2.1, timber_mat, ceramic_mat)
		# Corner supply barrel & crate tucked cleanly near front-left wall
		_add_interior_barrel(root, Vector3(-w * 0.5 + 0.85, 0.50, d * 0.5 - 0.95), wood_warm, iron_mat)

	# 6. Subtle dusty cobweb triangles in upper wall corners while cursed (vanish on restoration!)
	var web_mat := StandardMaterial3D.new()
	web_mat.albedo_color = Color(0.76, 0.78, 0.80, 0.24)
	web_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	web_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for cp in [
		{"p": Vector3(-w * 0.5 + 0.55, h - 0.48, d * 0.5 - 0.55), "y": 45.0},
		{"p": Vector3(w * 0.5 - 0.55,  h - 0.48, d * 0.5 - 0.55), "y": -45.0},
	]:
		var web := MeshInstance3D.new()
		var wqm := QuadMesh.new()
		wqm.size = Vector2(0.85, 0.85)
		web.mesh = wqm
		web.position = cp["p"]
		web.rotation_degrees = Vector3(28.0, float(cp["y"]), 0.0)
		web.material_override = web_mat
		root.add_child(web)
		_cursed_interior_props.append(web)

func _add_interior_barrel(parent: Node3D, pos: Vector3, wood_mat: Material, iron_mat: Material) -> void:
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.34
	cm.height = 0.82
	b.mesh = cm
	b.position = pos
	b.material_override = wood_mat
	parent.add_child(b)
	for hy in [-0.24, 0.24]:
		var hoop := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.355
		hm.bottom_radius = 0.355
		hm.height = 0.06
		hoop.mesh = hm
		hoop.position = pos + Vector3(0.0, hy, 0.0)
		hoop.material_override = iron_mat
		parent.add_child(hoop)

func _add_interior_table_and_stools(parent: Node3D, pos: Vector3, wood_mat: Material, ceramic_mat: Material, parchment_mat: Material) -> void:
	var tbl := Node3D.new()
	tbl.position = pos
	parent.add_child(tbl)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.32, 0.09, 0.84)
	top.mesh = tm
	top.position = Vector3(0.0, 0.76, 0.0)
	top.material_override = wood_mat
	tbl.add_child(top)
	for lx in [-0.56, 0.56]:
		for lz in [-0.34, 0.34]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.09, 0.74, 0.09)
			leg.mesh = lm
			leg.position = Vector3(lx, 0.37, lz)
			leg.material_override = wood_mat
			tbl.add_child(leg)
	# Clay mug + parchment scroll on table
	var mug := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.065
	mm.bottom_radius = 0.055
	mm.height = 0.18
	mug.mesh = mm
	mug.position = Vector3(0.32, 0.89, -0.10)
	mug.material_override = ceramic_mat
	tbl.add_child(mug)

	var scroll := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.36, 0.02, 0.26)
	scroll.mesh = sm
	scroll.position = Vector3(-0.18, 0.82, 0.06)
	scroll.rotation.y = 0.22
	scroll.material_override = parchment_mat
	tbl.add_child(scroll)

	# Wooden stool tucked neatly beside the table
	var stool := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 0.22
	stm.bottom_radius = 0.18
	stm.height = 0.48
	stool.mesh = stm
	stool.position = Vector3(-0.15, 0.24, -0.68)
	stool.material_override = wood_mat
	tbl.add_child(stool)

func _add_wall_shelf(parent: Node3D, pos: Vector3, yaw: float, width: float, wood_mat: Material, ceramic_mat: Material) -> void:
	var sh := Node3D.new()
	sh.position = pos
	sh.rotation.y = yaw
	parent.add_child(sh)
	var plank := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(width, 0.08, 0.32)
	plank.mesh = pm
	plank.material_override = wood_mat
	sh.add_child(plank)
	for i in 4:
		var jar := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = 0.07 + float(i % 2) * 0.02
		jm.bottom_radius = 0.09
		jm.height = 0.22 + float(i % 3) * 0.06
		jar.mesh = jm
		jar.position = Vector3(-width * 0.35 + float(i) * (width * 0.24), jm.height * 0.5 + 0.04, 0.0)
		jar.material_override = ceramic_mat
		sh.add_child(jar)
