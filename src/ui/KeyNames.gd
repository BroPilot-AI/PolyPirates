class_name KeyNames extends Translation

## Prompts are written with the default keys. Once the player has changed one,
## this puts the new key in its place in every text on the screen.
## While a controller is in use, prompts show the controller's buttons instead.

## Each action's default key where a prompt means it, told by the words around it.
const WORDING: Dictionary[StringName, String] = {
	&"interact": "(?<=[Pp]ress )E\\b|(?<![\\w'’.])E(?=\\]| +[A-Za-z])",
	&"toggle_map": "\\bM(?= (chart|read|to read))",
	&"toggle_crew": "(?<=[Pp]ress )K\\b",
	&"sell_catch": "\\bF(?= +([Ss]ell|SELL|Deck dice))",
	&"switch_weapon": "\\bQ(?= (weapons|cycle|switch|broadside|and you'll cycle))",
	&"reload": "\\bR(?= reload)",
	&"anchor_toggle": "\\bX(?= (anchor|weigh))",
	&"swim_down": "\\bC(?= (dive|descend|takes you))",
	&"repair_ship": "\\bR(?= plank)",
	&"bail_water": "\\bC(?= bail)",
	&"cannon_fire": "\\bSpace(?= fire)",
	&"toggle_inventory": "\\bI(?=\\), STANDING)",
	&"move_forward": "\\bW(?= (raise|fill))",
	&"move_back": "\\bS(?= (lower|furl))",
}

## Kenney's controller icons, as characters of the font controller_icons.ttf.
## A button without an icon goes by its name.
const PAD_BUTTONS := {
	JOY_BUTTON_A: "\uE00C",
	JOY_BUTTON_B: "\uE00E",
	JOY_BUTTON_X: "\uE010",
	JOY_BUTTON_Y: "\uE012",
	JOY_BUTTON_BACK: "\uE01C",
	JOY_BUTTON_START: "\uE014",
	JOY_BUTTON_LEFT_STICK: "\uE053",
	JOY_BUTTON_RIGHT_STICK: "\uE05B",
	JOY_BUTTON_LEFT_SHOULDER: "\uE043",
	JOY_BUTTON_RIGHT_SHOULDER: "\uE049",
	JOY_BUTTON_DPAD_UP: "\uE035",
	JOY_BUTTON_DPAD_DOWN: "\uE024",
	JOY_BUTTON_DPAD_LEFT: "\uE028",
	JOY_BUTTON_DPAD_RIGHT: "\uE02B",
	JOY_BUTTON_GUIDE: "\uE041",
	JOY_BUTTON_MISC1: "\uE016",
	JOY_BUTTON_TOUCHPAD: "Touchpad",
	JOY_BUTTON_PADDLE1: "Paddle 1",
	JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3",
	JOY_BUTTON_PADDLE4: "Paddle 4",
}
const PAD_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "\uE047", JOY_AXIS_TRIGGER_RIGHT: "\uE04D"}
const STICK_UP := "\uE055"
const STICK_DOWN := "\uE050"
const STICK_LEFT := "\uE052"
const STICK_RIGHT := "\uE054"
const DPAD := "\uE022"
## Directions of the stick that a prompt names together are one icon.
const STICK_TOGETHER := {
	STICK_UP + STICK_LEFT + STICK_DOWN + STICK_RIGHT: "\uE04F",
	STICK_UP + STICK_DOWN: "\uE056",
	STICK_LEFT + STICK_RIGHT: "\uE051",
}
## What a prompt says on a controller where WORDING and TOGETHER are not enough: the wording,
## what to put there, and the actions whose buttons fill it. The first rules come first.
const PAD_WORDING: Array[Array] = [
	# The chart and logbook start with a full binding, e.g. Wheel Up or Page Down.
	["^[^\\r\\n\\x{2022}]+? / ESC(?= close\\b)", "%s", [[&"ui_cancel"]]],
	["\\[(?:B / )?Esc\\]|\\S+ / E(?:sc|SC)\\b|\\bE(?:sc|SC)(?= (?:close|leave|cancels))", "%s", [[&"ui_cancel"]]],
	["\\[Enter\\]|\\bEnter(?= to continue)", "%s", [[&"ui_accept"]]],
	["\\[1[-–]\\d\\]|\\b1 / 2(?= choose)|\\b1–\\d(?= select)", DPAD, []],
	["\\[1\\] Display.+•   ", "", []],
	["\\[\\d\\] ", "", []],
	["\\b1 through 5 buys", DPAD + " and %s buy", [[&"ui_accept"]]],
	["\\b1-5(?= buy)", DPAD + " and %s", [[&"ui_accept"]]],
	["press P to settle", "settle", []],
	[" with its number", "", []],
	["\\[E\\]", "%s", [[&"interact"]]],
	["\\bE key\\b", "%s button", [[&"interact"]]],
]
## The same for keys and mouse buttons that a prompt names together or in its own words,
## on a controller and with changed keys alike.
const TOGETHER: Array[Array] = [
	["\\bWASD\\b", "%s", [[&"move_forward", &"move_left", &"move_back", &"move_right"]]],
	["\\bA/D\\b", "%s", [[&"move_left", &"move_right"]]],
	["(?<=hold )W\\b", "%s", [[&"move_forward"]]],
	["\\bLMB fire/block", "%s fire  •  %s block", [[&"shoot"], [&"block"]]],
	["\\bLMB fire/hold to block", "%s fire  •  hold %s to block", [[&"shoot"], [&"block"]]],
	["\\bLeft-click\\b", "%s", [[&"shoot"]]],
	["\\bleft-click\\b", "%s", [[&"block"]]],
	["\\bRMB\\b(?! /)|\\bright-click\\b", "%s", [[&"melee_attack"]]],
	["\\bShift\\b(?! /)", "%s", [[&"sprint"]]],
	["\\bSpace\\b(?! fire| /)", "%s", [[&"jump"]]],
	["(?<=with )C\\b|\\bC(?= +(?:DIVE|to dive))", "%s", [[&"swim_down"]]],
	["\\bX(?= retire)", "%s", [[&"anchor_toggle"]]],
]

