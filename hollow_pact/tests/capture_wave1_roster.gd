extends SceneTree
## Live GPU capture of the Wave 1 roster: one front close-up + one signature strike VFX
## shot per new monster, saved to the handover scratch folder for visual review.

const OUT_DIR := "C:/Users/emman/.gemini/antigravity/brain/5543d6d4-3b2e-44d5-85f7-50e492df12d6/scratch"
const KINDS := {
	"skullhorn_satyr": {"arch": "flanker", "lvl": 1, "move": "charge_gore"},
	"abyssal_lurker": {"arch": "flanker", "lvl": 2, "move": "tail_whirl"},
	"dusksaw_assassin": {"arch": "flanker", "lvl": 3, "move": "saw_crescent"},
	"void_reaper": {"arch": "bruiser", "lvl": 4, "move": "void_crescent"},
	"blade_summoner": {"arch": "pack_hunter", "lvl": 5, "move": "blade_ring"},
	"void_sorceress": {"arch": "boss", "lvl": 4, "move": "rune_explosion"},
	"jaw_stalker": {"arch": "flanker", "lvl": 1, "move": "leap_bite"},
	"forest_colossus": {"arch": "bruiser", "lvl": 1, "move": "slam"},
	"infernal_ravager": {"arch": "boss", "lvl": 1, "move": "slam"},
	"tusked_behemoth": {"arch": "bruiser", "lvl": 2, "move": "charge_gore"},
	"smoke_wraith": {"arch": "bruiser", "lvl": 2, "move": "shadow_slash"},
	"gorgon": {"arch": "boss", "lvl": 2, "move": "slam"},
	"blue_tail_ninja": {"arch": "flanker", "lvl": 3, "move": "saw_crescent"},
	"storm_ape": {"arch": "bruiser", "lvl": 3, "move": "slam"},
	"dark_ring_angel": {"arch": "boss", "lvl": 3, "move": "slam"},
	"lantern_moth_fae": {"arch": "flanker", "lvl": 4, "move": "shadow_slash"},
	"obsidian_brute": {"arch": "bruiser", "lvl": 4, "move": "punch_combo"},
	"frost_yeti": {"arch": "bruiser", "lvl": 5, "move": "slam"},
}

func _initialize() -> void:
	call_deferred("_run")

func _wait(n: int) -> void:
	for _i in n:
		await process_frame

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("capture_wave1_roster needs a window (not headless)")
		quit(1)
		return
	var scene: PackedScene = load("res://hollow_pact/scenes/hollow_pact_world.tscn")
	var game := scene.instantiate() as HollowGame
	root.add_child(game)
	await _wait(6)
	if game.hud != null and game.hud.title_open:
		game.skip_title_screen()
		await _wait(4)
	game.player.controls_enabled = false
	game.player.global_position = Vector3(0.0, 0.25, 15.2)
	game.player.velocity = Vector3.ZERO
	game.player.yaw = 0.0
	game.player.pitch = -0.07
	game.player.first_person = false
	await _wait(6)

	var only: Array = OS.get_cmdline_user_args()
	for k in KINDS.keys():
		if not only.is_empty() and not (String(k) in only):
			continue
		var info: Dictionary = KINDS[k]
		var h: float = float(HollowTacticalAI.TacticalMonster.PRESETS[k].get("h", 2.0))
		var tm := HollowTacticalAI.TacticalMonster.new()
		tm.configure(k, String(info["arch"]), int(info["lvl"]), Vector3(0.0, 0.25, 10.6), false, game.player, game.survival, game.world)
		game.expedition.add_child(tm)
		tm.set_physics_process(false)
		tm.set_process(false)
		tm.rotation.y = PI # face +Z toward the camera
		tm._body_pivot.position.y = float(tm.gait._sculpt_profile.get("hover", 0.0)) if tm.gait != null else 0.0
		await _wait(5)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(OUT_DIR + "/wave1_closeup_%s.png" % k)
		print("[SHOT] wave1_closeup_%s.png  h=%.2f" % [k, h])
		# Signature strike VFX preview (facing the camera)
		tm.current_move = String(info["move"])
		tm._spawn_wave1_strike_vfx(tm.global_position + Vector3(0.0, 0.0, 1.2), Vector3(0.0, 0.0, 1.0), 4.0, game.player)
		await _wait(2)
		root.get_viewport().get_texture().get_image().save_png(OUT_DIR + "/wave1_vfx_%s.png" % k)
		print("[SHOT] wave1_vfx_%s.png" % k)
		tm.queue_free()
		await _wait(40)
	quit(0)
