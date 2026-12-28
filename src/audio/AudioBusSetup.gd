class_name AudioBusSetup
extends RefCounted

## Creates the game's audio buses at boot. project.godot and bus-layout
## resources are owned by the settings workstream, so buses are added via
## AudioServer here instead. Idempotent: safe to call from multiple autoloads.

const GAME_BUSES: Array[StringName] = [&"Music", &"SFX", &"Ambient", &"UI"]
## Tunes played here sound far off and hollow. It feeds Music, so the music
## volume setting still counts.
const NIGHT_BUS := &"MusicNight"


static func ensure_buses() -> void:
	for bus_name in GAME_BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
	if AudioServer.get_bus_index(NIGHT_BUS) < 0:
		_add_night_bus()
	# A full broadside is far louder than one gun; without this it distorts.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


static func _add_night_bus() -> void:
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, NIGHT_BUS)
	AudioServer.set_bus_send(idx, &"Music")
	var dull := AudioEffectLowPassFilter.new()
	dull.cutoff_hz = 2200.0
	AudioServer.add_bus_effect(idx, dull)
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.95
	hall.damping = 0.35
	hall.wet = 0.4
	hall.dry = 0.75
	AudioServer.add_bus_effect(idx, hall)
