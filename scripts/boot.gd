extends Node
## Entry scene: restores the save (or starts a new game) and loads the right area.
## Web test hooks (test builds only): ?area=ruins starts in that area, ?fresh=1 deletes the save first.

func _ready() -> void:
	var target := ""
	if (OS.is_debug_build() or OS.has_feature("test_hooks")) and OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("window.location.search", true))
		for kv in q.trim_prefix("?").split("&"):
			if kv.begins_with("area="): target = kv.substr(5)
			if kv == "fresh=1": GameState.clear()
	if GameState.load_save():
		GameState.arrival = "load"
	else:
		GameState.reset()
		GameState.arrival = "new"
	if target != "" and GameState.AREAS.has(target):
		GameState.area = target
		GameState.intro_done = true
	get_tree().change_scene_to_file.call_deferred(GameState.AREAS[GameState.area]["scene"])
