class_name HollowUIStyle
extends RefCounted
## Console-Grade Game UI Style Kit & Tactile Widget Factory for The Hollow Pact.
## Combines the visual language of:
## - Kena: Bridge of Spirits (Full-bleed live 3D startup, left-aligned sculpted menu stack)
## - Outlanders (Top-left Sun/Moon horizon dial + clean warm ivory pill cluster)
## - My Time at Sandrock (Ornate antique-bronze tactile hotbar + circular brass radar minimap)
## - Warm Parchment RPG Modals (Cream parchment cards, overlapping plum/indigo ribbon banners,
##   4x4 illustrated icon grids, category tabs, and side item inspector)

const PARCHMENT_BG := Color(0.984, 0.953, 0.875, 0.98)
const PARCHMENT_INNER := Color(0.955, 0.910, 0.800, 0.98)
const PARCHMENT_SLOT := Color(0.918, 0.858, 0.735, 0.98)
const PARCHMENT_SLOT_HOVER := Color(0.992, 0.958, 0.865, 1.0)
const PARCHMENT_BORDER := Color(0.800, 0.700, 0.500, 0.96)
const PARCHMENT_SHADOW_RIM := Color(0.660, 0.555, 0.375, 0.98)

const INK_DARK := Color(0.215, 0.160, 0.120, 1.0)
const INK_MID := Color(0.420, 0.340, 0.265, 1.0)
const INK_SOFT := Color(0.560, 0.485, 0.400, 1.0)

const RIBBON_PLUM := Color(0.325, 0.165, 0.267, 0.99)
const RIBBON_PLUM_DARK := Color(0.215, 0.095, 0.175, 1.0)
const RIBBON_INDIGO := Color(0.247, 0.286, 0.502, 0.99)
const RIBBON_INDIGO_DARK := Color(0.155, 0.185, 0.355, 1.0)
const RIBBON_FOREST := Color(0.180, 0.375, 0.275, 0.99)
const RIBBON_CRIMSON := Color(0.540, 0.150, 0.150, 0.99)

const BRONZE_DARK := Color(0.125, 0.105, 0.088, 0.92)
const BRONZE_MID := Color(0.215, 0.178, 0.135, 0.94)
const BRONZE_SLOT := Color(0.175, 0.145, 0.115, 0.94)
const GOLD_TRIM := Color(0.865, 0.715, 0.355, 0.96)
const GOLD_BRIGHT := Color(0.995, 0.905, 0.560, 1.0)
const GOLD_BUTTON := Color(0.845, 0.645, 0.235, 1.0)
const GOLD_BUTTON_HOVER := Color(0.935, 0.745, 0.315, 1.0)
const GOLD_BUTTON_DARK := Color(0.615, 0.440, 0.135, 1.0)

const PILL_IVORY := Color(0.976, 0.955, 0.902, 0.94)
const PILL_BORDER := Color(0.785, 0.715, 0.565, 0.92)
const IVORY_TEXT := Color(0.985, 0.965, 0.915, 1.0)

const ICON_MAP := {
	"fish_perch": "fish_perch",
	"fish_catfish": "fish_perch",
	"cooked_fish": "cooked_fish",
	"island_stew": "cooked_fish",
	"raw_meat": "raw_meat",
	"cooked_meat": "cooked_meat",
	"water_flask": "water_flask",
	"tavern_ale": "water_flask",
	"swamp_brew": "swamp_brew",
	"bandage": "bandage",
	"medicine": "medicine",
	"hunting_knife": "hunting_knife",
	"iron_blade": "iron_blade",
	"sword": "iron_blade",
	"pelt": "pelt",
	"supply_crate": "supply_crate",
	"rope": "supply_crate",
	"hunting_snare": "supply_crate",
	"backpack": "supply_crate",
	"relic_1": "relic",
	"relic_2": "relic",
	"relic_3": "relic",
	"relic": "relic",
	"key": "key",
	"quests": "key",
	"fishing_rod": "fishing_rod",
	"lantern": "lantern",
}

static var _icon_cache: Dictionary = {}
static var _title_logo_cache: Texture2D = null

static func get_item_icon(item_id: String) -> Texture2D:
	var key := String(ICON_MAP.get(item_id, "supply_crate"))
	if _icon_cache.has(key):
		return _icon_cache[key] as Texture2D
	var path := "res://assets/hollow_pact/ui/icons/%s.png" % key
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_icon_cache[key] = tex
			return tex
	return null

