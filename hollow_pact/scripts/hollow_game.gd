class_name HollowGame
extends Node3D
## Root controller for The Hollow Pact Phase 1 Greybox Prototype (Milestones 1 & 2).
## Orchestrates the 6-zone world, protagonist, survival/economy engine, fishing, wild animals,
## shift jobs, shops, environment, and HUD.

var world: HollowWorldBuilder
var player: HollowPlayer
var hud: HollowHUD
var survival: HollowSurvival
var fishing: HollowFishing
var shift_jobs: HollowShiftJobs
var quest_manager: HollowQuestManager
var npc_roster: HollowNPCRoster
var day_night: HollowDayNight
var monster_spawner: HollowMonsterSpawner
var rescue_manager: HollowRescueManager
var finale_manager: HollowFinaleManager
var expedition: HollowExpedition
var audio: HollowAudio
var vfx: HollowVFX
var wild_animals: Array = []
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var moon_light: DirectionalLight3D

var _current_zone: String = ""
var _title_cam_t: float = 0.0

func _ready() -> void:
	HollowWorldState.reset()
	HollowSave.load_settings()
	_setup_environment()
	_build_world()
	_setup_audio()
	_spawn_player()
	vfx = HollowVFX.new()
	vfx.name = "HollowVFX"
	add_child(vfx)
	vfx.setup(player)
	HollowSave.apply_settings(player)
	_setup_milestone2_systems()
	_setup_milestone3_systems()
	_setup_milestone4_systems()
	_setup_milestone5_systems()
	_setup_revived_city_expedition()
	_setup_hud()
	if expedition != null and hud != null:
		hud.update_expedition_tracker(expedition.get_quest_state())
	if day_night != null:
		day_night.apply_now()
	if DisplayServer.get_name() != "headless":
		_enter_title_screen()

func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = HollowMaterials.create_stylized_cloud_sky_material()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color(0.28, 0.46, 0.66)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.14
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.66, 0.84)
	env.fog_density = 0.0020
	env.fog_sky_affect = 0.08
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.91, 0.72)
	sun.light_energy = 1.12
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 190.0
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.25
	sun.shadow_blur = 1.15
	sun.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
	add_child(sun)

	# Dedicated Silver-Blue Moonlight DirectionalLight3D with crisp night shadows!
	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.76, 0.87, 1.0)
	moon_light.light_energy = 0.0
	moon_light.shadow_enabled = false
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon_light.directional_shadow_max_distance = 175.0
	moon_light.shadow_bias = 0.025
	moon_light.shadow_normal_bias = 1.25
	moon_light.shadow_blur = 1.35
	moon_light.shadow_opacity = 0.70
	moon_light.rotation_degrees = Vector3(-34.0, 152.0, 0.0)
	moon_light.visible = false
	add_child(moon_light)

func _build_world() -> void:
	world = HollowWorldBuilder.new()
	world.name = "HollowWorld"
	add_child(world)
	world.build_all()

func _setup_audio() -> void:
	audio = HollowAudio.new()
	audio.name = "HollowAudio"
	add_child(audio)
	audio.setup_world_emitters(world)

func _spawn_player() -> void:
	player = HollowPlayer.new()
	player.world_ref = world
	# Spawn right inside the sunlit Revived City Square looking North toward Captain, Market Stalls, Bell Tower & Archway!
	player.position = Vector3(0.0, 0.25, 14.5)
	player.yaw = 0.0
	add_child(player)
	player.interaction_result.connect(_on_interaction_result)
	player.focused_changed.connect(_on_focused_changed)
	player.boat_fish_requested.connect(_on_boat_fish_requested)
	player.quick_use_requested.connect(_on_quick_use_requested)
	player.toggle_backpack_requested.connect(_on_toggle_backpack_requested)
	player.toggle_journal_requested.connect(_on_toggle_journal_requested)
	player.perfect_dodge_triggered.connect(func():
		if hud != null:
			hud.trigger_perfect_dodge_flash()
	)
	player.combat_skill_used.connect(func(_sk, msg):
		if hud != null and not msg.is_empty():
			hud.show_toast(msg, 2.6)
	)
	_grant_starter_action_rpg_kit()

func _grant_starter_action_rpg_kit() -> void:
	HollowWorldState.add_item("iron_blade", 1)
	HollowWorldState.add_item("bandage", 3)
	HollowWorldState.equip_best_weapon()
	HollowWorldState.time_of_day = 10.5
	HollowWorldState.is_night = false

