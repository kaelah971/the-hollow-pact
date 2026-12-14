class_name RCGame
extends Node3D
## Root Orchestrator for Revived City Action-RPG Phase 1 Greybox Prototype (GDD v2.0).
## Wires:
## - Step-0 performance_profile.json limits (LOW tier: 500x500m, <=12 simultaneous enemies, chunk streaming)
## - Revived City Hub + Level 1 Forest & Shallow River Arena
## - Player-Selectable Day vs. Night Mode (Gate Shrine [E] or [T])
## - Responsive Sword Combat, Ground Telegraphs, Perfect Dodge Slow-Mo, Loot Beams
## - Level 1 Quest Loop (Captain -> 12 Kills -> Wagon Ambush Rescue -> Alpha Pack Beast -> City Gate Guards!)

var world: RCWorld
var player: RCPlayer
var hud: RCHUD
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var enemies_root: Node3D
var alpha_boss: RCEnemy = null

var _respawn_timer: float = 0.0
var _spawn_points: Array[Dictionary] = [
	{"pos": Vector3(-8.0, 0.1, -12.0),  "kind": "wild_beast"},
	{"pos": Vector3(10.0, 0.1, -16.0),  "kind": "wild_beast"},
	{"pos": Vector3(14.0, 0.1, -28.0),  "kind": "zombie"},
	{"pos": Vector3(-6.0, -0.35, -44.0),"kind": "zombie"},      # Shallow River Combat!
	{"pos": Vector3(8.0, -0.35, -47.0), "kind": "wild_beast"},  # Shallow River Combat!
	{"pos": Vector3(-16.0, -0.35, -46.0),"kind": "zombie"},     # Shallow River Combat!
	{"pos": Vector3(18.0, 0.1, -64.0),  "kind": "wild_beast"},
	{"pos": Vector3(-12.0, 0.1, -68.0), "kind": "zombie"},
	{"pos": Vector3(6.0, 0.1, -74.0),   "kind": "wild_beast"},
]
var _spawn_cursor: int = 0

func _ready() -> void:
	RCState.reset()
	_setup_lighting()
	_build_world()
	_spawn_player()
	_setup_enemies()
	_setup_hud()
	apply_day_night_mode(false)
	hud.show_toast("Welcome to the Revived City! Talk to the CITY CAPTAIN [E] or test Day/Night at the Gate Shrine [T].", 6.0)

func _setup_lighting() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	add_child(sun)

func _build_world() -> void:
	world = RCWorld.new()
	world.name = "RCWorld"
	add_child(world)
	world.build_all()

func _spawn_player() -> void:
	player = RCPlayer.new()
	player.world_ref = world
	player.position = Vector3(0.0, 0.25, 22.0)
	player.yaw = 0.0 # Facing North toward City Captain & North City Gate!
	add_child(player)
	player.day_night_toggle_requested.connect(toggle_day_night)
	player.interacted_with.connect(_on_player_interacted)
	player.perfect_dodge_triggered.connect(func(): if hud: hud.trigger_perfect_dodge_fx())
	player.hud_toast.connect(func(m): if hud: hud.show_toast(m, 3.8))

func _setup_enemies() -> void:
	enemies_root = Node3D.new()
	enemies_root.name = "ActiveEnemies"
	add_child(enemies_root)

	# 1. Spawn the 2 dedicated Supply Wagon Ambush Wild Beasts (Objective 2!)
	_spawn_enemy("wild_beast", RCWorld.WAGON_START_POS + Vector3(3.4, 0.1, 1.5), true)
	_spawn_enemy("wild_beast", RCWorld.WAGON_START_POS + Vector3(-3.2, 0.1, -1.8), true)

	# 2. Spawn the Alpha Pack Beast Boss in the North Clearing (Objective 3!)
	alpha_boss = _spawn_enemy("alpha_boss", RCWorld.BOSS_ARENA_POS, false)

	# 3. Fill roaming Level 1 Forest & Shallow River pack cleanly up to performance_profile limit!
	var cap := RCState.get_max_simultaneous_enemies()
	for sp in _spawn_points:
		if _get_alive_enemy_count() >= cap:
			break
		_spawn_enemy(String(sp["kind"]), sp["pos"], false)

