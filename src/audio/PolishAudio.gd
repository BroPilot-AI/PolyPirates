extends Node

## Procedural layered sound pass. Each important action uses complementary
## transient layers (body + crack + tail) instead of a single placeholder beep.
## Transients route to SFX, ambient beds to Ambient, menu ticks to UI so the
## settings sliders control each family independently.

const AudioBuses := preload("res://src/audio/AudioBusSetup.gd")

const TRANSIENT_BUS := &"SFX"
const AMBIENT_BUS := &"Ambient"
const UI_BUS := &"UI"

var enabled: bool = true
var _streams: Dictionary = {}
var _ui_sound_frames: Dictionary = {}
var _sea_loop: AudioStreamPlayer
var _wind_loop: AudioStreamPlayer
var _rain_loop: AudioStreamPlayer
var _weather_ref: Weather


func _ready() -> void:
	AudioBuses.ensure_buses()
	get_tree().node_added.connect(_on_node_added)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Per-layer attack ramps kill onset clicks; differentiated low-pass cutoffs
	# separate the layers spectrally instead of stacking identical noise.
	_streams = {
		&"boom": _build_stream(72.0, 0.52, 8.0, 0.9, 0.008, 1200.0),
		&"crack": _build_stream(620.0, 0.16, 22.0, 0.48, 0.001, 0.0),
		&"impact": _build_stream(118.0, 0.28, 14.0, 0.65, 0.004, 2600.0),
		&"debris": _build_noise_stream(0.34, 19.0, 0.32, 0.002, 3400.0),
		&"fire": _build_noise_stream(0.65, 8.0, 0.18, 0.003, 1800.0),
		&"wood": _build_stream(185.0, 0.38, 7.0, 0.42, 0.006, 2200.0),
		&"step_sand": _build_noise_stream(0.11, 30.0, 0.22, 0.002, 1600.0),
		&"step_wood": _build_stream(145.0, 0.09, 35.0, 0.25, 0.001, 2400.0),
		&"step_stone": _build_noise_stream(0.08, 45.0, 0.15, 0.001, 4200.0),
		&"swing": _build_noise_stream(0.12, 28.0, 0.2, 0.001, 2800.0),
		&"slash": _build_stream(380.0, 0.14, 26.0, 0.36, 0.001, 4200.0),
		&"clang": _build_stream(1150.0, 0.32, 11.0, 0.4, 0.001, 0.0),
		&"hurt": _build_stream(96.0, 0.22, 12.0, 0.38, 0.003, 1800.0),
		&"splash": _build_noise_stream(0.28, 11.0, 0.28, 0.004, 1400.0),
		&"swim_stroke": _build_noise_stream(0.16, 16.0, 0.18, 0.003, 1200.0),
		&"board": _build_stream(165.0, 0.22, 14.0, 0.4, 0.004, 2100.0),
		&"gunshot": _build_noise_stream(0.18, 18.0, 0.55, 0.001, 5200.0),
		&"gun_body": _build_stream(95.0, 0.22, 10.0, 0.5, 0.002, 900.0),
		&"death": _build_stream(70.0, 0.55, 5.0, 0.45, 0.01, 1400.0),
		&"heal": _build_stream(740.0, 0.28, 9.0, 0.22, 0.006, 3600.0),
		&"anchor": _build_stream(55.0, 0.42, 7.0, 0.48, 0.008, 900.0),
		&"chain": _build_noise_stream(0.35, 14.0, 0.28, 0.003, 2400.0),
		&"sail": _build_noise_stream(0.32, 9.0, 0.22, 0.01, 1100.0),
		&"plank": _build_stream(210.0, 0.2, 16.0, 0.4, 0.002, 2800.0),
		&"hammer": _build_stream(140.0, 0.12, 28.0, 0.35, 0.001, 1800.0),
		&"bail": _build_noise_stream(0.22, 12.0, 0.26, 0.004, 1600.0),
		&"coin": _build_stream(1480.0, 0.1, 28.0, 0.26, 0.002, 0.0),
		&"pickup": _build_stream(880.0, 0.12, 18.0, 0.28, 0.003, 3600.0),
		&"dialogue": _build_stream(420.0, 0.07, 40.0, 0.18, 0.002, 2400.0),
		&"ui_click": _build_stream(1250.0, 0.05, 60.0, 0.28, 0.002, 0.0),
		&"ui_confirm": _build_stream(660.0, 0.14, 16.0, 0.3, 0.004, 3200.0),
	}
	# Loops: zero decay + zero attack so the buffer is seamless at its loop
	# point (the builder's 0.5 ms floor still removes the hard start click).
	_sea_loop = _make_loop_player(_build_noise_stream(1.8, 0.0, 0.12, 0.0, 900.0), "SeaWash", -23.0)
	_wind_loop = _make_loop_player(_build_noise_stream(1.35, 0.0, 0.1, 0.0, 1600.0), "WindLayer", -34.0)
	_rain_loop = _make_loop_player(_build_noise_stream(0.9, 0.0, 0.14, 0.0, 5000.0), "RainLayer", -60.0)
	if not Events.cannon_fired.is_connected(_on_cannon_fired):
		Events.cannon_fired.connect(_on_cannon_fired)
	if not Events.projectiles_impacted.is_connected(_on_projectile_impact):
		Events.projectiles_impacted.connect(_on_projectile_impact)
	if not Events.ship_damaged.is_connected(_on_ship_damaged):
		Events.ship_damaged.connect(_on_ship_damaged)
	if not Events.player_footstep.is_connected(_on_player_footstep):
		Events.player_footstep.connect(_on_player_footstep)
	if not Events.player_melee_swung.is_connected(_on_player_melee_swung):
		Events.player_melee_swung.connect(_on_player_melee_swung)
	if not Events.player_blocked.is_connected(_on_player_blocked):
		Events.player_blocked.connect(_on_player_blocked)
	if not Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.connect(_on_player_damaged)
	if not Events.item_collected.is_connected(_on_item_collected):
		Events.item_collected.connect(_on_item_collected)
	if not Events.gold_changed.is_connected(_on_gold_changed):
		Events.gold_changed.connect(_on_gold_changed)
	if not Events.fish_caught.is_connected(_on_fish_caught):
		Events.fish_caught.connect(_on_fish_caught)
	if not Events.fishing_state_changed.is_connected(_on_fishing_state_changed):
		Events.fishing_state_changed.connect(_on_fishing_state_changed)
	if not Events.dialogue_started.is_connected(_on_dialogue_started):
		Events.dialogue_started.connect(_on_dialogue_started)
	if not Events.quest_completed.is_connected(_on_quest_completed):
		Events.quest_completed.connect(_on_quest_completed)
	if not Events.island_discovered.is_connected(_on_island_discovered):
		Events.island_discovered.connect(_on_island_discovered)
	if not Events.player_swim_changed.is_connected(_on_player_swim_changed):
		Events.player_swim_changed.connect(_on_player_swim_changed)
	if not Events.player_board_changed.is_connected(_on_player_board_changed):
		Events.player_board_changed.connect(_on_player_board_changed)
	if not Events.player_gun_fired.is_connected(_on_player_gun_fired):
		Events.player_gun_fired.connect(_on_player_gun_fired)
	if not Events.gun_loading_heard.is_connected(_on_gun_loading_heard):
		Events.gun_loading_heard.connect(_on_gun_loading_heard)
	if not Events.enemy_gun_fired.is_connected(_on_enemy_gun_fired):
		Events.enemy_gun_fired.connect(_on_enemy_gun_fired)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)
	if not Events.player_healed.is_connected(_on_player_healed):
		Events.player_healed.connect(_on_player_healed)
	if not Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.connect(_on_player_respawned)
	if not Events.game_saved.is_connected(_on_game_saved):
		Events.game_saved.connect(_on_game_saved)
	if not Events.game_loaded.is_connected(_on_game_loaded):
		Events.game_loaded.connect(_on_game_loaded)
	if not Events.ship_anchor_changed.is_connected(_on_ship_anchor_changed):
		Events.ship_anchor_changed.connect(_on_ship_anchor_changed)
	if not Events.ship_sail_changed.is_connected(_on_ship_sail_changed):
		Events.ship_sail_changed.connect(_on_ship_sail_changed)
	if not Events.quest_accepted.is_connected(_on_quest_accepted):
		Events.quest_accepted.connect(_on_quest_accepted)
	if not Events.memory_unlocked.is_connected(_on_memory_unlocked):
		Events.memory_unlocked.connect(_on_memory_unlocked)
	if not Events.toast_requested.is_connected(_on_toast_requested):
		Events.toast_requested.connect(_on_toast_requested)
	if not Events.ship_repaired.is_connected(_on_ship_repaired):
		Events.ship_repaired.connect(_on_ship_repaired)
	if not Events.ship_breach_opened.is_connected(_on_ship_breach_opened):
		Events.ship_breach_opened.connect(_on_ship_breach_opened)
	if not Events.ship_breach_planked.is_connected(_on_ship_breach_planked):
		Events.ship_breach_planked.connect(_on_ship_breach_planked)
	if not Events.ship_bailed.is_connected(_on_ship_bailed):
		Events.ship_bailed.connect(_on_ship_bailed)
	if not Events.reputation_changed.is_connected(_on_reputation_changed):
		Events.reputation_changed.connect(_on_reputation_changed)


