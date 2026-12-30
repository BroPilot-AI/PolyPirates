extends Node

## Plays the recorded effects in Assets/sfx. Big moments layer several of them
## (body + crack + debris).
## Transients route to SFX, ambient beds to Ambient, menu ticks to UI so the
## settings sliders control each family independently.

const AudioBuses := preload("res://src/audio/AudioBusSetup.gd")

const TRANSIENT_BUS := &"SFX"
const AMBIENT_BUS := &"Ambient"
const UI_BUS := &"UI"
const SFX_PATH := "res://Assets/sfx/%s.%s"
## How many takes each sound has: Assets/sfx/<name>_1.wav and so on.
const TAKES := {
	&"boom": 4, &"crack": 4, &"impact": 1, &"debris": 5, &"wood": 4, &"creak": 4,
	&"step_sand": 5, &"step_wood": 5, &"step_stone": 5, &"splash": 4, &"swim_stroke": 4,
	&"swing": 6, &"slash": 8, &"hit": 4, &"clang": 10, &"draw": 2, &"dig": 4, &"chest": 1, &"book": 3, &"hurt": 5, &"death": 3, &"heal": 1,
	&"gunshot": 3, &"load_powder": 1, &"load_rod": 2, &"load_belt": 2,
	&"board": 2, &"anchor": 1, &"chain": 3, &"sail": 3, &"plank": 3, &"hammer": 4, &"bail": 3,
	&"coin": 3, &"pickup": 2, &"dialogue": 2, &"ui_click": 4, &"ui_confirm": 1,
}
## Guns, blasts and breaking hulls carry across the water; the rest stays close.
const CARRIES: Array[StringName] = [&"boom", &"crack", &"impact", &"debris", &"wood", &"gunshot"]
const NEAR_REACH := 10.0
const NEAR_LIMIT := 95.0
const FAR_REACH := 28.0
const FAR_LIMIT := 220.0
const HURT_VOICE_CHANCE := 0.55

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
	for id: StringName in TAKES:
		_streams[id] = _load_takes(id)
	_sea_loop = _make_loop_player("SeaWash", "loop_sea", -17.0)
	_wind_loop = _make_loop_player("WindLayer", "loop_wind", -30.0)
	_rain_loop = _make_loop_player("RainLayer", "loop_rain", -60.0)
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
	if not Events.enemy_blade_swung.is_connected(_on_enemy_blade_swung):
		Events.enemy_blade_swung.connect(_on_enemy_blade_swung)
	if not Events.blades_met.is_connected(_on_blades_met):
		Events.blades_met.connect(_on_blades_met)
	if not Events.enemy_damaged.is_connected(_on_enemy_damaged):
		Events.enemy_damaged.connect(_on_enemy_damaged)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)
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
	var wind_target := lerpf(-34.0, -12.0, clampf(wind_strength / 1.8, 0.0, 1.0))
	var rain_target := lerpf(-60.0, -8.0, rain_strength)
	_wind_loop.volume_db = move_toward(_wind_loop.volume_db, wind_target, delta * 8.0)
	_rain_loop.volume_db = move_toward(_rain_loop.volume_db, rain_target, delta * 12.0)
	_sea_loop.volume_db = move_toward(_sea_loop.volume_db, -11.0 if is_instance_valid(GameState.ship_ref) else -17.0, delta * 5.0)


func play_explosion(position: Vector3, strength: float = 1.0) -> void:
	_play_layer(position, &"boom", -2.0 + linear_to_db(clampf(strength, 0.25, 1.5)), randf_range(0.86, 0.98))
	_play_layer(position, &"crack", -3.0, randf_range(0.82, 1.12))
	_play_layer(position, &"debris", -8.0, randf_range(0.9, 1.08))


func play_rig_break(position: Vector3, stage: int = 2) -> void:
	_play_layer(position, &"wood", -5.0 + float(stage), randf_range(0.72, 0.94))
	_play_layer(position, &"debris", -11.0, randf_range(0.72, 0.9))


func get_sound(id: StringName) -> AudioStream:
	return _streams[id] as AudioStream


func play_ui_click() -> void:
	_play_ui(&"ui_click")


func play_ui_confirm() -> void:
	_play_ui(&"ui_confirm")


func play_page_turn() -> void:
	_play_ui(&"book")


func play_effect(id: StringName, position: Vector3, volume_db: float, pitch: float = 1.0) -> void:
	_play_layer(position, id, volume_db, pitch * randf_range(0.94, 1.06))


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
	player.volume_db = -11.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _on_cannon_fired(ship: Node, _index: int) -> void:
	# Gains carry the weight of a single emission per shot — cannon_fired must
	# never be re-emitted per gun elsewhere.
	if ship is Node3D:
		_play_layer((ship as Node3D).global_position, &"boom", -1.0, randf_range(0.92, 1.04))
		_play_layer((ship as Node3D).global_position, &"crack", -2.0, randf_range(0.96, 1.08))


func _on_projectile_impact(position: Vector3, damage: int) -> void:
	_play_layer(position, &"impact", -8.0 + minf(float(damage) * 0.04, 4.0), randf_range(0.9, 1.08))
	_play_layer(position, &"debris", -14.0, randf_range(0.82, 1.18))


func _on_ship_damaged(amount: int, _attacker: Node, ship: Node) -> void:
	# Positional wood crack at the hull that was actually hit; 3D attenuation
	# keeps distant battles quiet.
	if amount < 18 or not is_instance_valid(ship) or not ship is Node3D:
		return
	_play_layer((ship as Node3D).global_position, &"wood", -6.0, randf_range(0.8, 1.08))


