class_name HowToPlay extends InfoScreen

## The controls, as they are set now, and how to begin. Opened from the title screen and the pause menu.

const FIRST_STEPS: Array[String] = [
	"Talk to Mara on the beach and choose what happens to the medicine chest.",
	"Beat the raiders, go back to Mara and pick a patron.",
	"Follow the gold diamond to Rooke's yard and earn your sloop.",
	"Raise the sail and explore. The chart starts blank and opens where you go.",
]
## What it does, then the actions behind it. A plain String is a key that cannot be changed.
const CONTROLS := {
	"ON FOOT": [
		["Walk", [&"move_forward", &"move_left", &"move_back", &"move_right"]],
		["Sprint", [&"sprint"]],
		["Jump, or swim up", [&"jump"]],
		["Swim down", [&"swim_down"]],
		["Talk, use, dig, cast", [&"interact"]],
		["Sell your catch", [&"sell_catch"]],
		["Change weapon", [&"switch_weapon"]],
		["Shoot", [&"shoot"]],
		["Cutlass attack", [&"melee_attack"]],
		["Cutlass block (hold)", [&"block"]],
		["Reload", [&"reload"]],
	],
	"AT SEA": [
		["Raise, lower sail", [&"move_forward", &"move_back"]],
		["Steer", [&"move_left", &"move_right"]],
		["Switch broadside", [&"switch_weapon"]],
		["Fire the guns", [&"cannon_fire"]],
		["Anchor", [&"anchor_toggle"]],
		["Plank a leak at anchor", [&"repair_ship"]],
		["Bail water at anchor", [&"bail_water"]],
		["Board, go ashore", [&"interact"]],
	],
	"SCREENS": [
		["Logbook, inventory", [&"toggle_inventory"]],
		["Chart", [&"toggle_map"]],
		["Crew", [&"toggle_crew"]],
		["Pause, settings", [&"toggle_pause"]],
		["Full screen", ["F11"]],
	],
}
const PAD_NAMES := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View",
	JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_TOUCHPAD: "Touchpad",
	JOY_BUTTON_PADDLE1: "Paddle 1",
	JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3",
	JOY_BUTTON_PADDLE4: "Paddle 4",
}


func _fill(box: VBoxContainer) -> void:
	box.add_child(_label("HOW TO PLAY", 30, PirateTheme.GOLD))
	var steps := VBoxContainer.new()
	box.add_child(steps)
	for i in FIRST_STEPS.size():
		steps.add_child(_label("%d.  %s" % [i + 1, FIRST_STEPS[i]], 16, PirateTheme.PARCHMENT))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	box.add_child(columns)
	for section: String in CONTROLS:
		var rows := GridContainer.new()
		rows.columns = 3
		rows.add_theme_constant_override("h_separation", 14)
		rows.add_theme_constant_override("v_separation", 3)
		columns.add_child(rows)
		for heading: String in [section, "Key", "Pad"]:
			rows.add_child(_label(heading, 15, PirateTheme.GOLD))
		for control: Array in CONTROLS[section]:
			rows.add_child(_label(control[0], 15, PirateTheme.PARCHMENT))
			rows.add_child(_label(key_text(control[1]), 15, PirateTheme.GOLD))
			rows.add_child(_label(pad_text(control[1]), 15, PirateTheme.PARCHMENT))


static func key_text(actions: Array) -> String:
	var keys: Array[String] = []
	for action: Variant in actions:
		keys.append(action if action is String else SettingsService.get_binding_text(action))
	return " ".join(keys)


static func pad_text(actions: Array) -> String:
	if actions[0] is String:
		return ""
	for event in InputMap.action_get_events(actions[0]):
		if event is InputEventJoypadMotion:
			if event.axis == JOY_AXIS_TRIGGER_LEFT:
				return "LT"
			if event.axis == JOY_AXIS_TRIGGER_RIGHT:
				return "RT"
			return "Left stick"
		if event is InputEventJoypadButton:
			return PAD_NAMES.get(event.button_index, "Button %d" % event.button_index)
	return ""
