extends RefCounted
## Procedural textures for the marsh: the blade atlas, foliage blobs, hanging moss, the mist sheet and the
## soff round glow. Drawn once at load into ImageTextures and cached, so the marsh can have real, soft,
## translucent art without shipping PNGs or using Meshy credits.
##
## Conventions the shaders rely on:
##   blade atlas  - R = brightness variation (0.75..1.15), A = coverage. Four blades, one per quadrant.
##   everything else is plain RGBA, white where it should colour from the material.

static var _cache := {}

const ATLAS := 512          # blade atlas is ATLAS x ATLAS, 2x2 quadrants

# --------------------------------------------------------------------------------------------- helpers
static func _noise(x: float, y: float, seed_v: int) -> float:
	var n := sin(x * 12.9898 + y * 78.233 + float(seed_v) * 3.71) * 43758.5453
	return n - floorf(n)


## Value noise with smooth interpolation - the soft blotches in the foliage and the mist.
static func _vnoise(x: float, y: float, seed_v: int) -> float:
	var xi := floorf(x)
	var yi := floorf(y)
	var xf := x - xi
	var yf := y - yi
	xf = xf * xf * (3.0 - 2.0 * xf)
	yf = yf * yf * (3.0 - 2.0 * yf)
	var a := _noise(xi, yi, seed_v)
	var b := _noise(xi + 1.0, yi, seed_v)
	var c := _noise(xi, yi + 1.0, seed_v)
	var d := _noise(xi + 1.0, yi + 1.0, seed_v)
	return lerpf(lerpf(a, b, xf), lerpf(c, d, xf), yf)


static func _fbm(x: float, y: float, oct: int, seed_v: int) -> float:
	var v := 0.0
	var amp := 0.5
	var f := 1.0
	for i in oct:
		v += _vnoise(x * f, y * f, seed_v + i * 17) * amp
		f *= 2.03
		amp *= 0.5
	return v


# --------------------------------------------------------------------------------------------- blade atlas
## Four curved, tapered blades. Each quadrant is one blade seen face on: narrow at the base, widening
## a little, then drawn to a translucent point that curls to one side. The alpha is soft at the edges so
## the cards read as leaves rather than as cut paper, and the tip fades so the low sun shines through it.
static func blade_atlas() -> ImageTexture:
	if _cache.has("blades"): return _cache["blades"]
	var img := Image.create(ATLAS, ATLAS, false, Image.FORMAT_RGBA8)
	var half := ATLAS / 2
	for q in 4:
		var qx := (q % 2) * half
		var qy := (q / 2) * half
		# per-blade variation: how far it curls, how wide it is, how much the tip droops
		var curl := [0.30, -0.34, 0.22, -0.26][q] as float
		var wide := [0.085, 0.072, 0.098, 0.062][q] as float
		var droop := [1.0, 0.82, 1.12, 0.9][q] as float
		var twist := [0.0, 0.6, 0.3, 0.9][q] as float
		for py in half:
			var t := 1.0 - float(py) / float(half - 1)          # 0 at the base (bottom), 1 at the tip
			# the blade bends: a quadratic sweep, plus a late hook at the tip
			var bend := curl * (t * t * 0.75 + t * t * t * 0.55)
			# width tapers to a point; the base is narrow, the middle is broadest
			var w := wide * (0.52 + 1.55 * sin(clampf(t, 0.0, 1.0) * PI * 0.92)) * (1.0 - pow(t, 2.6) * 0.97)
			# a twisted blade shows less of its face near the tip
			w *= lerpf(1.0, 0.55, twist * t * t)
			var cx := half * 0.5 + half * bend
			for px in half:
				var u := (float(px) - cx) / (w * half)
				# the blade's body, feathered so the edge dissolves
				var body := 1.0 - smoothstep(0.55, 1.0, absf(u))
				# a slight wobble down the length so the edge is never a straight line
				var wobble := (_vnoise(t * 9.0, q * 3.0, 5) - 0.5) * 0.16
				var cov := clampf(body + wobble * (1.0 - absf(u)) * 0.9, 0.0, 1.0)
				# the point fades out rather than ending in a hard cut
				cov *= 1.0 - smoothstep(0.82, 1.0, t) * 0.85
				cov *= 1.0 - smoothstep(0.0, 0.05, 0.05 - t) * 0.6
				# a pale ridge down the midrib, darker margins, and a thin tip the sun comes through
				var edge := smoothstep(0.45, 0.92, absf(u)) * (1.0 - smoothstep(0.92, 1.0, absf(u)))
				var ridge := 1.0 - smoothstep(0.0, 0.34, absf(u))
				var margin := smoothstep(0.72, 1.0, absf(u))
				var bright := 0.64 + 0.10 * t + edge * 0.16 + ridge * 0.20 - margin * 0.22
				bright += smoothstep(0.80, 1.0, t) * 0.26
				bright += (_vnoise(float(px) * 0.30, float(py) * 0.02, q + 11) - 0.5) * 0.10
				img.set_pixel(qx + px, qy + py, Color(clampf(bright, 0.0, 1.2), clampf(bright * 0.99, 0.0, 1.2), clampf(bright * 0.94, 0.0, 1.2), cov))
	# mipmaps keep the far cards from shimmering
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["blades"] = tex
	return tex


