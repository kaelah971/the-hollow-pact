class_name HollowRescueManager
extends Node
## Dynamic Night Rescue & NPC Carry/Escort Manager (GDD Sections 4.2, 4.4, 7 & Milestone 4).
## Spawns `[!] HELP - RESCUE` distress events during Night raids, lets the player pick up & carry
## cornered NPCs to the Village Square or Trader's Post Safe Shelter, and flips permanent npc_saved flags.

signal rescue_started(npc_id: String, alert_text: String)
signal rescue_picked_up(npc_id: String, guide_text: String)
signal rescue_completed(npc_id: String, reward_text: String)

const SAFE_ZONES := [
	{"name": "Village Square Safe Zone", "pos": Vector3(0.0, 0.05, 8.0), "radius": 7.5},
	{"name": "Trader's Post Safe Perimeter", "pos": Vector3(-42.0, 0.05, 26.0), "radius": 8.5},
]
const RESCUE_REWARD := 35

const RESCUE_SCENARIOS := [
	{
		"npc_id": "npc_villager_01",
		"flag": "villager_01_saved",
		"pos": Vector3(-10.5, 0.05, 16.5),
		"monster_kind": "zombie",
		"zone_hint": "outer Deserted Village",
		"requires_flag": "",
	},
	{
		"npc_id": "npc_hunter",
		"flag": "hunter_rescued",
		"pos": Vector3(54.0, 0.05, -14.0),
		"monster_kind": "werewolf",
		"zone_hint": "Deep Woods bush track",
		"requires_flag": "mq2_completed",
	},
	{
		"npc_id": "npc_villager_02",
		"flag": "villager_02_saved",
		"pos": Vector3(11.0, 0.05, -2.0),
		"monster_kind": "zombie",
		"zone_hint": "east Village lane",
		"requires_flag": "villager_01_saved",
	},
	{
		"npc_id": "npc_villager_03",
		"flag": "villager_03_saved",
		"pos": Vector3(-11.5, 0.05, -4.0),
		"monster_kind": "zombie",
		"zone_hint": "north-west Village lane",
		"requires_flag": "villager_01_saved",
	},
]

var active_scenario: Dictionary = {}
var active_npc: HollowNPC = null
var carrying_npc: HollowNPC = null
var active_raiders: Array = []

var _world: HollowWorldBuilder
var _player: HollowPlayer
var _roster: HollowNPCRoster
var _spawner: HollowMonsterSpawner
var _beacons: Array = []

func setup(world: HollowWorldBuilder, player: HollowPlayer, roster: HollowNPCRoster, spawner: HollowMonsterSpawner) -> void:
	_world = world
	_player = player
	_roster = roster
	_spawner = spawner
	_build_safe_beacons()

func _build_safe_beacons() -> void:
	for sz in SAFE_ZONES:
		var holder := Node3D.new()
		holder.name = "SafeShelterBeacon"
		holder.position = sz["pos"]
		holder.visible = false
		_world.add_child(holder)

		var vm := Node3D.new()
		vm.name = "VisualMesh"
		holder.add_child(vm)

		var ring := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 2.6
		cm.height = 0.25
		ring.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.16, 0.85, 0.36, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(0.16, 0.90, 0.40)
		mat.emission_energy_multiplier = 1.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = mat
		vm.add_child(ring)

		Interactable.create_floating_label(vm, "SAFE SHELTER — BRING NPC HERE", Vector3(0.0, 3.6, 0.0), Color(0.45, 1.0, 0.58), 0.011)
		_beacons.append(holder)

func _set_beacons_visible(vis: bool) -> void:
	for b in _beacons:
		(b as Node3D).visible = vis

