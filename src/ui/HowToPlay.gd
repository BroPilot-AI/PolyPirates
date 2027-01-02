class_name HowToPlay extends InfoScreen

## The controls, as they are set now, and how to begin. Opened from the title screen and the pause menu.

const FIRST_STEPS: Array[String] = [
	"Find Mara on the beach. Decide who gets the medicine.",
	"Face the blade. Hold block on PARRY until impact. Attack on COUNTER.",
	"Defeat the raiders, return to Mara and choose a patron.",
	"Take the launch at the pier to your sloop. Help Rooke unlock repairs and refits.",
	"Sail to reveal new islands.",
]
## What it does, then the actions behind it. A plain String is a key that cannot be changed,
## and then the button on a pad comes last.
const CONTROLS := {
	"ON FOOT": [
		["Walk", [&"move_forward", &"move_left", &"move_back", &"move_right"]],
		["Sprint", [&"sprint"]],
		["Jump, or swim up", [&"jump"]],
		["Swim down", [&"swim_down"]],
		["Talk, use, dig, cast", [&"interact"]],
		["Sell catch, see supplies", [&"sell_catch"]],
		["Change weapon", [&"switch_weapon"]],
		["Shoot", [&"shoot"]],
		["Attack on COUNTER", [&"melee_attack"]],
		["Hold on PARRY", [&"block"]],
		["Reload", [&"reload"]],
	],
	"AT SEA": [
		["Raise, lower sail", [&"move_forward", &"move_back"]],
		["Steer", [&"move_left", &"move_right"]],
		["Switch broadside", [&"switch_weapon"]],
		["Fire the guns", [&"cannon_fire"]],
		["Anchor", [&"anchor_toggle"]],
		["Launch dinghy at anchor", [&"interact"]],
		["Stow beside ship", [&"interact"]],
		["Plank a leak at anchor", [&"repair_ship"]],
		["Bail water at anchor", [&"bail_water"]],
		["Board, go ashore", [&"interact"]],
	],
	"SCREENS": [
		["Logbook, inventory", [&"toggle_inventory"]],
		["Chart", [&"toggle_map"]],
		["Crew", [&"toggle_crew"]],
		["Pause, settings", [&"toggle_pause"]],
		["Answer in a talk", ["1 to 9"], KeyNames.DPAD + ", then \uE00C"],
		["Full screen", ["F11"], ""],
	],
}


var _chart_step: Label


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(_chart_step):
		_chart_step.text = _chart_help()


func _chart_help() -> String:
	return "%d.  %s %s" % [FIRST_STEPS.size(), Minimap.chart_help(), FIRST_STEPS[-1]]


func _fill(box: VBoxContainer) -> void:
	box.add_child(_label("HOW TO PLAY", 30, PirateTheme.GOLD))
	var steps := VBoxContainer.new()
	box.add_child(steps)
	for i in FIRST_STEPS.size():
		var step := _label("%d.  %s" % [i + 1, FIRST_STEPS[i]], 16, PirateTheme.PARCHMENT)
		step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		steps.add_child(step)
		if i == FIRST_STEPS.size() - 1:
			_chart_step = step
			_chart_step.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			_chart_step.text = _chart_help()
	var columns := HFlowContainer.new()
	columns.add_theme_constant_override("h_separation", 30)
	columns.add_theme_constant_override("v_separation", 18)
	box.add_child(columns)
	for section: String in CONTROLS:
		var rows := GridContainer.new()
		rows.columns = 3
		# These are the keys as they are set already.
		rows.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rows.add_theme_constant_override("h_separation", 14)
		rows.add_theme_constant_override("v_separation", 3)
		columns.add_child(rows)
		for heading: String in [section, "Key", "Pad"]:
			rows.add_child(_label(heading, 15, PirateTheme.GOLD))
		for control: Array in CONTROLS[section]:
			rows.add_child(_label(control[0], 15, PirateTheme.PARCHMENT))
			rows.add_child(_label(key_text(control[1]), 15, PirateTheme.GOLD))
			rows.add_child(_label(control[2] if control.size() > 2 else KeyNames.pad_text(control[1]), 15, PirateTheme.PARCHMENT))


static func key_text(actions: Array) -> String:
	var keys: Array[String] = []
	for action: Variant in actions:
		keys.append(action if action is String else SettingsService.get_binding_text(action))
	return " ".join(keys)
