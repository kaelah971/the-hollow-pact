class_name HollowMaterials
extends RefCounted
## Reference-video (BotW painterly sunlit fantasy) PBR Texture Library,
## Stylized Cloud Sky Shader, Animated River/Waterfall Shaders & Lush Curved Grass.

static var _cache: Dictionary = {}

static func _load_tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is Texture2D:
		_cache[path] = res
		return res
	return null

static func _apply_pbr_pair(mat: StandardMaterial3D, alb_path: String, nrm_path: String, uv_scale: float, nrm_scale: float, rough: float) -> void:
	var alb := _load_tex(alb_path)
	if alb != null:
		mat.albedo_texture = alb
	var nrm := _load_tex(nrm_path)
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = nrm_scale
	mat.roughness = rough
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)

# ---------------------------------------------------------------------------
# World Terrain & Architecture PBR Materials (100% Real 512px Painterly Maps!)
# ---------------------------------------------------------------------------
static func apply_grass_pbr(mat: StandardMaterial3D) -> void:
	_apply_pbr_pair(
		mat,
		"res://assets/hollow_pact/textures/meadow_grass_albedo.png",
		"res://assets/hollow_pact/textures/meadow_grass_normal.png",
		0.18, 0.72, 0.90
	)

static func apply_cursed_ground_pbr(mat: StandardMaterial3D) -> void:
	_apply_pbr_pair(
		mat,
		"res://assets/hollow_pact/textures/cursed_ground_albedo.png",
		"res://assets/hollow_pact/textures/meadow_grass_normal.png",
		0.18, 0.85, 0.94
	)

static func make_cursed_stucco_material() -> StandardMaterial3D:
	if _cache.has("cursed_stucco_mat"):
		return _cache["cursed_stucco_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.86, 0.84)
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/cursed_stucco_albedo.png", "res://assets/hollow_pact/textures/stucco_plaster_normal.png", 0.34, 0.85, 0.94)
	_cache["cursed_stucco_mat"] = m
	return m

static func make_cursed_roof_material() -> StandardMaterial3D:
	if _cache.has("cursed_roof_mat"):
		return _cache["cursed_roof_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.84, 0.84, 0.86)
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/cursed_roof_albedo.png", "res://assets/hollow_pact/textures/terracotta_roof_normal.png", 0.42, 1.05, 0.92)
	_cache["cursed_roof_mat"] = m
	return m

static func make_cursed_stone_material() -> StandardMaterial3D:
	if _cache.has("cursed_stone_mat"):
		return _cache["cursed_stone_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.88, 0.85)
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/cursed_stone_albedo.png", "res://assets/hollow_pact/textures/stone_wall_normal.png", 0.38, 1.15, 0.94)
	_cache["cursed_stone_mat"] = m
	return m

static func apply_dirt_track_pbr(mat: StandardMaterial3D) -> void:
	_apply_pbr_pair(
		mat,
		"res://assets/hollow_pact/textures/cobble_path_albedo.png",
		"res://assets/hollow_pact/textures/cobble_path_normal.png",
		0.28, 0.85, 0.90
	)

static func apply_hill_rock_pbr(mat: StandardMaterial3D) -> void:
	_apply_pbr_pair(
		mat,
		"res://assets/hollow_pact/textures/mountain_cliff_albedo.png",
		"res://assets/hollow_pact/textures/mountain_cliff_normal.png",
		0.09, 1.05, 0.90
	)

static func apply_swamp_water_pbr(mat: StandardMaterial3D) -> void:
	var nrm := _load_tex("res://assets/hollow_pact/textures/meadow_grass_normal.png")
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = 0.28
	mat.roughness = 0.10
	mat.metallic = 0.12
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.08, 0.08, 0.08)

static func make_stucco_material(tint: Color = Color(1.0, 0.96, 0.86)) -> StandardMaterial3D:
	var key := "stucco_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/stucco_plaster_albedo.png", "res://assets/hollow_pact/textures/stucco_plaster_normal.png", 0.34, 0.65, 0.88)
	_cache[key] = m
	return m

static func make_terracotta_roof_material(tint: Color = Color(1.0, 0.95, 0.88)) -> StandardMaterial3D:
	var key := "roof_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/terracotta_roof_albedo.png", "res://assets/hollow_pact/textures/terracotta_roof_normal.png", 0.42, 0.95, 0.84)
	_cache[key] = m
	return m

static func make_stone_wall_material(tint: Color = Color(0.96, 0.94, 0.88)) -> StandardMaterial3D:
	var key := "stone_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/stone_wall_albedo.png", "res://assets/hollow_pact/textures/stone_wall_normal.png", 0.38, 1.05, 0.90)
	_cache[key] = m
	return m

static func make_dark_timber_material(tint: Color = Color(0.92, 0.88, 0.82)) -> StandardMaterial3D:
	var key := "timber_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/dark_timber_albedo.png", "res://assets/hollow_pact/textures/dark_timber_normal.png", 0.55, 0.85, 0.88)
	_cache[key] = m
	return m

