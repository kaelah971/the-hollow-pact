class_name HollowAudio
extends Node
## Unified Mixkit SFX, Dynamic Ambient Soundscape & 3D Spatial Audio Manager for The Hollow Pact.
## - Smoothly crossfades 4 environmental ambience loops across Cursed Day / Night / Restored Valley
## - Spawns 3D spatial loops on the Waterfall, Stone Bridge River & Campfires
## - Provides pooled 2D & 3D one-shot SFX with pitch jitter, cooldown throttling & WebGL unlock safety

static var instance: HollowAudio = null

const AUDIO_DIR := "res://assets/hollow_pact/audio/"

const SFX_FILES := {
	# Movement & Water Physics
	"step_grass":      "sfx_step_grass.mp3",
	"step_stone":      "sfx_step_stone.mp3",
	"water_splash":    "sfx_water_splash.mp3",
	"jump_dodge":      "sfx_jump_dodge.mp3",
	# Combat & Weapons
	"sword_draw":      "sfx_sword_draw.mp3",
	"sword_swing":     "sfx_sword_swing.mp3",
	"sword_hit":       "sfx_sword_hit.mp3",
	"unarmed_hit":     "sfx_unarmed_hit.mp3",
	"player_hurt":     "sfx_player_hurt.mp3",
	# Monsters, Wild Animals & Dragon
	"zombie_groan":    "sfx_zombie_groan.mp3",
	"werewolf_roar":   "sfx_werewolf_roar.mp3",
	"vampire_shriek":  "sfx_vampire_shriek.mp3",
	"beast_growl":     "sfx_beast_growl.mp3",
	"dragon_roar":     "sfx_dragon_roar.mp3",
	"dragon_fire":     "sfx_dragon_fire.mp3",
	# Interactions, Survival, Economy & Jobs
	"door_open":       "sfx_door_open.mp3",
	"door_close":      "sfx_door_close.mp3",
	"door_locked":     "sfx_door_locked.mp3",
	"coin_trade":      "sfx_coin_trade.mp3",
	"pickup_item":     "sfx_pickup_item.mp3",
	"eat_food":        "sfx_eat_food.mp3",
	"drink_water":     "sfx_drink_water.mp3",
	"heal_bandage":    "sfx_heal_bandage.mp3",
	"cook_sizzle":     "sfx_cook_sizzle.mp3",
	"sleep_rest":      "sfx_sleep_rest.mp3",
	"fish_catch":      "sfx_fish_catch.mp3",
	# Story, Quests, Rescues, Relics & Finale
	"ui_click":        "sfx_ui_click.mp3",
	"ui_hover":        "sfx_ui_hover.mp3",
	"ui_open":         "sfx_ui_open.mp3",
	"ui_tab":          "sfx_ui_tab.mp3",
	"quest_complete":  "sfx_quest_complete.mp3",
	"rescue_alert":    "sfx_rescue_alert.mp3",
	"relic_place":     "sfx_relic_place.mp3",
	"world_transform": "sfx_world_transform.mp3",
}

const AMB_FILES := {
	"cursed_wind":     "amb_cursed_wind.mp3",
	"night_crickets":  "amb_night_crickets.mp3",
	"night_woods":     "amb_night_woods.mp3",
	"restored_birds":  "amb_restored_birds.mp3",
	"river_waterfall": "amb_river_waterfall.mp3",
	"campfire":        "amb_campfire.mp3",
}

var _streams: Dictionary = {}        # id -> AudioStream
var _amb_players: Dictionary = {}    # amb_id -> AudioStreamPlayer
var _spatial_loops: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _idx_2d: int = 0
var _idx_3d: int = 0
var _last_play_ms: Dictionary = {}   # id -> int
var _is_muted: bool = false
var _headless: bool = false
var _amb_started: bool = false

func _ready() -> void:
	instance = self
	_headless = DisplayServer.get_name() == "headless"
	_load_all_streams()
	_build_pools()
	_build_ambience_layers()
	if not _headless:
		_ensure_ambience_playing()

func _exit_tree() -> void:
	if instance == self:
		instance = null

