extends SceneTree
## Run with a disposable user data directory. Exercise the actual title menu,
## including the prologue skipped by the voyage test that starts in World.

const MENU := "res://src/ui/MainMenu.tscn"
const WORLD := "res://src/main.tscn"
const Exit := preload("res://src/audio/GameExit.gd")

var failures: Array[String] = []
var finishes := 0
var films := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		push_error("WRECKAGE: " + message)
	return ok


func _run() -> void:
	if DirAccess.dir_exists_absolute("user://saves") and not DirAccess.get_files_at("user://saves").is_empty():
		push_error("Use an empty save directory for the prologue test.")
		Exit.request(self, 1)
		return
	root.size = Vector2i(1280, 720)
	var prologue := load("res://src/cinematic/Wreckage.gd")
	node_added.connect(func(node: Node):
		if node.get_script() == prologue:
			films += 1)
	var state := root.get_node("GameState")
	for skip in [false, true]:
		await _menu()
		var before := finishes
		var previous: String = state.voyage
		var menu = current_scene
		await _key(KEY_ENTER, true)
		await _key(KEY_ENTER, false)
		if menu.voyage_warning.visible:
			_expect(not menu.continue_button.disabled, "a warning only when a prior checkpoint exists")
			await _key(KEY_RIGHT, true)
			await _key(KEY_RIGHT, false)
			await _key(KEY_ENTER, true)
			await _key(KEY_ENTER, false)
		var film = menu.get_node_or_null("Wreckage")
		if not _expect(is_instance_valid(film), "New Game starts the film"):
			break
		film.finished.connect(func(): finishes += 1)
		menu.new_game_button.pressed.emit()
		await _key(KEY_ESCAPE, false)
		await _key(KEY_ENTER, true, true)
		await _key(KEY_ENTER, false)
		if not _expect(is_instance_valid(film) and finishes == before, "release and echo cannot skip"):
			break
		_expect(not menu.visible and film.camera.current, "the film owns the view")
		_expect(films == before + 1, "repeated start does not stack films")
		_expect(state.voyage == previous, "the film leaves the previous voyage alone")
		var started := Time.get_ticks_msec()
		if skip:
			await _key(KEY_ESCAPE, true)
			await _key(KEY_ESCAPE, false)
		else:
			var crystal_checks := [5.0, 11.0, 16.0]
			# Allow one frame of rounding at the cut. The film must play through dawn.
			while is_instance_valid(film) and not film.leaving and film.elapsed < 19.9:
				if Time.get_ticks_msec() - started > 30000:
					break
				if not crystal_checks.is_empty() and film.elapsed >= crystal_checks.front():
					var at: float = crystal_checks.pop_front()
					_expect(film.crystal.get_shader_parameter(&"damaged") == (at >= 10.0),
						"compass glass on deck, underwater and ashore at %.1f" % at)
				await process_frame
			_expect(crystal_checks.is_empty(), "all three compass shots played")
			_expect(is_instance_valid(film) and film.elapsed >= 19.9, "the full film reaches dawn")
		if not await _arrived():
			break
		_expect(finishes == before + 1, "one finish signal per voyage")
		_expect(not is_instance_valid(film), "the film leaves the tree")
		_expect(not state.voyage.is_empty() and state.voyage != previous, "a new voyage begins")
		_expect(current_scene.story_director.mission_stage == &"wash_ashore", "Mara's first line is waiting")
		_expect(not current_scene.get_node("AlphaHUD").visible and not current_scene.get_node("Minimap").visible,
			"the objective, bars and compass yield to Mara's greeting")
		_expect(not current_scene.story_director.choice_hint.visible, "one advance prompt during the greeting")
		print("WRECKAGE ", "skip" if skip else "watch", " finishes=", finishes, " films=", films)
	if finishes == 2 and is_instance_valid(current_scene) and current_scene.scene_file_path == WORLD:
		var saved: String = state.voyage
		var waking_view := root.get_camera_3d().global_basis.z
		state.gold = 73
		var manager = load("res://src/saves/SaveManager.gd").new()
		_expect(manager.autosave("Wreckage smoke"), "save the captain")
		manager.free()
		await _menu()
		state.gold = 0
		root.size = Vector2i(640, 360)
		_expect(current_scene.continue_button.has_focus(), "Continue has focus with a checkpoint")
		await _key(KEY_ENTER, true)
		await _key(KEY_ENTER, false)
		if await _arrived():
			_expect(films == 2 and finishes == 2, "Continue bypasses the film")
			_expect(state.voyage == saved and state.gold == 73, "Continue restores the saved captain")
			var alignment := waking_view.dot(root.get_camera_3d().global_basis.z)
			var distance: float = current_scene.player.global_position.distance_to(current_scene.story_director.mara.global_position)
			print("WRECKAGE opening camera dot=", alignment, " distance to Mara=", distance)
			_expect(alignment > 0.95, "Continue at the wreck restores the opening view")
			print("WRECKAGE restore films=%d finishes=%d gold=%d same_voyage=%s" % [films, finishes, state.gold, state.voyage == saved])
			var story = current_scene.story_director
			var nav = current_scene.get_node("NavigationHUD")
			_expect(not nav.get_node("NavStrip").visible, "compact navigation shares the mission panel")
			var chart_rect: Rect2 = current_scene.get_node("Minimap").get_global_rect()
			_expect(not chart_rect.intersects(current_scene.get_node("AlphaHUD").panel.get_global_rect()),
				"compact navigation keeps the chart clear")
			_expect(story.mara.prompt.visible and not current_scene.campaign_director.shipyard.prompt.visible,
				"the first Talk label on Continue belongs to Mara")
			await _key(KEY_E, true)
			await _key(KEY_E, false)
			print("WRECKAGE first interact=", current_scene.last_interaction_handler)
			_expect(story.dialogue_open and current_scene.last_interaction_handler == &"opening_story",
				"E opens Mara's medicine choice at the wreck")
			if story.dialogue_open:
				var panel = story.dialog.get_node("Panel")
				_expect(panel.get_global_rect().position.y >= 0 and panel.get_global_rect().end.y <= root.size.y,
					"the whole medicine panel fits at 640 by 360")
				await _key(KEY_1, true)
				await _key(KEY_1, false)
				_expect(not current_scene.get_node("AlphaHUD").toast_label.text.contains("LMB"),
					"the attack warning does not repeat the controls")
				_expect(current_scene.get_node("AlphaHUD").visible and current_scene.get_node("Minimap").visible,
					"vitals and compass return after the decision")
				await _resume_after_choice(saved)
	print("WRECKAGE_SMOKE: ", "PASS" if failures.is_empty() else "FAIL", " errors=", failures.size())
	Exit.request(self, 0 if failures.is_empty() else 1)


