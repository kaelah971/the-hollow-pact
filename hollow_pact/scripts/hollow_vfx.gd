class_name HollowVFX
extends Node
## Unified Combat Feel, Stylized VFX & Spectacle Engine for The Hollow Pact.
## Powered by fal-generated RGBA painterly VFX sprites + BotW / Elden Ring / Valheim combat math:
## - 3-Hit Combo Sweeping Sword Slash Arcs (vfx_slash_arc.png)
## - Melee Impact Star Flash, Flying Sparks & Floating 3D Damage Numbers (vfx_hit_spark.png)
## - Stylized Dragon Fire Vortex Flames (vfx_dragon_fire.png)
## - World Transformation Golden-Emerald Shockwave Mandala & Light Pillar (vfx_transform_bloom.png)
## - Dodge Roll Dust Burst, Trauma² Camera Shake & Local Hitstop Events

static var instance: HollowVFX = null

const VFX_DIR := "res://assets/hollow_pact/vfx/"
const TEX_SLASH := VFX_DIR + "vfx_cyan_crescent_slash.png"
const TEX_SLASH_ALT := VFX_DIR + "vfx_slash_arc.png"
const TEX_SPARK := VFX_DIR + "vfx_hit_spark.png"
const TEX_FIRE  := VFX_DIR + "vfx_dragon_fire.png"
const TEX_BLOOM := VFX_DIR + "vfx_transform_bloom.png"
const TEX_LIGHTNING := VFX_DIR + "vfx_lightning_breath_arc.png"
const TEX_TAIL_SWIPE := VFX_DIR + "vfx_tail_swipe_trail.png"
const TEX_BOSS_SHOCKWAVE := VFX_DIR + "vfx_boss_purple_shockwave.png"
## Wave 2 AAA sprite set (Nano Banana text-to-image via fal, additive on pure black):
const TEX_W2_RUNE_ARCANE := VFX_DIR + "vfx2_rune_arcane.png"
const TEX_W2_RUNE_BLADE := VFX_DIR + "vfx2_rune_blade.png"
const TEX_W2_RUNE_CRIMSON := VFX_DIR + "vfx2_rune_crimson.png"
const TEX_W2_SLASH_CRIMSON := VFX_DIR + "vfx2_slash_crimson.png"
const TEX_W2_SLASH_VIOLET := VFX_DIR + "vfx2_slash_violet.png"
const TEX_W2_SLASH_CYAN := VFX_DIR + "vfx2_slash_cyan.png"
const TEX_W2_SLASH_SAW := VFX_DIR + "vfx2_slash_saw.png"
const TEX_W2_IMPACT_STAR := VFX_DIR + "vfx2_impact_star.png"
const TEX_W2_VOID_FLAME := VFX_DIR + "vfx2_void_flame.png"
const TEX_W2_SLAM_RING := VFX_DIR + "vfx2_slam_ring.png"
const W2_TEX_PATHS := [TEX_W2_RUNE_ARCANE, TEX_W2_RUNE_BLADE, TEX_W2_RUNE_CRIMSON, TEX_W2_SLASH_CRIMSON, TEX_W2_SLASH_VIOLET, TEX_W2_SLASH_CYAN, TEX_W2_SLASH_SAW, TEX_W2_IMPACT_STAR, TEX_W2_VOID_FLAME, TEX_W2_SLAM_RING]
const SLASH_TEX_BY_KEY := {"crimson": TEX_W2_SLASH_CRIMSON, "violet": TEX_W2_SLASH_VIOLET, "cyan": TEX_W2_SLASH_CYAN, "saw": TEX_W2_SLASH_SAW}
const RUNE_TEX_BY_KEY := {"arcane": TEX_W2_RUNE_ARCANE, "blade": TEX_W2_RUNE_BLADE, "crimson": TEX_W2_RUNE_CRIMSON}

## Monster palettes (Wave 1 + Wave 2 roster; see hollow_pact/data/wave1_roster.md):
## primary = signature glow, secondary = accent trail, core = hot highlight, dark = body/void tone.
const MONSTER_PALETTES := {
	"skullhorn_satyr": {"primary": Color(1.0, 0.27, 0.19), "secondary": Color(1.0, 0.54, 0.24), "core": Color(0.98, 0.92, 0.82), "dark": Color(0.11, 0.09, 0.08)},
	"abyssal_lurker": {"primary": Color(0.31, 0.66, 0.65), "secondary": Color(0.50, 0.89, 0.88), "core": Color(0.86, 0.92, 0.90), "dark": Color(0.08, 0.16, 0.18)},
	"dusksaw_assassin": {"primary": Color(0.85, 0.15, 0.23), "secondary": Color(0.96, 0.65, 0.14), "core": Color(1.0, 0.91, 0.76), "dark": Color(0.18, 0.17, 0.20)},
	"void_reaper": {"primary": Color(0.55, 0.36, 0.96), "secondary": Color(0.91, 0.47, 0.98), "core": Color(0.96, 0.93, 1.0), "dark": Color(0.06, 0.05, 0.09)},
	"blade_summoner": {"primary": Color(0.49, 0.97, 1.0), "secondary": Color(0.70, 0.22, 0.18), "core": Color(0.95, 0.98, 1.0), "dark": Color(0.16, 0.07, 0.10)},
	"void_sorceress": {"primary": Color(0.43, 0.16, 0.85), "secondary": Color(0.94, 0.67, 0.99), "core": Color(0.96, 0.95, 1.0), "dark": Color(0.12, 0.11, 0.29)},
	"jaw_stalker": {"primary": Color(0.72, 0.82, 0.32), "secondary": Color(0.90, 0.95, 0.55), "core": Color(0.97, 0.98, 0.86), "dark": Color(0.15, 0.16, 0.11)},
	"forest_colossus": {"primary": Color(0.48, 0.78, 0.24), "secondary": Color(0.96, 0.78, 0.32), "core": Color(0.94, 0.98, 0.80), "dark": Color(0.12, 0.17, 0.10)},
	"infernal_ravager": {"primary": Color(0.95, 0.20, 0.12), "secondary": Color(1.0, 0.52, 0.16), "core": Color(1.0, 0.90, 0.76), "dark": Color(0.10, 0.05, 0.05)},
	"tusked_behemoth": {"primary": Color(0.96, 0.50, 0.20), "secondary": Color(0.97, 0.84, 0.64), "core": Color(1.0, 0.96, 0.86), "dark": Color(0.16, 0.11, 0.08)},
	"smoke_wraith": {"primary": Color(0.42, 0.40, 0.55), "secondary": Color(0.75, 0.74, 0.92), "core": Color(0.93, 0.93, 1.0), "dark": Color(0.05, 0.05, 0.07)},
	"gorgon": {"primary": Color(0.38, 0.74, 0.40), "secondary": Color(0.92, 0.82, 0.38), "core": Color(0.95, 0.98, 0.82), "dark": Color(0.08, 0.13, 0.09)},
	"blue_tail_ninja": {"primary": Color(0.22, 0.42, 0.95), "secondary": Color(1.0, 0.24, 0.20), "core": Color(0.84, 0.94, 1.0), "dark": Color(0.06, 0.09, 0.20)},
	"storm_ape": {"primary": Color(0.45, 0.75, 1.0), "secondary": Color(0.86, 0.95, 1.0), "core": Color(1.0, 1.0, 1.0), "dark": Color(0.14, 0.17, 0.22)},
	"dark_ring_angel": {"primary": Color(0.90, 0.16, 0.22), "secondary": Color(0.62, 0.40, 0.95), "core": Color(1.0, 0.88, 0.86), "dark": Color(0.05, 0.05, 0.07)},
	"lantern_moth_fae": {"primary": Color(1.0, 0.88, 0.58), "secondary": Color(0.88, 0.90, 1.0), "core": Color(1.0, 0.98, 0.92), "dark": Color(0.12, 0.12, 0.14)},
	"obsidian_brute": {"primary": Color(0.58, 0.50, 0.80), "secondary": Color(0.86, 0.82, 1.0), "core": Color(0.95, 0.94, 1.0), "dark": Color(0.07, 0.07, 0.09)},
	"frost_yeti": {"primary": Color(0.55, 0.85, 1.0), "secondary": Color(0.92, 0.98, 1.0), "core": Color(1.0, 1.0, 1.0), "dark": Color(0.14, 0.20, 0.26)},
}

