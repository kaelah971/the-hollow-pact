class_name RCHUD
extends CanvasLayer
## Clean Action-RPG HUD for Revived City Action-RPG (GDD v2.0 Section 3.3):
## - Top-Left: Current Level, Day/Night Mode badge (with 2x Loot tag), Live Quest Checklist, Coins/XP
## - Top-Center: Boss Health Bar (visible ONLY during Alpha Pack Beast encounter!)
## - Top-Right: Minimap showing Player, City Hub, City Gate, Cyan River, Wagon, Boss & Red Enemy dots
## - Bottom-Center: Red HP Bar, Blue Stamina Bar, 3 Sword Skill Cooldown Icons, Heal Potion Count
## - Golden Perfect Dodge Flash + [E] Prompt + Toasts

class RCMinimapControl extends Control:
	var player_pos: Vector3 = Vector3.ZERO
	var player_yaw: float = 0.0
	var enemy_positions: Array = []
	var boss_pos: Vector3 = RCWorld.BOSS_ARENA_POS
	var boss_alive: bool = true
	var wagon_pos: Vector3 = RCWorld.WAGON_START_POS
	var wagon_rescued: bool = false
	var guards_unlocked: bool = false

	func _process(_delta: float) -> void:
		queue_redraw()

	func _world_to_map(wx: float, wz: float) -> Vector2:
		# World X: -64..+64 -> 8..size.x-8, World Z: -120..+60 -> 8..size.y-8
		var u := clampf((wx + 64.0) / 128.0, 0.0, 1.0)
		var v := clampf((wz + 120.0) / 180.0, 0.0, 1.0)
		return Vector2(8.0 + u * (size.x - 16.0), 8.0 + v * (size.y - 16.0))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.11, 0.10, 0.90))
		# Safe City Hub zone (expands green slightly once Level 1 guards unlock!)
		var gate_y := _world_to_map(0.0, RCWorld.CITY_GATE_Z - (10.0 if guards_unlocked else 0.0)).y
		draw_rect(Rect2(6.0, gate_y, size.x - 12.0, size.y - gate_y - 6.0), Color(0.14, 0.40, 0.20, 0.55))
		# Shallow Cyan River Crossing band
		var ry1 := _world_to_map(0.0, RCWorld.RIVER_Z_NORTH).y
		var ry2 := _world_to_map(0.0, RCWorld.RIVER_Z_SOUTH).y
		draw_rect(Rect2(6.0, ry1, size.x - 12.0, maxf(4.0, ry2 - ry1)), Color(0.04, 0.72, 0.84, 0.72))
		# City Gate marker
		var gp := _world_to_map(0.0, RCWorld.CITY_GATE_Z)
		draw_line(Vector2(6.0, gp.y), Vector2(size.x - 6.0, gp.y), Color(0.75, 0.72, 0.62, 0.85), 2.0)
		draw_rect(Rect2(gp.x - 8.0, gp.y - 3.0, 16.0, 6.0), Color(1.0, 0.88, 0.32))
		# Supply Wagon yellow marker
		if not wagon_rescued:
			var wp := _world_to_map(wagon_pos.x, wagon_pos.z)
			draw_rect(Rect2(wp.x - 4.0, wp.y - 4.0, 8.0, 8.0), Color(1.0, 0.88, 0.22))
		# Boss Arena crimson marker
		if boss_alive:
			var bp := _world_to_map(boss_pos.x, boss_pos.z)
			draw_circle(bp, 5.5, Color(0.92, 0.16, 0.16))
			draw_arc(bp, 7.0, 0.0, TAU, 16, Color(1.0, 0.78, 0.32), 1.4)
		# Red Enemy dots
		for ep in enemy_positions:
			if ep is Vector3:
				var mp := _world_to_map((ep as Vector3).x, (ep as Vector3).z)
				draw_circle(mp, 3.0, Color(0.98, 0.26, 0.22))
		# Player Blue Chevron
		var pp := _world_to_map(player_pos.x, player_pos.z)
		var h := -player_yaw
		var fwd := Vector2(sin(h), -cos(h))
		var right := Vector2(cos(h), sin(h))
		draw_colored_polygon(PackedVector2Array([pp + fwd * 6.5, pp - fwd * 4.5 + right * 4.5, pp - fwd * 4.5 - right * 4.5]), Color(0.22, 0.56, 1.0))
		draw_rect(r, Color(0.72, 0.68, 0.52, 0.90), false, 2.0)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(10, 18), "MINIMAP (N)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.94, 0.96))
		draw_string(f, Vector2(10, size.y - 8), "CITY HUB", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.65, 1.0, 0.70))

