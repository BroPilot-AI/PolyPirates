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