func _setup_revived_city_expedition() -> void:
	expedition = HollowExpedition.new()
	expedition.name = "HollowExpedition"
	world.add_child(expedition)
	expedition.setup(world, player, survival)
	expedition.quest_updated.connect(func(st):
		if hud != null:
			hud.update_expedition_tracker(st)
		_refresh_quests()
	)
	expedition.boss_bar_updated.connect(func(vis, bname, bhp, bmhp):
		if hud != null:
			hud.update_boss_bar(vis, bname, bhp, bmhp)
	)
	expedition.loot_collected.connect(func(_k, _a, msg):
		if hud != null and not msg.is_empty():
			hud.show_toast(msg, 3.2)
	)
	expedition.level_1_completed.connect(func():
		if hud != null:
			hud.show_toast("LEVEL 1 COMPLETE! 2 City Gate Guards have arrived at the North Entrance Archway!", 6.0)
	)
	expedition.biome_boss_spawned.connect(func(blvl, boss_name):
		if hud != null:
			var hint := " Hold SPACE in the air to Sky-Suspend and strike it aloft!" if blvl == 5 else ""
			hud.show_toast("⚔ BOSS: %s has entered the arena!%s" % [boss_name.to_upper(), hint], 5.5)
	)
	expedition.level_completed.connect(func(clvl):
		if hud != null:
			hud.show_toast("✓ LEVEL %d CLEARED! The land breathes again — for now." % clvl, 5.5)
	)
	expedition.level_unlocked.connect(func(ulvl):
		if hud != null:
			hud.show_toast("🔓 LEVEL %d UNLOCKED! Its gate now stands open in the select screen [Esc]." % ulvl, 6.0)
	)
	expedition.citizen_rescue_alert.connect(func(_c, msg):
		if hud != null:
			hud.show_toast(msg, 5.0)
	)
	expedition.citizen_rescue_completed.connect(func(_c, msg):
		if hud != null:
			hud.show_toast(msg, 5.5)
	)
	if npc_roster != null:
		for n in npc_roster.npcs.values():
			if n is HollowNPC:
				(n as HollowNPC).citizen_attacked.connect(func(c, atk):
					if expedition != null:
						expedition.on_citizen_attacked(c, atk)
				)

func _setup_milestone2_systems() -> void:
	# Survival & Economy Engine
	survival = HollowSurvival.new()
	survival.name = "HollowSurvival"
	survival.player = player
	add_child(survival)
	player.survival = survival
	survival.stat_warning.connect(func(msg): if hud: hud.show_toast(msg, 4.5))
	survival.player_damaged.connect(func(_amt, _src):
		HollowAudio.play("player_hurt", -3.0)
		HollowVFX.add_camera_trauma(0.55)
		if hud: hud.trigger_damage_flash()
	)
	survival.player_downed.connect(func(msg):
		HollowAudio.play("player_hurt", -1.0, 0.78)
		if hud:
			hud.trigger_damage_flash()
			hud.show_toast(msg, 5.5)
		_update_environment_for_time()
	)

	# Swamp Fishing system
	fishing = HollowFishing.new()
	fishing.name = "HollowFishing"
	add_child(fishing)
	fishing.fishing_started.connect(func():
		HollowAudio.play("water_splash", -5.0, 1.15)
		player.controls_enabled = false
		if hud: hud.show_fishing_bar(true, fishing.cursor, HollowFishing.BAND_LO, HollowFishing.BAND_HI)
	)
	fishing.fishing_updated.connect(func(c, lo, hi):
		if hud: hud.show_fishing_bar(true, c, lo, hi)
	)
	fishing.fishing_ended.connect(func(ok, _id, msg):
		if ok:
			HollowAudio.play("fish_catch", -2.5)
		else:
			HollowAudio.play("water_splash", -6.0, 0.90)
		player.controls_enabled = true
		if hud:
			hud.show_fishing_bar(false)
			hud.show_toast(msg, 4.0)
			_on_focused_changed(player.focused_interactable)
		_refresh_quests()
	)

	# Village Delivery & Tavern Bar Shift Jobs
	shift_jobs = HollowShiftJobs.new()
	shift_jobs.name = "HollowShiftJobs"
	add_child(shift_jobs)
	shift_jobs.setup_in_world(world)
	shift_jobs.shift_completed.connect(func(_k, _r, _m):
		HollowAudio.play("coin_trade", -2.5)
		_refresh_quests()
	)

	# Deep Woods & Swamp Bank Wild Animals
	for i in world.wild_animal_spawns.size():
		var pos: Vector3 = world.wild_animal_spawns[i]
		var beast := WildAnimal.new()
		beast.name = "WildBeast_%d" % (i + 1)
		beast.beast_id = "beast_%d" % (i + 1)
		beast.position = pos
		beast.home_pos = pos
		beast.player_ref = player
		beast.survival_ref = survival
		beast.world_ref = world
		beast.defeated.connect(func(a):
			if expedition != null and is_instance_valid(a):
				expedition.register_external_kill(a.global_position)
			if hud:
				hud.show_toast("Wild Beast defeated! Glowing Loot Beam dropped (+1 Expedition Kill)!", 4.0)
			_refresh_quests()
		)
		world.add_child(beast)
		wild_animals.append(beast)

