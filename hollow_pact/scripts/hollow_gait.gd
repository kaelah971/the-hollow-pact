class_name HollowGaitController
extends Node
## Unified Zero-Slide Locomotion & Procedural Gait Controller for ALL Bipeds & Quadrupeds:
## 1. Standard Humanoid Skeleton3D (zombie, werewolf, trader): wires real Godot AnimationTree
##    (AnimationNodeStateMachine + AnimationNodeBlendSpace1D for idle -> walk -> sprint + attack/hit)
##    driven strictly by horizontal velocity.length().
## 2. Mixamo Skeleton3D (vampire, guard, villagers): drives Walking clip speed-matched to velocity
##    PLUS explicit bone-level Hip -> Upper Leg -> Knee -> Lower Leg & Arm stride rotations!
## 3. Quadrupeds (barkhounds, wolves, boars, dragons, wild animals): builds REAL articulated 4-leg
##    Hip -> Upper Leg -> Knee -> Lower Leg pivot hierarchies (+ Head, Tail, Wings for dragons) AND
##    stride-synced vertex gait shader on the body mesh — diagonal trot transitioning to gallop!

enum RigMode { ANIM_TREE_BIPED, MIXAMO_BONE_BIPED, ARTICULATED_QUADRUPED, SCULPT_MOTION }

## Wave 1 single-mesh sculpts (Meshy static outputs, no skeleton): procedural hover /
## bob / forward-lean / attack-lunge motion applied to the body pivot. hover lifts the
## sculpted floaters; bob is the stride-synced vertical travel while moving; rock is
## idle sway; lean is the forward pitch at full speed; lunge is the strike pitch.
const SCULPT_PROFILES := {
	"skullhorn_satyr":  {"hover": 0.0,  "bob": 0.12, "rock": 0.15, "lean": 0.14, "lunge": 0.52},
	"abyssal_lurker":   {"hover": 0.0,  "bob": 0.07, "rock": 0.12, "lean": 0.10, "lunge": 0.42},
	"dusksaw_assassin": {"hover": 0.03, "bob": 0.06, "rock": 0.05, "lean": 0.17, "lunge": 0.42},
	"void_reaper":      {"hover": 0.40, "bob": 0.08, "rock": 0.06, "lean": 0.10, "lunge": 0.38},
	"blade_summoner":   {"hover": 0.04, "bob": 0.05, "rock": 0.04, "lean": 0.14, "lunge": 0.44},
	"void_sorceress":   {"hover": 0.35, "bob": 0.09, "rock": 0.06, "lean": 0.08, "lunge": 0.34},
	# Wave 2 roster (replaces every remaining legacy kind; see wave1_roster.md)
	"jaw_stalker":      {"hover": 0.0,  "bob": 0.08, "rock": 0.12, "lean": 0.16, "lunge": 0.46},
	"forest_colossus":  {"hover": 0.0,  "bob": 0.10, "rock": 0.08, "lean": 0.10, "lunge": 0.36},
	"infernal_ravager": {"hover": 0.0,  "bob": 0.11, "rock": 0.14, "lean": 0.14, "lunge": 0.50},
	"tusked_behemoth":  {"hover": 0.0,  "bob": 0.12, "rock": 0.14, "lean": 0.14, "lunge": 0.46},
	"smoke_wraith":     {"hover": 0.42, "bob": 0.10, "rock": 0.10, "lean": 0.12, "lunge": 0.40},
	"gorgon":           {"hover": 0.22, "bob": 0.10, "rock": 0.14, "lean": 0.10, "lunge": 0.36},
	"blue_tail_ninja":  {"hover": 0.05, "bob": 0.06, "rock": 0.05, "lean": 0.18, "lunge": 0.44},
	"storm_ape":        {"hover": 0.0,  "bob": 0.10, "rock": 0.12, "lean": 0.14, "lunge": 0.46},
	"dark_ring_angel":  {"hover": 0.55, "bob": 0.09, "rock": 0.06, "lean": 0.10, "lunge": 0.36},
	"lantern_moth_fae": {"hover": 0.58, "bob": 0.08, "rock": 0.08, "lean": 0.10, "lunge": 0.34},
	"obsidian_brute":   {"hover": 0.0,  "bob": 0.10, "rock": 0.08, "lean": 0.12, "lunge": 0.42},
	"frost_yeti":       {"hover": 0.0,  "bob": 0.11, "rock": 0.12, "lean": 0.13, "lunge": 0.46},
}

