class_name AudioBusSetup
extends RefCounted

## Creates the game's audio buses at boot. project.godot and bus-layout
## resources are owned by the settings workstream, so buses are added via
## AudioServer here instead. Idempotent: safe to call from multiple autoloads.

const GAME_BUSES: Array[StringName] = [&"Music", &"SFX", &"Ambient", &"UI"]


static func ensure_buses() -> void:
	for bus_name in GAME_BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
