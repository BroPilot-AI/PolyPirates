extends SceneTree
## External scene timer for release and experimental packs. Use a disposable profile.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var footing = load("res://src/world/BuildingFooting.gd")
	var args := OS.get_cmdline_user_args()
	var installed := ClassDB.class_exists(&"FoundationGeometry")
	if installed and args.has("gdscript"):
		footing._geometry = null
	var native: bool = installed and footing._geometry != null
	if args.has("rust") and not native:
		push_error("Rust foundations unavailable")
		preload("res://src/audio/GameExit.gd").request(self, 1)
		return
	root.get_node("GameState").begin_new_game()
	var start := Time.get_ticks_usec()
	var error := change_scene_to_file("res://src/main.tscn")
	if error != OK:
		push_error(error_string(error))
		preload("res://src/audio/GameExit.gd").request(self, 1)
		return
	await scene_changed
	var elapsed := Time.get_ticks_usec() - start
	for i in 8:
		await physics_frame
	var settled := Time.get_ticks_usec() - start
	var hits := 0
	for island in current_scene.islands.values():
		if island.builder.get("used_scenery_cache") == true:
			hits += 1
	print("SCENE_BENCH ", elapsed, " ", current_scene.islands.size(), " ", hits, " ", get_node_count(),
		" ", settled, " ", ProjectSettings.get_setting("application/config/version"),
		" rust=", native)
	for i in 6:
		await process_frame
	preload("res://src/audio/GameExit.gd").request(self, 0)
