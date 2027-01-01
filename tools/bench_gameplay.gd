extends SceneTree
## Fixed steps, fresh profile per run. The timer uses wall time between physics ticks.
## Run this external script against either game pack, including the pre-index build.

var world
var ship
var player
var ocean
var gpu := false
const SAMPLES := 150


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	gpu = args.has("gpu")
	if gpu:
		root.size = Vector2i(1600, 900)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		print("GPU ", RenderingServer.get_video_adapter_name(), " size=", root.size)
	seed(9337)
	var state = root.get_node("GameState")
	state.campaign_state = load("res://src/campaign/CampaignState.gd").new()
	state.story_state = load("res://src/story/StoryState.gd").new()
	state.story_state.set_flag(&"opening_complete", true)
	var began := Time.get_ticks_usec()
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	world = current_scene
	ship = world.player_ship
	player = world.player
	ocean = get_first_node_in_group(&"ocean")
	var hits := 0
	for island in world.islands.values():
		if island.builder.used_scenery_cache:
			hits += 1
	print("LOAD ", Time.get_ticks_usec() - began, " hits=", hits, " depth_index=", world.get("sailing_depth") != null, " version=", ProjectSettings.get_setting("application/config/version"))
	if args.has("hide-water"):
		ocean.visible = false
	var timing := args.has("pacing") or args.has("camera")
	if timing:
		for tick in 120:
			await physics_frame
	else:
		await _section("port")
	var reef: Vector3 = world.minor_site_director.get_site_position(&"bottle_reef")
	var wreck: Vector3 = world.coastal_director.chest.global_position
	var route := (wreck - reef).slide(Vector3.UP).normalized()
	world._board_ship()
	ship.global_position = reef - route * 50.0 - Vector3.UP * ship.waterline_depth
	ship.global_rotation.y = atan2(route.x, route.z)
	world._place_player_at_helm()
	ship.current_sail = 1.0
	Input.action_press(&"move_forward")
	if timing:
		var ok: bool = await _camera_steps() if args.has("camera") else await _sailing_ticks()
		Input.action_release(&"move_forward")
		preload("res://src/audio/GameExit.gd").request(self, 0 if ok else 1)
		return
	await _section("sail")
	Input.action_release(&"move_forward")
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	for frame in 3:
		await physics_frame
	key.pressed = false
	Input.parse_input_event(key)
	await physics_frame
	if world.player_aboard or !player.is_swimming:
		push_error("Failed to enter the water")
		preload("res://src/audio/GameExit.gd").request(self, 1)
		return
	Input.action_press(&"move_forward")
	Input.action_press(&"swim_down")
	await _section("dive")
	Input.action_release(&"move_forward")
	Input.action_release(&"swim_down")
	preload("res://src/audio/GameExit.gd").request(self, 0)


func _section(label: String) -> void:
	for i in 90:
		await physics_frame
	var times := PackedInt64Array()
	var render := PackedFloat64Array()
	print("START ", label, " ", Engine.get_process_frames(), " actors=", get_nodes_in_group(&"ships").size())
	var last := Time.get_ticks_usec()
	for i in SAMPLES:
		await physics_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
		if gpu:
			render.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	print("END ", label, " ", Engine.get_process_frames(), " position=", player.global_position, " speed=", ship.linear_velocity.length(), " swim=", player.is_swimming)
	var sum_us := 0
	for tick in times:
		sum_us += tick
	times.sort()
	print("TIME ", label, " ", times[SAMPLES / 2], " ", times[int(SAMPLES * 0.95)], " ", times[-1], " ", sum_us)
	if gpu:
		render.sort()
		print("RENDER ", label, " ", render[SAMPLES / 2], " ", render[int(SAMPLES * 0.95)])


## --fixed-fps 60 -- pacing. Record a complete 20 seconds of sailing before
## printing anything. The position hash catches mismatched routes across runs.
func _sailing_ticks() -> bool:
	for tick in 120:
		await physics_frame
	var times := PackedInt64Array()
	var route := PackedVector3Array()
	var over_budget := 0
	var last := Time.get_ticks_usec()
	for tick in 1200:
		await physics_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		if now - last > 16666:
			over_budget += 1
		last = now
		route.append(ship.global_position)
	times.sort()
	print("PACING samples=1200 median_us=", times[600], " p95_us=", times[1140],
		" p99_us=", times[1188], " max_us=", times[-1], " over_16ms=", over_budget,
		" end=", route[-1], " route=", hash(route))
	return world.player_aboard and ship.is_player_controlled and route[0].distance_to(route[-1]) > 40.0


## Sample after the camera and world update. The process_frame signal alone
## would compare the previous camera position with the next physics pose.
class ViewSampler extends Node:
	signal sampled

	func _process(_delta: float) -> void:
		sampled.emit()


## --fixed-fps 120 -- camera, or --fixed-fps 144 -- camera 144.
func _camera_steps() -> bool:
	root.size = Vector2i(1600, 900)
	var sampler := ViewSampler.new()
	sampler.process_priority = 999
	root.add_child(sampler)
	for tick in 180:
		await physics_frame
	await sampler.sampled
	var pivot: Node3D = player.camera_pivot
	var camera := root.get_camera_3d()
	var hull: Node3D = ship.get_node("Hull")
	var deck := Vector3(0, 3, 0)
	var pixel := camera.unproject_position(hull.to_global(deck))
	var drift := PackedFloat32Array()
	var gun_station: Vector3 = world.crew_duty_system.stations_root.get_node("DutyGun").position
	var gun_drift := PackedFloat32Array()
	var previous_gun := camera.unproject_position(hull.to_global(gun_station))
	var max_gap := 0.0
	var last := pivot.global_position
	var first_tick := Engine.get_physics_frames()
	var distances := PackedFloat32Array()
	var repeats := 0
	for frame in 480:
		if frame == 240:
			world.crew_duty_system._refresh_active_ship()
		await sampler.sampled
		var next := camera.unproject_position(hull.to_global(deck))
		drift.append(pixel.distance_to(next))
		pixel = next
		var crew: Node3D = world.crew_duty_system.stations_root
		var gun := camera.unproject_position(crew.to_global(gun_station))
		gun_drift.append(previous_gun.distance_to(gun))
		previous_gun = gun
		max_gap = maxf(max_gap, gun.distance_to(camera.unproject_position(hull.to_global(gun_station))))
		var at := pivot.global_position
		var step := last.distance_to(at)
		if step < 0.00001:
			repeats += 1
		distances.append(step)
		last = at
	distances.sort()
	drift.sort()
	gun_drift.sort()
	sampler.queue_free()
	var ticks := Engine.get_physics_frames() - first_tick
	var expected := 200 if OS.get_cmdline_user_args().has("144") else 240
	print("CAMERA frames=480 physics=", ticks, " repeats=", repeats, " p10=", distances[48],
		" p90=", distances[432], " max=", distances[-1], " end=", ship.global_position,
		" deck_p95_px=", drift[456], " deck_max_px=", drift[-1],
		" gun_p95_px=", gun_drift[456], " gun_max_px=", gun_drift[-1], " gap_max_px=", max_gap)
	return world.player_aboard and ticks == expected and repeats == 0 and distances[-1] < distances[48] * 1.5 \
		and camera == pivot.camera and drift[-1] < 0.1 and gun_drift[-1] < 0.1 and max_gap < 0.01