func _setup_milestone3_systems() -> void:
	quest_manager = HollowQuestManager.new()
	quest_manager.name = "HollowQuestManager"
	add_child(quest_manager)
	quest_manager.quest_unlocked.connect(func(qid, title):
		HollowAudio.play("quest_complete", -5.0, 1.08)
		if hud: hud.show_toast("Quest Unlocked: %s" % title, 4.5)
		if qid == "MQ3_TRAITORS_FEAST" and monster_spawner != null:
			monster_spawner.activate_smugglers()
	)
	quest_manager.quest_completed.connect(func(_qid, title):
		HollowAudio.play("quest_complete", -2.5, 1.0)
		if hud: hud.show_toast("Quest Completed: %s!" % title, 5.0)
		if npc_roster != null:
			npc_roster.sync_story_states()
	)

	npc_roster = HollowNPCRoster.new()
	npc_roster.name = "HollowNPCRoster"
	add_child(npc_roster)
	npc_roster.spawn_all(world)

func _setup_milestone4_systems() -> void:
	day_night = HollowDayNight.new()
	day_night.name = "HollowDayNight"
	add_child(day_night)
	day_night.setup(world_env, sun, moon_light, world)
	day_night.night_started.connect(func(day_num):
		if hud:
			hud.show_toast("Night %d has fallen! Zombies, Werewolves & Vampires are hunting." % day_num, 5.0)
		if rescue_manager != null:
			rescue_manager.trigger_next_rescue()
	)
	day_night.day_started.connect(func(day_num):
		if hud:
			hud.show_toast("Dawn breaks on Day %d." % day_num, 3.5)
	)

	monster_spawner = HollowMonsterSpawner.new()
	monster_spawner.name = "HollowMonsterSpawner"
	add_child(monster_spawner)
	monster_spawner.spawn_all(world, player, survival)
	for m in monster_spawner.monsters:
		if m is HollowMonster:
			(m as HollowMonster).defeated.connect(func(mm):
				if expedition != null and is_instance_valid(mm):
					expedition.register_external_kill(mm.global_position)
			)
	monster_spawner.vampire_ambush_cleared.connect(func():
		if hud:
			hud.show_toast("Swamp Vampire Ambush cleared! Carry Relic 1 to The Tower!", 5.0)
		_refresh_quests()
	)
	if monster_spawner.dragon != null:
		monster_spawner.dragon.breath_hazard_triggered.connect(func(_pos):
			if hud:
				hud.show_toast("WARNING: The Dragon breathes fire from above — move out of the red zone!", 3.5)
		)

	rescue_manager = HollowRescueManager.new()
	rescue_manager.name = "HollowRescueManager"
	add_child(rescue_manager)
	rescue_manager.setup(world, player, npc_roster, monster_spawner)
	rescue_manager.rescue_started.connect(func(_nid, alert):
		HollowAudio.play("rescue_alert", -2.0)
		if hud: hud.show_toast(alert, 5.5)
	)
	rescue_manager.rescue_picked_up.connect(func(_nid, guide):
		HollowAudio.play("pickup_item", -4.0)
		if hud: hud.show_toast(guide, 5.0)
	)
	rescue_manager.rescue_completed.connect(func(_nid, msg):
		HollowAudio.play("quest_complete", -2.5)
		HollowAudio.play("coin_trade", -3.0)
		if hud: hud.show_toast(msg, 5.5)
		_refresh_quests()
	)

func _setup_milestone5_systems() -> void:
	finale_manager = HollowFinaleManager.new()
	finale_manager.name = "HollowFinaleManager"
	add_child(finale_manager)
	finale_manager.setup(world, player, day_night, monster_spawner, npc_roster)
	finale_manager.partial_relief_applied.connect(func(_n, msg):
		HollowAudio.play("relic_place", -1.5)
		if hud: hud.show_toast(msg, 5.5)
		_refresh_quests()
	)
	finale_manager.siege_started.connect(func(_allies, msg):
		HollowAudio.play("dragon_roar", -1.0)
		HollowAudio.play("rescue_alert", -3.5)
		if hud: hud.show_toast(msg, 6.0)
	)
	finale_manager.siege_cleared.connect(func(msg):
		HollowAudio.play("quest_complete", -2.0)
		if hud: hud.show_toast(msg, 6.0)
		_refresh_quests()
	)
	finale_manager.world_transformed_completed.connect(func(summary):
		HollowAudio.play("world_transform", -1.0)
		_refresh_quests()
		if hud:
			hud.show_finale_epilogue(summary)
			_enter_modal_state()
	)

	# Wire all 3 interactive Tower Pedestals to Finale Manager
	for p in world.pedestals:
		if p is InteractablePedestal:
			var ped := p as InteractablePedestal
			ped.relic_placed.connect(func(idx): finale_manager.on_relic_placed(idx))
			ped.siege_requested.connect(func(): finale_manager.start_tower_siege())

func _refresh_quests() -> void:
	if quest_manager != null:
		quest_manager.evaluate(true)
	if npc_roster != null:
		npc_roster.sync_story_states()