static func monster_palette(kind: String) -> Dictionary:
	return MONSTER_PALETTES.get(kind, MONSTER_PALETTES["void_reaper"])

static func _additive_mat(col: Color, use_vertex_color: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if use_vertex_color:
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color.WHITE
	else:
		mat.albedo_color = col
	return mat

static func _w2_tex(path: String) -> Texture2D:
	if instance == null:
		return null
	return instance._tex_cache.get(path, null) as Texture2D

## Textured painterly slash crescent (additive sprite on pure-black baked texture).
## key: "crimson" | "violet" | "cyan" | "saw"
static func spawn_textured_slash(origin: Vector3, facing_yaw: float, key: String, size: float = 4.6, tilt_deg: float = -52.0, life: float = 0.32, tint: Color = Color(1.2, 1.15, 1.15, 1.0), sweep: float = 1.15, height: float = 1.15) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _w2_tex(String(SLASH_TEX_BY_KEY.get(key, TEX_W2_SLASH_CRIMSON)))
	var pivot := Node3D.new()
	pivot.name = "TexturedSlashVFX"
	pivot.position = origin + Vector3(0.0, height, 0.0)
	pivot.rotation.y = facing_yaw - sweep * 0.5
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	mi.rotation_degrees = Vector3(tilt_deg, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.1, -size * 0.18)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _additive_mat(Color(tint.r, tint.g, tint.b, 1.0))
	if tex != null:
		mat.albedo_texture = tex
	mi.material_override = mat
	pivot.add_child(mi)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "rotation:y", facing_yaw + sweep * 0.5, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(1.22, 1.22, 1.0), life * 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, life * 0.85).set_delay(life * 0.25)
	tw.chain().tween_callback(pivot.queue_free)
	spawn_gpu_burst(origin + Vector3(0.0, height, 0.0), Color(tint.r, tint.g, tint.b, 0.85), 8, 4.2, -3.0, 0.18)

## Textured ground rune circle (arcane / blade / crimson sigils), light spin + expand + fade.
static func spawn_textured_rune(origin: Vector3, radius: float, key: String, life: float = 0.9, tint: Color = Color(1.0, 1.0, 1.0, 1.0)) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _w2_tex(String(RUNE_TEX_BY_KEY.get(key, TEX_W2_RUNE_ARCANE)))
	var root_n := Node3D.new()
	root_n.name = "TexturedRuneVFX"
	root_n.position = Vector3(origin.x, origin.y + 0.07, origin.z)
	parent.add_child(root_n)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var sz := radius * 2.55
	qm.size = Vector2(sz, sz)
	mi.mesh = qm
	mi.rotation.x = -PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _additive_mat(Color(tint.r, tint.g, tint.b, 1.0))
	if tex != null:
		mat.albedo_texture = tex
	mi.material_override = mat
	root_n.add_child(mi)
	root_n.scale = Vector3(0.72, 1.0, 0.72)
	var tw := root_n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root_n, "scale", Vector3(1.04, 1.0, 1.04), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "rotation:y", 1.6, life * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, life * 0.38).set_delay(life * 0.62)
	tw.chain().tween_callback(root_n.queue_free)

## Textured gold starburst sprite (impact flashes / boss slams / telegraph pops).
static func spawn_textured_starburst(world_pos: Vector3, size: float = 2.2, tint: Color = Color(1.12, 1.05, 0.95, 1.0), life: float = 0.24) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _w2_tex(TEX_W2_IMPACT_STAR)
	var flash := MeshInstance3D.new()
	flash.name = "TexturedStarburstVFX"
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	flash.mesh = qm
	flash.position = world_pos
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _additive_mat(Color(tint.r, tint.g, tint.b, 1.0))
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if tex != null:
		mat.albedo_texture = tex
	flash.material_override = mat
	parent.add_child(flash)
	flash.scale = Vector3.ONE * 0.4
	var tw := flash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.0, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, life).set_delay(life * 0.35)
	tw.chain().tween_callback(flash.queue_free)

var _tex_cache: Dictionary = {}
var _trauma: float = 0.0
var _shake_t: float = 0.0
var _player_ref: HollowPlayer = null

func _ready() -> void:
	instance = self
	for path in [TEX_SLASH, TEX_SLASH_ALT, TEX_SPARK, TEX_FIRE, TEX_BLOOM, TEX_LIGHTNING, TEX_TAIL_SWIPE, TEX_BOSS_SHOCKWAVE]:
		if ResourceLoader.exists(path):
			var t := load(path) as Texture2D
			if t != null:
				_tex_cache[path] = t
	for path in W2_TEX_PATHS:
		if ResourceLoader.exists(path):
			var t2 := load(path) as Texture2D
			if t2 != null:
				_tex_cache[path] = t2

func _exit_tree() -> void:
	if instance == self:
		instance = null

func setup(player: HollowPlayer) -> void:
	_player_ref = player

func get_loaded_vfx_count() -> int:
	return _tex_cache.size()