func _process(delta: float) -> void:
	if not is_instance_valid(_wind_loop):
		return
	if not is_instance_valid(_weather_ref):
		_weather_ref = get_tree().get_first_node_in_group("weather") as Weather
	var weather := _weather_ref
	var wind_strength := weather.wind_strength if is_instance_valid(weather) else 0.75
	var rain_strength := 0.0
	if is_instance_valid(weather):
		if weather.current_weather == Weather.WeatherType.RAIN:
			rain_strength = 0.65
		elif weather.current_weather == Weather.WeatherType.STORM:
			rain_strength = 1.0
	var wind_target := lerpf(-38.0, -16.0, clampf(wind_strength / 1.8, 0.0, 1.0))
	var rain_target := lerpf(-60.0, -13.0, rain_strength)
	_wind_loop.volume_db = move_toward(_wind_loop.volume_db, wind_target, delta * 8.0)
	_rain_loop.volume_db = move_toward(_rain_loop.volume_db, rain_target, delta * 12.0)
	_sea_loop.volume_db = move_toward(_sea_loop.volume_db, -20.0 if is_instance_valid(GameState.ship_ref) else -25.0, delta * 5.0)


func play_explosion(position: Vector3, strength: float = 1.0) -> void:
	_play_layer(position, &"boom", -2.0 + linear_to_db(clampf(strength, 0.25, 1.5)), randf_range(0.86, 0.98))
	_play_layer(position, &"crack", -5.0, randf_range(0.82, 1.12))
	_play_layer(position, &"debris", -8.0, randf_range(0.9, 1.08))