func _setup_hud() -> void:
	hud = HollowHUD.new()
	hud.name = "HollowHUD"
	add_child(hud)
	hud.shop_buy_clicked.connect(_on_shop_buy_clicked)
	hud.shop_sell_clicked.connect(_on_shop_sell_clicked)
	hud.backpack_use_clicked.connect(_on_backpack_use_clicked)
	hud.dialogue_choice_clicked.connect(_on_dialogue_choice_clicked)
	hud.hotbar_action_clicked.connect(_on_hotbar_action_clicked)
	hud.modal_closed.connect(_on_modal_closed)
	hud.level_selected.connect(_on_level_selected)
	hud.new_game_requested.connect(_on_new_game_requested)
	hud.continue_game_requested.connect(_on_continue_game_requested)
	hud.save_game_requested.connect(_on_save_game_requested)
	hud.load_game_requested.connect(_on_load_game_requested)
	hud.return_to_title_requested.connect(_enter_title_screen)
	hud.settings_changed.connect(func(): HollowSave.apply_settings(player))

	_current_zone = world.get_zone_at(player.global_position)
	hud.update_status(_current_zone, false, quest_manager.get_hud_objective_summary() if quest_manager else "")
	hud.show_toast("Welcome to the Revived City Hub! Speak with the City Captain or head North through the Wooden Archway.", 5.5)

func _set_world_labels_visible(vis: bool) -> void:
	if world == null:
		return
	for n in world.find_children("*", "Label3D", true, false):
		(n as Label3D).visible = vis

func _enter_title_screen() -> void:
	if hud == null or player == null:
		return
	_title_cam_t = 0.0
	# Asymmetric Kena-style cinematic composition: frames village cottages, hanging lanterns,
	# arched bridge, river, waterfall & Mt. Hollowcrest across the unobstructed right 2/3!
	player.global_position = Vector3(-4.5, 0.25, 18.0)
	player.yaw = -0.14
	player.pitch = -0.02
	player.velocity = Vector3.ZERO
	_set_world_labels_visible(false)
	hud.open_title_screen()
	_enter_modal_state()

func skip_title_screen() -> void:
	if hud != null and hud.title_open:
		_set_world_labels_visible(true)
		hud.close_title_screen()
		_on_modal_closed()

func _on_new_game_requested() -> void:
	if hud == null or player == null or world == null:
		return
	HollowWorldState.reset()
	_grant_starter_action_rpg_kit()
	_set_world_labels_visible(true)
	player.global_position = Vector3(0.0, 0.25, 14.5)
	player.yaw = 0.0
	player.pitch = -0.18
	player.velocity = Vector3.ZERO
	hud.close_title_screen()
	if day_night != null:
		day_night.apply_now()
	if expedition != null:
		hud.update_expedition_tracker(expedition.get_quest_state())
	_refresh_quests()
	# After the startup screen: the expedition picker (L1 open, L2–L5 locked).
	hud.open_level_select(expedition.get_quest_state() if expedition != null else {})
	_enter_modal_state()
	hud.show_toast("Choose an expedition — Level 1 is open; Levels 2–5 unlock behind their bosses.", 5.5)

func _on_continue_game_requested() -> void:
	if HollowSave.load_game(self):
		_set_world_labels_visible(true)
		hud.close_title_screen()
		hud.open_level_select(expedition.get_quest_state() if expedition != null else {})
		_enter_modal_state()
		hud.show_toast("Loaded saved journey (Day %d, $%d) — pick an expedition." % [HollowWorldState.day_number, HollowWorldState.money], 4.0)
	else:
		_on_new_game_requested()

## Level-select choice: 0 = hub stroll, 1..5 = deploy (locked levels bounce back).
func _on_level_selected(lvl: int) -> void:
	if hud == null:
		return
	hud.close_all_modals(false)
	if lvl <= 0:
		_on_modal_closed()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud.show_toast("Revived City Hub: Speak with the City Captain [E] or open Expedition Levels from the pause menu [Esc].", 5.0)
		return
	var res := deploy_to_biome_level(lvl)
	if bool(res.get("ok", false)):
		_on_modal_closed()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		hud.open_level_select(expedition.get_quest_state() if expedition != null else {})
		_enter_modal_state()
		hud.show_toast(String(res.get("message", "That gate is locked.")), 4.5)

## The overworld dragon is NOT a Level 1–5 expedition presence: the dragon boss
## belongs to Level 5's basin (apex_behemoth). Hide/disable it in every biome.
func _update_overworld_dragon_gate() -> void:
	if monster_spawner == null or monster_spawner.dragon == null:
		return
	var in_biome := expedition != null and expedition.active_biome_level >= 1
	var active := not in_biome
	monster_spawner.dragon.visible = active
	monster_spawner.dragon.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

func is_overworld_dragon_active() -> bool:
	return monster_spawner != null and monster_spawner.dragon != null and monster_spawner.dragon.visible

func _on_save_game_requested() -> void:
	if HollowSave.save_game(player):
		hud.close_all_modals()
		hud.show_toast("Game Saved (Day %d, $%d, Relics %d/3)." % [HollowWorldState.day_number, HollowWorldState.money, HollowWorldState.relics_placed], 3.5)
	else:
		hud.show_toast("Failed to save game.", 3.5)