## Per-species quadruped gait profiles, reverse-engineered from reference animal locomotion:
##  cheetah: rotary-bound gallop, huge spine flexion, long stride, head stabilised.
##  hyena:   front-heavy lope/amble — big front-leg swing, smaller hind drive, sloped effort.
##  goat:    deliberate diagonal walk/trot, short stride, near-level spine, head-bob carriage.
##  wolf:    diagonal trot at cruise flowing into transverse gallop at speed.
##  boar:    diagonal amble, head-down carriage, stiff short strides, surge at charge.
##  dragon:  bound gallop + wing-assisted leaps, wings flap for flight.
const SPECIES_PROFILES := {
	"cheetah": {"stride_mul": 1.45, "gallop_at": 3.1, "spine_flex": 0.50, "bob": 0.17, "amp": 1.28, "front_amp": 1.05, "back_amp": 1.15, "rig_pitch": 0.0},
	"hyena":   {"stride_mul": 1.08, "gallop_at": 4.1, "spine_flex": 0.16, "bob": 0.07, "amp": 1.05, "front_amp": 1.28, "back_amp": 0.78, "rig_pitch": 0.10},
	"goat":    {"stride_mul": 0.82, "gallop_at": 99.0, "spine_flex": 0.07, "bob": 0.045, "amp": 0.82, "front_amp": 1.0, "back_amp": 1.0, "rig_pitch": -0.06},
	"wolf":    {"stride_mul": 1.18, "gallop_at": 3.6, "spine_flex": 0.28, "bob": 0.10, "amp": 1.08, "front_amp": 1.0, "back_amp": 1.05, "rig_pitch": 0.02},
	"boar":    {"stride_mul": 0.92, "gallop_at": 4.4, "spine_flex": 0.12, "bob": 0.06, "amp": 0.95, "front_amp": 1.1, "back_amp": 0.9, "rig_pitch": 0.16},
	"dragon":  {"stride_mul": 1.32, "gallop_at": 3.8, "spine_flex": 0.24, "bob": 0.09, "amp": 1.12, "front_amp": 1.05, "back_amp": 1.1, "rig_pitch": 0.03},
	"heavy_goat": {"stride_mul": 0.88, "gallop_at": 3.8, "spine_flex": 0.12, "bob": 0.10, "amp": 1.0, "front_amp": 1.12, "back_amp": 0.92, "rig_pitch": 0.08},
	"abyssal":    {"stride_mul": 1.06, "gallop_at": 4.3, "spine_flex": 0.18, "bob": 0.06, "amp": 0.96, "front_amp": 1.05, "back_amp": 0.95, "rig_pitch": 0.12},
}
var species: String = "wolf"
var _sculpt_profile: Dictionary = {}
var sculpt_leaning: float = 0.0
var _profile: Dictionary = {}
var _quad_rig: Node3D = null
var is_flying: bool = false
var _fly_t: float = 0.0
var _move_anim_t: float = 0.0
var _move_kind: String = ""

