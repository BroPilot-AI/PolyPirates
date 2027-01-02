class_name PauseMenu
extends CanvasLayer

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")

## Conversations read the keyboard. On a pad, A continues and B backs out. Where there
## are buttons the D-pad walks them and A presses one; without any it types 1 to 4.
const PAD_KEYS := {
	JOY_BUTTON_A: KEY_ENTER,
	JOY_BUTTON_B: KEY_ESCAPE,
	JOY_BUTTON_DPAD_UP: KEY_1,
	JOY_BUTTON_DPAD_RIGHT: KEY_2,
	JOY_BUTTON_DPAD_DOWN: KEY_3,
	JOY_BUTTON_DPAD_LEFT: KEY_4,
}

signal closed

var _open := false
var _save_note := ""
var _previous_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _panel: PanelContainer
var _title: Label
var _body: Label
var _resume_button: Button
var _settings_menu: SettingsMenu
var _autosave_menu: AutosaveMenu
var _how_to_play: HowToPlay
var _dialogue_press: InputEventJoypadButton
var _hidden_talks: Array[CanvasLayer] = []
var _hidden_hud: Array[Node] = []
var _previous_focus: Control


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func is_open() -> bool:
	return _open


func open_menu() -> void:
	_open = true
	_previous_mouse_mode = Input.mouse_mode
	_hide_talks()
	for id in ["AlphaHUD", "NavigationHUD", "Minimap", "SailingOnboardingUI"]:
		var item := get_parent().get_node_or_null(id)
		if item and item.visible:
			item.hide()
			_hidden_hud.append(item)
	visible = true
	_save_note = _autosave()
	_refresh_root()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	PolishAudio.play_ui_confirm()


## Not on the death screen: that save would undo the loss. Not in a fight or a talk either:
## it would load without them. Returns what the player is told.
func _autosave() -> String:
	var keeper := get_parent().get_node_or_null("CheckpointKeeper") as CheckpointKeeper
	if keeper != null and keeper.is_lost():
		return ""
	# SaveManager does not need to be in the tree for ResourceSaver I/O.
	var manager := SaveManager.new()
	var blocked := keeper != null and not keeper.can_save()
	var saved := not blocked and manager.autosave(SaveManager.PAUSE_REASON)
	var prior := not saved and manager.newest_slot_of_this_voyage() >= 0
	manager.free()
	if saved:
		return "Autosaved."
	var status := "Not saved." if blocked else "The game could not be saved."
	if prior:
		return status + " Check the last checkpoint before quitting."
	return status + " No checkpoint for this voyage yet. Quitting will lose your progress."


func close_menu() -> void:
	_open = false
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode
	for item in _hidden_hud:
		if is_instance_valid(item):
			item.show()
	_hidden_hud.clear()
	_show_talks()
	PolishAudio.play_ui_click()
	closed.emit()


## A talk waits out of sight behind this menu, and goes on where it was.
func _hide_talks() -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	for list: Control in get_tree().get_nodes_in_group(DialoguePanel.LIST_GROUP):
		var talk := list.get_canvas_layer_node()
		if talk != null and talk != self and talk.visible:
			talk.visible = false
			_hidden_talks.append(talk)


func _show_talks() -> void:
	for talk in _hidden_talks:
		if is_instance_valid(talk):
			talk.visible = true
	_hidden_talks.clear()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _settings_menu and _settings_menu.is_open():
		return
	if _autosave_menu and _autosave_menu.is_open():
		return
	if _how_to_play and _how_to_play.is_open():
		return
	var button := event as InputEventJoypadButton
	var list := DialoguePanel.get_open_list(get_tree())
	if button != null and not _open and list and PAD_KEYS.has(button.button_index) and button.button_index != JOY_BUTTON_B:
		# The death screen chooses by itself, after a moment.
		var may_choose: bool = button.button_index != JOY_BUTTON_A or list != get_parent().get("_death_panel")
		if may_choose and not get_viewport().gui_get_focus_owner() is BaseButton:
			DialoguePanel.walk_list(list)
		get_viewport().set_input_as_handled()
		return
	if button != null and not _open and PAD_KEYS.has(button.button_index) and not _get_open_dialogues().is_empty():
		var death_panel := get_parent().get("_death_panel") as PanelContainer
		if death_panel and death_panel.visible:
			return
		if button.button_index == JOY_BUTTON_A:
			_dialogue_press = button
		DialoguePanel.send_key(PAD_KEYS[button.button_index])
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_pause"):
		var dialogues := _get_open_dialogues()
		if not _open and not dialogues.is_empty():
			# This menu receives Esc before any dialogue does, so let it through
			# and pause only if no dialogue used it.
			_open_if_unchanged.call_deferred(dialogues)
			return
		if _open:
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
		return
	if not _open:
		return
	# Returning to the title detaches this scene immediately.
	get_viewport().set_input_as_handled()
	var key: Key = KEY_NONE
	if event is InputEventKey:
		key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_1:
		_open_settings()
	elif key == KEY_2:
		_resume()
	elif key == KEY_3:
		_open_autosaves()
	elif key == KEY_4:
		_open_how_to_play()
	elif key == KEY_5:
		_quit_to_menu()
	elif key == KEY_ESCAPE:
		close_menu()


