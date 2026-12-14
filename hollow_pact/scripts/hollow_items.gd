class_name HollowItems
extends RefCounted
## Central item catalog for The Hollow Pact (Milestone 2+).
## Covers consumables (food, drinks, healing), sellable loot (fish, meat, pelts),
## gear upgrades (weapons/tools), and quest items.

const CATALOG := {
	# --- Food (restores Hunger, minor HP) ---
	"fish_perch": {
		"name": "Swamp Perch",
		"category": "food",
		"buy": 24,
		"sell": 18,
		"hunger": 28.0,
		"hp": 6.0,
		"stamina": 8.0,
		"fatigue": 0.0,
		"cook_into": "cooked_fish",
		"desc": "Fresh fish caught in the swamp. Eat raw, cook, or sell.",
	},
	"fish_catfish": {
		"name": "Swamp Catfish",
		"category": "food",
		"buy": 40,
		"sell": 30,
		"hunger": 40.0,
		"hp": 10.0,
		"stamina": 12.0,
		"fatigue": 0.0,
		"cook_into": "cooked_fish",
		"desc": "Prized heavy swamp catfish. High value at the Trader.",
	},
	"cooked_fish": {
		"name": "Cooked Swamp Fish",
		"category": "food",
		"buy": 32,
		"sell": 24,
		"hunger": 50.0,
		"hp": 18.0,
		"stamina": 20.0,
		"fatigue": -5.0,
		"desc": "Warm fire-roasted fish. Restores Hunger and HP.",
	},
	"raw_meat": {
		"name": "Raw Wild Meat",
		"category": "food",
		"buy": 20,
		"sell": 16,
		"hunger": 20.0,
		"hp": 0.0,
		"stamina": 5.0,
		"fatigue": 0.0,
		"cook_into": "cooked_meat",
		"desc": "Hunted in the Deep Woods. Cook at a campfire or sell.",
	},
	"cooked_meat": {
		"name": "Cooked Meat Wrap",
		"category": "food",
		"buy": 22,
		"sell": 24,
		"hunger": 55.0,
		"hp": 18.0,
		"stamina": 15.0,
		"fatigue": 0.0,
		"desc": "Hearty cooked meat. Restores 55 Hunger and 18 HP.",
	},
	"island_stew": {
		"name": "Island Spiced Stew",
		"category": "food",
		"buy": 42,
		"sell": 25,
		"hunger": 85.0,
		"hp": 35.0,
		"stamina": 35.0,
		"fatigue": -10.0,
		"desc": "Swamp Island House specialty. Massive Hunger & HP recovery.",
	},

	# --- Drinks (restores Stamina, reduces Fatigue slightly) ---
	"water_flask": {
		"name": "Water Flask",
		"category": "drink",
		"buy": 10,
		"sell": 5,
		"hunger": 5.0,
		"hp": 0.0,
		"stamina": 45.0,
		"fatigue": -8.0,
		"desc": "Clean drinking water. Restores Stamina.",
	},
	"tavern_ale": {
		"name": "Tavern Ale",
		"category": "drink",
		"buy": 16,
		"sell": 8,
		"hunger": 10.0,
		"hp": 8.0,
		"stamina": 60.0,
		"fatigue": -12.0,
		"desc": "Strong village tavern brew. Boosts Stamina.",
	},
	"swamp_brew": {
		"name": "Rare Swamp Brew",
		"category": "drink",
		"buy": 26,
		"sell": 14,
		"hunger": 10.0,
		"hp": 15.0,
		"stamina": 85.0,
		"fatigue": -22.0,
		"desc": "Rare Swamp Island drink. Restores Stamina and eases Fatigue.",
	},

	# --- Medical (restores HP) ---
	"bandage": {
		"name": "Field Bandage",
		"category": "medical",
		"buy": 15,
		"sell": 7,
		"hunger": 0.0,
		"hp": 35.0,
		"stamina": 0.0,
		"fatigue": 0.0,
		"desc": "Stops bleeding and restores 35 HP.",
	},
	"medicine": {
		"name": "Herbal Medicine",
		"category": "medical",
		"buy": 35,
		"sell": 16,
		"hunger": 0.0,
		"hp": 75.0,
		"stamina": 20.0,
		"fatigue": -10.0,
		"desc": "Restores 75 HP and eases exhaustion.",
	},

	# --- Loot & Trade Goods ---
	"pelt": {
		"name": "Wild Beast Pelt",
		"category": "loot",
		"buy": 38,
		"sell": 28,
		"desc": "Thick hide from a Deep Woods beast. Valuable to the Trader.",
	},
	"supply_crate": {
		"name": "Supply Crate",
		"category": "loot",
		"buy": 25,
		"sell": 20,
		"desc": "Salvaged village supplies. Tradeable for coin.",
	},
	"rope": {
		"name": "Coiled Rope",
		"category": "loot",
		"buy": 18,
		"sell": 12,
		"desc": "Sturdy dock rope.",
	},
	"hunting_snare": {
		"name": "Hunting Snare",
		"category": "loot",
		"buy": 22,
		"sell": 14,
		"desc": "Simple snare from the Hunter's Camp.",
	},

	# --- Gear Upgrades (Weapons & Tools) ---
	"hunting_knife": {
		"name": "Hunting Knife",
		"category": "weapon",
		"buy": 45,
		"sell": 22,
		"damage": 28.0,
		"range": 2.6,
		"desc": "Upgrades melee damage to 28. Essential for Deep Woods hunting.",
	},
	"iron_blade": {
		"name": "Iron Shortblade",
		"category": "weapon",
		"buy": 110,
		"sell": 55,
		"damage": 48.0,
		"range": 3.0,
		"desc": "Forged iron blade (48 damage). Cuts through night raiders.",
	},
	"lantern": {
		"name": "Oil Lantern",
		"category": "gear",
		"buy": 40,
		"sell": 20,
		"desc": "Bright portable light that slows night fatigue.",
	},

	# --- Relics ---
	"relic_1": {"name": "Relic Ornament I", "category": "relic", "buy": 0, "sell": 0, "desc": "Ancient Tower Relic."},
	"relic_2": {"name": "Relic Ornament II", "category": "relic", "buy": 0, "sell": 0, "desc": "Ancient Tower Relic."},
	"relic_3": {"name": "Relic Ornament III", "category": "relic", "buy": 0, "sell": 0, "desc": "Ancient Tower Relic."},
}

static func get_def(item_id: String) -> Dictionary:
	return CATALOG.get(item_id, {})

static func item_name(item_id: String) -> String:
	var d := get_def(item_id)
	return String(d.get("name", item_id))

static func is_consumable(item_id: String) -> bool:
	var cat := String(get_def(item_id).get("category", ""))
	return cat == "food" or cat == "drink" or cat == "medical"

static func get_buy_price(item_id: String, mult: float = 1.0) -> int:
	var base := int(get_def(item_id).get("buy", 0))
	return maxi(1, int(round(float(base) * mult))) if base > 0 else 0

static func get_sell_price(item_id: String, mult: float = 1.0) -> int:
	var base := int(get_def(item_id).get("sell", 0))
	return maxi(1, int(round(float(base) * mult))) if base > 0 else 0
