class_name HollowQuestManager
extends Node
## Level 1-5 City Defense Expedition Quest Manager (GDD v2.0).
## Completely replaces the legacy cursed-village quest list with the 5 distinct biome expeditions:
##   Level 1 — Shadow Fern Trail (Dark Forest + Wagon Ambush + Alpha Pack Beast)
##   Level 2 — Flooded River Fields (Raised River Fields & Stone Ruins + Drowned Warden)
##   Level 3 — Moonlit Timberline (Misty Pine Ridges & Hunter Camps + Bloodfang Lycan)
##   Level 4 — Sunken Blood Marsh (Foggy Island Ruins & Crimson Altars + Swamp Sovereign)
##   Level 5 — Rocky Boss Basin (Sun-Baked Canyon Arena + Elder Dragon / Apex Behemoth)

signal quest_unlocked(quest_id: String, title: String)
signal quest_completed(quest_id: String, title: String)
signal quests_changed()

enum Status { LOCKED, ACTIVE, COMPLETED }

var quest_defs: Array[Dictionary] = []
var statuses: Dictionary = {} # quest_id -> Status

func _ready() -> void:
	_define_quests()
	evaluate(false)

func _define_quests() -> void:
	quest_defs = [
		{
			"quest_id": "L1_SHADOW_FERN",
			"level": 1,
			"title": "Level 1: Shadow Fern Trail",
			"type": "EXPEDITION",
			"summary": "Venture into the dark gnarled woods, slay Barkhounds, Stray Zombies & Forest Boars, rescue the ambushed Supply Wagon, and defeat the Alpha Pack Beast.",
			"unlock_flags": [],
			"objectives": [
				{"label": "Slay Shadow Fern Monsters (Quota)", "flag": "l1_kills_done"},
				{"label": "Rescue & Escort the Stranded Supply Wagon", "flag": "l1_wagon_done"},
				{"label": "Defeat Boss: Alpha Pack Beast", "flag": "l1_boss_done"},
			],
		},
		{
			"quest_id": "L2_FLOODED_FIELDS",
			"level": 2,
			"title": "Level 2: Flooded River Fields",
			"type": "EXPEDITION",
			"summary": "Fight across raised grassy & muddy fields sitting atop the flooded river and broken stone ruins against Drowned Ferrymen, Drowned Brutes, and the Drowned Warden.",
			"unlock_flags": [],
			"objectives": [
				{"label": "Slay Flooded River Field Monsters (Quota)", "flag": "l2_kills_done"},
				{"label": "Defeat Boss: Drowned Warden", "flag": "l2_boss_done"},
			],
		},
		{
			"quest_id": "L3_MOONLIT_TIMBERLINE",
			"level": 3,
			"title": "Level 3: Moonlit Timberline",
			"type": "EXPEDITION",
			"summary": "Hunt Werewolves, Dire Wolves & Night Stalkers through misty pine ridges and ruined hunter camps, then bring down the Bloodfang Lycan.",
			"unlock_flags": [],
			"objectives": [
				{"label": "Slay Moonlit Timberline Monsters (Quota)", "flag": "l3_kills_done"},
				{"label": "Defeat Boss: Bloodfang Lycan", "flag": "l3_boss_done"},
			],
		},
		{
			"quest_id": "L4_SUNKEN_MARSH",
			"level": 4,
			"title": "Level 4: Sunken Blood Marsh",
			"type": "EXPEDITION",
			"summary": "Cross foggy cypress ruins, sunken bridges, and crimson altars to vanquish teleporting Vampires, Marsh Zombies, Blood Brutes, and the Swamp Sovereign.",
			"unlock_flags": [],
			"objectives": [
				{"label": "Slay Sunken Blood Marsh Monsters (Quota)", "flag": "l4_kills_done"},
				{"label": "Defeat Boss: Swamp Sovereign", "flag": "l4_boss_done"},
			],
		},
		{
			"quest_id": "L5_ROCKY_BASIN",
			"level": 5,
			"title": "Level 5: Rocky Boss Basin",
			"type": "FINALE",
			"summary": "Enter the sun-baked canyon arena ringed by giant monoliths and ancient archways. Break the Elite Guard Packs and slay the Elder Dragon / Apex Behemoth.",
			"unlock_flags": [],
			"objectives": [
				{"label": "Defeat Elite Guard Packs & Armored Brutes", "flag": "l5_kills_done"},
				{"label": "Defeat Final Boss: Elder Dragon / Apex Behemoth", "flag": "l5_boss_done"},
			],
		},
	]
	statuses.clear()
	for q in quest_defs:
		statuses[q["quest_id"]] = Status.ACTIVE

func is_objective_done(obj: Dictionary) -> bool:
	var f := String(obj.get("flag", ""))
	return not f.is_empty() and HollowWorldState.has_flag(f)

func evaluate(notify: bool = true) -> void:
	var changed := false
	for q in quest_defs:
		var qid := String(q["quest_id"])
		var prev: int = int(statuses.get(qid, Status.ACTIVE))
		var all_done := true
		for o in q["objectives"]:
			if not is_objective_done(o):
				all_done = false
				break
		var next := Status.COMPLETED if all_done else Status.ACTIVE
		if next != prev:
			statuses[qid] = next
			changed = true
			if notify and next == Status.COMPLETED:
				quest_completed.emit(qid, String(q["title"]))
				HollowWorldState.set_flag(qid.to_lower() + "_complete", true)
	if changed:
		quests_changed.emit()

func get_status(quest_id: String) -> int:
	return int(statuses.get(quest_id, Status.ACTIVE))

func get_active_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in quest_defs:
		if get_status(q["quest_id"]) == Status.ACTIVE:
			out.append(q)
	return out

func get_completed_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in quest_defs:
		if get_status(q["quest_id"]) == Status.COMPLETED:
			out.append(q)
	return out

func get_hud_objective_summary() -> String:
	for q in quest_defs:
		var qid := String(q["quest_id"])
		if get_status(qid) == Status.ACTIVE:
			for o in q["objectives"]:
				if not is_objective_done(o):
					return "%s -> %s" % [String(q["title"]), String(o["label"])]
	return "All 5 City Defense Expeditions Complete! The Revived City stands victorious!"
