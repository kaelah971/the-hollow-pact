class_name HollowFishing
extends Node
## Swamp Fishing timing-bar minigame (GDD Section 4.3).
## Works from Swamp Docks (via InteractableFishingSpot) and directly from Swamp Boats.

signal fishing_started()
signal fishing_updated(cursor: float, band_lo: float, band_hi: float)
signal fishing_ended(success: bool, item_id: String, message: String)

const BAND_LO := 0.36
const BAND_HI := 0.64
const SWEEP_SPEED := 1.35

var active: bool = false
var cursor: float = 0.0
var _dir: float = 1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func start_fishing() -> bool:
	if active:
		return false
	active = true
	cursor = 0.05
	_dir = 1.0
	fishing_started.emit()
	fishing_updated.emit(cursor, BAND_LO, BAND_HI)
	return true

func cancel_fishing() -> void:
	if not active:
		return
	active = false
	fishing_ended.emit(false, "", "Reeled line back in.")

func _physics_process(delta: float) -> void:
	if not active:
		return
	cursor += _dir * SWEEP_SPEED * delta
	if cursor >= 1.0:
		cursor = 1.0
		_dir = -1.0
	elif cursor <= 0.0:
		cursor = 0.0
		_dir = 1.0
	fishing_updated.emit(cursor, BAND_LO, BAND_HI)

func attempt_catch() -> Dictionary:
	if not active:
		return {"ok": false, "message": ""}
	active = false
	var hit := cursor >= BAND_LO and cursor <= BAND_HI
	if hit:
		var item_id := "fish_catfish" if _rng.randf() < 0.32 else "fish_perch"
		HollowWorldState.add_item(item_id, 1)
		HollowWorldState.fish_caught_count += 1
		HollowWorldState.set_flag("caught_fish", true)
		HollowWorldState.advance_time(0.25)
		var msg := "Caught %s! (Total caught: %d)" % [HollowItems.item_name(item_id), HollowWorldState.fish_caught_count]
		fishing_ended.emit(true, item_id, msg)
		return {"ok": true, "caught": true, "item_id": item_id, "message": msg}
	else:
		var msg := "The fish slipped the hook! Try timing inside the green band."
		fishing_ended.emit(false, "", msg)
		return {"ok": false, "caught": false, "item_id": "", "message": msg}
