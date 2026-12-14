class_name HollowShiftJobs
extends Node
## Manages Village Delivery Shifts and Tavern Bar Shifts (GDD Section 4.3).
## Spawns interactable shift starters and target drop/serve points with isolated VisualMesh children.

signal shift_updated(message: String)
signal shift_completed(job_kind: String, reward: int, message: String)

const DELIVERY_PAY := 28
const TAVERN_PAY := 32
const TAVERN_RUMORS := [
	"Tavern Gossip: 'The Fisherman pulled a glowing relic out of the swamp years ago and hid it.'",
	"Tavern Gossip: 'Strange boats visit the Swamp Island House after midnight...'",
	"Tavern Gossip: 'The Veteran Hunter made a deal in the Deep Woods to keep his family alive.'",
	"Tavern Gossip: 'Ask the elderly villager on the outer porch about the Trader's past.'",
]

var active_kind: String = ""   # "", "delivery", "tavern"
var delivery_target_index: int = -1
var tavern_tables_left: int = 0

var _delivery_points: Array = []   # Array[Dictionary{"label": String, "node": Interactable}]
var _tavern_points: Array = []     # Array[Interactable]
var _rumor_idx: int = 0

## Helper Interactable subclass for starting or completing shift tasks cleanly via [E].
class ShiftTrigger extends Interactable:
	var trigger_callback: Callable
	var prompt_override: String = ""

	func get_prompt(_actor: Node) -> String:
		if not prompt_override.is_empty():
			return prompt_override
		return "[E] %s %s" % [action_verb, display_name]

	func _on_interact(actor: Node) -> Dictionary:
		if trigger_callback.is_valid():
			return trigger_callback.call(self, actor)
		return {"ok": true, "message": ""}

func setup_in_world(world: HollowWorldBuilder) -> void:
	# 1. Village Delivery Job Starter (at Trader's Post beside Job Board)
	var delivery_starter := ShiftTrigger.new()
	delivery_starter.name = "ShiftStarter_VillageDelivery"
	delivery_starter.interaction_id = "shift_start_delivery"
	delivery_starter.display_name = "Village Delivery Shift (+$%d)" % DELIVERY_PAY
	delivery_starter.action_verb = "Start"
	delivery_starter.interact_range = 3.5
	delivery_starter.position = Vector3(-34.2, 0.0, 22.0)
	delivery_starter.trigger_callback = func(_t, _a): return start_delivery_shift()
	world.add_child(delivery_starter)
	var dbox := BoxMesh.new()
	dbox.size = Vector3(0.75, 0.75, 0.75)
	delivery_starter.setup_greybox_visual(dbox, Color(0.84, 0.64, 0.22), "[E] Delivery Shift (+$%d)" % DELIVERY_PAY, 1.45, Vector3(0.0, 0.375, 0.0), true)

	# Delivery Drop Targets at Village Houses
	var drop_defs := [
		{"name": "Villager House A", "pos": Vector3(-13.2, 0.0, 4.0)},
		{"name": "Villager House B", "pos": Vector3(13.2, 0.0, -10.0)},
		{"name": "Elder's House Porch", "pos": Vector3(-11.8, 0.12, 26.0)},
		{"name": "Village Tavern Entrance", "pos": Vector3(11.6, 0.0, 8.0)},
	]
	for i in drop_defs.size():
		var dd: Dictionary = drop_defs[i]
		var idx := i
		var trig := ShiftTrigger.new()
		trig.name = "DeliveryDrop_%d" % idx
		trig.interaction_id = "delivery_drop_%d" % idx
		trig.display_name = "Parcel to %s" % dd["name"]
		trig.action_verb = "Deliver"
		trig.interact_range = 3.6
		trig.position = dd["pos"]
		trig.interaction_enabled = false
		trig.visible = false
		trig.trigger_callback = func(_t, _a): return complete_delivery_drop(idx)
		world.add_child(trig)
		var pm := BoxMesh.new()
		pm.size = Vector3(0.7, 0.7, 0.7)
		trig.setup_greybox_visual(pm, Color(0.95, 0.80, 0.12), "[E] DELIVER PARCEL HERE", 1.6, Vector3(0.0, 0.35, 0.0), true)
		_delivery_points.append({"label": dd["name"], "node": trig})

	# 2. Tavern Bar Shift Starter & Serving Tables inside Village Tavern
	var tavern: HollowHouse = world.houses.get("village_tavern", null)
	if tavern != null:
		var tav_starter := ShiftTrigger.new()
		tav_starter.name = "ShiftStarter_TavernBar"
		tav_starter.interaction_id = "shift_start_tavern"
		tav_starter.display_name = "Tavern Shift (+$%d)" % TAVERN_PAY
		tav_starter.action_verb = "Work"
		tav_starter.interact_range = 3.5
		tav_starter.position = Vector3(-0.2, 1.12, -2.8)
		tav_starter.trigger_callback = func(_t, _a): return start_tavern_shift()
		tavern.add_child(tav_starter)
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.55, 0.42, 0.45)
		tav_starter.setup_greybox_visual(tbox, Color(0.82, 0.56, 0.18), "[E] Work Tavern Shift (+$%d)" % TAVERN_PAY, 0.95, Vector3(0.0, 0.21, 0.0), true)

		var serve_offsets := [
			Vector3(-2.6, 0.90, 1.0),
			Vector3(2.6, 0.90, 1.4),
		]
		for j in serve_offsets.size():
			var t_idx := j
			var st := ShiftTrigger.new()
			st.name = "TavernServe_%d" % t_idx
			st.interaction_id = "tavern_serve_%d" % t_idx
			st.display_name = "Drink to Table %d" % (t_idx + 1)
			st.action_verb = "Serve"
			st.interact_range = 3.2
			st.position = serve_offsets[j]
			st.interaction_enabled = false
			st.visible = false
			st.trigger_callback = func(_t, _a): return serve_tavern_table(t_idx)
			tavern.add_child(st)
			var cm := CylinderMesh.new()
			cm.top_radius = 0.22
			cm.bottom_radius = 0.22
			cm.height = 0.42
			st.setup_greybox_visual(cm, Color(0.95, 0.78, 0.16), "[E] SERVE DRINK", 0.95, Vector3(0.0, 0.21, 0.0), true)
			_tavern_points.append(st)

