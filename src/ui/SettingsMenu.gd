class_name SettingsMenu
extends CanvasLayer

## Steam-style settings screen: Display / Audio / Controls tabs over a glass
## panel, driven entirely by SettingsService. Reachable from both PauseMenu
## and MainMenu.

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")

signal closed

const TABS: Array[StringName] = [&"display", &"audio", &"controls"]
const TAB_LABELS := {
	&"display": "DISPLAY",
	&"audio": "AUDIO",
	&"controls": "CONTROLS",
}

var _open := false
var _mode: StringName = &"display"
var _capturing_action: StringName = &""
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

var _tab_buttons: Dictionary = {}
var _display_page: VBoxContainer
var _audio_page: VBoxContainer
var _controls_page: VBoxContainer

var _fullscreen_check: CheckButton
var _resolution_option: OptionButton
var _vsync_check: CheckButton
var _fps_option: OptionButton
var _back: Button
var _scroll: ScrollContainer
var _sensitivity_slider: HSlider
var _sensitivity_value_label: Label
var _invert_check: CheckButton
var _shake_check: CheckButton
var _bus_value_labels: Dictionary = {}
var _binding_buttons: Dictionary = {}


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func is_open() -> bool:
	return _open


func open_menu() -> void:
	_open = true
	visible = true
	_capturing_action = &""
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_all()
	_select_tab(&"display")
	(_tab_buttons[&"display"] as Button).grab_focus()


func close_menu() -> void:
	_open = false
	visible = false
	_capturing_action = &""
	# Restore the caller's mouse mode (PauseMenu/MainMenu want it visible; a
	# future direct-from-gameplay entry gets its captured mouse back).
	Input.mouse_mode = _previous_mouse_mode
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if not _open or _capturing_action != &"":
		return
	var key: Key = KEY_NONE
	if event is InputEventKey:
		key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_1:
		_select_tab(&"display")
	elif key == KEY_2:
		_select_tab(&"audio")
	elif key == KEY_3:
		_select_tab(&"controls")
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause"):
		close_menu()
	else:
		return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _capturing_action == &"" or not _open:
		return
	if not event.is_pressed() or event.is_echo():
		return
	# Clicking Back cancels capture without assigning the left mouse button.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _back.get_global_rect().has_point(event.position):
		_capturing_action = &""
		_refresh_controls_page()
		return
	var cancelled := event.is_action_pressed("ui_cancel")
	get_viewport().set_input_as_handled()
	var action := _capturing_action
	if not cancelled and not SettingsService.rebind_action(action, event):
		if not event is InputEventJoypadMotion or event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value >= 0.5:
			(_binding_buttons[action] as Button).text = "Unavailable • try another"
		return
	_capturing_action = &""
	_refresh_controls_page()
	(_binding_buttons[action] as Button).grab_focus()


func _select_tab(tab_id: StringName) -> void:
	_scroll.scroll_vertical = 0
	_mode = tab_id
	_display_page.visible = tab_id == &"display"
	_audio_page.visible = tab_id == &"audio"
	_controls_page.visible = tab_id == &"controls"
	for tab_key in _tab_buttons:
		(_tab_buttons[tab_key] as Button).set_pressed_no_signal(tab_key == tab_id)
	(_tab_buttons[tab_id] as Button).grab_focus()


func _refresh_all() -> void:
	_refresh_display_page()
	_refresh_audio_page()
	_refresh_controls_page()


func _refresh_display_page() -> void:
	_fullscreen_check.set_pressed_no_signal(SettingsService.is_fullscreen())
	_resolution_option.clear()
	var options := SettingsService.get_resolution_options()
	var current := SettingsService.get_resolution()
	var selected_index := 0
	for i in options.size():
		_resolution_option.add_item("%dx%d" % [options[i].x, options[i].y])
		if options[i] == current:
			selected_index = i
	if options.size() > 0:
		_resolution_option.select(selected_index)
	_vsync_check.set_pressed_no_signal(SettingsService.is_vsync_enabled())
	var fps_index: int = SettingsService.FPS_CAPS.find(SettingsService.get_fps_cap())
	_fps_option.select(maxi(fps_index, 0))