func play_rig_break(position: Vector3, stage: int = 2) -> void:
	_play_layer(position, &"wood", -5.0 + float(stage), randf_range(0.72, 0.94))
	_play_layer(position, &"debris", -11.0, randf_range(0.72, 0.9))


func play_fire_burst(position: Vector3) -> void:
	_play_layer(position, &"fire", -13.0, randf_range(0.88, 1.12))


func play_ui_click() -> void:
	_play_ui(&"ui_click")


func play_ui_confirm() -> void:
	_play_ui(&"ui_confirm")


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not (node as BaseButton).pressed.is_connected(play_ui_click):
		(node as BaseButton).pressed.connect(play_ui_click)


func _play_ui(stream_id: StringName) -> void:
	# Non-positional, child of this PROCESS_MODE_ALWAYS autoload so menu ticks
	# play while the tree is paused and need no current_scene.
	if not enabled or not _streams.has(stream_id):
		return
	# A button press and what it triggers can ask for the same tick in one frame.
	if _ui_sound_frames.get(stream_id, -1) == Engine.get_process_frames():
		return
	_ui_sound_frames[stream_id] = Engine.get_process_frames()
	var player := AudioStreamPlayer.new()
	player.stream = _streams[stream_id] as AudioStream
	player.bus = UI_BUS
	player.volume_db = -8.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _on_cannon_fired(ship: Node, _index: int) -> void:
	# Gains carry the weight of a single emission per shot — cannon_fired must
	# never be re-emitted per gun elsewhere.
	if ship is Node3D:
		_play_layer((ship as Node3D).global_position, &"boom", -4.0, randf_range(0.92, 1.04))
		_play_layer((ship as Node3D).global_position, &"crack", -8.0, randf_range(0.96, 1.08))