func _process(delta: float) -> void:
	_shake_t += delta
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 1.85)
		if _player_ref != null and is_instance_valid(_player_ref):
			var sq := _trauma * _trauma
			var ox := sin(_shake_t * 47.0) * 0.14 * sq
			var oy := cos(_shake_t * 53.0 + 1.3) * 0.12 * sq
			var rz := sin(_shake_t * 39.0 + 2.7) * 0.032 * sq
			_player_ref.set_camera_shake_offset(Vector3(ox, oy, 0.0), rz)
	elif _player_ref != null and is_instance_valid(_player_ref):
		_player_ref.set_camera_shake_offset(Vector3.ZERO, 0.0)

## Adds trauma (0..1) to squared-decay kinetic camera shake (BotW / Elden Ring feel).
static func add_camera_trauma(amount: float) -> void:
	if instance == null:
		return
	instance._trauma = clampf(instance._trauma + amount, 0.0, 1.0)

## Spawns a sweeping painterly crescent slash arc synced to the 3-hit combo step.
static func spawn_slash_arc(origin: Vector3, facing_yaw: float, combo_step: int = 0, is_finisher: bool = false) -> void:
	if instance == null:
		return
	instance._spawn_slash_arc_impl(origin, facing_yaw, combo_step, is_finisher)

func _spawn_slash_arc_impl(origin: Vector3, facing_yaw: float, combo_step: int, is_finisher: bool) -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _tex_cache.get(TEX_SLASH, null)

	var pivot := Node3D.new()
	pivot.name = "SlashArcVFX"
	pivot.position = origin + Vector3(0.0, 1.18, 0.0)
	pivot.rotation.y = facing_yaw
	parent.add_child(pivot)

	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var sz := 3.65 if is_finisher else 2.85
	qm.size = Vector2(sz, sz)
	mi.mesh = qm
	# Tilt 56 deg (instead of flat -90) so the crescent brushstroke reads boldly from 3rd-person over-the-shoulder camera!
	mi.rotation_degrees = Vector3(-56.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.12, -0.75)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	if tex != null:
		mat.albedo_texture = tex
	var tint := Color(1.45, 1.35, 0.72, 1.0) if is_finisher else (Color(0.72, 1.48, 1.65, 1.0) if combo_step == 1 else Color(0.82, 1.42, 1.60, 1.0))
	mat.albedo_color = tint
	mi.material_override = mat
	pivot.add_child(mi)

	# Combo-specific tilt & sweep direction (Right->Left, Left->Right, Wide Power Finisher!)
	var start_yaw := -0.95
	var end_yaw := 0.85
	match combo_step:
		0:
			pivot.rotation_degrees.z = -20.0
			start_yaw = -0.95
			end_yaw = 0.85
		1:
			pivot.rotation_degrees.z = 22.0
			mi.scale.x = -1.0
			start_yaw = 0.95
			end_yaw = -0.85
		_:
			pivot.rotation_degrees.z = -5.0
			start_yaw = -1.25
			end_yaw = 1.10

	pivot.rotation.y = facing_yaw + start_yaw
	mi.scale *= 0.65

	var dur := 0.28 if is_finisher else 0.22
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "rotation:y", facing_yaw + end_yaw, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(mi.scale.x * 1.75, mi.scale.y * 1.75, 1.0), dur * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_delay(dur * 0.35)
	tw.chain().tween_callback(pivot.queue_free)

## Spawns high-impact star flash, flying golden embers & floating 3D damage number on hit!
static func spawn_hit_impact(world_pos: Vector3, damage: float, is_heavy: bool = false, spark_col: Color = Color(1.0, 0.88, 0.42)) -> void:
	if instance == null:
		return
	instance._spawn_hit_impact_impl(world_pos, damage, is_heavy, spark_col)

func _spawn_hit_impact_impl(world_pos: Vector3, damage: float, is_heavy: bool, spark_col: Color) -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _tex_cache.get(TEX_SPARK, null)
	# Wave 2 AAA: gold starburst sprite layered over the impact for a punchier hit read.
	spawn_textured_starburst(world_pos + Vector3(0.0, 1.1, 0.0), 1.5 if is_heavy else 1.0, Color(1.08, 1.02, 0.92, 1.0), 0.2)

	# 1. Billboarded razor-sharp impact star burst
	var flash := MeshInstance3D.new()
	flash.name = "HitSparkFlash"
	var qm := QuadMesh.new()
	var sz := 2.15 if is_heavy else 1.45
	qm.size = Vector2(sz, sz)
	flash.mesh = qm
	flash.position = world_pos + Vector3(0.0, 1.25, 0.0)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(spark_col.r * 1.3, spark_col.g * 1.3, spark_col.b * 1.2, 1.0)
	flash.material_override = mat
	flash.scale = Vector3.ONE * 0.55
	parent.add_child(flash)

	var tw := flash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * (1.70 if is_heavy else 1.35), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30).set_delay(0.06)
	tw.chain().tween_callback(flash.queue_free)

	# 2. Flying glowing kinetic spark embers (6–9 sparks radiating cleanly)
	var spark_count := 9 if is_heavy else 6
	for i in spark_count:
		var sp := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.05, 0.05, 0.24 if is_heavy else 0.18)
		sp.mesh = sm
		sp.position = world_pos + Vector3(0.0, 1.05, 0.0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.albedo_color = Color(1.0, 0.85, 0.38, 0.95)
		sp.material_override = smat
		parent.add_child(sp)
		var ang := randf_range(0.0, TAU)
		var elev := randf_range(0.25, 0.95)
		var dist := randf_range(1.1, 2.6 if is_heavy else 1.8)
		var target_p := sp.position + Vector3(cos(ang) * dist, elev * dist * 0.7, sin(ang) * dist)
		sp.look_at(target_p, Vector3.UP)
		var stw := sp.create_tween()
		stw.set_parallel(true)
		stw.tween_property(sp, "position", target_p, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stw.tween_property(smat, "albedo_color:a", 0.0, 0.28)
		stw.chain().tween_callback(sp.queue_free)

	# 3. Crisp floating 3D damage number rising cleanly above target
	if damage > 0.5:
		var lbl := Label3D.new()
		lbl.text = "-%d%s" % [int(round(damage)), "!" if is_heavy else ""]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 44 if is_heavy else 34
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.06, 0.03, 0.02, 0.95)
		lbl.modulate = Color(1.0, 0.88, 0.26, 1.0) if is_heavy else Color(1.0, 0.96, 0.88, 1.0)
		lbl.pixel_size = 0.0085
		lbl.position = world_pos + Vector3(randf_range(-0.35, 0.35), 1.75, randf_range(-0.35, 0.35))
		parent.add_child(lbl)
		var ltw := lbl.create_tween()
		ltw.set_parallel(true)
		ltw.tween_property(lbl, "position:y", lbl.position.y + 1.15, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ltw.tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.35)
		ltw.chain().tween_callback(lbl.queue_free)

## Spawns a stylized dust/ash burst under the heroine's feet when dodging!
static func spawn_dodge_dust(world_pos: Vector3, dodge_dir: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	for i in 5:
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.32
		sm.radial_segments = 8
		sm.rings = 5
		puff.mesh = sm
		puff.position = world_pos + Vector3(randf_range(-0.4, 0.4), 0.18, randf_range(-0.4, 0.4))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.72, 0.68, 0.60, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		puff.material_override = mat
		parent.add_child(puff)
		var drift := -dodge_dir * randf_range(0.5, 1.3) + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.7), randf_range(-0.4, 0.4))
		var tw := puff.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "position", puff.position + drift, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "scale", Vector3.ONE * 2.2, 0.38)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
		tw.chain().tween_callback(puff.queue_free)