func _on_load_game_requested() -> void:
	if HollowSave.load_game(self):
		hud.close_all_modals()
		hud.show_toast("Loaded last save (Day %d, $%d)." % [HollowWorldState.day_number, HollowWorldState.money], 3.5)
	else:
		hud.show_toast("No saved game found.", 3.0)

func _auto_save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if player != null and (hud == null or not hud.title_open):
		HollowSave.save_game(player)

func _input(event: InputEvent) -> void:
	if fishing != null and fishing.active:
		if event is InputEventKey and event.pressed and not event.echo:
			var ke := event as InputEventKey
			if ke.keycode == KEY_SPACE or ke.keycode == KEY_E:
				fishing.attempt_catch()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ESCAPE:
				fishing.cancel_fishing()
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			fishing.attempt_catch()
			get_viewport().set_input_as_handled()
		return

	if hud != null and hud.is_modal_open() and event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			if hud.title_open:
				return
			elif hud.settings_open:
				hud.close_settings()
			else:
				hud.close_all_modals()
			get_viewport().set_input_as_handled()
		elif hud.inspect_open and (ke.keycode == KEY_E or ke.keycode == KEY_SPACE):
			hud.close_all_modals()
			get_viewport().set_input_as_handled()
		elif hud.backpack_open and (ke.keycode == KEY_TAB or ke.keycode == KEY_I):
			hud.close_all_modals()
			get_viewport().set_input_as_handled()
		elif hud.journal_open and ke.keycode == KEY_J:
			hud.close_all_modals()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			if hud != null and not hud.is_modal_open():
				HollowAudio.play("ui_click", -5.0)
				hud.open_pause_menu()
				_enter_modal_state()
				get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_H:
			if hud != null:
				HollowAudio.play("ui_click", -6.5)
				hud.toggle_controls_card()
				get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_T:
			toggle_day_night_mode()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F1:
			deploy_to_biome_level(1)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F2:
			deploy_to_biome_level(2)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F3:
			deploy_to_biome_level(3)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F4:
			deploy_to_biome_level(4)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F5:
			deploy_to_biome_level(5)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F6:
			return_to_city_hub()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_F8:
			if not HollowSave.judge_preview_mode:
				if hud != null:
					hud.show_toast("Enable 'Judge / Sandbox Shortcuts' in Settings [Esc] to preview World Transformation.", 3.5)
			elif finale_manager != null and not HollowWorldState.world_transformed:
				finale_manager.trigger_world_transformation(true)
				if hud != null:
					hud.close_all_modals()
					hud.show_toast("Preview: Curse Lifted! The valley blooms into its Restored state.", 5.0)
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_M:
			if audio != null:
				var muted := audio.toggle_mute()
				if hud != null:
					hud.show_toast("Audio Muted" if muted else "Audio Enabled", 2.5)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if player == null or world == null or hud == null:
		return
	if hud.title_open:
		_title_cam_t += delta
		player.yaw = -0.14 + sin(_title_cam_t * 0.12) * 0.22
		player.pitch = -0.02 + cos(_title_cam_t * 0.09) * 0.025
		return
	var z := world.get_zone_at(player.global_position)
	if z != _current_zone:
		_current_zone = z
		hud.show_toast("Entered: %s" % z, 3.0)
	var banner_txt := ""
	if expedition != null and expedition.active_attacked_citizen != null and is_instance_valid(expedition.active_attacked_citizen) and expedition.active_attacked_citizen.is_under_attack:
		var ac := expedition.active_attacked_citizen
		banner_txt = "[!] SAVE CITIZEN: %s (%d%% HP) — Strike the attacking monster to pull aggro!" % [ac.npc_name.to_upper(), int(round(ac.hp))]
	elif finale_manager != null and finale_manager.siege_active:
		banner_txt = finale_manager.get_siege_banner_text()
	elif rescue_manager != null:
		banner_txt = rescue_manager.get_alert_banner_text()
	hud.set_alert_banner(banner_txt)
	hud.set_sword_active(player._sword_drawn)
	var uw_amt := 1.0 if player.camera_underwater_depth > 0.04 else (0.18 if player.is_swimming else 0.0)
	hud.set_underwater(uw_amt)
	hud.update_status(_current_zone, player.current_boat != null, quest_manager.get_hud_objective_summary() if quest_manager else "")
	hud.update_combat_skills(player.get_combat_hud_state())
	_update_compass_markers()

func deploy_to_biome_level(lvl: int) -> Dictionary:
	if expedition == null:
		return {"ok": false}
	var res := expedition.travel_to_level(lvl)
	if bool(res.get("ok", false)):
		_update_overworld_dragon_gate()
		if day_night != null:
			day_night.active_biome_override = res.get("biome", {})
			day_night.apply_now()
		HollowAudio.play("quest_complete", -4.5, 1.05)
		if hud != null:
			hud.show_toast("Deployed to %s! Clear every monster, then face its boss. [F6] returns to the City Hub." % String(res.get("name", "")), 4.5)
			hud.update_expedition_tracker(expedition.get_quest_state())
		_refresh_quests()
	elif hud != null:
		hud.show_toast(String(res.get("message", "That gate is locked.")), 4.5)
	return res

