class_name Items
## Item definitions for the backpack: names, descriptions, stack limits, what each can do, and procedural icons
## (drawn with canvas primitives, so no image files or font glyphs are needed on the web).

const SLOTS := 16
const DEFS := {
	"knife": {"name": "Sword", "desc": "A greatsword, notched and heavy. Left click to swing; it reaches past a snap. Butchers game at camp.", "stack": 1, "hold": true},
	"map": {"name": "Folded map", "desc": "A square of parchment, folded small and creased soft. It shows the way. Press M.", "stack": 1},
	"stick": {"name": "Stick", "desc": "A dry stick from the forest floor. Burns quickly.", "stack": 20, "wood": true},
	"branch": {"name": "Branch", "desc": "A fallen dead branch. Good firewood.", "stack": 20, "wood": true},
	"leaves": {"name": "Withered leaves", "desc": "Dry dead leaves. Tinder: a fire lights faster with them.", "stack": 30},
	"firewood": {"name": "Firewood", "desc": "Wood broken up for the fire. Three of any wood make a campfire.", "stack": 30, "wood": true},
	"raw_meat": {"name": "Raw meat", "desc": "Fresh from the hunt. Cook it on a fire. Eating it raw makes her sick.", "stack": 10, "eat": true},
	"cooked_meat": {"name": "Cooked meat", "desc": "Hot and smoky. Restores health and hunger.", "stack": 10, "eat": true},
	"hide": {"name": "Hide", "desc": "A raw animal hide. The trader pays well for it.", "stack": 10},
	"bow": {"name": "Hunting bow", "desc": "Hold right mouse to aim, left click to loose an arrow. Quiet.", "stack": 1, "hold": true},
	"arrow": {"name": "Arrows", "desc": "Wooden arrows with iron heads. Some can be picked up again.", "stack": 40},
	"gun": {"name": "Hunting rifle", "desc": "One loud, heavy shot. The noise carries far: everything hears it.", "stack": 1, "hold": true},
	"bullet": {"name": "Bullets", "desc": "Brass cartridges for the rifle. Rare and dear.", "stack": 30},
	"rod": {"name": "Fishing rod", "desc": "Hold it with bait in the pack, aim at open water and click to cast.", "stack": 1, "hold": true},
	"bait": {"name": "Bait", "desc": "Worms in a tin. One per cast that gets a bite.", "stack": 30},
	"perch": {"name": "Perch", "desc": "A small striped swamp fish. Cook it on a fire.", "stack": 10, "eat": true, "fish": true},
	"carp": {"name": "Carp", "desc": "A fat bronze carp from the pond. Cook it on a fire.", "stack": 10, "eat": true, "fish": true},
	"catfish": {"name": "Catfish", "desc": "A whiskered bottom-feeder. Heavy, and worth the most.", "stack": 10, "eat": true, "fish": true},
	"cooked_fish": {"name": "Cooked fish", "desc": "Flaky and hot. Restores health and hunger.", "stack": 10, "eat": true},
}
## The trader's prices (coins). Sells: what he offers; buys: what he pays for one.
const SELLS := {"bow": 30, "arrow": 2, "gun": 120, "bullet": 6, "rod": 18, "bait": 1}
const SELL_PACK := {"arrow": 10, "bullet": 5, "bait": 5}   # bought in bundles
const BUYS := {"raw_meat": 4, "cooked_meat": 6, "hide": 9, "perch": 5, "carp": 8, "catfish": 12, "cooked_fish": 7}
## Number keys 1-4: what each one takes in hand.
const WEAPON_KEYS := ["knife", "bow", "gun", "rod"]
## What a fire turns raw food into.
const COOKS := {"raw_meat": "cooked_meat", "perch": "cooked_fish", "carp": "cooked_fish", "catfish": "cooked_fish"}
## Wood a campfire can burn, in the order it is used up.
const WOOD := ["firewood", "branch", "stick"]
const FIRE_COST := 3

static func item_name(id: String) -> String:
	return DEFS.get(id, {}).get("name", id)

static func stack_of(id: String) -> int:
	return int(DEFS.get(id, {}).get("stack", 10))

static func is_fish(id: String) -> bool:
	return DEFS.get(id, {}).get("fish", false)

## A coin: gold disc with a rim (HUD + backpack).
static func draw_coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Color(0.55, 0.4, 0.12))
	ci.draw_circle(c, r * 0.82, Color(0.92, 0.74, 0.3))
	ci.draw_arc(c, r * 0.55, 0.6, 3.6, 8, Color(0.6, 0.44, 0.14), maxf(r * 0.16, 1.0))

