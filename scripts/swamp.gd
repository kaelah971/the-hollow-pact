extends Node3D
## The river and its marsh: a slow olive channel with a low sun glittering on it, reeds and cattails that lean
## away as she walks through them, pale sedge heads, lily pads, thin drowned trees hung with moss, warm heavy
## haze.
##
## The look is developed in scenes/marsh_art.tscn, which builds the same shaders over a small standalone patch
## so it can be iterated in seconds. This file is the same art laid out along the world's river spline.
##
## The reeds come in two layers so the marsh can be genuinely thick without costing the web build its frames:
##   - geometry blades (a curved, ridged, tapered ribbon) for the shallows she wades through
##   - crossed alpha cards cut from a four-blade atlas for the bulk of the marsh out to the fog
## Both read her position from one uniform per material, so the grass parts around her in either camera.

var game: Node
var world: Node3D
var player: CharacterBody3D
var survival: Node

const GRID := 1.5                 # water mesh cell
const BLADES := 2400              # geometry clumps (curved blades, close detail)
const CARDS := 17000
const THICKETS := 5200             # reed stands: each scatters reeds around itself, with clearings between               # crossed-card clumps (the bulk of the marsh)
const CATTAILS := 1200
const SEDGES := 420
const LILIES := 220
const DEAD_TREES := 34
const MIST := 16
const ROCKS := 90
const LOGS := 10
const SPLASH_CD := 0.26
const PUSH_RADIUS := 1.6

## Marsh art lives on this layer as well as layer 1, so the reflection camera can draw the reeds and trees
## without drawing the terrain (whose underside would block the whole reflection).
const REFL_LAYER := 1 << 19
## The water sits alone on this layer, so the reflection camera can skip it (a mirror must not mirror itself).
const WATER_LAYER := 1 << 5
## What the mirrored camera draws: the whole valley. The world's trees live on layer 3, and while they were
## left out the water only ever reflected empty sky - which is exactly what made it read as a flat board.
const REFL_MASK := 1 | 2 | 4 | REFL_LAYER

var _mat: ShaderMaterial           # water
var _blade_mats: Array = []        # every grass material (player position is pushed to each)
var _mist: Array = []
var _splash: CPUParticles3D
var _splash_t := 0.0
var _frogs: AudioStreamPlayer3D
var _frog_t := 3.0
var _t := 0.0
var _sun: DirectionalLight3D
var _glow: Sprite3D
var _refl_vp: SubViewport
var _refl_cam: Camera3D
var _refl_tick := 0
var refl_off := false
var _wake: MeshInstance3D
var _vignette: CanvasLayer
var _vignette_mat: ShaderMaterial
var _mats: Array = []              # every material that needs the sun direction
var _fireflies: Array = []

const TEX := preload("res://scripts/marsh_tex.gd")
const SH := preload("res://scripts/marsh_shaders.gd")
const WATER_NOR := preload("res://scripts/water_normals.gd")

## Water: murky olive silt under a mirror. The reflection comes from a small mirrored camera under the
## surface; the ripples are four layers of drifting sine, which give both the fine chop and the glitter.

## Grass: blades that sway, lean away from her, and glow where the low sun is behind them. One shader for the
## geometry blades, the atlas cards, the cattail stalks, the sedge heads and the lily pads.

## The bed and the margins: wet mud under the waterline, leaf litter and roots above it.

func _ready() -> void:
	_sun = game.get_node_or_null("Sun")
	_build_water()
	_build_marsh()
	_build_lilies()
	_build_dead_trees()
	_build_margins()
	_build_mist()
	_build_sun_glow()
	_build_splash()
	_build_vignette()
	_build_reflection()
	_bake_water_normals()
	_frogs = AudioStreamPlayer3D.new()
	_frogs.stream = _croak()
	_frogs.max_distance = 70.0
	_frogs.unit_size = 9.0
	_frogs.position = world.ground_point(world.pond_center()) + Vector3(0, 1.2, 0)
	add_child(_frogs)
	print("[marsh] water y=%.2f, %d blades, %d cards, %d cattails" % [world.water_y, BLADES, CARDS, CATTAILS])

# ---------------------------------------------------------------------------------------------- water
## The water surface follows the ground: quads wherever the ground is under the waterline, so the river and the marsh
## are one mesh and the shoreline is exactly where the bank rises.
func _build_water() -> void:
	var y: float = world.water_y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: PackedVector2Array = world.river_points()
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var fwd: Vector2 = b - a
		if fwd.length() < 0.001: continue
		fwd = fwd.normalized()
		var side := Vector2(-fwd.y, fwd.x)
		var ha: float = world._river_half(a) + 4.0
		var hb: float = world._river_half(b) + 4.0
		var a0 := a - side * ha
		var a1 := a + side * ha
		var b0 := b - side * hb
		var b1 := b + side * hb
		for tri in [[a0, b0, b1], [a0, b1, a1]]:
			for p in tri:
				var q: Vector2 = p
				st.set_normal(Vector3.UP)
				st.set_uv(q * 0.25)
				st.add_vertex(Vector3(q.x, y, q.y))
	# the marsh sheet, a fan around the bowl laid a hair lower so the ribbon wins where they overlap
	var c: Vector2 = world.swamp_center()
	var r: float = world.SWAMP_R + 8.0
	var seg := 56
	for i in seg:
		var t0: float = TAU * i / seg
		var t1: float = TAU * (i + 1) / seg
		var p0: Vector2 = c + Vector2(cos(t0), sin(t0)) * r
		var p1: Vector2 = c + Vector2(cos(t1), sin(t1)) * r
		for p in [c, p0, p1]:
			var q: Vector2 = p
			st.set_normal(Vector3.UP)
			st.set_uv(q * 0.25)
			st.add_vertex(Vector3(q.x, y - 0.004, q.y))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = st.commit()
	_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = SH.WATER
	_mat.shader = sh
	_mat.render_priority = 0
	_mat.set_shader_parameter("water_y", y)
	# a flat normal until the baked one arrives two frames later
	var flat := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.5, 0.5, 1.0, 1.0))
	_mat.set_shader_parameter("water_nor", ImageTexture.create_from_image(flat))
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = WATER_LAYER
	add_child(mi)
	print("[marsh] water: ribbon + marsh sheet at y=%.2f" % y)