func _on_projectile_impact(position: Vector3, damage: int) -> void:
	_play_layer(position, &"impact", -8.0 + minf(float(damage) * 0.04, 4.0), randf_range(0.9, 1.08))
	_play_layer(position, &"debris", -14.0, randf_range(0.82, 1.18))


func _on_ship_damaged(amount: int, _attacker: Node, ship: Node) -> void:
	# Positional wood crack at the hull that was actually hit; 3D attenuation
	# keeps distant battles quiet.
	if amount < 18 or not is_instance_valid(ship) or not ship is Node3D:
		return
	_play_layer((ship as Node3D).global_position, &"wood", -12.0, randf_range(0.8, 1.08))


func _on_player_footstep(position: Vector3, surface: StringName, intensity: float) -> void:
	var stream_id := &"step_sand"
	var base_volume := -18.0
	match surface:
		&"wood":
			stream_id = &"step_wood"
			base_volume = -16.5
		&"stone":
			stream_id = &"step_stone"
			base_volume = -18.5
	var gain := linear_to_db(clampf(intensity, 0.35, 1.0))
	_play_layer(position, stream_id, base_volume + gain, randf_range(0.92, 1.08))


func _on_player_melee_swung(connected: bool, heavy: bool) -> void:
	var origin := _listener_position()
	_play_layer(origin, &"swing", -14.0 if heavy else -16.5, randf_range(0.88, 1.12))
	if connected:
		_play_layer(origin, &"slash", -9.0 if heavy else -11.5, randf_range(0.9, 1.08))
		_play_layer(origin, &"impact", -13.0, randf_range(0.92, 1.06))


func _on_player_blocked(parried: bool) -> void:
	_play_layer(_listener_position(), &"clang", -7.0 if parried else -11.0, 1.35 if parried else randf_range(0.8, 0.95))


func _on_player_damaged(amount: int, _attacker: Node) -> void:
	if amount <= 0:
		return
	_play_layer(_listener_position(), &"hurt", -10.0 + minf(float(amount) * 0.05, 3.0), randf_range(0.86, 1.05))


func _on_item_collected(_item_id: String, quantity: int) -> void:
	if quantity <= 0:
		return
	_play_ui(&"pickup")


func _on_gold_changed(amount: int) -> void:
	if amount == 0:
		return
	_play_ui(&"coin" if amount > 0 else &"ui_click")


func _on_fish_caught(_item_id: String, _display_name: String) -> void:
	_play_layer(_listener_position(), &"splash", -11.0, randf_range(0.9, 1.1))
	_play_ui(&"pickup")


func _on_fishing_state_changed(state: StringName) -> void:
	match state:
		&"waiting":
			await get_tree().create_timer(FishingActivity.CAST_LANDS).timeout
			_play_layer(_listener_position(), &"splash", -15.0, randf_range(1.05, 1.2))
		&"bite":
			_play_layer(_listener_position(), &"splash", -12.5, randf_range(0.85, 1.0))
		&"caught":
			_play_layer(_listener_position(), &"splash", -10.5, randf_range(0.9, 1.05))
		_:
			pass


func _on_dialogue_started(_npc_id: String) -> void:
	_play_ui(&"dialogue")


func _on_quest_completed(_quest_id: String) -> void:
	_play_ui(&"ui_confirm")
	_play_ui(&"coin")


func _on_island_discovered(_island_id: String) -> void:
	_play_ui(&"ui_confirm")


func _on_player_swim_changed(swimming: bool, position: Vector3) -> void:
	if swimming:
		_play_layer(position, &"splash", -8.5, randf_range(0.88, 1.05))
		_play_layer(position, &"swim_stroke", -12.0, randf_range(0.9, 1.1))
	else:
		_play_layer(position, &"splash", -11.0, randf_range(1.05, 1.2))
		_play_layer(position, &"step_sand", -15.0, randf_range(0.9, 1.05))


