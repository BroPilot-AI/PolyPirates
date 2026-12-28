extends Node

## Steam-style settings: display, per-bus audio, and key rebinds. Persists to
## user://settings.cfg. Look sensitivity and invert-Y stay owned by
## GameSettings (the camera polls it live); this service just delegates those.
##
## _ready() always loads the saved config but only APPLIES it (DisplayServer /
## AudioServer / InputMap writes) when not running headless, so a
## player's real user://settings.cfg can never bleed into a headless run.

var config_path: String = "user://settings.cfg"

const FPS_CAPS: Array[int] = [0, 30, 60, 120, 144]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1152, 648),
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

var _fullscreen: bool = false
var _resolution: Vector2i = Vector2i(1152, 648)
var _resolution_pending: bool = false   # chosen in fullscreen, not applied to the window yet
var _vsync: bool = true
var _fps_cap: int = 0
var _bus_volumes: Dictionary = {"Master": 1.0}
var _overrides: Dictionary = {}   # StringName -> {"kind": "key"|"mouse"|"none", "code": int}
var _pad_overrides: Dictionary = {}   # Separate so legacy [input] keeps its meaning.

signal fullscreen_changed(on: bool)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	if not is_headless():
		apply_all()


## F11 and Alt+Enter are handled here, before _unhandled_input, so the Enter in it never
## advances a dialogue and the saved setting stays true to the window.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not (key.keycode == KEY_F11 or key.alt_pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		return
	get_viewport().set_input_as_handled()
	if key.pressed and not key.echo:
		set_fullscreen(not _fullscreen)


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


# --- persistence ---

func load_settings() -> void:
	# GameSettings (earlier autoload) already loaded the legacy volume store.
	# Seed from it so a returning player's saved volumes survive the first boot
	# of this newer store instead of being reset by hardcoded defaults.
	_bus_volumes = {
		"Master": GameSettings.master_volume,
		"Music": GameSettings.music_volume,
		"SFX": GameSettings.sfx_volume,
	}
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return
	_fullscreen = bool(config.get_value("display", "fullscreen", _fullscreen))
	_resolution = Vector2i(
		int(config.get_value("display", "resolution_x", _resolution.x)),
		int(config.get_value("display", "resolution_y", _resolution.y))
	)
	_vsync = bool(config.get_value("display", "vsync", _vsync))
	_fps_cap = int(config.get_value("display", "fps_cap", _fps_cap))
	if config.has_section("audio"):
		for key in config.get_section_keys("audio"):
			_bus_volumes[key] = float(config.get_value("audio", key))
	_overrides.clear()
	_pad_overrides.clear()
	if config.has_section("input"):
		for key in config.get_section_keys("input"):
			_overrides[StringName(key)] = config.get_value("input", key)
	if config.has_section("gamepad"):
		for key in config.get_section_keys("gamepad"):
			_pad_overrides[StringName(key)] = config.get_value("gamepad", key)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", _fullscreen)
	config.set_value("display", "resolution_x", _resolution.x)
	config.set_value("display", "resolution_y", _resolution.y)
	config.set_value("display", "vsync", _vsync)
	config.set_value("display", "fps_cap", _fps_cap)
	for bus_name in _bus_volumes:
		config.set_value("audio", String(bus_name), _bus_volumes[bus_name])
	for action in _overrides:
		config.set_value("input", String(action), _overrides[action])
	for action in _pad_overrides:
		config.set_value("gamepad", String(action), _pad_overrides[action])
	config.save(config_path)


func apply_all() -> void:
	_apply_display()
	_apply_audio()
	_apply_input_overrides()


# --- display ---

func is_fullscreen() -> bool:
	return _fullscreen


func set_fullscreen(on: bool) -> void:
	_fullscreen = on
	save_settings()
	if not is_headless():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
		if not on and _resolution_pending:
			_apply_window_size()
	fullscreen_changed.emit(on)


func get_resolution() -> Vector2i:
	return _resolution


func set_resolution(size: Vector2i) -> void:
	_resolution = size
	save_settings()
	_resolution_pending = _fullscreen
	if not is_headless() and not _fullscreen:
		_apply_window_size()


