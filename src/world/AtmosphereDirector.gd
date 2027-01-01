class_name AtmosphereDirector
extends Node

## Final rendering-grade pass: continuously grades exposure, saturation,
## ambient light, sky colors, and distance fog from time-of-day + weather.

const SKY_SHADER := preload("res://src/world/sky_unfogged_radiance.gdshader")
const STORM_EASE := 0.06 # share of a full storm per second
const SWIMMER_REACH := 1.5 # metres around the swimming captain without shore foam
const SUN_ENERGY := 1.05
const MOON_ENERGY := 0.48
## The moon's disc is drawn brighter than the light it gives.
const MOON_DISC := 3.4
const CLOUD_AT_SUNSET := Color(1.0, 0.5, 0.36)

var world: WorldGame
var environment: Environment
var world_environment: WorldEnvironment
var _sky_material: ProceduralSkyMaterial
var _storm: float = 0.0
var _cloud_material: StandardMaterial3D = preload("res://Assets/PolygonPirates/Materials/FX/Cloud_mat.tres")


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	world_environment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if is_instance_valid(world_environment):
		environment = world_environment.environment
	if environment == null:
		return
	environment.adjustment_enabled = true
	if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		_sky_material = environment.sky.sky_material as ProceduralSkyMaterial
		# Same uniform names as the built-in shader, so the material's properties still apply.
		RenderingServer.material_set_shader(_sky_material.get_rid(), SKY_SHADER.get_rid())
	_apply_grade(0.0, true)


func _process(delta: float) -> void:
	_apply_grade(delta, false)


func get_exposure() -> float:
	return environment.tonemap_exposure if environment != null else 1.0


func get_fog_density() -> float:
	return environment.fog_density if environment != null else 0.0


func restore_surface_grade() -> void:
	# Update only the values overridden underwater. Preserve storm easing.
	_apply_grade(0.0, false, true)