const QUAD_BODY_GAIT_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float phase = 0.0;
uniform float amp = 0.0;
uniform float leg_top = -0.05;
uniform float ground = -0.55;
uniform float hit_flash = 0.0;
uniform float telegraph_flash = 0.0;
void vertex() {
	float h = clamp((leg_top - VERTEX.y) / max(0.05, leg_top - ground), 0.0, 1.0);
	float diag = ((VERTEX.z > 0.0) != (VERTEX.x > 0.0)) ? 0.0 : 3.14159;
	float s = sin(phase + diag);
	VERTEX.z += s * amp * h;
	VERTEX.y += max(0.0, cos(phase + diag)) * amp * 0.55 * h * h;
	float breath = sin(TIME * 2.5) * 0.018 * (1.0 - h);
	VERTEX.x *= 1.0 + breath;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint_col.rgb;
	c = mix(c, vec3(1.0, 0.14, 0.14), telegraph_flash * 0.65);
	c = mix(c, vec3(1.0, 0.92, 0.85), hit_flash * 0.72);
	ALBEDO = c;
	ROUGHNESS = 0.88;
}
"""

static var _quad_shader: Shader = null

var mode: RigMode = RigMode.MIXAMO_BONE_BIPED
var stride_phase: float = 0.0
var last_speed: float = 0.0
var anim_tree: AnimationTree = null
var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var _state_playback: AnimationNodeStateMachinePlayback = null
var _body_pivot: Node3D = null
var _bones: Dictionary = {}
var _quad_legs: Array[Dictionary] = [] # [{hip, knee, phase_off, is_front}]
var _quad_head: Node3D = null
var _quad_tail: Node3D = null
var _quad_wings: Array[Node3D] = []
var _quad_shader_mat: ShaderMaterial = null
var _attack_anim_t: float = 0.0
var _hit_anim_t: float = 0.0
var _is_cowering: bool = false
var _is_windup: bool = false
var _stride_length: float = 1.65
var _walk_clip_name: String = ""

## Attach to a Biped model (Skeleton3D inside `model_holder`). Automatically detects Godot Humanoid
## vs Mixamo rig and mounts AnimationTree (BlendSpace1D) or Bone-Stride Gait!
func setup_biped(model_holder: Node3D, body_pivot: Node3D) -> void:
	_body_pivot = body_pivot
	if model_holder == null:
		return
	var skel := model_holder.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skel == null:
		for c in model_holder.find_children("*", "Skeleton3D", true, false):
			skel = c as Skeleton3D
			break
	skeleton = skel
	if skel == null:
		return

	_cache_biped_bones(skel)
	var is_godot_humanoid := skel.find_bone("LeftUpperLeg") >= 0 and skel.find_bone("RightUpperLeg") >= 0

	if is_godot_humanoid:
		# Build full AnimationPlayer + AnimationTree (StateMachine + BlendSpace1D idle/walk/sprint + attack + hit)!
		mode = RigMode.ANIM_TREE_BIPED
		var model_root: Node = model_holder.get_child(0) if model_holder.get_child_count() > 0 else model_holder
		anim_player = AnimationPlayer.new()
		anim_player.name = "GaitAnimPlayer"
		model_holder.add_child(anim_player)
		anim_player.root_node = anim_player.get_path_to(model_root)
		var lib := AnimUtil.build_library(
			anim_player,
			skel,
			["idle", "walk", "sprint", "slash", "hit"],
			["slash", "hit"]
		)
		anim_player.add_animation_library("", lib)
		_build_biped_anim_tree(model_holder, anim_player)
	else:
		# Mixamo skeleton: find embedded Walking clip AND run real-time bone stride controller!
		mode = RigMode.MIXAMO_BONE_BIPED
		for c in model_holder.find_children("*", "AnimationPlayer", true, false):
			anim_player = c as AnimationPlayer
			break
		if anim_player != null:
			for aname in anim_player.get_animation_list():
				var s := String(aname)
				if s != "RESET":
					_walk_clip_name = s
					var anim := anim_player.get_animation(aname)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					break

func _build_biped_anim_tree(holder: Node3D, ap: AnimationPlayer) -> void:
	var tree := AnimationTree.new()
	tree.name = "GaitAnimationTree"
	holder.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)

	var sm := AnimationNodeStateMachine.new()
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 6.0
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

	var n_idle := AnimationNodeAnimation.new()
	n_idle.animation = &"idle"
	var n_walk := AnimationNodeAnimation.new()
	n_walk.animation = &"walk"
	var n_run := AnimationNodeAnimation.new()
	n_run.animation = &"sprint"

	bs.add_blend_point(n_idle, 0.0, -1, &"idle")
	bs.add_blend_point(n_walk, 2.5, -1, &"walk")
	bs.add_blend_point(n_run, 5.5, -1, &"run")
	sm.add_node(&"Locomotion", bs)

	var n_atk := AnimationNodeAnimation.new()
	n_atk.animation = &"slash"
	sm.add_node(&"Attack", n_atk)

	var n_hit := AnimationNodeAnimation.new()
	n_hit.animation = &"hit"
	sm.add_node(&"Hit", n_hit)

	var t_start := AnimationNodeStateMachineTransition.new()
	t_start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Locomotion", t_start)

	var t_atk_back := AnimationNodeStateMachineTransition.new()
	t_atk_back.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	t_atk_back.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t_atk_back.xfade_time = 0.14
	sm.add_transition(&"Attack", &"Locomotion", t_atk_back)

	var t_hit_back := AnimationNodeStateMachineTransition.new()
	t_hit_back.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	t_hit_back.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t_hit_back.xfade_time = 0.12
	sm.add_transition(&"Hit", &"Locomotion", t_hit_back)

	tree.tree_root = sm
	tree.active = true
	anim_tree = tree
	_state_playback = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback

func _cache_biped_bones(skel: Skeleton3D) -> void:
	var lookup := {
		"hips": ["Hips", "mixamorig_Hips", "mixamorig:Hips"],
		"spine": ["Spine", "mixamorig_Spine", "mixamorig:Spine"],
		"chest": ["Chest", "Spine1", "mixamorig_Spine1", "mixamorig:Spine1"],
		"head": ["Head", "mixamorig_Head", "mixamorig:Head"],
		"l_uleg": ["LeftUpperLeg", "mixamorig_LeftUpLeg", "mixamorig:LeftUpLeg"],
		"l_lleg": ["LeftLowerLeg", "mixamorig_LeftLeg", "mixamorig:LeftLeg"],
		"r_uleg": ["RightUpperLeg", "mixamorig_RightUpLeg", "mixamorig:RightUpLeg"],
		"r_lleg": ["RightLowerLeg", "mixamorig_RightLeg", "mixamorig:RightLeg"],
		"l_uarm": ["LeftUpperArm", "mixamorig_LeftArm", "mixamorig:LeftArm"],
		"l_farm": ["LeftLowerArm", "mixamorig_LeftForeArm", "mixamorig:LeftForeArm"],
		"r_uarm": ["RightUpperArm", "mixamorig_RightArm", "mixamorig:RightArm"],
		"r_farm": ["RightLowerArm", "mixamorig_RightForeArm", "mixamorig:RightForeArm"],
	}
	for k in lookup.keys():
		var found := -1
		for cand in lookup[k]:
			found = skel.find_bone(String(cand))
			if found >= 0:
				break
		_bones[k] = found

## Builds a REAL Articulated 4-Legged Rig (Hip -> Upper Leg -> Knee -> Lower Leg + Paw, Head, Tail,
## plus articulated Wings for dragons!) AND attaches a stride-synced quadruped gait shader to the
## sculpted body mesh so ZERO quadrupeds ever glide!
func setup_quadruped(
	body_pivot: Node3D,
	model_holder: Node3D,
	tex_path: String,
	tint: Color,
	height: float,
	is_dragon: bool = false,
	p_species: String = "wolf"
) -> void:
	mode = RigMode.ARTICULATED_QUADRUPED
	_body_pivot = body_pivot
	species = p_species if SPECIES_PROFILES.has(p_species) else "wolf"
	_profile = SPECIES_PROFILES.get(species, SPECIES_PROFILES["wolf"])
	_stride_length = maxf(1.2, height * 1.15) * float(_profile.get("stride_mul", 1.0))
	_quad_legs.clear()
	_quad_wings.clear()

	# 1. Attach stride-synced gait vertex shader to the sculpted quadruped mesh (legs flex in sync!)
	if model_holder != null:
		var mi := model_holder.find_child("ResMesh", true, false) as MeshInstance3D
		if mi != null and mi.mesh != null:
			if _quad_shader == null:
				_quad_shader = Shader.new()
				_quad_shader.code = QUAD_BODY_GAIT_SHADER
			_quad_shader_mat = ShaderMaterial.new()
			_quad_shader_mat.shader = _quad_shader
			if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
				_quad_shader_mat.set_shader_parameter("albedo_tex", load(tex_path))
			_quad_shader_mat.set_shader_parameter("tint_col", tint)
			var ab := mi.mesh.get_aabb()
			_quad_shader_mat.set_shader_parameter("leg_top", ab.position.y + ab.size.y * 0.44)
			_quad_shader_mat.set_shader_parameter("ground", ab.position.y)
			mi.material_override = _quad_shader_mat

	# 2. Build REAL Articulated 4-Legged Hierarchy (Hip -> Upper Leg -> Knee -> Lower Leg + Paw)
	var rig := Node3D.new()
	rig.name = "ArticulatedQuadrupedRig"
	body_pivot.add_child(rig)
	_quad_rig = rig
	rig.rotation.x = float(_profile.get("rig_pitch", 0.0))

	var limb_mat := StandardMaterial3D.new()
	limb_mat.albedo_color = tint * Color(0.55, 0.50, 0.45)
	limb_mat.roughness = 0.88
	var paw_mat := StandardMaterial3D.new()
	paw_mat.albedo_color = Color(0.16, 0.14, 0.12)
	paw_mat.roughness = 0.82

	var hip_y := height * (0.42 if is_dragon else 0.46)
	var spread_x := height * (0.34 if is_dragon else 0.24)
	var front_z := -height * (0.36 if is_dragon else 0.34)
	var back_z := height * (0.36 if is_dragon else 0.34)
	var upper_len := hip_y * 0.54
	var lower_len := hip_y * 0.50
	var r_leg := maxf(0.06, height * 0.065)

	# Opposite-phase diagonal trot offsets: FL(0), BR(0.18), FR(PI), BL(PI+0.18)
	# Dragon: NO primitive rig legs — the sculpted Draalyyr mesh already has proper
	# legs/claws (trZna reference); duplicate cylinders read as orange traffic cones.
	var leg_specs: Array = [] if is_dragon else [
		{"name": "Leg_FL", "pos": Vector3(-spread_x, hip_y, front_z), "off": 0.0,        "front": true},
		{"name": "Leg_FR", "pos": Vector3(spread_x,  hip_y, front_z), "off": PI,         "front": true},
		{"name": "Leg_BL", "pos": Vector3(-spread_x, hip_y, back_z),  "off": PI + 0.22,  "front": false},
		{"name": "Leg_BR", "pos": Vector3(spread_x,  hip_y, back_z),  "off": 0.22,       "front": false},
	]
	for ls in leg_specs:
		var hip := Node3D.new()
		hip.name = String(ls["name"]) + "_HipPivot"
		hip.position = ls["pos"]
		rig.add_child(hip)

		var u_mesh := MeshInstance3D.new()
		var u_cm := CylinderMesh.new()
		u_cm.top_radius = r_leg * 1.15
		u_cm.bottom_radius = r_leg * 0.85
		u_cm.height = upper_len
		u_cm.radial_segments = 8
		u_mesh.mesh = u_cm
		u_mesh.position = Vector3(0.0, -upper_len * 0.5, 0.0)
		u_mesh.material_override = limb_mat
		hip.add_child(u_mesh)

		var knee := Node3D.new()
		knee.name = String(ls["name"]) + "_KneePivot"
		knee.position = Vector3(0.0, -upper_len, 0.0)
		hip.add_child(knee)

		var l_mesh := MeshInstance3D.new()
		var l_cm := CylinderMesh.new()
		l_cm.top_radius = r_leg * 0.82
		l_cm.bottom_radius = r_leg * 0.62
		l_cm.height = lower_len
		l_cm.radial_segments = 8
		l_mesh.mesh = l_cm
		l_mesh.position = Vector3(0.0, -lower_len * 0.5, 0.0)
		l_mesh.material_override = limb_mat
		knee.add_child(l_mesh)

		var paw := MeshInstance3D.new()
		var p_bm := BoxMesh.new()
		p_bm.size = Vector3(r_leg * 2.1, r_leg * 1.2, r_leg * 2.8)
		paw.mesh = p_bm
		paw.position = Vector3(0.0, -lower_len, -r_leg * 0.45)
		paw.material_override = paw_mat
		knee.add_child(paw)

		_quad_legs.append({
			"hip": hip,
			"knee": knee,
			"phase_off": float(ls["off"]),
			"is_front": bool(ls["front"]),
		})

	# Articulated Tail Pivot (non-dragon quadrupeds; the dragon's tail is sculpted)
	if is_dragon:
		_quad_tail = null
	else:
		_build_quad_tail(rig, hip_y, back_z, height, r_leg, limb_mat)

func _build_quad_tail(rig: Node3D, hip_y: float, back_z: float, height: float, r_leg: float, limb_mat: Material) -> void:
	_quad_tail = Node3D.new()
	_quad_tail.name = "TailPivot"
	_quad_tail.position = Vector3(0.0, hip_y * 1.18, back_z + height * 0.14)
	rig.add_child(_quad_tail)
	var tail_mi := MeshInstance3D.new()
	var t_cm := CylinderMesh.new()
	t_cm.top_radius = r_leg * 0.35
	t_cm.bottom_radius = r_leg * 0.85
	t_cm.height = height * 0.42
	t_cm.radial_segments = 8
	tail_mi.mesh = t_cm
	tail_mi.position = Vector3(0.0, 0.0, t_cm.height * 0.45)
	tail_mi.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	tail_mi.material_override = limb_mat
	_quad_tail.add_child(tail_mi)

	# Dragon wings are SCULPTED into the dragon mesh (tattered membranes, trZna reference):
	# adding primitive box wings on top made a double-wing slab that read as toy-like.
	# Flight is conveyed by body bob/pitch and the glide-swoop instead (_quad_wings stays empty).

func trigger_attack_anim() -> void:
	_attack_anim_t = 0.52
	if mode == RigMode.ANIM_TREE_BIPED and _state_playback != null:
		_state_playback.travel(&"Attack")

## Distinct named combat moves (punch / kick / bite_grab / scratch / leap_bite / slam),
## posed procedurally on the Mixamo bone overlay and quadruped rig on top of locomotion.
func trigger_move_anim(move_kind: String) -> void:
	_move_kind = move_kind
	_move_anim_t = 0.52
	if mode == RigMode.ANIM_TREE_BIPED and _state_playback != null:
		_state_playback.travel(&"Attack")

## Flight flag for the Level-5 dragon boss: wings beat hard, legs tuck, body pitches into the swoop.
func set_flying(on: bool) -> void:
	is_flying = on
	if on:
		_fly_t = 0.0

func trigger_hit_anim() -> void:
	_hit_anim_t = 0.34
	if mode == RigMode.ANIM_TREE_BIPED and _state_playback != null:
		_state_playback.travel(&"Hit")

func set_combat_flags(windup: bool, cowering: bool = false) -> void:
	_is_windup = windup
	_is_cowering = cowering

## Must be called every physics frame with actual horizontal velocity (m/s) & turn yaw rate!
func update_gait(delta: float, horiz_speed: float, turn_rate: float = 0.0) -> void:
	last_speed = horiz_speed
	if _attack_anim_t > 0.0:
		_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	if _hit_anim_t > 0.0:
		_hit_anim_t = maxf(0.0, _hit_anim_t - delta)
	if _move_anim_t > 0.0:
		_move_anim_t = maxf(0.0, _move_anim_t - delta)
	_fly_t += delta

	# Strictly advance stride phase proportional to actual ground speed (ZERO sliding!).
	# One full stride cycle covers exactly _stride_length metres of ground travel:
	# phase_delta = distance / stride_length * TAU. (A fudge factor here reads as skating.)
	var moving := horiz_speed > 0.22
	if moving:
		stride_phase += (horiz_speed * delta / maxf(0.8, _stride_length)) * TAU
	else:
		# Smoothly settle phase toward neutral standing pose
		stride_phase = fmod(stride_phase, TAU)

	match mode:
		RigMode.ANIM_TREE_BIPED:
			if anim_tree != null:
				anim_tree.set("parameters/Locomotion/blend_position", clampf(horiz_speed, 0.0, 6.0))
			if _body_pivot != null:
				var target_y := absf(sin(stride_phase)) * 0.05 if moving else 0.0
				_body_pivot.position.y = lerpf(_body_pivot.position.y, target_y, clampf(delta * 10.0, 0.0, 1.0))

		RigMode.MIXAMO_BONE_BIPED:
			_update_mixamo_biped_gait(delta, horiz_speed, moving)

		RigMode.ARTICULATED_QUADRUPED:
			_update_quadruped_gait(delta, horiz_speed, moving, turn_rate)

		RigMode.SCULPT_MOTION:
			_update_sculpt_motion(delta, horiz_speed, moving)

## Wave 1 static-sculpt locomotion: per-kind hover/bob + forward lean + attack lunge.
## (Single-mesh Meshy outputs have no skeleton; this keeps them alive instead of sliding statues.)
func setup_sculpt_motion(body_pivot: Node3D, kind: String) -> void:
	mode = RigMode.SCULPT_MOTION
	_body_pivot = body_pivot
	_sculpt_profile = SCULPT_PROFILES.get(kind, SCULPT_PROFILES["dusksaw_assassin"])
	species = kind
	_stride_length = 1.5
	_quad_legs.clear()
	_quad_wings.clear()

func get_sculpt_lean() -> float:
	return sculpt_leaning

func _update_sculpt_motion(delta: float, speed: float, moving: bool) -> void:
	var b := clampf(delta * 10.0, 0.0, 1.0)
	var hover := float(_sculpt_profile.get("hover", 0.0))
	var bob_amp := float(_sculpt_profile.get("bob", 0.06))
	var idle_sway := sin(_fly_t * 1.7) * 0.035 * (1.0 if hover > 0.05 else 0.3)
	var bob := absf(sin(stride_phase)) * bob_amp if moving else idle_sway
	if _is_windup:
		bob -= 0.06
	if _attack_anim_t > 0.0 or _move_anim_t > 0.0:
		bob += 0.10 * absf(sin(_fly_t * 14.0))
	if _body_pivot != null:
		_body_pivot.position.y = lerpf(_body_pivot.position.y, hover + bob, b)
	var lean := float(_sculpt_profile.get("lean", 0.12)) * clampf(speed / 4.5, 0.0, 1.0)
	if _move_anim_t > 0.0:
		lean += float(_sculpt_profile.get("lunge", 0.45)) * sin((_move_anim_t / 0.52) * PI)
	sculpt_leaning = lerpf(sculpt_leaning, lean, b)

func _set_bone_euler(key: String, deg: Vector3, blend: float) -> void:
	var idx: int = int(_bones.get(key, -1))
	if idx < 0 or skeleton == null:
		return
	var target_q := Quaternion.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))
	skeleton.set_bone_pose_rotation(idx, skeleton.get_bone_pose_rotation(idx).slerp(target_q, clampf(blend, 0.0, 1.0)))

func _update_mixamo_biped_gait(delta: float, speed: float, moving: bool) -> void:
	# 1. Scale embedded Walking clip strictly to speed (pause cleanly when stopped!)
	if anim_player != null and not _walk_clip_name.is_empty():
		if moving and not _is_cowering:
			if not anim_player.is_playing():
				anim_player.play(_walk_clip_name, 0.16)
			anim_player.speed_scale = clampf(speed / 2.2, 0.45, 2.2)
		else:
			if anim_player.is_playing():
				anim_player.pause()

	# 2. Explicit bone-level Upper Leg, Knee & Arm stride overlay (guarantees visible 2-leg strides!)
	var b := clampf(delta * 14.0, 0.0, 1.0)
	if _is_cowering:
		_set_bone_euler("spine", Vector3(28.0, 0.0, 0.0), b)
		_set_bone_euler("l_uarm", Vector3(-115.0, 0.0, -25.0), b)
		_set_bone_euler("r_uarm", Vector3(-115.0, 0.0, 25.0), b)
		_set_bone_euler("l_uleg", Vector3(-24.0, 0.0, 0.0), b)
		_set_bone_euler("r_uleg", Vector3(-24.0, 0.0, 0.0), b)
		_set_bone_euler("l_lleg", Vector3(44.0, 0.0, 0.0), b)
		_set_bone_euler("r_lleg", Vector3(44.0, 0.0, 0.0), b)
		return

	var run_fac := clampf(speed / 4.5, 0.0, 1.25)
	var swing := sin(stride_phase) * 38.0 * run_fac if moving else 0.0
	var l_knee := maxf(0.0, -cos(stride_phase)) * 48.0 * run_fac if moving else 0.0
	var r_knee := maxf(0.0, cos(stride_phase)) * 48.0 * run_fac if moving else 0.0

	_set_bone_euler("l_uleg", Vector3(swing, 0.0, 0.0), b)
	_set_bone_euler("r_uleg", Vector3(-swing, 0.0, 0.0), b)
	_set_bone_euler("l_lleg", Vector3(l_knee, 0.0, 0.0), b)
	_set_bone_euler("r_lleg", Vector3(r_knee, 0.0, 0.0), b)

	if _move_anim_t > 0.0:
		# Named special moves, each with its own pose language (Antigravity pass had one generic attack).
		var mp := sin((_move_anim_t / 0.52) * PI)
		match _move_kind:
			"kick", "leaping_kick":
				# Rear-leg kick: thigh drives forward/up, knee snaps straight, torso counter-twists.
				_set_bone_euler("r_uleg", Vector3(-105.0 * mp, 0.0, 6.0), b * 1.5)
				_set_bone_euler("r_lleg", Vector3(10.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("l_uleg", Vector3(18.0 * mp, 0.0, 0.0), b)
				_set_bone_euler("spine", Vector3(-10.0 * mp, 34.0 * mp, 0.0), b * 1.4)
				_set_bone_euler("r_uarm", Vector3(35.0 * mp, 0.0, 30.0), b)
				_set_bone_euler("l_uarm", Vector3(-55.0 * mp, 0.0, -25.0), b)
			"bite_grab":
				# Zombie head-bite: whole torso lunges in, neck cranes down, arms grab forward.
				_set_bone_euler("spine", Vector3(48.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("chest", Vector3(30.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("head", Vector3(38.0 * mp, 0.0, 8.0 * mp), b * 1.5)
				_set_bone_euler("l_uarm", Vector3(-95.0 * mp, 0.0, -28.0), b * 1.4)
				_set_bone_euler("r_uarm", Vector3(-95.0 * mp, 0.0, 28.0), b * 1.4)
				_set_bone_euler("l_farm", Vector3(-70.0 * mp, 0.0, 0.0), b * 1.4)
				_set_bone_euler("r_farm", Vector3(-70.0 * mp, 0.0, 0.0), b * 1.4)
			"slam":
				_set_bone_euler("spine", Vector3(55.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("l_uarm", Vector3(-140.0 * mp, 0.0, -12.0), b * 1.5)
				_set_bone_euler("r_uarm", Vector3(-140.0 * mp, 0.0, 12.0), b * 1.5)
				_set_bone_euler("l_farm", Vector3(-25.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("r_farm", Vector3(-25.0 * mp, 0.0, 0.0), b * 1.5)
			"shadow_slash":
				# Vampire blink-slash: deep torso coil unwinds into a wide backhand sweep.
				_set_bone_euler("spine", Vector3(12.0 * mp, -58.0 * mp, 0.0), b * 1.5)
				_set_bone_euler("r_uarm", Vector3(-35.0 * mp, -75.0 * mp, 55.0 * mp), b * 1.5)
				_set_bone_euler("r_farm", Vector3(-15.0, 0.0, 0.0), b * 1.5)
				_set_bone_euler("l_uarm", Vector3(30.0 * mp, 20.0, -35.0), b)
			_: # punch_combo and anything else: fast cross punch with hip twist
				_set_bone_euler("r_uarm", Vector3(-135.0 * mp, -18.0 * mp, 12.0), b * 1.5)
				_set_bone_euler("r_farm", Vector3(-18.0 * mp, 0.0, 0.0), b * 1.5)
				_set_bone_euler("l_uarm", Vector3(-70.0 * mp, 12.0, -20.0), b * 1.3)
				_set_bone_euler("spine", Vector3(14.0 * mp, -30.0 * mp, 0.0), b * 1.4)
	elif _attack_anim_t > 0.0:
		var atk_p := sin((_attack_anim_t / 0.52) * PI)
		_set_bone_euler("r_uarm", Vector3(-125.0 * atk_p, -25.0 * atk_p, 18.0), b * 1.4)
		_set_bone_euler("l_uarm", Vector3(-45.0 * atk_p, 15.0 * atk_p, -15.0), b * 1.4)
		_set_bone_euler("spine", Vector3(16.0 * atk_p, -22.0 * atk_p, 0.0), b * 1.4)
	elif _is_windup:
		_set_bone_euler("r_uarm", Vector3(-145.0, 20.0, 35.0), b)
		_set_bone_euler("spine", Vector3(-14.0, 20.0, 0.0), b)
	elif _hit_anim_t > 0.0:
		_set_bone_euler("spine", Vector3(-22.0, 0.0, 0.0), b * 1.5)
	else:
		_set_bone_euler("l_uarm", Vector3(-swing * 0.72, 0.0, -8.0), b)
		_set_bone_euler("r_uarm", Vector3(swing * 0.72, 0.0, 8.0), b)
		_set_bone_euler("spine", Vector3(6.0 * run_fac, 0.0, 0.0), b)

	if _body_pivot != null:
		var bob := absf(sin(stride_phase)) * 0.08 * run_fac if moving else 0.0
		_body_pivot.position.y = lerpf(_body_pivot.position.y, bob, clampf(delta * 12.0, 0.0, 1.0))

func _update_quadruped_gait(delta: float, speed: float, moving: bool, turn_rate: float) -> void:
	var gallop_at := float(_profile.get("gallop_at", 3.6))
	var gallop_blend := clampf((speed - gallop_at) / 2.4, 0.0, 1.0) if gallop_at < 90.0 else 0.0
	var amp_factor := (clampf(speed / 4.2, 0.0, 1.35) * float(_profile.get("amp", 1.0))) if moving else 0.0
	var b := clampf(delta * 14.0, 0.0, 1.0)

	# 1. Drive all 4 Articulated Hip -> Knee pivots (diagonal trot -> bound gallop!)
	for leg in _quad_legs:
		var hip: Node3D = leg["hip"]
		var knee: Node3D = leg["knee"]
		var is_front: bool = bool(leg["is_front"])
		var trot_off: float = float(leg["phase_off"])
		var gallop_off := 0.0 if is_front else PI * 0.85
		var eff_off := lerpf(trot_off, gallop_off, gallop_blend)
		var ph := stride_phase + eff_off

		var hip_deg := 0.0
		var knee_deg := 0.0
		var leg_amp := amp_factor * float(_profile.get("front_amp" if is_front else "back_amp", 1.0))
		if is_flying:
			# Airborne dragon: forelegs reach, hindlegs trail tucked (flight pose, not gait).
			hip_deg = -38.0 if is_front else 30.0
			knee_deg = 30.0 if is_front else 46.0
		elif _move_anim_t > 0.0 and is_front and _move_kind in ["scratch", "bite_grab", "leap_bite", "pounce_scratch"]:
			var swipe := sin((_move_anim_t / 0.52) * PI)
			hip_deg = -82.0 * swipe
			knee_deg = 48.0 * swipe
		elif _attack_anim_t > 0.0 and is_front:
			var swipe := sin((_attack_anim_t / 0.52) * PI)
			hip_deg = -68.0 * swipe
			knee_deg = 42.0 * swipe
		elif _is_windup and is_front:
			hip_deg = -44.0
			knee_deg = 54.0
		elif moving:
			hip_deg = sin(ph) * 42.0 * leg_amp
			knee_deg = maxf(0.0, cos(ph)) * 56.0 * leg_amp * (1.0 if is_front else -0.85)

		hip.rotation.x = lerpf(hip.rotation.x, deg_to_rad(hip_deg), b)
		knee.rotation.x = lerpf(knee.rotation.x, deg_to_rad(knee_deg), b)

	# 2. Tail whip & Dragon wing beats!
	if _quad_tail != null:
		var tail_sway := sin(stride_phase * 0.85) * (28.0 if moving else 8.0)
		if _attack_anim_t > 0.0:
			tail_sway = sin((_attack_anim_t / 0.52) * TAU) * 65.0
		_quad_tail.rotation.y = lerpf(_quad_tail.rotation.y, deg_to_rad(tail_sway), b)

	for wi in _quad_wings.size():
		var wp: Node3D = _quad_wings[wi]
		var sgn := -1.0 if wi == 0 else 1.0
		var flap := sin(stride_phase * 1.15) * (36.0 if moving else 14.0)
		if is_flying:
			flap = sin(_fly_t * 9.0) * 58.0
		elif _attack_anim_t > 0.0 or _is_windup:
			flap = 46.0 if _is_windup else -38.0
		wp.rotation.z = lerpf(wp.rotation.z, deg_to_rad(sgn * flap), b)

	# Species spine: cheetah-style flexion at gallop, near-rigid carriage for hyena/goat/boar.
	# Applied to the rig (not the body pivot) so the monster IK pitch keeps ownership of rotation.x.
	if _quad_rig != null:
		var base_pitch := float(_profile.get("rig_pitch", 0.0))
		var flex := sin(stride_phase) * float(_profile.get("spine_flex", 0.2)) * gallop_blend if moving else 0.0
		var fly_pitch := 0.22 if is_flying else 0.0
		_quad_rig.rotation.x = lerpf(_quad_rig.rotation.x, base_pitch + flex + fly_pitch, b)

	# 3. Sync stride-locked vertex shader on the sculpted quadruped body!
	if _quad_shader_mat != null:
		_quad_shader_mat.set_shader_parameter("phase", stride_phase)
		_quad_shader_mat.set_shader_parameter("amp", clampf(speed * 0.065, 0.0, 0.34) if moving else 0.0)
		_quad_shader_mat.set_shader_parameter("hit_flash", 1.0 if _hit_anim_t > 0.16 else 0.0)
		_quad_shader_mat.set_shader_parameter("telegraph_flash", 1.0 if _is_windup else 0.0)

	# 4. Vertical stride bob & subtle turn bank lean (per-species bob amplitude;
	# cheetah bounds high at gallop, hyena/goat stay low and level)
	if _body_pivot != null:
		var bob := absf(sin(stride_phase * 1.0)) * float(_profile.get("bob", 0.1)) * amp_factor if moving else 0.0
		if is_flying:
			bob = 0.24 + sin(_fly_t * 9.0) * 0.13 # wing-beat hover bob (sculpted wings glide, body surges)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, bob, clampf(delta * 12.0, 0.0, 1.0))
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, clampf(turn_rate * 0.18, -0.22, 0.22), clampf(delta * 8.0, 0.0, 1.0))