# --------------------------------------------------------------------------------------------- foliage
## A loose cluster of leaves on a branch: bright holes, ragged edge, so a tree's crown reads as dappled
## light rather than as a solid ball.
static func leaf_cluster() -> ImageTexture:
	if _cache.has("leaf"): return _cache["leaf"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) / n - 0.5) * 2.0
			var v := (float(y) / n - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			# a soft disc, chewed by noise into leaf-sized blobs
			var blotch := _fbm(float(x) * 0.055, float(y) * 0.055, 4, 21)
			var disc := 1.0 - smoothstep(0.28, 1.0, r)
			var cov := disc * smoothstep(0.30, 0.62, blotch + disc * 0.35)
			# little leaf teeth around the rim
			var teeth := 0.5 + 0.5 * sin(atan2(v, u) * 22.0 + blotch * 9.0)
			cov *= smoothstep(0.0, 0.5, 1.0 - r) * lerpf(0.65, 1.0, teeth)
			cov = clampf(cov, 0.0, 1.0)
			var bright := 0.85 + (blotch - 0.5) * 0.5
			img.set_pixel(x, y, Color(bright, bright, bright, cov))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["leaf"] = tex
	return tex


## Hanging moss: a curtain of fine strands, longest in the middle, ragged at the bottom.
static func moss() -> ImageTexture:
	if _cache.has("moss"): return _cache["moss"]
	var w := 256
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		# each strand hangs a different length
		var strand := _vnoise(float(x) * 0.055, 0.0, 31)
		var len_t := 0.35 + strand * 0.65
		for y in h:
			var t := float(y) / float(h)                    # 0 at the top, 1 at the bottom
			var cov := 0.0
			if t < len_t:
				# strands are vertical fibres; thin them with noise so gaps show through
				var fibre := _vnoise(float(x) * 0.5, float(y) * 0.03, 37)
				cov = smoothstep(0.35, 0.62, fibre) * (1.0 - smoothstep(len_t * 0.55, len_t, t))
				cov *= smoothstep(0.0, 0.08, t)          # gather at the branch
			var bright := 0.82 + (_vnoise(float(x) * 0.4, float(y) * 0.11, 41) - 0.5) * 0.3
			img.set_pixel(x, y, Color(bright, bright, bright, clampf(cov, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["moss"] = tex
	return tex


# --------------------------------------------------------------------------------------------- fx
## The mist sheet: a wide, low, soft-edged band that fades at both ends and along the top and bottom.
static func mist() -> ImageTexture:
	if _cache.has("mist"): return _cache["mist"]
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := float(x) / float(w)
			var v := float(y) / float(h)
			var band := sin(v * PI)                                   # soft top and bottom
			band = pow(band, 1.4)
			var ends := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u))
			var drift := _fbm(u * 5.0, v * 2.0, 4, 51)
			var cov := band * ends * smoothstep(0.22, 0.78, drift + band * 0.4) * 0.85
			img.set_pixel(x, y, Color(1, 1, 1, clampf(cov, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["mist"] = tex
	return tex


## The sun itself: a hard little disc inside a long bloom, so it burns white at the centre and still
## spills light across a quarter of the frame.
static func sun() -> ImageTexture:
	if _cache.has("sun"): return _cache["sun"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) / n - 0.5) * 2.0
			var v := (float(y) / n - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			var core := 1.0 - smoothstep(0.10, 0.19, r)
			var mid := (1.0 - smoothstep(0.19, 0.42, r)) * 0.45
			var tail := pow(maxf(0.0, 1.0 - r), 2.6) * 0.30
			img.set_pixel(x, y, Color(1, 1, 1, clampf(core + mid + tail, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["sun"] = tex
	return tex


## A soft round glow, used for the sun's halo and the light caught in the haze.
static func glow() -> ImageTexture:
	if _cache.has("glow"): return _cache["glow"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) / n - 0.5) * 2.0
			var v := (float(y) / n - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			var a := pow(maxf(0.0, 1.0 - r), 3.2)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["glow"] = tex
	return tex


## The same glow with a much longer tail, for the sun's bloom: a wide wash rather than a disc.
static func glow_soft() -> ImageTexture:
	if _cache.has("glow_soft"): return _cache["glow_soft"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) / n - 0.5) * 2.0
			var v := (float(y) / n - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			# a couple of falloffs: a bright core inside a very broad haze
			var a := pow(maxf(0.0, 1.0 - r), 1.6) * 0.55 + pow(maxf(0.0, 1.0 - r), 7.0) * 0.9
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["glow_soft"] = tex
	return tex