func return_to_city_hub() -> Dictionary:
	if expedition == null:
		return {"ok": false}
	var res := expedition.return_to_city_hub()
	_update_overworld_dragon_gate()
	if day_night != null:
		day_night.active_biome_override = {}
		day_night.apply_now()
	HollowAudio.play("ui_tab", -4.0, 1.1)
	if hud != null:
		hud.show_toast("Returned to the Expanded Revived City Hub!", 3.5)
		hud.update_expedition_tracker(expedition.get_quest_state())
	return res

func toggle_day_night_mode() -> bool:
	var now_night := false
	if day_night != null:
		now_night = day_night.toggle_day_night()
	HollowAudio.play("ui_tab", -4.0, 0.85 if now_night else 1.15)
	if expedition != null and hud != null:
		hud.update_expedition_tracker(expedition.get_quest_state())
	if hud != null:
		if now_night:
			hud.show_toast("NIGHT MODE ACTIVATED! Monsters are fiercer with glowing eyes — 2x Gold & XP!", 4.5)
		else:
			hud.show_toast("DAY MODE ACTIVATED! Sunlit Revived City & standard expedition pace.", 3.5)
	return now_night

func _update_compass_markers() -> void:
	if hud == null or player == null or world == null:
		return
	var markers: Array = [
		{"label": "VILLAGE", "pos": Vector3(0.0, 0.0, 8.0),    "color": Color(0.84, 0.86, 0.88), "kind": "landmark"},
		{"label": "TRADER",  "pos": Vector3(-40.0, 0.0, 25.0), "color": Color(0.92, 0.82, 0.56), "kind": "landmark"},
		{"label": "SWAMP",   "pos": Vector3(-52.0, 0.0, -34.0),"color": Color(0.56, 0.82, 0.78), "kind": "landmark"},
		{"label": "WOODS",   "pos": Vector3(56.0, 0.0, 0.0),   "color": Color(0.60, 0.86, 0.56), "kind": "landmark"},
		{"label": "TOWER",   "pos": Vector3(0.0, 7.5, -116.0), "color": Color(0.86, 0.78, 0.96), "kind": "landmark"},
	]
	var primary_txt := ""
	var primary_col := Color(0.98, 0.88, 0.44)

	# 1. Urgent Citizen Under Attack OR Night Rescue Beacon takes priority!
	if expedition != null and expedition.active_attacked_citizen != null and is_instance_valid(expedition.active_attacked_citizen) and expedition.active_attacked_citizen.is_under_attack:
		var cpos := expedition.active_attacked_citizen.global_position
		var clbl := "SAVE CITIZEN: " + expedition.active_attacked_citizen.npc_name.to_upper()
		markers.append({"label": clbl, "pos": cpos, "color": Color(1.0, 0.24, 0.20), "kind": "rescue"})
		var d_m := int(round(Vector2(cpos.x - player.global_position.x, cpos.z - player.global_position.z).length()))
		primary_txt = "[!] %s — %dm" % [clbl, d_m]
		primary_col = Color(1.0, 0.38, 0.30)
	elif rescue_manager != null and rescue_manager.active_npc != null and is_instance_valid(rescue_manager.active_npc):
		var r_pos: Vector3
		var r_lbl: String
		if rescue_manager.carrying_npc != null:
			r_pos = Vector3(0.0, 0.05, 8.0)
			var best_d := INF
			for sz in HollowRescueManager.SAFE_ZONES:
				var sp: Vector3 = sz["pos"]
				var dd := sp.distance_to(player.global_position)
				if dd < best_d:
					best_d = dd
					r_pos = sp
			r_lbl = "SAFE SHELTER"
		else:
			r_pos = rescue_manager.active_npc.global_position
			r_lbl = "RESCUE: " + rescue_manager.active_npc.npc_name.to_upper()
		markers.append({"label": r_lbl, "pos": r_pos, "color": Color(1.0, 0.30, 0.24), "kind": "rescue"})
		var d_m := int(round(Vector2(r_pos.x - player.global_position.x, r_pos.z - player.global_position.z).length()))
		primary_txt = "! %s — %dm" % [r_lbl, d_m]
		primary_col = Color(1.0, 0.52, 0.38)

	# 2. Active Major/Side Quest Target Diamond
	var qt := _resolve_active_quest_target()
	if not qt.is_empty():
		var q_pos: Vector3 = qt["pos"]
		var q_lbl := String(qt["label"])
		markers.append({"label": q_lbl, "pos": q_pos, "color": Color(0.98, 0.84, 0.26), "kind": "quest"})
		if primary_txt.is_empty():
			var d_m := int(round(Vector2(q_pos.x - player.global_position.x, q_pos.z - player.global_position.z).length()))
			primary_txt = "◆ %s — %dm" % [q_lbl, d_m]

	hud.update_compass(player.global_position, player.yaw, markers, primary_txt, primary_col)
	var enemy_pts: Array = []
	if monster_spawner != null:
		for m in monster_spawner.monsters:
			if is_instance_valid(m) and m.visible and not m.is_dead:
				enemy_pts.append(m.global_position)
	if expedition != null:
		for e in expedition.expedition_enemies:
			if is_instance_valid(e) and not e.is_dead:
				enemy_pts.append(e.global_position)
		for bm in expedition.biome_monsters:
			if is_instance_valid(bm) and not bm.is_dead:
				enemy_pts.append(bm.global_position)
		for cr in expedition.city_raiders:
			if is_instance_valid(cr) and not cr.is_dead:
				enemy_pts.append(cr.global_position)
	hud.update_radar_enemies(enemy_pts)