var _patterns: Dictionary[StringName, RegEx] = {}
## Each a RegEx and what takes its place.
var _rules: Array[Array] = []
## The captain's own keys, each under the character that holds its place in a text
## until every rule is done, so that no rule takes a new key for a default one.
var _keys: Dictionary[String, String] = {}


func _init() -> void:
	locale = "en"
	for action in WORDING:
		_patterns[action] = RegEx.create_from_string(WORDING[action])


## changed: the actions that are not on their default keys. key_name: gives the name of an action's key.
func show_keys(changed: Array, key_name: Callable) -> void:
	_rules.clear()
	_keys.clear()
	var hold := func(actions: Array) -> String:
		var names := actions.map(key_name)
		var letters := names.size() > 2 and names.all(func(key: String) -> bool: return key.length() == 1)
		var place := char(0xF000 + _keys.size())
		_keys[place] = ("" if letters else "/").join(names)
		return place
	for rule in TOGETHER:
		if rule[2].any(func(actions: Array) -> bool: return actions.any(changed.has)):
			_rules.append([RegEx.create_from_string(rule[0]), rule[1] % rule[2].map(hold)])
	for action in WORDING:
		if action in changed:
			_rules.append([_patterns[action], hold.call([action])])


static func combat_key(action: StringName) -> String:
	if not InputBindings.using_pad:
		return SettingsService.get_binding_text(action)
	# Keep timing-critical button names legible at the smallest HUD size.
	var key := pad_text([action])
	match key:
		PAD_BUTTONS[JOY_BUTTON_A]: return "A"
		PAD_BUTTONS[JOY_BUTTON_B]: return "B"
		PAD_BUTTONS[JOY_BUTTON_X]: return "X"
		PAD_BUTTONS[JOY_BUTTON_Y]: return "Y"
		PAD_BUTTONS[JOY_BUTTON_LEFT_SHOULDER]: return "LB"
		PAD_BUTTONS[JOY_BUTTON_RIGHT_SHOULDER]: return "RB"
		PAD_TRIGGERS[JOY_AXIS_TRIGGER_LEFT]: return "LT"
		PAD_TRIGGERS[JOY_AXIS_TRIGGER_RIGHT]: return "RT"
	return key


## Cancel always closes the chart. If a swap puts Switch Weapon there,
## Interact is a separate action with its own controller binding.
static func chart_pad_action() -> StringName:
	return &"interact" if _pad_button(&"switch_weapon") == _pad_button(&"ui_cancel") else &"switch_weapon"


func show_pad(on: bool) -> void:
	_rules.clear()
	_keys.clear()
	if on:
		var legend := ["(?<=  •  )[^•]+(?= legend)", "%s", [[chart_pad_action()]]]
		for rule in PAD_WORDING + [legend] + TOGETHER:
			var pattern := RegEx.create_from_string(rule[0])
			var buttons: Array = rule[2].map(pad_text)
			_rules.append([pattern, rule[1] % buttons if buttons else rule[1]])
		for action in WORDING:
			var button := pad_text([action])
			# The tiny stick glyphs alone look almost identical in a compact HUD.
			if action in [&"repair_ship", &"bail_water"]:
				if button == PAD_BUTTONS[JOY_BUTTON_LEFT_STICK]:
					button = "Press\u00A0LS"
				elif button == PAD_BUTTONS[JOY_BUTTON_RIGHT_STICK]:
					button = "Press\u00A0RS"
			if action == &"move_forward" and button == STICK_UP:
				_rules.append([RegEx.create_from_string("\\bW(?= fill)"), "Stick up"])
			if action == &"move_back" and button == STICK_DOWN:
				_rules.append([RegEx.create_from_string("\\bS(?= furl)"), "Stick down"])
			if button != "":
				_rules.append([_patterns[action], button])
		# A button stays on one line with its word.
		_rules.append([RegEx.create_from_string("([\\x{E000}-\\x{F8FF}]) (?=\\w)"), "$1\u00A0"])


static func pad_text(actions: Array) -> String:
	var joined: String = ""
	for action in actions:
		joined += _pad_button(action)
	return STICK_TOGETHER.get(joined, joined)


static func _pad_button(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			if PAD_TRIGGERS.has(event.axis):
				return PAD_TRIGGERS[event.axis]
			if event.axis == JOY_AXIS_LEFT_X:
				return STICK_LEFT if event.axis_value < 0.0 else STICK_RIGHT
			return STICK_UP if event.axis_value < 0.0 else STICK_DOWN
		if event is InputEventJoypadButton:
			return PAD_BUTTONS.get(event.button_index, "Button %d" % event.button_index)
	return ""


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var text := String(src_message)
	for rule in _rules:
		text = rule[0].sub(text, rule[1], true)
	for place in _keys:
		text = text.replace(place, _keys[place])
	return StringName(text)
