class_name HollowNPC
extends Interactable
## Living City Resident / NPC entity for The Hollow Pact:
## - Joins `"citizens"` group with own HP (`100 HP`) & dynamic distress/rescue state
## - Uses real `HollowGaitController` (zero-slide 2-legged strides synced strictly to velocity)
## - Uses a real `BeehaveTree` (`CitizenBeehaveTree`) for Flee / Cower behavior when monsters approach!
## - Triggers `[!] SAVE CITIZEN` HUD/world marker when attacked; heals & rewards hero when saved!

signal citizen_attacked(npc: HollowNPC, attacker: Node)
signal citizen_rescued(npc: HollowNPC)

const FRIENDLY_COLOR := Color(0.086, 0.639, 0.290)
const DISTRESS_A := Color(0.98, 0.80, 0.08)
const DISTRESS_B := Color(0.90, 0.18, 0.18)
const HOSTILE_COLOR := Color(0.75, 0.18, 0.22)

@export var npc_id: String = "npc_villager"
@export var npc_name: String = "Villager"
@export var npc_role: String = "RESIDENT"
@export var walk_speed: float = 2.4

var day_waypoints: Array = []
var night_pos: Vector3 = Vector3.ZERO
var safe_home_pos: Vector3 = Vector3.ZERO

var max_hp: float = 100.0
var hp: float = 100.0
var is_in_distress: bool = false
var is_under_attack: bool = false
var is_being_carried: bool = false
var is_hostile: bool = false
var is_celebrating: bool = false
var is_fleeing: bool = false
var is_cowering: bool = false
var threatening_monster: Node3D = null

const NPC_MODELS := {
	"npc_trader":       {"path": "res://assets/trader/trader.scn", "height": 1.80, "yaw": 180.0},
	"npc_fisherman":    {"path": "res://assets/hollow_pact/characters/fisherman.glb", "height": 1.78, "yaw": 180.0},
	"npc_island_merch": {"path": "res://assets/hollow_pact/characters/island_merchant.glb", "height": 1.80, "yaw": 180.0},
	"npc_tavern":       {"path": "res://assets/hollow_pact/characters/tavern_keeper.glb", "height": 1.80, "yaw": 180.0},
	"npc_hunter":       {"path": "res://assets/hollow_pact/characters/woods_hunter.glb", "height": 1.82, "yaw": 180.0},
	"npc_elder":        {"path": "res://assets/hollow_pact/characters/elderly_villager.glb", "height": 1.62, "yaw": 180.0},
	"npc_villager_01":  {"path": "res://assets/hollow_pact/characters/villager_female.glb", "height": 1.68, "yaw": 180.0},
	"npc_villager_02":  {"path": "res://assets/hollow_pact/characters/villager_male.glb", "height": 1.76, "yaw": 180.0},
	"npc_villager_03":  {"path": "res://assets/hollow_pact/characters/villager_male.glb", "height": 1.78, "yaw": 180.0},
	"npc_villager_04":  {"path": "res://assets/hollow_pact/characters/villager_female.glb", "height": 1.66, "yaw": 180.0},
}

# --- BEEHAVE LEAVES FOR CITIZEN FLEE / COWER ---
class CitizenThreatNearCondition extends ConditionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is HollowNPC and (actor as HollowNPC).find_nearest_threat() != null:
			return SUCCESS
		return FAILURE

class CitizenFleeCowerAction extends ActionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is HollowNPC:
			(actor as HollowNPC).step_flee_or_cower()
			return RUNNING
		return FAILURE

class CitizenPatrolAction extends ActionLeaf:
	func tick(actor: Node, _bb: BeehaveBlackboard) -> int:
		if actor is HollowNPC:
			(actor as HollowNPC).step_normal_routine()
			return RUNNING
		return FAILURE

var _wp_index: int = 0
var _wait_timer: float = 0.0
var _pulse_t: float = 0.0
var _body_mat: StandardMaterial3D
var _was_night: bool = false
var _model_holder: Node3D = null
var _gait: HollowGaitController = null
var _beehave_tree: BeehaveTree = null
var _current_speed: float = 0.0
var _step_dt: float = 0.016
var _attack_alert_t: float = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("hp_npc")
	add_to_group("citizens")
	action_verb = "Talk to"
	display_name = npc_name
	interact_range = 3.5
	if day_waypoints.is_empty():
		day_waypoints = [global_position]
	if night_pos == Vector3.ZERO:
		night_pos = global_position
	if safe_home_pos == Vector3.ZERO:
		safe_home_pos = night_pos
	_build_npc_visual()
	_attach_citizen_beehave_tree()
	_was_night = HollowWorldState.is_night
	_apply_schedule_immediate()