func _load_all_streams() -> void:
	for id in SFX_FILES.keys():
		var path := AUDIO_DIR + String(SFX_FILES[id])
		if ResourceLoader.exists(path):
			var s := load(path) as AudioStream
			if s != null:
				if s is AudioStreamMP3:
					(s as AudioStreamMP3).loop = false
				_streams[id] = s
	for id in AMB_FILES.keys():
		var path := AUDIO_DIR + String(AMB_FILES[id])
		if ResourceLoader.exists(path):
			var s := load(path) as AudioStream
			if s != null:
				if s is AudioStreamMP3:
					(s as AudioStreamMP3).loop = true
				_streams["amb_" + String(id)] = s

func _build_pools() -> void:
	for i in 12:
		var p2 := AudioStreamPlayer.new()
		p2.name = "SFX2D_%d" % i
		add_child(p2)
		_pool_2d.append(p2)

		var p3 := AudioStreamPlayer3D.new()
		p3.name = "SFX3D_%d" % i
		p3.unit_size = 6.5
		p3.max_distance = 58.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_pool_3d.append(p3)

func _build_ambience_layers() -> void:
	for id in ["cursed_wind", "night_crickets", "night_woods", "restored_birds"]:
		var p := AudioStreamPlayer.new()
		p.name = "Amb_" + id
		p.stream = _streams.get("amb_" + id, null)
		p.volume_db = -60.0
		add_child(p)
		_amb_players[id] = p

## Spawns looping 3D spatial audio emitters at the Waterfall, Stone Bridge River & Campfires.
func setup_world_emitters(world: HollowWorldBuilder) -> void:
	if world == null:
		return
	# 1. Waterfall Plunge Pool 3D spatial roar
	_add_spatial_loop(world, "SpatialWaterfall", "amb_river_waterfall", Vector3(31.2, 2.5, -75.0), -3.5, 16.0, 74.0)
	# 2. Flowing River under Stone Arch Bridge
	_add_spatial_loop(world, "SpatialRiverBridge", "amb_river_waterfall", Vector3(0.0, 0.2, -34.0), -10.0, 9.0, 38.0)
	# 3. Upper Stream bend connecting Waterfall -> River
	_add_spatial_loop(world, "SpatialUpperStream", "amb_river_waterfall", Vector3(26.0, 0.2, -52.0), -9.0, 9.0, 36.0)
	# 4. Crackling Hearth Campfires
	for idx in world.campfires.size():
		var cf := world.campfires[idx] as Node3D
		if cf != null and is_instance_valid(cf):
			_add_spatial_loop(world, "SpatialCampfire_%d" % idx, "amb_campfire", cf.global_position + Vector3(0.0, 0.6, 0.0), -6.5, 4.5, 22.0)

func _add_spatial_loop(parent: Node3D, node_name: String, stream_key: String, pos: Vector3, vol_db: float, unit_sz: float, max_dist: float) -> void:
	var s: AudioStream = _streams.get(stream_key, null)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.name = node_name
	p.stream = s
	p.position = pos
	p.volume_db = vol_db
	p.unit_size = unit_sz
	p.max_distance = max_dist
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	parent.add_child(p)
	_spatial_loops.append(p)
	if not _headless:
		p.play()

func _ensure_ambience_playing() -> void:
	if _headless:
		return
	for p in _amb_players.values():
		var ap := p as AudioStreamPlayer
		if ap != null and ap.stream != null and not ap.playing:
			ap.play()
	for sp in _spatial_loops:
		if is_instance_valid(sp) and sp.stream != null and not sp.playing:
			sp.play()
	_amb_started = true

func _input(event: InputEvent) -> void:
	if _headless:
		return
	# WebGL browsers unlock WebAudio on first user click or key press -> ensure loops start cleanly!
	if not _amb_started and (event is InputEventMouseButton or event is InputEventKey):
		_ensure_ambience_playing()

func toggle_mute() -> bool:
	_is_muted = not _is_muted
	AudioServer.set_bus_mute(0, _is_muted)
	return _is_muted