func _refresh_audio_page() -> void:
	for child in _audio_page.get_children():
		child.queue_free()
	_bus_value_labels.clear()
	for bus_name in SettingsService.get_audio_bus_names():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = "Night Music" if bus_name == AudioBusSetup.NIGHT_BUS else String(bus_name)
		label.custom_minimum_size = Vector2(120, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.custom_minimum_size = Vector2(220, 0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value = SettingsService.get_bus_volume_linear(bus_name)
		slider.value_changed.connect(_on_bus_volume_changed.bind(bus_name))
		row.add_child(slider)
		var value_label := Label.new()
		value_label.custom_minimum_size.x = 58
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.text = "%d%%" % roundi(slider.value * 100.0)
		row.add_child(value_label)
		_audio_page.add_child(row)
		_bus_value_labels[bus_name] = value_label


func _refresh_controls_page() -> void:
	_sensitivity_slider.set_value_no_signal(SettingsService.get_look_sensitivity())
	_sensitivity_value_label.text = "%.0f%%" % (SettingsService.get_look_sensitivity() * 100.0)
	_invert_check.set_pressed_no_signal(SettingsService.get_invert_y())
	_shake_check.set_pressed_no_signal(GameSettings.camera_shake)
	var bindings_box := _controls_page.get_node("BindingsBox") as VBoxContainer
	var actions := SettingsService.get_rebindable_actions()
	actions.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for action in actions:
		var pad := KeyNames.pad_text([action])
		var binding := "%s  /  %s" % [SettingsService.get_binding_text(action), pad if pad != "" else "—"]
		# Replacing a focused row loses the scroll position after capture.
		if _binding_buttons.has(action):
			(_binding_buttons[action] as Button).text = binding
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = String(action).capitalize()
		label.custom_minimum_size = Vector2(200, 0)
		row.add_child(label)
		var bind_button := Button.new()
		bind_button.custom_minimum_size = Vector2(220, 0)
		bind_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bind_button.text = binding
		bind_button.pressed.connect(_on_bind_pressed.bind(action))
		row.add_child(bind_button)
		bindings_box.add_child(row)
		_binding_buttons[action] = bind_button
		# These are the keys as they are set already.
		bind_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _on_fullscreen_toggled(pressed: bool) -> void:
	SettingsService.set_fullscreen(pressed)


func _on_resolution_selected(index: int) -> void:
	var options := SettingsService.get_resolution_options()
	if index >= 0 and index < options.size():
		SettingsService.set_resolution(options[index])


func _on_vsync_toggled(pressed: bool) -> void:
	SettingsService.set_vsync_enabled(pressed)


func _on_fps_selected(index: int) -> void:
	if index >= 0 and index < SettingsService.FPS_CAPS.size():
		SettingsService.set_fps_cap(SettingsService.FPS_CAPS[index])


func _on_bus_volume_changed(value: float, bus_name: String) -> void:
	SettingsService.set_bus_volume_linear(bus_name, value)
	if _bus_value_labels.has(bus_name):
		(_bus_value_labels[bus_name] as Label).text = "%d%%" % roundi(value * 100.0)


func _on_sensitivity_changed(value: float) -> void:
	SettingsService.set_look_sensitivity(value)
	_sensitivity_value_label.text = "%.0f%%" % (SettingsService.get_look_sensitivity() * 100.0)


func _on_invert_toggled(pressed: bool) -> void:
	SettingsService.set_invert_y(pressed)


func _on_bind_pressed(action: StringName) -> void:
	_capturing_action = action
	if _binding_buttons.has(action):
		(_binding_buttons[action] as Button).text = "Press input • B / Esc cancels"


func _on_reset_bindings() -> void:
	SettingsService.reset_bindings_to_defaults()
	_refresh_controls_page()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	PirateTheme.apply(root)
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.008, 0.02, 0.03, 0.62)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(panel)

	var margin := MarginContainer.new()
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 31)
	title.add_theme_color_override("font_color", PirateTheme.GOLD)
	column.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for tab_id in TABS:
		var button := Button.new()
		button.text = TAB_LABELS[tab_id]
		button.toggle_mode = true
		button.add_theme_color_override("font_pressed_color", PirateTheme.INK)
		button.add_theme_color_override("font_hover_pressed_color", PirateTheme.INK)
		button.custom_minimum_size = Vector2(170.0, 44.0)
		button.pressed.connect(_select_tab.bind(tab_id))
		tabs.add_child(button)
		_tab_buttons[tab_id] = button

	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	_display_page = _build_display_page()
	_audio_page = _build_audio_page()
	_controls_page = _build_controls_page()
	content.add_child(_display_page)
	content.add_child(_audio_page)
	content.add_child(_controls_page)
	var controls_tab := _tab_buttons[&"controls"] as Button
	controls_tab.focus_neighbor_bottom = controls_tab.get_path_to(_sensitivity_slider)

	var hint := Label.new()
	hint.text = "[1] Display   [2] Audio   [3] Controls   •   B / Esc Back"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
	var footer := HBoxContainer.new()
	column.add_child(footer)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	_back = Button.new()
	_back.name = "SettingsBack"
	_back.text = "Back"
	_back.pressed.connect(close_menu)
	footer.add_child(_back)
	var fit := func() -> void:
		var compact := root.size.y <= 480 or root.size.x < 900
		var edge := clampf((root.size.x - 750.0) * 0.5, 8.0, 160.0)
		panel.offset_left = edge
		panel.offset_right = -edge
		panel.offset_top = 8.0 if compact else 70.0
		panel.offset_bottom = -panel.offset_top
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			margin.add_theme_constant_override("margin_%s" % _side_name(side), 8 if compact else 26)
		column.add_theme_constant_override("separation", 6 if compact else 12)
		title.visible = root.size.y > 400
	root.resized.connect(fit)
	fit.call()