func _build_npc_visual() -> void:
	var vm := _ensure_visual_mesh_node()
	var label_txt := "%s - %s" % [npc_name.to_upper(), npc_role.to_upper()]
	var cfg: Dictionary = NPC_MODELS.get(npc_id, {})
	var model_path := String(cfg.get("path", ""))
	if not model_path.is_empty():
		_model_holder = HollowVisuals.mount_scene(vm, model_path, float(cfg.get("height", 1.76)), 1, float(cfg.get("yaw", 180.0)))
		if _model_holder != null:
			_gait = HollowGaitController.new()
			_gait.name = "CitizenGaitController"
			add_child(_gait)
			_gait.setup_biped(_model_holder, vm)
			_label_3d = create_floating_label(vm, label_txt, Vector3(0.0, float(cfg.get("height", 1.76)) + 0.45, 0.0), Color(1.0, 0.96, 0.72))
			return

	var cap := CapsuleMesh.new()
	cap.radius = 0.36
	cap.height = 1.72
	var mi := setup_greybox_visual(cap, FRIENDLY_COLOR, label_txt, 2.25, Vector3(0.0, 0.86, 0.0), true)
	if mi.material_override is StandardMaterial3D:
		_body_mat = mi.material_override as StandardMaterial3D

func _attach_citizen_beehave_tree() -> void:
	_beehave_tree = BeehaveTree.new()
	_beehave_tree.name = "CitizenBeehaveTree"
	_beehave_tree.actor_node_path = NodePath("..")
	var sel := SelectorComposite.new()
	sel.name = "CitizenRootSelector"

	var flee_seq := SequenceComposite.new()
	flee_seq.name = "CitizenFleeSequence"
	flee_seq.add_child(CitizenThreatNearCondition.new())
	flee_seq.add_child(CitizenFleeCowerAction.new())
	sel.add_child(flee_seq)

	sel.add_child(CitizenPatrolAction.new())
	_beehave_tree.add_child(sel)
	add_child(_beehave_tree)

func is_targetable_citizen() -> bool:
	return not is_being_carried and hp > 1.0 and not is_indoors_routine()

func find_nearest_threat() -> Node3D:
	if is_being_carried or not is_inside_tree():
		threatening_monster = null
		return null
	var best: Node3D = null
	var best_d := 13.5
	for grp in ["hp_tactical_monster", "hp_monster"]:
		for m in get_tree().get_nodes_in_group(grp):
			if not (m is Node3D) or not is_instance_valid(m):
				continue
			if "is_dead" in m and bool(m.get("is_dead")):
				continue
			var mn := m as Node3D
			if not mn.visible:
				continue
			var d := global_position.distance_to(mn.global_position)
			if d < best_d:
				best_d = d
				best = mn
	threatening_monster = best
	return best

func apply_citizen_damage(amount: float, attacker: Node = null) -> void:
	if hp <= 0.0:
		return
	hp = maxf(10.0, hp - amount) # Stays alive in critical distress so the player can always save them!
	is_under_attack = true
	_attack_alert_t = 12.0
	if attacker is Node3D:
		threatening_monster = attacker as Node3D
	if _gait != null:
		_gait.trigger_hit_anim()
	if _label_3d != null:
		_label_3d.text = "[!] SAVE CITIZEN: %s (%d%% HP)" % [npc_name.to_upper(), int(round(hp))]
		_label_3d.modulate = DISTRESS_B
	HollowAudio.play_3d("rescue_alert", global_position, -4.0, 42.0)
	citizen_attacked.emit(self, attacker)

func complete_hero_rescue() -> void:
	is_under_attack = false
	is_fleeing = false
	is_cowering = false
	_attack_alert_t = 0.0
	hp = max_hp
	if _label_3d != null:
		_label_3d.text = "%s - SAVED!" % npc_name.to_upper()
		_label_3d.modulate = Color(0.45, 1.0, 0.58)
	citizen_rescued.emit(self)

func _apply_schedule_immediate() -> void:
	if is_in_distress or is_being_carried or is_under_attack:
		return
	if HollowWorldState.is_night:
		global_position = night_pos
	elif not day_waypoints.is_empty():
		global_position = day_waypoints[0]

func set_distress_mode(active: bool) -> void:
	is_in_distress = active
	if _label_3d != null:
		if active:
			_label_3d.text = "[!] SAVE CITIZEN: %s" % npc_name.to_upper()
			_label_3d.modulate = DISTRESS_A
		else:
			_label_3d.text = "%s - %s" % [npc_name.to_upper(), npc_role.to_upper()]
			_label_3d.modulate = Color(1.0, 0.96, 0.72)
	if not active and _body_mat != null:
		_body_mat.albedo_color = HOSTILE_COLOR if is_hostile else FRIENDLY_COLOR

func set_hostile_mode(hostile: bool) -> void:
	is_hostile = hostile
	if _body_mat != null and not is_in_distress:
		_body_mat.albedo_color = HOSTILE_COLOR if hostile else FRIENDLY_COLOR
	if _label_3d != null and not is_in_distress:
		_label_3d.text = "%s - %s" % [npc_name.to_upper(), "HOSTILE" if hostile else npc_role.to_upper()]

func set_celebrating(celebrating: bool) -> void:
	is_celebrating = celebrating
	if celebrating and _label_3d != null:
		_label_3d.text = "%s - RESTORED!" % npc_name.to_upper()

func is_indoors_routine() -> bool:
	return HollowWorldState.is_night and not is_in_distress and not is_under_attack and not is_celebrating