# ---------------------------------------------------------------------------------------------- reeds
## One curved, tapered blade as a ribbon of quads, with the centre line raised so it catches a highlight.
## `t` runs 0 at the root to 1 at the tip; UV2.x carries it to the shader.
func _add_blade(st: SurfaceTool, base: Vector3, yaw: float, h: float, w: float, bend: float,
		twist: float, c0: Color, c1: Color, segs := 4) -> void:
	var side := Vector3(cos(yaw + PI * 0.5), 0.0, sin(yaw + PI * 0.5))
	var lean := Vector3(cos(yaw), 0.0, sin(yaw))
	var rows: Array = []
	for i in range(segs + 1):
		var t := float(i) / segs
		var up := base + Vector3.UP * (h * t) + lean * (h * bend * t * t * 0.55)
		var ww := w * (0.30 + 0.85 * sin(clampf(t * 0.92, 0.0, 1.0) * PI * 0.88)) * (1.0 - pow(t, 2.7) * 0.98)
		ww = maxf(ww, 0.0006)
		var ang := twist * t
		var s := (side * cos(ang) + lean * sin(ang)).normalized()
		var tang := (Vector3.UP + lean * (bend * t * 1.1)).normalized()
		var nrm := s.cross(tang).normalized()
		rows.append([up - s * ww, up + nrm * ww * 0.42, up + s * ww, t])
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		var col := c0.lerp(c1, pow(float(b[3]), 0.75))
		var ta: float = a[3]
		var tb: float = b[3]
		for e in [[[a[0], ta], [a[1], ta], [b[1], tb]], [[a[0], ta], [b[1], tb], [b[0], tb]],
				[[a[1], ta], [a[2], ta], [b[2], tb]], [[a[1], ta], [b[2], tb], [b[1], tb]]]:
			for v in e:
				st.set_color(col)
				st.set_uv(Vector2(0.0, v[1]))
				st.set_uv2(Vector2(v[1], 0.0))
				st.add_vertex(v[0])

## A tapered tube between two points - stalks, heads, branches, logs, roots.
func _pole(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, sides: int, c0: Color, c1: Color, round_ends := false) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var rings: Array = []
	if round_ends:
		rings = [[a, 0.15], [a.lerp(b, 0.06), 1.0], [a.lerp(b, 0.5), 1.05], [a.lerp(b, 0.94), 0.85], [b, 0.25]]
	else:
		rings = [[a, 1.0], [b, 0.72]]
	var prev: Array = []
	for ri in rings.size():
		var ring: Array = rings[ri]
		var c: Vector3 = ring[0]
		var rr: float = r0 * float(ring[1])
		var pts: Array = []
		for s in sides:
			var ang := TAU * s / sides
			pts.append(c + (u * cos(ang) + v * sin(ang)) * rr)
		if ri > 0:
			for s in sides:
				var s2 := (s + 1) % sides
				var col := c0.lerp(c1, float(ri) / rings.size())
				for tri in [[prev[s], prev[s2], pts[s2]], [prev[s], pts[s2], pts[s]]]:
					for p in tri:
						st.set_color(col)
						st.set_uv(Vector2(0, 0))
						st.set_uv2(Vector2(minf(float(ri) / rings.size(), 0.35), 0.0))
						st.add_vertex(p)
		prev = pts

## A clump of reeds as one mesh: crossed around a point, sized so a MultiMesh instance is a stand of them.
func _blade_clump(seed_v: int, blades: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a) * rng.randf_range(0.0, 0.30), 0, sin(a) * rng.randf_range(0.0, 0.30))
		var h := rng.randf_range(0.85, 1.95)
		var pal := rng.randf()
		var c0 := Color(0.022, 0.030, 0.013).lerp(Color(0.048, 0.052, 0.022), pal)
		var c1 := Color(0.095, 0.125, 0.048).lerp(Color(0.225, 0.200, 0.082), rng.randf())
		_add_blade(st, off, a, h, rng.randf_range(0.005, 0.013), rng.randf_range(0.08, 0.55),
				rng.randf_range(-1.3, 1.3), c0, c1, 3)
	st.generate_normals()
	return st.commit()