var _mode_badge: Label
var _quest_lbl: Label
var _stats_lbl: Label
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar
var _boss_hp_lbl: Label
var _minimap: RCMinimapControl

var _hp_bar: ProgressBar
var _hp_lbl: Label
var _stam_bar: ProgressBar
var _stam_lbl: Label
var _skill_heavy_lbl: Label
var _skill_whirl_lbl: Label
var _skill_focus_lbl: Label
var _potion_lbl: Label
var _empower_lbl: Label

var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _perfect_flash: ColorRect
var _perfect_banner: Label
var _perfect_timer: float = 0.0

func _ready() -> void:
	layer = 20
	_build_ui()

func _make_box(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

func _make_bar(fill_col: Color, bg_col: Color, h: float) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(210, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(5)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb

func _build_ui() -> void:
	# Perfect Dodge Golden Slow-Mo Flash Overlay
	_perfect_flash = ColorRect.new()
	_perfect_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_perfect_flash.color = Color(1.0, 0.86, 0.25, 0.0)
	_perfect_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_perfect_flash)

	_perfect_banner = Label.new()
	_perfect_banner.text = "PERFECT DODGE!  EMPOWERED 2.5x STRIKE READY"
	_perfect_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_perfect_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_perfect_banner.offset_left = -300; _perfect_banner.offset_right = 300
	_perfect_banner.offset_top = 112; _perfect_banner.offset_bottom = 148
	_perfect_banner.add_theme_font_size_override("font_size", 22)
	_perfect_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.34))
	_perfect_banner.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.02))
	_perfect_banner.add_theme_constant_override("outline_size", 4)
	_perfect_banner.visible = false
	add_child(_perfect_banner)

	# 1. TOP-LEFT: Level, Day/Night Mode & Live Quest Checklist
	var tl := _make_box(Color(0.06, 0.08, 0.11, 0.84), Color(0.76, 0.66, 0.34, 0.90))
	tl.position = Vector2(16, 14)
	tl.custom_minimum_size = Vector2(330, 0)
	add_child(tl)
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", 5)
	tl.add_child(tlv)

	var title_l := Label.new()
	title_l.text = "LEVEL 1 — REVIVED CITY EXPEDITION"
	title_l.add_theme_font_size_override("font_size", 14)
	title_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	tlv.add_child(title_l)

	_mode_badge = Label.new()
	_mode_badge.text = "MODE: DAY (Standard)  — Press [T] or Gate Shrine"
	_mode_badge.add_theme_font_size_override("font_size", 12)
	_mode_badge.add_theme_color_override("font_color", Color(0.95, 0.96, 0.72))
	tlv.add_child(_mode_badge)

	_quest_lbl = Label.new()
	_quest_lbl.add_theme_font_size_override("font_size", 13)
	_quest_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	tlv.add_child(_quest_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 0.72))
	tlv.add_child(_stats_lbl)

	# 2. TOP-CENTER: Boss Health Bar (Visible ONLY during Alpha Pack Beast fight!)
	_boss_panel = _make_box(Color(0.14, 0.04, 0.05, 0.92), Color(0.92, 0.22, 0.22, 0.95))
	_boss_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -245; _boss_panel.offset_right = 245
	_boss_panel.offset_top = 14; _boss_panel.offset_bottom = 86
	_boss_panel.visible = false
	add_child(_boss_panel)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(bv)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "BOSS: ALPHA PACK BEAST"
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	bv.add_child(_boss_name_lbl)
	_boss_bar = _make_bar(Color(0.88, 0.16, 0.16), Color(0.18, 0.08, 0.08), 16.0)
	_boss_bar.custom_minimum_size = Vector2(440, 16)
	bv.add_child(_boss_bar)
	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_lbl.add_theme_font_size_override("font_size", 11)
	bv.add_child(_boss_hp_lbl)

	# 3. TOP-RIGHT: Minimap + Compact Controls Hint
	_minimap = RCMinimapControl.new()
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -182; _minimap.offset_right = -14
	_minimap.offset_top = 14; _minimap.offset_bottom = 204
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_minimap)

	var ctrl := _make_box(Color(0.06, 0.08, 0.11, 0.78), Color(0.45, 0.52, 0.58, 0.75))
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	ctrl.offset_left = -246; ctrl.offset_right = -14
	ctrl.offset_top = 212; ctrl.offset_bottom = 326
	add_child(ctrl)
	var cl := Label.new()
	cl.text = "CONTROLS\nWASD: Move   Mouse: Look\nLMB: 3-Hit Combo   RMB: Heavy\nQ: Whirlwind   F: Battle Focus\nSpace/Shift: Dodge   R: Potion\nE: Interact   T: Day/Night"
	cl.add_theme_font_size_override("font_size", 11)
	cl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	ctrl.add_child(cl)

	# 4. BOTTOM-CENTER: Red HP Bar, Blue Stamina Bar, 3 Skill Cooldowns & Potion Counter
	var bc := _make_box(Color(0.06, 0.08, 0.11, 0.88), Color(0.78, 0.68, 0.36, 0.90))
	bc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bc.offset_left = -270; bc.offset_right = 270
	bc.offset_top = -114; bc.offset_bottom = -14
	add_child(bc)
	var bcv := VBoxContainer.new()
	bcv.add_theme_constant_override("separation", 7)
	bc.add_child(bcv)

	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 14)
	bcv.add_child(bars_row)

	var hp_col := VBoxContainer.new()
	hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_lbl = Label.new()
	_hp_lbl.text = "HP: 100 / 100"
	_hp_lbl.add_theme_font_size_override("font_size", 11)
	_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.65))
	hp_col.add_child(_hp_lbl)
	_hp_bar = _make_bar(Color(0.86, 0.16, 0.18), Color(0.22, 0.08, 0.09), 14.0)
	hp_col.add_child(_hp_bar)
	bars_row.add_child(hp_col)

	var st_col := VBoxContainer.new()
	st_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stam_lbl = Label.new()
	_stam_lbl.text = "STAMINA: 100 / 100"
	_stam_lbl.add_theme_font_size_override("font_size", 11)
	_stam_lbl.add_theme_color_override("font_color", Color(0.62, 0.85, 1.0))
	st_col.add_child(_stam_lbl)
	_stam_bar = _make_bar(Color(0.16, 0.56, 0.96), Color(0.08, 0.14, 0.24), 14.0)
	st_col.add_child(_stam_bar)
	bars_row.add_child(st_col)

	var skill_row := HBoxContainer.new()
	skill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	skill_row.add_theme_constant_override("separation", 10)
	bcv.add_child(skill_row)

	_skill_heavy_lbl = _add_skill_pill(skill_row, "[RMB] Heavy: READY", Color(0.98, 0.78, 0.30))
	_skill_whirl_lbl = _add_skill_pill(skill_row, "[Q] Whirlwind: READY", Color(0.32, 0.94, 1.0))
	_skill_focus_lbl = _add_skill_pill(skill_row, "[F] Focus: READY", Color(0.85, 0.58, 1.0))
	_potion_lbl = _add_skill_pill(skill_row, "[R] Potion: x3", Color(0.45, 0.98, 0.58))

	_empower_lbl = Label.new()
	_empower_lbl.text = "★ EMPOWERED CRIT STRIKE READY!"
	_empower_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empower_lbl.add_theme_font_size_override("font_size", 11)
	_empower_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.30))
	_empower_lbl.visible = false
	bcv.add_child(_empower_lbl)

	# 5. Interaction Prompt & Toast
	_prompt_panel = _make_box(Color(0.08, 0.09, 0.12, 0.92), Color(1.0, 0.86, 0.25, 0.95))
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -225; _prompt_panel.offset_right = 225
	_prompt_panel.offset_top = -164; _prompt_panel.offset_bottom = -124
	_prompt_panel.visible = false
	add_child(_prompt_panel)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 14)
	_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.52))
	_prompt_panel.add_child(_prompt_lbl)

	_toast_panel = _make_box(Color(0.07, 0.14, 0.10, 0.94), Color(0.42, 0.90, 0.56, 0.92))
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -280; _toast_panel.offset_right = 280
	_toast_panel.offset_top = -212; _toast_panel.offset_bottom = -174
	_toast_panel.visible = false
	add_child(_toast_panel)
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_lbl.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))
	_toast_panel.add_child(_toast_lbl)

