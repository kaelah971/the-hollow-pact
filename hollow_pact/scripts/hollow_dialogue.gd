class_name HollowDialogue
extends RefCounted
## Dynamic NPC dialogue generator & choice resolver for all 10 cast members (GDD Sections 5, 6, 7).
## Every dialogue reacts live to Quest Manager progression, world flags, and narrative U-turns.

static func build_dialogue(npc_id: String, qm: HollowQuestManager) -> Dictionary:
	match npc_id:
		"npc_trader":
			return _dialogue_trader(qm)
		"npc_fisherman":
			return _dialogue_fisherman(qm)
		"npc_island_merch":
			return _dialogue_island_merchant(qm)
		"npc_tavern":
			return _dialogue_tavern(qm)
		"npc_hunter":
			return _dialogue_hunter(qm)
		"npc_elder":
			return _dialogue_elder(qm)
		"npc_villager_01":
			return _dialogue_villager_01(qm)
		_:
			return _dialogue_generic_villager(npc_id, qm)

static func _dialogue_trader(qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("talked_to_trader", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "The fog is gone... Sunlight on the ridge again. Whatever it cost me, you actually did it. The valley lives."
		choices.append({"label": "Open Trader's Stall (Buy / Sell)", "action": "open_shop", "shop_id": "trader"})
	elif qm != null and qm.is_active("MQ4_ASHES_TO_BLOOM") and not HollowWorldState.has_flag("trader_confronted"):
		body = "Wait—you found those letters in the Elder's back room? Stop! If you place the final Relic, the pact keeping my sister alive in the mist dies with the curse. I only stalled you to buy more time!"
		choices.append({
			"label": "[Alliance] 'Help me clear the Dragon's ridge—we will save who we can.'",
			"action": "set_flags",
			"flags": ["trader_confronted", "trader_allied", "dragon_ridge_unlocked"],
			"toast": "The Trader agrees to guide you up the Dragon's ridge to Relic 3!",
		})
		choices.append({
			"label": "[Standoff] 'No more lies. Stand aside or lose everything.'",
			"action": "set_flags",
			"flags": ["trader_confronted", "dragon_ridge_unlocked"],
			"toast": "The Trader backs down and reveals the path to Relic 3 at the Dragon's Roost.",
		})
	elif HollowWorldState.has_flag("mq1_completed") and qm != null and qm.is_locked("MQ2_BLOOD_IN_THE_WATER"):
		body = "Easy now—you can't break a curse on an empty stomach. Work the swamp docks or village shifts, eat, sleep indoors, meet the survivors, and watch out for night raids before chasing Relics."
		choices.append({"label": "Open Trader's Stall (Buy / Sell)", "action": "open_shop", "shop_id": "trader"})
		choices.append({"label": "Start Village Delivery Shift (+$28)", "action": "start_delivery"})
	elif HollowWorldState.has_flag("curse_stage_2_active"):
		body = "Since you placed Relic 1, the woods beasts turned mean and supply caravans dried up. Prices are up 25%—upgrade your blade before heading into the Deep Woods or Swamp Island."
		choices.append({"label": "Open Trader's Stall (Buy / Sell)", "action": "open_shop", "shop_id": "trader"})
		choices.append({"label": "Start Village Delivery Shift (+$28)", "action": "start_delivery"})
	else:
		body = "Look at that mark on your wrist... You're the one the old legends promised. Three stolen Relic Ornaments belong on The Tower's pedestals north of here. First, hike the northern bush track and inspect the Tower pedestals—then earn your keep in this village."
		choices.append({"label": "Open Trader's Stall (Buy / Sell)", "action": "open_shop", "shop_id": "trader"})
		choices.append({"label": "Start Village Delivery Shift (+$28)", "action": "start_delivery"})

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_trader",
		"title": "The Trader",
		"role": "Guide & Shopkeeper",
		"status": "CONFRONTED" if HollowWorldState.has_flag("trader_confronted") else "GUIDE",
		"body": body,
		"choices": choices,
	}

static func _dialogue_fisherman(qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("met_fisherman", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "Clear water for the first time in twenty years! Fish are jumping everywhere."
	elif qm != null and qm.is_active("MQ2_BLOOD_IN_THE_WATER") and not HollowWorldState.has_flag("relic_1_recovered"):
		body = "You saw Mara's torn journal page, didn't you? Fine—keep your voice down! I pulled that golden Relic out of the marsh years ago, and vampires started hunting my dock every dusk. Take it off my hands, just watch the swamp water!"
		choices.append({
			"label": "[Confront] Take Relic Ornament 1 from the Fisherman",
			"action": "give_relic_1",
		})
	elif HollowWorldState.has_flag("relic_1_recovered"):
		body = "The vampires knew the moment you took Relic 1. Hurry and place it on Pedestal 1 at The Tower before night falls!"
	else:
		body = "Take a boat out from the East Dock if you're brave enough. The swamp water holds perch and catfish—just stay clear of the shadows after dusk. Vampires don't respect fishermen."

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_fisherman",
		"title": "Boat Fisherman",
		"role": "Swamp Angler",
		"status": "ALLY" if HollowWorldState.has_flag("relic_1_recovered") else "NERVOUS",
		"body": body,
		"choices": choices,
	}

static func _dialogue_island_merchant(_qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("met_island_merch", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "I was wrong to deal with the monsters. Now that the curse is broken, I'll serve honest food again."
		choices.append({"label": "Open Island Shop (Meat & Drinks)", "action": "open_shop", "shop_id": "island"})
	elif HollowWorldState.has_flag("smuggling_exposed") or HollowWorldState.has_flag("town_fallout"):
		body = "You broke into my back room and read my ledger?! Get out of my shop! Some of us survived this curse by making deals with what hunts the dark—I won't sell you a single scrap!"
	else:
		body = "Welcome to the Swamp Island House! Best cooked meat and rare swamp brew in the valley. Pay no mind to the bolted back room—private storage only."
		choices.append({"label": "Open Island Shop (Meat & Rare Drinks)", "action": "open_shop", "shop_id": "island"})

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_island_merch",
		"title": "Swamp Island Merchant",
		"role": "Island Shopkeeper",
		"status": "HOSTILE" if HollowWorldState.has_flag("smuggling_exposed") else "MERCHANT",
		"body": body,
		"choices": choices,
	}

static func _dialogue_tavern(_qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("met_tavern", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "Drinks are on the house tonight! Every survivor you saved is raising a glass to you!"
		choices.append({"label": "Open Tavern Bar (Drinks & Rations)", "action": "open_shop", "shop_id": "tavern"})
	elif HollowWorldState.has_flag("town_fallout"):
		body = "Exposing the Island Merchant split the village in half—some folks were secretly profiting from his smuggling. Work a few shifts to calm everyone down, and go talk to the Elderly Villager on the southwest porch."
		choices.append({"label": "Work Tavern Bar Shift (+$32)", "action": "start_tavern"})
		choices.append({"label": "Open Tavern Bar (Drinks & Rations)", "action": "open_shop", "shop_id": "tavern"})
	else:
		body = "Pull up a stool. Need coin? Work a shift serving tables here, or check my debt ledger on the counter—lots of names on there link straight back to the Swamp Island House."
		choices.append({"label": "Ask about missing villagers & debt ledger", "action": "set_flags", "flags": ["ledger_unlocked"], "toast": "Tavern Keeper points you to the Debt Ledger on the bar counter."})
		choices.append({"label": "Work Tavern Bar Shift (+$32)", "action": "start_tavern"})
		choices.append({"label": "Open Tavern Bar (Drinks & Rations)", "action": "open_shop", "shop_id": "tavern"})

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_tavern",
		"title": "Tavern Keeper",
		"role": "Village Tavern",
		"status": "ALLY",
		"body": body,
		"choices": choices,
	}

static func _dialogue_hunter(_qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("met_hunter", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "The howls finally stopped. My family can walk the bush tracks in daylight again."
	elif HollowWorldState.has_flag("hunter_rescued"):
		body = "I owe you my life... I have to tell you the truth. I made a blood truce with the werewolf pack—leaving them game so they'd spare my family. Since you saved me, that pact is broken. I'll stand with you at The Tower."
	else:
		body = "Keep your eyes on the bush tracks. Hunt the orange wild beasts for raw meat and pelts, cook at my campfire, and never linger out here at night unless your blade is sharp."

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_hunter",
		"title": "Veteran Woods Hunter",
		"role": "Deep Woods Tracker",
		"status": "ALLY (SAVED)" if HollowWorldState.has_flag("hunter_rescued") else "MENTOR",
		"body": body,
		"choices": choices,
	}

static func _dialogue_elder(qm: HollowQuestManager) -> Dictionary:
	HollowWorldState.set_flag("met_elder", true)
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "I lived long enough to see the valley bloom once more. Bless you, child."
	elif (qm != null and qm.is_active("SQ3_TRADERS_SECRET")) or HollowWorldState.has_flag("mq3_completed"):
		if not HollowWorldState.has_flag("trader_house_key"):
			body = "Nobody ever stops to talk to an old woman on the edge of town... Good thing you did. The Trader isn't telling you the whole truth about why he's been slowing you down. Take my back-room key and read his old letters inside."
			choices.append({
				"label": "Accept Back Room Key (Unlock Elder's Secret Room)",
				"action": "set_flags",
				"flags": ["trader_house_key"],
				"toast": "Received Elder's Back Room Key! Inspect the lockbox inside the Elder's House.",
			})
		else:
			body = "Unlock my back room and read those letters. Then confront the Trader—only he knows the safe way past the Dragon's ridge."
	else:
		body = "Everyone rushes past my porch chasing coins and rumors. Come back and see me when the village starts tearing itself apart—I remember who the Trader really was before the curse."

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_elder",
		"title": "Elderly Villager",
		"role": "Outer Village Porch",
		"status": "KEY WITNESS",
		"body": body,
		"choices": choices,
	}

static func _dialogue_villager_01(_qm: HollowQuestManager) -> Dictionary:
	var choices: Array = []
	var body := ""

	if HollowWorldState.world_transformed:
		body = "Thank you for saving me that terrible night! Look at the green hills now!"
	elif HollowWorldState.has_flag("villager_01_saved"):
		if not HollowWorldState.has_flag("relic_1_clue"):
			body = "You pulled me right out of those zombies' claws! Here—take this torn journal page I hid in my coat. It proves the Boat Fisherman already pulled Relic 1 out of the swamp years ago!"
			choices.append({
				"label": "Take Torn Journal Page (Relic 1 Clue)",
				"action": "set_flags",
				"flags": ["relic_1_clue"],
				"toast": "Obtained Relic 1 Clue! Confront the Boat Fisherman once your side tasks are done.",
			})
		else:
			body = "You saved my life—and I won't forget it when it's time to march on The Tower. Go confront the Boat Fisherman!"
	else:
		body = "The zombies rattle my shutters every night after 20:00. If you hear anyone screaming '[!] HELP - RESCUE' after dark, please don't leave us out there!"

	choices.append({"label": "Leave", "action": "close"})
	return {
		"npc_id": "npc_villager_01",
		"title": "Mara",
		"role": "Village Resident",
		"status": "SAVED ALLY" if HollowWorldState.has_flag("villager_01_saved") else "RESIDENT",
		"body": body,
		"choices": choices,
	}

static func _dialogue_generic_villager(npc_id: String, _qm: HollowQuestManager) -> Dictionary:
	var names := {
		"npc_villager_02": "Tomas",
		"npc_villager_03": "Bram",
		"npc_villager_04": "Nora",
	}
	var nm := String(names.get(npc_id, "Villager"))
	var saved := bool(HollowWorldState.npc_saved_flags.get(npc_id, false))
	var body := ""

	if HollowWorldState.world_transformed:
		body = "The sky is blue again! We never thought we'd live to see the curse broken!"
	elif saved:
		body = "Thanks for pulling me out of that raid! I've told the Trader to treat you right, and I'll have your back at the Tower."
	elif HollowWorldState.has_flag("town_fallout"):
		body = "Half the village won't even look at the other half since the Island Merchant's smuggling ring came out. Stay sharp."
	elif HollowWorldState.has_flag("curse_stage_2_active"):
		body = "Did you see the fog thin slightly near The Tower? The monsters noticed too—werewolves have been howling closer to the woods edge."
	else:
		body = "We never left this valley when the curse hit. Fish by day, bolt the doors by night—that's how you survive here."

	return {
		"npc_id": npc_id,
		"title": nm,
		"role": "Village Resident",
		"status": "SAVED ALLY" if saved else "RESIDENT",
		"body": body,
		"choices": [{"label": "Leave", "action": "close"}],
	}