## Builds a roaring stylized Dragon fire vortex using fal's vfx_dragon_fire.png inside a hazard root!
static func populate_dragon_fire_vortex(hazard_root: Node3D, radius: float) -> void:
	if hazard_root == null:
		return
	var tex: Texture2D = null
	if instance != null:
		tex = instance._tex_cache.get(TEX_FIRE, null)
	elif ResourceLoader.exists(TEX_FIRE):
		tex = load(TEX_FIRE) as Texture2D

	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	if tex != null:
		flame_mat.albedo_texture = tex
	flame_mat.albedo_color = Color(1.0, 0.85, 0.55, 0.94)

	# 10 rising flame plumes arranged in an inner + outer vortex ring
	for i in 10:
		var ang := (float(i) / 10.0) * TAU
		var r := radius * (0.28 if i < 3 else 0.72)
		var q := MeshInstance3D.new()
		q.name = "DragonFlame_%d" % i
		var qm := QuadMesh.new()
		var h := 4.4 if i < 3 else 3.2
		qm.size = Vector2(h * 0.78, h)
		q.mesh = qm
		q.position = Vector3(cos(ang) * r, h * 0.45, sin(ang) * r)
		q.material_override = flame_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hazard_root.add_child(q)

## Spawns a golden purification burst on a Tower Relic Pedestal (Relics 1 & 2).
static func spawn_relic_burst(world_pos: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = instance._tex_cache.get(TEX_BLOOM, null)
	add_camera_trauma(0.42)

	var disc := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.0, 3.0)
	disc.mesh = qm
	disc.rotation_degrees.x = -90.0
	disc.position = world_pos + Vector3(0.0, 0.35, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.92, 0.58, 1.0)
	disc.material_override = mat
	parent.add_child(disc)

	var tw := disc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(disc, "scale", Vector3.ONE * 7.5, 1.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(disc, "rotation:y", PI * 0.85, 1.15)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.15).set_delay(0.25)
	tw.chain().tween_callback(disc.queue_free)

## Epic World Transformation spectacle: massive expanding golden-emerald rune shockwave + Tower sky beam!
static func spawn_world_transformation_wave(tower_pos: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = instance._tex_cache.get(TEX_BLOOM, null)
	add_camera_trauma(0.70)

	# 1. Giant expanding horizontal mandala shockwave sweeping across the entire valley!
	var wave := MeshInstance3D.new()
	wave.name = "WorldTransformShockwave"
	var qm := QuadMesh.new()
	qm.size = Vector2(12.0, 12.0)
	wave.mesh = qm
	wave.rotation_degrees.x = -90.0
	wave.position = Vector3(tower_pos.x, tower_pos.y + 1.2, tower_pos.z)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.96, 0.68, 1.0)
	wave.material_override = mat
	parent.add_child(wave)

	var tw := wave.create_tween()
	tw.set_parallel(true)
	tw.tween_property(wave, "scale", Vector3.ONE * 26.0, 2.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(wave, "rotation:y", PI * 0.6, 2.8)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.2).set_delay(1.6)
	tw.chain().tween_callback(wave.queue_free)

	# 2. Radiant golden sky beam ascending from The Tower!
	var beam := MeshInstance3D.new()
	beam.name = "WorldTransformBeam"
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 4.2
	cm.height = 95.0
	beam.mesh = cm
	beam.position = Vector3(tower_pos.x, tower_pos.y + 47.0, tower_pos.z)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(1.0, 0.94, 0.56, 0.58)
	beam.material_override = bmat
	parent.add_child(beam)

	var btw := beam.create_tween()
	btw.set_parallel(true)
	btw.tween_property(beam, "scale", Vector3(2.8, 1.0, 2.8), 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	btw.tween_property(bmat, "albedo_color:a", 0.0, 1.5).set_delay(1.1)
	btw.chain().tween_callback(beam.queue_free)

## Spawns GPUParticles3D burst helper for combat sparks, lunge dust, and river splashes!
static func spawn_gpu_burst(world_pos: Vector3, col: Color, amount: int = 16, speed: float = 5.0, gravity_y: float = -9.8, scale_val: float = 0.22) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var p := GPUParticles3D.new()
	p.name = "CombatGPUBurst"
	p.position = world_pos
	p.amount = amount
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 0.92
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.85, 0.0)
	pm.spread = 80.0
	pm.initial_velocity_min = speed * 0.55
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.scale_min = scale_val * 0.6
	pm.scale_max = scale_val * 1.3
	pm.color = col
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var spark_tex: Texture2D = instance._tex_cache.get(TEX_SPARK, null)
	if spark_tex != null:
		mat.albedo_texture = spark_tex
	mat.albedo_color = col
	qm.material = mat
	p.draw_pass_1 = qm
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(p.queue_free)

## Elemental Lightning / Dragon Breath Energy Arc Ribbon using fal.ai vfx_lightning_breath_arc.png!
static func spawn_elemental_breath_arc(origin: Vector3, forward_dir: Vector3, length: float = 9.5, is_lightning: bool = true) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = instance._tex_cache.get(TEX_LIGHTNING if is_lightning else TEX_FIRE, null)
	var fdir := Vector3(forward_dir.x, 0.0, forward_dir.z)
	fdir = fdir.normalized() if fdir.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)

	var pivot := Node3D.new()
	pivot.name = "ElementalBreathArcVFX"
	pivot.position = origin + Vector3(0.0, 1.35, 0.0)
	pivot.rotation.y = atan2(-fdir.x, -fdir.z)
	parent.add_child(pivot)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.65, 1.15, 1.65, 1.0) if is_lightning else Color(1.55, 0.82, 0.35, 1.0)

	# Crossed horizontal + vertical ribbons so the breath beam reads vividly from every OTS camera angle!
	for rot_z in [0.0, 90.0]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(length, 2.4)
		mi.mesh = qm
		mi.position = Vector3(0.0, 0.0, -length * 0.5)
		mi.rotation_degrees = Vector3(0.0, 90.0, rot_z)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)

	spawn_gpu_burst(origin + fdir * (length * 0.45) + Vector3(0.0, 1.1, 0.0), Color(0.55, 0.90, 1.0, 0.95) if is_lightning else Color(1.0, 0.55, 0.18, 0.95), 22, 6.5, -2.0, 0.28)
	add_camera_trauma(0.35)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "scale", Vector3(1.15, 1.35, 1.12), 0.36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42).set_delay(0.14)
	tw.chain().tween_callback(pivot.queue_free)

