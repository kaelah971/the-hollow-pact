extends RefCounted
## Every sound in the valley is synthesised at load: birds, footsteps on soil and in water. There are no
## audio files in the project, and these are cheap to make - a few thousand samples each.

const RATE := 22050


static func _wav(data: PackedByteArray, rate := RATE) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


static func _pack(samples: PackedFloat32Array, gain := 1.0) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32000.0))
	return data


static func _noise(rng: RandomNumberGenerator) -> float:
	return rng.randf() * 2.0 - 1.0


# --------------------------------------------------------------------------------------------- birds
## A small bird: two or three short whistles, each sweeping upward, with a breath of noise on top so it
## does not sound like a test tone. `seed_v` picks the pitch and the number of syllables.
static func bird(seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var notes := rng.randi_range(2, 4)
	var dur := 0.0
	var starts: Array = []
	for i in notes:
		starts.append(dur)
		dur += rng.randf_range(0.055, 0.11) + rng.randf_range(0.03, 0.07)
	var n := int(RATE * dur)
	var out := PackedFloat32Array(); out.resize(n)
	var base := rng.randf_range(1500.0, 2900.0)
	for k in notes:
		var t0: float = starts[k]
		var len := rng.randf_range(0.055, 0.10)
		var f0 := base * rng.randf_range(0.82, 1.35)
		var rise := rng.randf_range(0.25, 0.95)
		var ph := 0.0
		var i0 := int(t0 * RATE)
		var i1 := mini(int((t0 + len) * RATE), n)
		for i in range(i0, i1):
			var t := float(i - i0) / RATE
			var u := t / len
			var env := sin(PI * clampf(u, 0.0, 1.0))
			env *= env
			var f: float = f0 * (1.0 + rise * u)
			ph += f / RATE
			var s := sin(TAU * ph) * 0.8 + sin(TAU * ph * 2.0) * 0.16
			s += _noise(rng) * 0.05
			out[i] += s * env
	return _wav(_pack(out, 0.42))


# --------------------------------------------------------------------------------------------- footsteps
## Boot on soil: a soft thump with a scrape of grit. Two variants so a walk does not sound like a loop.
static func step_land(seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var dur := 0.16
	var n := int(RATE * dur)
	var out := PackedFloat32Array(); out.resize(n)
	var lp := 0.0
	var thump_f := rng.randf_range(62.0, 88.0)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 26.0)
		lp += (_noise(rng) - lp) * 0.22
		ph += thump_f / RATE
		var thump := sin(TAU * ph) * exp(-t * 34.0)
		var grit := _noise(rng) * exp(-t * 55.0) * 0.25
		out[i] = (lp * 1.5 + thump * 0.55 + grit) * env
	return _wav(_pack(out, 0.55))


## Boot in shallow water: a splash of grit and a short descending plop, with a wet tail.
static func step_water(seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var dur := 0.34
	var n := int(RATE * dur)
	var out := PackedFloat32Array(); out.resize(n)
	var hp := 0.0
	var prev := 0.0
	var ph := 0.0
	var f0 := rng.randf_range(340.0, 520.0)
	for i in n:
		var t := float(i) / RATE
		# a soft, bright splash
		var v := _noise(rng)
		hp = 0.82 * (hp + v - prev)
		prev = v
		var splash := hp * exp(-t * 15.0) * 0.7
		# the plop of the boot going in
		var f: float = f0 * (1.0 - 1.6 * clampf(t * 3.0, 0.0, 1.0))
		ph += maxf(f, 60.0) / RATE
		var plop := sin(TAU * ph) * exp(-t * 22.0) * 0.5
		# water running off afterwards
		var tail := _noise(rng) * 0.12 * exp(-t * 5.0) * clampf(t * 6.0, 0.0, 1.0)
		out[i] = splash + plop + tail
	return _wav(_pack(out, 0.6))


## Boot on stone or timber: harder, shorter, a knock rather than a thump.
static func step_hard(seed_v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var dur := 0.12
	var n := int(RATE * dur)
	var out := PackedFloat32Array(); out.resize(n)
	var ph := 0.0
	var f0 := rng.randf_range(150.0, 210.0)
	for i in n:
		var t := float(i) / RATE
		ph += f0 / RATE
		var knock := (sin(TAU * ph) * 0.7 + sin(TAU * ph * 2.7) * 0.3) * exp(-t * 55.0)
		var tap := _noise(rng) * exp(-t * 90.0) * 0.35
		out[i] = knock + tap
	return _wav(_pack(out, 0.5))