func _add_skill_pill(parent: HBoxContainer, text: String, col: Color) -> Label:
	var p := _make_box(Color(0.11, 0.13, 0.18, 0.95), col.darkened(0.25))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	parent.add_child(p)
	return l

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _perfect_timer > 0.0:
		_perfect_timer -= delta
		_perfect_flash.color.a = clampf(_perfect_timer * 0.42, 0.0, 0.28)
		if _perfect_timer <= 0.0:
			_perfect_flash.color.a = 0.0
			_perfect_banner.visible = false

func trigger_perfect_dodge_fx() -> void:
	_perfect_timer = 1.25
	_perfect_flash.color.a = 0.28
	_perfect_banner.visible = true

func show_toast(msg: String, duration: float = 4.2) -> void:
	if msg.is_empty():
		return
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = duration

func update_hud(player: RCPlayer, world: RCWorld, boss: RCEnemy, enemy_positions: Array) -> void:
	# Top-Left Mode & Quest Checklist
	if RCState.is_night:
		_mode_badge.text = "MODE: NIGHT (2x LOOT + HIGH AGGRESSION!)  [T]"
		_mode_badge.add_theme_color_override("font_color", Color(0.68, 0.80, 1.0))
	else:
		_mode_badge.text = "MODE: DAY (Standard)  — Shrine or [T] for Night"
		_mode_badge.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))

	var lines: PackedStringArray = []
	if not RCState.quest_started:
		lines.append("[ ] Talk to CITY CAPTAIN in the City Hub to begin Level 1")
	else:
		lines.append("[%s] Slay Monsters: %d / %d" % ["X" if RCState.kills >= RCState.kill_quota else " ", mini(RCState.kills, RCState.kill_quota), RCState.kill_quota])
		var w_txt := "Escort Supply Wagon (%d%%)" % int(world.wagon_escort_progress * 100.0) if (world != null and world.wagon_escorting) else ("Save Supply Wagon (Ambush %d/%d)" % [RCState.wagon_ambush_slain, RCState.wagon_ambush_total])
		lines.append("[%s] %s" % ["X" if RCState.wagon_rescued else " ", "Supply Wagon Saved!" if RCState.wagon_rescued else w_txt])
		lines.append("[%s] Defeat Alpha Pack Beast (North of River)" % ("X" if RCState.boss_defeated else " "))
		if RCState.level_complete:
			lines.append("★ LEVEL 1 COMPLETE! City Gate Guards Unlocked!")
	_quest_lbl.text = "\n".join(lines)
	_stats_lbl.text = "Coins: %dG   |   XP: %d   |   %s   |   Tier: %s" % [RCState.coins, RCState.xp, RCState.get_sword_tier_name(), String(RCState.perf_profile.get("tier", "LOW"))]

	# Top-Center Boss Health Bar (visible ONLY during boss fight!)
	var show_boss := boss != null and is_instance_valid(boss) and not boss.is_dead and boss.aggro_active
	_boss_panel.visible = show_boss
	if show_boss:
		_boss_bar.max_value = boss.max_hp
		_boss_bar.value = boss.hp
		_boss_hp_lbl.text = "%d / %d HP" % [int(ceil(boss.hp)), int(boss.max_hp)]

	# Bottom-Center Vitals & Skills
	_hp_bar.max_value = RCState.max_hp
	_hp_bar.value = RCState.hp
	_hp_lbl.text = "HP: %d / %d" % [int(ceil(RCState.hp)), int(RCState.max_hp)]
	_stam_bar.max_value = RCState.max_stamina
	_stam_bar.value = RCState.stamina
	_stam_lbl.text = "STAMINA: %d / %d" % [int(ceil(RCState.stamina)), int(RCState.max_stamina)]

	_skill_heavy_lbl.text = "[RMB] Heavy: READY" if player.heavy_cd_left <= 0.01 else "[RMB] Heavy: %.1fs" % player.heavy_cd_left
	_skill_whirl_lbl.text = "[Q] Whirlwind: READY" if player.whirlwind_cd_left <= 0.01 else "[Q] Whirlwind: %.1fs" % player.whirlwind_cd_left
	_skill_focus_lbl.text = "[F] Focus: ACTIVE %.1fs" % RCState.battle_focus_timer if RCState.battle_focus_timer > 0.01 else ("[F] Focus: READY" if player.focus_cd_left <= 0.01 else "[F] Focus: %.1fs" % player.focus_cd_left)
	_potion_lbl.text = "[R] Potion: x%d" % RCState.potions
	_empower_lbl.visible = RCState.empowered_next_hit

	# Prompt
	if player.focused_interactable != null and is_instance_valid(player.focused_interactable) and not player.riding_wagon:
		_prompt_lbl.text = player.focused_interactable.prompt_text
		_prompt_panel.visible = true
	else:
		_prompt_panel.visible = false

	# Minimap
	_minimap.player_pos = player.global_position
	_minimap.player_yaw = player.yaw
	_minimap.enemy_positions = enemy_positions
	_minimap.boss_alive = not RCState.boss_defeated
	if boss != null and is_instance_valid(boss):
		_minimap.boss_pos = boss.global_position
	if world != null and world.supply_wagon != null:
		_minimap.wagon_pos = world.supply_wagon.position
	_minimap.wagon_rescued = RCState.wagon_rescued
	_minimap.guards_unlocked = RCState.city_guards_unlocked
