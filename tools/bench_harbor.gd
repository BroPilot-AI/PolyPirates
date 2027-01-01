extends SceneTree
## Use a fresh profile. "routes" runs at fixed 60, "storm" with a real-time Vulkan viewport.
## Optional "capture" checks the tight turn at Bottle Reef and writes to user://.
var world
var ship


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or (args[0] != "routes" and DisplayServer.get_name() == "headless"):
		printerr("Choose routes, or use a rendered viewport for storm or capture.")
		quit(1)
		return
	var mode := args[0]
	seed(9337)
	var state := root.get_node("GameState")
	state.campaign_state = load("res://src/campaign/CampaignState.gd").new()
	state.story_state = load("res://src/story/StoryState.gd").new()
	state.story_state.set_flag(&"opening_complete", true)
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	world = current_scene
	ship = world.player_ship
	if mode != "routes":
		root.size = Vector2i(1600, 900) if OS.get_cmdline_user_args().has("900") else Vector2i(1280, 720)
	for tick in 120:
		await physics_frame
	var hits := 0
	for island in world.islands.values():
		if island.builder.used_scenery_cache:
			hits += 1
	print("HARBOR version=", ProjectSettings.get_setting("application/config/version"),
		" hits=", hits, " depth=", world.sailing_depth != null, " viewport=", root.size)
	var passed := false
	if hits == 13 and world.sailing_depth != null:
		match mode:
			"routes": passed = await _routes()
			"storm": passed = await _storm()
			"capture": passed = await _turn()
	Input.action_release(&"move_forward")
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	print("HARBOR ", mode, " ", "PASS" if passed else "FAIL")
	preload("res://src/audio/GameExit.gd").request(self, 0 if passed else 1)


func _sail(start: Vector3, direction: Vector3) -> void:
	world._board_ship()
	ship.global_position = start - Vector3.UP * ship.waterline_depth
	ship.global_rotation.y = atan2(direction.x, direction.z)
	world._place_player_at_helm()
	ship.current_sail = 1.0
	Input.action_press(&"move_forward")


func _reef() -> void:
	var reef: Vector3 = world.minor_site_director.get_site_position(&"bottle_reef")
	var wreck: Vector3 = world.coastal_director.chest.global_position
	var direction := (wreck - reef).slide(Vector3.UP).normalized()
	_sail(reef - direction * 50.0, direction)


func _turn() -> bool:
	_reef()
	for tick in 180:
		await physics_frame
	Input.action_press(&"move_right")
	for tick in 80:
		await physics_frame
	await RenderingServer.frame_post_draw
	var chart: Control = world.get_node("Minimap")
	var rect := chart.get_global_rect()
	var hull: Node3D = ship.get_node("Hull")
	var camera := root.get_camera_3d()
	var clear := true
	for z: float in [-4.0, 0.0, 4.0]:
		for x: float in [-1.0, 0.0, 1.0]:
			var deck := hull.to_global(Vector3(x, ship.get_deck_y_offset(z), z))
			if camera.is_position_behind(deck) or rect.grow(16.0).has_point(camera.unproject_position(deck)):
				clear = false
	print("CHART ", rect, " heading=", ship.rotation.y, " clear=", clear)
	var saved := root.get_texture().get_image().save_png("user://turn.png")
	return saved == OK and clear and chart.visible and root.get_visible_rect().encloses(rect)


func _routes() -> bool:
	_reef()
	var town = world.town_population
	var outstanding := {}
	var served := {}
	var steps := {}
	for record in town._records:
		steps[record.person] = record.get("schedule_step", 0)
	var waits := PackedInt32Array()
	var intervals := PackedInt64Array()
	var peak := 0
	var last := Time.get_ticks_usec()
	for tick in 2400:
		await physics_frame
		var now := Time.get_ticks_usec()
		intervals.append(now - last)
		last = now
		for record in town._records:
			var person = record.person
			# A short search can start and finish between physics samples.
			var step: int = record.get("schedule_step", 0)
			if step != steps[person]:
				served[person] = true
				steps[person] = step
			if record.get("waiting_for_route", false):
				if not outstanding.has(person):
					outstanding[person] = tick
			elif outstanding.has(person):
				waits.append(tick - outstanding[person])
				outstanding.erase(person)
				served[person] = true
		peak = maxi(peak, outstanding.size())
	if waits.is_empty():
		return false
	waits.sort()
	intervals.sort()
	print("ROUTES residents=", town._records.size(), " served=", served.size(),
		" waits=", waits.size(), " peak=", peak, " pending=", outstanding.size(),
		" median_ticks=", waits[waits.size() / 2], " p95_ticks=", waits[int(waits.size() * 0.95)],
		" max_ticks=", waits[-1], " p95_us=", intervals[2280], " p99_us=", intervals[2376], " max_us=", intervals[-1])
	return served.size() == town._records.size() and world.player_aboard


func _storm() -> bool:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var weather := get_first_node_in_group(&"weather")
	weather.set_weather(weather.WeatherType.STORM)
	_sail(Vector3(777, 0, 58), Vector3(-0.25, 0, -1))
	var target = world.legendary_prize_ships[0]
	target.freeze = true
	target.set_physics_process(false)
	target.global_transform = ship.global_transform.translated_local(Vector3(22, 0, 4))
	target.snap_to_waterline()
	var before: int = target.stats.current_hp
	var start: Vector3 = ship.global_position
	for tick in 60:
		await physics_frame
	await RenderingServer.frame_post_draw
	var frame_times := PackedInt64Array()
	var gpu_times := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	var start_tick := Engine.get_physics_frames()
	var shots := 0
	var fired := false
	var stalls := PackedStringArray()
	var volley_us := 0
	while Engine.get_physics_frames() - start_tick < 600:
		var elapsed := Engine.get_physics_frames() - start_tick
		if not fired:
			var began := Time.get_ticks_usec()
			shots += ship.fire_broadside(1).size()
			shots += target.advance_auto_gunners(ship).size()
			volley_us = Time.get_ticks_usec() - began
			fired = true
		if elapsed >= 145 and elapsed < 200:
			Input.action_press(&"move_left")
		elif elapsed >= 200:
			Input.action_release(&"move_left")
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append(now - last)
		if now - last > 25000:
			stalls.append("%d=%d" % [elapsed, now - last])
		last = now
		gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	frame_times.sort()
	gpu_times.sort()
	var n := frame_times.size()
	print("VOLLEY us=", volley_us, " over_25ms_tick_us=", stalls)
	print("STORM shots=", shots, " damage=", before - target.stats.current_hp,
		" metres=", start.distance_to(ship.global_position), " end=", ship.global_position, " frames=", n,
		" median_us=", frame_times[n / 2], " p95_us=", frame_times[int(n * 0.95)],
		" p99_us=", frame_times[int(n * 0.99)], " max_us=", frame_times[-1], " over_25ms=", stalls.size(),
		" gpu_median_ms=", gpu_times[n / 2], " gpu_p95_ms=", gpu_times[int(n * 0.95)])
	return shots > 0 and target.stats.current_hp < before and world.player_aboard and gpu_times[n / 2] > 0.0