static func get_title_logo() -> Texture2D:
	if _title_logo_cache != null:
		return _title_logo_cache
	var path := "res://assets/hollow_pact/ui/title_logo.png"
	if ResourceLoader.exists(path):
		_title_logo_cache = load(path) as Texture2D
	return _title_logo_cache

static func make_stylebox(
	bg: Color,
	border: Color,
	radius: int = 12,
	border_w: int = 2,
	bottom_lip: int = 3,
	pad_h: int = 14,
	pad_v: int = 10,
	shadow_sz: int = 10,
	shadow_y: int = 4
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = maxi(border_w, bottom_lip)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_sz > 0:
		sb.shadow_color = Color(0.04, 0.03, 0.02, 0.34)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0, shadow_y)
	sb.anti_aliasing = true
	return sb

static func make_parchment_card(radius: int = 18, pad_h: int = 22, pad_v: int = 18) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := make_stylebox(PARCHMENT_BG, PARCHMENT_BORDER, radius, 2, 5, pad_h, pad_v, 22, 8)
	sb.shadow_color = Color(0.05, 0.03, 0.02, 0.46)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	return pc

static func make_parchment_inset(radius: int = 12, pad_h: int = 12, pad_v: int = 10) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := make_stylebox(PARCHMENT_INNER, PARCHMENT_BORDER, radius, 1, 2, pad_h, pad_v, 0, 0)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

static func make_bronze_panel(radius: int = 12, pad_h: int = 12, pad_v: int = 8, ignore_mouse: bool = true) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := make_stylebox(BRONZE_DARK, GOLD_TRIM, radius, 2, 3, pad_h, pad_v, 10, 4)
	sb.shadow_color = Color(0.02, 0.02, 0.03, 0.45)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE if ignore_mouse else Control.MOUSE_FILTER_STOP
	return pc

static func make_ivory_pill(radius: int = 18, pad_h: int = 14, pad_v: int = 6, ignore_mouse: bool = true) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := make_stylebox(PILL_IVORY, PILL_BORDER, radius, 2, 3, pad_h, pad_v, 8, 3)
	sb.shadow_color = Color(0.06, 0.05, 0.03, 0.28)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE if ignore_mouse else Control.MOUSE_FILTER_STOP
	return pc

static func make_ribbon_banner(title: String, bg: Color = RIBBON_PLUM) -> PanelContainer:
	var pc := PanelContainer.new()
	var dark_edge := bg.darkened(0.32)
	var sb := make_stylebox(bg, dark_edge, 13, 2, 4, 20, 7, 10, 4)
	sb.shadow_color = Color(0.06, 0.03, 0.04, 0.42)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.name = "TitleLabel"
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", IVORY_TEXT)
	lbl.add_theme_color_override("font_shadow_color", Color(0.08, 0.04, 0.05, 0.65))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	pc.add_child(lbl)
	return pc

static func attach_button_sfx(btn: Button, click_sfx: String = "ui_click") -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			HollowAudio.play("ui_hover", -10.0)
	)
	btn.pressed.connect(func():
		HollowAudio.play(click_sfx, -5.0)
	)

static func make_tactile_button(label: String, variant: String = "gold", min_height: float = 38.0, click_sfx: String = "ui_click") -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, min_height)
	btn.add_theme_font_size_override("font_size", 14)

	var bg: Color
	var hover: Color
	var press: Color
	var rim: Color
	var fg: Color
	match variant:
		"plum":
			bg = RIBBON_PLUM
			hover = RIBBON_PLUM.lightened(0.14)
			press = RIBBON_PLUM_DARK
			rim = RIBBON_PLUM_DARK
			fg = IVORY_TEXT
		"indigo":
			bg = RIBBON_INDIGO
			hover = RIBBON_INDIGO.lightened(0.14)
			press = RIBBON_INDIGO_DARK
			rim = RIBBON_INDIGO_DARK
			fg = IVORY_TEXT
		"forest":
			bg = RIBBON_FOREST
			hover = RIBBON_FOREST.lightened(0.14)
			press = RIBBON_FOREST.darkened(0.22)
			rim = RIBBON_FOREST.darkened(0.32)
			fg = IVORY_TEXT
		"crimson":
			bg = RIBBON_CRIMSON
			hover = RIBBON_CRIMSON.lightened(0.14)
			press = RIBBON_CRIMSON.darkened(0.22)
			rim = RIBBON_CRIMSON.darkened(0.34)
			fg = IVORY_TEXT
		"parchment":
			bg = PARCHMENT_SLOT
			hover = PARCHMENT_SLOT_HOVER
			press = PARCHMENT_BORDER
			rim = PARCHMENT_SHADOW_RIM
			fg = INK_DARK
		"bronze":
			bg = BRONZE_MID
			hover = BRONZE_MID.lightened(0.16)
			press = BRONZE_DARK
			rim = GOLD_TRIM.darkened(0.35)
			fg = IVORY_TEXT
		_: # "gold"
			bg = GOLD_BUTTON
			hover = GOLD_BUTTON_HOVER
			press = GOLD_BUTTON_DARK
			rim = GOLD_BUTTON_DARK
			fg = Color(0.16, 0.10, 0.03)

	var sb_norm := make_stylebox(bg, rim, 11, 1, 4, 16, 8, 6, 3)
	var sb_hov := make_stylebox(hover, GOLD_BRIGHT if variant != "parchment" else GOLD_BUTTON, 11, 2, 4, 16, 7, 10, 4)
	var sb_prs := make_stylebox(press, rim, 11, 1, 2, 16, 10, 2, 1)
	var sb_dis := make_stylebox(Color(0.76, 0.72, 0.64, 0.65), Color(0.62, 0.58, 0.50, 0.65), 11, 1, 2, 16, 8, 0, 0)

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_prs)
	btn.add_theme_stylebox_override("disabled", sb_norm)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.38, 0.75))

	attach_button_sfx(btn, click_sfx)
	return btn