func trigger_next_rescue(force_npc_id: String = "") -> Dictionary:
	if active_npc != null or HollowWorldState.world_transformed:
		return {"ok": false, "message": "A rescue event is already active."}

	var chosen: Dictionary = {}
	for sc in RESCUE_SCENARIOS:
		var nid := String(sc["npc_id"])
		if not force_npc_id.is_empty() and nid != force_npc_id:
			continue
		if bool(HollowWorldState.npc_saved_flags.get(nid, false)):
			continue
		var req := String(sc["requires_flag"])
		if force_npc_id.is_empty() and not req.is_empty() and not HollowWorldState.has_flag(req):
			continue
		chosen = sc
		break

	if chosen.is_empty():
		return {"ok": false, "message": "No pending NPC rescues."}

	var npc: HollowNPC = _roster.get_npc(String(chosen["npc_id"]))
	if npc == null:
		return {"ok": false, "message": "NPC not found."}

	active_scenario = chosen
	active_npc = npc
	npc.global_position = chosen["pos"]
	npc.set_distress_mode(true)

	active_raiders = _spawner.spawn_rescue_raiders(String(chosen["monster_kind"]), chosen["pos"], 2)
	var alert := "[!] HELP - RESCUE: %s is cornered by %ss in the %s!" % [
		npc.npc_name,
		String(chosen["monster_kind"]).capitalize(),
		String(chosen["zone_hint"]),
	]
	rescue_started.emit(npc.npc_id, alert)
	return {"ok": true, "npc_id": npc.npc_id, "alert": alert}

func begin_carrying(npc: HollowNPC) -> Dictionary:
	if npc == null or npc != active_npc:
		return {"ok": false, "message": ""}
	carrying_npc = npc
	npc.is_being_carried = true
	npc.interaction_enabled = false
	npc.set_focused(false)
	_player.carrying_node = npc
	_set_beacons_visible(true)

	var guide := "Carrying %s! Bring them to the Village Square or Trader's Post Safe Shelter!" % npc.npc_name
	rescue_picked_up.emit(npc.npc_id, guide)
	return {"ok": true, "carrying": npc.npc_id, "message": guide}

func _physics_process(_delta: float) -> void:
	if carrying_npc == null or _player == null:
		return
	# Carry NPC smoothly alongside player's shoulder
	var right := _player.global_transform.basis.x
	carrying_npc.global_position = _player.global_position + right * 0.75 + Vector3(0.0, 0.35, 0.0)

	# Check if player reached any Safe Shelter zone
	for sz in SAFE_ZONES:
		var c: Vector3 = sz["pos"]
		var r: float = float(sz["radius"])
		var d := Vector2(_player.global_position.x - c.x, _player.global_position.z - c.z).length()
		if d <= r:
			complete_rescue()
			return

func complete_rescue() -> Dictionary:
	if carrying_npc == null or active_scenario.is_empty():
		return {"ok": false, "message": ""}

	var npc := carrying_npc
	var nid := npc.npc_id
	var flag_name := String(active_scenario["flag"])

	carrying_npc = null
	active_npc = null
	active_scenario = {}
	_player.carrying_node = null
	_set_beacons_visible(false)

	npc.is_being_carried = false
	npc.interaction_enabled = true
	npc.set_distress_mode(false)
	npc.global_position = npc.safe_home_pos

	# Permanent saved flags + reward + shop discount (GDD Section 4.3 & 4.4)
	HollowWorldState.npc_saved_flags[nid] = true
	HollowWorldState.set_flag(flag_name, true)
	HollowWorldState.add_money(RESCUE_REWARD)
	HollowWorldState.price_multiplier = maxf(0.75, HollowWorldState.price_multiplier - 0.05)

	# Clear lingering rescue raiders
	for r in active_raiders:
		if is_instance_valid(r):
			var mon: HollowMonster = r
			mon.force_active = false
			mon.is_dead = true
			mon._sync_active_visibility()
	active_raiders.clear()

	var msg := "Rescued %s! +$%d & permanent 5%% shop discount. Speak with %s for their clue!" % [npc.npc_name, RESCUE_REWARD, npc.npc_name]
	rescue_completed.emit(nid, msg)
	return {"ok": true, "saved": nid, "flag": flag_name, "message": msg}

func get_alert_banner_text() -> String:
	if carrying_npc != null:
		return "CARRYING %s — Bring to green SAFE SHELTER (Village Square or Trader's Post)!" % carrying_npc.npc_name.to_upper()
	if active_npc != null and not active_scenario.is_empty():
		return "[!] DISTRESS: %s needs rescue in the %s!" % [active_npc.npc_name.to_upper(), String(active_scenario["zone_hint"])]
	return ""
