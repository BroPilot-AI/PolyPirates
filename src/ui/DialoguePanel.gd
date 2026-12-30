class_name DialoguePanel
extends Control

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
## Anything that covers the world while it is visible joins this group.
const OPEN_GROUP := &"open_dialogues"
## Buttons join this group. A pad walks them and presses A.
const LIST_GROUP := &"pad_lists"
## A question with up to this many answers opens with none chosen, so that none is given by accident.
const SHORT_LIST := 4

signal continued()
signal choice_selected(index: int)

var panel: PanelContainer
var speaker: Label
var body: Label
var hint: Label
var choices: HFlowContainer
var continue_button: Button


static func is_any_open(tree: SceneTree) -> bool:
	for node in tree.get_nodes_in_group(OPEN_GROUP):
		if (node as CanvasItem).visible:
			return true
	return false


## A lone button is no choice, and A presses it as Enter would, unless it is a numbered answer.
static func get_open_list(tree: SceneTree) -> Control:
	var open: Control
	for node in tree.get_nodes_in_group(LIST_GROUP):
		var buttons := node.find_children("*", "Button", true, false)
		if (node as Control).is_visible_in_tree() and (buttons.size() > 1 or (buttons.size() == 1 and (buttons[0] as Button).text.begins_with("1"))):
			open = node
	return open


## Puts the pad on the first button, or on the one that `chosen` names.
static func walk_list(list: Control, chosen := "") -> void:
	var start: Button
	for button: Button in list.find_children("*", "Button", true, false):
		if button.is_queued_for_deletion():
			continue
		button.focus_mode = Control.FOCUS_ALL
		if not button.disabled and button.is_visible_in_tree() and (start == null or _get_label(button) == chosen):
			start = button
	if start:
		start.grab_focus()


## Names the button the pad is on, so that it can stay there when the list is rebuilt.
static func get_chosen(list: Control) -> String:
	var button := list.get_viewport().gui_get_focus_owner() as Button
	return _get_label(button) if button and list.is_ancestor_of(button) else ""


## "2  RUM  40G" stays the second choice when its price changes.
static func _get_label(button: Button) -> String:
	return button.text.get_slice("  ", 0)


func _ready() -> void:
	add_to_group(OPEN_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_interface()
	Events.gold_changed.connect(_follow_purse)
	hide()


func show_message(title: String, message: String, help: String, choice_labels: Array[String] = []) -> void:
	var same_answers := choices.get_children().map(func(button: Button) -> String: return button.text) == Array(choice_labels)
	var chosen := get_chosen(choices) if speaker.text == title else ""
	speaker.text = title
	body.text = message
	hint.text = help
	for child in choices.get_children():
		child.queue_free()
	for index in choice_labels.size():
		var button := Button.new()
		button.text = choice_labels[index]
		button.custom_minimum_size = Vector2(220.0, 42.0)
		# Directors own Enter/Space/number shortcuts in _unhandled_input. Keeping
		# these mouse buttons out of keyboard focus prevents a hidden old focus
		# owner from swallowing the authored shortcut before the director sees it.
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_press_choice.bind(index))
		choices.add_child(button)
	choices.visible = not choice_labels.is_empty()
	continue_button.visible = choice_labels.is_empty()
	show()
	if InputBindings.using_pad and (choice_labels.size() > SHORT_LIST or (same_answers and not chosen.is_empty())):
		walk_list(choices, chosen)


## The purse under an open question is the one he has now: wages fall due while he reads.
func _follow_purse(_amount: int) -> void:
	hint.text = RegEx.create_from_string("(?i)\\b(purse|treasury) \\d+G").sub(hint.text, "$1 %dG" % GameState.gold)


func _press_choice(index: int) -> void:
	if choice_selected.get_connections().is_empty():
		send_key((KEY_1 + index) as Key)
	else:
		choice_selected.emit(index)


func _press_continue() -> void:
	if continued.get_connections().is_empty():
		send_key(KEY_ENTER)
	else:
		continued.emit()


## Most directors only read the keyboard, so an unheard button types its shortcut.
static func send_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		event.set_meta(InputBindings.TYPED, true)
		Input.parse_input_event(event)


func close_panel() -> void:
	hide()


func uses_kenney_rpg_ui() -> bool:
	return panel != null and panel.get_meta("kenney_rpg_ui", false)


func _build_interface() -> void:
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Keep the bottom-right minimap unobstructed at the 1280x720 baseline.
	panel.position = Vector2(-380.0, -270.0)
	panel.size = Vector2(760.0, 225.0)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	PirateTheme.apply(panel)
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	speaker = Label.new()
	speaker.add_theme_font_size_override("font_size", 23)
	speaker.add_theme_color_override("font_color", PirateTheme.GOLD)
	column.add_child(speaker)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.75, 0.86, 0.92))
	column.add_child(hint)
	choices = HFlowContainer.new()
	choices.alignment = FlowContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("h_separation", 10)
	choices.add_theme_constant_override("v_separation", 10)
	choices.add_to_group(LIST_GROUP)
	column.add_child(choices)
	continue_button = Button.new()
	continue_button.text = "CONTINUE"
	continue_button.custom_minimum_size = Vector2(240.0, 42.0)
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.pressed.connect(_press_continue)
	column.add_child(continue_button)
