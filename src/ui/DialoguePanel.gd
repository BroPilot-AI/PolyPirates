class_name DialoguePanel
extends Control

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
## Anything that covers the world while it is visible joins this group.
const OPEN_GROUP := &"open_dialogues"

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


func _ready() -> void:
	add_to_group(OPEN_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_interface()
	hide()


func show_message(title: String, message: String, help: String, choice_labels: Array[String] = []) -> void:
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
	column.add_child(choices)
	continue_button = Button.new()
	continue_button.text = "CONTINUE"
	continue_button.custom_minimum_size = Vector2(240.0, 42.0)
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.pressed.connect(_press_continue)
	column.add_child(continue_button)
