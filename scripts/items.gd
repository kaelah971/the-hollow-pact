class_name Items
## Item definitions for the backpack: names, descriptions, stack limits, what each can do, and procedural icons
## (drawn with canvas primitives, so no image files or font glyphs are needed on the web).

const SLOTS := 16
const DEFS := {
	"knife": {"name": "Knife", "desc": "Her only blade. Left click to slash. Butchers game at camp.", "stack": 1, "hold": true},
	"stick": {"name": "Stick", "desc": "A dry stick from the forest floor. Burns quickly.", "stack": 20, "wood": true},
	"branch": {"name": "Branch", "desc": "A fallen dead branch. Good firewood.", "stack": 20, "wood": true},
	"leaves": {"name": "Withered leaves", "desc": "Dry dead leaves. Tinder: a fire lights faster with them.", "stack": 30},
	"firewood": {"name": "Firewood", "desc": "Wood broken up for the fire. Three of any wood make a campfire.", "stack": 30, "wood": true},
	"raw_meat": {"name": "Raw meat", "desc": "Fresh from the hunt. Cook it on a fire. Eating it raw makes her sick.", "stack": 10, "eat": true},
	"cooked_meat": {"name": "Cooked meat", "desc": "Hot and smoky. Restores health and hunger.", "stack": 10, "eat": true},
}
## Wood a campfire can burn, in the order it is used up.
const WOOD := ["firewood", "branch", "stick"]
const FIRE_COST := 3

static func item_name(id: String) -> String:
	return DEFS.get(id, {}).get("name", id)

static func stack_of(id: String) -> int:
	return int(DEFS.get(id, {}).get("stack", 10))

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
		_:
			ci.draw_circle(c, 12 * k, Color(0.6, 0.6, 0.6))