## Sweeping Monster Tail-Swipe / Claw Trail using fal.ai vfx_tail_swipe_trail.png!
static func spawn_tail_swipe_trail(origin: Vector3, facing_yaw: float, radius: float = 4.8) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = instance._tex_cache.get(TEX_TAIL_SWIPE, null)
	var pivot := Node3D.new()
	pivot.name = "TailSwipeTrailVFX"
	pivot.position = origin + Vector3(0.0, 1.05, 0.0)
	pivot.rotation.y = facing_yaw - 1.2
	parent.add_child(pivot)

	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 1.85, radius * 1.85)
	mi.mesh = qm
	mi.rotation_degrees = Vector3(-78.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(1.55, 0.85, 0.36, 1.0)
	mi.material_override = mat
	pivot.add_child(mi)

	spawn_gpu_burst(origin + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.55, 0.18, 0.95), 18, 7.0, -4.5, 0.25)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "rotation:y", facing_yaw + 1.45, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36).set_delay(0.12)
	tw.chain().tween_callback(pivot.queue_free)

## Boss Purple Shockwave Ground Decal + Expanding Additive Ring using fal.ai vfx_boss_purple_shockwave.png!
static func spawn_boss_purple_shockwave(origin: Vector3, radius: float = 7.2) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = instance._tex_cache.get(TEX_BOSS_SHOCKWAVE, null)

	var root_n := Node3D.new()
	root_n.name = "BossPurpleShockwaveVFX"
	root_n.position = Vector3(origin.x, origin.y + 0.12, origin.z)
	parent.add_child(root_n)

	# Godot Decal node projecting onto terrain/rocks + additive surface quad for GL Compatibility vividness!
	var dec := Decal.new()
	dec.size = Vector3(radius * 2.1, 3.0, radius * 2.1)
	if tex != null:
		dec.texture_albedo = tex
		dec.texture_emission = tex
	dec.emission_energy = 1.1
	dec.modulate = Color(0.88, 0.32, 1.0, 0.5)
	root_n.add_child(dec)

	var disc := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 2.1, radius * 2.1)
	disc.mesh = qm
	disc.rotation_degrees.x = -90.0
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.95, 0.40, 1.20, 0.55)
	disc.material_override = mat
	root_n.add_child(disc)

	root_n.scale = Vector3(0.18, 1.0, 0.18)
	spawn_gpu_burst(origin + Vector3(0.0, 0.45, 0.0), Color(0.86, 0.32, 1.0, 0.95), 24, 8.0, -3.5, 0.30)
	add_camera_trauma(0.55)
	var tw := root_n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root_n, "scale", Vector3(1.12, 1.0, 1.12), 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.48).set_delay(0.22)
	tw.chain().tween_callback(root_n.queue_free)