func _spawn_enemy(kind: String, pos: Vector3, is_ambusher: bool) -> RCEnemy:
	var e := RCEnemy.new()
	e.name = "%s_%d" % [kind, randi() % 99999]
	e.kind = kind
	e.is_wagon_ambusher = is_ambusher
	e.position = pos
	e.home_pos = pos
	e.world_ref = world
	e.player_ref = player
	e.defeated.connect(_on_enemy_defeated)
	enemies_root.add_child(e)
	return e

func _get_alive_enemy_count() -> int:
	var c := 0
	for n in enemies_root.get_children():
		if n is RCEnemy and not (n as RCEnemy).is_dead:
			c += 1
	return c

func _setup_hud() -> void:
	hud = RCHUD.new()
	hud.name = "RCHUD"
	add_child(hud)

func toggle_day_night() -> void:
	apply_day_night_mode(not RCState.is_night)
	if hud != null:
		if RCState.is_night:
			hud.show_toast("NIGHT MODE ACTIVATED — Glowing eyes, faster ambushes, and 2x LOOT DROPS!", 4.2)
		else:
			hud.show_toast("DAY MODE ACTIVATED — Bright sunlit valley, standard monster aggression.", 3.8)

func apply_day_night_mode(night: bool) -> void:
	RCState.is_night = night
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if night:
		sun.light_color = Color(0.55, 0.72, 1.0)
		sun.light_energy = 0.42
		sun.rotation_degrees = Vector3(-36.0, 145.0, 0.0)
		sky_mat.sky_top_color = Color(0.03, 0.06, 0.14)
		sky_mat.sky_horizon_color = Color(0.10, 0.16, 0.28)
		sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.08)
		sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.20)
		env.ambient_light_color = Color(0.28, 0.38, 0.58)
		env.ambient_light_energy = 0.55
		env.fog_light_color = Color(0.08, 0.12, 0.22)
		env.fog_density = 0.0045
	else:
		sun.light_color = Color(1.0, 0.94, 0.80)
		sun.light_energy = 1.25
		sun.rotation_degrees = Vector3(-44.0, 32.0, 0.0)
		sky_mat.sky_top_color = Color(0.16, 0.48, 0.86)
		sky_mat.sky_horizon_color = Color(0.62, 0.84, 0.96)
		sky_mat.ground_bottom_color = Color(0.22, 0.36, 0.20)
		sky_mat.ground_horizon_color = Color(0.52, 0.72, 0.60)
		env.ambient_light_color = Color(0.45, 0.62, 0.78)
		env.ambient_light_energy = 0.62
		env.fog_light_color = Color(0.58, 0.78, 0.90)
		env.fog_density = 0.0018

	if world != null:
		world.set_day_night_visuals(night)
	if enemies_root != null:
		for n in enemies_root.get_children():
			if n is RCEnemy:
				(n as RCEnemy).sync_night_visuals(night)

func _on_player_interacted(inter: RCInteractable) -> void:
	if inter == null:
		return
	var id := inter.interact_id
	if id == "city_captain":
		if not RCState.quest_started:
			RCState.quest_started = true
			hud.show_toast("LEVEL 1 STARTED! Slay 12 monsters, rescue the Supply Wagon, and defeat the Alpha Pack Beast!", 5.5)
		elif RCState.level_complete:
			hud.show_toast("CITY CAPTAIN: Outstanding work, Protector! Our new City Guards now hold the North Gate!", 5.0)
		else:
			hud.show_toast("CITY CAPTAIN: %d/12 Slain | Wagon: %s | Alpha Boss: %s" % [
				RCState.kills,
				"Saved" if RCState.wagon_rescued else "Stranded",
				"Defeated" if RCState.boss_defeated else "Alive"
			], 4.5)
	elif id == "blacksmith":
		if RCState.sword_tier < 3 and RCState.coins >= 60:
			RCState.coins -= 60
			RCState.sword_tier += 1
			hud.show_toast("BLACKSMITH: Forged %s! Sword damage upgraded!" % RCState.get_sword_tier_name(), 4.5)
		elif RCState.coins >= 20:
			RCState.coins -= 20
			RCState.potions += 1
			hud.show_toast("BLACKSMITH: Purchased +1 Heal Potion (Total: x%d)." % RCState.potions, 3.5)
		else:
			hud.show_toast("BLACKSMITH: Need 60G for Sword Upgrade or 20G for Heal Potion (You have %dG)." % RCState.coins, 4.0)
	elif id == "day_night_shrine":
		toggle_day_night()
	elif id == "supply_wagon":
		if RCState.wagon_rescued:
			return
		if RCState.wagon_ambush_slain < RCState.wagon_ambush_total:
			hud.show_toast("Clear the remaining %d Ambush Beasts attacking the wagon first!" % (RCState.wagon_ambush_total - RCState.wagon_ambush_slain), 3.5)
		else:
			world.wagon_escorting = true
			player.riding_wagon = true
			hud.show_toast("Escorting the Supply Wagon back to the Revived City Gate!", 4.0)
	elif id == "city_guard":
		hud.show_toast("CITY GUARD: The North Gate stands strong thanks to you, Protector!", 3.5)
	elif id.begins_with("loot_"):
		var kind := String(inter.get_meta("loot_kind", "coins"))
		var amt := int(inter.get_meta("loot_amount", 10))
		if kind == "potion":
			RCState.potions += amt
			RCVFX.spawn_damage_number(self, player.global_position, amt, false, "+%d POTION" % amt, Color(0.30, 1.0, 0.55))
		else:
			RCState.coins += amt
			RCVFX.spawn_damage_number(self, player.global_position, amt, false, "+%d GOLD" % amt, Color(1.0, 0.88, 0.25))
		inter.enabled = false
		inter.queue_free()