## Two crossed quads per blade, each cut from one quadrant of the four-blade atlas. `seed_v` jitters the
## width, height and which blades a card carries, so the marsh is not one shape repeated.
func _card_mesh(seed_v := 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var qs := [0, 1, 3, 2]
	if seed_v != 0:
		qs.shuffle()
	for k in 4:
		var q: int = qs[k]
		var ang := float(k) * PI * 0.25
		var side := Vector3(cos(ang), 0, sin(ang)) * (0.105 if seed_v == 0 else rng.randf_range(0.085, 0.135))
		var u0 := (q % 2) * 0.5 + 0.012
		var u1 := (q % 2) * 0.5 + 0.488
		var v0 := (q / 2) * 0.5 + 0.006      # the tip, at the top of the quadrant
		var v1 := (q / 2) * 0.5 + 0.494      # the root
		for e in [[[-side, 0.0, u0, v1], [side, 0.0, u1, v1], [side, 1.0, u1, v0]],
				[[-side, 0.0, u0, v1], [side, 1.0, u1, v0], [-side, 1.0, u0, v0]]]:
			for v in e:
				st.set_normal(Vector3(-sin(ang), 0.0, cos(ang)))
				st.set_uv(Vector2(float(v[2]), float(v[3])))
				st.set_uv2(Vector2(float(v[1]), 0.0))
				# root to tip, so a card is a dark reed with a pale tip rather than a white flag
				st.set_color(Color(0.030, 0.036, 0.016).lerp(Color(0.105, 0.100, 0.045), pow(float(v[1]), 0.8)))
				st.add_vertex((v[0] as Vector3) + Vector3(0, float(v[1]), 0))
	st.generate_normals()
	return st.commit()

func _grass_material(base: Color, tip: Color, textured: bool, tex: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = SH.BLADE
	m.shader = sh
	m.set_shader_parameter("push_radius", PUSH_RADIUS)
	m.set_shader_parameter("textured", textured)
	m.set_shader_parameter("tip_glow", Color(1.0, 0.80, 0.44))
	if tex: m.set_shader_parameter("blade_tex", tex)
	_blade_mats.append(m)
	return m

## A random point in the marsh: the bowl, or the river running through it.
func _marsh_point(rng: RandomNumberGenerator, pts: PackedVector2Array) -> Vector2:
	if rng.randf() < 0.62:
		var a2 := rng.randf() * TAU
		var r2 := 10.0 + sqrt(rng.randf()) * 26.0
		return world.swamp_center() + Vector2(cos(a2), sin(a2)) * r2
	var i := rng.randi_range(1, pts.size() - 2)
	var a: Vector2 = pts[i]
	var fwd := (pts[i + 1] - pts[i - 1]).normalized()
	var side := Vector2(-fwd.y, fwd.x)
	var hw: float = world._river_half(a)
	return a + side * rng.randf_range(-hw - 3.0, hw + 3.0)

## Is this a spot reeds will stand in? The open channel stays clear.
func _reed_ground(p: Vector2) -> bool:
	var depth: float = world.water_depth(Vector3(p.x, 0, p.y))
	var lim := 0.30 + (sin(p.x * 0.7) + sin(p.y * 1.3)) * 0.09
	return depth > -0.15 and depth < lim

## Geometry blades through the walkable flats, crossed cards for the rest of the marsh out to the fog.
##
## Reed beds are not an even lawn: they come in stands. So the marsh is laid out as thickets - centres
## kept apart, each with its own height, colour and prevailing lean - and each thicket scatters a handful
## of reeds around itself. A slow noise mask opens clearings between them. Without that, the reeds read as
## a comb of identical spikes, which is what a marsh stops looking like a marsh.
func _build_marsh() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 9911
	var pts: PackedVector2Array = world.river_points()
	var atlas := TEX.blade_atlas()
	var blade_mat := _grass_material(Color(0.13, 0.15, 0.06), Color(0.58, 0.5, 0.19), false)
	var card_mat := _grass_material(Color(0.14, 0.16, 0.07), Color(0.68, 0.58, 0.25), true, atlas)
	var VARIANTS := 3
	var blade_xf: Array = [[], [], []]
	var card_xf: Array = [[], [], []]
	var cat_xf: Array = []
	var sed_xf: Array = []

	# 1. thicket centres, kept apart by a grid so the test stays cheap
	var centres: Array = []
	var grid := {}
	var tries := 0
	while centres.size() < THICKETS and tries < 120000:
		tries += 1
		var p := _marsh_point(rng, pts)
		if not _reed_ground(p): continue
		# a slow mask: dense stands, and clearings of open water between them
		var patch := 0.62 + 0.38 * sin(p.x * 0.17 + 1.7) * cos(p.y * 0.15 - 0.6)
		if rng.randf() > patch: continue
		var key := Vector2i(int(p.x / 3.0), int(p.y / 3.0))
		var clash := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k2 := Vector2i(key.x + dx, key.y + dz)
				if not grid.has(k2): continue
				for q in grid[k2]:
					if (q as Vector2).distance_to(p) < 1.15: clash = true; break
				if clash: break
			if clash: break
		if clash: continue
		if not grid.has(key): grid[key] = []
		grid[key].append(p)
		centres.append({
			"p": p,
			"h": rng.randf_range(0.55, 1.60),
			"wind": rng.randf_range(0.0, TAU),
			"lean": rng.randf_range(0.03, 0.22),
			"r": rng.randf_range(0.9, 2.6),
			"n": rng.randi_range(6, 18),
			"pal": rng.randf(),
		})

	# 2. scatter each stand around its centre
	for cc in centres:
		var centre: Vector2 = cc["p"]
		var hf: float = cc["h"]
		var wdir: float = cc["wind"]
		var lean: float = cc["lean"]
		var radius: float = cc["r"]
		var lean_axis := Vector3(cos(wdir + PI * 0.5), 0.0, sin(wdir + PI * 0.5))
		for i in int(cc["n"]):
			var a2 := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * radius
			var p := centre + Vector2(cos(a2), sin(a2)) * rr
			if not _reed_ground(p): continue
			var depth: float = world.water_depth(Vector3(p.x, 0, p.y))
			var gp: Vector3 = world.ground_point(p)
			var yaw := rng.randf() * TAU
			var yscale := hf * rng.randf_range(0.82, 1.24)
			var xscale := rng.randf_range(0.85, 1.30)
			var bas := Basis(lean_axis, lean * rng.randf_range(0.6, 1.4)) * Basis(Vector3.UP, yaw)
			# standing reeds, in the water she can wade
			if blade_xf[0].size() + blade_xf[1].size() + blade_xf[2].size() < BLADES \
					and depth > -0.1 and depth < 0.22 and rng.randf() < 0.55:
				var vi := rng.randi_range(0, VARIANTS - 1)
				blade_xf[vi].append(Transform3D(bas.scaled(Vector3(xscale, yscale, xscale)), gp + Vector3(0, -0.06, 0)))
				continue
			if card_xf[0].size() + card_xf[1].size() + card_xf[2].size() < CARDS:
				var vi2 := rng.randi_range(0, VARIANTS - 1)
				card_xf[vi2].append(Transform3D(bas.scaled(Vector3(xscale, yscale * 1.35, xscale)), gp + Vector3(0, -0.04, 0)))
			var r2b := rng.randf()
			if r2b < 0.20 and cat_xf.size() < CATTAILS:
				cat_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * hf * rng.randf_range(1.0, 1.3)), gp))
			elif r2b < 0.30 and sed_xf.size() < SEDGES:
				sed_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * hf * rng.randf_range(0.85, 1.2)), gp))

	for vi in VARIANTS:
		_add_multimesh("Reeds%d" % vi, _blade_clump(11 + vi * 37, 10), blade_xf[vi], blade_mat, 55.0)
		_add_multimesh("ReedCards%d" % vi, _card_mesh(vi * 13), card_xf[vi], card_mat, 120.0)
	var cat_mat := _grass_material(Color(0.16, 0.17, 0.08), Color(0.42, 0.34, 0.15), false)
	_add_multimesh("Cattails", _cattail(12), cat_xf, cat_mat, 120.0)
	var sed_mat := _grass_material(Color(0.26, 0.24, 0.14), Color(0.78, 0.68, 0.44), false)
	_add_multimesh("Sedges", _sedge(13), sed_xf, sed_mat, 100.0)
	print("[marsh] stands %d, blades %d, cards %d, cattails %d, sedges %d" % [centres.size(),
		blade_xf[0].size() + blade_xf[1].size() + blade_xf[2].size(),
		card_xf[0].size() + card_xf[1].size() + card_xf[2].size(), cat_xf.size(), sed_xf.size()])

