class_name HollowMonsterSpawner
extends Node
## Manages all zone/time-aware monster spawns & quest ambushes (GDD Sections 3, 4.4, 8 & M4).

signal vampire_ambush_cleared()
signal monster_killed(monster: HollowMonster)

var monsters: Array = []          # Array[HollowMonster]
var dragon: HollowDragon = null

var _world: HollowWorldBuilder
var _player: HollowPlayer
var _survival: HollowSurvival
var _ambush_remaining: int = 0

func spawn_all(world: HollowWorldBuilder, player: HollowPlayer, survival: HollowSurvival) -> void:
	_world = world
	_player = player
	_survival = survival
	monsters.clear()

	# 1. Zombies: 2 Day stragglers (outer woods/ruins) + 4 Night village raiders
	_add_monster("zombie", "always", Vector3(26.0, 0.2, -26.0), 8.0)
	_add_monster("zombie", "always", Vector3(-24.0, 0.2, -28.0), 8.0)
	_add_monster("zombie", "night", Vector3(-12.0, 0.2, 18.0), 7.0)
	_add_monster("zombie", "night", Vector3(12.0, 0.2, 18.0), 7.0)
	_add_monster("zombie", "night", Vector3(-14.0, 0.2, -10.0), 7.0)
	_add_monster("zombie", "night", Vector3(14.0, 0.2, -16.0), 7.0)

	# 2. Werewolves: Night stalkers in Deep Woods, Bush Tracks & Swamp Island edge
	_add_monster("werewolf", "night", Vector3(46.0, 0.2, -12.0), 10.0)
	_add_monster("werewolf", "night", Vector3(78.0, 0.2, -34.0), 11.0)
	_add_monster("werewolf", "night", Vector3(42.0, 0.2, -52.0), 10.0)
	_add_monster("werewolf", "night", Vector3(-92.0, 0.35, -43.0), 5.0)

	# 3. Vampires: Dusk/Night hunters around Swamp Banks & Swamp Island House
	_add_monster("vampire", "dusk_night", Vector3(-62.0, 0.2, 5.5), 9.0)
	_add_monster("vampire", "dusk_night", Vector3(-93.0, 0.35, -58.0), 6.0)

	# 4. Quest-triggered MQ2 Swamp Vampire Ambush squad (activated when Relic 1 is taken)
	_add_monster("vampire", "quest", Vector3(-47.0, 0.2, -18.0), 7.0, "vampire_ambush")
	_add_monster("vampire", "quest", Vector3(-46.5, 0.2, -23.0), 7.0, "vampire_ambush")

	# 5. Quest-triggered MQ3 Swamp Island Smuggler guards
	_add_monster("hostile_human", "quest", Vector3(-90.0, 0.35, -49.0), 5.0, "island_smugglers")
	_add_monster("hostile_human", "quest", Vector3(-90.0, 0.35, -55.0), 5.0, "island_smugglers")

	# 6. The Dragon patrolling The Tower & Cursed Hills skies (Day & Night)
	dragon = HollowDragon.new()
	dragon.player_ref = player
	dragon.survival_ref = survival
	world.add_child(dragon)

func _add_monster(kind: String, window: String, pos: Vector3, radius: float, tag: String = "") -> HollowMonster:
	var m := HollowMonster.new()
	m.name = "Monster_%s_%d" % [kind, monsters.size() + 1]
	m.kind = kind
	m.active_window = window
	m.patrol_radius = radius
	m.quest_tag = tag
	m.position = pos
	m.home_pos = pos
	m.player_ref = _player
	m.survival_ref = _survival
	m.defeated.connect(_on_monster_defeated)
	_world.add_child(m)
	monsters.append(m)
	return m

func spawn_vampire_ambush() -> void:
	_ambush_remaining = 0
	for m in monsters:
		var mon: HollowMonster = m
		if mon.quest_tag == "vampire_ambush":
			mon.is_dead = false
			mon.hp = mon.max_hp
			mon.force_active = true
			mon.global_position = mon.home_pos
			mon._sync_active_visibility()
			_ambush_remaining += 1

func activate_smugglers() -> void:
	for m in monsters:
		var mon: HollowMonster = m
		if mon.quest_tag == "island_smugglers" and not mon.is_dead:
			mon.force_active = true
			mon._sync_active_visibility()

func spawn_rescue_raiders(kind: String, around_pos: Vector3, count: int = 2) -> Array:
	var spawned: Array = []
	for i in count:
		var offset := Vector3(cos(float(i) * PI) * 2.8, 0.2, sin(float(i) * PI) * 2.8 + 1.8)
		var m := _add_monster(kind, "quest", around_pos + offset, 5.0, "rescue_raid")
		m.force_active = true
		m._sync_active_visibility()
		spawned.append(m)
	return spawned

func get_active_monsters_of_kind(kind: String) -> Array:
	var out: Array = []
	for m in monsters:
		var mon: HollowMonster = m
		if mon.kind == kind and mon.is_currently_active():
			out.append(mon)
	return out

func _on_monster_defeated(mon: HollowMonster) -> void:
	monster_killed.emit(mon)
	if mon.quest_tag == "vampire_ambush":
		_ambush_remaining = maxi(0, _ambush_remaining - 1)
		if _ambush_remaining <= 0 and not HollowWorldState.has_flag("vampire_ambush_survived"):
			HollowWorldState.set_flag("vampire_ambush_survived", true)
			vampire_ambush_cleared.emit()

func clear_all_for_transformation() -> void:
	for m in monsters:
		var mon: HollowMonster = m
		mon.force_active = false
		mon.is_dead = true
		mon._sync_active_visibility()
	if dragon != null:
		dragon.is_dead = true