func _build_display_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = "DisplayPage"
	page.add_theme_constant_override("separation", 14)

	_fullscreen_check = CheckButton.new()
	_fullscreen_check.text = "Fullscreen"
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	SettingsService.fullscreen_changed.connect(_fullscreen_check.set_pressed_no_signal)
	page.add_child(_fullscreen_check)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	var res_label := Label.new()
	res_label.text = "Resolution"
	res_label.custom_minimum_size = Vector2(120, 0)
	res_row.add_child(res_label)
	_resolution_option = OptionButton.new()
	_resolution_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resolution_option.item_selected.connect(_on_resolution_selected)
	res_row.add_child(_resolution_option)
	page.add_child(res_row)

	_vsync_check = CheckButton.new()
	_vsync_check.text = "V-Sync"
	_vsync_check.toggled.connect(_on_vsync_toggled)
	page.add_child(_vsync_check)

	var fps_row := HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 12)
	var fps_label := Label.new()
	fps_label.text = "FPS Cap"
	fps_label.custom_minimum_size = Vector2(120, 0)
	fps_row.add_child(fps_label)
	_fps_option = OptionButton.new()
	for cap in SettingsService.FPS_CAPS:
		_fps_option.add_item("Uncapped" if cap == 0 else str(cap))
	_fps_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fps_option.item_selected.connect(_on_fps_selected)
	fps_row.add_child(_fps_option)
	page.add_child(fps_row)

	return page


func _build_audio_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = "AudioPage"
	page.add_theme_constant_override("separation", 14)
	return page


func _build_controls_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = "ControlsPage"
	page.add_theme_constant_override("separation", 14)

	var sens_row := HBoxContainer.new()
	sens_row.add_theme_constant_override("separation", 12)
	var sens_label := Label.new()
	sens_label.text = "Look Sensitivity"
	sens_label.custom_minimum_size = Vector2(150, 0)
	sens_row.add_child(sens_label)
	_sensitivity_slider = HSlider.new()
	_sensitivity_slider.min_value = 0.4
	_sensitivity_slider.max_value = 2.5
	_sensitivity_slider.step = 0.05
	_sensitivity_slider.custom_minimum_size = Vector2(220, 0)
	_sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	sens_row.add_child(_sensitivity_slider)
	_sensitivity_value_label = Label.new()
	sens_row.add_child(_sensitivity_value_label)
	page.add_child(sens_row)

	_invert_check = CheckButton.new()
	_invert_check.text = "Invert Look Y"
	_invert_check.toggled.connect(_on_invert_toggled)
	var toggles := HBoxContainer.new()
	page.add_child(toggles)
	_invert_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggles.add_child(_invert_check)
	_shake_check = CheckButton.new()
	_shake_check.name = "CameraShake"
	_shake_check.text = "Camera shake"
	_shake_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shake_check.toggled.connect(SettingsService.set_camera_shake)
	toggles.add_child(_shake_check)

	var bindings_label := Label.new()
	bindings_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bindings_label.text = "Key or mouse / Gamepad    •    Select and press an input • occupied controls swap"
	bindings_label.add_theme_color_override("font_color", PirateTheme.GOLD)
	page.add_child(bindings_label)

	var bindings_box := VBoxContainer.new()
	bindings_box.name = "BindingsBox"
	bindings_box.add_theme_constant_override("separation", 6)
	page.add_child(bindings_box)

	var reset_button := Button.new()
	reset_button.text = "Reset to Defaults"
	reset_button.pressed.connect(_on_reset_bindings)
	page.add_child(reset_button)

	return page


func _side_name(side: Side) -> String:
	match side:
		SIDE_LEFT: return "left"
		SIDE_TOP: return "top"
		SIDE_RIGHT: return "right"
	return "bottom"