func _resume_after_choice(voyage: String) -> void:
	var state = root.get_node("GameState")
	var manager = load("res://src/saves/SaveManager.gd").new()
	var items: Array = manager.build_save_data().inventory_items
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	_expect(paused, "Pause opens after giving Mara the medicine")
	var saved = manager.get_save_info(0)
	manager.free()
	_expect(saved.reason in ["Medicine choice", "Paused"] and saved.story_flags.get(&"medicine_choice") == "dockworkers",
		"the ordinary checkpoint includes the medicine choice")
	await _key(KEY_5, true)
	await _key(KEY_5, false)
	if not _expect(current_scene != null and current_scene.scene_file_path == MENU, "Pause returns to title"):
		return
	await _wait_for_menu()
	await _key(KEY_ENTER, true)
	await _key(KEY_ENTER, false)
	if await _arrived():
		var check = load("res://src/saves/SaveManager.gd").new()
		var loaded = check.build_save_data()
		check.free()
		_expect(state.voyage == voyage and loaded.inventory_items == items, "Continue keeps voyage and inventory")
		_expect(state.story_state.get_flag(&"medicine_choice", "") == "dockworkers", "Continue keeps the medicine choice")
		_expect(films == 2 and finishes == 2, "no replay after a normal checkpoint")
		print("WRECKAGE title return from ", saved.reason, " choice=", loaded.story_flags.get(&"medicine_choice"),
			" items=", loaded.inventory_items.size(), " same_voyage=", state.voyage == voyage, " films=", films)


func _menu() -> void:
	change_scene_to_file(MENU)
	await scene_changed
	await _wait_for_menu()


func _wait_for_menu() -> void:
	for frame in 250:
		await process_frame
		if not current_scene.get_children().any(func(child): return child is SplashScreen):
			break
	if finishes == 1:
		current_scene.new_game_button.grab_focus()


func _key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _arrived() -> bool:
	for frame in 60:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == WORLD:
			for tick in 15:
				await physics_frame
			return _expect(root.get_camera_3d() != null, "World has a current camera")
		await process_frame
	return _expect(false, "the world opens promptly after skip, timeout or Continue")
