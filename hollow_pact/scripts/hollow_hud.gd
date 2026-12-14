class_name HollowHUD
extends CanvasLayer
## Console-Grade Game UI & HUD for The Hollow Pact:
## - Kena-inspired Full-Bleed Live 3D Title Screen (left-aligned sculpted menu + fal calligraphic logo)
## - Outlanders-inspired Top-Left Rotating Sun/Moon Medallion Dial + Warm Ivory Resource Pills
## - Compact Sculpted Bronze Vitals + Top-Center Compass Bar
## - Sandrock-inspired Bottom-Center Illustrated Tactile Hotbar + Bottom-Right Circular Brass Radar Minimap
## - Warm Parchment RPG Modals (2-Column 4x4 Visual Grid Backpack + Item Inspector, Illustrated Shop,
##   Tabbed Quest Journal, Parchment Dialogue & Inspect, Sculpted Console Pause & Settings)
## - Full Tactile SFX (ui_hover, ui_click, ui_open, ui_tab) & Pop-In Motion

signal shop_buy_clicked(shop_id: String, item_id: String)
signal shop_sell_clicked(shop_id: String, item_id: String)
signal backpack_use_clicked(item_id: String)
signal dialogue_choice_clicked(choice: Dictionary)
signal hotbar_action_clicked(action: String)
signal modal_closed()
signal new_game_requested()
signal continue_game_requested()
signal save_game_requested()
signal load_game_requested()
signal return_to_title_requested()
signal settings_changed()
signal level_selected(lvl: int)

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float fatigue_amount : hint_range(0.0, 1.0) = 0.0;
uniform float hit_amount : hint_range(0.0, 1.0) = 0.0;
uniform float underwater_amount : hint_range(0.0, 1.0) = 0.0;
uniform float underwater_restored : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv) * 1.414;
	float edge = smoothstep(0.34, 1.05, dist);
	vec3 col = vec3(0.05, 0.04, 0.12) * fatigue_amount + vec3(0.75, 0.08, 0.06) * hit_amount;
	float alpha = clamp(edge * (fatigue_amount * 0.78 + hit_amount * 0.55) + fatigue_amount * 0.12, 0.0, 0.85);

	// Photorealistic Underwater Lens FX (murky bayou olive -> clear emerald alpine teal + refracted caustic light shafts!)
	if (underwater_amount > 0.01) {
		vec3 uw_murky = vec3(0.08, 0.14, 0.09);
		vec3 uw_clear = vec3(0.06, 0.24, 0.24);
		vec3 uw_col = mix(uw_murky, uw_clear, underwater_restored);
		float wave1 = sin(UV.x * 22.0 + TIME * 2.8 + sin(UV.y * 14.0 - TIME * 1.9)) * 0.5 + 0.5;
		float wave2 = sin(UV.y * 19.0 - TIME * 2.3 + cos(UV.x * 16.0 + TIME * 1.4)) * 0.5 + 0.5;
		float caustic_ray = pow(wave1 * wave2, 2.2) * (1.0 - UV.y) * 0.42;
		// Subtle rising air-bubble sparkles near screen edges
		float b_cell = fract(sin(dot(floor(vec2(UV.x * 28.0, UV.y * 18.0 + TIME * 1.6)), vec2(127.1, 311.7))) * 43758.5453);
		float bubble = smoothstep(0.975, 0.995, b_cell) * 0.35;
		vec3 uw_final = uw_col + vec3(0.28, 0.42, 0.34) * (caustic_ray + bubble);
		float uw_alpha = clamp((0.34 + edge * 0.34) * underwater_amount, 0.0, 0.72);
		col = mix(col, uw_final, underwater_amount);
		alpha = max(alpha, uw_alpha);
	}
	COLOR = vec4(col, alpha);
}
"""

const TITLE_SCRIM_SHADER := """
shader_type canvas_item;
void fragment() {
	// Soft left-side atmospheric gradient (Kena-style) leaving right 68% of live 3D world crystal clear!
	float left_fade = 1.0 - smoothstep(0.0, 0.50, UV.x);
	float bottom_fade = smoothstep(0.76, 1.0, UV.y) * 0.25;
	float alpha = clamp(left_fade * 0.72 + bottom_fade, 0.0, 0.78);
	COLOR = vec4(0.04, 0.045, 0.06, alpha);
}
"""

# ==============================================================================
# CUSTOM CONSOLE WIDGETS
# ==============================================================================

class SunMoonDialControl extends Control:
	## Outlanders-inspired circular horizon medallion rotating smoothly with time_of_day (0..24)
	var time_of_day: float = 10.5
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var is_night := time_of_day < 6.0 or time_of_day >= 19.0

		# Drop shadow
		draw_circle(c + Vector2(0, 3), r + 2.5, Color(0.04, 0.03, 0.02, 0.36))
		# Outer warm ivory medallion frame
		draw_circle(c, r + 2.0, HollowUIStyle.PILL_IVORY)
		draw_arc(c, r + 2.0, 0.0, TAU, 48, HollowUIStyle.PILL_BORDER, 2.0, true)

		# Inner sky backdrop split into upper sky & lower dusk/night horizon
		var inner_r := r - 4.5
		var sky_top := Color(0.11, 0.15, 0.28) if is_night else Color(0.84, 0.67, 0.26)
		var sky_bot := Color(0.06, 0.08, 0.16) if is_night else Color(0.14, 0.19, 0.32)
		draw_circle(c, inner_r, sky_bot)

		# Upper semi-circle dome for active celestial half
		var upper_pts := PackedVector2Array()
		for i in range(25):
			var a := PI + (float(i) / 24.0) * PI
			upper_pts.append(c + Vector2(cos(a), sin(a)) * inner_r)
		draw_colored_polygon(upper_pts, sky_top)

		# Subtle horizon band
		draw_line(c + Vector2(-inner_r, 0), c + Vector2(inner_r, 0), Color(0.98, 0.94, 0.84, 0.65), 1.5)

		# Compute sun / moon orbital position along the upper arc
		var frac: float
		if not is_night:
			frac = clampf((time_of_day - 6.0) / 13.0, 0.0, 1.0)
			var ang := PI + frac * PI
			var orb_p := c + Vector2(cos(ang), sin(ang)) * (inner_r * 0.56)
			draw_circle(orb_p, 6.5, Color(1.0, 0.94, 0.66, 0.45))
			draw_circle(orb_p, 4.4, Color(1.0, 0.98, 0.88))
			# Rays
			for k in range(6):
				var ra := float(k) * (TAU / 6.0) + _t * 0.4
				draw_line(orb_p + Vector2(cos(ra), sin(ra)) * 5.2, orb_p + Vector2(cos(ra), sin(ra)) * 7.6, Color(1.0, 0.96, 0.78, 0.85), 1.2)
		else:
			var night_hr := (time_of_day - 19.0) if time_of_day >= 19.0 else (time_of_day + 5.0)
			frac = clampf(night_hr / 11.0, 0.0, 1.0)
			var ang := PI + frac * PI
			var orb_p := c + Vector2(cos(ang), sin(ang)) * (inner_r * 0.56)
			draw_circle(orb_p, 5.2, Color(0.86, 0.92, 1.0))
			draw_circle(orb_p + Vector2(2.2, -1.4), 4.2, sky_top)
			# Twinkling stars
			draw_circle(c + Vector2(-9, -11), 1.3, Color(1.0, 0.98, 0.85, 0.85))
			draw_circle(c + Vector2(10, -8), 1.1, Color(1.0, 0.98, 0.85, 0.75))
			draw_circle(c + Vector2(2, -15), 1.0, Color(0.85, 0.92, 1.0, 0.75))

		# Tiny center indicator pip & golden rim highlight
		draw_arc(c, inner_r, 0.0, TAU, 40, HollowUIStyle.GOLD_TRIM, 1.5, true)


class SurvivalBarsControl extends Control:
	## Sculpted compact console vitals cluster (HP, Hunger, Stamina w/ cap, Fatigue)
	var hp := 100.0
	var hunger := 100.0
	var stamina := 100.0
	var max_stamina := 100.0
	var fatigue := 10.0
	var money := 0
	var weapon_label := "Unarmed"
	var _pulse := 0.0

	func _process(delta: float) -> void:
		_pulse += delta
		queue_redraw()

	func _draw_pill_bar(y: float, tag: String, val: float, col: Color, warn_text: String = "", cap_ratio: float = 1.0) -> void:
		var f := ThemeDB.fallback_font
		# Tag badge
		draw_string(f, Vector2(0, y + 11), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.87, 0.74))
		var bx := 62.0
		var bw := 152.0
		var bh := 12.0
		var r := Rect2(bx, y + 1.0, bw, bh)
		# Recessed track
		draw_rect(r, Color(0.08, 0.07, 0.06, 0.92))
		var fill_w := bw * clampf(val / 100.0, 0.0, 1.0)
		if fill_w > 1.0:
			draw_rect(Rect2(bx, y + 1.0, fill_w, bh), col)
			# Specular top bevel sheen
			draw_rect(Rect2(bx, y + 1.0, fill_w, 4.0), Color(1.0, 1.0, 1.0, 0.24))
		if cap_ratio < 0.99:
			var lx := bx + bw * cap_ratio
			draw_rect(Rect2(lx, y + 1.0, bw * (1.0 - cap_ratio), bh), Color(0.42, 0.08, 0.08, 0.78))
		draw_rect(r, Color(0.76, 0.64, 0.38, 0.75), false, 1.2)
		draw_string(f, Vector2(bx + bw + 6.0, y + 11), "%d" % int(round(val)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.93, 0.88))
		if not warn_text.is_empty():
			var blink := 0.62 + 0.38 * sin(_pulse * 7.5)
			draw_string(f, Vector2(bx + 4.0, y + 11), warn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.72, blink))

	func _draw() -> void:
		var hp_warn := "LOW!" if hp < 25.0 else ""
		var hun_warn := "STARVING" if hunger <= 0.01 else ("50% CAP" if hunger < 25.0 else "")
		var stam_warn := "TIRED" if stamina <= 0.5 else ""
		var fat_warn := "SLEEP!" if fatigue > 80.0 else ""

		_draw_pill_bar(0, "HEALTH", hp, Color(0.84, 0.22, 0.20), hp_warn)
		_draw_pill_bar(19, "HUNGER", hunger, Color(0.88, 0.56, 0.16), hun_warn)
		_draw_pill_bar(38, "STAMINA", stamina, Color(0.18, 0.76, 0.52), stam_warn, max_stamina / 100.0)
		_draw_pill_bar(57, "FATIGUE", fatigue, Color(0.58, 0.36, 0.84), fat_warn)

		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, 88), "WEAPON: %s" % weapon_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, HollowUIStyle.GOLD_BRIGHT)


class FishingBarControl extends Control:
	var cursor: float = 0.0
	var band_lo: float = 0.36
	var band_hi: float = 0.64

	func _draw() -> void:
		var f := ThemeDB.fallback_font
		var w := size.x
		var h := 22.0
		var y := 22.0
		draw_string(f, Vector2(0, 14), "SWAMP FISHING — Press [SPACE / E / LMB] in the GREEN band!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.98, 0.94, 0.76))
		draw_rect(Rect2(0, y, w, h), Color(0.08, 0.10, 0.12, 0.94))
		draw_rect(Rect2(w * band_lo, y, w * (band_hi - band_lo), h), Color(0.18, 0.74, 0.36, 0.88))
		var cx := clampf(cursor, 0.0, 1.0) * w
		draw_rect(Rect2(cx - 3.5, y - 3.0, 7.0, h + 6.0), Color(1.0, 0.96, 0.65))
		draw_rect(Rect2(0, y, w, h), HollowUIStyle.GOLD_TRIM, false, 2.0)


class CompassBarControl extends Control:
	## Sleek Top-Center RPG Compass Ribbon with Cardinal Ticks, Landmarks, Quest Diamond & Rescue Beacon
	var player_pos: Vector3 = Vector3.ZERO
	var player_yaw: float = 0.0
	var markers: Array = []
	var primary_text: String = ""
	var primary_color: Color = Color(0.98, 0.88, 0.44)
	var _t: float = 0.0

	const CARDINALS := [
		{"ang": 0.0, "lbl": "N"},
		{"ang": PI * 0.25, "lbl": "NE"},
		{"ang": PI * 0.5, "lbl": "E"},
		{"ang": PI * 0.75, "lbl": "SE"},
		{"ang": PI, "lbl": "S"},
		{"ang": -PI * 0.75, "lbl": "SW"},
		{"ang": -PI * 0.5, "lbl": "W"},
		{"ang": -PI * 0.25, "lbl": "NW"},
	]

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _wrap_pi(a: float) -> float:
		var r := fmod(a + PI, TAU)
		if r < 0.0:
			r += TAU
		return r - PI

	func _draw() -> void:
		var w := size.x
		var cx := w * 0.5
		var f := ThemeDB.fallback_font
		var fov_span := deg_to_rad(135.0)
		var bar_y := 16.0

		draw_line(Vector2(10.0, bar_y), Vector2(w - 10.0, bar_y), Color(0.84, 0.72, 0.42, 0.58), 1.5)
		draw_line(Vector2(cx, 2.0), Vector2(cx, 22.0), HollowUIStyle.GOLD_BRIGHT, 2.0)

		var heading := _wrap_pi(-player_yaw)
		for c in CARDINALS:
			var diff := _wrap_pi(float(c["ang"]) - heading)
			if absf(diff) > fov_span * 0.52:
				continue
			var x := cx + (diff / (fov_span * 0.5)) * (w * 0.46)
			var is_major := String(c["lbl"]).length() == 1
			var alpha := clampf(1.0 - absf(diff) / (fov_span * 0.52), 0.15, 1.0)
			var col := Color(0.98, 0.95, 0.88, alpha) if is_major else Color(0.76, 0.74, 0.68, alpha * 0.85)
			draw_line(Vector2(x, bar_y - (5.0 if is_major else 3.0)), Vector2(x, bar_y + 2.0), col, 1.5)
			draw_string(f, Vector2(x - (4.0 if is_major else 8.0), 11.0), String(c["lbl"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if is_major else 10, col)

		for m in markers:
			var mpos: Vector3 = m["pos"]
			var kind := String(m.get("kind", "landmark"))
			var col: Color = m.get("color", Color.WHITE)
			var dx := mpos.x - player_pos.x
			var dz := mpos.z - player_pos.z
			var dist := sqrt(dx * dx + dz * dz)
			var bearing := atan2(dx, -dz)
			var diff := _wrap_pi(bearing - heading)
			var clamped_diff := clampf(diff, -fov_span * 0.48, fov_span * 0.48)
			var off_edge := absf(diff) > fov_span * 0.48
			if kind == "landmark" and off_edge:
				continue
			var x := cx + (clamped_diff / (fov_span * 0.5)) * (w * 0.46)
			if kind == "rescue":
				var pulse := 0.65 + 0.35 * sin(_t * 8.0)
				draw_circle(Vector2(x, bar_y), 5.5, Color(1.0, 0.28, 0.22, pulse))
				draw_string(f, Vector2(x - 3.0, bar_y + 4.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.96, 0.72))
			elif kind == "quest":
				var pts := PackedVector2Array([
					Vector2(x, bar_y - 6.0),
					Vector2(x + 5.5, bar_y),
					Vector2(x, bar_y + 6.0),
					Vector2(x - 5.5, bar_y),
				])
				draw_colored_polygon(pts, col)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.12, 0.08, 0.02, 0.95), 1.2)
			else:
				var alpha := clampf(1.0 - absf(diff) / (fov_span * 0.50), 0.25, 0.85)
				var lc := Color(col.r, col.g, col.b, alpha)
				draw_circle(Vector2(x, bar_y), 2.8, lc)
				if dist < 115.0:
					draw_string(f, Vector2(x - 16.0, bar_y + 13.0), String(m.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, lc)

		if not primary_text.is_empty():
			var tw := f.get_string_size(primary_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(cx - tw * 0.5, 42.0), primary_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, primary_color)


class MinimapRadarControl extends Control:
	## Sandrock-inspired Ornate Circular Brass Minimap Dial (Bottom-Right)
	var player_pos: Vector3 = Vector3.ZERO
	var player_yaw: float = 0.0
	var markers: Array = []
	var enemy_positions: Array = []
	var is_night: bool = false
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var outer_r := minf(size.x, size.y) * 0.5 - 6.0
		var map_r := outer_r - 6.0
		var radar_range := 95.0 # meters across map radius
		var f := ThemeDB.fallback_font

		# Outer soft shadow
		draw_circle(c + Vector2(0, 4), outer_r + 3.0, Color(0.03, 0.02, 0.02, 0.48))
		# Outer antique-brass bezel
		draw_circle(c, outer_r + 1.5, Color(0.32, 0.24, 0.14, 0.98))
		draw_arc(c, outer_r + 1.5, 0.0, TAU, 56, HollowUIStyle.GOLD_TRIM, 3.0, true)
		draw_arc(c, outer_r - 2.0, 0.0, TAU, 56, Color(0.18, 0.13, 0.08, 0.95), 2.0, true)

		# Warm parchment / moonlit slate circular map surface
		var map_bg := Color(0.16, 0.20, 0.28, 0.92) if is_night else Color(0.91, 0.86, 0.74, 0.92)
		var ring_col := Color(0.45, 0.54, 0.68, 0.30) if is_night else Color(0.62, 0.54, 0.38, 0.34)
		draw_circle(c, map_r, map_bg)

		# Subtle distance rings & crosshair grid
		draw_arc(c, map_r * 0.5, 0.0, TAU, 40, ring_col, 1.0, true)
		draw_line(c + Vector2(-map_r, 0), c + Vector2(map_r, 0), ring_col, 1.0)
		draw_line(c + Vector2(0, -map_r), c + Vector2(0, map_r), ring_col, 1.0)

		# Approximate Valley River band (X ≈ -18..+10 running North-South near Z=-65..+55) drawn in local space
		var river_pts := PackedVector2Array()
		for z_step in range(-70, 75, 14):
			var wx := -18.0 + sin(float(z_step) * 0.05) * 6.0
			var rel := Vector2(wx - player_pos.x, float(z_step) - player_pos.z) / radar_range * map_r
			if rel.length() < map_r - 2.0:
				river_pts.append(c + rel)
		if river_pts.size() >= 2:
			draw_polyline(river_pts, Color(0.24, 0.56, 0.72, 0.52), 5.0, true)

		# Landmarks, Quest Beacons & Rescue Pins (North-Up map matching Sandrock!)
		for m in markers:
			var mpos: Vector3 = m["pos"]
			var kind := String(m.get("kind", "landmark"))
			var col: Color = m.get("color", Color.WHITE)
			var rel := Vector2(mpos.x - player_pos.x, mpos.z - player_pos.z) / radar_range * map_r
			var clamped := rel
			if rel.length() > map_r - 7.0:
				clamped = rel.normalized() * (map_r - 7.0)
			var p := c + clamped
			if kind == "rescue":
				var pulse := 0.65 + 0.35 * sin(_t * 8.0)
				draw_circle(p, 5.5, Color(0.98, 0.22, 0.18, pulse))
				draw_string(f, p + Vector2(-2.5, 3.5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.96, 0.80))
			elif kind == "quest":
				var pts := PackedVector2Array([
					p + Vector2(0, -5.5),
					p + Vector2(5.0, 0),
					p + Vector2(0, 5.5),
					p + Vector2(-5.0, 0),
				])
				draw_colored_polygon(pts, HollowUIStyle.GOLD_BRIGHT)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), HollowUIStyle.INK_DARK, 1.3)
			else:
				if rel.length() <= map_r - 3.0:
					draw_circle(p, 3.4, HollowUIStyle.INK_DARK)
					draw_circle(p, 2.4, col)

		# Active Nearby Monsters as glowing crimson dots
		for epos in enemy_positions:
			if not (epos is Vector3):
				continue
			var ev: Vector3 = epos
			var rel := Vector2(ev.x - player_pos.x, ev.z - player_pos.z) / radar_range * map_r
			if rel.length() < map_r - 4.0:
				draw_circle(c + rel, 3.2, Color(0.95, 0.22, 0.18, 0.95))

		# Player directional chevron arrow at center!
		# Heading: -player_yaw = 0 -> North (-Y on screen)
		var heading := -player_yaw
		var fwd := Vector2(sin(heading), -cos(heading))
		var right := Vector2(cos(heading), sin(heading))
		var tip := c + fwd * 8.0
		var bl := c - fwd * 5.0 - right * 5.5
		var br := c - fwd * 5.0 + right * 5.5
		var notch := c - fwd * 2.0
		var arrow := PackedVector2Array([tip, br, notch, bl])
		draw_colored_polygon(arrow, HollowUIStyle.RIBBON_PLUM if not is_night else HollowUIStyle.GOLD_BRIGHT)
		draw_polyline(PackedVector2Array([tip, br, notch, bl, tip]), Color.WHITE, 1.2)

		# Inner brass ring
		draw_arc(c, map_r, 0.0, TAU, 56, HollowUIStyle.GOLD_TRIM, 2.0, true)

		# Brass N/E/S/W rim medallions
		var north_p := c + Vector2(0, -outer_r + 1.0)
		draw_circle(north_p, 8.5, HollowUIStyle.RIBBON_PLUM)
		draw_arc(north_p, 8.5, 0.0, TAU, 20, HollowUIStyle.GOLD_BRIGHT, 1.4, true)
		draw_string(f, north_p + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, HollowUIStyle.GOLD_BRIGHT)

		draw_string(f, c + Vector2(-3.5, outer_r + 1.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, HollowUIStyle.GOLD_TRIM)
		draw_string(f, c + Vector2(outer_r - 4.0, 3.5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, HollowUIStyle.GOLD_TRIM)
		draw_string(f, c + Vector2(-outer_r - 3.0, 3.5), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, HollowUIStyle.GOLD_TRIM)


# ==============================================================================
# HUD NODE REFERENCES & STATE
# ==============================================================================

var _vignette: ColorRect
var _vig_mat: ShaderMaterial
var _modal_scrim: ColorRect
var _hit_flash: float = 0.0
var _underwater_fx: float = 0.0

# Gameplay HUD cluster roots
var _tl_cluster: Control
var _sun_dial: SunMoonDialControl
var _day_zone_lbl: Label
var _money_pill_lbl: Label
var _relic_pill_lbl: Label
var _stats_pill_lbl: Label
var _quest_banner_lbl: Label

var _compass_panel: PanelContainer
var _compass: CompassBarControl
var _bl_panel: PanelContainer
var _bars: SurvivalBarsControl
var _hotbar_panel: PanelContainer
var _hotbar_row: HBoxContainer
var _radar_control: MinimapRadarControl
var _tr_pill: PanelContainer
var _tr_controls_panel: PanelContainer
var _crosshair: ColorRect
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _alert_panel: PanelContainer
var _alert_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label

var _fishing_panel: PanelContainer
var _fishing_bar: FishingBarControl

# Revived City Action-RPG HUD Additions (Boss Bar, Level 1 Quest Checklist, Skill Cooldowns & Perfect Dodge Banner)
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label
var _expedition_panel: PanelContainer
var _exp_mode_lbl: Label
var _exp_obj_lbl: Label
var _skills_panel: PanelContainer
var _skills_lbl: Label
var _perfect_dodge_panel: PanelContainer
var _perfect_dodge_timer: float = 0.0

# Modals
var _inspect_root: Control
var _inspect_title: Label
var _inspect_body: Label

var _shop_root: Control
var _shop_title: Label
var _shop_money: Label
var _shop_buy_list: VBoxContainer
var _shop_sell_list: VBoxContainer
var _current_shop_id: String = ""

var _backpack_root: Control
var _backpack_money_lbl: Label
var _backpack_tabs_row: HBoxContainer
var _backpack_grid: GridContainer
var _backpack_insp_icon: TextureRect
var _backpack_insp_name: Label
var _backpack_insp_cat: Label
var _backpack_insp_desc: Label
var _backpack_insp_stats: Label
var _backpack_use_btn: Button
var _backpack_weapon_lbl: Label
var _backpack_category: String = "all"
var _backpack_selected_id: String = ""

var _dialogue_root: Control
var _dialogue_title: Label
var _dialogue_body: Label
var _dialogue_choices: VBoxContainer

var _journal_root: Control
var _journal_tabs_row: HBoxContainer
var _journal_list: VBoxContainer
var _journal_filter: String = "all"
var _last_qm: HollowQuestManager = null

var _finale_root: Control
var _finale_body: Label

var _title_overlay: Control
var _title_continue_btn: Button
var _title_new_btn: Button
var _title_save_info: Label
var _controls_modal_root: Control

var _pause_root: Control
var _pause_load_btn: Button
var level_select_open: bool = false
var _level_select_root: Control = null
var _level_btns: Dictionary = {}
var _level_select_state: Dictionary = {}
var _settings_root: Control
var _settings_return_to: String = "pause"
var _vol_slider: HSlider
var _vol_val_lbl: Label
var _sens_slider: HSlider
var _sens_val_lbl: Label
var _fov_slider: HSlider
var _fov_val_lbl: Label
var _judge_toggle: CheckButton

var _narration_panel: PanelContainer
var _narration_label: Label
var _narration_t: float = 0.0
const OPENING_LINES := [
	"Years ago, a curse fell over the valley. The soil turned grey, the waters soured, and monsters began prowling both day and night.",
	"Yet the survivors never abandoned their home—fishing in the swamp, hunting the woods, trading on the island, and bolting their doors after dark.",
	"You wake disarmed, hungry, and broke—bearing a strange mark on your wrist. Live among them, uncover their secrets, and return the 3 Relics to The Tower.",
]

var _toast_timer: float = 0.0
var _sword_drawn_ui: bool = false
var _last_hotbar_sig: String = ""

var inspect_open: bool = false
var shop_open: bool = false
var backpack_open: bool = false
var dialogue_open: bool = false
var journal_open: bool = false
var finale_open: bool = false
var title_open: bool = false
var pause_open: bool = false
var settings_open: bool = false
var controls_expanded: bool = false

func _ready() -> void:
	layer = 20
	_build_ui()

func is_modal_open() -> bool:
	return inspect_open or shop_open or backpack_open or dialogue_open or journal_open or finale_open or title_open or pause_open or settings_open or level_select_open or (_controls_modal_root != null and _controls_modal_root.visible)

func _build_ui() -> void:
	# 1. Fullscreen fatigue/damage vignette
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	_vig_mat.shader = sh
	_vignette.material = _vig_mat
	add_child(_vignette)

	# 2. Outlanders-Inspired Top-Left Cluster (Sun/Moon Medallion Dial + Warm Ivory Pill Bar)
	_build_top_left_outlanders_cluster()

	# 3. Top-Center Sculpted Compass Strip
	_compass_panel = HollowUIStyle.make_bronze_panel(14, 12, 6, true)
	_compass_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_compass_panel.offset_left = -215
	_compass_panel.offset_right = 215
	_compass_panel.offset_top = 12
	_compass_panel.offset_bottom = 66
	add_child(_compass_panel)

	_compass = CompassBarControl.new()
	_compass.custom_minimum_size = Vector2(390, 44)
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass_panel.add_child(_compass)

	# 4. Top-Right Compact Tactile Hint Pill + Expandable Parchment Controls Card
	_tr_pill = HollowUIStyle.make_ivory_pill(16, 14, 6, true)
	_tr_pill.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tr_pill.offset_left = -268
	_tr_pill.offset_right = -16
	_tr_pill.offset_top = 14
	_tr_pill.offset_bottom = 48
	add_child(_tr_pill)

	var pill_lbl := Label.new()
	pill_lbl.text = "[H] Controls   [T] Day/Night   [Esc] Pause"
	pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill_lbl.add_theme_font_size_override("font_size", 11)
	pill_lbl.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_tr_pill.add_child(pill_lbl)

	# 4b. Top-Right Compact Level 1 Quest Tracker (Video 2 Style: Day/Night Badge + Live Checklist)
	_expedition_panel = HollowUIStyle.make_bronze_panel(12, 12, 8, true)
	_expedition_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_expedition_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_expedition_panel.offset_left = -288
	_expedition_panel.offset_right = -16
	_expedition_panel.offset_top = 56
	_expedition_panel.offset_bottom = 204
	add_child(_expedition_panel)

	var exp_vb := VBoxContainer.new()
	exp_vb.add_theme_constant_override("separation", 4)
	_expedition_panel.add_child(exp_vb)

	_exp_mode_lbl = Label.new()
	_exp_mode_lbl.text = "DAY MODE  (1x Loot)  •  [T] Toggle"
	_exp_mode_lbl.add_theme_font_size_override("font_size", 11)
	_exp_mode_lbl.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
	exp_vb.add_child(_exp_mode_lbl)

	_exp_obj_lbl = Label.new()
	_exp_obj_lbl.text = "CITY DEFENSE EXPEDITIONS\n○ [F1] L1: Shadow Fern Trail"
	_exp_obj_lbl.add_theme_font_size_override("font_size", 11)
	_exp_obj_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	exp_vb.add_child(_exp_obj_lbl)

	_tr_controls_panel = HollowUIStyle.make_parchment_card(14, 16, 12)
	_tr_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tr_controls_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tr_controls_panel.offset_left = -368
	_tr_controls_panel.offset_right = -16
	_tr_controls_panel.offset_top = 212
	_tr_controls_panel.offset_bottom = 362
	_tr_controls_panel.visible = false
	add_child(_tr_controls_panel)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "CONTROLS  ([H] to hide)\nWASD: Move   Shift: Sprint   Ctrl/C: Blue Dash Dodge (Perfect Dodge Slow-Mo!)\nSPACE: Jump — HOLD Space in the air to SKY-SUSPEND (drains ENERGY; fight the L5 dragon aloft!)\nLMB: 3-Hit Combo (air swings spend ENERGY)   RMB / F: Block & Timed PARRY   X: Heavy Cleave\nQ: Whirlwind / 100% ENERGY CRIMSON FINISHER   R: Heal Potion   E: Interact / Wagon\nENERGY: +kills/parries/hits, −when struck (bites & kicks drain most)   T: Day/Night (2x Loot!)\nF1-F5: Levels 1-5 (later levels locked until the boss before them falls)   F6: City Hub   J: Quests"
	ctrl_lbl.add_theme_font_size_override("font_size", 11)
	ctrl_lbl.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_tr_controls_panel.add_child(ctrl_lbl)

	# 5. Bottom-Left Sculpted Vitals Card
	_bl_panel = HollowUIStyle.make_bronze_panel(14, 14, 10, true)
	_bl_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_bl_panel.offset_left = 16
	_bl_panel.offset_right = 294
	_bl_panel.offset_top = -126
	_bl_panel.offset_bottom = -14
	add_child(_bl_panel)

	_bars = SurvivalBarsControl.new()
	_bars.custom_minimum_size = Vector2(246, 94)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bl_panel.add_child(_bars)

	# 6. Bottom-Center Sandrock-Style Illustrated Tactile Hotbar
	_hotbar_panel = HollowUIStyle.make_bronze_panel(16, 12, 8, false)
	_hotbar_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_panel.offset_left = -224
	_hotbar_panel.offset_right = 224
	_hotbar_panel.offset_top = -90
	_hotbar_panel.offset_bottom = -14
	add_child(_hotbar_panel)

	_hotbar_row = HBoxContainer.new()
	_hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_hotbar_row.add_theme_constant_override("separation", 8)
	_hotbar_panel.add_child(_hotbar_row)
	_rebuild_hotbar()

	# 6b. Compact Action-RPG Skill Cooldowns Strip right above the Hotbar
	_skills_panel = HollowUIStyle.make_bronze_panel(10, 12, 5, true)
	_skills_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skills_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skills_panel.offset_left = -335
	_skills_panel.offset_right = 335
	_skills_panel.offset_top = -124
	_skills_panel.offset_bottom = -94
	add_child(_skills_panel)

	_skills_lbl = Label.new()
	_skills_lbl.text = "[LMB] Combo  |  [RMB/F] Block/Parry  |  [X] Cleave  |  [Q] ULT: 45%  |  [R] Potion (3)"
	_skills_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skills_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skills_lbl.add_theme_font_size_override("font_size", 11)
	_skills_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80))
	_skills_panel.add_child(_skills_lbl)

	# 6c. Top-Center Boss Health Bar (Visible ONLY during Alpha Pack Beast Boss Fight!)
	_boss_panel = PanelContainer.new()
	_boss_panel.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		Color(0.14, 0.05, 0.06, 0.94), HollowUIStyle.GOLD_BRIGHT, 12, 2, 4, 16, 8, 16, 8
	))
	_boss_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -255
	_boss_panel.offset_right = 255
	_boss_panel.offset_top = 74
	_boss_panel.offset_bottom = 132
	_boss_panel.visible = false
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(boss_vb)

	var boss_hdr := HBoxContainer.new()
	boss_vb.add_child(boss_hdr)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "BOSS: ALPHA PACK BEAST"
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_lbl.add_theme_font_size_override("font_size", 13)
	_boss_name_lbl.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
	boss_hdr.add_child(_boss_name_lbl)

	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.text = "420 / 420"
	_boss_hp_lbl.add_theme_font_size_override("font_size", 12)
	_boss_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.80))
	boss_hdr.add_child(_boss_hp_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.min_value = 0.0
	_boss_hp_bar.max_value = 420.0
	_boss_hp_bar.value = 420.0
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.custom_minimum_size = Vector2(460, 16)
	var bbg := StyleBoxFlat.new()
	bbg.bg_color = Color(0.08, 0.03, 0.04, 0.95)
	bbg.set_corner_radius_all(6)
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = Color(0.86, 0.14, 0.16, 1.0)
	bfill.set_corner_radius_all(6)
	_boss_hp_bar.add_theme_stylebox_override("background", bbg)
	_boss_hp_bar.add_theme_stylebox_override("fill", bfill)
	boss_vb.add_child(_boss_hp_bar)

	# 6d. Golden Perfect Dodge Slow-Mo Counter Banner
	_perfect_dodge_panel = PanelContainer.new()
	_perfect_dodge_panel.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		Color(0.24, 0.18, 0.04, 0.92), HollowUIStyle.GOLD_BRIGHT, 14, 2, 4, 20, 8, 20, 8
	))
	_perfect_dodge_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_perfect_dodge_panel.offset_left = -210
	_perfect_dodge_panel.offset_right = 210
	_perfect_dodge_panel.offset_top = 144
	_perfect_dodge_panel.offset_bottom = 186
	_perfect_dodge_panel.visible = false
	_perfect_dodge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_perfect_dodge_panel)

	var pd_lbl := Label.new()
	pd_lbl.text = "PERFECT DODGE!  SLOW-MO  •  NEXT STRIKE 2.5x CRIT!"
	pd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pd_lbl.add_theme_font_size_override("font_size", 13)
	pd_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.42))
	_perfect_dodge_panel.add_child(pd_lbl)

	# 7. Bottom-Right Sandrock-Style Circular Brass Radar Minimap Dial
	_radar_control = MinimapRadarControl.new()
	_radar_control.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_radar_control.offset_left = -164
	_radar_control.offset_right = -18
	_radar_control.offset_top = -164
	_radar_control.offset_bottom = -18
	_radar_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_radar_control)

	# 8. Center subtle crosshair
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1.0, 0.98, 0.90, 0.72)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)

	# 9. Fishing Timing Bar (cleanly above hotbar)
	_fishing_panel = HollowUIStyle.make_bronze_panel(14, 14, 10, true)
	_fishing_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_fishing_panel.offset_left = -220
	_fishing_panel.offset_right = 220
	_fishing_panel.offset_top = -222
	_fishing_panel.offset_bottom = -152
	_fishing_panel.visible = false
	add_child(_fishing_panel)

	_fishing_bar = FishingBarControl.new()
	_fishing_bar.custom_minimum_size = Vector2(410, 48)
	_fishing_panel.add_child(_fishing_bar)

	# 10. Top-Center Distress / Siege Alert Banner
	_alert_panel = PanelContainer.new()
	_alert_panel.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		HollowUIStyle.RIBBON_CRIMSON, HollowUIStyle.GOLD_BRIGHT, 14, 2, 4, 18, 6, 12, 4
	))
	_alert_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_alert_panel.offset_left = -280
	_alert_panel.offset_right = 280
	_alert_panel.offset_top = 74
	_alert_panel.offset_bottom = 112
	_alert_panel.visible = false
	_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_alert_panel)

	_alert_label = Label.new()
	_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_alert_label.add_theme_font_size_override("font_size", 13)
	_alert_label.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
	_alert_panel.add_child(_alert_label)

	# 11. Universal [E] Interaction Prompt (cleanly above Skills Bar!)
	_prompt_panel = HollowUIStyle.make_ivory_pill(16, 18, 8, true)
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -215
	_prompt_panel.offset_right = 215
	_prompt_panel.offset_top = -176
	_prompt_panel.offset_bottom = -132
	_prompt_panel.visible = false
	add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_prompt_panel.add_child(_prompt_label)

	# 12. Toast Banner (floats cleanly above Prompt!)
	_toast_panel = HollowUIStyle.make_bronze_panel(14, 16, 7, true)
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -255
	_toast_panel.offset_right = 255
	_toast_panel.offset_top = -224
	_toast_panel.offset_bottom = -184
	_toast_panel.visible = false
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
	_toast_panel.add_child(_toast_label)

	# 13. Opening Story Narration Ribbon (hidden by default in Revived City Hub!)
	_build_opening_narration()
	if _narration_panel != null:
		_narration_panel.visible = false

	# 14. Soft Modal Backdrop Scrim (behind all Parchment Popups)
	_modal_scrim = ColorRect.new()
	_modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_scrim.color = Color(0.05, 0.04, 0.03, 0.44)
	_modal_scrim.visible = false
	_modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_scrim)

	# 15. Build All Warm Parchment RPG Modals + Console Pause/Settings + Kena Title Screen
	_build_inspect_modal()
	_build_shop_modal()
	_build_backpack_modal()
	_build_dialogue_modal()
	_build_journal_modal()
	_build_finale_modal()
	_build_pause_menu()
	_build_level_select()
	_build_settings_modal()
	_build_controls_modal()
	_build_title_screen()

func _build_top_left_outlanders_cluster() -> void:
	_tl_cluster = Control.new()
	_tl_cluster.position = Vector2(16, 12)
	_tl_cluster.size = Vector2(460, 118)
	_tl_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tl_cluster)

	# Top Warm Ivory Pill Strip (attached behind/right of Sun-Moon dial!)
	var day_pill := HollowUIStyle.make_ivory_pill(18, 16, 6, true)
	day_pill.position = Vector2(46, 6)
	day_pill.custom_minimum_size = Vector2(305, 34)
	_tl_cluster.add_child(day_pill)

	_day_zone_lbl = Label.new()
	_day_zone_lbl.text = "  DAY 1 • 08:00  |  THE DESERTED VILLAGE"
	_day_zone_lbl.add_theme_font_size_override("font_size", 12)
	_day_zone_lbl.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	day_pill.add_child(_day_zone_lbl)

	# Second Compact Ivory Pill Row (Coin, Relics, Counters)
	var res_row := HBoxContainer.new()
	res_row.position = Vector2(58, 44)
	res_row.add_theme_constant_override("separation", 6)
	res_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_cluster.add_child(res_row)

	var p_money := HollowUIStyle.make_ivory_pill(13, 11, 3, true)
	_money_pill_lbl = Label.new()
	_money_pill_lbl.text = "$0"
	_money_pill_lbl.add_theme_font_size_override("font_size", 12)
	_money_pill_lbl.add_theme_color_override("font_color", Color(0.58, 0.36, 0.04))
	p_money.add_child(_money_pill_lbl)
	res_row.add_child(p_money)

	var p_relic := HollowUIStyle.make_ivory_pill(13, 11, 3, true)
	_relic_pill_lbl = Label.new()
	_relic_pill_lbl.text = "Relics 0/3"
	_relic_pill_lbl.add_theme_font_size_override("font_size", 12)
	_relic_pill_lbl.add_theme_color_override("font_color", HollowUIStyle.RIBBON_PLUM)
	p_relic.add_child(_relic_pill_lbl)
	res_row.add_child(p_relic)

	var p_stats := HollowUIStyle.make_ivory_pill(13, 11, 3, true)
	_stats_pill_lbl = Label.new()
	_stats_pill_lbl.text = "Fish 0 • Hunt 0"
	_stats_pill_lbl.add_theme_font_size_override("font_size", 11)
	_stats_pill_lbl.add_theme_color_override("font_color", HollowUIStyle.INK_MID)
	p_stats.add_child(_stats_pill_lbl)
	res_row.add_child(p_stats)

	# Active Objective Bronze Tag cleanly beneath pills (clear of centered alert banner!)
	var q_pill := HollowUIStyle.make_bronze_panel(11, 10, 4, true)
	q_pill.position = Vector2(12, 74)
	q_pill.custom_minimum_size = Vector2(318, 28)
	_tl_cluster.add_child(q_pill)

	_quest_banner_lbl = Label.new()
	_quest_banner_lbl.text = "◆ Level 1: Shadow Fern Trail — Speak with Captain or Enter Gate L1"
	_quest_banner_lbl.add_theme_font_size_override("font_size", 11)
	_quest_banner_lbl.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
	_quest_banner_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_quest_banner_lbl.custom_minimum_size = Vector2(296, 0)
	q_pill.add_child(_quest_banner_lbl)

	# Sculpted Circular Sun/Moon Dial overlapping left end of pill bar (Outlanders signature!)
	_sun_dial = SunMoonDialControl.new()
	_sun_dial.position = Vector2(0, 0)
	_sun_dial.size = Vector2(64, 64)
	_sun_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_cluster.add_child(_sun_dial)

# ==============================================================================
# SANDROCK-STYLE BOTTOM HOTBAR
# ==============================================================================

func _count_category(cat: String) -> Dictionary:
	var total := 0
	var best_id := ""
	for k in HollowWorldState.inventory.keys():
		var id_s := String(k)
		var q := int(HollowWorldState.inventory[id_s])
		if q <= 0:
			continue
		var d := HollowItems.get_def(id_s)
		if String(d.get("category", "")) == cat:
			total += q
			if best_id.is_empty():
				best_id = id_s
	return {"total": total, "best": best_id}

func _total_bag_items() -> int:
	var total := 0
	for k in HollowWorldState.inventory.keys():
		total += int(HollowWorldState.inventory[k])
	return total

func _rebuild_hotbar() -> void:
	if _hotbar_row == null:
		return
	var food_info := _count_category("food")
	var drink_info := _count_category("drink")
	var med_info := _count_category("medical")
	var bag_cnt := _total_bag_items()
	var weapon_icon_id := "iron_blade" if HollowWorldState.equipped_weapon == "iron_blade" else ("hunting_knife" if HollowWorldState.equipped_weapon == "hunting_knife" else "sword")
	var sig := "%d|%s|%d|%s|%d|%s|%d|%s|%s" % [
		int(food_info["total"]), String(food_info["best"]),
		int(drink_info["total"]), String(drink_info["best"]),
		int(med_info["total"]), String(med_info["best"]),
		bag_cnt, weapon_icon_id, str(_sword_drawn_ui)
	]
	if sig == _last_hotbar_sig:
		return
	_last_hotbar_sig = sig

	for c in _hotbar_row.get_children():
		c.queue_free()

	var food_id := String(food_info["best"]) if not String(food_info["best"]).is_empty() else "cooked_meat"
	var drink_id := String(drink_info["best"]) if not String(drink_info["best"]).is_empty() else "water_flask"
	var med_id := String(med_info["best"]) if not String(med_info["best"]).is_empty() else "bandage"

	var specs := [
		{"act": "eat", "icon": food_id, "qty": int(food_info["total"]), "key": "1", "lbl": "EAT", "sel": false},
		{"act": "drink", "icon": drink_id, "qty": int(drink_info["total"]), "key": "2", "lbl": "DRINK", "sel": false},
		{"act": "heal", "icon": med_id, "qty": int(med_info["total"]), "key": "3", "lbl": "HEAL", "sel": false},
		{"act": "sword", "icon": weapon_icon_id, "qty": -1, "key": "G", "lbl": "BLADE", "sel": _sword_drawn_ui},
		{"act": "backpack", "icon": "backpack", "qty": bag_cnt, "key": "Tab", "lbl": "BAG", "sel": backpack_open},
		{"act": "quests", "icon": "quests", "qty": -1, "key": "J", "lbl": "QUESTS", "sel": journal_open},
	]
	for sp in specs:
		var act := String(sp["act"])
		var slot := HollowUIStyle.make_slot_tile(
			HollowUIStyle.get_item_icon(String(sp["icon"])),
			int(sp["qty"]),
			bool(sp["sel"]),
			String(sp["key"]),
			String(sp["lbl"]),
			Vector2(62, 60),
			true,
			false
		)
		slot.pressed.connect(func(): hotbar_action_clicked.emit(act))
		_hotbar_row.add_child(slot)

# ==============================================================================
# WARM PARCHMENT RPG MODALS (REF 2)
# ==============================================================================

func _make_modal_shell(w: float, h: float, ribbon_text: String, ribbon_col: Color) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.offset_left = -w * 0.5
	root.offset_right = w * 0.5
	root.offset_top = -h * 0.5
	root.offset_bottom = h * 0.5
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var card := HollowUIStyle.make_parchment_card(20, 22, 22)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 18
	root.add_child(card)

	var ribbon := HollowUIStyle.make_ribbon_banner(ribbon_text, ribbon_col)
	ribbon.position = Vector2(24, 0)
	root.add_child(ribbon)

	var title_lbl := ribbon.get_node("TitleLabel") as Label
	return {"root": root, "card": card, "ribbon": ribbon, "title": title_lbl}

func _build_inspect_modal() -> void:
	var sh := _make_modal_shell(560, 290, "INSPECT", HollowUIStyle.RIBBON_PLUM)
	_inspect_root = sh["root"]
	_inspect_title = sh["title"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	sh["card"].add_child(vbox)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	var inset := HollowUIStyle.make_parchment_inset(12, 16, 14)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(inset)

	_inspect_body = Label.new()
	_inspect_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_body.add_theme_font_size_override("font_size", 15)
	_inspect_body.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	inset.add_child(_inspect_body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(btn_row)

	var close_btn := HollowUIStyle.make_tactile_button("Close  [E / Esc]", "gold", 36.0)
	close_btn.pressed.connect(func(): close_inspect())
	btn_row.add_child(close_btn)

func _build_backpack_modal() -> void:
	var sh := _make_modal_shell(756, 488, "BACKPACK", HollowUIStyle.RIBBON_PLUM)
	_backpack_root = sh["root"]

	# Top-right floating Coin Pouch & Close button overlapping top edge
	var top_right := HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -225
	top_right.offset_right = -20
	top_right.offset_top = 2
	top_right.offset_bottom = 36
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	_backpack_root.add_child(top_right)

	var coin_pill := HollowUIStyle.make_ivory_pill(12, 12, 4, true)
	_backpack_money_lbl = Label.new()
	_backpack_money_lbl.text = "$0"
	_backpack_money_lbl.add_theme_font_size_override("font_size", 14)
	_backpack_money_lbl.add_theme_color_override("font_color", Color(0.58, 0.36, 0.04))
	coin_pill.add_child(_backpack_money_lbl)
	top_right.add_child(coin_pill)

	var x_btn := HollowUIStyle.make_tactile_button("✕", "crimson", 32.0)
	x_btn.custom_minimum_size = Vector2(36, 32)
	x_btn.pressed.connect(func(): close_all_modals())
	top_right.add_child(x_btn)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	sh["card"].add_child(outer)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	outer.add_child(sp)

	# Category filter tabs row
	_backpack_tabs_row = HBoxContainer.new()
	_backpack_tabs_row.add_theme_constant_override("separation", 6)
	outer.add_child(_backpack_tabs_row)

	# 2-Column Body: Left 4x4 Visual Icon Slot Grid | Right Item Inspector
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	outer.add_child(cols)

	# Left Slot Grid Card
	var left_inset := HollowUIStyle.make_parchment_inset(14, 14, 14)
	left_inset.custom_minimum_size = Vector2(360, 0)
	left_inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left_inset)

	var grid_scroll := ScrollContainer.new()
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_inset.add_child(grid_scroll)

	_backpack_grid = GridContainer.new()
	_backpack_grid.columns = 4
	_backpack_grid.add_theme_constant_override("h_separation", 10)
	_backpack_grid.add_theme_constant_override("v_separation", 10)
	grid_scroll.add_child(_backpack_grid)

	# Right Item Inspector Card
	var right_inset := HollowUIStyle.make_parchment_inset(14, 16, 14)
	right_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right_inset)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	right_inset.add_child(iv)

	var icon_wrap := CenterContainer.new()
	var icon_frame := PanelContainer.new()
	icon_frame.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		HollowUIStyle.PARCHMENT_SLOT, HollowUIStyle.GOLD_TRIM, 14, 2, 3, 10, 10, 4, 2
	))
	icon_frame.custom_minimum_size = Vector2(96, 96)
	_backpack_insp_icon = TextureRect.new()
	_backpack_insp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backpack_insp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_backpack_insp_icon.custom_minimum_size = Vector2(74, 74)
	icon_frame.add_child(_backpack_insp_icon)
	icon_wrap.add_child(icon_frame)
	iv.add_child(icon_wrap)

	_backpack_insp_name = Label.new()
	_backpack_insp_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_insp_name.add_theme_font_size_override("font_size", 18)
	_backpack_insp_name.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	iv.add_child(_backpack_insp_name)

	_backpack_insp_cat = Label.new()
	_backpack_insp_cat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_insp_cat.add_theme_font_size_override("font_size", 11)
	_backpack_insp_cat.add_theme_color_override("font_color", HollowUIStyle.RIBBON_PLUM)
	iv.add_child(_backpack_insp_cat)

	_backpack_insp_desc = Label.new()
	_backpack_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_insp_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backpack_insp_desc.add_theme_font_size_override("font_size", 13)
	_backpack_insp_desc.add_theme_color_override("font_color", HollowUIStyle.INK_MID)
	iv.add_child(_backpack_insp_desc)

	_backpack_insp_stats = Label.new()
	_backpack_insp_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_insp_stats.add_theme_font_size_override("font_size", 12)
	_backpack_insp_stats.add_theme_color_override("font_color", HollowUIStyle.RIBBON_FOREST)
	iv.add_child(_backpack_insp_stats)

	_backpack_use_btn = HollowUIStyle.make_tactile_button("USE ITEM", "gold", 40.0)
	_backpack_use_btn.pressed.connect(func():
		if not _backpack_selected_id.is_empty():
			backpack_use_clicked.emit(_backpack_selected_id)
	)
	iv.add_child(_backpack_use_btn)

	_backpack_weapon_lbl = Label.new()
	_backpack_weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_weapon_lbl.add_theme_font_size_override("font_size", 11)
	_backpack_weapon_lbl.add_theme_color_override("font_color", HollowUIStyle.INK_SOFT)
	iv.add_child(_backpack_weapon_lbl)

func _build_shop_modal() -> void:
	var sh := _make_modal_shell(820, 500, "TRADER'S POST", HollowUIStyle.RIBBON_PLUM)
	_shop_root = sh["root"]
	_shop_title = sh["title"]

	var top_right := HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -240
	top_right.offset_right = -20
	top_right.offset_top = 2
	top_right.offset_bottom = 36
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	_shop_root.add_child(top_right)

	var coin_pill := HollowUIStyle.make_ivory_pill(12, 12, 4, true)
	_shop_money = Label.new()
	_shop_money.text = "$0"
	_shop_money.add_theme_font_size_override("font_size", 14)
	_shop_money.add_theme_color_override("font_color", Color(0.58, 0.36, 0.04))
	coin_pill.add_child(_shop_money)
	top_right.add_child(coin_pill)

	var x_btn := HollowUIStyle.make_tactile_button("✕", "crimson", 32.0)
	x_btn.custom_minimum_size = Vector2(36, 32)
	x_btn.pressed.connect(func(): close_all_modals())
	top_right.add_child(x_btn)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	sh["card"].add_child(root_box)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	root_box.add_child(sp)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_box.add_child(cols)

	# Buy Column
	var buy_card := HollowUIStyle.make_parchment_inset(14, 12, 12)
	buy_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(buy_card)

	var buy_col := VBoxContainer.new()
	buy_col.add_theme_constant_override("separation", 8)
	buy_card.add_child(buy_col)

	var buy_hdr := Label.new()
	buy_hdr.text = "BUY SUPPLIES & GEAR"
	buy_hdr.add_theme_font_size_override("font_size", 13)
	buy_hdr.add_theme_color_override("font_color", HollowUIStyle.RIBBON_INDIGO)
	buy_col.add_child(buy_hdr)

	var buy_scroll := ScrollContainer.new()
	buy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_buy_list = VBoxContainer.new()
	_shop_buy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_buy_list.add_theme_constant_override("separation", 8)
	buy_scroll.add_child(_shop_buy_list)
	buy_col.add_child(buy_scroll)

	# Sell Column
	var sell_card := HollowUIStyle.make_parchment_inset(14, 12, 12)
	sell_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(sell_card)

	var sell_col := VBoxContainer.new()
	sell_col.add_theme_constant_override("separation", 8)
	sell_card.add_child(sell_col)

	var sell_hdr := Label.new()
	sell_hdr.text = "SELL CATCH, MEAT & LOOT"
	sell_hdr.add_theme_font_size_override("font_size", 13)
	sell_hdr.add_theme_color_override("font_color", HollowUIStyle.RIBBON_FOREST)
	sell_col.add_child(sell_hdr)

	var sell_scroll := ScrollContainer.new()
	sell_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_sell_list = VBoxContainer.new()
	_shop_sell_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_sell_list.add_theme_constant_override("separation", 8)
	sell_scroll.add_child(_shop_sell_list)
	sell_col.add_child(sell_scroll)

func _build_dialogue_modal() -> void:
	var sh := _make_modal_shell(690, 420, "CONVERSATION", HollowUIStyle.RIBBON_FOREST)
	_dialogue_root = sh["root"]
	_dialogue_title = sh["title"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	var body_inset := HollowUIStyle.make_parchment_inset(12, 16, 14)
	body_inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body_inset)

	_dialogue_body = Label.new()
	_dialogue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_body.add_theme_font_size_override("font_size", 15)
	_dialogue_body.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	body_inset.add_child(_dialogue_body)

	_dialogue_choices = VBoxContainer.new()
	_dialogue_choices.add_theme_constant_override("separation", 8)
	vbox.add_child(_dialogue_choices)

func _build_journal_modal() -> void:
	var sh := _make_modal_shell(770, 500, "QUEST JOURNAL", HollowUIStyle.RIBBON_INDIGO)
	_journal_root = sh["root"]

	var x_btn := HollowUIStyle.make_tactile_button("✕", "crimson", 32.0)
	x_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	x_btn.offset_left = -56
	x_btn.offset_right = -20
	x_btn.offset_top = 2
	x_btn.offset_bottom = 34
	x_btn.pressed.connect(func(): close_all_modals())
	_journal_root.add_child(x_btn)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	_journal_tabs_row = HBoxContainer.new()
	_journal_tabs_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_journal_tabs_row)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_list = VBoxContainer.new()
	_journal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_journal_list)
	vbox.add_child(scroll)

func _build_finale_modal() -> void:
	var sh := _make_modal_shell(720, 440, "THE HOLLOW PACT — ASHES TO BLOOM", HollowUIStyle.RIBBON_FOREST)
	_finale_root = sh["root"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	var inset := HollowUIStyle.make_parchment_inset(14, 18, 16)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(inset)

	_finale_body = Label.new()
	_finale_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_finale_body.add_theme_font_size_override("font_size", 15)
	_finale_body.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	inset.add_child(_finale_body)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var cont_btn := HollowUIStyle.make_tactile_button("Explore Restored Valley [Esc]", "gold", 42.0)
	cont_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cont_btn.pressed.connect(func(): close_all_modals())
	btn_row.add_child(cont_btn)

	var new_btn := HollowUIStyle.make_tactile_button("Return to Title Screen", "plum", 42.0)
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_btn.pressed.connect(func(): return_to_title_requested.emit())
	btn_row.add_child(new_btn)

func _build_opening_narration() -> void:
	_narration_panel = HollowUIStyle.make_bronze_panel(14, 18, 10, true)
	_narration_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_narration_panel.offset_left = -280
	_narration_panel.offset_right = 280
	_narration_panel.offset_top = 74
	_narration_panel.offset_bottom = 138
	add_child(_narration_panel)

	_narration_label = Label.new()
	_narration_label.text = OPENING_LINES[0]
	_narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_label.add_theme_font_size_override("font_size", 13)
	_narration_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.78))
	_narration_panel.add_child(_narration_label)

## Startup expedition picker: all five levels shown, Level 1 open, 2–5 locked
## until the previous level's boss falls. Each card names its boss.
func _build_level_select() -> void:
	var sh := _make_modal_shell(640, 545, "SELECT EXPEDITION", HollowUIStyle.RIBBON_PLUM)
	_level_select_root = sh["root"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	vbox.add_child(sp)

	var hint := Label.new()
	hint.text = "Clear every monster in a level, then defeat its boss to open the next gate.\nYou defend the villagers — if the pack reaches them, fight it off first."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hint)

	_level_btns.clear()
	for lvl in range(1, 6):
		var btn := HollowUIStyle.make_tactile_button("LEVEL %d" % lvl, "gold" if lvl == 1 else "parchment", 52.0)
		var lv := lvl
		btn.pressed.connect(func():
			HollowAudio.play("ui_click", -5.0, 1.05)
			level_selected.emit(lv)
		)
		vbox.add_child(btn)
		_level_btns[lvl] = btn

	var hub_btn := HollowUIStyle.make_tactile_button("Explore the Revived City Hub", "plum", 40.0)
	hub_btn.pressed.connect(func():
		HollowAudio.play("ui_click", -5.0, 0.95)
		level_selected.emit(0)
	)
	vbox.add_child(hub_btn)

func refresh_level_select(state: Dictionary) -> void:
	_level_select_state = state
	var levels: Dictionary = state.get("levels", {})
	for lvl in range(1, 6):
		var btn: Button = _level_btns.get(lvl, null)
		if btn == null:
			continue
		var info: Dictionary = levels.get(lvl, {})
		var unlocked := bool(info.get("unlocked", lvl == 1))
		var completed := bool(info.get("completed", false))
		var boss_name := String(info.get("boss_name", ""))
		var short_name := String(info.get("short", "Level %d" % lvl))
		if completed:
			btn.text = "✓ Level %d: %s — CLEARED\nBoss: %s (replay)" % [lvl, short_name, boss_name]
			btn.disabled = false
		elif unlocked:
			btn.text = "Level %d: %s\nBoss: %s" % [lvl, short_name, boss_name]
			btn.disabled = false
		else:
			btn.text = "🔒 Level %d: %s — LOCKED\nDefeat the Level %d boss to open this gate." % [lvl, short_name, lvl - 1]
			btn.disabled = true

func open_level_select(state: Dictionary = {}) -> void:
	close_all_modals(false)
	level_select_open = true
	_modal_scrim.visible = true
	if _level_select_root != null:
		_level_select_root.visible = true
	refresh_level_select(state)
	if _prompt_panel != null:
		_prompt_panel.visible = false
	HollowUIStyle.pop_in(_level_select_root)

func _build_pause_menu() -> void:
	var sh := _make_modal_shell(410, 415, "GAME PAUSED", HollowUIStyle.RIBBON_PLUM)
	_pause_root = sh["root"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(sp)

	var btn_resume := HollowUIStyle.make_tactile_button("Resume Journey  [Esc]", "gold", 42.0)
	btn_resume.pressed.connect(func(): close_all_modals())
	vbox.add_child(btn_resume)

	var btn_save := HollowUIStyle.make_tactile_button("Save Progress", "plum", 40.0)
	btn_save.pressed.connect(func(): save_game_requested.emit())
	vbox.add_child(btn_save)

	_pause_load_btn = HollowUIStyle.make_tactile_button("Load Last Save", "parchment", 38.0)
	_pause_load_btn.pressed.connect(func(): load_game_requested.emit())
	vbox.add_child(_pause_load_btn)

	var btn_settings := HollowUIStyle.make_tactile_button("Settings  (Audio / Mouse / FOV)", "parchment", 38.0)
	btn_settings.pressed.connect(func(): open_settings("pause"))
	vbox.add_child(btn_settings)

	var btn_ctrl := HollowUIStyle.make_tactile_button("Controls Reference  [H]", "parchment", 38.0)
	btn_ctrl.pressed.connect(func(): toggle_controls_card())
	vbox.add_child(btn_ctrl)

	var btn_levels := HollowUIStyle.make_tactile_button("Expedition Levels (1-5)", "gold", 38.0)
	btn_levels.pressed.connect(func(): open_level_select(_level_select_state))
	vbox.add_child(btn_levels)

	var btn_title := HollowUIStyle.make_tactile_button("Return to Title Screen", "crimson", 38.0)
	btn_title.pressed.connect(func(): return_to_title_requested.emit())
	vbox.add_child(btn_title)

func _build_settings_modal() -> void:
	var sh := _make_modal_shell(540, 395, "SETTINGS", HollowUIStyle.RIBBON_INDIGO)
	_settings_root = sh["root"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	var inset := HollowUIStyle.make_parchment_inset(12, 16, 14)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(inset)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 14)
	inset.add_child(iv)

	# Master Volume
	var r1 := HBoxContainer.new()
	var l1 := Label.new()
	l1.text = "Master Volume"
	l1.custom_minimum_size = Vector2(150, 0)
	l1.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_val_lbl = Label.new()
	_vol_val_lbl.custom_minimum_size = Vector2(52, 0)
	_vol_val_lbl.add_theme_color_override("font_color", HollowUIStyle.RIBBON_PLUM)
	_vol_slider.value_changed.connect(func(v: float):
		HollowSave.master_volume = v
		_vol_val_lbl.text = "%d%%" % int(round(v * 100.0))
		settings_changed.emit()
	)
	r1.add_child(l1)
	r1.add_child(_vol_slider)
	r1.add_child(_vol_val_lbl)
	iv.add_child(r1)

	# Mouse Sensitivity
	var r2 := HBoxContainer.new()
	var l2 := Label.new()
	l2.text = "Mouse Sensitivity"
	l2.custom_minimum_size = Vector2(150, 0)
	l2.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0010
	_sens_slider.max_value = 0.0065
	_sens_slider.step = 0.0002
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_val_lbl = Label.new()
	_sens_val_lbl.custom_minimum_size = Vector2(52, 0)
	_sens_val_lbl.add_theme_color_override("font_color", HollowUIStyle.RIBBON_PLUM)
	_sens_slider.value_changed.connect(func(v: float):
		HollowSave.mouse_sensitivity = v
		_sens_val_lbl.text = "%.1fx" % (v / 0.0028)
		settings_changed.emit()
	)
	r2.add_child(l2)
	r2.add_child(_sens_slider)
	r2.add_child(_sens_val_lbl)
	iv.add_child(r2)

	# Camera FOV
	var r3 := HBoxContainer.new()
	var l3 := Label.new()
	l3.text = "Camera FOV"
	l3.custom_minimum_size = Vector2(150, 0)
	l3.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_fov_slider = HSlider.new()
	_fov_slider.min_value = 60.0
	_fov_slider.max_value = 92.0
	_fov_slider.step = 2.0
	_fov_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fov_val_lbl = Label.new()
	_fov_val_lbl.custom_minimum_size = Vector2(52, 0)
	_fov_val_lbl.add_theme_color_override("font_color", HollowUIStyle.RIBBON_PLUM)
	_fov_slider.value_changed.connect(func(v: float):
		HollowSave.camera_fov = v
		_fov_val_lbl.text = "%d°" % int(round(v))
		settings_changed.emit()
	)
	r3.add_child(l3)
	r3.add_child(_fov_slider)
	r3.add_child(_fov_val_lbl)
	iv.add_child(r3)

	# Judge / Sandbox Preview Shortcuts Toggle
	_judge_toggle = CheckButton.new()
	_judge_toggle.text = "Judge / Sandbox Shortcuts (T: +4h, F8: Lift Curse)"
	_judge_toggle.add_theme_font_size_override("font_size", 12)
	_judge_toggle.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	_judge_toggle.add_theme_color_override("font_hover_color", HollowUIStyle.INK_DARK)
	_judge_toggle.add_theme_color_override("font_pressed_color", HollowUIStyle.RIBBON_PLUM)
	_judge_toggle.toggled.connect(func(on: bool):
		HollowAudio.play("ui_tab", -7.0)
		HollowSave.judge_preview_mode = on
		settings_changed.emit()
	)
	iv.add_child(_judge_toggle)

	var back_btn := HollowUIStyle.make_tactile_button("Save & Return", "gold", 42.0)
	back_btn.pressed.connect(func():
		HollowSave.save_settings()
		_settings_root.visible = false
		settings_open = false
		if _settings_return_to == "title":
			open_title_screen()
		else:
			open_pause_menu()
	)
	vbox.add_child(back_btn)

func _build_controls_modal() -> void:
	var sh := _make_modal_shell(560, 380, "CONTROLS & SURVIVAL GUIDE", HollowUIStyle.RIBBON_INDIGO)
	_controls_modal_root = sh["root"]

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	sh["card"].add_child(vbox)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	var inset := HollowUIStyle.make_parchment_inset(12, 16, 14)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(inset)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	body.text = (
		"MOVEMENT & COMBAT\n"
		+ "  • WASD: Move / Row Swamp Boat     • Shift: Sprint     • Space: Jump\n"
		+ "  • LMB / F: 3-Hit Sword Combo (or Cast Line in Boat)     • Ctrl / C: Dodge Roll\n"
		+ "  • G: Draw / Sheath Blade     • V: Toggle 3rd / 1st Person Camera\n\n"
		+ "SURVIVAL & WORLD\n"
		+ "  • E: Interact, Enter Houses, Rescue Villagers, Board Boat, Sleep in Bed\n"
		+ "  • Tab / I: Open Backpack     • J: Open Quest Journal     • 1 / 2 / 3: Eat / Drink / Heal\n"
		+ "  • H: Toggle Quick Controls     • M: Mute Audio     • Esc: Pause Menu"
	)
	inset.add_child(body)

	var back_btn := HollowUIStyle.make_tactile_button("Back to Title", "gold", 40.0)
	back_btn.pressed.connect(func():
		_controls_modal_root.visible = false
		_modal_scrim.visible = false
		open_title_screen()
	)
	vbox.add_child(back_btn)

# ==============================================================================
# KENA-STYLE FULL-BLEED LIVE 3D TITLE SCREEN (REF 4)
# ==============================================================================

func _build_title_screen() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_overlay.visible = false
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title_overlay)

	# Soft left-edge atmospheric scrim ONLY — right ~68% is crystal-clear live 3D valley!
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var smat := ShaderMaterial.new()
	var ssh := Shader.new()
	ssh.code = TITLE_SCRIM_SHADER
	smat.shader = ssh
	scrim.material = smat
	_title_overlay.add_child(scrim)

	# Top-Left Hand-Painted Calligraphic Logo (fal RGBA PNG!)
	var logo_tex := HollowUIStyle.get_title_logo()
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.position = Vector2(46, 34)
		logo_rect.size = Vector2(420, 226)
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title_overlay.add_child(logo_rect)
	else:
		var fb := Label.new()
		fb.text = "THE HOLLOW PACT"
		fb.position = Vector2(64, 72)
		fb.add_theme_font_size_override("font_size", 42)
		fb.add_theme_color_override("font_color", HollowUIStyle.GOLD_BRIGHT)
		_title_overlay.add_child(fb)

	var tagline := Label.new()
	tagline.text = "SURVIVE THE VALLEY   •   BREAK THE CURSE"
	tagline.position = Vector2(66, 258)
	tagline.add_theme_font_size_override("font_size", 12)
	tagline.add_theme_color_override("font_color", Color(0.92, 0.86, 0.70, 0.88))
	tagline.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.80))
	tagline.add_theme_constant_override("outline_size", 2)
	tagline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(tagline)

	# Left-Aligned Sculpted Console Menu Stack (Kena signature!)
	var menu_stack := VBoxContainer.new()
	menu_stack.position = Vector2(60, 310)
	menu_stack.custom_minimum_size = Vector2(315, 0)
	menu_stack.add_theme_constant_override("separation", 10)
	_title_overlay.add_child(menu_stack)

	_title_continue_btn = HollowUIStyle.make_kena_menu_button("◆  Continue Journey", true)
	_title_continue_btn.pressed.connect(func(): continue_game_requested.emit())
	menu_stack.add_child(_title_continue_btn)

	_title_save_info = Label.new()
	_title_save_info.add_theme_font_size_override("font_size", 11)
	_title_save_info.add_theme_color_override("font_color", Color(0.84, 0.92, 0.82, 0.92))
	_title_save_info.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.05, 0.85))
	_title_save_info.add_theme_constant_override("outline_size", 2)
	menu_stack.add_child(_title_save_info)

	_title_new_btn = HollowUIStyle.make_kena_menu_button("New Game", false)
	_title_new_btn.pressed.connect(func(): new_game_requested.emit())
	menu_stack.add_child(_title_new_btn)

	var btn_set := HollowUIStyle.make_kena_menu_button("Options", false)
	btn_set.pressed.connect(func(): open_settings("title"))
	menu_stack.add_child(btn_set)

	var btn_ctrl := HollowUIStyle.make_kena_menu_button("Controls", false)
	btn_ctrl.pressed.connect(func():
		HollowAudio.play("ui_open", -7.0)
		_title_overlay.visible = false
		title_open = false
		_modal_scrim.visible = true
		_controls_modal_root.visible = true
		HollowUIStyle.pop_in(_controls_modal_root)
	)
	menu_stack.add_child(btn_ctrl)

	# Bottom-Left subtle prompt
	var b_hint := Label.new()
	b_hint.text = "Use Mouse to Select  •  Audio Enabled"
	b_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	b_hint.offset_left = 60
	b_hint.offset_top = -38
	b_hint.offset_bottom = -16
	b_hint.add_theme_font_size_override("font_size", 11)
	b_hint.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72, 0.72))
	b_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(b_hint)

	# Bottom-Right Kena-style subtle version stamp
	var ver := Label.new()
	ver.text = "Version 1.0"
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -160
	ver.offset_right = -28
	ver.offset_top = -38
	ver.offset_bottom = -16
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88, 0.85))
	ver.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.75))
	ver.add_theme_constant_override("outline_size", 2)
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(ver)

# ==============================================================================
# RUNTIME UPDATE & PUBLIC API
# ==============================================================================

func _process(delta: float) -> void:
	if _narration_panel != null and _narration_panel.visible:
		if title_open or (_alert_panel != null and _alert_panel.visible):
			_narration_panel.modulate.a = 0.0
		else:
			_narration_panel.modulate.a = 1.0
			_narration_t += delta
			var idx := int(floor(_narration_t / 4.2))
			if idx >= OPENING_LINES.size():
				_narration_panel.visible = false
			else:
				_narration_label.text = OPENING_LINES[idx]

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	if _perfect_dodge_timer > 0.0:
		_perfect_dodge_timer -= delta
		if _perfect_dodge_timer <= 0.0 and _perfect_dodge_panel != null:
			_perfect_dodge_panel.visible = false

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 2.2)

	if _vig_mat != null:
		var fat_ratio := clampf((HollowWorldState.fatigue - 80.0) / 20.0, 0.0, 1.0)
		_vig_mat.set_shader_parameter("fatigue_amount", fat_ratio)
		_vig_mat.set_shader_parameter("hit_amount", _hit_flash)
		_vig_mat.set_shader_parameter("underwater_amount", _underwater_fx)
		_vig_mat.set_shader_parameter("underwater_restored", 1.0 if HollowWorldState.world_transformed else 0.0)

func set_underwater(amount: float) -> void:
	_underwater_fx = lerpf(_underwater_fx, clampf(amount, 0.0, 1.0), 0.18)

func trigger_damage_flash() -> void:
	_hit_flash = 0.85

func set_sword_active(drawn: bool) -> void:
	if _sword_drawn_ui != drawn:
		_sword_drawn_ui = drawn
		_rebuild_hotbar()

func update_status(zone_name: String, piloting_boat: bool, quest_summary: String = "") -> void:
	var hr := int(floor(HollowWorldState.time_of_day))
	var mn := int(floor((HollowWorldState.time_of_day - float(hr)) * 60.0))
	var boat_tag := " [BOAT]" if piloting_boat else ""
	_day_zone_lbl.text = "  DAY %d • %02d:%02d  |  %s%s" % [
		HollowWorldState.day_number, hr, mn, zone_name.to_upper(), boat_tag
	]
	if _sun_dial != null:
		_sun_dial.time_of_day = HollowWorldState.time_of_day
	if _radar_control != null:
		_radar_control.is_night = HollowWorldState.is_night

	_money_pill_lbl.text = "$%d" % HollowWorldState.money
	var carried_rel := 0
	for rid in ["relic_1", "relic_2", "relic_3"]:
		if HollowWorldState.has_item(rid):
			carried_rel += 1
	var rel_cnt := mini(3, HollowWorldState.relics_placed + carried_rel)
	_relic_pill_lbl.text = "Relics %d/3" % rel_cnt

	if not HollowWorldState.active_job_title.is_empty():
		_stats_pill_lbl.text = "Job: %s" % HollowWorldState.active_job_title
	else:
		_stats_pill_lbl.text = "Fish %d • Hunt %d • Shifts %d" % [
			HollowWorldState.fish_caught_count,
			HollowWorldState.beasts_hunted_count,
			HollowWorldState.shifts_completed_count,
		]

	if not quest_summary.is_empty():
		var clean_q := quest_summary
		if clean_q.contains("->"):
			var parts := clean_q.split("->")
			clean_q = parts[parts.size() - 1].strip_edges()
		_quest_banner_lbl.text = "◆ %s" % clean_q

	_bars.hp = HollowWorldState.hp
	_bars.hunger = HollowWorldState.hunger
	_bars.stamina = HollowWorldState.stamina
	_bars.max_stamina = HollowWorldState.get_effective_max_stamina()
	_bars.fatigue = HollowWorldState.fatigue
	_bars.money = HollowWorldState.money
	_bars.weapon_label = HollowWorldState.get_weapon_name()
	_rebuild_hotbar()

func update_compass(player_pos: Vector3, player_yaw: float, markers: Array, primary_text: String, primary_color: Color = Color(0.98, 0.88, 0.44)) -> void:
	if _compass != null:
		_compass.player_pos = player_pos
		_compass.player_yaw = player_yaw
		_compass.markers = markers
		_compass.primary_text = primary_text
		_compass.primary_color = primary_color
	if _radar_control != null:
		_radar_control.player_pos = player_pos
		_radar_control.player_yaw = player_yaw
		_radar_control.markers = markers

func update_radar_enemies(enemy_positions: Array) -> void:
	if _radar_control != null:
		_radar_control.enemy_positions = enemy_positions

func toggle_controls_card() -> void:
	controls_expanded = not controls_expanded
	HollowAudio.play("ui_tab", -8.0)
	if _tr_controls_panel != null:
		_tr_controls_panel.visible = controls_expanded and not title_open

func set_gameplay_hud_visible(vis: bool) -> void:
	if _tl_cluster != null: _tl_cluster.visible = vis
	if _bl_panel != null: _bl_panel.visible = vis
	if _hotbar_panel != null: _hotbar_panel.visible = vis
	if _skills_panel != null: _skills_panel.visible = vis
	if _expedition_panel != null: _expedition_panel.visible = vis
	if _radar_control != null: _radar_control.visible = vis
	if _compass_panel != null: _compass_panel.visible = vis
	if _tr_pill != null: _tr_pill.visible = vis
	if _tr_controls_panel != null: _tr_controls_panel.visible = vis and controls_expanded
	if _crosshair != null: _crosshair.visible = vis
	if not vis:
		_prompt_panel.visible = false
		_toast_panel.visible = false
		if _boss_panel != null: _boss_panel.visible = false
		if _perfect_dodge_panel != null: _perfect_dodge_panel.visible = false

func update_boss_bar(vis: bool, boss_name: String, cur_hp: float, max_hp_v: float) -> void:
	if _boss_panel == null:
		return
	_boss_panel.visible = vis and not title_open
	if _boss_panel.visible and _alert_panel != null:
		_alert_panel.visible = false
	if vis:
		_boss_name_lbl.text = "BOSS: %s" % boss_name.to_upper()
		_boss_hp_bar.max_value = maxf(1.0, max_hp_v)
		_boss_hp_bar.value = clampf(cur_hp, 0.0, max_hp_v)
		_boss_hp_lbl.text = "%d / %d" % [int(ceil(cur_hp)), int(round(max_hp_v))]

func update_expedition_tracker(state: Dictionary) -> void:
	_level_select_state = state
	if level_select_open:
		refresh_level_select(state)
	if _exp_mode_lbl == null or _exp_obj_lbl == null:
		return
	var is_n := bool(state.get("is_night", HollowWorldState.is_night))
	_exp_mode_lbl.text = ("NIGHT MODE  (2x LOOT!)  •  [T] Day" if is_n else "DAY MODE  (1x Loot)  •  [T] Night")
	_exp_mode_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 1.0) if is_n else HollowUIStyle.GOLD_BRIGHT)
	var alvl := int(state.get("active_level", 0))
	var k := int(state.get("kills", 0))
	var q := int(state.get("quota", 8))
	var w_ok := bool(state.get("wagon_saved", false))
	var b_ok := bool(state.get("boss_defeated", false))
	var b_name := String(state.get("boss_name", "Alpha Pack Beast"))
	var xp_v := int(state.get("xp", 0))
	var csaved := int(state.get("citizens_saved", 0))
	if alvl == 0:
		var lp_all: Dictionary = state.get("level_progress", {})
		var lines := PackedStringArray(["CITY DEFENSE (XP:%d • Saved:%d)" % [xp_v, csaved]])
		for i in range(1, 6):
			var d: Dictionary = lp_all.get(i, {})
			var mk := "✓" if bool(d.get("completed", false)) else "○"
			lines.append("%s [F%d] L%d: %s" % [mk, i, i, String(HollowBiomes.BIOME_DEFS[i]["short"])])
		_exp_obj_lbl.text = "\n".join(lines)
	elif alvl == 1:
		_exp_obj_lbl.text = "L1: SHADOW FERN TRAIL (XP: %d)\n%s Slay Monsters: %d/%d\n%s Save Supply Wagon\n%s Defeat %s\n[F6] Return to City Hub" % [
			xp_v, "✓" if k >= q else "○", mini(k, q), q,
			"✓" if w_ok else "○", "✓" if b_ok else "○", b_name
		]
	else:
		_exp_obj_lbl.text = "L%d: %s (XP: %d)\n%s Slay Monsters: %d/%d\n%s Defeat %s\n[F6] Return to City Hub" % [
			alvl, String(HollowBiomes.BIOME_DEFS[alvl]["short"]).to_upper(), xp_v,
			"✓" if k >= q else "○", mini(k, q), q,
			"✓" if b_ok else "○", b_name
		]

func update_combat_skills(cs: Dictionary) -> void:
	if _skills_lbl == null:
		return
	var h_cd := float(cs.get("heavy_cd", 0.0))
	var ult := float(cs.get("ult_charge", 0.0))
	var blk := bool(cs.get("is_blocking", false))
	var emp := bool(cs.get("empowered", false))
	var pots := int(cs.get("potions", 0))
	var h_txt := "READY" if h_cd <= 0.05 else "%.1fs" % h_cd
	var blk_txt := "GUARDING!" if blk else "Block/Parry"
	var energy := float(cs.get("energy", ult))
	var susp_txt := "  ☁ SKY-SUSPENDED!" if bool(cs.get("suspending", false)) else ""
	var ult_txt := "★ CRIMSON FINISHER READY!" if energy >= 100.0 else "ENERGY %d%%" % int(round(energy))
	var emp_tag := "  ★ 2.5x CRIT!" if emp else ""
	_skills_lbl.text = "[LMB] Combo  |  [RMB/F] %s  |  [X] Cleave: %s  |  [Q] %s  |  [R] Pot (%d)%s%s" % [
		blk_txt, h_txt, ult_txt, pots, emp_tag, susp_txt
	]
	if ult >= 100.0:
		_skills_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.42))
	elif emp or blk:
		_skills_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.36))
	else:
		_skills_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80))

func trigger_perfect_dodge_flash() -> void:
	if _perfect_dodge_panel != null and not title_open:
		_perfect_dodge_panel.visible = true
		_perfect_dodge_timer = 1.45

func restart_opening_narration() -> void:
	_narration_t = 0.0
	if _narration_panel != null:
		_narration_label.text = OPENING_LINES[0]
		_narration_panel.visible = true

func open_title_screen() -> void:
	close_all_modals(false)
	title_open = true
	_title_overlay.visible = true
	_modal_scrim.visible = false
	set_gameplay_hud_visible(false)
	var has_s := HollowSave.has_save()
	_title_continue_btn.visible = has_s
	_title_save_info.visible = has_s
	_title_new_btn.text = "New Game" if has_s else "◆  New Game"
	if has_s:
		var info := HollowSave.get_save_summary()
		var state_txt := "Restored" if bool(info.get("transformed", false)) else "Cursed"
		_title_save_info.text = "    Day %d  •  $%d  •  Relics %d/3  (%s)" % [
			int(info.get("day", 1)),
			int(info.get("money", 0)),
			int(info.get("relics", 0)),
			state_txt,
		]

func close_title_screen() -> void:
	title_open = false
	if _title_overlay != null:
		_title_overlay.visible = false
	set_gameplay_hud_visible(true)

func open_pause_menu() -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	pause_open = true
	_modal_scrim.visible = true
	_pause_root.visible = true
	_pause_load_btn.disabled = not HollowSave.has_save()
	_prompt_panel.visible = false
	if _toast_panel != null:
		_toast_panel.visible = false
	HollowUIStyle.pop_in(_pause_root)

func open_settings(return_to: String = "pause") -> void:
	HollowAudio.play("ui_open", -7.0)
	_settings_return_to = return_to
	_pause_root.visible = false
	pause_open = false
	if return_to == "title":
		_title_overlay.visible = false
		title_open = false
	settings_open = true
	_modal_scrim.visible = true
	_settings_root.visible = true
	_vol_slider.set_value_no_signal(HollowSave.master_volume)
	_vol_val_lbl.text = "%d%%" % int(round(HollowSave.master_volume * 100.0))
	_sens_slider.set_value_no_signal(HollowSave.mouse_sensitivity)
	_sens_val_lbl.text = "%.1fx" % (HollowSave.mouse_sensitivity / 0.0028)
	_fov_slider.set_value_no_signal(HollowSave.camera_fov)
	_fov_val_lbl.text = "%d°" % int(round(HollowSave.camera_fov))
	if _judge_toggle != null:
		_judge_toggle.set_pressed_no_signal(HollowSave.judge_preview_mode)
	HollowUIStyle.pop_in(_settings_root)

func close_settings() -> void:
	HollowSave.save_settings()
	if _settings_root != null:
		_settings_root.visible = false
	settings_open = false
	if _settings_return_to == "title":
		open_title_screen()
	else:
		open_pause_menu()

func set_prompt(text: String) -> void:
	if text.is_empty() or is_modal_open() or _fishing_panel.visible:
		_prompt_panel.visible = false
	else:
		_prompt_label.text = text
		_prompt_panel.visible = true

func set_alert_banner(text: String) -> void:
	if text.is_empty() or (_boss_panel != null and _boss_panel.visible):
		_alert_panel.visible = false
	else:
		_alert_label.text = text
		_alert_panel.visible = true

func show_toast(message: String, duration: float = 4.0) -> void:
	if message.is_empty():
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = duration

func show_fishing_bar(visible_flag: bool, cursor: float = 0.0, band_lo: float = 0.36, band_hi: float = 0.64) -> void:
	_fishing_panel.visible = visible_flag
	if visible_flag:
		_fishing_bar.cursor = cursor
		_fishing_bar.band_lo = band_lo
		_fishing_bar.band_hi = band_hi
		_fishing_bar.queue_redraw()
		_prompt_panel.visible = false

func show_inspect(title: String, body: String) -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	_inspect_title.text = title.to_upper()
	_inspect_body.text = body
	_modal_scrim.visible = true
	_inspect_root.visible = true
	_prompt_panel.visible = false
	inspect_open = true
	HollowUIStyle.pop_in(_inspect_root)

func close_inspect() -> void:
	if inspect_open:
		_inspect_root.visible = false
		_modal_scrim.visible = false
		inspect_open = false
		modal_closed.emit()

func open_shop(shop_id: String) -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	_current_shop_id = shop_id
	shop_open = true
	_modal_scrim.visible = true
	_shop_root.visible = true
	_prompt_panel.visible = false
	refresh_shop()
	HollowUIStyle.pop_in(_shop_root)

func _make_shop_row(item_id: String, subtitle: String, btn_label: String, btn_variant: String, btn_disabled: bool, on_press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		HollowUIStyle.PARCHMENT_BG, HollowUIStyle.PARCHMENT_BORDER, 11, 1, 2, 10, 8, 2, 1
	))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	# Framed fal item icon
	var icon_box := PanelContainer.new()
	icon_box.add_theme_stylebox_override("panel", HollowUIStyle.make_stylebox(
		HollowUIStyle.PARCHMENT_SLOT, HollowUIStyle.PARCHMENT_BORDER, 9, 1, 2, 5, 5, 0, 0
	))
	icon_box.custom_minimum_size = Vector2(46, 46)
	var tr := TextureRect.new()
	tr.texture = HollowUIStyle.get_item_icon(item_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(36, 36)
	icon_box.add_child(tr)
	row.add_child(icon_box)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	var name_l := Label.new()
	name_l.text = HollowItems.item_name(item_id)
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.add_theme_color_override("font_color", HollowUIStyle.INK_DARK)
	text_col.add_child(name_l)
	var desc_l := Label.new()
	desc_l.text = subtitle
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 11)
	desc_l.add_theme_color_override("font_color", HollowUIStyle.INK_MID)
	text_col.add_child(desc_l)
	row.add_child(text_col)

	var btn := HollowUIStyle.make_tactile_button(btn_label, btn_variant, 34.0)
	btn.custom_minimum_size = Vector2(92, 34)
	btn.disabled = btn_disabled
	btn.pressed.connect(on_press)
	row.add_child(btn)
	return card

func refresh_shop() -> void:
	if not shop_open or _current_shop_id.is_empty():
		return
	var def := HollowShop.get_shop_def(_current_shop_id)
	_shop_title.text = String(def.get("title", "SHOP")).to_upper()
	_shop_money.text = "$%d" % HollowWorldState.money

	for c in _shop_buy_list.get_children():
		c.queue_free()
	for c in _shop_sell_list.get_children():
		c.queue_free()

	for item_id in def.get("buy_stock", []):
		var id_str := String(item_id)
		var price := HollowShop.get_buy_price(_current_shop_id, id_str)
		var desc := String(HollowItems.get_def(id_str).get("desc", ""))
		var row := _make_shop_row(
			id_str, desc, "Buy $%d" % price, "gold",
			HollowWorldState.money < price,
			func(): shop_buy_clicked.emit(_current_shop_id, id_str)
		)
		_shop_buy_list.add_child(row)

	var any_sell := false
	for item_id in def.get("sell_accepts", []):
		var id_str := String(item_id)
		var qty := int(HollowWorldState.inventory.get(id_str, 0))
		if qty <= 0:
			continue
		any_sell = true
		var price := HollowShop.get_sell_price(_current_shop_id, id_str)
		var row := _make_shop_row(
			id_str, "In Backpack: x%d" % qty, "Sell +$%d" % price, "forest",
			false,
			func(): shop_sell_clicked.emit(_current_shop_id, id_str)
		)
		_shop_sell_list.add_child(row)

	if not any_sell:
		var empty := Label.new()
		empty.text = "No sellable fish, meat, or pelts in your backpack."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", HollowUIStyle.INK_SOFT)
		_shop_sell_list.add_child(empty)

func open_backpack() -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	backpack_open = true
	_modal_scrim.visible = true
	_backpack_root.visible = true
	_prompt_panel.visible = false
	_rebuild_hotbar()
	refresh_backpack()
	HollowUIStyle.pop_in(_backpack_root)

func _item_matches_tab(item_id: String, tab: String) -> bool:
	if tab == "all":
		return true
	var cat := String(HollowItems.get_def(item_id).get("category", ""))
	if tab == "gear":
		return cat == "weapon" or cat == "gear" or cat == "relic"
	return cat == tab

func refresh_backpack() -> void:
	if not backpack_open:
		return
	_backpack_money_lbl.text = "$%d" % HollowWorldState.money
	_backpack_weapon_lbl.text = "Equipped: %s  •  Quick Keys: [1] Eat  [2] Drink  [3] Heal" % HollowWorldState.get_weapon_name()

	# Rebuild category tabs
	for c in _backpack_tabs_row.get_children():
		c.queue_free()
	var tabs := [
		{"id": "all", "lbl": "All"},
		{"id": "food", "lbl": "Food"},
		{"id": "drink", "lbl": "Drinks"},
		{"id": "medical", "lbl": "Medical"},
		{"id": "gear", "lbl": "Gear & Relics"},
		{"id": "loot", "lbl": "Loot"},
	]
	for t in tabs:
		var tid := String(t["id"])
		var tb := HollowUIStyle.make_category_tab(String(t["lbl"]), _backpack_category == tid)
		tb.pressed.connect(func():
			_backpack_category = tid
			refresh_backpack()
		)
		_backpack_tabs_row.add_child(tb)

	# Collect filtered items
	var filtered: Array = []
	for k in HollowWorldState.inventory.keys():
		var id_str := String(k)
		var qty := int(HollowWorldState.inventory[id_str])
		if qty > 0 and _item_matches_tab(id_str, _backpack_category):
			filtered.append(id_str)

	if not filtered.has(_backpack_selected_id):
		_backpack_selected_id = String(filtered[0]) if not filtered.is_empty() else ""

	# Rebuild 4x4 visual icon slot grid (always show at least 16 sculpted slots like Ref 2!)
	for c in _backpack_grid.get_children():
		c.queue_free()

	var slot_count := maxi(16, ((filtered.size() + 3) / 4) * 4)
	for i in range(slot_count):
		if i < filtered.size():
			var id_str := String(filtered[i])
			var qty := int(HollowWorldState.inventory.get(id_str, 0))
			var tile := HollowUIStyle.make_slot_tile(
				HollowUIStyle.get_item_icon(id_str),
				qty,
				id_str == _backpack_selected_id,
				"",
				"",
				Vector2(74, 74),
				false,
				false
			)
			tile.pressed.connect(func():
				_backpack_selected_id = id_str
				refresh_backpack()
			)
			_backpack_grid.add_child(tile)
		else:
			var empty_tile := HollowUIStyle.make_slot_tile(null, -1, false, "", "", Vector2(74, 74), false, true)
			_backpack_grid.add_child(empty_tile)

	_update_backpack_inspector()

func _update_backpack_inspector() -> void:
	if _backpack_selected_id.is_empty() or int(HollowWorldState.inventory.get(_backpack_selected_id, 0)) <= 0:
		_backpack_insp_icon.texture = HollowUIStyle.get_item_icon("backpack")
		_backpack_insp_icon.modulate = Color(0.75, 0.70, 0.62, 0.55)
		_backpack_insp_name.text = "Backpack Empty"
		_backpack_insp_cat.text = "GATHER SUPPLIES"
		_backpack_insp_desc.text = "Fish in the swamp, hunt wild game in the Deep Woods, or trade with survivors in the village to stock your pack."
		_backpack_insp_stats.text = ""
		_backpack_use_btn.text = "NO ITEM SELECTED"
		_backpack_use_btn.disabled = true
		return

	var d := HollowItems.get_def(_backpack_selected_id)
	var qty := int(HollowWorldState.inventory.get(_backpack_selected_id, 0))
	_backpack_insp_icon.texture = HollowUIStyle.get_item_icon(_backpack_selected_id)
	_backpack_insp_icon.modulate = Color.WHITE
	_backpack_insp_name.text = "%s (x%d)" % [HollowItems.item_name(_backpack_selected_id), qty]
	_backpack_insp_cat.text = String(d.get("category", "item")).to_upper()
	_backpack_insp_desc.text = String(d.get("desc", ""))

	var stats: PackedStringArray = []
	if float(d.get("hp", 0.0)) > 0.0: stats.append("+%d HP" % int(d["hp"]))
	if float(d.get("hunger", 0.0)) > 0.0: stats.append("+%d Hunger" % int(d["hunger"]))
	if float(d.get("stamina", 0.0)) > 0.0: stats.append("+%d Stamina" % int(d["stamina"]))
	if float(d.get("fatigue", 0.0)) < 0.0: stats.append("%d Fatigue" % int(d["fatigue"]))
	if float(d.get("damage", 0.0)) > 0.0: stats.append("%d Attack DMG" % int(d["damage"]))
	if int(d.get("sell", 0)) > 0: stats.append("Sell Value: $%d" % int(d["sell"]))
	_backpack_insp_stats.text = "   •   ".join(stats)

	if HollowItems.is_consumable(_backpack_selected_id):
		_backpack_use_btn.text = "USE %s" % HollowItems.item_name(_backpack_selected_id).to_upper()
		_backpack_use_btn.disabled = false
	elif String(d.get("category", "")) == "relic":
		_backpack_use_btn.text = "PLACE AT THE TOWER"
		_backpack_use_btn.disabled = true
	else:
		_backpack_use_btn.text = "TRADE AT TRADER'S POST"
		_backpack_use_btn.disabled = true

func open_dialogue(data: Dictionary) -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	dialogue_open = true
	_modal_scrim.visible = true
	_dialogue_root.visible = true
	_prompt_panel.visible = false
	_dialogue_title.text = "%s  •  %s" % [
		String(data.get("title", "SURVIVOR")).to_upper(),
		String(data.get("role", "")).to_upper(),
	]
	_dialogue_body.text = String(data.get("body", ""))
	for c in _dialogue_choices.get_children():
		c.queue_free()
	var idx := 0
	for ch in data.get("choices", []):
		var choice_dict: Dictionary = ch
		var variant := "gold" if idx == 0 else "parchment"
		var btn := HollowUIStyle.make_tactile_button(String(choice_dict.get("label", "Continue")), variant, 38.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func(): dialogue_choice_clicked.emit(choice_dict))
		_dialogue_choices.add_child(btn)
		idx += 1
	HollowUIStyle.pop_in(_dialogue_root)

func open_journal(qm: HollowQuestManager) -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -7.0)
	_last_qm = qm
	journal_open = true
	_modal_scrim.visible = true
	_journal_root.visible = true
	_prompt_panel.visible = false
	_rebuild_hotbar()
	_refresh_journal()
	HollowUIStyle.pop_in(_journal_root)

func _refresh_journal() -> void:
	for c in _journal_tabs_row.get_children():
		c.queue_free()
	for t in [{"id": "all", "lbl": "All Quests"}, {"id": "active", "lbl": "Active"}, {"id": "done", "lbl": "Completed"}]:
		var tid := String(t["id"])
		var tb := HollowUIStyle.make_category_tab(String(t["lbl"]), _journal_filter == tid)
		tb.pressed.connect(func():
			_journal_filter = tid
			_refresh_journal()
		)
		_journal_tabs_row.add_child(tb)

	for c in _journal_list.get_children():
		c.queue_free()
	if _last_qm == null:
		return

	for qd in _last_qm.quest_defs:
		var qid := String(qd["quest_id"])
		var st := _last_qm.get_status(qid)
		if _journal_filter == "active" and st != HollowQuestManager.Status.ACTIVE:
			continue
		if _journal_filter == "done" and st != HollowQuestManager.Status.COMPLETED:
			continue

		var card := HollowUIStyle.make_parchment_inset(12, 14, 10)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var tag := "ACTIVE" if st == HollowQuestManager.Status.ACTIVE else ("COMPLETED" if st == HollowQuestManager.Status.COMPLETED else "LOCKED")
		var badge_col := HollowUIStyle.RIBBON_PLUM if st == HollowQuestManager.Status.ACTIVE else (HollowUIStyle.RIBBON_FOREST if st == HollowQuestManager.Status.COMPLETED else HollowUIStyle.INK_SOFT)

		var hdr := Label.new()
		hdr.text = "[%s]  %s  (%s)" % [tag, String(qd["title"]), String(qd["type"])]
		hdr.add_theme_font_size_override("font_size", 14)
		hdr.add_theme_color_override("font_color", badge_col)
		cv.add_child(hdr)

		var summ := Label.new()
		summ.text = String(qd["summary"])
		summ.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summ.add_theme_font_size_override("font_size", 12)
		summ.add_theme_color_override("font_color", HollowUIStyle.INK_MID)
		cv.add_child(summ)

		if st == HollowQuestManager.Status.ACTIVE:
			for o in qd.get("objectives", []):
				var done := _last_qm.is_objective_done(o)
				var ol := Label.new()
				ol.text = "  %s  %s" % ["✓" if done else "◆", String(o["label"])]
				ol.add_theme_font_size_override("font_size", 12)
				ol.add_theme_color_override("font_color", HollowUIStyle.RIBBON_FOREST if done else HollowUIStyle.INK_DARK)
				cv.add_child(ol)

		_journal_list.add_child(card)

func show_finale_epilogue(summary: Dictionary) -> void:
	close_all_modals(false)
	HollowAudio.play("ui_open", -6.0)
	finale_open = true
	_modal_scrim.visible = true
	_finale_root.visible = true
	_prompt_panel.visible = false
	var trader_line := "The Trader stood beside you as an ally." if bool(summary.get("trader_allied", false)) else "You broke past the Trader's hesitation alone."
	_finale_body.text = (
		"All three Relic Ornaments shine atop The Tower. The cursed grey fog shatters in real time, "
		+ "giving way to bright blue skies, clear waterways, lush green hills, and every survivor you saved celebrating across the valley.\n\n"
		+ "Days Survived: %d   •   Survivors Rescued: %d\n"
		+ "Swamp Fish Caught: %d   •   Woods Beasts Hunted: %d   •   Shifts Worked: %d\n"
		+ "Final Savings: $%d\n%s"
	) % [
		int(summary.get("days", 1)),
		int(summary.get("saved_npcs", 0)),
		int(summary.get("fish_caught", 0)),
		int(summary.get("beasts_hunted", 0)),
		int(summary.get("shifts_worked", 0)),
		int(summary.get("money", 0)),
		trader_line,
	]
	HollowUIStyle.pop_in(_finale_root)

func close_all_modals(emit_signal: bool = true) -> void:
	var was_open := is_modal_open()
	if _modal_scrim != null: _modal_scrim.visible = false
	if _inspect_root != null: _inspect_root.visible = false
	if _shop_root != null: _shop_root.visible = false
	if _backpack_root != null: _backpack_root.visible = false
	if _dialogue_root != null: _dialogue_root.visible = false
	if _journal_root != null: _journal_root.visible = false
	if _finale_root != null: _finale_root.visible = false
	if _pause_root != null: _pause_root.visible = false
	if _settings_root != null: _settings_root.visible = false
	if _controls_modal_root != null: _controls_modal_root.visible = false
	if _level_select_root != null: _level_select_root.visible = false
	if _title_overlay != null: _title_overlay.visible = false
	inspect_open = false
	shop_open = false
	backpack_open = false
	dialogue_open = false
	journal_open = false
	finale_open = false
	pause_open = false
	settings_open = false
	level_select_open = false
	title_open = false
	set_gameplay_hud_visible(true)
	_rebuild_hotbar()
	if emit_signal and was_open:
		modal_closed.emit()
