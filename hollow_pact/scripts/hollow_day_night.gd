class_name HollowDayNight
extends Node
## Dual-State Atmospheric Lighting, Luminous Full-Moon Night System & Stylized Cloud Sky Controller:
## - BEFORE CURSE IS LIFTED: Brooding Souls-like overcast storm-grey daylight -> radiant silver-blue
##   Full Moon at night casting crisp moonlit shadows & warm town lantern pools so players can see clearly!
## - AFTER CURSE IS LIFTED (World Transformation): Radiant BotW cerulean sunlit day & starry moonlit night!

signal night_started(day_number: int)
signal day_started(day_number: int)

var world_env: WorldEnvironment
var sun: DirectionalLight3D
var moon_light: DirectionalLight3D
var world_ref: HollowWorldBuilder

## 0.0 = full dark cursed overcast, 0.33/0.66 = partial relief per Relic, 1.0 = radiant restored BotW valley
var curse_relief: float = 0.0
var revived_city_mode: bool = true
var active_biome_override: Dictionary = {}
var _last_is_night: bool = false

# Cursed keyframes: [hour, sun_col, sun_energy, elev_deg, sky_top, sky_hor, fog_col, fog_dens, amb_col, amb_energy, cloud_lit, cloud_shade, stars]
# Note: Nighttime directional illumination is carried by dedicated silver-blue `moon_light` with crisp shadows,
# while `sun_energy` drops to 0.16 so day->night transitions stay physically clean and atmospheric!
const CURSED_KEYS := [
	[0.0,  Color(0.42, 0.54, 0.78), 0.16, 48.0, Color(0.05, 0.09, 0.19), Color(0.18, 0.27, 0.43), Color(0.15, 0.23, 0.36), 0.0032, Color(0.45, 0.57, 0.78), 0.92, Color(0.64, 0.76, 0.94), Color(0.16, 0.22, 0.35), 0.90],
	[5.5,  Color(0.68, 0.66, 0.64), 0.54, 18.0, Color(0.16, 0.18, 0.20), Color(0.42, 0.44, 0.45), Color(0.35, 0.37, 0.38), 0.0052, Color(0.42, 0.44, 0.46), 0.68, Color(0.50, 0.51, 0.52), Color(0.18, 0.19, 0.21), 0.08],
	[9.5,  Color(0.82, 0.84, 0.85), 0.78, 36.0, Color(0.20, 0.22, 0.24), Color(0.50, 0.52, 0.54), Color(0.42, 0.44, 0.45), 0.0044, Color(0.54, 0.57, 0.60), 0.84, Color(0.60, 0.62, 0.64), Color(0.22, 0.23, 0.25), 0.0],
	[14.5, Color(0.80, 0.81, 0.82), 0.74, 42.0, Color(0.19, 0.21, 0.23), Color(0.48, 0.50, 0.52), Color(0.40, 0.42, 0.43), 0.0046, Color(0.52, 0.55, 0.58), 0.80, Color(0.58, 0.60, 0.62), Color(0.20, 0.21, 0.23), 0.0],
	[18.5, Color(0.72, 0.56, 0.50), 0.46, 14.0, Color(0.11, 0.14, 0.22), Color(0.36, 0.31, 0.34), Color(0.25, 0.25, 0.31), 0.0048, Color(0.38, 0.41, 0.52), 0.72, Color(0.48, 0.44, 0.48), Color(0.16, 0.17, 0.24), 0.25],
	[20.5, Color(0.44, 0.56, 0.80), 0.18, 36.0, Color(0.06, 0.10, 0.20), Color(0.19, 0.29, 0.45), Color(0.16, 0.24, 0.38), 0.0032, Color(0.46, 0.58, 0.79), 0.94, Color(0.66, 0.78, 0.96), Color(0.17, 0.23, 0.36), 0.88],
	[24.0, Color(0.42, 0.54, 0.78), 0.16, 48.0, Color(0.05, 0.09, 0.19), Color(0.18, 0.27, 0.43), Color(0.15, 0.23, 0.36), 0.0032, Color(0.45, 0.57, 0.78), 0.92, Color(0.64, 0.76, 0.94), Color(0.16, 0.22, 0.35), 0.90],
]

func setup(env_node: WorldEnvironment, light_node: DirectionalLight3D, moon_node: DirectionalLight3D = null, world_node: HollowWorldBuilder = null) -> void:
	world_env = env_node
	sun = light_node
	moon_light = moon_node
	world_ref = world_node
	_last_is_night = HollowWorldState.is_night
	apply_now()

