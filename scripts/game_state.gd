class_name GameState
extends RefCounted
## Progress that outlives a scene (area, time of day, relic, intro, unlocks, per-area respawn lantern) and the
## save file in user:// (IndexedDB on the web). All state is static, so it survives scene changes without an autoload.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 5
const AREAS := {
	"forest": {"scene": "res://scenes/main.tscn", "title": "The Forest"},
	"ruins": {"scene": "res://scenes/ruins.tscn", "title": "The Ruins"},
	"keep": {"scene": "res://scenes/keep.tscn", "title": "The Keep"},
}

static var area := "forest"
static var time := 30.0                  # seconds into the 12-minute cycle (a new game wakes at dawn)
static var day := 1                     # days survived (the moon is full every third night)
static var relic_held := false            # carrying a relic right now (mirrors relics_held)
static var relics_held: Array = []        # site ids she is carrying (the tower relic, the drowned relic, ...)
static var relics_returned: Array = []    # site ids already carried back to the altar
static var relic_stolen := ""            # site id a thief is running off with right now (not saved: it returns to its site on reload)
static var intro_done := false
static var deaths := 0
static var won := false
static var unlocked: Array = ["forest", "ruins", "keep"]
static var respawn := {"forest": -1, "ruins": -1}   # lantern index per area, -1 = area entrance
static var arrival := ""
static var t_begin := 0                 # ticks when the player pressed Begin (load-time measurement)
static var saving_disabled := false     # test hook
# survival (v3)
static var inventory: Array = fresh_inventory()       # SLOTS entries: {"id": String, "n": int} or null
static var hand := "knife"               # item in hand
static var health := 100.0
static var hunger := 100.0               # 100 = full
static var campfires: Array = []         # forest campfires: {"x", "z", "fuel", "lit"}
# tools and the world (v4)
static var coins := 0
static var looted: Array = []            # ids of searched chests / bodies ("forest:chest:2")
static var tent := {}                    # {"area", "x", "z", "yaw"} or empty: the one pitched tent (also a respawn point)
static var respawn_tent := false         # the last rest was in the tent: knock-downs wake her there

static func fresh_inventory() -> Array:
	var inv: Array = []
	inv.resize(Items.SLOTS)
	inv[0] = {"id": "knife", "n": 1}
	# everyone carries the map; it is part of her kit, not something to find
	inv[1] = {"id": "map", "n": 1}
	return inv

static func reset() -> void:
	area = "forest"; time = 30.0; day = 1; relic_held = false; relics_held = []; relics_returned = []; relic_stolen = ""
	intro_done = false; deaths = 0; won = false
	unlocked = ["forest", "ruins", "keep"]; respawn = {"forest": -1, "ruins": -1, "keep": -1}
	inventory = fresh_inventory(); hand = "knife"; health = 100.0; hunger = 100.0; campfires = []
	coins = 0; looted = []; tent = {}; respawn_tent = false

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func save() -> void:
	if won or saving_disabled: return
	var data := {"version": SAVE_VERSION, "area": area, "time": time, "day": day, "relic": relic_held, "intro_done": intro_done,
		"deaths": deaths, "unlocked": unlocked, "respawn": respawn,
		"relics_held": relics_held, "relics_returned": relics_returned,
		"inventory": inventory, "hand": hand, "health": health, "hunger": hunger, "campfires": campfires,
		"coins": coins, "looted": looted, "tent": tent, "respawn_tent": respawn_tent, "saved_at": Time.get_unix_time_from_system()}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

## Loads the save if present; returns true when progress was restored. Migrates the v1 (forest-only) format.
static func load_save() -> bool:
	if not has_save(): return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY: return false
	var d: Dictionary = parsed
	reset()
	time = float(d.get("time", time))
	day = int(d.get("day", 1))
	deaths = int(d.get("deaths", 0))
	if int(d.get("version", 1)) < 2:
		respawn["forest"] = int(d.get("lantern", -1))
		intro_done = true
	else:
		area = String(d.get("area", "forest"))
		if not AREAS.has(area): area = "forest"
		relic_held = bool(d.get("relic", false))
		intro_done = bool(d.get("intro_done", false))
		unlocked = d.get("unlocked", unlocked)
		var r: Dictionary = d.get("respawn", {})
		for k in r: respawn[k] = int(r[k])
	if d.has("inventory"):   # v3 survival
		var inv: Array = d["inventory"]
		inventory = fresh_inventory()
		inventory[0] = null
		for i in mini(inv.size(), Items.SLOTS):
			if typeof(inv[i]) == TYPE_DICTIONARY and Items.DEFS.has(String(inv[i].get("id", ""))):
				inventory[i] = {"id": String(inv[i]["id"]), "n": int(inv[i].get("n", 1))}
		hand = String(d.get("hand", "knife"))
		health = float(d.get("health", 100.0)); hunger = float(d.get("hunger", 100.0))
		campfires = d.get("campfires", [])
	relics_held = d.get("relics_held", [])
	relics_returned = d.get("relics_returned", [])
	# a v4 (or older) save only knew "relic held": that was the tower relic
	if relic_held and relics_held.is_empty(): relics_held = ["tower"]
	relic_held = not relics_held.is_empty()
	coins = int(d.get("coins", 0))
	looted = d.get("looted", [])
	tent = d.get("tent", {})
	respawn_tent = bool(d.get("respawn_tent", false)) and not tent.is_empty()
	print("[save] loaded: area=%s lantern=%d time=%.0f relic=%s deaths=%d health=%.0f hunger=%.0f items=%s fires=%d coins=%d tent=%s" % [area, respawn.get(area, -1), time, relic_held, deaths, health, hunger, Inventory.summary(), campfires.size(), coins, not tent.is_empty()])
	return true

static func clear() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

static func new_game() -> void:
	clear()
	reset()
	arrival = "new"
	(Engine.get_main_loop() as SceneTree).change_scene_to_file(AREAS["forest"]["scene"])

## Change area: the new scene places the player at that area's entrance.
static func travel_to(target: String) -> void:
	area = target
	respawn[target] = -1
	arrival = "travel"
	save()
	(Engine.get_main_loop() as SceneTree).change_scene_to_file(AREAS[target]["scene"])