func _apply_window_size() -> void:
	_resolution_pending = false
	DisplayServer.window_set_size(_resolution)
	var title_bar := DisplayServer.window_get_position().y - DisplayServer.window_get_position_with_decorations().y
	DisplayServer.window_set_position(_window_position(DisplayServer.screen_get_usable_rect(), _resolution, title_bar))


# The engine positions the area below the title bar, so leave room for the bar.
func _window_position(area: Rect2i, size: Vector2i, title_bar: int) -> Vector2i:
	var corner := area.position + (area.size - size) / 2
	return Vector2i(corner.x, maxi(corner.y, area.position.y + title_bar))


func get_resolution_options() -> Array[Vector2i]:
	if is_headless():
		return RESOLUTIONS.duplicate()
	var screen_size := DisplayServer.screen_get_size()
	var options: Array[Vector2i] = []
	for resolution in RESOLUTIONS:
		if resolution.x <= screen_size.x and resolution.y <= screen_size.y:
			options.append(resolution)
	return options


func is_vsync_enabled() -> bool:
	return _vsync


func set_vsync_enabled(on: bool) -> void:
	_vsync = on
	save_settings()
	if not is_headless():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)


func get_fps_cap() -> int:
	return _fps_cap


func set_fps_cap(cap: int) -> void:
	if cap not in FPS_CAPS:
		return
	_fps_cap = cap
	save_settings()
	Engine.max_fps = cap


func _apply_display() -> void:
	if is_headless():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _vsync else DisplayServer.VSYNC_DISABLED)
	_resolution_pending = _fullscreen
	if not _fullscreen:
		DisplayServer.window_set_size(_resolution)
	Engine.max_fps = _fps_cap


# --- audio ---

func get_audio_bus_names() -> PackedStringArray:
	var names := PackedStringArray()
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	return names


func get_bus_volume_linear(bus_name: String) -> float:
	return float(_bus_volumes.get(bus_name, 1.0))


func set_bus_volume_linear(bus_name: String, linear: float) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	_bus_volumes[bus_name] = clamped
	save_settings()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, GameSettings.linear_to_db_safe(clamped))
	# Write-through: keep GameSettings' in-memory fields agreeing so a later,
	# unrelated GameSettings.save_settings()->apply_audio() doesn't clobber this
	# value with a stale one. Deliberately not persisted here (no
	# GameSettings.save_settings() call) — SettingsService owns the save.
	match bus_name:
		"Master": GameSettings.master_volume = clamped
		"Music": GameSettings.music_volume = clamped
		"SFX": GameSettings.sfx_volume = clamped


func _apply_audio() -> void:
	for bus_name in _bus_volumes:
		var idx := AudioServer.get_bus_index(String(bus_name))
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, GameSettings.linear_to_db_safe(float(_bus_volumes[bus_name])))


# --- controls (sensitivity/invert stay owned by GameSettings) ---

func get_look_sensitivity() -> float:
	return GameSettings.look_sensitivity


func set_look_sensitivity(value: float) -> void:
	GameSettings.look_sensitivity = clampf(value, 0.4, 2.5)
	GameSettings.save_settings()


func get_invert_y() -> bool:
	return GameSettings.invert_y


func set_invert_y(on: bool) -> void:
	GameSettings.invert_y = on
	GameSettings.save_settings()


# --- key rebinding ---

func get_rebindable_actions() -> Array[StringName]:
	var excluded_axes: Array[StringName] = [&"look_left", &"look_right", &"look_up", &"look_down"]
	var result: Array[StringName] = []
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		if action in excluded_axes:
			continue
		if action == &"toggle_pause":
			continue
		result.append(action)
	result.sort()
	return result


func get_binding_text(action: StringName) -> String:
	var event := _first_key_mouse_event(action)
	if event == null:
		return "—"
	return _event_label(event)