func _on_player_footstep(position: Vector3, surface: StringName, intensity: float) -> void:
	var stream_id := &"step_sand"
	var base_volume := -16.0
	match surface:
		&"wood":
			stream_id = &"step_wood"
			base_volume = -14.5
		&"stone":
			stream_id = &"step_stone"
			base_volume = -9.5
	var gain := linear_to_db(clampf(intensity, 0.35, 1.0))
	_play_layer(position, stream_id, base_volume + gain, randf_range(0.92, 1.08))


func _on_player_melee_swung(connected: bool, heavy: bool) -> void:
	var origin := _listener_position()
	_play_layer(origin, &"swing", -11.0 if heavy else -13.5, randf_range(0.88, 1.12))
	if connected:
		_play_layer(origin, &"slash", -9.0 if heavy else -11.5, randf_range(0.9, 1.08))
		_play_layer(origin, &"hit", -11.0, randf_range(0.92, 1.06))


func _on_player_blocked(parried: bool) -> void:
	_play_layer(_listener_position(), &"clang", -2.0 if parried else -6.0, 1.15 if parried else randf_range(0.8, 0.95))


func play_blade_handled() -> void:
	_play_layer(_listener_position(), &"draw", -12.0, randf_range(0.95, 1.05))


func _on_enemy_blade_swung(position: Vector3) -> void:
	_play_layer(position, &"swing", -10.0, randf_range(0.8, 1.0))


func _on_blades_met(position: Vector3) -> void:
	_play_layer(position, &"clang", -9.0, randf_range(0.88, 1.08))


## The kraken and the practice dummy are no CharacterBody3D: they take a blow without a voice.
func _on_enemy_damaged(enemy: Node, amount: int) -> void:
	if amount > 0 and enemy is CharacterBody3D and randf() < HURT_VOICE_CHANCE:
		_play_layer((enemy as Node3D).global_position + Vector3.UP * 1.5, &"hurt", -13.0, randf_range(0.8, 1.0))


func _on_enemy_killed(enemy: Node, _killer: Node) -> void:
	if enemy is CharacterBody3D:
		_play_layer((enemy as Node3D).global_position + Vector3.UP * 1.2, &"death", -10.0, randf_range(0.82, 1.02))


func _on_player_damaged(amount: int, _attacker: Node) -> void:
	if amount <= 0:
		return
	_play_layer(_listener_position(), &"hurt", -11.0 + minf(float(amount) * 0.05, 3.0), randf_range(0.86, 1.05))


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
		_play_layer(origin, &"creak", -14.0, randf_range(0.85, 1.05))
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
			_play_layer(position, &"load_powder", -8.0, randf_range(0.95, 1.05))
		&"rod":
			_play_layer(position, &"load_rod", -9.0, randf_range(0.95, 1.05))
		&"belt":
			_play_layer(position, &"load_belt", -6.0, randf_range(0.95, 1.05))


func _play_gunshot(position: Vector3, family: StringName) -> void:
	var volume := -10.5
	var pitch := randf_range(0.94, 1.06)
	if family == &"rifle" or family == &"musket":
		volume = -8.5
		pitch = randf_range(0.82, 0.95)
	elif family == &"double":
		volume = -9.5
	_play_layer(position, &"gunshot", volume, pitch)


func _on_player_died() -> void:
	_play_layer(_listener_position(), &"death", -6.0, randf_range(0.9, 1.0))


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
		_play_layer(origin, &"creak", -13.0, randf_range(0.95, 1.1))


func _on_ship_sail_changed(sail: float, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	var volume := -14.0 + sail * 4.0
	_play_layer(origin, &"sail", volume, randf_range(0.9, 1.12))
	if sail >= 0.7:
		_play_layer(origin, &"creak", -15.0, randf_range(1.0, 1.1))


func _on_quest_accepted(_quest_id: String) -> void:
	_play_ui(&"ui_confirm")
	_play_ui(&"pickup")


func _on_memory_unlocked(_memory_id: StringName) -> void:
	_play_ui(&"dialogue")
	_play_ui(&"ui_confirm")


func _on_toast_requested(_title: String, _body: String) -> void:
	_play_ui(&"ui_click")


func _on_ship_repaired(_amount: int) -> void:
	# Full shipyard repairs; planked breaches use ship_breach_planked instead.
	_play_layer(_listener_position(), &"hammer", -5.0, randf_range(0.9, 1.05))
	_play_ui(&"ui_confirm")


func _on_ship_breach_opened(new_breaches: int, _total: int, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	_play_layer(origin, &"wood", -6.0, randf_range(0.75, 0.92))
	_play_layer(origin, &"debris", -10.0, randf_range(0.9, 1.1))
	if new_breaches >= 2:
		_play_layer(origin, &"impact", -9.0, 0.9)


func _on_ship_breach_planked(_remaining: int, ship: Node) -> void:
	var origin := (ship as Node3D).global_position if ship is Node3D else _listener_position()
	_play_layer(origin, &"hammer", -4.0, randf_range(0.9, 1.1))
	_play_layer(origin, &"plank", -5.0, randf_range(0.92, 1.08))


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
	var carries := stream_id in CARRIES
	player.max_distance = FAR_LIMIT if carries else NEAR_LIMIT
	player.unit_size = FAR_REACH if carries else NEAR_REACH
	get_tree().current_scene.add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()


func _load_takes(id: StringName) -> AudioStream:
	if TAKES[id] == 1:
		return load(SFX_PATH % ["%s_1" % id, "wav"])
	var takes := AudioStreamRandomizer.new()
	for take in TAKES[id]:
		takes.add_stream(take, load(SFX_PATH % ["%s_%d" % [id, take + 1], "wav"]))
	return takes


func _make_loop_player(node_name: String, file: String, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = load(SFX_PATH % [file, "ogg"])
	player.bus = AMBIENT_BUS
	player.volume_db = volume
	add_child(player)
	player.play()
	return player
