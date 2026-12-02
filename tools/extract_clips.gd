extends SceneTree
## Saves extra Quaternius clips (retargeted on import) to res://anim/<name>.res for AnimUtil.
const CLIPS := {"Sword_Attack": "slash", "Sitting_Enter": "sit_enter", "Sitting_Idle": "sit_idle", "Sitting_Exit": "sit_exit", "Fixing_Kneeling": "kneel"}
func _init() -> void:
	var n := (load("res://assets/anim/quaternius_anims.glb") as PackedScene).instantiate()
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var ref: Animation = load("res://anim/pickup.res")
	print("ref track0: ", ref.track_get_path(0))
	for k in CLIPS:
		var a: Animation = ap.get_animation(k).duplicate(true)
		print(k, " track0: ", a.track_get_path(0), " len=", a.length)
		for i in a.get_track_count():
			var p := String(a.track_get_path(i))
			if not p.begins_with("%GeneralSkeleton"):
				a.track_set_path(i, NodePath("%GeneralSkeleton:" + p.get_slice(":", 1)))
		ResourceSaver.save(a, "res://anim/%s.res" % CLIPS[k])
	n.free(); quit()