func _process(delta: float) -> void:
	if _headless or _amb_players.is_empty():
		return
	var h := clampf(HollowWorldState.time_of_day, 0.0, 24.0)
	var night_w := 0.0
	if h >= 20.0 or h <= 4.75:
		night_w = 1.0
	elif h > 17.5 and h < 20.0:
		night_w = smoothstep(17.5, 20.0, h)
	elif h > 4.75 and h < 6.5:
		night_w = 1.0 - smoothstep(4.75, 6.5, h)

	var restored := HollowWorldState.world_transformed
	var day_w := 1.0 - night_w

	var target_cursed_wind := lerpf(-60.0, -13.5, day_w) if not restored else -60.0
	var target_night_crickets := lerpf(-60.0, -15.5, night_w)
	var target_night_woods := lerpf(-60.0, -19.5, night_w) if not restored else -60.0
	var target_restored_birds := lerpf(-60.0, -11.5, day_w) if restored else -60.0

	var k := clampf(delta * 2.2, 0.0, 1.0)
	_fade_amb("cursed_wind", target_cursed_wind, k)
	_fade_amb("night_crickets", target_night_crickets, k)
	_fade_amb("night_woods", target_night_woods, k)
	_fade_amb("restored_birds", target_restored_birds, k)

func _fade_amb(id: String, target_db: float, k: float) -> void:
	var ap := _amb_players.get(id, null) as AudioStreamPlayer
	if ap == null:
		return
	ap.volume_db = lerpf(ap.volume_db, target_db, k)

## Plays a 2D global/UI/player SFX from Mixkit with optional pitch randomization & anti-spam cooldown.
static func play(sfx_id: String, vol_db: float = -4.0, pitch_base: float = 1.0, pitch_jitter: float = 0.07, min_interval_ms: int = 55) -> void:
	if instance == null:
		return
	instance._play_2d_internal(sfx_id, vol_db, pitch_base, pitch_jitter, min_interval_ms)

## Plays a spatial 3D world SFX at `world_pos` from Mixkit.
static func play_3d(sfx_id: String, world_pos: Vector3, vol_db: float = -2.0, max_dist: float = 55.0, pitch_base: float = 1.0, pitch_jitter: float = 0.08, min_interval_ms: int = 90) -> void:
	if instance == null:
		return
	instance._play_3d_internal(sfx_id, world_pos, vol_db, max_dist, pitch_base, pitch_jitter, min_interval_ms)

func _can_fire(sfx_id: String, min_interval_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	var prev := int(_last_play_ms.get(sfx_id, -99999))
	if now - prev < min_interval_ms:
		return false
	_last_play_ms[sfx_id] = now
	return true

func _play_2d_internal(sfx_id: String, vol_db: float, pitch_base: float, pitch_jitter: float, min_interval_ms: int) -> void:
	if _headless or _is_muted or not _can_fire(sfx_id, min_interval_ms):
		return
	var s: AudioStream = _streams.get(sfx_id, null)
	if s == null or _pool_2d.is_empty():
		return
	var p := _pool_2d[_idx_2d % _pool_2d.size()]
	_idx_2d += 1
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = clampf(pitch_base + randf_range(-pitch_jitter, pitch_jitter), 0.55, 1.85)
	p.play()

func _play_3d_internal(sfx_id: String, world_pos: Vector3, vol_db: float, max_dist: float, pitch_base: float, pitch_jitter: float, min_interval_ms: int) -> void:
	if _headless or _is_muted or not _can_fire(sfx_id + "_3d", min_interval_ms):
		return
	var s: AudioStream = _streams.get(sfx_id, null)
	if s == null or _pool_3d.is_empty():
		return
	var p := _pool_3d[_idx_3d % _pool_3d.size()]
	_idx_3d += 1
	p.global_position = world_pos
	p.stream = s
	p.volume_db = vol_db
	p.max_distance = max_dist
	p.pitch_scale = clampf(pitch_base + randf_range(-pitch_jitter, pitch_jitter), 0.55, 1.85)
	p.play()

func get_loaded_count() -> int:
	return _streams.size()
