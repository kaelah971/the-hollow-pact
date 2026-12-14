class_name RCVFX
extends RefCounted
## Lightweight Phase 1 Greybox Combat & World VFX helpers:
## - Floating 3D Damage Numbers (normal white, crit/empowered bright gold, heal emerald)
## - Glowing Cyan/Gold Sword Slash Arcs & 360 Whirlwind Rings
## - Shallow River Water-Splash Particle Bursts
## - Glowing Vertical Loot Beams (Gold Coin / Green Potion) with [E] & walk-over pickup!

static func spawn_damage_number(parent: Node, pos: Vector3, amount: int, is_crit: bool = false, custom_text: String = "", col: Color = Color.WHITE) -> void:
	if parent == null:
		return
	var lbl := Label3D.new()
	lbl.text = custom_text if not custom_text.is_empty() else ("%d!" % amount if is_crit else "%d" % amount)
	lbl.position = pos + Vector3(randf_range(-0.35, 0.35), 1.65, randf_range(-0.35, 0.35))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 56 if is_crit else 40
	lbl.pixel_size = 0.013 if is_crit else 0.010
	lbl.modulate = Color(1.0, 0.88, 0.22) if is_crit else col
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.04, 0.02, 0.95)
	parent.add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + (1.55 if is_crit else 1.15), 0.72)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.72).set_delay(0.18)
	tw.chain().tween_callback(lbl.queue_free)

static func spawn_slash_arc(parent: Node, pos: Vector3, yaw: float, radius: float = 2.1, col: Color = Color(0.16, 0.90, 1.0), is_whirlwind: bool = false, tilt_deg: float = 0.0) -> void:
	if parent == null:
		return
	var arc := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := TAU if is_whirlwind else deg_to_rad(135.0)
	var start_a := 0.0 if is_whirlwind else -span * 0.5
	var segs := 24 if is_whirlwind else 12
	var inner_r := radius * 0.52
	for i in segs:
		var a0 := start_a + (float(i) / float(segs)) * span
		var a1 := start_a + (float(i + 1) / float(segs)) * span
		var p0 := Vector3(sin(a0) * inner_r, 0.0, -cos(a0) * inner_r)
		var p1 := Vector3(sin(a0) * radius, 0.0, -cos(a0) * radius)
		var p2 := Vector3(sin(a1) * radius, 0.0, -cos(a1) * radius)
		var p3 := Vector3(sin(a1) * inner_r, 0.0, -cos(a1) * inner_r)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
	st.generate_normals()
	arc.mesh = st.commit()
	arc.position = pos + Vector3(0.0, 1.05, 0.0)
	arc.rotation = Vector3(deg_to_rad(tilt_deg), yaw, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	arc.material_override = mat
	parent.add_child(arc)

	var tw := arc.create_tween().set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.22, 1.0, 1.22), 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tw.chain().tween_callback(arc.queue_free)

static func spawn_water_splash(parent: Node, pos: Vector3, count: int = 8) -> void:
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.position = Vector3(pos.x, RCWorld.RIVER_WATER_Y + 0.05, pos.z)
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.55
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 52.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 4.5
	var m := SphereMesh.new()
	m.radius = 0.11; m.height = 0.22; m.radial_segments = 6; m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.96, 1.0, 0.88)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.90, 1.0)
	mat.emission_energy_multiplier = 0.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.mesh = m
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(0.75)
	tw.tween_callback(p.queue_free)

static func spawn_loot_beam(parent: Node, pos: Vector3, kind: String, amount: int) -> RCInteractable:
	## Spawns GDD Section 6 Glowing Small Sphere + Vertical Beam (Gold = Coins, Green = Heal Potion)
	var loot := RCInteractable.new()
	loot.name = "LootDrop_%s" % kind
	loot.interact_id = "loot_" + kind
	loot.set_meta("loot_kind", kind)
	loot.set_meta("loot_amount", amount)
	loot.interact_range = 3.2
	loot.position = Vector3(pos.x, maxf(0.0, pos.y), pos.z)
	var is_potion := (kind == "potion")
	var col := Color(0.20, 0.92, 0.42) if is_potion else Color(1.0, 0.82, 0.18)
	loot.prompt_text = "[E] PICKUP +%d Heal Potion" % amount if is_potion else "[E] PICKUP +%d Gold Coins" % amount
	parent.add_child(loot)

	var vm := Node3D.new()
	vm.name = "VisualMesh"
	loot.add_child(vm)
	loot.visual_mesh = vm

	# Glowing Orb
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28; sm.height = 0.56
	orb.mesh = sm
	orb.position = Vector3(0.0, 0.45, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = col
	omat.emission_enabled = true
	omat.emission = col
	omat.emission_energy_multiplier = 2.6
	orb.material_override = omat
	vm.add_child(orb)

	# Glowing Vertical Loot Beam (Ref 2 & 4!)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.06; bm.bottom_radius = 0.22; bm.height = 5.2
	beam.mesh = bm
	beam.position = Vector3(0.0, 2.7, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.46)
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 2.4
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bmat
	vm.add_child(beam)

	loot.label_3d = RCInteractable.create_label(vm, "[E] PICKUP %s" % ("POTION" if is_potion else "%dG" % amount), Vector3(0.0, 1.35, 0.0), col, 0.009)
	return loot