func _physics_process(delta: float) -> void:
	_step_dt = delta
	_pulse_t += delta
	if _attack_alert_t > 0.0:
		_attack_alert_t -= delta
		if _attack_alert_t <= 0.0 and threatening_monster == null:
			is_under_attack = false
			if _label_3d != null:
				_label_3d.text = "%s - %s" % [npc_name.to_upper(), npc_role.to_upper()]
				_label_3d.modulate = Color(1.0, 0.96, 0.72)

	if is_in_distress or is_under_attack:
		var flash := sin(_pulse_t * 10.0) > 0.0
		if _body_mat != null:
			_body_mat.albedo_color = DISTRESS_A if flash else DISTRESS_B
		if _label_3d != null:
			_label_3d.modulate = DISTRESS_A if flash else DISTRESS_B

	if is_being_carried:
		_current_speed = 0.0
		if _gait != null:
			_gait.update_gait(delta, 0.0)
		return

	if _gait != null:
		_gait.set_combat_flags(false, is_cowering)
		_gait.update_gait(delta, _current_speed)

func step_flee_or_cower() -> void:
	if threatening_monster == null or not is_instance_valid(threatening_monster):
		is_fleeing = false
		is_cowering = false
		_current_speed = 0.0
		return
	var away := global_position - threatening_monster.global_position
	away.y = 0.0
	var d := away.length()
	# If low HP or very cornered -> Cower defensively; otherwise sprint-flee toward safety!
	if hp < 45.0 or d < 2.2:
		is_fleeing = false
		is_cowering = true
		_current_speed = 0.0
	else:
		is_fleeing = true
		is_cowering = false
		var dir := away.normalized() if d > 0.01 else Vector3(0.0, 0.0, 1.0)
		var flee_spd := walk_speed * 1.55
		global_position += dir * flee_spd * _step_dt
		# Keep inside village bounds so villagers never flee off the map!
		global_position.x = clampf(global_position.x, -34.0, 34.0)
		global_position.z = clampf(global_position.z, -20.0, 32.0)
		_current_speed = flee_spd
		var vm := get_node_or_null("VisualMesh") as Node3D
		if vm != null:
			vm.rotation.y = lerp_angle(vm.rotation.y, atan2(-dir.x, -dir.z), clampf(_step_dt * 10.0, 0.0, 1.0))

func step_normal_routine() -> void:
	is_fleeing = false
	is_cowering = false
	if is_in_distress or is_being_carried:
		_current_speed = 0.0
		return
	if is_celebrating:
		_current_speed = 0.0
		var vm := get_node_or_null("VisualMesh") as Node3D
		if vm != null:
			vm.position.y = absf(sin(_pulse_t * 4.5 + global_position.x)) * 0.25
		return
	if HollowWorldState.is_night != _was_night:
		_was_night = HollowWorldState.is_night
		if HollowWorldState.is_night and not is_under_attack:
			global_position = night_pos
		elif not day_waypoints.is_empty():
			global_position = day_waypoints[0]
			_wp_index = 0
		_current_speed = 0.0
		return

	if HollowWorldState.is_night and not is_under_attack:
		_move_toward_point(night_pos, _step_dt)
	elif day_waypoints.size() > 1:
		var target: Vector3 = day_waypoints[_wp_index]
		if _move_toward_point(target, _step_dt):
			_wait_timer -= _step_dt
			if _wait_timer <= 0.0:
				_wp_index = (_wp_index + 1) % day_waypoints.size()
				_wait_timer = 2.2
	elif day_waypoints.size() == 1:
		_move_toward_point(day_waypoints[0], _step_dt)

func _move_toward_point(target: Vector3, delta: float) -> bool:
	var diff := target - global_position
	var flat := Vector3(diff.x, 0.0, diff.z)
	var vm := get_node_or_null("VisualMesh") as Node3D
	if flat.length() <= 0.25:
		global_position.y = target.y
		_current_speed = 0.0
		return true
	var dir := flat.normalized()
	var step := minf(walk_speed * delta, flat.length())
	global_position += dir * step
	global_position.y = lerpf(global_position.y, target.y, clampf(delta * 8.0, 0.0, 1.0))
	_current_speed = walk_speed
	if vm != null:
		vm.rotation.y = lerp_angle(vm.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))
	return false

func get_interaction_point() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 0.0)

func get_prompt(_actor: Node) -> String:
	if is_under_attack:
		return "[!] SAVE %s — Defeat the attacking monster!" % npc_name
	if is_in_distress:
		return "[E] Rescue / Carry %s!" % npc_name
	return "[E] Talk to %s (%s)" % [npc_name, npc_role]

func _on_interact(_actor: Node) -> Dictionary:
	if is_in_distress:
		return {"ok": true, "rescue_npc": npc_id, "npc_node": self, "message": ""}
	if is_under_attack:
		return {"ok": true, "message": "%s cries: 'Help! Draw that monster away from me!'" % npc_name}
	return {"ok": true, "open_dialogue": npc_id, "npc_node": self, "message": ""}
