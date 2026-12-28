class_name Weather
extends Node3D

@export var wind_strength: float = 1.0
@export var wind_direction: Vector3 = Vector3(1, 0, 0)

enum WeatherType { CLEAR, CLOUDY, RAIN, STORM }

var current_weather: WeatherType = WeatherType.CLEAR

@export var rain_particles: GPUParticles3D

## Grass sway eases toward wind_strength so the 30 s weather steps never pop the carpet.
const GRASS_WIND_EASE := 0.25 # strength units per second
var grass_wind_strength: float = 1.0
var wind_phase := 0.0
var _save_in := 1.0


func _ready() -> void:
	add_to_group("weather")
	wind_phase = float(GameState.story_state.get_flag(&"wind_phase", 0.0))
	_setup_rain()
	weather_loop()


func weather_loop() -> void:
	var timer := Timer.new()
	timer.one_shot = false
	timer.wait_time = 30.0
	timer.timeout.connect(_on_weather_timer)
	add_child(timer)
	timer.start()


## The weather builds up and clears one step at a time, never from calm to storm.
func _on_weather_timer() -> void:
	var step := 1 if randi() % 2 == 0 else -1
	set_weather(clampi(current_weather + step, WeatherType.CLEAR, WeatherType.STORM) as WeatherType)


func set_weather(type: WeatherType) -> void:
	current_weather = type
	match current_weather:
		WeatherType.CLEAR:
			wind_strength = 0.75
		WeatherType.CLOUDY:
			wind_strength = 1.0
		WeatherType.RAIN:
			wind_strength = 1.2
		WeatherType.STORM:
			wind_strength = 1.65
	if is_instance_valid(rain_particles):
		rain_particles.emitting = current_weather in [WeatherType.RAIN, WeatherType.STORM]
		rain_particles.amount_ratio = 1.0 if current_weather == WeatherType.STORM else 0.55
	Events.weather_changed.emit(WeatherType.keys()[type])


func _process(delta: float) -> void:
	wind_phase = fposmod(wind_phase + delta * 0.014, TAU)
	wind_direction = Vector3.RIGHT.rotated(Vector3.UP, sin(wind_phase) * 0.48 + sin(3.0 * wind_phase) * 0.09)
	_save_in -= delta
	if _save_in <= 0:
		_save_in = 1.0
		GameState.story_state.set_flag(&"wind_phase", wind_phase)
	_publish_grass_wind(delta)
	if not is_instance_valid(rain_particles):
		return
	var anchor = GameState.player_ref
	if is_instance_valid(GameState.ship_ref) and GameState.ship_ref.get("is_player_controlled") == true:
		anchor = GameState.ship_ref
	if is_instance_valid(anchor) and anchor is Node3D:
		rain_particles.global_position = (anchor as Node3D).global_position + Vector3(0.0, 16.0, 0.0)


func _setup_rain() -> void:
	if is_instance_valid(rain_particles):
		return
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "WeatherRain"
	rain_particles.amount = 1800
	rain_particles.lifetime = 1.25
	rain_particles.visibility_aabb = AABB(Vector3(-34, -25, -34), Vector3(68, 40, 68))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(28.0, 1.0, 28.0)
	process.direction = Vector3(0.12, -1.0, 0.05)
	process.spread = 4.0
	process.initial_velocity_min = 22.0
	process.initial_velocity_max = 31.0
	process.gravity = Vector3(0.0, -8.0, 0.0)
	process.color = Color(0.68, 0.82, 0.95, 0.5)
	rain_particles.process_material = process
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018, 0.7, 0.018)
	rain_particles.draw_pass_1 = drop
	rain_particles.emitting = false
	add_child(rain_particles)


func get_wind_vector() -> Vector3:
	return wind_direction * wind_strength


func get_wind_direction() -> Vector3:
	if wind_direction.length_squared() < 0.0001:
		return Vector3.RIGHT
	return wind_direction.normalized()


func get_wind_strength() -> float:
	return wind_strength


## Feeds grass_sway.gdshader's globals: eased wind vector and the player's feet.
func _publish_grass_wind(delta: float) -> void:
	grass_wind_strength = move_toward(grass_wind_strength, wind_strength, GRASS_WIND_EASE * delta)
	var direction := get_wind_direction()
	RenderingServer.global_shader_parameter_set(&"grass_wind", Vector2(direction.x, direction.z) * grass_wind_strength)
	var player = GameState.player_ref
	if is_instance_valid(player) and player is Node3D:
		RenderingServer.global_shader_parameter_set(&"grass_pusher", (player as Node3D).global_position)