func _on_player_board_changed(aboard: bool, mode: StringName) -> void:
	var origin := _listener_position()
	if aboard:
		_play_layer(origin, &"board", -9.0, randf_range(0.92, 1.05))
		_play_layer(origin, &"wood", -12.0, randf_range(0.85, 1.05))
		_play_ui(&"ui_confirm")
		return
	match mode:
		&"pier", &"beach":
			_play_layer(origin, &"board", -10.5, randf_range(0.9, 1.08))
			_play_layer(origin, &"step_wood" if mode == &"pier" else &"step_sand", -14.0, 1.0)
		_:
			_play_layer(origin, &"splash", -9.0, randf_range(0.9, 1.1))
			_play_layer(origin, &"swim_stroke", -12.5, randf_range(0.95, 1.1))


func _on_player_gun_fired(position: Vector3, family: StringName) -> void:
	_play_gunshot(position, family)


func _on_enemy_gun_fired(position: Vector3, family: StringName) -> void:
	_play_gunshot(position, family)


func _on_gun_loading_heard(position: Vector3, step: StringName) -> void:
	match step:
		&"powder":
			_play_layer(position, &"step_sand", -17.0, randf_range(1.5, 1.7))
		&"rod":
			_play_layer(position, &"step_wood", -12.0, randf_range(1.6, 1.8))
			_play_layer(position, &"coin", -26.0, randf_range(0.6, 0.7))
		&"belt":
			_play_layer(position, &"step_sand", -15.0, randf_range(0.9, 1.05))
			_play_layer(position, &"step_wood", -18.0, randf_range(1.9, 2.1))


func _play_gunshot(position: Vector3, family: StringName) -> void:
	var body_vol := -7.0
	var crack_vol := -5.5
	var pitch := randf_range(0.94, 1.06)
	if family == &"rifle" or family == &"musket":
		body_vol = -5.0
		crack_vol = -3.5
		pitch = randf_range(0.82, 0.95)
	elif family == &"double":
		body_vol = -6.0
		crack_vol = -4.5
	_play_layer(position, &"gun_body", body_vol, pitch)
	_play_layer(position, &"gunshot", crack_vol, pitch * 1.05)
	_play_layer(position, &"crack", crack_vol - 4.0, pitch)


func _on_player_died() -> void:
	_play_layer(_listener_position(), &"death", -6.0, randf_range(0.85, 0.98))
	_play_layer(_listener_position(), &"hurt", -8.0, 0.8)


func _on_player_healed(amount: int) -> void:
	if amount <= 0:
		return
	_play_ui(&"heal")


func _on_player_respawned() -> void:
	_play_ui(&"heal")
	_play_ui(&"ui_confirm")


func _on_game_saved(_slot: int) -> void:
	_play_ui(&"ui_confirm")


func _on_game_loaded(_slot: int) -> void:
	_play_ui(&"ui_click")