func start_delivery_shift() -> Dictionary:
	if active_kind == "delivery":
		var tgt_name := String(_delivery_points[delivery_target_index]["label"])
		return {"ok": false, "message": "Delivery already active: bring parcel to %s." % tgt_name}
	if active_kind == "tavern":
		return {"ok": false, "message": "Finish your Tavern Shift first."}

	active_kind = "delivery"
	delivery_target_index = (HollowWorldState.shifts_completed_count) % _delivery_points.size()
	for i in _delivery_points.size():
		var trig: Interactable = _delivery_points[i]["node"]
		var is_target := (i == delivery_target_index)
		trig.visible = is_target
		trig.interaction_enabled = is_target

	var dest := String(_delivery_points[delivery_target_index]["label"])
	HollowWorldState.active_job_title = "Village Delivery Shift"
	HollowWorldState.active_job_hint = "Deliver parcel to %s (+$%d)" % [dest, DELIVERY_PAY]
	var msg := "Started Delivery Shift: Bring parcel to %s (+$%d)." % [dest, DELIVERY_PAY]
	shift_updated.emit(msg)
	return {"ok": true, "started_shift": "delivery", "target": dest, "message": msg}

func complete_delivery_drop(idx: int) -> Dictionary:
	if active_kind != "delivery" or idx != delivery_target_index:
		return {"ok": false, "message": "No delivery needed here."}
	var trig: Interactable = _delivery_points[idx]["node"]
	trig.visible = false
	trig.interaction_enabled = false
	trig.set_focused(false)

	active_kind = ""
	delivery_target_index = -1
	HollowWorldState.active_job_title = ""
	HollowWorldState.active_job_hint = ""
	HollowWorldState.add_money(DELIVERY_PAY)
	HollowWorldState.shifts_completed_count += 1
	HollowWorldState.set_flag("completed_delivery_shift", true)
	HollowWorldState.advance_time(0.5)
	HollowWorldState.fatigue = minf(100.0, HollowWorldState.fatigue + 6.0)

	var msg := "Delivery complete! Earned +$%d (Balance: $%d)." % [DELIVERY_PAY, HollowWorldState.money]
	shift_completed.emit("delivery", DELIVERY_PAY, msg)
	return {"ok": true, "completed_shift": "delivery", "reward": DELIVERY_PAY, "message": msg}

func start_tavern_shift() -> Dictionary:
	if active_kind == "tavern":
		return {"ok": false, "message": "Tavern Shift active: serve %d more table(s)." % tavern_tables_left}
	if active_kind == "delivery":
		return {"ok": false, "message": "Finish your Village Delivery first."}

	active_kind = "tavern"
	tavern_tables_left = _tavern_points.size()
	for trig in _tavern_points:
		trig.visible = true
		trig.interaction_enabled = true

	HollowWorldState.active_job_title = "Tavern Bar Shift"
	HollowWorldState.active_job_hint = "Serve drinks to %d tables (+$%d)" % [tavern_tables_left, TAVERN_PAY]
	var msg := "Started Tavern Shift! Serve drinks to both tavern tables (+$%d)." % TAVERN_PAY
	shift_updated.emit(msg)
	return {"ok": true, "started_shift": "tavern", "message": msg}

func serve_tavern_table(idx: int) -> Dictionary:
	if active_kind != "tavern" or idx < 0 or idx >= _tavern_points.size():
		return {"ok": false, "message": ""}
	var trig: Interactable = _tavern_points[idx]
	if not trig.interaction_enabled:
		return {"ok": false, "message": ""}
	trig.visible = false
	trig.interaction_enabled = false
	trig.set_focused(false)
	tavern_tables_left = maxi(0, tavern_tables_left - 1)

	if tavern_tables_left > 0:
		HollowWorldState.active_job_hint = "Serve drinks to %d more table(s)" % tavern_tables_left
		var mid_msg := "Served Table %d! %d table remaining." % [idx + 1, tavern_tables_left]
		shift_updated.emit(mid_msg)
		return {"ok": true, "message": mid_msg}

	active_kind = ""
	HollowWorldState.active_job_title = ""
	HollowWorldState.active_job_hint = ""
	HollowWorldState.add_money(TAVERN_PAY)
	HollowWorldState.shifts_completed_count += 1
	HollowWorldState.set_flag("completed_tavern_shift", true)
	HollowWorldState.advance_time(0.75)
	HollowWorldState.fatigue = minf(100.0, HollowWorldState.fatigue + 8.0)

	var rumor: String = TAVERN_RUMORS[_rumor_idx % TAVERN_RUMORS.size()]
	_rumor_idx += 1
	var msg := "Tavern Shift complete! +$%d. %s" % [TAVERN_PAY, rumor]
	shift_completed.emit("tavern", TAVERN_PAY, msg)
	return {"ok": true, "completed_shift": "tavern", "reward": TAVERN_PAY, "message": msg}

func get_delivery_point(idx: int) -> Interactable:
	if idx >= 0 and idx < _delivery_points.size():
		return _delivery_points[idx]["node"]
	return null

func get_tavern_points() -> Array:
	return _tavern_points
