class_name DayNight
extends Node3D

@export var cycle_duration: float = 600.0
@export var sun_path: NodePath

@export var dawn_color: Color = Color(1, 0.8, 0.5)
@export var day_color: Color = Color(1, 1, 1)
@export var dusk_color: Color = Color(1, 0.6, 0.3)
@export var night_color: Color = Color(0.1, 0.1, 0.2)
@export var moon_color: Color = Color(0.55, 0.7, 1.0)

@onready var sun: DirectionalLight3D = get_node_or_null(sun_path) as DirectionalLight3D

# Start at the same warm 45-degree key light used by the original art pass.
# Midday (0.5) points the light straight down and turns it pure white, which
# flattens the Synty palette and clips pale sand/roof values.
var time_of_day: float = 0.375
var completed_cycles: int = 0


func _ready() -> void:
	# Crew pay, injuries and cooldowns count from the day the game was saved on.
	if GameState.world_time > 0.0:
		completed_cycles = int(GameState.world_time)
		time_of_day = fposmod(GameState.world_time, 1.0)


func _process(delta: float) -> void:
	advance_time(delta)
	GameState.world_time = completed_cycles + time_of_day

	if is_instance_valid(sun):
		# DirectionalLight3D emits along local -Z. Negative daylight pitch sends
		# that vector toward the terrain; the old positive sign lit from below and
		# left the entire archipelago on cold ambient light.
		sun.rotation.x = get_light_pitch(time_of_day)
		sun.light_color = _get_sun_color()

	Events.world_time_changed.emit(get_time_hour(), get_time_minute())


func advance_time(delta: float) -> void:
	if cycle_duration <= 0.0:
		return
	time_of_day += delta / cycle_duration
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		completed_cycles += 1


static func get_sun_pitch(day_fraction: float) -> float:
	return PI / 2.0 - day_fraction * TAU


## Height of the sun: 1 straight up, 0 on the horizon, below 0 at night.
static func get_sun_height(day_fraction: float) -> float:
	return -sin(get_sun_pitch(day_fraction))


## The one sky light is the sun by day and the moon, straight across from it, by
## night. AtmosphereDirector dims it to nothing where the two change over.
static func get_light_pitch(day_fraction: float) -> float:
	var pitch := get_sun_pitch(day_fraction)
	return pitch if get_sun_height(day_fraction) >= 0.0 else pitch + PI


func _get_sun_color() -> Color:
	if get_sun_height(time_of_day) < 0.0:
		return moon_color
	if time_of_day < 0.25:
		return night_color.lerp(dawn_color, time_of_day / 0.25)
	elif time_of_day < 0.5:
		return dawn_color.lerp(day_color, (time_of_day - 0.25) / 0.25)
	elif time_of_day < 0.75:
		return day_color.lerp(dusk_color, (time_of_day - 0.5) / 0.25)
	else:
		return dusk_color.lerp(night_color, (time_of_day - 0.75) / 0.25)


func get_time_hour() -> int:
	return int(time_of_day * 24.0)


func get_time_minute() -> int:
	return int(fmod(time_of_day * 24.0 * 60.0, 60.0))