## The cattail: a thin stem with the fat brown seed head near the top.
func _cattail(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.60
	_pole(st, Vector3.ZERO, Vector3(0, h, 0), 0.011, 4, Color(0.16, 0.17, 0.08), Color(0.30, 0.30, 0.14))
	var hn := rng.randf_range(0.16, 0.23)
	var hb := Vector3(0, h * rng.randf_range(0.72, 0.82), 0)
	_pole(st, hb, hb + Vector3(0, hn, 0), rng.randf_range(0.024, 0.033), 6,
			Color(0.070, 0.044, 0.026), Color(0.110, 0.072, 0.040), true)
	st.generate_normals()
	return st.commit()

## A sedge head: a pale feathery spray on a thin stem.
func _sedge(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 1.4
	_pole(st, Vector3.ZERO, Vector3(0, h, 0), 0.008, 3, Color(0.20, 0.19, 0.10), Color(0.36, 0.32, 0.16))
	var top := Vector3(0, h * 0.92, 0)
	for i in 12:
		var a := TAU * i / 12.0 + rng.randf_range(-0.2, 0.2)
		_add_blade(st, top, a, rng.randf_range(0.18, 0.32), 0.004, rng.randf_range(1.0, 1.7),
				rng.randf_range(-0.4, 0.4), Color(0.62, 0.52, 0.28), Color(0.86, 0.74, 0.44), 2)
	st.generate_normals()
	return st.commit()

func _add_multimesh(n: String, mesh: Mesh, xf: Array, mat: Material, far: float) -> void:
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = far
	mmi.visibility_range_end_margin = 12.0
	mmi.layers = 1 | REFL_LAYER
	add_child(mmi)

## Lily pads drifting in the still water.
func _build_lilies() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7712
	var c: Vector2 = world.swamp_center()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	var tries := 0
	while made < LILIES and tries < 9000:
		tries += 1
		var p := c + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
		if world.water_depth(Vector3(p.x, 0, p.y)) < 0.12: continue
		made += 1
		var centre := Vector3(p.x, world.water_y + 0.012, p.y)
		var r := rng.randf_range(0.11, 0.27)
		var rot := rng.randf() * TAU
		var col := Color(0.36, 0.36, 0.20).lerp(Color(0.52, 0.50, 0.28), rng.randf())
		var seg := 9
		for s in seg:
			var a0 := TAU * s / seg + rot
			var a1 := TAU * (s + 1) / seg + rot
			for v in [[centre, Vector2(0.5, 0.5)],
					[centre + Vector3(cos(a0), 0, sin(a0)) * r, Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)],
					[centre + Vector3(cos(a1), 0, sin(a1)) * r, Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)]]:
				st.set_normal(Vector3.UP)
				st.set_color(col)
				st.set_uv(v[1])
				st.set_uv2(Vector2(0.0, 0.0))
				st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Lilies"
	mi.mesh = st.commit()
	var m := _grass_material(Color(1, 1, 1), Color(1, 1, 1), false)
	m.set_shader_parameter("lit", 1.15)
	m.set_shader_parameter("wind_strength", 0.012)
	m.set_shader_parameter("push_strength", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	add_child(mi)

## Thin drowned trees, moss hanging off them.
func _build_dead_trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7713
	var c: Vector2 = world.swamp_center()
	var scene: PackedScene = load("res://scenes/props/tree_dead.tscn")
	var moss_mat := ShaderMaterial.new()
	var msh := Shader.new(); msh.code = SH.BLADE
	moss_mat.shader = msh
	moss_mat.set_shader_parameter("textured", true)
	moss_mat.set_shader_parameter("blade_tex", TEX.moss())
	moss_mat.set_shader_parameter("wind_strength", 0.02)
	moss_mat.set_shader_parameter("push_radius", 0.4)
	moss_mat.set_shader_parameter("alpha_cut", 0.28)
	moss_mat.set_shader_parameter("tint", Color(0.30, 0.32, 0.23))
	_blade_mats.append(moss_mat)
	var made := 0
	var tries := 0
	while made < DEAD_TREES and tries < 500:
		tries += 1
		var p := c + Vector2(rng.randf_range(-36, 36), rng.randf_range(-36, 36))
		var gp: Vector3 = world.ground_point(p)
		var dep: float = world.water_depth(Vector3(p.x, 0, p.y))
		if world.water_y - gp.y > 0.45: continue
		if dep > 0.45: continue
		var n: Node3D = scene.instantiate()
		var mi: MeshInstance3D = n.get_node("model/Mesh_0")
		var bark: StandardMaterial3D = (load("res://materials/deadwood.tres") as StandardMaterial3D).duplicate()
		bark.albedo_color = bark.albedo_color * Color(0.30, 0.28, 0.25)
		mi.material_override = bark
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 | REFL_LAYER
		add_child(n)
		var sc := rng.randf_range(0.40, 0.62)
		n.global_position = gp - Vector3(0, 0.3, 0)
		n.rotation.y = rng.randf() * TAU
		n.rotation.z = rng.randf_range(-0.16, 0.16)
		n.scale = Vector3(sc, sc * 1.7, sc)
		# moss: soft curtains hanging off the limbs, not flat strips
		for i in 9:
			var a := rng.randf() * TAU
			var strip := MeshInstance3D.new()
			var qm := QuadMesh.new()
			var ml := rng.randf_range(0.9, 2.6)
			qm.size = Vector2(rng.randf_range(0.30, 0.85), ml)
			strip.mesh = qm
			strip.material_override = moss_mat
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strip.layers = 1 | REFL_LAYER
			strip.position = Vector3(cos(a) * rng.randf_range(0.0, 0.35), rng.randf_range(3.0, 6.0) - ml * 0.5, sin(a) * rng.randf_range(0.0, 0.35))
			strip.rotation.y = a
			strip.rotation.x = rng.randf_range(-0.12, 0.12)
			n.add_child(strip)
		made += 1

## Rocks half in the water, sunken logs and the roots of the drowned trees: what makes a shore a shore.
func _build_margins() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 67
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector2 = world.swamp_center()
	var pts: PackedVector2Array = world.river_points()
	var placed := 0
	var tries := 0
	while placed < ROCKS and tries < 4000:
		tries += 1
		var p: Vector2
		if rng.randf() < 0.5:
			var a2 := rng.randf() * TAU
			p = c + Vector2(cos(a2), sin(a2)) * rng.randf_range(9.0, 34.0)
		else:
			var i := rng.randi_range(1, pts.size() - 2)
			if pts[i].distance_to(c) > 70.0: continue
			var a: Vector2 = pts[i]
			var fwd := (pts[i + 1] - pts[i - 1]).normalized()
			var side := Vector2(-fwd.y, fwd.x)
			var hw: float = world._river_half(a)
			p = a + side * rng.randf_range(-hw - 1.5, hw + 1.5)
		var d: float = world.water_depth(Vector3(p.x, 0, p.y))
		if d < 0.0 or d > 0.45: continue
		placed += 1
		var r := rng.randf_range(0.16, 0.62)
		var y: float = world.ground_point(p).y - r * 0.35
		var col := Color(0.085, 0.080, 0.070).lerp(Color(0.16, 0.145, 0.125), rng.randf())
		_rock(st, Vector3(p.x, y, p.y), Vector3(r, r * rng.randf_range(0.45, 0.8), r * rng.randf_range(0.7, 1.2)), col, rng)
	for i in LOGS:
		var a2 := rng.randf() * TAU
		var p := c + Vector2(cos(a2), sin(a2)) * rng.randf_range(12.0, 30.0)
		var d: float = world.water_depth(Vector3(p.x, 0, p.y))
		if d < 0.15: continue
		var y: float = world.water_y - 0.12
		var dir := Vector3(cos(a2 * 1.7), rng.randf_range(-0.03, 0.05), sin(a2 * 1.7)).normalized()
		var p0 := Vector3(p.x, y, p.y)
		_pole(st, p0, p0 + dir * rng.randf_range(3.0, 8.0), rng.randf_range(0.12, 0.25), 7,
				Color(0.055, 0.042, 0.030), Color(0.11, 0.085, 0.062))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Margins"
	mi.mesh = st.commit()
	var m := _grass_material(Color(1, 1, 1), Color(1, 1, 1), false)
	m.set_shader_parameter("wind_strength", 0.0)
	m.set_shader_parameter("push_strength", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | REFL_LAYER
	add_child(mi)

static func _rock(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var seg := 7
	var rings := [[-0.5, 0.35], [-0.15, 0.92], [0.25, 1.0], [0.5, 0.55]]
	var prev: Array = []
	for ri in rings.size():
		var r: float = rings[ri][0]
		var w: float = rings[ri][1]
		var pts: Array = []
		for s in seg:
			var ang := TAU * s / seg
			var j := 0.82 + rng.randf() * 0.36
			pts.append(at + Vector3(cos(ang) * size.x * w * j, r * size.y, sin(ang) * size.z * w * j))
		if ri > 0:
			for s in seg:
				var s2 := (s + 1) % seg
				for tri in [[prev[s], prev[s2], pts[s2]], [prev[s], pts[s2], pts[s]]]:
					for p in tri:
						st.set_color(col * (0.85 + rng.randf() * 0.3))
						st.set_uv(Vector2(0, 0))
						st.set_uv2(Vector2(0.0, 0.0))
						st.add_vertex(p)
		prev = pts

## Sheets of warm mist lying on the water.
func _build_mist() -> void:
	var tex := TEX.mist()
	var c: Vector2 = world.swamp_center()
	var rng := RandomNumberGenerator.new(); rng.seed = 7714
	for i in MIST:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = 0.001
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.layers = 1 | REFL_LAYER
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = "shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.90, 0.74, 1.0);
uniform float strength = 0.10;
uniform sampler2D card : filter_linear, repeat_disable;
void fragment() {
	vec4 t = texture(card, UV);
	ALBEDO = tint.rgb;
	ALPHA = t.a * strength;
}"
		m.shader = sh
		m.set_shader_parameter("tint", Color(1.0, 0.90, 0.74))
		m.set_shader_parameter("strength", rng.randf_range(0.05, 0.09))
		m.set_shader_parameter("card", tex)
		sp.material_override = m
		add_child(sp)
		var w := rng.randf_range(22.0, 48.0)
		sp.scale = Vector3(w, w * 0.10, 1.0)
		sp.global_position = Vector3(c.x + rng.randf_range(-32, 32), world.water_y + rng.randf_range(0.22, 0.65),
			c.y + rng.randf_range(-32, 32))
		_mist.append({"node": sp, "base": sp.global_position, "phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.05, 0.14), "amp": rng.randf_range(1.5, 3.6)})

## The low sun itself: a burning core inside a broad bloom, exempt from fog so it still reads at 260 m.
func _build_sun_glow() -> void:
	_glow = Sprite3D.new()
	_glow.texture = TEX.sun()
	_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.shaded = false
	_glow.transparent = true
	_glow.pixel_size = 0.001
	_glow.layers = 1 << 2
	_glow.no_depth_test = true
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.55;
uniform float gain = 1.0;
uniform sampler2D card : filter_linear, repeat_disable;
void fragment() {
	vec4 t = texture(card, UV);
	ALBEDO = tint.rgb * gain;
	ALPHA = t.a * strength;
}"
	m.shader = sh
	m.set_shader_parameter("tint", Color(1.0, 0.86, 0.62))
	m.set_shader_parameter("card", TEX.sun())
	_glow.material_override = m
	add_child(_glow)
	_glow.visible = false
	# a second, far softer sprite for the wash of light around it
	var bloom := Sprite3D.new()
	bloom.texture = TEX.glow_soft()
	bloom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bloom.shaded = false
	bloom.transparent = true
	bloom.pixel_size = 0.001
	bloom.layers = 1 << 2
	bloom.no_depth_test = true
	bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := ShaderMaterial.new()
	bm.shader = sh
	bm.set_shader_parameter("tint", Color(1.0, 0.84, 0.58))
	bm.set_shader_parameter("gain", 1.5)
	bm.set_shader_parameter("strength", 0.17)
	bm.set_shader_parameter("card", TEX.glow_soft())
	bloom.material_override = bm
	add_child(bloom)
	_glow.set_meta("bloom", bloom)

## A vignette that fades in as she comes down to the water: the marsh is shot through a lens, the rest of the
## valley is not, and the corner fall-off is what pushes the eye onto the pale water.
func _build_vignette() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 2
	cl.visible = false
	add_child(cl)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.0;
uniform float inner = 0.42;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 p = SCREEN_UV - vec2(0.5);
	float d = length(vec2(p.x * 1.10, p.y * 1.18));
	float v = smoothstep(inner, 1.02, d);
	c *= 1.0 - v * strength;
	c *= mix(vec3(1.0), vec3(1.03, 0.99, 0.94), v * 0.8);
	COLOR = vec4(c, 1.0);
}"
	m.shader = sh
	r.material = m
	cl.add_child(r)
	_vignette = cl
	_vignette_mat = m

## A wake around her feet: rings spreading out from where she breaks the surface, so she is visibly *in* the
## river rather than sliding over it. One quad, one draw call, drawn on the water plane.
const WAKE_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform float strength = 0.0;
uniform float rush = 0.0;
varying vec2 quad_uv;
void vertex() { quad_uv = UV; }
void fragment() {
	vec2 p = quad_uv * 2.0 - 1.0;
	float r = length(p);
	float ring = 0.0;
	// two rings, half a cycle apart, wrapping outward and fading as they go
	for (int i = 0; i < 2; i++) {
		float ph = fract(TIME * (0.55 + rush) + float(i) * 0.5);
		ring += smoothstep(0.055, 0.0, abs(r - ph)) * (1.0 - ph);
	}
	// a soft plinth of disturbed water right against her legs
	ring += (1.0 - smoothstep(0.0, 0.30, r)) * 0.55;
	ring *= 1.0 - smoothstep(0.72, 1.0, r);
	ALBEDO = tint.rgb;
	ALPHA = clamp(ring * strength, 0.0, 1.0);
}"

func _build_wake() -> void:
	_wake = MeshInstance3D.new()
	_wake.name = "Wake"
	var qm := PlaneMesh.new()
	qm.size = Vector2(2.6, 2.6)
	qm.orientation = PlaneMesh.FACE_Y
	_wake.mesh = qm
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = WAKE_SHADER
	m.shader = sh
	m.render_priority = 2
	_wake.material_override = m
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.layers = WATER_LAYER
	add_child(_wake)
	_wake.visible = false

## Spray at her feet while she wades.
func _build_splash() -> void:
	var p := CPUParticles3D.new()
	p.amount = 16; p.lifetime = 0.55; p.one_shot = true; p.emitting = false
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://scripts/lantern.gd")._get_glow_tex()
	m.albedo_color = Color(0.72, 0.78, 0.7, 0.45)
	qm.material = m
	p.mesh = qm
	p.direction = Vector3.UP; p.spread = 50.0
	p.initial_velocity_min = 0.5; p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.1
	add_child(p)
	_splash = p

# ---------------------------------------------------------------------------------------------- reflection
## A small mirrored camera under the waterline. The marsh is only half a metre deep, so the reflection of a
## two-metre reed cannot be real geometry: this renders the world from just under the surface into a 320 px
## target and the water shader samples it. Cheap, and the low resolution blurs the thin trunks into the
## vertical streaks the reference has. It only draws the marsh layer, and only every second frame.
func _build_reflection() -> void:
	_refl_vp = SubViewport.new()
	_refl_vp.name = "Reflection"
	_refl_vp.size = Vector2i(640, 360)
	_refl_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_refl_vp.transparent_bg = false
	_refl_vp.msaa_3d = Viewport.MSAA_DISABLED
	_refl_vp.own_world_3d = false
	_refl_vp.handle_input_locally = false
	add_child(_refl_vp)
	_refl_cam = Camera3D.new()
	_refl_cam.fov = 70.0
	_refl_cam.near = 0.08
	_refl_cam.far = 260.0
	_refl_cam.cull_mask = REFL_MASK
	_refl_vp.add_child(_refl_cam)
	_refl_cam.current = true
	_mat.set_shader_parameter("refl_tex", _refl_vp.get_texture())
	if String(game.get_meta("refl", "1")) == "0":
		_refl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		refl_off = true

## The surface detail is baked once, on the GPU, two frames after load: a wave spectrum rather than a
## handful of sines. Until it lands the water falls back to a flat normal, which is invisible for those
## two frames.
func _bake_water_normals() -> void:
	var tex: Texture2D = await WATER_NOR.bake(self, 1.0)
	if tex and _mat:
		_mat.set_shader_parameter("water_nor", tex)
		print("[marsh] water normals baked")

func _mirror_camera(cam: Camera3D) -> void:
	var t := cam.global_transform
	var b := t.basis
	# reflect through the water plane, then negate the right axis to keep the winding front-facing
	var right := Vector3(-b.x.x, b.x.y, -b.x.z)
	var up := Vector3(b.y.x, -b.y.y, b.y.z)
	var back := Vector3(b.z.x, -b.z.y, b.z.z)
	var o := t.origin
	o.y = 2.0 * world.water_y - o.y
	_refl_cam.global_transform = Transform3D(Basis(right, up, back), o)
	_refl_cam.fov = cam.fov
	var vs := get_viewport().get_visible_rect().size
	if vs.y > 0.0:
		var h := int(round(320.0 * vs.y / vs.x))
		if _refl_vp.size != Vector2i(320, h):
			_refl_vp.size = Vector2i(320, maxi(h, 60))

func _process(delta: float) -> void:
	_t += delta
	var dark: bool = game.day_night.is_dark()
	_mat.set_shader_parameter("dim", 0.42 if dark else 1.0)
	var head: Vector3 = player.global_position
	for m in _blade_mats: (m as ShaderMaterial).set_shader_parameter("player_pos", head)
	if _sun:
		var to_sun: Vector3 = _sun.global_transform.basis.z.normalized()
		var col: Color = _sun.light_color
		var e: float = clampf(_sun.light_energy, 0.0, 2.0)
		_mat.set_shader_parameter("to_sun", to_sun)
		_mat.set_shader_parameter("sun_col", Color(col.r * e, col.g * e * 0.9, col.b * e * 0.7))
		# the sun's disc and bloom hang in its real direction, so they line up with the water's glitter path
		var cam := get_viewport().get_camera_3d()
		if cam:
			var low: float = clampf(1.0 - to_sun.y * 3.2, 0.0, 1.0)
			var at: Vector3 = cam.global_position + to_sun * 260.0
			_glow.global_position = at
			var bloom: Sprite3D = _glow.get_meta("bloom")
			bloom.global_position = at
			var near: bool = player.global_position.distance_to(world.ground_point(world.swamp_center())) < 120.0
			_glow.visible = low > 0.05 and near and e > 0.2
			bloom.visible = _glow.visible
			_glow.scale = Vector3.ONE * 112.0
			bloom.scale = Vector3.ONE * 460.0
			(_glow.material_override as ShaderMaterial).set_shader_parameter("strength", 1.0)
			(_glow.material_override as ShaderMaterial).set_shader_parameter("gain", 3.0)
			(bloom.material_override as ShaderMaterial).set_shader_parameter("strength", 0.13 * low)
		var c: Vector2 = world.swamp_center()
	# a warm haze settles over the marsh while she is in it
	var inside: float = clampf(1.0 - (player.global_position.distance_to(world.ground_point(world.swamp_center())) - 26.0) / 40.0, 0.0, 1.0)
	game.day_night.mood_warm = inside
	if _vignette:
		_vignette.visible = inside > 0.02
		if inside > 0.02: _vignette_mat.set_shader_parameter("strength", 0.46 * inside)
	for m in _mist:
		var n: Node3D = m["node"]
		var b: Vector3 = m["base"]
		n.global_position = b + Vector3(sin(_t * m["speed"] + m["phase"]) * m["amp"], sin(_t * m["speed"] * 0.7 + m["phase"]) * 0.2,
			cos(_t * m["speed"] * 0.8 + m["phase"]) * m["amp"])
	# the reflection is a full extra pass: half rate is invisible in water and saves the web build its frames
	_refl_tick += 1
	var cam2 := get_viewport().get_camera_3d()
	if cam2:
		_mirror_camera(cam2)
		var stride := 2 if Engine.get_frames_per_second() > 12.0 else 3
		if not refl_off and _refl_tick % stride == 0:
			_refl_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var depth: float = world.water_depth(player.global_position)
	# she fights the water: the deeper it gets the harder she goes, down to a slow wade in the channel
	var wade := clampf(1.0 - depth * 0.85, 0.34, 1.0)
	player.wade_mult = wade
	player.wade_dip = clampf(depth * 0.32, 0.0, 0.30)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if _wake:
		_wake.visible = depth > 0.05
		if _wake.visible:
			_wake.global_position = Vector3(player.global_position.x, world.water_y + 0.012, player.global_position.z)
			var rush := clampf(speed / 3.0, 0.0, 1.0)
			var mat := _wake.material_override as ShaderMaterial
			mat.set_shader_parameter("strength", clampf(0.16 + depth * 0.26 + rush * 0.22, 0.0, 0.62))
			mat.set_shader_parameter("rush", rush * 0.9)
			_wake.scale = Vector3.ONE * lerpf(0.75, 1.15, rush)
	_splash_t -= delta
	if depth > 0.10 and speed > 0.6 and _splash_t <= 0.0 and player.is_on_floor():
		_splash_t = SPLASH_CD * (1.25 - clampf(depth, 0.0, 0.8) * 0.6)
		_splash.global_position = Vector3(player.global_position.x, world.water_y + 0.03, player.global_position.z)
		_splash.amount = int(lerpf(14.0, 30.0, clampf(depth * 1.6, 0.0, 1.0)))
		_splash.initial_velocity_max = lerpf(1.4, 2.6, clampf(depth * 1.6, 0.0, 1.0))
		_splash.restart()
		_splash.emitting = true
	_frog_t -= delta
	if _frog_t <= 0.0:
		_frog_t = randf_range(3.0, 9.0)
		if player.global_position.distance_to(world.ground_point(world.pond_center())) < 70.0:
			_frogs.pitch_scale = randf_range(0.85, 1.25)
			_frogs.volume_db = -6.0 - randf() * 6.0
			_frogs.play()

## Two wet chirps: a croak (no audio files).
static func _croak() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.42)
	var data := PackedByteArray(); data.resize(n * 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var env := 0.0
		for c in [[0.0, 0.055], [0.13, 0.05], [0.26, 0.06]]:
			var dt: float = t - c[0]
			if dt >= 0.0 and dt < c[1]: env = maxf(env, sin(PI * dt / c[1]))
		var f := 620.0 + 240.0 * sin(t * 60.0)
		ph += f / rate
		var s := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.6 + rng.randf_range(-0.2, 0.2)
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w