## Boss ground-slam impact (hKr37 reference): cracked dark disc, expanding shock
## ring, and glowing crystal shards erupting from the fissure, plus dust burst.
static func spawn_ground_slam_fx(origin: Vector3, radius: float = 5.0, crystal_col: Color = Color(0.45, 0.95, 1.0)) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var root_n := Node3D.new()
	root_n.name = "GroundSlamVFX"
	root_n.position = Vector3(origin.x, origin.y + 0.07, origin.z)
	parent.add_child(root_n)

	# Cracked scorch disc.
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = radius
	dm.bottom_radius = radius
	dm.height = 0.05
	dm.radial_segments = 24
	disc.mesh = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.albedo_color = Color(0.07, 0.05, 0.045, 0.72)
	disc.material_override = disc_mat
	root_n.add_child(disc)

	# Expanding shock ring.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.8
	tm.outer_radius = radius * 1.02
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = Color(crystal_col.r, crystal_col.g, crystal_col.b, 0.95)
	ring_mat.emission_enabled = true
	ring_mat.emission = crystal_col
	ring_mat.emission_energy_multiplier = 2.6
	ring.material_override = ring_mat
	root_n.add_child(ring)

	# Erupting crystal shards (pivot at base so they can grow out of the fissure).
	var shard_mat := StandardMaterial3D.new()
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.albedo_color = Color(crystal_col.r, crystal_col.g, crystal_col.b, 0.96)
	shard_mat.emission_enabled = true
	shard_mat.emission = crystal_col
	shard_mat.emission_energy_multiplier = 2.2
	var shards: Array = []
	var srng := RandomNumberGenerator.new()
	srng.randomize()
	for i in 9:
		var ang := (float(i) / 9.0) * TAU + srng.randf_range(-0.3, 0.3)
		var rr := radius * srng.randf_range(0.22, 0.78)
		var pivot := Node3D.new()
		pivot.position = Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)
		pivot.rotation = Vector3(srng.randf_range(-0.45, 0.45), 0.0, srng.randf_range(-0.45, 0.45))
		root_n.add_child(pivot)
		var shard := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		var sh_h := srng.randf_range(0.65, 1.35) * (radius / 5.0)
		sm.top_radius = 0.0
		sm.bottom_radius = 0.07 * (radius / 5.0)
		sm.height = sh_h
		sm.radial_segments = 6
		shard.mesh = sm
		shard.position = Vector3(0.0, sh_h * 0.5, 0.0)
		shard.material_override = shard_mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(shard)
		pivot.scale = Vector3(1.0, 0.05, 1.0)
		shards.append(pivot)

	# Wave 2 AAA: shockwave ring sprite expanding along the ground + starburst flash at the impact centre.
	var ring_tex: Texture2D = _w2_tex(TEX_W2_SLAM_RING)
	var ring_spr := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(radius * 2.35, radius * 2.35)
	ring_spr.mesh = rq
	ring_spr.position = Vector3(origin.x, origin.y + 0.14, origin.z)
	ring_spr.rotation.x = -PI * 0.5
	ring_spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := _additive_mat(Color(0.95, 0.86, 0.78, 1.0))
	if ring_tex != null:
		rmat.albedo_texture = ring_tex
	ring_spr.material_override = rmat
	parent.add_child(ring_spr)
	ring_spr.scale = Vector3(0.35, 0.35, 0.35)
	var rtw := ring_spr.create_tween()
	rtw.set_parallel(true)
	rtw.tween_property(ring_spr, "scale", Vector3(1.12, 1.12, 1.12), 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	rtw.tween_property(rmat, "albedo_color:a", 0.0, 0.55).set_delay(0.12)
	rtw.chain().tween_callback(ring_spr.queue_free)
	spawn_textured_starburst(origin + Vector3(0.0, 1.0, 0.0), radius * 0.8, Color(0.92, 0.85, 0.78, 1.0), 0.22)
	spawn_gpu_burst(origin + Vector3(0.0, 0.35, 0.0), Color(0.78, 0.66, 0.48, 0.9), 22, radius * 1.15, -6.5, 0.3)
	spawn_gpu_burst(origin + Vector3(0.0, 0.6, 0.0), Color(crystal_col.r, crystal_col.g, crystal_col.b, 0.95), 16, radius * 0.8, -9.0, 0.22)
	if radius >= 4.8:
		add_camera_trauma(0.45)
	var tw := root_n.create_tween()
	tw.set_parallel(true)
	for pivot in shards:
		tw.tween_property(pivot, "scale:y", 1.0, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "scale", Vector3(1.3, 1.0, 1.3), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_property(shard_mat, "albedo_color:a", 0.0, 0.55).set_delay(0.3)
	tw.tween_property(disc_mat, "albedo_color:a", 0.0, 1.4).set_delay(0.5)
	tw.chain().tween_callback(root_n.queue_free)

## Fluttering petal/ember burst (7OUZ reference): boss hits and phase changes
## shed slow, drifting petals instead of fast sparks.
static func spawn_petal_burst(world_pos: Vector3, col: Color = Color(1.0, 0.38, 0.52, 0.95), amount: int = 24) -> void:
	spawn_gpu_burst(world_pos, col, amount, 3.4, -1.3, 0.2)

## River Combat & Ragdoll Water Splash GPUParticles3D!
static func spawn_river_splash(world_pos: Vector3, intensity: float = 1.0) -> void:
	spawn_gpu_burst(
		world_pos + Vector3(0.0, 0.18, 0.0),
		Color(0.78, 0.94, 1.0, 0.92),
		int(round(14.0 * intensity)),
		4.8 * intensity,
		-14.0,
		0.24 * intensity
	)

## Blinding White/Gold Cross Parry Clash Spark (matching combat reference video c_45.jpg!)
static func spawn_parry_clash_spark(world_pos: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var pivot := Node3D.new()
	pivot.name = "ParryClashSparkVFX"
	pivot.position = world_pos + Vector3(0.0, 1.25, 0.0)
	parent.add_child(pivot)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.6, 1.5, 1.1, 1.0)
	var tex: Texture2D = instance._tex_cache.get(TEX_SPARK, null)
	if tex != null:
		mat.albedo_texture = tex

	# Razor-sharp horizontal + vertical cross flare beams!
	for beam_sz in [Vector3(4.2, 0.22, 0.12), Vector3(0.22, 2.8, 0.12), Vector3(0.12, 0.22, 4.2)]:
		var bm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = beam_sz
		bm.mesh = box
		bm.material_override = mat
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(bm)

	spawn_gpu_burst(world_pos + Vector3(0.0, 1.25, 0.0), Color(1.0, 0.95, 0.65, 1.0), 26, 9.0, -6.0, 0.24)
	add_camera_trauma(0.45)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "scale", Vector3.ONE * 1.45, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.26).set_delay(0.05)
	tw.chain().tween_callback(pivot.queue_free)

## Glowing Electric-Blue Dash Aura Trail on Dodge / Perfect Dodge!
static func spawn_blue_dash_aura(world_pos: Vector3, dash_dir: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var aura := MeshInstance3D.new()
	aura.name = "BlueDashAuraVFX"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.72
	cm.height = 1.65
	aura.mesh = cm
	aura.position = world_pos + Vector3(0.0, 0.88, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.28, 0.76, 1.55, 0.72)
	aura.material_override = mat
	parent.add_child(aura)
	spawn_gpu_burst(world_pos + Vector3(0.0, 0.9, 0.0), Color(0.32, 0.84, 1.0, 0.95), 18, 5.8, -2.5, 0.22)
	var tw := aura.create_tween()
	tw.set_parallel(true)
	tw.tween_property(aura, "position", aura.position + dash_dir * 1.8, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(aura, "scale", Vector3(1.5, 1.15, 1.5), 0.26)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.26)
	tw.chain().tween_callback(aura.queue_free)

## Crimson Anticipation Flash on Monster Wind-Up (matching combat reference video!)
static func spawn_crimson_telegraph_flash(world_pos: Vector3) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	spawn_textured_starburst(world_pos + Vector3(0.0, 1.25, 0.0), 1.1, Color(1.15, 0.25, 0.2, 1.0), 0.16)
	var flare := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.84
	flare.mesh = sm
	flare.position = world_pos + Vector3(0.0, 1.35, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.8, 0.14, 0.18, 0.95)
	flare.material_override = mat
	parent.add_child(flare)
	var tw := flare.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flare, "scale", Vector3(2.8, 0.45, 2.8), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30)
	tw.chain().tween_callback(flare.queue_free)

## High-Impact Crimson Finisher / Ultimate Skill [Q] Eruption Burst (matching c_15.jpg & c_90.jpg!)
static func spawn_crimson_ultimate_burst(world_pos: Vector3, radius: float = 6.5) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var root_n := Node3D.new()
	root_n.name = "CrimsonUltimateBurstVFX"
	root_n.position = world_pos + Vector3(0.0, 0.15, 0.0)
	parent.add_child(root_n)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.75, 0.14, 0.24, 0.96)

	# 12 Erupting Crimson Energy Spikes radiating outward!
	for i in 12:
		var ang := (float(i) / 12.0) * TAU
		var spike := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.26
		cm.height = 3.8
		cm.radial_segments = 5
		spike.mesh = cm
		spike.position = Vector3(cos(ang) * 1.4, 1.2, sin(ang) * 1.4)
		spike.rotation_degrees = Vector3(32.0, -rad_to_deg(ang) + 90.0, 0.0)
		spike.material_override = mat
		root_n.add_child(spike)

	# Sweeping Crimson Slash Rings + GPU Particle Storm!
	spawn_tail_swipe_trail(world_pos, 0.0, radius)
	spawn_tail_swipe_trail(world_pos, PI, radius)
	spawn_gpu_burst(world_pos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.18, 0.26, 1.0), 36, 11.0, -4.0, 0.34)
	add_camera_trauma(0.72)

	var tw := root_n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root_n, "scale", Vector3(radius * 0.42, 1.45, radius * 0.42), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.44).set_delay(0.14)
	tw.chain().tween_callback(root_n.queue_free)

# ==============================================================================
# WAVE 1 MONSTER VFX KIT (see hollow_pact/data/wave1_roster.md)
# Painterly high-fantasy primitives: curved ribbon arcs, ground runes, void
# flames, afterimages, soul tethers, orb trails, blade fans, screen flashes.
# All GL Compatibility-safe: additive unshaded materials, no dynamic lights.
# ==============================================================================

