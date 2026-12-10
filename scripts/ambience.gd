extends Node
## Footsteps and birdsong. Footsteps are driven by distance travelled rather than a timer, so they stay in
## step with the walk cycle however fast she is going and however much the water slows her; the sound
## itself is chosen by what is under her feet - soil, stone, or water.

var game: Node
var world: Node3D
var player: CharacterBody3D

const FX := preload("res://scripts/audio_fx.gd")
const STEP_LAND := 0.92        # metres between footfalls
const STEP_RUN := 1.30
const STEP_CROUCH := 0.70
const STEP_WATER := 0.72       # short, heavy steps when she is pushing through water
const BIRD_NEAR := 12.0
const BIRD_FAR := 34.0
const BIRD_HEIGHT := Vector2(3.0, 9.0)
const POOL := 5                # simultaneous players, so overlapping steps and chirps do not cut each other

var steps_played := 0          # evidence for the tests
var water_steps := 0
var bird_calls := 0

var _step_pool: Array = []
var _bird_pool: Array = []
var _step_i := 0
var _bird_i := 0
var _step_dist := 0.0
var _last_pos := Vector3.ZERO
var _bird_t := 1.6
var _depth := 0.0
var _depth_t := 0.0
var _land: Array = []
var _water: Array = []
var _hard: Array = []
var _chirps: Array = []


func _ready() -> void:
	for i in 3:
		_land.append(FX.step_land(11 + i * 7))
		_water.append(FX.step_water(31 + i * 7))
		_hard.append(FX.step_hard(51 + i * 5))
	for i in 6:
		_chirps.append(FX.bird(101 + i * 13))
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.name = "Step%d" % i
		p.max_distance = 26.0
		p.unit_size = 5.0
		add_child(p)
		_step_pool.append(p)
		var b := AudioStreamPlayer3D.new()
		b.name = "Bird%d" % i
		b.max_distance = 70.0
		b.unit_size = 14.0
		add_child(b)
		_bird_pool.append(b)
	if player:
		_last_pos = player.global_position


func _process(delta: float) -> void:
	if player == null:
		return
	_walk(delta)
	_birds(delta)


# --------------------------------------------------------------------------------------------- footsteps
func _walk(delta: float) -> void:
	var pos := player.global_position
	var moved := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
	_last_pos = pos
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if not player.is_on_floor() or speed < 0.25 or moved > 2.0:
		# moved > 2 m in one frame is a teleport, not a step
		_step_dist = 0.0
		return
	_step_dist += moved
	# water_depth walks the river polyline, so sample it a few times a second rather than every frame
	_depth_t -= delta
	if _depth_t <= 0.0:
		_depth_t = 0.2
		_depth = 0.0
		if world and world.has_method("water_depth"):
			_depth = world.water_depth(player.global_position)
	var depth := _depth
	var stride := STEP_LAND
	if depth > 0.12:
		stride = STEP_WATER
	if player.crouched:
		stride = STEP_CROUCH
	elif player.sprinting and depth <= 0.12:
		stride = STEP_RUN
	if _step_dist < stride:
		return
	_step_dist -= stride
	_play_step(depth)


func _play_step(depth: float) -> void:
	var p: AudioStreamPlayer3D = _step_pool[_step_i % _step_pool.size()]
	_step_i += 1
	if depth > 0.06:
		p.stream = _water[randi() % _water.size()]
		water_steps += 1
		p.volume_db = lerpf(-9.0, -3.0, clampf(depth * 1.4, 0.0, 1.0))
		p.pitch_scale = randf_range(0.92, 1.08)
	else:
		# stone and timber ring harder than soil
		var hard := _on_hard_ground()
		p.stream = _hard[randi() % _hard.size()] if hard else _land[randi() % _land.size()]
		p.volume_db = -13.0 if player.crouched else -9.0
		p.pitch_scale = randf_range(0.88, 1.12)
	var feet := player.global_position - Vector3(0, 0.75, 0)
	p.global_position = feet
	p.play()
	steps_played += 1


## Stone, timber and the castle floors should not sound like leaf litter. Areas that care can set the
## player's meta "hard_ground"; otherwise soil is assumed.
func _on_hard_ground() -> bool:
	if player.has_meta("hard_ground"):
		return bool(player.get_meta("hard_ground"))
	if game and game.has_method("area_id"):
		var a: String = game.area_id
		return a == "ruins" or a == "keep"
	return false


# --------------------------------------------------------------------------------------------- birds
## Song at dawn and through the day, from somewhere in the trees around her, thinning out as it gets dark.
func _birds(delta: float) -> void:
	_bird_t -= delta
	if _bird_t > 0.0:
		return
	var dark := false
	if game and game.day_night and game.day_night.has_method("is_dark"):
		dark = game.day_night.is_dark()
	if dark:
		_bird_t = randf_range(6.0, 12.0)      # a few night calls, not a dawn chorus
		return
	_bird_t = randf_range(1.4, 4.6)
	_play_bird()


func _play_bird() -> void:
	var b: AudioStreamPlayer3D = _bird_pool[_bird_i % _bird_pool.size()]
	_bird_i += 1
	b.stream = _chirps[randi() % _chirps.size()]
	var a := randf() * TAU
	var d := randf_range(BIRD_NEAR, BIRD_FAR)
	var at := player.global_position + Vector3(cos(a) * d, randf_range(BIRD_HEIGHT.x, BIRD_HEIGHT.y), sin(a) * d)
	if world and world.has_method("height"):
		at.y = maxf(at.y, float(world.height(at.x, at.z)) + randf_range(BIRD_HEIGHT.x, BIRD_HEIGHT.y))
	b.global_position = at
	b.pitch_scale = randf_range(0.85, 1.2)
	b.volume_db = randf_range(-20.0, -12.0)
	b.play()
	bird_calls += 1