func is_dusk_or_night() -> bool:
	var h := HollowWorldState.time_of_day
	return h >= 17.5 or h < 6.0

func get_phase_label() -> String:
	var h := HollowWorldState.time_of_day
	if h >= 5.0 and h < 7.5: return "Dawn"
	if h >= 7.5 and h < 17.5: return "Day"
	if h >= 17.5 and h < 20.0: return "Dusk"
	return "Night"

func toggle_day_night() -> bool:
	if HollowWorldState.is_night:
		HollowWorldState.time_of_day = 10.5
		HollowWorldState.is_night = false
	else:
		HollowWorldState.time_of_day = 22.5
		HollowWorldState.is_night = true
	_last_is_night = HollowWorldState.is_night
	if HollowWorldState.is_night:
		night_started.emit(HollowWorldState.day_number)
	else:
		day_started.emit(HollowWorldState.day_number)
	apply_now()
	return HollowWorldState.is_night

func _compute_moon_factor(h: float) -> float:
	if h >= 20.0 or h <= 4.75:
		return 1.0
	if h > 17.75 and h < 20.0:
		return smoothstep(17.75, 20.0, h)
	if h > 4.75 and h < 6.5:
		return 1.0 - smoothstep(4.75, 6.5, h)
	return 0.0

func _process(_delta: float) -> void:
	var now_night := HollowWorldState.is_night
	if now_night != _last_is_night:
		_last_is_night = now_night
		if now_night:
			night_started.emit(HollowWorldState.day_number)
		else:
			day_started.emit(HollowWorldState.day_number)
	apply_now()