## Enter may already have closed the conversation by the next physics tick.
func used_jump_for_dialogue() -> bool:
	return _dialogue_press != null and Input.is_action_just_pressed_by_event("jump", _dialogue_press)


func _get_open_dialogues() -> Dictionary:
	var dialogues := {}
	for sibling in get_parent().get_children():
		if sibling.get("dialogue_open") == true:
			dialogues[sibling.name] = sibling.get("dialogue_mode")
	return dialogues


func _open_if_unchanged(dialogues: Dictionary) -> void:
	if not _open and _get_open_dialogues() == dialogues:
		open_menu()


func _resume() -> void:
	close_menu()


func _open_settings() -> void:
	if _settings_menu == null:
		var SettingsMenuScript := load("res://src/ui/SettingsMenu.gd")
		_settings_menu = SettingsMenuScript.new()
		_settings_menu.name = "SettingsMenu"
		add_child(_settings_menu)
		_settings_menu.closed.connect(_refresh_root)
	PolishAudio.play_ui_click()
	_panel.hide()
	_settings_menu.open_menu()


func _open_autosaves() -> void:
	if _autosave_menu == null:
		_autosave_menu = AutosaveMenu.new()
		_autosave_menu.name = "AutosaveMenu"
		add_child(_autosave_menu)
		_autosave_menu.closed.connect(_refresh_root)
	PolishAudio.play_ui_click()
	_panel.hide()
	_autosave_menu.open_menu()


func _open_how_to_play() -> void:
	if _how_to_play == null:
		_how_to_play = HowToPlay.new()
		_how_to_play.name = "HowToPlay"
		add_child(_how_to_play)
		_how_to_play.closed.connect(_refresh_root)
	PolishAudio.play_ui_click()
	_panel.hide()
	_how_to_play.open_menu()


func _quit_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://src/ui/MainMenu.tscn")


func _refresh_root() -> void:
	_title.text = "PAUSED"
	_body.text = _save_note
	_panel.show()
	_resume_button.grab_focus()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.72)
	root.add_child(dim)
	_panel = PanelContainer.new()
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	PirateTheme.apply(_panel)
	root.add_child(_panel)
	PirateTheme.fit_dialog(root, _panel, Vector2(432, 420))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.28))
	box.add_child(_title)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 18)
	box.add_child(_body)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_theme_color_override("font_color", PirateTheme.SEA_BLUE)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var fit := func() -> void:
		var compact := root.size.y <= 460
		margin.add_theme_constant_override("margin_top", 0 if compact else 16)
		margin.add_theme_constant_override("margin_bottom", 0 if compact else 16)
		box.add_theme_constant_override("separation", 3 if compact else 10)
		_title.add_theme_font_size_override("font_size", 20 if compact else 30)
		_body.add_theme_font_size_override("font_size", 14 if compact else 17)
	root.resized.connect(fit)
	fit.call()
	box.add_child(choices)
	var previous: Button
	for choice: Array in [["[1] Settings", _open_settings], ["[2] Resume", _resume],
			["[3] Load Checkpoint", _open_autosaves], ["[4] How to Play", _open_how_to_play], ["[5] Quit to Title", _quit_to_menu]]:
		var button := Button.new()
		button.text = choice[0]
		button.pressed.connect(choice[1])
		choices.add_child(button)
		# Keep horizontal navigation for players used to the former row.
		if previous != null:
			previous.focus_neighbor_right = previous.get_path_to(button)
			button.focus_neighbor_left = button.get_path_to(previous)
		previous = button
		if choice[1] == _resume:
			_resume_button = button
			PirateTheme.emphasize(button)