func _resolve_active_quest_target() -> Dictionary:
	if expedition != null:
		if expedition.active_biome_level >= 1:
			if expedition.active_biome_level == 1 and not expedition.wagon_saved and expedition.biome_wagon != null and is_instance_valid(expedition.biome_wagon):
				return {"label": "Supply Wagon Ambush", "pos": expedition.biome_wagon.global_position}
			if expedition.biome_boss != null and is_instance_valid(expedition.biome_boss) and not expedition.biome_boss.is_dead:
				return {"label": String(HollowBiomes.BIOME_DEFS[expedition.active_biome_level]["boss_name"]), "pos": expedition.biome_boss.global_position}
			return {"label": "Return Waystone", "pos": Vector3(HollowBiomes.BIOME_DEFS[expedition.active_biome_level]["spawn"]) + Vector3(-5.2, 0.0, 2.2)}
		if not expedition.level_1_done:
			return {"label": "Gate Plaza (Levels 1-5)", "pos": Vector3(0.0, 0.0, -14.2)}
	return {}

func _on_focused_changed(inter: Interactable) -> void:
	if hud == null:
		return
	if inter == null or not is_instance_valid(inter):
		hud.set_prompt("")
	else:
		var p := inter.get_prompt(player)
		if player.current_boat != null and inter == player.current_boat:
			p += "  |  [LMB / F] Fish from Boat"
		hud.set_prompt(p)

func _on_boat_fish_requested(_boat: SwampBoat) -> void:
	if hud != null and hud.is_modal_open():
		return
	if fishing != null and not fishing.active:
		fishing.start_fishing()

func _on_quick_use_requested(category: String) -> void:
	if survival == null or hud == null or hud.is_modal_open():
		return
	var res := survival.quick_use_category(category)
	if bool(res.get("ok", false)):
		_play_consumable_sfx(category)
	hud.show_toast(String(res.get("message", "")), 3.0)
	_refresh_quests()

func _play_consumable_sfx(category: String) -> void:
	match category:
		"food": HollowAudio.play("eat_food", -3.0)
		"drink": HollowAudio.play("drink_water", -3.0)
		"medical": HollowAudio.play("heal_bandage", -3.5)
		_: HollowAudio.play("ui_click", -5.0)

func _on_toggle_backpack_requested() -> void:
	if hud == null:
		return
	if hud.backpack_open:
		HollowAudio.play("ui_click", -6.5)
		hud.close_all_modals()
	elif not hud.is_modal_open():
		hud.open_backpack()
		_enter_modal_state()

func _on_hotbar_action_clicked(action: String) -> void:
	if hud == null or player == null:
		return
	match action:
		"eat":
			_on_quick_use_requested("food")
		"drink":
			_on_quick_use_requested("drink")
		"heal":
			_on_quick_use_requested("medical")
		"sword":
			if not hud.is_modal_open():
				player.toggle_sword()
				hud.set_sword_active(player._sword_drawn)
		"backpack":
			_on_toggle_backpack_requested()
		"quests":
			_on_toggle_journal_requested()

func _on_toggle_journal_requested() -> void:
	if hud == null:
		return
	HollowAudio.play("ui_click", -6.5)
	if hud.journal_open:
		hud.close_all_modals()
	elif not hud.is_modal_open():
		hud.open_journal(quest_manager)
		_enter_modal_state()

func _on_shop_buy_clicked(shop_id: String, item_id: String) -> void:
	var res := HollowShop.buy_item(shop_id, item_id)
	if bool(res.get("ok", false)):
		HollowAudio.play("coin_trade", -2.5)
	else:
		HollowAudio.play("ui_click", -6.0, 0.78)
	if hud:
		hud.show_toast(String(res.get("message", "")), 3.5)
		hud.refresh_shop()
	_refresh_quests()

func _on_shop_sell_clicked(shop_id: String, item_id: String) -> void:
	var res := HollowShop.sell_item(shop_id, item_id)
	if bool(res.get("ok", false)):
		HollowAudio.play("coin_trade", -2.5, 1.08)
	else:
		HollowAudio.play("ui_click", -6.0, 0.78)
	if hud:
		hud.show_toast(String(res.get("message", "")), 3.5)
		hud.refresh_shop()
	_refresh_quests()

func _on_backpack_use_clicked(item_id: String) -> void:
	if survival == null:
		return
	var res := survival.use_item(item_id)
	if bool(res.get("ok", false)):
		var it: Dictionary = HollowItems.CATALOG.get(item_id, {})
		_play_consumable_sfx(String(it.get("category", "")))
	if hud:
		hud.show_toast(String(res.get("message", "")), 3.0)
		hud.refresh_backpack()
	_refresh_quests()

