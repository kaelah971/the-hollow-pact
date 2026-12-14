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