## True curved slash ribbon (ImmediateMesh strip with vertex-colour fade) —
## replaces flat quad cards for saw crescent / void crescent / blade dash.
static func spawn_ribbon_arc(origin: Vector3, facing_yaw: float, radius: float, arc_deg: float, color: Color, width: float = 0.58, life: float = 0.34, height: float = 1.05, sweep: float = 0.55) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var pivot := Node3D.new()
	pivot.name = "RibbonArcVFX"
	pivot.position = origin + Vector3(0.0, height, 0.0)
	pivot.rotation.y = facing_yaw
	parent.add_child(pivot)

	var im := ImmediateMesh.new()
	var half := deg_to_rad(arc_deg * 0.5)
	var steps := 20
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(-half, half, t)
		var env := sin(t * PI)
		var r_out := radius * (0.80 + 0.20 * env)
		var r_in := maxf(0.2, r_out - width * (0.35 + 0.65 * env))
		var c_core := Color(color.r, color.g, color.b, clampf(env * 1.15, 0.0, 1.0) * color.a)
		var c_edge := Color(color.r, color.g, color.b, env * 0.35 * color.a)
		im.surface_set_color(c_edge)
		im.surface_add_vertex(Vector3(sin(a) * r_in, 0.0, -cos(a) * r_in))
		im.surface_set_color(c_core)
		im.surface_add_vertex(Vector3(sin(a) * r_out, 0.06 * env, -cos(a) * r_out))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _additive_mat(Color.WHITE, true)
	mi.material_override = mat
	pivot.add_child(mi)

	spawn_gpu_burst(origin + Vector3(0.0, height, 0.0), Color(color.r, color.g, color.b, 0.9), 10, 4.5, -3.0, 0.2)
	var tw := pivot.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pivot, "rotation:y", facing_yaw + sweep, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(1.08, 1.0, 1.08), life * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, life).set_delay(life * 0.3)
	tw.chain().tween_callback(pivot.queue_free)

