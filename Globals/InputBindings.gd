extends Node

const KEY_BINDINGS: Dictionary = {
	&"move_forward": [KEY_W, KEY_UP],
	&"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_SPACE],
	&"swim_down": [KEY_C],
	&"sprint": [KEY_SHIFT],
	&"interact": [KEY_E],
	&"sell_catch": [KEY_F],
	&"reload": [KEY_R],
	&"switch_weapon": [KEY_Q],
	&"toggle_inventory": [KEY_I],
	&"toggle_map": [KEY_M],
	&"toggle_crew": [KEY_K],
	&"toggle_pause": [KEY_ESCAPE],
	&"cannon_fire": [KEY_SPACE],
}

const MOUSE_BINDINGS: Dictionary = {
	&"shoot": MOUSE_BUTTON_LEFT,
	&"melee_attack": MOUSE_BUTTON_RIGHT,
	&"block": MOUSE_BUTTON_LEFT,
}

const JOY_AXIS_BINDINGS: Dictionary = {
	&"move_left": {"axis": JOY_AXIS_LEFT_X, "value": -1.0},
	&"move_right": {"axis": JOY_AXIS_LEFT_X, "value": 1.0},
	&"move_forward": {"axis": JOY_AXIS_LEFT_Y, "value": -1.0},
	&"move_back": {"axis": JOY_AXIS_LEFT_Y, "value": 1.0},
	&"look_left": {"axis": JOY_AXIS_RIGHT_X, "value": -1.0},
	&"look_right": {"axis": JOY_AXIS_RIGHT_X, "value": 1.0},
	&"look_up": {"axis": JOY_AXIS_RIGHT_Y, "value": -1.0},
	&"look_down": {"axis": JOY_AXIS_RIGHT_Y, "value": 1.0},
}

const JOY_BUTTON_BINDINGS: Dictionary = {
	&"ui_accept": JOY_BUTTON_A,
	&"ui_cancel": JOY_BUTTON_B,
	&"jump": JOY_BUTTON_A,
	&"interact": JOY_BUTTON_X,
	&"sprint": JOY_BUTTON_LEFT_STICK,
	&"reload": JOY_BUTTON_RIGHT_STICK,
	&"switch_weapon": JOY_BUTTON_Y,
	&"melee_attack": JOY_BUTTON_B,
	&"shoot": JOY_BUTTON_RIGHT_SHOULDER,
	&"block": JOY_BUTTON_LEFT_SHOULDER,
	&"toggle_pause": JOY_BUTTON_START,
	&"toggle_inventory": JOY_BUTTON_BACK,
	&"sell_catch": JOY_BUTTON_DPAD_DOWN,
	&"swim_down": JOY_BUTTON_DPAD_DOWN,
	&"toggle_map": JOY_BUTTON_DPAD_UP,
	&"toggle_crew": JOY_BUTTON_DPAD_LEFT,
	&"cannon_fire": JOY_BUTTON_RIGHT_SHOULDER,
	&"anchor_toggle": JOY_BUTTON_LEFT_SHOULDER,
	&"repair_ship": JOY_BUTTON_RIGHT_STICK,
	&"bail_water": JOY_BUTTON_LEFT_STICK,
}


## Meta on a key that a button on the screen typed, not the captain.
const TYPED := &"typed"

signal using_pad_changed()

## How far a stick must be pushed to count as use. One that drifts does not.
const STICK_IN_USE := 0.5

## True from the use of a controller until a press on the keyboard or mouse.
var using_pad := false:
	set(on):
		if using_pad == on:
			return
		using_pad = on
		using_pad_changed.emit()

## The frame each key that is down was pressed in.
var _pressed_in: Dictionary[Key, int] = {}


func _enter_tree() -> void:
	apply_default_bindings()
	get_window().window_input.connect(_notice_pad)
	get_window().window_input.connect(_mark_repeats)


func _notice_pad(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > STICK_IN_USE):
		using_pad = true
	elif event is InputEventMouseButton or (event is InputEventKey and not event.has_meta(TYPED)):
		using_pad = false


## On Linux a long frame brings a press and its repeats together, all looking like new
## presses, so a held key would open and close a screen several times.
func _mark_repeats(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.physical_keycode == KEY_NONE:
		return
	if not key.pressed:
		_pressed_in.erase(key.physical_keycode)
	elif _pressed_in.get(key.physical_keycode) == Engine.get_process_frames():
		key.echo = true
	else:
		_pressed_in[key.physical_keycode] = Engine.get_process_frames()


## Keep focused controls usable when a screen shortcut is rebound.
func is_panel_control(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return true
	return event.is_action("ui_accept") or event.is_action("ui_left") or event.is_action("ui_right") \
		or event.is_action("ui_up") or event.is_action("ui_down")


## A trigger sends more motion events as it travels past the deadzone.
## Only the first one should toggle a screen, switch weapons or interact.
func pressed_once(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return Input.is_action_just_pressed_by_event(action, event)
	return event.is_action_pressed(action)


## Rebuilds the InputMap from the consts above. Idempotent: safe to call more
## than once per process (e.g. a "Reset to Defaults" settings action, or a
## test simulating a reboot) without accumulating duplicate joypad events.
func apply_default_bindings() -> void:
	for action: StringName in KEY_BINDINGS:
		_reset_action(action)
		for key: Key in KEY_BINDINGS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	for action: StringName in MOUSE_BINDINGS:
		_reset_action(action)
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = MOUSE_BINDINGS[action]
		InputMap.action_add_event(action, mouse_event)
	for action: StringName in JOY_AXIS_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		erase_joypad_events(action)
		var axis_event := InputEventJoypadMotion.new()
		var binding: Dictionary = JOY_AXIS_BINDINGS[action]
		axis_event.axis = int(binding.axis)
		axis_event.axis_value = float(binding.value)
		InputMap.action_add_event(action, axis_event)
	for action: StringName in JOY_BUTTON_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.5)
		erase_joypad_events(action)
		var button_event := InputEventJoypadButton.new()
		button_event.button_index = int(JOY_BUTTON_BINDINGS[action])
		InputMap.action_add_event(action, button_event)


func erase_joypad_events(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion or event is InputEventJoypadButton:
			InputMap.action_erase_event(action, event)


func _reset_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.5)
	else:
		InputMap.action_erase_events(action)
		InputMap.action_set_deadzone(action, 0.5)