func _on_ship_anchor_changed(anchored: bool, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	if anchored:
		_play_layer(origin, &"chain", -10.0, randf_range(0.9, 1.05))
		_play_layer(origin, &"anchor", -7.5, randf_range(0.88, 1.0))
		_play_layer(origin, &"splash", -12.0, randf_range(0.85, 1.0))
	else:
		_play_layer(origin, &"chain", -11.5, randf_range(1.05, 1.2))
		_play_layer(origin, &"wood", -13.0, randf_range(0.95, 1.1))


func _on_ship_sail_changed(sail: float, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	var volume := -14.0 + sail * 4.0
	_play_layer(origin, &"sail", volume, randf_range(0.9, 1.12))
	if sail >= 0.7:
		_play_layer(origin, &"wood", -15.0, randf_range(1.05, 1.2))


func _on_quest_accepted(_quest_id: String) -> void:
	_play_ui(&"ui_confirm")
	_play_ui(&"pickup")


func _on_memory_unlocked(_memory_id: StringName) -> void:
	_play_ui(&"heal")
	_play_ui(&"ui_confirm")


func _on_toast_requested(_title: String, _body: String) -> void:
	_play_ui(&"ui_click")


func _on_ship_repaired(_amount: int) -> void:
	# Full shipyard repairs; planked breaches use ship_breach_planked instead.
	_play_layer(_listener_position(), &"wood", -11.0, randf_range(0.9, 1.05))
	_play_ui(&"ui_confirm")


func _on_ship_breach_opened(new_breaches: int, _total: int, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	_play_layer(origin, &"wood", -6.0, randf_range(0.75, 0.92))
	_play_layer(origin, &"crack", -8.0, randf_range(0.85, 1.05))
	_play_layer(origin, &"debris", -10.0, randf_range(0.9, 1.1))
	if new_breaches >= 2:
		_play_layer(origin, &"impact", -9.0, 0.9)


func _on_ship_breach_planked(_remaining: int, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	_play_layer(origin, &"hammer", -9.0, randf_range(0.9, 1.1))
	_play_layer(origin, &"plank", -10.0, randf_range(0.92, 1.08))
	_play_layer(origin, &"wood", -13.0, randf_range(0.95, 1.05))


func _on_ship_bailed(flood_level: float, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	_play_layer(origin, &"bail", -10.5, randf_range(0.9, 1.15))
	_play_layer(origin, &"splash", -13.0, randf_range(1.0, 1.2))
	if flood_level <= 0.5:
		_play_ui(&"ui_confirm")


func _on_reputation_changed(_faction_id: String, _new_value: int) -> void:
	_play_ui(&"ui_click")


func _listener_position() -> Vector3:
	if is_instance_valid(GameState.player_ref) and GameState.player_ref is Node3D:
		return (GameState.player_ref as Node3D).global_position
	if is_instance_valid(GameState.ship_ref) and GameState.ship_ref is Node3D:
		return (GameState.ship_ref as Node3D).global_position
	return Vector3.ZERO


func _play_layer(position: Vector3, stream_id: StringName, volume_db: float, pitch: float) -> void:
	if not enabled or not _streams.has(stream_id) or get_tree() == null or get_tree().current_scene == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = _streams[stream_id] as AudioStream
	player.bus = TRANSIENT_BUS
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = 95.0
	player.unit_size = 10.0
	get_tree().current_scene.add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()


func _build_stream(frequency: float, duration: float, decay: float, amplitude: float, attack: float = 0.004, lowpass_hz: float = 0.0) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var count := maxi(int(duration * float(stream.mix_rate)), 1)
	var data := PackedByteArray()
	data.resize(count * 2)
	var alpha := 1.0 - exp(-TAU * lowpass_hz / float(stream.mix_rate)) if lowpass_hz > 0.0 else 1.0
	var filtered := 0.0
	for index in count:
		var t := float(index) / float(stream.mix_rate)
		var envelope := exp(-t * decay) * minf(t / maxf(attack, 0.0005), 1.0)
		var raw := sin(t * TAU * frequency + sin(t * 31.0) * 1.8) * envelope * amplitude
		filtered += alpha * (raw - filtered)
		data.encode_s16(index * 2, int(clampf(filtered * 26000.0, -32767.0, 32767.0)))
	stream.data = data
	return stream


func _build_noise_stream(duration: float, decay: float, amplitude: float, attack: float = 0.002, lowpass_hz: float = 0.0) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var count := maxi(int(duration * float(stream.mix_rate)), 1)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90421 + int(duration * 1000.0)
	var alpha := 1.0 - exp(-TAU * lowpass_hz / float(stream.mix_rate)) if lowpass_hz > 0.0 else 1.0
	var filtered := 0.0
	for index in count:
		var t := float(index) / float(stream.mix_rate)
		var envelope := exp(-t * decay) * minf(t / maxf(attack, 0.0005), 1.0)
		var raw := rng.randf_range(-1.0, 1.0) * envelope * amplitude
		filtered += alpha * (raw - filtered)
		data.encode_s16(index * 2, int(clampf(filtered * 26000.0, -32767.0, 32767.0)))
	stream.data = data
	return stream


func _make_loop_player(stream: AudioStreamWAV, node_name: String, volume: float) -> AudioStreamPlayer:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = stream.data.size() / 2
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = AMBIENT_BUS
	player.volume_db = volume
	add_child(player)
	player.play()
	return player