static func make_kena_menu_button(label: String, is_primary: bool = false) -> Button:
	## Kena: Bridge of Spirits inspired left-aligned sculpted console menu item:
	## Clean luminous typography directly over the live 3D valley, with an ornate
	## antique-gold left crest and brushed bronze glide on hover!
	var btn := Button.new()
	btn.text = label
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(290, 48 if is_primary else 42)
	btn.add_theme_font_size_override("font_size", 21 if is_primary else 18)

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color(0.08, 0.07, 0.06, 0.28 if is_primary else 0.14)
	sb_norm.border_color = Color(0.92, 0.78, 0.38, 0.85 if is_primary else 0.28)
	sb_norm.border_width_left = 3 if is_primary else 2
	sb_norm.border_width_right = 0
	sb_norm.border_width_top = 0
	sb_norm.border_width_bottom = 0
	sb_norm.corner_radius_top_right = 10
	sb_norm.corner_radius_bottom_right = 10
	sb_norm.content_margin_left = 18
	sb_norm.content_margin_right = 20
	sb_norm.content_margin_top = 8
	sb_norm.content_margin_bottom = 8

	var sb_hov := StyleBoxFlat.new()
	sb_hov.bg_color = Color(0.16, 0.13, 0.08, 0.76)
	sb_hov.border_color = GOLD_BRIGHT
	sb_hov.border_width_left = 5
	sb_hov.border_width_right = 1
	sb_hov.border_width_top = 1
	sb_hov.border_width_bottom = 2
	sb_hov.corner_radius_top_right = 12
	sb_hov.corner_radius_bottom_right = 12
	sb_hov.content_margin_left = 28
	sb_hov.content_margin_right = 18
	sb_hov.content_margin_top = 8
	sb_hov.content_margin_bottom = 8
	sb_hov.shadow_color = Color(0.95, 0.78, 0.32, 0.24)
	sb_hov.shadow_size = 12

	var sb_prs := sb_hov.duplicate() as StyleBoxFlat
	sb_prs.bg_color = Color(0.24, 0.19, 0.10, 0.88)
	sb_prs.content_margin_left = 24

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_prs)
	btn.add_theme_stylebox_override("disabled", sb_norm)

	btn.add_theme_color_override("font_color", GOLD_BRIGHT if is_primary else Color(0.96, 0.94, 0.88, 0.96))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.72, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.72, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.98, 0.86, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.82))
	btn.add_theme_constant_override("outline_size", 3)

	attach_button_sfx(btn, "ui_click")
	return btn

static func make_category_tab(label: String, active: bool) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 32)
	btn.add_theme_font_size_override("font_size", 12)
	var bg := RIBBON_PLUM if active else PARCHMENT_SLOT
	var hov := RIBBON_PLUM.lightened(0.12) if active else PARCHMENT_SLOT_HOVER
	var rim := RIBBON_PLUM_DARK if active else PARCHMENT_BORDER
	var fg := IVORY_TEXT if active else INK_DARK
	btn.add_theme_stylebox_override("normal", make_stylebox(bg, rim, 9, 1, 3, 12, 4, 3 if active else 0, 2))
	btn.add_theme_stylebox_override("hover", make_stylebox(hov, GOLD_TRIM, 9, 2, 3, 12, 4, 4, 2))
	btn.add_theme_stylebox_override("focus", make_stylebox(hov, GOLD_TRIM, 9, 2, 3, 12, 4, 4, 2))
	btn.add_theme_stylebox_override("pressed", make_stylebox(bg.darkened(0.12), rim, 9, 1, 2, 12, 5, 0, 0))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	attach_button_sfx(btn, "ui_tab")
	return btn