static func make_bridge_stone_material() -> StandardMaterial3D:
	if _cache.has("bridge_stone_mat"):
		return _cache["bridge_stone_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.98, 0.95, 0.88)
	_apply_pbr_pair(m, "res://assets/hollow_pact/textures/bridge_flagstone_albedo.png", "res://assets/hollow_pact/textures/bridge_flagstone_normal.png", 0.34, 0.95, 0.86)
	_cache["bridge_stone_mat"] = m
	return m

static func make_mountain_rock_material() -> StandardMaterial3D:
	if _cache.has("mountain_rock_mat"):
		return _cache["mountain_rock_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.94, 0.96)
	apply_hill_rock_pbr(m)
	_cache["mountain_rock_mat"] = m
	return m

static func make_riverbed_pebbles_material() -> StandardMaterial3D:
	if _cache.has("riverbed_pebbles_mat"):
		return _cache["riverbed_pebbles_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.90, 0.85)
	_apply_pbr_pair(
		m,
		"res://assets/hollow_pact/textures/riverbed_pebbles_albedo.png",
		"res://assets/hollow_pact/textures/riverbed_pebbles_normal.png",
		0.42, 1.15, 0.32
	)
	_cache["riverbed_pebbles_mat"] = m
	return m

static func make_wet_boulder_material() -> StandardMaterial3D:
	if _cache.has("wet_boulder_mat"):
		return _cache["wet_boulder_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.48, 0.45)
	_apply_pbr_pair(
		m,
		"res://assets/hollow_pact/textures/mountain_cliff_albedo.png",
		"res://assets/hollow_pact/textures/mountain_cliff_normal.png",
		0.24, 1.25, 0.28
	)
	_cache["wet_boulder_mat"] = m
	return m

static func build_craggy_boulder_mesh(seed_val: int = 42) -> ArrayMesh:
	var key := "craggy_boulder_%d" % seed_val
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := 9
	var lon := 12
	var s1 := float(seed_val) * 1.37
	var s2 := float(seed_val) * 2.71
	var verts: Array[Vector3] = []
	for iy in range(lat + 1):
		var v := float(iy) / float(lat)
		var phi := v * PI
		for ix in range(lon + 1):
			var u := float(ix) / float(lon)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			# Multi-frequency rocky crag displacement (angular faceted stone, never a sphere!)
			var d1 := sin(dir.x * 3.1 + s1) * cos(dir.z * 2.7 - s2) * 0.22
			var d2 := sin(dir.y * 4.8 + dir.x * 3.4 + s2) * 0.14
			var d3 := absf(sin(dir.x * 7.2 - dir.z * 6.5 + s1)) * 0.09
			var r := 0.85 + d1 + d2 - d3
			var p := dir * r
			# Flatten underside slightly so boulders seat firmly into riverbanks
			if p.y < 0.0:
				p.y *= 0.58
			verts.append(p)
	var stride := lon + 1
	for iy in range(lat):
		for ix in range(lon):
			var i0 := iy * stride + ix
			var i1 := i0 + 1
			var i2 := i0 + stride
			var i3 := i2 + 1
			# Outward-facing clockwise winding in Godot so front faces are solid & properly lit!
			st.add_vertex(verts[i0]); st.add_vertex(verts[i2]); st.add_vertex(verts[i1])
			st.add_vertex(verts[i1]); st.add_vertex(verts[i2]); st.add_vertex(verts[i3])
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh

static func build_river_reed_mesh() -> ArrayMesh:
	if _cache.has("river_reed_mesh_v2"):
		return _cache["river_reed_mesh_v2"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9901
	# 13 tall razor-thin marsh reeds & sedge blades matching reference video (eL4-4jm5ruzYVkvU.mp4)!
	for i in 13:
		var ang := (float(i) / 13.0) * TAU + rng.randf_range(-0.22, 0.22)
		var r_off := rng.randf_range(0.02, 0.34)
		var cx := cos(ang) * r_off
		var cz := sin(ang) * r_off
		var bw := rng.randf_range(0.018, 0.032)
		var h := rng.randf_range(0.95, 2.05)
		var lean := rng.randf_range(0.10, 0.38)
		var bx := -sin(ang) * bw
		var bz := cos(ang) * bw
		var lx := cos(ang) * lean
		var lz := sin(ang) * lean
		var p0 := Vector3(cx - bx, 0.0, cz - bz)
		var p1 := Vector3(cx + bx, 0.0, cz + bz)
		var p2 := Vector3(cx + bx * 0.45 + lx * 0.5, h * 0.55, cz + bz * 0.45 + lz * 0.5)
		var p3 := Vector3(cx - bx * 0.45 + lx * 0.5, h * 0.55, cz - bz * 0.45 + lz * 0.5)
		var tip := Vector3(cx + lx, h, cz + lz)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
		st.add_vertex(p3); st.add_vertex(p2); st.add_vertex(tip)
	var mesh := st.commit()
	_cache["river_reed_mesh_v2"] = mesh
	return mesh

static func build_cattail_head_mesh() -> ArrayMesh:
	## Iconic dark-brown cylindrical swamp cattail seed heads on tall stalks (reference frames 10 & 18!)
	if _cache.has("cattail_head_mesh"):
		return _cache["cattail_head_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offsets := [Vector3(0.06, 1.48, 0.04), Vector3(-0.10, 1.28, -0.05), Vector3(0.02, 1.66, -0.08)]
	for c_pos in offsets:
		var r := 0.036
		var h := 0.24
		var segs := 6
		for s in segs:
			var a0 := (float(s) / float(segs)) * TAU
			var a1 := (float(s + 1) / float(segs)) * TAU
			var b0: Vector3 = c_pos + Vector3(cos(a0) * r, 0.0, sin(a0) * r)
			var b1: Vector3 = c_pos + Vector3(cos(a1) * r, 0.0, sin(a1) * r)
			var t0: Vector3 = c_pos + Vector3(cos(a0) * r, h, sin(a0) * r)
			var t1: Vector3 = c_pos + Vector3(cos(a1) * r, h, sin(a1) * r)
			st.set_normal(Vector3(cos(a0), 0.2, sin(a0)).normalized())
			st.add_vertex(b0); st.add_vertex(t0); st.add_vertex(b1)
			st.add_vertex(b1); st.add_vertex(t0); st.add_vertex(t1)
	var mesh := st.commit()
	_cache["cattail_head_mesh"] = mesh
	return mesh

static func build_lily_pad_mesh() -> ArrayMesh:
	## Notched organic circular swamp lily pad cluster (reference frames 2, 35, 43!)
	if _cache.has("lily_pad_mesh"):
		return _cache["lily_pad_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var r := 0.42
	# Leave a natural V-notch wedge missing between segment 0 and 1!
	for s in range(1, segs):
		var a0 := (float(s) / float(segs)) * TAU
		var a1 := (float(s + 1) / float(segs)) * TAU
		var p0 := Vector3(cos(a0) * r, 0.008, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.008, sin(a1) * r)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0.0, 0.0, 0.0))
		st.add_vertex(p0)
		st.add_vertex(p1)
	var mesh := st.commit()
	_cache["lily_pad_mesh"] = mesh
	return mesh

static func build_underwater_weed_mesh() -> ArrayMesh:
	## Swaying submerged river kelp / aquatic waterweed ribbon cluster rooted on the riverbed floor
	if _cache.has("underwater_weed_mesh"):
		return _cache["underwater_weed_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	for i in 7:
		var ang := (float(i) / 7.0) * TAU + rng.randf_range(-0.3, 0.3)
		var r_off := rng.randf_range(0.02, 0.22)
		var cx := cos(ang) * r_off
		var cz := sin(ang) * r_off
		var bw := rng.randf_range(0.045, 0.075)
		var h := rng.randf_range(0.45, 0.78)
		var drift := rng.randf_range(0.28, 0.55) # leans downstream with current!
		var bx := -sin(ang) * bw
		var bz := cos(ang) * bw
		var p0 := Vector3(cx - bx, 0.0, cz - bz)
		var p1 := Vector3(cx + bx, 0.0, cz + bz)
		var p2 := Vector3(cx + bx * 0.65 - drift * 0.5, h * 0.55, cz + bz * 0.65)
		var p3 := Vector3(cx - bx * 0.65 - drift * 0.5, h * 0.55, cz - bz * 0.65)
		var tip := Vector3(cx - drift, h, cz)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
		st.add_vertex(p3); st.add_vertex(p2); st.add_vertex(tip)
	var mesh := st.commit()
	_cache["underwater_weed_mesh"] = mesh
	return mesh

static func build_waterfall_crest_mesh(width: float = 8.4, bend_radius: float = 3.2) -> ArrayMesh:
	## Curved 90-degree hydraulic spillway lip smoothly bending horizontal mountain stream into vertical waterfall!
	if _cache.has("waterfall_crest_mesh"):
		return _cache["waterfall_crest_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_u := 14
	var segs_v := 14
	for iv in range(segs_v):
		var v0 := float(iv) / float(segs_v)
		var v1 := float(iv + 1) / float(segs_v)
		# Angle bends from 0 (horizontal top stream at -Z) smoothly to PI/2 (vertical plunge down -Y at +Z)!
		var a0 := v0 * (PI * 0.52)
		var a1 := v1 * (PI * 0.52)
		var z0 := sin(a0) * bend_radius
		var y0 := (cos(a0) - 1.0) * bend_radius
		var z1 := sin(a1) * bend_radius
		var y1 := (cos(a1) - 1.0) * bend_radius
		var n0 := Vector3(0.0, cos(a0), sin(a0)).normalized()
		var n1 := Vector3(0.0, cos(a1), sin(a1)).normalized()
		for iu in range(segs_u):
			var u0 := float(iu) / float(segs_u)
			var u1 := float(iu + 1) / float(segs_u)
			var x0 := (u0 - 0.5) * width
			var x1 := (u1 - 0.5) * width
			var p00 := Vector3(x0, y0, z0)
			var p10 := Vector3(x1, y0, z0)
			var p01 := Vector3(x0, y1, z1)
			var p11 := Vector3(x1, y1, z1)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0 * 0.35)); st.add_vertex(p00)
			st.set_normal(n0); st.set_uv(Vector2(u1, v0 * 0.35)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u0, v1 * 0.35)); st.add_vertex(p01)
			st.set_normal(n0); st.set_uv(Vector2(u1, v0 * 0.35)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1 * 0.35)); st.add_vertex(p11)
			st.set_normal(n1); st.set_uv(Vector2(u0, v1 * 0.35)); st.add_vertex(p01)
	var mesh := st.commit()
	_cache["waterfall_crest_mesh"] = mesh
	return mesh

static func build_swamp_cypress_meshes(seed_val: int = 17) -> Dictionary:
	## Procedural Flooded Bayou Cypress Tree (buttressed trunk + gnarly branches + hanging Spanish moss!)
	var key := "swamp_cypress_%d" % seed_val
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_moss := SurfaceTool.new()
	st_moss.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Helper to add tapered trunk/branch tube
	var add_tube := func(p_bot: Vector3, p_top: Vector3, r_bot: float, r_top: float, segs: int):
		var axis := (p_top - p_bot)
		var up_dir := axis.normalized()
		var side := up_dir.cross(Vector3.RIGHT)
		if side.length_squared() < 0.01:
			side = up_dir.cross(Vector3.FORWARD)
		side = side.normalized()
		var fwd := side.cross(up_dir).normalized()
		for s in segs:
			var a0 := (float(s) / float(segs)) * TAU
			var a1 := (float(s + 1) / float(segs)) * TAU
			var d0 := side * cos(a0) + fwd * sin(a0)
			var d1 := side * cos(a1) + fwd * sin(a1)
			var b0 := p_bot + d0 * r_bot
			var b1 := p_bot + d1 * r_bot
			var t0 := p_top + d0 * r_top
			var t1 := p_top + d1 * r_top
			st_wood.set_normal(d0); st_wood.add_vertex(b0)
			st_wood.set_normal(d0); st_wood.add_vertex(t0)
			st_wood.set_normal(d1); st_wood.add_vertex(b1)
			st_wood.set_normal(d1); st_wood.add_vertex(b1)
			st_wood.set_normal(d0); st_wood.add_vertex(t0)
			st_wood.set_normal(d1); st_wood.add_vertex(t1)

	# Flared buttressed swamp cypress trunk rising out of the water (Y = -1.6 -> Y = 9.5m)
	var lean_x := rng.randf_range(-0.65, 0.65)
	var lean_z := rng.randf_range(-0.65, 0.65)
	var p0 := Vector3(0.0, -1.6, 0.0)
	var p1 := Vector3(lean_x * 0.25, 1.4, lean_z * 0.25)
	var p2 := Vector3(lean_x * 0.65, 5.4, lean_z * 0.65)
	var p3 := Vector3(lean_x, 9.6, lean_z)
	add_tube.call(p0, p1, 0.88, 0.44, 7)
	add_tube.call(p1, p2, 0.44, 0.30, 7)
	add_tube.call(p2, p3, 0.30, 0.14, 6)

	# 6 reaching crooked bayou limbs + hanging Spanish Moss ribbons draped downward!
	for bi in 6:
		var ang := (float(bi) / 6.0) * TAU + rng.randf_range(-0.35, 0.35)
		var bh := rng.randf_range(4.2, 8.8)
		var start_p := p1.lerp(p3, clampf((bh - 1.4) / 8.2, 0.0, 1.0))
		var blen := rng.randf_range(2.6, 4.8)
		var end_p := start_p + Vector3(cos(ang) * blen, rng.randf_range(0.6, 2.2), sin(ang) * blen)
		add_tube.call(start_p, end_p, 0.16, 0.05, 5)
		# Sub-twig
		var mid_p := start_p.lerp(end_p, 0.55)
		var sub_p := mid_p + Vector3(cos(ang + 0.6) * blen * 0.55, rng.randf_range(0.8, 1.8), sin(ang + 0.6) * blen * 0.55)
		add_tube.call(mid_p, sub_p, 0.09, 0.03, 4)

		# Draped Spanish Moss curtains & wispy canopy hanging from each branch (reference frames 2, 35, 43!)
		for mi in 3:
			var mp := start_p.lerp(end_p, 0.38 + float(mi) * 0.28)
			var drop := rng.randf_range(1.4, 2.8)
			var mw := rng.randf_range(0.28, 0.52)
			var perp := Vector3(-sin(ang), 0.0, cos(ang)) * mw
			var m0 := mp - perp
			var m1 := mp + perp
			var m2 := mp + perp * 0.35 + Vector3(0.0, -drop, 0.0)
			var m3 := mp - perp * 0.35 + Vector3(0.0, -drop, 0.0)
			st_moss.set_normal(Vector3(cos(ang), 0.2, sin(ang)))
			st_moss.set_uv(Vector2(0.0, 0.0)); st_moss.add_vertex(m0)
			st_moss.set_uv(Vector2(1.0, 0.0)); st_moss.add_vertex(m1)
			st_moss.set_uv(Vector2(0.85, 1.0)); st_moss.add_vertex(m2)
			st_moss.set_uv(Vector2(0.0, 0.0)); st_moss.add_vertex(m0)
			st_moss.set_uv(Vector2(0.85, 1.0)); st_moss.add_vertex(m2)
			st_moss.set_uv(Vector2(0.15, 1.0)); st_moss.add_vertex(m3)

	st_wood.generate_normals()
	var res := {"wood": st_wood.commit(), "moss": st_moss.commit()}
	_cache[key] = res
	return res

# ---------------------------------------------------------------------------
# Custom Stylized Sky Shader with Drifting Painterly Cumulus Clouds & Stars!
# ---------------------------------------------------------------------------
const CLOUD_SKY_SHADER := """
shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.14, 0.44, 0.78);
uniform vec3 sky_horizon : source_color = vec3(0.56, 0.80, 0.88);
uniform vec3 ground_col : source_color = vec3(0.24, 0.36, 0.24);
uniform vec3 cloud_lit : source_color = vec3(1.00, 0.98, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.76, 0.88);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.78);
uniform vec3 moon_dir = vec3(0.38, 0.56, -0.73);
uniform float moon_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.56;
uniform float star_strength : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = rot * p * 2.04 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);

	// Cerulean zenith -> luminous turquoise-cream horizon gradient
	vec3 col = mix(sky_horizon, sky_top, pow(h, 0.55));
	if (dir.y < 0.0) {
		col = mix(sky_horizon, ground_col, clamp(-dir.y * 4.5, 0.0, 1.0));
	}

	// Sun disc & golden atmospheric scattering glow (fades out at night)
	vec3 sdir = normalize(LIGHT0_DIRECTION);
	float sdot = max(dot(dir, sdir), 0.0);
	float day_w = 1.0 - moon_strength;
	col += sun_col * pow(sdot, 9.0) * 0.22 * day_w;
	col += sun_col * smoothstep(0.9965, 0.9992, sdot) * 1.4 * day_w;

	// Luminous Full Moon disc, lunar craters & silver-blue moonbeam atmospheric halo at night!
	vec3 mdir = normalize(moon_dir);
	float mdot = max(dot(dir, mdir), 0.0);
	vec3 moon_disc_col = vec3(0.0);
	if (moon_strength > 0.01) {
		col += vec3(0.45, 0.62, 0.92) * pow(mdot, 5.5) * 0.36 * moon_strength;
		col += vec3(0.76, 0.88, 1.0) * pow(mdot, 36.0) * 0.62 * moon_strength;
		float disc = smoothstep(0.9958, 0.9974, mdot);
		if (disc > 0.001) {
			vec2 m_uv = (dir.xy - mdir.xy) * 28.0;
			float mare = fbm(m_uv * 1.8 + vec2(3.1, 1.7));
			vec3 lunar_surf = mix(vec3(0.76, 0.82, 0.92), vec3(1.0, 1.0, 0.98), smoothstep(0.32, 0.68, mare));
			moon_disc_col = lunar_surf * disc * 2.1 * moon_strength;
			col += moon_disc_col;
		}
	}

	// Fine pinpoint twinkling stars behind wispy night clouds (fade gently near the bright moon halo)
	if (star_strength > 0.01 && dir.y > 0.05) {
		vec2 sp = dir.xz / (dir.y + 0.42) * 165.0;
		vec2 sid = floor(sp);
		vec2 sf = fract(sp) - 0.5;
		float st = hash21(sid);
		if (st > 0.986) {
			vec2 jitter = vec2(hash21(sid + 13.7) - 0.5, hash21(sid + 41.3) - 0.5) * 0.55;
			float d = length(sf - jitter);
			float star_dot = smoothstep(0.16, 0.02, d);
			float twinkle = 0.60 + 0.40 * sin(TIME * 2.6 + st * 120.0);
			float moon_dim = 1.0 - smoothstep(0.82, 0.98, mdot) * 0.85;
			col += vec3(0.88, 0.94, 1.0) * star_dot * star_strength * twinkle * moon_dim * smoothstep(0.05, 0.28, dir.y) * 0.95;
		}
	}

	// Painterly drifting cumulus clouds across the dome (sunlit cream by day, silver-rimmed moonlit clouds by night!)
	if (dir.y > 0.01) {
		vec2 plane_uv = dir.xz / (dir.y + 0.14);
		vec2 drift = vec2(TIME * 0.012, TIME * 0.004);
		float n1 = fbm(plane_uv * 0.78 + drift);
		float n2 = fbm(plane_uv * 1.85 - drift * 0.6 + vec2(4.2, 2.8));
		float shape = n1 * 0.72 + n2 * 0.28;

		float thresh = mix(0.64, 0.36, cloud_coverage);
		float alpha = smoothstep(thresh, thresh + 0.13, shape);
		alpha *= smoothstep(0.01, 0.14, dir.y);

		vec3 active_l = normalize(mix(sdir, mdir, moon_strength));
		float active_dot = mix(sdot, mdot, moon_strength);
		float lit_sample = fbm((plane_uv + active_l.xz * 0.14) * 0.78 + drift);
		float light_k = clamp((shape - lit_sample) * 2.6 + 0.58 + pow(active_dot, 4.0) * 0.38, 0.0, 1.0);
		vec3 ccol = mix(cloud_shade, cloud_lit, light_k);
		// Silver rim scattering when clouds drift near the Full Moon
		ccol += vec3(0.68, 0.80, 1.0) * pow(mdot, 8.0) * 0.45 * moon_strength;
		col = mix(col, ccol, alpha * mix(0.94, 0.76, moon_strength));
		// Let the bright moon disc softly glow through thin cloud veils
		col += moon_disc_col * (1.0 - alpha * 0.68) * 0.35;
	}

	COLOR = col;
}
"""

static func create_stylized_cloud_sky_material() -> ShaderMaterial:
	var sh: Shader = _cache.get("cloud_sky_shader", null)
	if sh == null:
		sh = Shader.new()
		sh.code = CLOUD_SKY_SHADER
		_cache["cloud_sky_shader"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat

# ---------------------------------------------------------------------------
# Photorealistic Per-Pixel FFT Water, Multi-Layer Waterfall & Plunge Boil Shaders
# (Full per-pixel optical Fresnel, dual-normal GGX sun/moon glints, underwater caustics,
#  lacy whitewater foam & sky/cloud reflections — immune to force_vertex_shading!)
# ---------------------------------------------------------------------------
const RIVER_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform sampler2D normal_tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex_b : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_caustic_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec4 shallow_color : source_color = vec4(0.11, 0.25, 0.24, 0.52);
uniform vec4 deep_color : source_color = vec4(0.03, 0.08, 0.11, 0.93);
uniform vec4 foam_color : source_color = vec4(0.86, 0.91, 0.94, 0.92);
uniform vec3 sky_reflect_col : source_color = vec3(0.46, 0.66, 0.80);
uniform vec3 sky_top_col : source_color = vec3(0.14, 0.34, 0.58);
uniform vec3 sun_dir = vec3(-0.52, 0.58, -0.62);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 moon_dir = vec3(0.36, 0.56, -0.74);
uniform float moon_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fog_color : source_color = vec3(0.40, 0.43, 0.46);
uniform float fog_density = 0.0040;

uniform vec2 flow_dir = vec2(-1.0, 0.0);
uniform float flow_speed = 0.62;
uniform float wave_amp = 0.038;
uniform float rapids_amount : hint_range(0.0, 1.0) = 0.24;
uniform float is_circular : hint_range(0.0, 1.0) = 0.0;
uniform float edge_fade_enabled : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 fdir = normalize(flow_dir + vec2(0.0001, 0.0));
	float p1 = dot(wp.xz, fdir) * 0.75 - TIME * flow_speed * 2.8;
	float p2 = dot(wp.xz, vec2(-fdir.y, fdir.x)) * 1.15 + TIME * 1.45;
	float p3 = (wp.x * 0.42 - wp.z * 0.38) - TIME * flow_speed * 1.9;
	float h = sin(p1) * 0.48 + sin(p2) * 0.28 + cos(p3) * 0.24;
	VERTEX.y += h * wave_amp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 unpack_n(vec3 c) {
	return normalize(vec3(c.r * 2.0 - 1.0, c.b * 2.0 - 1.0, c.g * 2.0 - 1.0));
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 fdir = normalize(flow_dir + vec2(0.0001, 0.0));
	vec2 perp = vec2(-fdir.y, fdir.x);

	// Dual-scale world-space scrolling smooth liquid FFT normal maps (silky fluid waves, zero static grain!)
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	// Distance-attenuate high-frequency ripple amplitude so far lake/river water reflects smoothly like glass!
	float dist_smooth = clamp(1.0 - (cam_dist - 12.0) / 72.0, 0.22, 1.0);

	vec2 uv_a = wp * 0.068 - fdir * TIME * flow_speed * 0.19 + perp * sin(TIME * 0.18 + wp.x * 0.04) * 0.02;
	vec2 uv_b = wp * 0.145 - fdir * TIME * flow_speed * 0.31 - perp * TIME * 0.025 + vec2(0.37, 0.61);

	vec3 n_a = texture(normal_tex_a, uv_a).rgb * 2.0 - 1.0;
	vec3 n_b = texture(normal_tex_b, uv_b).rgb * 2.0 - 1.0;

	// Silky liquid surface normal (realistic gentle wave tilt, stronger in churning rapids!)
	float chop = mix(0.42, 0.82, rapids_amount) * dist_smooth;
	vec3 N = normalize(vec3(
		(n_a.x * 0.64 + n_b.x * 0.36) * chop,
		2.85,
		(n_a.y * 0.64 + n_b.y * 0.36) * chop
	));

	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndotv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = clamp(0.04 + 0.96 * pow(1.0 - ndotv, 4.2), 0.0, 1.0);

	// Organic shoreline distance (rectangular channel OR circular plunge pool)
	float edge_dist;
	if (is_circular > 0.5) {
		edge_dist = clamp(1.0 - length(UV * 2.0 - vec2(1.0)), 0.0, 1.0);
	} else {
		edge_dist = min(UV.y, 1.0 - UV.y) * 2.0;
	}
	vec3 fc_main = texture(foam_caustic_tex, wp * 0.12 - fdir * TIME * flow_speed * 0.24).rgb;
	vec3 fc_fine = texture(foam_caustic_tex, wp * 0.26 - fdir * TIME * flow_speed * 0.38 + vec2(0.41, 0.17)).rgb;
	float shore_warp = (fc_main.b - 0.5) * 0.22 + (fc_fine.b - 0.5) * 0.10;
	float depth_k = clamp(smoothstep(0.02, 0.46, edge_dist + shore_warp * 0.42), 0.0, 1.0);
	if (edge_fade_enabled < 0.5) {
		depth_k = clamp(0.58 + (fc_main.b - 0.5) * 0.32, 0.28, 1.0);
	}

	// Beer-Lambert underwater depth absorption + animated refracted Worley caustics on shallow bed
	float caustic = clamp(fc_main.r * 0.62 + fc_fine.r * 0.50, 0.0, 1.0);
	float day_w = 1.0 - moon_strength * 0.72;
	vec3 body_col = mix(shallow_color.rgb, deep_color.rgb, pow(depth_k, 0.68));
	// Refracted sunlit/moonlit caustics shimmer realistically across submerged stones!
	vec3 caustic_tint = mix(sun_color, vec3(0.62, 0.80, 1.0), moon_strength);
	body_col += caustic_tint * caustic * (1.0 - depth_k * 0.58) * (0.28 * day_w + 0.07) * dist_smooth;

	// Natural glassy mirror reflection (RDR2 / Bayou reference: dark grounded bank/canopy shadow + golden sky sheen!)
	vec3 R = reflect(-V, N);
	float ry = clamp(R.y, 0.0, 1.0);
	vec3 dark_canopy_refl = mix(deep_color.rgb * 0.85, vec3(0.06, 0.08, 0.06), 0.45);
	vec3 horizon_tint = mix(dark_canopy_refl, sky_reflect_col * 0.86, smoothstep(0.0, 0.24, ry));
	vec3 refl_sky = mix(horizon_tint, sky_top_col * 0.88, pow(ry, 0.62));
	// Soft reflected drifting clouds & tree-canopy shadow bands across the liquid mirror
	vec2 cloud_uv = (R.xz / (ry + 0.36)) * 0.14 + vec2(TIME * 0.005, TIME * 0.002);
	float cld = texture(foam_caustic_tex, cloud_uv).b;
	vec3 cloud_col = mix(sky_reflect_col * 1.12, vec3(0.76, 0.86, 0.98), moon_strength);
	refl_sky = mix(refl_sky, cloud_col, smoothstep(0.46, 0.78, cld) * 0.32 * smoothstep(0.04, 0.35, ry));

	vec3 water_col = mix(body_col, refl_sky, clamp(0.14 + fresnel * 0.82, 0.0, 0.93));

	// High-contrast shimmering sunlight / moonlight specular ribbon across liquid ripples (reference frames 2 & 43!)
	vec3 L_sun = normalize(sun_dir);
	vec3 H_sun = normalize(L_sun + V);
	float spec_sun_sharp = pow(max(dot(N, H_sun), 0.0), 340.0) * 3.2;
	float spec_sun_mid = pow(max(dot(N, H_sun), 0.0), 64.0) * 0.55;
	float spec_sun_broad = pow(max(dot(N, H_sun), 0.0), 18.0) * 0.18;
	water_col += sun_color * (spec_sun_sharp + spec_sun_mid + spec_sun_broad) * (1.0 - moon_strength * 0.88);

	if (moon_strength > 0.02) {
		vec3 L_moon = normalize(moon_dir);
		vec3 H_moon = normalize(L_moon + V);
		float spec_moon_sharp = pow(max(dot(N, H_moon), 0.0), 220.0) * 2.15;
		float spec_moon_broad = pow(max(dot(N, H_moon), 0.0), 26.0) * 0.30;
		water_col += vec3(0.78, 0.90, 1.0) * (spec_moon_sharp + spec_moon_broad) * moon_strength;
	}

	// Organic lacy whitewater foam (subtle near banks, strong in rapids!)
	float foam_web = clamp(fc_main.g * 0.60 + fc_fine.g * 0.55, 0.0, 1.0);
	float shore_band = smoothstep(0.18, 0.01, edge_dist + shore_warp) * edge_fade_enabled;
	float bank_foam = smoothstep(0.42, 0.82, foam_web + shore_band * 0.45) * shore_band * 0.62;
	float wave_crest = clamp((n_a.x + n_b.y) * 0.45 + 0.5, 0.0, 1.0);
	float rapids_foam = smoothstep(0.68 - rapids_amount * 0.25, 0.92, foam_web * 0.70 + wave_crest * 0.40) * rapids_amount * 0.68;
	float foam = clamp(bank_foam + rapids_foam, 0.0, 1.0);

	float foam_lit = mix(0.92, 0.54, moon_strength);
	vec3 final_col = mix(water_col, foam_color.rgb * foam_lit, foam * 0.72);

	// Smooth exponential distance fog matching WorldEnvironment
	float fog_f = 1.0 - exp(-cam_dist * fog_density);
	final_col = mix(final_col, fog_color, clamp(fog_f, 0.0, 0.88));

	// Realistic transparency: clearly see submerged riverbed pebbles & underwater weeds when looking down!
	float base_alpha = mix(shallow_color.a, deep_color.a, pow(depth_k, 0.62));
	float shore_soft = mix(1.0, smoothstep(0.0, 0.07, edge_dist + shore_warp * 0.18), edge_fade_enabled);
	ALBEDO = final_col;
	ALPHA = clamp(mix(base_alpha, 0.94, max(foam * 0.85, fresnel * 0.65)) * shore_soft, 0.0, 0.95);
}
"""

const WATERFALL_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded;

uniform sampler2D cascade_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 water_tint : source_color = vec4(0.16, 0.46, 0.56, 0.86);
uniform vec4 foam_tint : source_color = vec4(0.92, 0.96, 0.99, 0.96);
uniform vec3 sun_dir = vec3(-0.52, 0.58, -0.62);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform float moon_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fog_color : source_color = vec3(0.40, 0.43, 0.46);
uniform float fog_density = 0.0040;
uniform float fall_speed = 1.65;
uniform float layer_mode : hint_range(0.0, 1.0) = 0.0; // 0 = inner dense core, 1 = outer aerated spray curtain

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	float t_fall = UV.y * 12.0 - TIME * (fall_speed * 5.2) + UV.x * 5.5;
	float pulse = (sin(t_fall) * 0.14 + cos(t_fall * 1.9 - UV.x * 9.0) * 0.07) * smoothstep(0.06, 0.35, UV.y);
	VERTEX += NORMAL * (pulse * mix(1.0, 1.45, layer_mode));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Gravity-accelerated downward flow (water visibly stretches & speeds up as it drops!)
	float vy = clamp(UV.y, 0.0, 1.0);
	float accel_v = pow(vy, 1.32) * 2.15;

	// Sample dual anisotropic hydraulic waterfall filaments at complementary speeds
	vec3 c1 = texture(cascade_tex, vec2(UV.x * 2.2, accel_v - TIME * fall_speed * 0.55)).rgb;
	vec3 c2 = texture(cascade_tex, vec2(UV.x * 3.8 + 0.37, accel_v * 1.42 - TIME * fall_speed * 0.88)).rgb;
	float bubbles = texture(foam_tex, vec2(UV.x * 3.2, accel_v * 1.6 - TIME * fall_speed * 0.95)).g;

	float threads = c1.r * 0.54 + c2.r * 0.46;
	float clumps = c1.g * 0.62 + c2.b * 0.38;

	// Natural ragged edges so waterfall breaks into organic plunging ribbons (no hard rectangle!)
	float edge_noise = (clumps - 0.5) * 0.24;
	float side_fade = smoothstep(0.03, 0.24, UV.x + edge_noise) * smoothstep(0.97, 0.76, UV.x - edge_noise);
	float top_fade = smoothstep(0.0, 0.09, vy);
	float crest_boil = smoothstep(0.20, 0.03, vy) * top_fade;
	float plunge_churn = smoothstep(0.72, 1.0, vy);

	// Aeration builds progressively from cliff lip down into the foaming plunge pool
	float streak_foam = smoothstep(0.38 - vy * 0.14, 0.78, threads * 0.72 + bubbles * 0.40);
	float foam = clamp(streak_foam * 0.82 + crest_boil * 0.75 + plunge_churn * 0.95, 0.0, 1.0);

	// Per-pixel lighting & sunlit mist rim scattering
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N = normalize(v_world_nrm + vec3((c2.r - 0.5) * 0.45, (c1.g - 0.5) * 0.25, (c2.b - 0.5) * 0.45));
	float ndotl = clamp(dot(N, normalize(sun_dir)) * 0.5 + 0.5, 0.25, 1.0);
	float fresnel = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 2.4);
	float spec = pow(max(dot(N, normalize(normalize(sun_dir) + V)), 0.0), 64.0) * 0.65 * (1.0 - moon_strength * 0.75);

	float night_dim = mix(1.0, 0.52, moon_strength);
	vec3 deep_chute = water_tint.rgb * (0.48 + 0.52 * ndotl) * night_dim;
	vec3 bright_froth = foam_tint.rgb * (0.76 + 0.26 * ndotl) * night_dim;
	vec3 col = mix(deep_chute, bright_froth, clamp(foam + fresnel * 0.22, 0.0, 1.0)) + sun_color * spec;

	// Distance fog integration
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fog_f = 1.0 - exp(-cam_dist * fog_density);
	col = mix(col, fog_color, clamp(fog_f, 0.0, 0.85));

	float core_alpha = clamp((0.52 + foam * 0.46) * side_fade * top_fade, 0.0, 0.96);
	float veil_alpha = clamp((smoothstep(0.42, 0.84, clumps * 0.65 + bubbles * 0.55) * 0.78 + plunge_churn * 0.35) * side_fade * top_fade, 0.0, 0.84);
	ALBEDO = col;
	ALPHA = mix(core_alpha, veil_alpha, layer_mode);
}
"""

const PLUNGE_BOIL_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never;

uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.99, 0.95);
uniform float moon_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r = length(d);
	float ang = atan(d.y, d.x);

	// Expanding concentric whitewater shockwaves radiating outward from waterfall impact!
	vec2 rad_uv1 = vec2(ang / 6.28318 * 3.0, r * 2.4 - TIME * 1.15);
	vec2 rad_uv2 = vec2(ang / 6.28318 * 5.0 + 0.3, r * 3.8 - TIME * 1.65);
	float f1 = texture(foam_tex, rad_uv1).g;
	float f2 = texture(foam_tex, rad_uv2).g;
	float web = clamp(f1 * 0.6 + f2 * 0.55, 0.0, 1.0);

	// Dense boiling center + rhythmic expanding foam rings fading organically to zero!
	float core = smoothstep(0.52, 0.08, r);
	float rings = (0.5 + 0.5 * sin(r * 22.0 - TIME * 6.5)) * smoothstep(0.96, 0.20, r);
	float radial_mask = smoothstep(1.0, 0.28, r);
	float foam = clamp(core * 0.92 + smoothstep(0.32, 0.78, web + rings * 0.35) * radial_mask * 0.88, 0.0, 1.0);

	float lit = mix(0.96, 0.56, moon_strength);
	ALBEDO = foam_color.rgb * lit;
	ALPHA = clamp(foam * radial_mask * foam_color.a, 0.0, 0.92);
}
"""

static func make_river_material(flow_dir: Vector2 = Vector2(-1.0, 0.0), rapids: float = 0.24, is_circular: bool = false) -> ShaderMaterial:
	var sh: Shader = _cache.get("river_shader_v2", null)
	if sh == null:
		sh = Shader.new()
		sh.code = RIVER_SHADER_CODE
		_cache["river_shader_v2"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("flow_dir", flow_dir)
	mat.set_shader_parameter("rapids_amount", rapids)
	mat.set_shader_parameter("is_circular", 1.0 if is_circular else 0.0)
	var na := _load_tex("res://assets/hollow_pact/textures/water_normal_a.png")
	var nb := _load_tex("res://assets/hollow_pact/textures/water_normal_b.png")
	var fc := _load_tex("res://assets/hollow_pact/textures/water_foam_caustics.png")
	if na != null: mat.set_shader_parameter("normal_tex_a", na)
	if nb != null: mat.set_shader_parameter("normal_tex_b", nb)
	if fc != null: mat.set_shader_parameter("foam_caustic_tex", fc)
	return mat

static func make_waterfall_material(outer_veil: bool = false) -> ShaderMaterial:
	var sh: Shader = _cache.get("waterfall_shader_v2", null)
	if sh == null:
		sh = Shader.new()
		sh.code = WATERFALL_SHADER_CODE
		_cache["waterfall_shader_v2"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("layer_mode", 1.0 if outer_veil else 0.0)
	var ct := _load_tex("res://assets/hollow_pact/textures/waterfall_cascade_tex.png")
	var ft := _load_tex("res://assets/hollow_pact/textures/water_foam_caustics.png")
	if ct != null: mat.set_shader_parameter("cascade_tex", ct)
	if ft != null: mat.set_shader_parameter("foam_tex", ft)
	return mat

static func make_plunge_boil_material() -> ShaderMaterial:
	var sh: Shader = _cache.get("plunge_boil_shader", null)
	if sh == null:
		sh = Shader.new()
		sh.code = PLUNGE_BOIL_SHADER_CODE
		_cache["plunge_boil_shader"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var ft := _load_tex("res://assets/hollow_pact/textures/water_foam_caustics.png")
	if ft != null: mat.set_shader_parameter("foam_tex", ft)
	return mat

const RIPPLE_RING_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.65;
uniform vec3 tint : source_color = vec3(0.86, 0.93, 0.96);

void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r = length(d);
	float ang = atan(d.y, d.x);
	float wobble = sin(ang * 7.0 + progress * 5.0) * 0.03 + cos(ang * 13.0 - progress * 7.0) * 0.015;
	float rr = r + wobble;
	float ring1 = exp(-pow((rr - (0.28 + progress * 0.64)) / 0.055, 2.0));
	float ring2 = exp(-pow((rr - (0.12 + progress * 0.48)) / 0.045, 2.0)) * 0.55;
	float fade = (1.0 - smoothstep(0.15, 1.0, progress)) * smoothstep(1.0, 0.80, r);
	float a = clamp((ring1 + ring2) * fade * intensity, 0.0, 0.72);
	ALBEDO = tint;
	ALPHA = a;
}
"""

static func make_water_ripple_material() -> ShaderMaterial:
	var sh: Shader = _cache.get("water_ripple_ring_shader", null)
	if sh == null:
		sh = Shader.new()
		sh.code = RIPPLE_RING_SHADER
		_cache["water_ripple_ring_shader"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat

const SPANISH_MOSS_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley;

uniform sampler2D strand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 moss_color : source_color = vec4(0.32, 0.36, 0.24, 1.0);

void vertex() {
	float sway = sin(TIME * 1.45 + MODEL_MATRIX[3].x * 0.4 + MODEL_MATRIX[3].z * 0.3) * 0.14;
	VERTEX.x += sway * UV.y;
	VERTEX.z += sway * 0.6 * UV.y;
}

void fragment() {
	float strands = texture(strand_tex, vec2(UV.x * 2.6, UV.y * 1.4)).r;
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float tip = smoothstep(1.0, 0.45, UV.y);
	float mask = smoothstep(0.36, 0.70, strands) * edge * (0.45 + 0.55 * tip);
	ALBEDO = moss_color.rgb * (0.75 + 0.35 * strands);
	ROUGHNESS = 0.94;
	ALPHA = clamp(mask * 0.92, 0.0, 0.92);
}
"""

static func make_spanish_moss_material() -> ShaderMaterial:
	var sh: Shader = _cache.get("spanish_moss_shader", null)
	if sh == null:
		sh = Shader.new()
		sh.code = SPANISH_MOSS_SHADER
		_cache["spanish_moss_shader"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var ct := _load_tex("res://assets/hollow_pact/textures/waterfall_cascade_tex.png")
	if ct != null: mat.set_shader_parameter("strand_tex", ct)
	return mat

# ---------------------------------------------------------------------------
# BotW Feathery 14-Blade Wind-Wave Stylized Grass Clump + Wildflowers!
# ---------------------------------------------------------------------------
const GRASS_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 base_color : source_color = vec4(0.20, 0.34, 0.10, 1.0);
uniform vec4 tip_color : source_color = vec4(0.56, 0.72, 0.18, 1.0);
uniform vec4 gust_highlight : source_color = vec4(0.74, 0.84, 0.28, 1.0);
uniform float wind_strength = 0.20;

varying float v_height;
varying float v_gust;
varying float v_patch;

void vertex() {
	v_height = clamp(VERTEX.y / 0.42, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_patch = sin(wp.x * 0.14 + wp.z * 0.11) * cos(wp.z * 0.17 - wp.x * 0.08) * 0.5 + 0.5;
	// Sweeping BotW meadow wind waves moving diagonally across the valley & hills!
	float wave_phase = TIME * 1.95 - (wp.x * 0.16 + wp.z * 0.13);
	float gust = sin(wave_phase) * 0.62 + sin(wave_phase * 2.1 + wp.z * 0.28) * 0.38;
	v_gust = clamp(gust * 0.5 + 0.5, 0.0, 1.0);
	VERTEX.x += gust * wind_strength * v_height * v_height;
	VERTEX.z += gust * wind_strength * 0.55 * v_height * v_height;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
}

void fragment() {
	// Roots blend seamlessly into the warm olive meadow ground; tips catch golden wind-wave sunlight!
	vec3 tip = mix(tip_color.rgb, gust_highlight.rgb, v_gust * 0.55 + v_patch * 0.35);
	ALBEDO = mix(base_color.rgb, tip, smoothstep(0.08, 0.92, v_height));
	ROUGHNESS = 0.86;
}
"""

static func build_grass_tuft_mesh() -> ArrayMesh:
	if _cache.has("grass_tuft_mesh_v3"):
		return _cache["grass_tuft_mesh_v3"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 779
	# 14 fine arching painterly grass blades spanning a 0.60m lush feathery clump!
	for i in 14:
		var ang := (float(i) / 14.0) * TAU + rng.randf_range(-0.22, 0.22)
		var r_off := rng.randf_range(0.03, 0.30)
		var cx := cos(ang) * r_off
		var cz := sin(ang) * r_off
		var blade_w := rng.randf_range(0.022, 0.038)
		var h := rng.randf_range(0.20, 0.45)
		var lean := rng.randf_range(0.11, 0.24)
		var bx := -sin(ang) * blade_w
		var bz := cos(ang) * blade_w
		var lx := cos(ang) * lean
		var lz := sin(ang) * lean

		var p0 := Vector3(cx - bx, 0.0, cz - bz)
		var p1 := Vector3(cx + bx, 0.0, cz + bz)
		var p2 := Vector3(cx + bx * 0.52 + lx * 0.45, h * 0.56, cz + bz * 0.52 + lz * 0.45)
		var p3 := Vector3(cx - bx * 0.52 + lx * 0.45, h * 0.56, cz - bz * 0.52 + lz * 0.45)
		var tip := Vector3(cx + lx, h, cz + lz)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
		st.add_vertex(p3); st.add_vertex(p2); st.add_vertex(tip)
	var mesh := st.commit()
	_cache["grass_tuft_mesh_v3"] = mesh
	return mesh

static func build_wildflower_mesh() -> ArrayMesh:
	if _cache.has("wildflower_mesh"):
		return _cache["wildflower_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var ang := float(i) * (TAU / 3.0)
		var ox := cos(ang) * 0.14
		var oz := sin(ang) * 0.14
		var h := 0.34 + float(i % 2) * 0.08
		var r := 0.065
		var c := Vector3(ox, h, oz)
		for p in 5:
			var a0 := float(p) * (TAU / 5.0)
			var a1 := float(p + 1) * (TAU / 5.0)
			st.set_normal(Vector3.UP)
			st.add_vertex(c)
			st.add_vertex(c + Vector3(cos(a0) * r, 0.01, sin(a0) * r))
			st.add_vertex(c + Vector3(cos(a1) * r, 0.01, sin(a1) * r))
	var mesh := st.commit()
	_cache["wildflower_mesh"] = mesh
	return mesh

static func create_grass_material() -> ShaderMaterial:
	var sh: Shader = _cache.get("grass_shader", null)
	if sh == null:
		sh = Shader.new()
		sh.code = GRASS_SHADER_CODE
		_cache["grass_shader"] = sh
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat
