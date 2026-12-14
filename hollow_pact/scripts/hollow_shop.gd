class_name HollowShop
extends RefCounted
## Commerce system for Trader's Post & Swamp Island House (GDD Sections 3, 4.1, 4.3).

const SHOPS := {
	"trader": {
		"title": "TRADER'S POST — GEAR & SUPPLIES",
		"buy_stock": ["bandage", "medicine", "water_flask", "hunting_knife", "iron_blade", "lantern"],
		"sell_accepts": ["fish_perch", "fish_catfish", "cooked_fish", "raw_meat", "cooked_meat", "pelt", "supply_crate", "rope", "hunting_snare"],
		"sell_bonus": 1.0,
	},
	"island": {
		"title": "SWAMP ISLAND SHOP — MEAT & RARE DRINKS",
		"buy_stock": ["cooked_meat", "swamp_brew", "island_stew", "water_flask", "tavern_ale"],
		"sell_accepts": ["fish_perch", "fish_catfish", "raw_meat", "pelt"],
		"sell_bonus": 1.15,
	},
	"tavern": {
		"title": "VILLAGE TAVERN — DRINKS & RATIONS",
		"buy_stock": ["tavern_ale", "water_flask", "cooked_meat"],
		"sell_accepts": ["fish_perch", "fish_catfish", "raw_meat"],
		"sell_bonus": 0.9,
	},
}

static func get_shop_def(shop_id: String) -> Dictionary:
	return SHOPS.get(shop_id, SHOPS["trader"])

static func get_buy_price(shop_id: String, item_id: String) -> int:
	var _def := get_shop_def(shop_id)
	return HollowItems.get_buy_price(item_id, HollowWorldState.price_multiplier)

static func get_sell_price(shop_id: String, item_id: String) -> int:
	var def := get_shop_def(shop_id)
	var bonus := float(def.get("sell_bonus", 1.0))
	return HollowItems.get_sell_price(item_id, bonus)

static func buy_item(shop_id: String, item_id: String) -> Dictionary:
	var def := get_shop_def(shop_id)
	var stock: Array = def.get("buy_stock", [])
	if not stock.has(item_id):
		return {"ok": false, "message": "Item not sold here."}
	var cat := String(HollowItems.get_def(item_id).get("category", ""))
	if (cat == "weapon" or cat == "gear") and HollowWorldState.has_item(item_id):
		return {"ok": false, "message": "You already own %s." % HollowItems.item_name(item_id)}
	var price := get_buy_price(shop_id, item_id)
	if not HollowWorldState.spend_money(price):
		return {"ok": false, "message": "Not enough money ($%d needed, you have $%d)." % [price, HollowWorldState.money]}
	HollowWorldState.add_item(item_id, 1)
	if cat == "weapon":
		HollowWorldState.equip_best_weapon()
		HollowWorldState.set_flag("upgraded_gear", true)
	if cat == "food" or cat == "drink":
		HollowWorldState.set_flag("bought_supplies", true)
	return {
		"ok": true,
		"bought": item_id,
		"price": price,
		"message": "Bought %s for $%d." % [HollowItems.item_name(item_id), price],
	}

static func sell_item(shop_id: String, item_id: String) -> Dictionary:
	var def := get_shop_def(shop_id)
	var accepts: Array = def.get("sell_accepts", [])
	if not accepts.has(item_id):
		return {"ok": false, "message": "This shop does not buy %s." % HollowItems.item_name(item_id)}
	if not HollowWorldState.has_item(item_id, 1):
		return {"ok": false, "message": "You have no %s to sell." % HollowItems.item_name(item_id)}
	var price := get_sell_price(shop_id, item_id)
	HollowWorldState.remove_item(item_id, 1)
	HollowWorldState.add_money(price)
	HollowWorldState.set_flag("sold_goods", true)
	return {
		"ok": true,
		"sold": item_id,
		"price": price,
		"message": "Sold %s for +$%d (Balance: $%d)." % [HollowItems.item_name(item_id), price, HollowWorldState.money],
	}
