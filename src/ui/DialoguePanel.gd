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

var current_line: DialogueLine
var panel: PanelContainer
var speaker: Label
var body: Label
var hint: Label
var choices: HFlowContainer
var continue_button: Button
var _margin: MarginContainer
var _column: VBoxContainer
var _scroll: ScrollContainer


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
	resized.connect(_fit_conversation)
	_column.minimum_size_changed.connect(_fit_height)
	_fit_conversation()
	Events.gold_changed.connect(_follow_purse)
	hide()


func present(entry: DialogueLine, help: String) -> void:
	current_line = entry
	var title := entry.character
	var choice_labels: Array[String] = []
	for response: DialogueResponse in entry.responses:
		choice_labels.append(response.text)
	var same_answers := choices.get_children().map(func(button: Button) -> String: return button.text) == Array(choice_labels)
	var chosen := get_chosen(choices) if speaker.text == title else ""
	speaker.text = title
	body.text = entry.text
	hint.text = help
	for child in choices.get_children():
		# Purse updates and consecutive pages can replace answers in one tick.
		choices.remove_child(child)
		child.queue_free()
	for index in choice_labels.size():
		var button := Button.new()
		button.text = choice_labels[index]
		button.custom_minimum_size = Vector2(220.0, 42.0)
		# Directors own Enter/Space/number shortcuts in _unhandled_input. Keeping
		# these mouse buttons out of keyboard focus prevents a hidden old focus
		# owner from swallowing the authored shortcut before the director sees it.
		button.focus_mode = Control.FOCUS_NONE
		var reply: DialogueResponse = entry.responses[index]
		var slot := int(reply.get_tag_value("slot")) - 1 if reply.has_tag("slot") else index
		button.pressed.connect(_press_choice.bind(slot))
		choices.add_child(button)
	choices.visible = not choice_labels.is_empty()
	continue_button.visible = choice_labels.is_empty()
	if not same_answers or not visible:
		_scroll.scroll_vertical = 0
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
	current_line = null
	hide()


func uses_kenney_rpg_ui() -> bool:
	return panel != null and panel.get_meta("kenney_rpg_ui", false)


func _fit_conversation() -> void:
	var screen := size
	var compact := screen.x < 800 or screen.y < 540
	var width := minf(760, screen.x - 24)
	var gap := 10 if compact else 35
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5
	panel.offset_bottom = -gap
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		_margin.add_theme_constant_override(edge, 12 if compact else 18)
	_column.add_theme_constant_override("separation", 6 if compact else 9)
	speaker.add_theme_font_size_override("font_size", 19 if compact else 23)
	body.add_theme_font_size_override("font_size", 16 if compact else 18)
	hint.add_theme_font_size_override("font_size", 14 if compact else 16)
	_fit_height()


func _fit_height() -> void:
	# Short exchanges leave the world visible. Long shops scroll to the focused reply.
	var padding := _margin.get_theme_constant("margin_top") * 2 + 12
	var height := _column.get_combined_minimum_size().y + padding
	panel.offset_top = panel.offset_bottom - minf(maxf(174, height), size.y + panel.offset_bottom * 2)


func _build_interface() -> void:
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	PirateTheme.apply(panel)
	add_child(panel)
	_margin = MarginContainer.new()
	panel.add_child(_margin)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_margin.add_child(_scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_column)
	speaker = Label.new()
	speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speaker.add_theme_color_override("font_color", PirateTheme.GOLD)
	_column.add_child(speaker)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(body)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.75, 0.86, 0.92))
	_column.add_child(hint)
	choices = HFlowContainer.new()
	choices.alignment = FlowContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("h_separation", 10)
	choices.add_theme_constant_override("v_separation", 10)
	choices.add_to_group(LIST_GROUP)
	_column.add_child(choices)
	continue_button = Button.new()
	continue_button.text = "CONTINUE"
	continue_button.custom_minimum_size = Vector2(240.0, 42.0)
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.pressed.connect(_press_continue)
	_column.add_child(continue_button)
