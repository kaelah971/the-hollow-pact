extends Node
## Day/night cycle: six phases looping every CYCLE seconds. Each phase is a keyframe; values blend
## smoothly toward the next phase across the phase's duration. One DirectionalLight is the sun by day
## and the moon by night.

const SKY_BAKE := preload("res://scripts/water_normals.gd")

signal phase_changed(index: int, phase_name: String)

const CYCLE := 720.0  # 12 minutes
const NAMES := ["Dawn", "Morning", "Afternoon", "Twilight", "Night", "Midnight"]
# per phase: light color, light energy, light elevation (deg), sky top, sky horizon, fog color, fog density, ambient color, ambient energy
const KEYS := [
	[Color(0.84, 0.68, 0.56), 0.48, 10.0, Color(0.16, 0.18, 0.24), Color(0.38, 0.35, 0.34), Color(0.28, 0.27, 0.28), 0.032, Color(0.40, 0.39, 0.41), 0.68],
	[Color(0.86, 0.85, 0.80), 0.82, 34.0, Color(0.22, 0.26, 0.31), Color(0.42, 0.44, 0.44), Color(0.34, 0.36, 0.36), 0.026, Color(0.44, 0.45, 0.46), 0.72],
	[Color(0.90, 0.82, 0.70), 0.78, 50.0, Color(0.22, 0.25, 0.30), Color(0.42, 0.41, 0.38), Color(0.33, 0.33, 0.31), 0.028, Color(0.43, 0.42, 0.40), 0.68],
	[Color(0.80, 0.48, 0.40), 0.36, 6.0,  Color(0.09, 0.09, 0.15), Color(0.30, 0.21, 0.24), Color(0.18, 0.16, 0.20), 0.036, Color(0.30, 0.27, 0.34), 0.58],
	[Color(0.55, 0.65, 0.9), 0.32, 40.0, Color(0.02, 0.03, 0.06), Color(0.07, 0.09, 0.14), Color(0.08, 0.1, 0.15), 0.042, Color(0.25, 0.3, 0.45), 0.55],
	[Color(0.5, 0.6, 0.9), 0.26, 65.0,   Color(0.01, 0.015, 0.035), Color(0.05, 0.06, 0.1), Color(0.06, 0.075, 0.115), 0.048, Color(0.22, 0.26, 0.4), 0.5],
]

@export var fog_mult := 1.0       # per-area mood: the Ruins are foggier and darker
@export var ambient_mult := 1.0
@export var light_mult := 1.0
@export var sky_mult := 1.0        # darkens sky + fog colour (the Ruins sit under a heavier gloom)
@export var env_path: NodePath
@export var light_path: NodePath
var env: Environment
var light: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var castle_mat: ShaderMaterial
var night_light: OmniLight3D  # faint cool fill around the player so she reads at night
var lantern_warmth := 0.0      # 0..1: near a lit lantern the fill turns warm and brighter (fakes the lantern light)

var time := 120.0  # seconds into the cycle; start of Morning
var speed := 1.0
var phase := -1
var heal := 0.0    # 0..1 how much of the land the returned relics have healed: clearer air, warmer light
var mood_warm := 0.0   # 0..1: a local warm haze (the marsh): amber fog, a low golden sun, thicker air
var day := 1       # days survived (counts up at dawn)
const FULL_MOON_EVERY := 2   # every second night the moon comes up full (the second night is the first howling)

## The moon is full on every third night: from twilight until dawn the werewolves change.
func is_full_moon() -> bool:
	return day % FULL_MOON_EVERY == 0

## How full the moon is right now (0 by day, 1 on a full-moon night) - drives the moon disc and the wolf.
func moon_fullness() -> float:
	if phase < 3: return 0.0
	return 1.0 if is_full_moon() else 0.35

func _ready() -> void:
	env = (get_node(env_path) as WorldEnvironment).environment
	light = get_node(light_path)
	sky_mat = env.sky.sky_material
	castle_mat = load("res://materials/castle_silhouette.tres")
	_apply()
	_bake_sky_cover()

## The cloud deck is baked once, two frames in; until then the sky is the plain gradient it always was.
func _bake_sky_cover() -> void:
	var tex: Texture2D = await SKY_BAKE.bake_clouds(self)
	if tex:
		sky_mat.sky_cover = tex
		print("[sky] cloud deck baked")

func phase_name() -> String:
	return NAMES[max(phase, 0)]

func is_dark() -> bool:  # twilight -> (until) dawn
	return phase >= 3

func phase_progress() -> float:
	var pl := CYCLE / NAMES.size()
	return fmod(time, pl) / pl

func set_phase(i: int) -> void:
	time = float(i) * CYCLE / NAMES.size() + 0.01
	_apply()

func skip_phase() -> void:
	set_phase((phase + 1) % NAMES.size())

var _since_apply := 0.0