## Rotating procedural ground rune ring (arcane circles for the sorceress / blade summoner).
static func spawn_ground_rune(origin: Vector3, radius: float, color: Color, life: float = 0.9, style: String = "arcane") -> void:
	# Wave 2 AAA look: ornate textured sigil sprite (vfx2_rune_*.png) instead of vector rings.
	var key := "arcane"
	if style == "blade":
		key = "blade"
	elif style == "crimson":
		key = "crimson"
	var lift := 0.6 + 0.4 * color.r
	spawn_textured_rune(origin, radius, key, life, Color(1.02 * lift, 1.02, 1.02 * lift, 1.0))
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent != null:
		# faint ring echo under the sigil for 3D grounding
		var echo := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = maxf(0.05, radius * 0.9 - 0.05)
		tm.outer_radius = radius * 0.9 + 0.03
		tm.rings = 32
		tm.ring_segments = 5
		echo.mesh = tm
		echo.position = Vector3(origin.x, origin.y + 0.05, origin.z)
		echo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var emat := _additive_mat(Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.55))
		echo.material_override = emat
		parent.add_child(echo)
		echo.scale = Vector3(0.75, 1.0, 0.75)
		var tw := echo.create_tween()
		tw.set_parallel(true)
		tw.tween_property(echo, "scale", Vector3(1.08, 1.0, 1.08), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(emat, "albedo_color:a", 0.0, life * 0.35).set_delay(life * 0.65)
		tw.chain().tween_callback(echo.queue_free)

## Rising void-flame sprites (reaper hem / sorceress aura / energy drain).
static func spawn_void_flames(world_pos: Vector3, color: Color = Color(0.55, 0.36, 0.96), height: float = 2.2, life: float = 0.8) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var tex: Texture2D = _w2_tex(TEX_W2_VOID_FLAME)
	for i in 3:
		var ang := (float(i) / 3.0) * TAU + 0.7
		var off := Vector3(cos(ang) * 0.55, 0.0, sin(ang) * 0.55) if i > 0 else Vector3.ZERO
		var flame := MeshInstance3D.new()
		flame.name = "VoidFlameSprite"
		var qm := QuadMesh.new()
		var fh := height * (1.0 if i == 0 else 0.78)
		qm.size = Vector2(fh * 0.62, fh)
		flame.mesh = qm
		flame.position = world_pos + off + Vector3(0.0, fh * 0.5, 0.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _additive_mat(Color(1.05, 0.95, 1.15, 1.0))
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		if tex != null:
			mat.albedo_texture = tex
		flame.material_override = mat
		parent.add_child(flame)
		flame.scale = Vector3(0.7, 0.5, 0.7)
		var tw := flame.create_tween()
		tw.set_parallel(true)
		tw.tween_property(flame, "scale", Vector3(1.05, 1.25, 1.0), life * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(flame, "position:y", flame.position.y + 0.35, life * 0.6)
		tw.tween_property(mat, "albedo_color:a", 0.0, life * 0.55).set_delay(life * 0.35)
		tw.chain().tween_callback(flame.queue_free)
	spawn_gpu_burst(world_pos + Vector3(0.0, 0.4, 0.0), Color(color.r, color.g, color.b, 0.95), 16, 3.0, 1.8, 0.2)


## Dash ghost silhouette (orange cloak blink / blade dash / dodge).
static func spawn_afterimage(world_pos: Vector3, yaw: float, color: Color = Color(0.96, 0.65, 0.14), life: float = 0.32) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var ghost := MeshInstance3D.new()
	ghost.name = "AfterimageVFX"
	var cap := CapsuleMesh.new()
	cap.radius = 0.34
	cap.height = 1.75
	ghost.mesh = cap
	ghost.position = world_pos + Vector3(0.0, 0.9, 0.0)
	ghost.rotation.y = yaw
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _additive_mat(Color(color.r, color.g, color.b, 0.55))
	ghost.material_override = mat
	parent.add_child(ghost)
	var tw := ghost.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ghost, "scale", Vector3(0.7, 1.05, 0.7), life)
	tw.tween_property(mat, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(ghost.queue_free)

## Violet drain beam between a monster and its victim (void reaper soul_drain / sorceress nova).
static func spawn_soul_tether(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.55, 0.36, 0.96), duration: float = 0.55) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var beam := MeshInstance3D.new()
	beam.name = "SoulTetherVFX"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.11
	cm.height = 1.0
	cm.radial_segments = 6
	beam.mesh = cm
	var mat := _additive_mat(Color(color.r * 1.4, color.g * 1.3, color.b * 1.5, 0.9))
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	var a := from_pos + Vector3(0.0, 1.2, 0.0)
	var b := to_pos + Vector3(0.0, 1.1, 0.0)
	var d := b - a
	beam.scale = Vector3(1.0, maxf(0.1, d.length()), 1.0)
	if d.length() > 0.05:
		var up := d.normalized()
		var right := up.cross(Vector3.UP)
		if right.length() < 0.01:
			right = Vector3.RIGHT
		right = right.normalized()
		var fwd := right.cross(up).normalized()
		beam.global_transform = Transform3D(Basis(right, up, fwd), (a + b) * 0.5)
	spawn_gpu_burst(b, Color(color.r, color.g, color.b, 0.95), 14, 3.0, 1.0, 0.2)
	var tw := beam.create_tween()
	tw.set_parallel(true)
	tw.tween_property(beam, "scale", Vector3(0.2, beam.scale.y, 0.2), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_delay(duration * 0.4)
	tw.chain().tween_callback(beam.queue_free)

## Full-screen additive pulse for boss impacts / phase changes (headless-safe).
static func spawn_screen_flash(color: Color = Color(1.0, 1.0, 1.0), alpha: float = 0.32, duration: float = 0.25) -> void:
	if instance == null or DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.name = "ScreenFlashVFX"
	layer.layer = 30
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(color.r, color.g, color.b, 0.0)
	layer.add_child(rect)
	instance.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_property(rect, "color:a", alpha, duration * 0.25)
	tw.tween_property(rect, "color:a", 0.0, duration * 0.75)
	tw.tween_callback(layer.queue_free)

## Hoof / ember kick-up for the Skullhorn Satyr's charge.
static func spawn_ember_dust(world_pos: Vector3, dir: Vector3 = Vector3.ZERO, color: Color = Color(1.0, 0.27, 0.19)) -> void:
	if instance == null:
		return
	var off := dir.normalized() * 0.4 if dir.length() > 0.01 else Vector3.ZERO
	spawn_gpu_burst(world_pos + Vector3(0.0, 0.25, 0.0) + off, Color(color.r, color.g, color.b, 0.9), 10, 3.2, -2.0, 0.24)
	spawn_gpu_burst(world_pos + Vector3(0.0, 0.15, 0.0) + off, Color(0.55, 0.50, 0.45, 0.55), 8, 2.0, -1.0, 0.3)

## Expanding aqua ring + brine spray (abyssal lurker whirl / river strikes).
static func spawn_aqua_burst(world_pos: Vector3, radius: float = 3.2, color: Color = Color(0.5, 0.89, 0.88)) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.82
	tm.outer_radius = radius * 0.98
	tm.rings = 28
	ring.mesh = tm
	ring.position = Vector3(world_pos.x, world_pos.y + 0.12, world_pos.z)
	var mat := _additive_mat(Color(color.r * 1.3, color.g * 1.4, color.b * 1.4, 0.85))
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	spawn_gpu_burst(Vector3(world_pos.x, world_pos.y + 0.2, world_pos.z), Color(color.r, color.g, color.b, 0.95), 16, 5.0, -7.0, 0.26)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.35, 1.0, 1.35), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(ring.queue_free)

## Glowing projectile head + trailing streak (lurker brine spit / sorceress orbs / summoner daggers).
static func spawn_orb_trail(origin: Vector3, dir: Vector3, color: Color = Color(0.55, 0.36, 0.96), speed: float = 16.0, life: float = 0.8) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var d := dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	var orb := MeshInstance3D.new()
	orb.name = "OrbTrailVFX"
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	sm.radial_segments = 10
	sm.rings = 6
	orb.mesh = sm
	orb.position = origin
	orb.material_override = _additive_mat(Color(color.r * 1.8, color.g * 1.6, color.b * 1.8, 0.95))
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(orb)
	# glowing starburst halo for a bright, painterly projectile head
	var halo := MeshInstance3D.new()
	halo.name = "OrbHalo"
	var hq := QuadMesh.new()
	hq.size = Vector2(1.5, 1.5)
	halo.mesh = hq
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hmat := _additive_mat(Color(1.5, 1.35, 1.25, 0.9))
	hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var star_tex: Texture2D = _w2_tex(TEX_W2_IMPACT_STAR)
	if star_tex != null:
		hmat.albedo_texture = star_tex
	halo.material_override = hmat
	orb.add_child(halo)
	var trail := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 2.2)
	trail.mesh = qm
	trail.position = Vector3(0.0, 0.0, 1.1)
	var tmat := _additive_mat(Color(color.r, color.g, color.b, 0.5))
	trail.material_override = tmat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.add_child(trail)
	if speed > 0.1:
		orb.look_at(orb.global_position + d, Vector3.UP)
	var end_pos := origin + d * speed * life
	var tw := orb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(orb, "global_position", end_pos, life).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(tmat, "albedo_color:a", 0.0, life * 0.5).set_delay(life * 0.5)
	tw.chain().tween_callback(orb.queue_free)

## Fan of glowing blade streaks launched forward (blade_summoner dagger_volley / blade_ring).
static func spawn_blade_fan(origin: Vector3, yaw: float, count: int = 6, color: Color = Color(0.49, 0.97, 1.0), radius: float = 3.4) -> void:
	if instance == null:
		return
	var parent := instance.get_parent() as Node3D
	if parent == null:
		return
	var root_n := Node3D.new()
	root_n.name = "BladeFanVFX"
	root_n.position = origin + Vector3(0.0, 1.25, 0.0)
	root_n.rotation.y = yaw
	parent.add_child(root_n)
	var mat := _additive_mat(Color(color.r * 1.5, color.g * 1.5, color.b * 1.6, 0.95))
	for i in count:
		var t := (float(i) / float(maxi(1, count - 1))) - 0.5
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.06, 1.1)
		blade.mesh = bm
		blade.material_override = mat
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := t * deg_to_rad(64.0)
		blade.position = Vector3(-sin(ang) * 0.5, 0.0, -0.4)
		blade.rotation.y = -ang
		root_n.add_child(blade)
		var tw := blade.create_tween()
		tw.set_parallel(true)
		tw.tween_property(blade, "position", Vector3(-sin(ang) * radius, 0.0, -cos(ang) * radius), 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(blade, "scale", Vector3(0.2, 0.2, 1.8), 0.34)
	var twr := root_n.create_tween()
	twr.tween_property(mat, "albedo_color:a", 0.0, 0.4).set_delay(0.12)
	twr.tween_callback(root_n.queue_free)
	spawn_gpu_burst(origin + Vector3(0.0, 1.25, 0.0), Color(color.r, color.g, color.b, 0.95), 12, 5.5, -2.0, 0.18)
	spawn_textured_slash(origin, yaw, "cyan", radius * 0.95, -46.0, 0.30, Color(0.88, 1.02, 1.12, 1.0), 0.9)