func _apply_grade(delta: float, immediate: bool, restore_surface := false) -> void:
	if environment == null or not is_instance_valid(world):
		return
	var day_fraction := world.day_night.time_of_day if is_instance_valid(world.day_night) else 0.45
	var daylight := clampf(sin(day_fraction * TAU - PI * 0.5) * 0.5 + 0.5, 0.0, 1.0)
	var weather := world.get_node_or_null("Weather") as Weather
	var weather_type := weather.current_weather if is_instance_valid(weather) else Weather.WeatherType.CLEAR
	var storm := 1.0 if weather_type == Weather.WeatherType.STORM else (0.55 if weather_type == Weather.WeatherType.RAIN else (0.25 if weather_type == Weather.WeatherType.CLOUDY else 0.0))
	_storm = storm if immediate else move_toward(_storm, storm, STORM_EASE * delta)
	var underwater := is_instance_valid(world.player) and world.player.is_swimming
	# A storm already darkens the sea, clouds and key light. Preserve deck detail.
	var target_exposure := lerpf(1.0, 1.07, daylight) + storm * lerpf(-0.12, 0.53, daylight) + (0.1 if underwater else 0.0)
	var target_saturation := lerpf(0.9, 1.08, daylight) - storm * 0.12
	var target_contrast := 1.04 + storm * 0.04
	var target_fog := lerpf(0.0014, 0.00055, daylight) + storm * 0.0022
	var blend := 1.0 if immediate else clampf(delta * 0.42, 0.0, 1.0)
	var surface_blend := 1.0 if restore_surface else blend
	var view := world.get_node_or_null("UnderwaterView") as UnderwaterView
	var submerged := is_instance_valid(view) and view.is_underwater_active()
	if not submerged:
		environment.tonemap_exposure = lerpf(environment.tonemap_exposure, target_exposure, surface_blend)
	environment.adjustment_saturation = lerpf(environment.adjustment_saturation, target_saturation, blend)
	environment.adjustment_contrast = lerpf(environment.adjustment_contrast, target_contrast, blend)
	environment.adjustment_brightness = lerpf(environment.adjustment_brightness, 0.97 + daylight * 0.05, blend)
	if not submerged:
		environment.fog_density = lerpf(environment.fog_density, target_fog, surface_blend)
		environment.fog_aerial_perspective = lerpf(environment.fog_aerial_perspective, 0.48 + storm * 0.24, surface_blend)
	environment.fog_light_energy = lerpf(environment.fog_light_energy, 0.22 + daylight * 0.35, blend)
	# At low sun angles the pier buildings block the key light before the
	# night fill comes on. Bridge dawn and dusk without washing out noon.
	var shade := smoothstep(0.28, 0.50, daylight) * (1.0 - smoothstep(0.64, 0.82, daylight))
	var energy := 0.28 + daylight * 0.38 - storm * 0.08 + (0.08 if underwater else 0.0)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, lerpf(energy, 0.98, shade), blend)
	var fill := 0.5 * (1.0 - smoothstep(0.1, 0.5, daylight)) + 0.25 * storm
	fill = lerpf(fill, 0.58, shade)
	environment.ambient_light_sky_contribution = lerpf(environment.ambient_light_sky_contribution, 1.0 - fill, blend)
	var night_top := Color(0.035, 0.07, 0.17)
	var night_horizon := Color(0.09, 0.155, 0.29)
	var day_top := Color(0.035, 0.23, 0.58)
	var storm_top := Color(0.045, 0.065, 0.1).lerp(Color(0.16, 0.2, 0.23), daylight)
	var sunset := Color(0.76, 0.28, 0.12)
	var horizon := night_horizon.lerp(Color(0.48, 0.76, 0.94), daylight)
	var twilight := 1.0 - clampf(absf(day_fraction - 0.25) * 10.0, 0.0, 1.0)
	twilight = maxf(twilight, 1.0 - clampf(absf(day_fraction - 0.75) * 10.0, 0.0, 1.0))
	horizon = horizon.lerp(sunset, twilight * 0.58)
	if storm > 0.0:
		horizon = horizon.lerp(storm_top.lightened(0.12), storm)
	if is_instance_valid(_sky_material):
		_sky_material.sky_top_color = _sky_material.sky_top_color.lerp(night_top.lerp(day_top, daylight).lerp(storm_top, storm), blend)
		_sky_material.sky_horizon_color = _sky_material.sky_horizon_color.lerp(horizon, blend)
		_sky_material.ground_horizon_color = _sky_material.sky_horizon_color
		if not submerged:
			environment.fog_light_color = environment.fog_light_color.lerp(horizon, surface_blend)
	var sun := world.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if is_instance_valid(sun):
		sun.light_energy = get_sky_light_energy(day_fraction, _storm)
		sun.shadow_blur = lerpf(sun.shadow_blur, 2.2 + storm * 2.5, blend)
	# The clouds shine by themselves, so they have to be turned down after dark.
	_cloud_material.emission_energy_multiplier = lerpf(0.06, 1.0, smoothstep(0.35, 0.9, daylight)) * (1.0 - _storm * 0.6)
	_cloud_material.emission = Color.WHITE.lerp(CLOUD_AT_SUNSET, twilight * (1.0 - _storm))
	if is_instance_valid(world.ocean):
		world.ocean.water_material.set_shader_parameter(&"storm", _storm)
		world.ocean.water_material.set_shader_parameter(&"daylight", daylight)
		var at := world.player.global_position if underwater else Vector3.ZERO
		world.ocean.water_material.set_shader_parameter(
			&"swimmer", Vector4(at.x, at.y, at.z, SWIMMER_REACH if underwater else 0.0))
	if is_instance_valid(_sky_material):
		var is_moon := DayNight.get_sun_height(day_fraction) < 0.0
		RenderingServer.material_set_param(_sky_material.get_rid(), &"disc_brightness", MOON_DISC if is_moon else 1.0)


## Never below zero, and nothing at all while the sun and moon change places.
static func get_sky_light_energy(day_fraction: float, storm: float) -> float:
	var height := DayNight.get_sun_height(day_fraction)
	var risen := smoothstep(0.0, 0.08, absf(height))
	if height < 0.0:
		return MOON_ENERGY * risen * (1.0 - storm * 0.55)
	var daylight := height * 0.5 + 0.5
	return maxf(0.14 + daylight * SUN_ENERGY - storm * 0.5, 0.0) * risen