func _process(delta: float) -> void:
	var before := time
	time = fmod(time + delta * speed, CYCLE)
	if time < before: day += 1        # a new day at the wrap (dawn)
	_since_apply += delta
	# Environment/sky changes re-render the sky, so apply at 4 Hz (blends are slow anyway).
	if _since_apply >= 0.25 or int(time / (CYCLE / NAMES.size())) != phase:
		_since_apply = 0.0
		_apply()

func _apply() -> void:
	var pl := CYCLE / NAMES.size()
	var i := int(time / pl) % NAMES.size()
	var t := smoothstep(0.55, 1.0, fmod(time, pl) / pl)  # hold the phase look, then blend in the last 45%
	var a: Array = KEYS[i]; var b: Array = KEYS[(i + 1) % NAMES.size()]
	light.light_color = (a[0] as Color).lerp(b[0], t)
	light.light_energy = lerpf(a[1], b[1], t) * light_mult
	var elev := lerpf(a[2], b[2], t)
	var az := -40.0 + 260.0 * (time / CYCLE)  # slow drift of sun/moon across the sky
	light.rotation_degrees = Vector3(-elev, az, 0)
	sky_mat.sky_top_color = (a[3] as Color).lerp(b[3], t) * sky_mult
	sky_mat.sky_horizon_color = (a[4] as Color).lerp(b[4], t) * sky_mult
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	# a broken cloud deck: without it the sky is a smooth gradient, and the river mirrors that gradient,
	# which is exactly why the water read as a flat board no matter what the water shader did
	sky_mat.sky_cover_modulate = Color(1.0, 0.92, 0.80)
	sky_mat.ground_bottom_color = sky_mat.sky_horizon_color * 0.3
	env.fog_light_color = (a[5] as Color).lerp(b[5], t) * sky_mult
	env.fog_density = lerpf(a[6], b[6], t) * fog_mult
	env.ambient_light_color = (a[7] as Color).lerp(b[7], t)
	env.ambient_light_energy = lerpf(a[8], b[8], t) * ambient_mult
	if castle_mat:
		castle_mat.set_shader_parameter("tint", env.fog_light_color * 0.55)
	if night_light:
		var dark := clampf(1.0 - (light.light_energy - 0.25) / 0.4, 0.0, 1.0) if phase >= 3 or i >= 3 else 0.0
		night_light.light_energy = 0.55 * dark + 1.1 * lantern_warmth
		night_light.light_color = Color(0.6, 0.7, 1.0).lerp(Color(1.0, 0.68, 0.38), lantern_warmth)
		night_light.visible = night_light.light_energy > 0.01
	# moonlight is dim: no directional shadow at night/midnight (saves a full shadow pass on the web)
	light.shadow_enabled = not (i == 4 or i == 5)
	if heal > 0.0:
		# a healed valley: the fog thins and turns green-grey, the light warms, the sky lifts
		env.fog_density *= 1.0 - 0.22 * heal
		env.fog_light_color = env.fog_light_color.lerp(Color(0.5, 0.66, 0.6) * sky_mult, heal * 0.42)
		env.ambient_light_energy *= 1.0 + 0.25 * heal
		light.light_energy *= 1.0 + 0.12 * heal
		sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.36, 0.52, 0.64) * sky_mult, heal * 0.3)
	if mood_warm > 0.001:
		# the marsh's own weather: a thick warm haze, a low gold sun, and the golden-hour grade that the
		# reference has. It fades in as she walks down to the water, so the sun never visibly jumps.
		var w := mood_warm
		env.fog_light_color = env.fog_light_color.lerp(Color(0.57, 0.475, 0.365), w * 0.9)
		env.fog_density = lerpf(env.fog_density, 0.0082, w * 0.8)
		env.fog_sun_scatter = lerpf(env.fog_sun_scatter, 0.22, w)
		env.fog_height = lerpf(env.fog_height, 0.9, w)
		env.fog_height_density = lerpf(env.fog_height_density, 0.0, w)
		env.tonemap_exposure = lerpf(env.tonemap_exposure, 1.02, w * 0.7)
		env.adjustment_enabled = true
		env.adjustment_brightness = lerpf(env.adjustment_brightness, 1.0, w)
		env.adjustment_contrast = lerpf(env.adjustment_contrast, 1.14, w)
		env.adjustment_saturation = lerpf(env.adjustment_saturation, 1.06, w)
		light.light_color = light.light_color.lerp(Color(1.0, 0.80, 0.56), w * 0.85)
		light.light_energy = lerpf(light.light_energy, 1.25, w * 0.6)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.50, 0.42, 0.33), w * 0.7)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.55, w * 0.7)
		# the sun sits low over the water even at midday, so the marsh always reads as golden hour
		var want_elev := minf(elev, 12.0)
		var e2 := lerpf(elev, want_elev, w * 0.85)
		light.rotation_degrees = Vector3(-e2, az, 0)
	if i != phase:
		phase = i
		phase_changed.emit(i, NAMES[i])