func rebind_action(action: StringName, event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var binding: Dictionary
		if event is InputEventJoypadButton:
			binding = {"kind": "button", "code": event.button_index}
		elif event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value >= 0.5:
			binding = {"kind": "trigger", "code": event.axis}
		else:
			return false
		if not _apply_pad_binding(action, binding):
			return false
		_pad_overrides[action] = binding
		save_settings()
		return true
	if not (event is InputEventKey or event is InputEventMouseButton):
		return false
	var new_event := _normalize_event(event)
	for other_action in get_rebindable_actions():
		if other_action == action:
			continue
		for existing_event in InputMap.action_get_events(other_action):
			if _events_equal(existing_event, new_event):
				# Steal only when the victim keeps another key/mouse binding.
				# Defaults intentionally share keys across contexts
				# (jump/cannon_fire on Space): silently unbinding the
				# victim would strip its control with no warning, so
				# shared keys stay shared instead.
				if _key_mouse_event_count(other_action) <= 1:
					continue
				InputMap.action_erase_event(other_action, existing_event)
				_record_override_after_steal(other_action)
	_erase_key_mouse_events(action)
	InputMap.action_add_event(action, new_event)
	_overrides[action] = _event_to_dict(new_event)
	save_settings()
	return true


func reset_bindings_to_defaults() -> void:
	_overrides.clear()
	_pad_overrides.clear()
	InputMap.load_from_project_settings()
	InputBindings.apply_default_bindings()
	save_settings()


func _apply_input_overrides() -> void:
	for action in _overrides:
		if not InputMap.has_action(action):
			continue
		_erase_key_mouse_events(action)
		var override: Dictionary = _overrides[action]
		match String(override.get("kind", "none")):
			"key":
				var key_event := InputEventKey.new()
				key_event.physical_keycode = int(override.get("code", 0))
				InputMap.action_add_event(action, key_event)
			"mouse":
				var mouse_event := InputEventMouseButton.new()
				mouse_event.button_index = int(override.get("code", 0))
				InputMap.action_add_event(action, mouse_event)
			_:
				pass   # "none" — leave the action with its key/mouse events erased.
	for action in _pad_overrides:
		if InputMap.has_action(action):
			_apply_pad_binding(action, _pad_overrides[action])


func _apply_pad_binding(action: StringName, binding: Dictionary) -> bool:
	var event: InputEvent
	var code := int(binding.get("code", -1))
	if binding.get("kind") == "button" and code >= 0 and code < JOY_BUTTON_MAX:
		var button := InputEventJoypadButton.new()
		button.button_index = code
		event = button
	elif binding.get("kind") == "trigger" and code in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = code
		trigger.axis_value = 1.0
		event = trigger
	else:
		return false
	InputBindings.erase_joypad_events(action)
	InputMap.action_add_event(action, event)
	return true


func _record_override_after_steal(action: StringName) -> void:
	var remaining := _first_key_mouse_event(action)
	if remaining:
		_overrides[action] = _event_to_dict(remaining)
	else:
		_overrides[action] = {"kind": "none"}


func _key_mouse_event_count(action: StringName) -> int:
	var count := 0
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			count += 1
	return count


func _first_key_mouse_event(action: StringName) -> InputEvent:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return event
	return null


func _erase_key_mouse_events(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			InputMap.action_erase_event(action, event)


func _events_equal(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var a_key := a as InputEventKey
		var b_key := b as InputEventKey
		var a_code: int = a_key.physical_keycode if a_key.physical_keycode != 0 else a_key.keycode
		var b_code: int = b_key.physical_keycode if b_key.physical_keycode != 0 else b_key.keycode
		return a_code == b_code
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


func _normalize_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var new_key := InputEventKey.new()
		new_key.physical_keycode = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		return new_key
	var mouse_event := event as InputEventMouseButton
	var new_mouse := InputEventMouseButton.new()
	new_mouse.button_index = mouse_event.button_index
	return new_mouse


func _event_to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {"kind": "key", "code": int((event as InputEventKey).physical_keycode)}
	return {"kind": "mouse", "code": int((event as InputEventMouseButton).button_index)}


func _event_label(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var code: int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		if code == KEY_ESCAPE:
			return "Esc"
		return OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			_: return "Mouse %d" % (event as InputEventMouseButton).button_index
	return "?"
