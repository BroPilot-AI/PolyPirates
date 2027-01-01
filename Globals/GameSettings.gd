extends Node

## Persistent player options. Lives outside campaign saves so sensitivity and
## audio preferences survive New Game.

const CONFIG_PATH := "user://polypirates_settings.cfg"

var mouse_sensitivity: float = 0.002
var look_sensitivity: float = 1.0
var invert_y: bool = false
var camera_shake: bool = true
var master_volume: float = 1.0
var music_volume: float = 0.85
var sfx_volume: float = 1.0
var show_subtitles: bool = true


func _ready() -> void:
	load_settings()
	apply_audio()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return
	mouse_sensitivity = float(config.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	look_sensitivity = float(config.get_value("controls", "look_sensitivity", look_sensitivity))
	invert_y = bool(config.get_value("controls", "invert_y", invert_y))
	camera_shake = bool(config.get_value("controls", "camera_shake", true))
	master_volume = float(config.get_value("audio", "master_volume", master_volume))
	music_volume = float(config.get_value("audio", "music_volume", music_volume))
	sfx_volume = float(config.get_value("audio", "sfx_volume", sfx_volume))
	show_subtitles = bool(config.get_value("ui", "show_subtitles", show_subtitles))


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("controls", "look_sensitivity", look_sensitivity)
	config.set_value("controls", "invert_y", invert_y)
	config.set_value("controls", "camera_shake", camera_shake)
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("ui", "show_subtitles", show_subtitles)
	config.save(CONFIG_PATH)
	apply_audio()


func apply_audio() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(clampf(master_volume, 0.0, 1.0)))
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(clampf(music_volume, 0.0, 1.0)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(clampf(sfx_volume, 0.0, 1.0)))


func get_effective_mouse_sensitivity() -> float:
	return mouse_sensitivity * look_sensitivity


static func linear_to_db_safe(linear: float) -> float:
	return linear_to_db(clampf(linear, 0.0001, 1.0))