func open_npc_dialogue(npc_id: String) -> Dictionary:
	var data := HollowDialogue.build_dialogue(npc_id, quest_manager)
	_refresh_quests()
	if hud != null:
		hud.open_dialogue(data)
		_enter_modal_state()
	return data

func _on_dialogue_choice_clicked(choice: Dictionary) -> void:
	HollowAudio.play("ui_click", -6.0)
	execute_dialogue_choice(choice)

func execute_dialogue_choice(choice: Dictionary) -> void:
	var action := String(choice.get("action", "close"))
	match action:
		"open_shop":
			var sid := String(choice.get("shop_id", "trader"))
			if hud:
				hud.open_shop(sid)
				_enter_modal_state()
		"start_delivery":
			if hud: hud.close_all_modals()
			if shift_jobs:
				var dres := shift_jobs.start_delivery_shift()
				if hud: hud.show_toast(String(dres.get("message", "")), 4.0)
		"start_tavern":
			if hud: hud.close_all_modals()
			if shift_jobs:
				var tres := shift_jobs.start_tavern_shift()
				if hud: hud.show_toast(String(tres.get("message", "")), 4.0)
		"set_flags":
			for f in choice.get("flags", []):
				HollowWorldState.set_flag(String(f), true)
			if hud:
				hud.close_all_modals()
				var toast := String(choice.get("toast", ""))
				if not toast.is_empty():
					hud.show_toast(toast, 4.5)
			_refresh_quests()
		"give_relic_1":
			HollowWorldState.set_flag("confronted_fisherman", true)
			HollowWorldState.set_flag("relic_1_recovered", true)
			HollowWorldState.add_item("relic_1", 1)
			if monster_spawner != null:
				monster_spawner.spawn_vampire_ambush()
			if hud:
				hud.close_all_modals()
				hud.show_toast("Recovered Relic Ornament 1! VAMPIRES ambush the swamp docks!", 5.0)
			_refresh_quests()
		_:
			if hud:
				hud.close_all_modals()

func _enter_modal_state() -> void:
	player.controls_enabled = false
	if survival != null:
		survival.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_modal_closed() -> void:
	player.controls_enabled = true
	if survival != null:
		survival.paused = false
	_on_focused_changed(player.focused_interactable)

func _on_interaction_result(result: Dictionary) -> void:
	if hud == null:
		return
	if bool(result.get("toggle_day_night", false)):
		toggle_day_night_mode()
		return
	var exp_act := String(result.get("expedition_action", ""))
	if exp_act == "captain_talk" and expedition != null:
		var cap_res := expedition.handle_captain_talk()
		HollowAudio.play("ui_click", -5.5)
		hud.show_inspect(String(cap_res.get("title", "City Captain")), String(cap_res.get("body", "")))
		_enter_modal_state()
		return
	if exp_act.begins_with("travel_level_"):
		var target_lvl := int(exp_act.replace("travel_level_", ""))
		deploy_to_biome_level(target_lvl)
		return
	if exp_act == "return_to_city":
		return_to_city_hub()
		return
	if bool(result.get("inspect", false)):
		HollowAudio.play("ui_click", -5.5)
		hud.show_inspect(String(result.get("title", "Inspect")), String(result.get("body", "")))
		_enter_modal_state()
	elif result.has("rescue_npc"):
		var npc_node := result.get("npc_node", null) as HollowNPC
		if rescue_manager != null and npc_node != null:
			rescue_manager.begin_carrying(npc_node)
	elif result.has("open_dialogue"):
		HollowAudio.play("ui_click", -6.0)
		open_npc_dialogue(String(result["open_dialogue"]))
	elif result.has("open_shop"):
		HollowAudio.play("ui_click", -6.0)
		var sid := String(result["open_shop"])
		if sid == "island" and (HollowWorldState.has_flag("smuggling_exposed") or HollowWorldState.has_flag("town_fallout")) and not HollowWorldState.world_transformed:
			hud.show_toast("The Swamp Island Merchant refuses to trade with you after you exposed his smuggling ring!", 4.5)
		else:
			hud.open_shop(sid)
			_enter_modal_state()
	elif bool(result.get("start_fishing", false)):
		if fishing != null:
			fishing.start_fishing()
	elif bool(result.get("cook", false)):
		if survival != null:
			var cres := survival.cook_raw_food()
			if bool(cres.get("ok", false)):
				HollowAudio.play("cook_sizzle", -2.5)
			hud.show_toast(String(cres.get("message", "")), 3.5)
	elif not String(result.get("message", "")).is_empty():
		hud.show_toast(String(result["message"]), 4.0)

	if bool(result.get("slept", false)):
		_update_environment_for_time()
		_auto_save()

	_refresh_quests()
	_on_focused_changed(player.focused_interactable)

func _update_environment_for_time() -> void:
	if day_night != null:
		day_night.apply_now()