func _on_enemy_defeated(enemy: RCEnemy) -> void:
	if enemy.kind == "alpha_boss":
		RCState.boss_defeated = true
		if enemy == alpha_boss:
			alpha_boss = null
		hud.show_toast("ALPHA PACK BEAST DEFEATED! Massive loot dropped!", 5.0)
	else:
		RCState.kills += 1
		if enemy.is_wagon_ambusher:
			RCState.wagon_ambush_slain = mini(RCState.wagon_ambush_total, RCState.wagon_ambush_slain + 1)
			if RCState.wagon_ambush_slain >= RCState.wagon_ambush_total and world.supply_wagon != null:
				world.supply_wagon.prompt_text = "[E] RIDE / ESCORT Supply Wagon to City Gate"
				if world.supply_wagon.label_3d != null:
					world.supply_wagon.label_3d.text = "[E] RIDE / ESCORT WAGON"
				hud.show_toast("Wagon ambush cleared! Press [E] at the Supply Wagon to escort it home!", 4.5)
	_check_victory()

func _check_victory() -> void:
	if RCState.check_level1_completion():
		world.spawn_level1_city_guards()
		hud.show_toast("★ LEVEL 1 COMPLETE! 2 New CITY GUARDS unlocked at the City Gate (+100G, +250 XP)!", 6.5)

func _process(delta: float) -> void:
	if world == null or player == null or hud == null:
		return
	world.update_chunk_streaming(player.global_position)

	# Step Supply Wagon ride-escort toward City Gate
	if world.wagon_escorting:
		if world.step_wagon_escort(delta):
			player.riding_wagon = false
			player.global_position = Vector3(-1.5, 0.25, 11.5)
			RCState.wagon_rescued = true
			RCState.coins += 45 * RCState.get_loot_multiplier()
			hud.show_toast("Supply Wagon safely delivered to the City Gate! (+%dG)" % (45 * RCState.get_loot_multiplier()), 4.5)
			_check_victory()

	# Clean enemy replenishment respecting performance_profile.json max_simultaneous_enemies so 0/12 quota NEVER soft-locks!
	if RCState.kills < RCState.kill_quota:
		_respawn_timer += delta
		if _respawn_timer >= 4.5:
			_respawn_timer = 0.0
			var cap := RCState.get_max_simultaneous_enemies()
			if _get_alive_enemy_count() < mini(cap, 9):
				var sp: Dictionary = _spawn_points[_spawn_cursor % _spawn_points.size()]
				_spawn_cursor += 1
				var spos: Vector3 = sp["pos"]
				if spos.distance_to(player.global_position) > 14.0:
					_spawn_enemy(String(sp["kind"]), spos, false)

	var enemy_pts: Array = []
	for n in enemies_root.get_children():
		if n is RCEnemy and not (n as RCEnemy).is_dead:
			enemy_pts.append((n as RCEnemy).global_position)
	var live_boss: RCEnemy = alpha_boss if (alpha_boss != null and is_instance_valid(alpha_boss)) else null
	hud.update_hud(player, world, live_boss, enemy_pts)