static func is_wood(id: String) -> bool:
	return DEFS.get(id, {}).get("wood", false)

## Draws the icon for `id` centred in a box of size s at origin o.
static func draw_icon(ci: CanvasItem, id: String, o: Vector2, s: float) -> void:
	var c := o + Vector2(s, s) * 0.5
	var k := s / 64.0
	match id:
		"knife":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-20, 14) * k, c + Vector2(16, -20) * k, c + Vector2(20, -16) * k, c + Vector2(-14, 18) * k]), Color(0.78, 0.8, 0.82))
			ci.draw_line(c + Vector2(-14, 18) * k, c + Vector2(20, -16) * k, Color(0.95, 0.96, 1.0), 1.5 * k)
			ci.draw_line(c + Vector2(-26, 26) * k, c + Vector2(-16, 16) * k, Color(0.35, 0.22, 0.12), 7.0 * k)
			ci.draw_line(c + Vector2(-20, 12) * k, c + Vector2(-12, 20) * k, Color(0.25, 0.2, 0.15), 3.0 * k)
		"stick":
			ci.draw_line(c + Vector2(-22, 18) * k, c + Vector2(22, -18) * k, Color(0.5, 0.36, 0.22), 5.0 * k)
			ci.draw_line(c + Vector2(4, -3) * k, c + Vector2(10, 8) * k, Color(0.5, 0.36, 0.22), 3.0 * k)
		"branch":
			ci.draw_line(c + Vector2(-24, 20) * k, c + Vector2(22, -20) * k, Color(0.42, 0.3, 0.18), 9.0 * k)
			ci.draw_line(c + Vector2(-2, -1) * k, c + Vector2(-10, -20) * k, Color(0.42, 0.3, 0.18), 5.0 * k)
			ci.draw_line(c + Vector2(10, -9) * k, c + Vector2(22, -2) * k, Color(0.42, 0.3, 0.18), 4.0 * k)
		"leaves":
			for i in 3:
				var p := c + Vector2(-10 + i * 10, 6 - i * 6) * k
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 4) * k, p + Vector2(0, -10) * k, p + Vector2(12, -4) * k, p + Vector2(0, 10) * k]),
					[Color(0.55, 0.38, 0.16), Color(0.66, 0.48, 0.2), Color(0.48, 0.32, 0.14)][i])
		"firewood":
			for i in 3:
				var y := (10 - i * 11) * k
				var x := (i % 2) * 5.0 * k
				ci.draw_rect(Rect2(c + Vector2(-20 * k + x, y - 4.5 * k), Vector2(36 * k, 9 * k)), Color(0.45, 0.3, 0.17))
				ci.draw_circle(c + Vector2(16 * k + x, y), 4.5 * k, Color(0.78, 0.62, 0.4))
		"raw_meat", "cooked_meat":
			var raw := id == "raw_meat"
			var col := Color(0.78, 0.22, 0.24) if raw else Color(0.5, 0.27, 0.12)
			var pts := PackedVector2Array()
			for i in 14:
				var a := TAU * i / 14.0
				pts.append(c + Vector2(cos(a) * 20.0, sin(a) * 14.0 + sin(a * 3.0) * 2.0) * k)
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(c + Vector2(6, -2) * k, 5.0 * k, Color(0.95, 0.85, 0.8) if raw else Color(0.8, 0.6, 0.4))
			if not raw:
				for i in 3: ci.draw_line(c + Vector2(-12 + i * 8, -8) * k, c + Vector2(-6 + i * 8, 8) * k, Color(0.25, 0.12, 0.05), 2.0 * k)
		"hide":
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				var rr := 20.0 + (5.0 if i % 4 == 0 else 0.0) - (3.0 if i % 4 == 2 else 0.0)
				pts.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.75) * k)
			ci.draw_colored_polygon(pts, Color(0.55, 0.4, 0.27))
			ci.draw_circle(c + Vector2(-4, -2) * k, 7.0 * k, Color(0.62, 0.47, 0.32))
		"bow":
			var pts := PackedVector2Array()
			for i in 13:
				var t := -1.0 + i / 6.0
				pts.append(c + Vector2(-6 + 14.0 * (1.0 - t * t), t * 26.0) * k)
			ci.draw_polyline(pts, Color(0.45, 0.28, 0.14), 4.0 * k)
			ci.draw_line(pts[0], pts[12], Color(0.85, 0.82, 0.72), 1.2 * k)
			ci.draw_line(c + Vector2(4, -3) * k, c + Vector2(4, 3) * k, Color(0.2, 0.12, 0.08), 5.0 * k)
		"arrow":
			for i in 3:
				var q := Vector2(i * 6 - 6, i * -2) * k
				ci.draw_line(c + q + Vector2(-22, 18) * k, c + q + Vector2(16, -16) * k, Color(0.6, 0.45, 0.25), 2.0 * k)
				ci.draw_colored_polygon(PackedVector2Array([c + q + Vector2(22, -22) * k, c + q + Vector2(12, -16) * k, c + q + Vector2(16, -12) * k]), Color(0.7, 0.72, 0.75))
				ci.draw_line(c + q + Vector2(-22, 18) * k, c + q + Vector2(-16, 18) * k, Color(0.85, 0.85, 0.8), 3.0 * k)
		"gun":
			ci.draw_line(c + Vector2(-26, 8) * k, c + Vector2(26, -10) * k, Color(0.25, 0.25, 0.27), 4.0 * k)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-28, 6) * k, c + Vector2(-6, 0) * k, c + Vector2(-4, 8) * k, c + Vector2(-26, 18) * k]), Color(0.45, 0.28, 0.15))
			ci.draw_line(c + Vector2(-4, 3) * k, c + Vector2(-2, 10) * k, Color(0.2, 0.2, 0.2), 2.0 * k)
		"bullet":
			for i in 3:
				var b0 := c + Vector2(-12 + i * 12, 0) * k
				ci.draw_rect(Rect2(b0 + Vector2(-4, -6) * k, Vector2(8, 18) * k), Color(0.8, 0.62, 0.25))
				ci.draw_colored_polygon(PackedVector2Array([b0 + Vector2(-4, -6) * k, b0 + Vector2(0, -16) * k, b0 + Vector2(4, -6) * k]), Color(0.65, 0.45, 0.3))
		"rod":
			ci.draw_line(c + Vector2(-24, 24) * k, c + Vector2(22, -24) * k, Color(0.5, 0.38, 0.2), 3.0 * k)
			ci.draw_line(c + Vector2(22, -24) * k, c + Vector2(24, 12) * k, Color(0.85, 0.85, 0.85, 0.7), 1.0 * k)
			ci.draw_circle(c + Vector2(-14, 14) * k, 5.0 * k, Color(0.3, 0.3, 0.32))
			ci.draw_circle(c + Vector2(24, 14) * k, 3.0 * k, Color(0.9, 0.3, 0.2))
		"bait":
			ci.draw_rect(Rect2(c + Vector2(-16, -6) * k, Vector2(32, 18) * k), Color(0.45, 0.47, 0.5))
			for i in 3: ci.draw_arc(c + Vector2(-8 + i * 8, -6) * k, 5.0 * k, PI, TAU, 6, Color(0.8, 0.45, 0.45), 2.5 * k)
		"perch", "carp", "catfish", "cooked_fish":
			var col: Color = {"perch": Color(0.55, 0.6, 0.3), "carp": Color(0.72, 0.55, 0.25), "catfish": Color(0.38, 0.36, 0.33), "cooked_fish": Color(0.55, 0.35, 0.16)}[id]
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(c + Vector2(cos(a) * 18.0 - 3.0, sin(a) * (9.0 if id != "carp" else 11.0)) * k)
			ci.draw_colored_polygon(pts, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(13, 0) * k, c + Vector2(26, -10) * k, c + Vector2(26, 10) * k]), col.darkened(0.2))
			ci.draw_circle(c + Vector2(-14, -2) * k, 2.0 * k, Color(0.05, 0.05, 0.05))
			if id == "perch":
				for i in 3: ci.draw_line(c + Vector2(-6 + i * 7, -8) * k, c + Vector2(-6 + i * 7, 6) * k, Color(0.25, 0.3, 0.12), 2.0 * k)
			if id == "catfish":
				ci.draw_line(c + Vector2(-20, 2) * k, c + Vector2(-28, 10) * k, Color(0.2, 0.2, 0.2), 1.5 * k)
				ci.draw_line(c + Vector2(-20, 0) * k, c + Vector2(-29, -6) * k, Color(0.2, 0.2, 0.2), 1.5 * k)
			if id == "cooked_fish":
				for i in 3: ci.draw_line(c + Vector2(-10 + i * 8, -7) * k, c + Vector2(-5 + i * 8, 7) * k, Color(0.25, 0.12, 0.05), 2.0 * k)
		_:
			ci.draw_circle(c, 12 * k, Color(0.6, 0.6, 0.6))