static func make_slot_tile(
	icon: Texture2D,
	qty: int = -1,
	selected: bool = false,
	key_badge: String = "",
	sub_label: String = "",
	tile_size: Vector2 = Vector2(68, 68),
	dark_theme: bool = false,
	empty: bool = false
) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = tile_size
	btn.clip_contents = false

	var base_bg := BRONZE_SLOT if dark_theme else PARCHMENT_SLOT
	var hov_bg := BRONZE_MID.lightened(0.12) if dark_theme else PARCHMENT_SLOT_HOVER
	var border_col := GOLD_BRIGHT if selected else (GOLD_TRIM.darkened(0.18) if dark_theme else PARCHMENT_BORDER)
	var border_w := 3 if selected else 2

	if empty:
		base_bg = Color(base_bg.r, base_bg.g, base_bg.b, 0.52)
		border_col = Color(border_col.r, border_col.g, border_col.b, 0.48)

	var sb_norm := make_stylebox(base_bg, border_col, 11, border_w, 3, 4, 4, 5 if selected else 2, 2)
	if selected:
		sb_norm.shadow_color = Color(0.95, 0.78, 0.28, 0.45)
		sb_norm.shadow_size = 8
	var sb_hov := make_stylebox(hov_bg, GOLD_BRIGHT, 11, 2, 3, 4, 4, 7, 2)
	var sb_prs := make_stylebox(base_bg.darkened(0.10), GOLD_TRIM, 11, 2, 2, 4, 5, 1, 1)

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_prs)
	btn.add_theme_stylebox_override("disabled", sb_norm)

	if icon != null and not empty:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 7
		tr.offset_right = -7
		tr.offset_top = 7
		tr.offset_bottom = -9 if not sub_label.is_empty() else -7
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if qty == 0:
			tr.modulate = Color(0.62, 0.60, 0.58, 0.55)
		btn.add_child(tr)

	if not key_badge.is_empty():
		var kb := PanelContainer.new()
		kb.add_theme_stylebox_override("panel", make_stylebox(
			Color(0.14, 0.11, 0.08, 0.94) if dark_theme else RIBBON_PLUM,
			GOLD_TRIM, 6, 1, 1, 5, 1, 0, 0
		))
		kb.position = Vector2(3, 3)
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kl := Label.new()
		kl.text = key_badge
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", GOLD_BRIGHT)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.add_child(kl)
		btn.add_child(kb)

	if qty >= 0 and not empty:
		var qb := PanelContainer.new()
		var qcol := RIBBON_PLUM if qty > 0 else Color(0.35, 0.28, 0.25, 0.85)
		qb.add_theme_stylebox_override("panel", make_stylebox(qcol, GOLD_TRIM if qty > 0 else Color(0.5, 0.45, 0.4), 7, 1, 1, 5, 1, 0, 0))
		if not sub_label.is_empty():
			# Hotbar tiles have a bottom caption, so place qty pill cleanly top-right!
			qb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			qb.offset_left = -26
			qb.offset_right = -3
			qb.offset_top = 3
			qb.offset_bottom = 19
		else:
			qb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			qb.offset_left = -28
			qb.offset_right = -3
			qb.offset_top = -20
			qb.offset_bottom = -3
		qb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ql := Label.new()
		ql.text = "%d" % qty
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ql.add_theme_font_size_override("font_size", 10)
		ql.add_theme_color_override("font_color", IVORY_TEXT if qty > 0 else Color(0.8, 0.76, 0.74))
		ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qb.add_child(ql)
		btn.add_child(qb)

	if not sub_label.is_empty():
		var sl := Label.new()
		sl.text = sub_label
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		sl.offset_top = -14
		sl.offset_bottom = -1
		sl.add_theme_font_size_override("font_size", 9)
		sl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.76) if dark_theme else INK_MID)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(sl)

	if not empty:
		attach_button_sfx(btn, "ui_click")
	else:
		btn.disabled = true
	return btn

static func pop_in(ctrl: Control) -> void:
	if ctrl == null or not ctrl.is_inside_tree():
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(0.95, 0.95)
	ctrl.modulate.a = 0.0
	var tw := ctrl.create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.14)