func apply_now() -> void:
	if world_env == null or world_env.environment == null or sun == null:
		return
	var env := world_env.environment
	var sky_sh := env.sky.sky_material as ShaderMaterial if (env.sky != null) else null
	var h := clampf(HollowWorldState.time_of_day, 0.0, 24.0)
	var moon_f := _compute_moon_factor(h)

	# Compute luminous Full Moon angle clearly framed in the open North-Northeast night sky above Mt. Hollowcrest & Town!
	var night_prog := (h - 18.0) / 12.0 if h >= 18.0 else (h + 6.0) / 12.0
	var moon_elev := 21.0 + sin(clampf(night_prog, 0.0, 1.0) * PI) * 8.0
	var moon_yaw := lerpf(162.0, 134.0, clampf(night_prog, 0.0, 1.0))
	var moon_dir := Vector3(0.36, 0.56, -0.74).normalized()
	if moon_light != null:
		moon_light.rotation_degrees = Vector3(-moon_elev, moon_yaw, 0.0)
		moon_dir = moon_light.global_transform.basis.z.normalized()

	# REVIVED CITY HUB / RESTORED PARADISE (Vibrant Sunlit BotW Day <-> Luminous Moonlit Night!)
	if HollowWorldState.world_transformed or revived_city_mode:
		if moon_f < 0.35:
			sun.light_color = Color(1.0, 0.92, 0.74)
			sun.light_energy = 1.28
			sun.shadow_enabled = true
			sun.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
			if moon_light != null:
				moon_light.visible = false
				moon_light.light_energy = 0.0
				moon_light.shadow_enabled = false
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.32, 0.52, 0.72)
			env.ambient_light_energy = 0.54
			env.fog_light_color = Color(0.46, 0.72, 0.88)
			env.fog_density = 0.0014
			env.fog_sky_affect = 0.08
			env.adjustment_saturation = 1.16
			env.adjustment_contrast = 1.08
			env.tonemap_exposure = 0.90
			if sky_sh != null:
				sky_sh.set_shader_parameter("sky_top", Color(0.08, 0.40, 0.82))
				sky_sh.set_shader_parameter("sky_horizon", Color(0.54, 0.82, 0.94))
				sky_sh.set_shader_parameter("cloud_lit", Color(1.0, 0.99, 0.95))
				sky_sh.set_shader_parameter("cloud_shade", Color(0.56, 0.74, 0.88))
				sky_sh.set_shader_parameter("sun_col", Color(1.0, 0.94, 0.76))
				sky_sh.set_shader_parameter("moon_dir", moon_dir)
				sky_sh.set_shader_parameter("moon_strength", 0.0)
				sky_sh.set_shader_parameter("cloud_coverage", 0.56)
				sky_sh.set_shader_parameter("star_strength", 0.0)
			if world_ref != null and world_ref.has_method("set_night_lighting"):
				world_ref.set_night_lighting(0.0, true)
			if world_ref != null and world_ref.has_method("sync_water_lighting"):
				world_ref.sync_water_lighting(sun.global_transform.basis.z.normalized(), sun.light_color, moon_dir, 0.0, Color(0.08, 0.40, 0.82), Color(0.54, 0.82, 0.94), env.fog_light_color, env.fog_density)
			_apply_biome_atmosphere(env, sky_sh, false)
			return
		else:
			# Restored Starry Moonlit Night — crystal clear, vivid silver moonlight & golden town lanterns!
			sun.light_color = Color(0.55, 0.68, 0.92)
			sun.light_energy = 0.16
			sun.shadow_enabled = false
			if moon_light != null:
				moon_light.visible = true
				moon_light.light_color = Color(0.78, 0.89, 1.0)
				moon_light.light_energy = 1.18 * moon_f
				moon_light.shadow_enabled = true
				moon_light.shadow_opacity = 0.58
			env.ambient_light_sky_contribution = 0.22
			env.ambient_light_color = Color(0.46, 0.58, 0.82)
			env.ambient_light_energy = 0.92
			env.fog_light_color = Color(0.16, 0.26, 0.42)
			env.fog_density = 0.0018
			env.fog_sky_affect = 0.10
			env.adjustment_saturation = 1.02
			env.adjustment_contrast = 1.05
			env.tonemap_exposure = 0.98
			if sky_sh != null:
				sky_sh.set_shader_parameter("sky_top", Color(0.04, 0.10, 0.24))
				sky_sh.set_shader_parameter("sky_horizon", Color(0.18, 0.30, 0.48))
				sky_sh.set_shader_parameter("cloud_lit", Color(0.68, 0.80, 0.96))
				sky_sh.set_shader_parameter("cloud_shade", Color(0.16, 0.24, 0.38))
				sky_sh.set_shader_parameter("sun_col", Color(0.55, 0.68, 0.92))
				sky_sh.set_shader_parameter("moon_dir", moon_dir)
				sky_sh.set_shader_parameter("moon_strength", moon_f)
				sky_sh.set_shader_parameter("cloud_coverage", 0.44)
				sky_sh.set_shader_parameter("star_strength", 0.95 * moon_f)
			if world_ref != null and world_ref.has_method("set_night_lighting"):
				world_ref.set_night_lighting(moon_f, true)
			if world_ref != null and world_ref.has_method("sync_water_lighting"):
				world_ref.sync_water_lighting(sun.global_transform.basis.z.normalized(), sun.light_color, moon_dir, moon_f, Color(0.04, 0.10, 0.24), Color(0.18, 0.30, 0.48), env.fog_light_color, env.fog_density)
			_apply_biome_atmosphere(env, sky_sh, true)
			return

	# CURSED OVERCAST DAY <-> LUMINOUS MOONLIT NIGHT (Before Curse Is Lifted)
	var a: Array = CURSED_KEYS[0]
	var b: Array = CURSED_KEYS[1]
	for i in range(CURSED_KEYS.size() - 1):
		if h >= float(CURSED_KEYS[i][0]) and h <= float(CURSED_KEYS[i + 1][0]):
			a = CURSED_KEYS[i]
			b = CURSED_KEYS[i + 1]
			break
	var span := maxf(0.001, float(b[0]) - float(a[0]))
	var t := clampf((h - float(a[0])) / span, 0.0, 1.0)

	var relief := clampf(curse_relief, 0.0, 0.85)
	sun.light_color = (a[1] as Color).lerp(b[1], t).lerp(Color(1.0, 0.92, 0.74), relief * 0.65 * (1.0 - moon_f))
	sun.light_energy = lerpf(float(a[2]), float(b[2]), t) + relief * 0.35 * (1.0 - moon_f)
	var elev := lerpf(float(a[3]), float(b[3]), t)
	var az := -35.0 + (h / 24.0) * 290.0
	sun.rotation_degrees = Vector3(-elev, az, 0.0)

	# Dedicated Shadow-Casting Full Moon shining silver-blue light across the town at night!
	if moon_light != null:
		moon_light.visible = moon_f > 0.02
		moon_light.light_color = Color(0.74, 0.86, 1.0)
		moon_light.light_energy = moon_f * lerpf(1.12, 1.24, relief)
		var use_moon_shadows := moon_f >= 0.35
		moon_light.shadow_enabled = use_moon_shadows
		moon_light.shadow_opacity = 0.58
		sun.shadow_enabled = not use_moon_shadows
	else:
		sun.shadow_enabled = true

	var sky_top: Color = (a[4] as Color).lerp(b[4], t).lerp(Color(0.09, 0.38, 0.76), relief * 0.65 * (1.0 - moon_f))
	var sky_hor: Color = (a[5] as Color).lerp(b[5], t).lerp(Color(0.52, 0.80, 0.92), relief * 0.65 * (1.0 - moon_f))
	var fog_col: Color = (a[6] as Color).lerp(b[6], t).lerp(Color(0.44, 0.68, 0.84), relief * 0.65 * (1.0 - moon_f))
	var fog_dens := lerpf(float(a[7]), float(b[7]), t) * (1.0 - relief * 0.45)

	env.fog_light_color = fog_col
	env.fog_density = fog_dens
	env.fog_sky_affect = lerpf(0.24, 0.12, maxf(relief, moon_f))
	env.ambient_light_sky_contribution = lerpf(0.24, 0.50, relief * (1.0 - moon_f))
	env.ambient_light_color = (a[8] as Color).lerp(b[8], t).lerp(Color(0.32, 0.50, 0.68), relief * 0.5 * (1.0 - moon_f))
	env.ambient_light_energy = lerpf(float(a[9]), float(b[9]), t)
	env.adjustment_saturation = lerpf(lerpf(0.58, 0.74, moon_f), 1.05, relief * (1.0 - moon_f))
	env.adjustment_contrast = lerpf(1.04, 1.06, relief)
	env.tonemap_exposure = lerpf(0.92, 1.02, moon_f)

	if sky_sh != null:
		sky_sh.set_shader_parameter("sky_top", sky_top)
		sky_sh.set_shader_parameter("sky_horizon", sky_hor)
		sky_sh.set_shader_parameter("cloud_lit", (a[10] as Color).lerp(b[10], t).lerp(Color(1.0, 0.98, 0.92), relief * 0.7 * (1.0 - moon_f)))
		sky_sh.set_shader_parameter("cloud_shade", (a[11] as Color).lerp(b[11], t).lerp(Color(0.54, 0.72, 0.86), relief * 0.7 * (1.0 - moon_f)))
		sky_sh.set_shader_parameter("sun_col", sun.light_color)
		sky_sh.set_shader_parameter("moon_dir", moon_dir)
		sky_sh.set_shader_parameter("moon_strength", moon_f)
		# Part overcast storm clouds at night so the Full Moon & starry sky shine down onto the town!
		var day_cov := lerpf(0.86, 0.60, relief)
		sky_sh.set_shader_parameter("cloud_coverage", lerpf(day_cov, 0.48, moon_f))
		sky_sh.set_shader_parameter("star_strength", lerpf(float(a[12]), float(b[12]), t))

	if world_ref != null and world_ref.has_method("set_night_lighting"):
		world_ref.set_night_lighting(moon_f, false)
	if world_ref != null and world_ref.has_method("sync_water_lighting"):
		world_ref.sync_water_lighting(sun.global_transform.basis.z.normalized(), sun.light_color, moon_dir, moon_f, sky_top, sky_hor, env.fog_light_color, env.fog_density)

func _apply_biome_atmosphere(env: Environment, sky_sh: ShaderMaterial, is_night_now: bool) -> void:
	if active_biome_override.is_empty():
		return
	var fcol: Color = active_biome_override.get("fog_col", env.fog_light_color)
	var fdens: float = float(active_biome_override.get("fog_dens", env.fog_density))
	var amb: Color = active_biome_override.get("ambient", env.ambient_light_color)
	var sk_top: Color = active_biome_override.get("sky_top", Color(0.08, 0.36, 0.72))
	var sk_hor: Color = active_biome_override.get("sky_hor", Color(0.48, 0.72, 0.84))
	if is_night_now:
		fcol = fcol.lerp(Color(0.10, 0.16, 0.28), 0.55)
		sk_top = sk_top.lerp(Color(0.03, 0.06, 0.16), 0.65)
		sk_hor = sk_hor.lerp(Color(0.14, 0.22, 0.38), 0.55)
	env.fog_light_color = fcol
	env.fog_density = fdens
	env.ambient_light_color = amb
	if sky_sh != null:
		sky_sh.set_shader_parameter("sky_top", sk_top)
		sky_sh.set_shader_parameter("sky_horizon", sk_hor)
