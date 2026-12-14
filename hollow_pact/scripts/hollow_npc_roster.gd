class_name HollowNPCRoster
extends Node
## Spawns the complete "Every NPC Matters" cast (GDD Section 7) across the 6 connected zones,
## with verified Day waypoint routines and indoor Night shelter coordinates.

var npcs: Dictionary = {}  # npc_id -> HollowNPC

func spawn_all(world: HollowWorldBuilder) -> void:
	npcs.clear()

	# 1. The Trader (Guide & Shopkeeper) — Trader's Post
	_spawn(world, "npc_trader", "The Trader", "Guide & Shop", [
		Vector3(-39.0, 0.0, 22.0),
		Vector3(-37.2, 0.0, 22.5),
	], Vector3(-51.8, 0.12, 30.2))

	# 2. Boat Fisherman — Swamp East Dock by day, Villager House A by night
	_spawn(world, "npc_fisherman", "Boat Fisherman", "Swamp Angler", [
		Vector3(-54.8, 0.22, -19.0),
		Vector3(-51.5, 0.22, -19.2),
	], Vector3(-18.2, 0.12, 4.8))

	# 3. Swamp Island Merchant — Swamp Island House Front Shop -> Locked Back Room at night
	_spawn(world, "npc_island_merch", "Island Merchant", "Island Shop", [
		Vector3(-99.0, 0.27, -52.0),
	], Vector3(-102.4, 0.27, -52.0))

	# 4. Tavern Keeper — Inside Village Tavern Day & Night
	_spawn(world, "npc_tavern", "Tavern Keeper", "Village Tavern", [
		Vector3(19.6, 0.12, 8.0),
	], Vector3(19.6, 0.12, 8.0))

	# 5. Veteran Woods Hunter — Deep Woods Hunter's Camp
	_spawn(world, "npc_hunter", "Woods Hunter", "Deep Woods", [
		Vector3(66.8, 0.0, -16.2),
		Vector3(70.5, 0.0, -20.5),
	], Vector3(62.2, 0.0, -17.4))

	# 6. Overlooked Elderly Villager — Elder's House Porch -> Indoors at night
	_spawn(world, "npc_elder", "Elderly Villager", "Outer Porch", [
		Vector3(-12.4, 0.12, 26.0),
	], Vector3(-17.8, 0.12, 26.2))

	# 7-10. Village Residents (4 NPCs patrolling Square by day, indoors by night)
	_spawn(world, "npc_villager_01", "Mara", "Villager", [
		Vector3(-5.0, 0.04, 13.0),
		Vector3(4.5, 0.04, 4.5),
		Vector3(-4.0, 0.04, 3.0),
	], Vector3(-17.2, 0.12, 3.0))

	_spawn(world, "npc_villager_02", "Tomas", "Villager", [
		Vector3(6.0, 0.04, 10.5),
		Vector3(-5.5, 0.04, 2.0),
	], Vector3(18.0, 0.12, -10.2))

	_spawn(world, "npc_villager_03", "Bram", "Villager", [
		Vector3(-2.8, 0.04, -3.5),
		Vector3(4.2, 0.04, -9.5),
	], Vector3(16.2, 0.12, 6.2))

	_spawn(world, "npc_villager_04", "Nora", "Villager", [
		Vector3(-8.5, 0.04, 16.5),
		Vector3(-21.0, 0.04, 18.0),
	], Vector3(17.2, 0.12, -8.8))

func _spawn(world: HollowWorldBuilder, id: String, nm: String, role: String, day_wps: Array, night_pt: Vector3) -> HollowNPC:
	var npc := HollowNPC.new()
	npc.name = "NPC_" + id
	npc.interaction_id = "talk_" + id
	npc.npc_id = id
	npc.npc_name = nm
	npc.npc_role = role
	npc.day_waypoints = day_wps
	npc.night_pos = night_pt
	npc.safe_home_pos = night_pt
	npc.position = day_wps[0]
	world.add_child(npc)
	npcs[id] = npc
	return npc

func get_npc(id: String) -> HollowNPC:
	return npcs.get(id, null)

func sync_story_states() -> void:
	# React to MQ3 Town Fallout (Island Merchant turns hostile/refuses trade)
	var merch: HollowNPC = get_npc("npc_island_merch")
	if merch != null:
		merch.set_hostile_mode(HollowWorldState.has_flag("smuggling_exposed") or HollowWorldState.has_flag("town_fallout"))
	if HollowWorldState.world_transformed:
		for id in npcs:
			var n: HollowNPC = npcs[id]
			n.set_distress_mode(false)
			n.set_hostile_mode(false)
			n.set_celebrating(true)
