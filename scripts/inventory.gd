class_name Inventory
## Backpack operations on GameState.inventory (slots of {"id", "n"} or null). Items stack up to their limit.

static func _slots() -> Array:
	if GameState.inventory.size() != Items.SLOTS: GameState.inventory = GameState.fresh_inventory()
	return GameState.inventory

static func count(id: String) -> int:
	var n := 0
	for s in _slots():
		if s != null and s["id"] == id: n += s["n"]
	return n

## Adds up to n; returns how many fit.
static func add(id: String, n := 1) -> int:
	var inv := _slots()
	var left := n
	var cap := Items.stack_of(id)
	for s in inv:
		if left <= 0: break
		if s != null and s["id"] == id and s["n"] < cap:
			var k := mini(cap - s["n"], left)
			s["n"] += k; left -= k
	for i in inv.size():
		if left <= 0: break
		if inv[i] == null:
			var k := mini(cap, left)
			inv[i] = {"id": id, "n": k}; left -= k
	return n - left

## Removes up to n (from the last stacks first); returns how many were removed.
static func remove(id: String, n := 1) -> int:
	var inv := _slots()
	var left := n
	for i in range(inv.size() - 1, -1, -1):
		if left <= 0: break
		var s = inv[i]
		if s != null and s["id"] == id:
			var k := mini(s["n"], left)
			s["n"] -= k; left -= k
			if s["n"] <= 0: inv[i] = null
	if count(GameState.hand) == 0: GameState.hand = "knife" if count("knife") > 0 else ""
	return n - left

static func wood_total() -> int:
	var n := 0
	for w in Items.WOOD: n += count(w)
	return n

## Takes n pieces of any wood (firewood first). Returns how many were taken.
static func take_wood(n: int) -> int:
	var got := 0
	for w in Items.WOOD:
		if got >= n: break
		got += remove(w, n - got)
	return got

static func summary() -> String:
	var parts: Array = []
	var seen := {}
	for s in _slots():
		if s != null and not seen.has(s["id"]):
			seen[s["id"]] = true
			parts.append("%s:%d" % [s["id"], count(s["id"])])
	return ",".join(parts)
