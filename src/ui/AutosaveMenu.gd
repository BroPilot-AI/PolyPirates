class_name AutosaveMenu extends CanvasLayer

## Lists the last autosaves, newest first. Used by the title, pause and death screens.

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")

const BACK := "[Esc] Back"

signal closed

var _open := false
var _loading := false
var _list: VBoxContainer
var _hint: Label
var _slots: Array[int] = []


func _ready() -> void:
	layer = 46
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func is_open() -> bool:
	return _open


func open_menu() -> void:
	_open = true
	visible = true
	_refresh()


func close_menu() -> void:
	if _loading:
		return
	_open = false
	visible = false
	closed.emit()


static func describe(info: SaveData) -> String:
	var reason := info.reason
	if reason.is_empty():
		reason = "Autosave"
	return "%s   —   %s   •   Level %d   •   %dG" % [reason, info.timestamp.replace("T", " ").left(16), info.player_level, info.gold]


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	_slots.clear()
	var manager := SaveManager.new()
	var reference := GameState.voyage
	for slot in SaveManager.AUTOSAVE_COUNT:
		var info := manager.get_save_info(slot)
		if info == null:
			continue
		_slots.append(slot)
		if _slots.size() == 1 and reference.is_empty():
			reference = info.voyage
		var button := Button.new()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var origin := ""
		if info.voyage != reference:
			origin = "Other voyage  •  "
		button.text = "%d  %s%s" % [_slots.size(), origin, describe(info)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_load.bind(slot))
		_list.add_child(button)
		if _slots.size() == 1:
			button.grab_focus()
	manager.free()
	_hint.text = BACK
	if _slots.is_empty():
		var label := Label.new()
		label.text = "No checkpoint yet. Start a new voyage from the title screen."
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(label)
	else:
		var keys := "1" if _slots.size() == 1 else "1–%d" % _slots.size()
		_hint.text = "[%s] Load   %s" % [keys, BACK]


func _load(slot: int) -> void:
	if _loading:
		return
	_loading = true
	_hint.text = "Building the islands…"
	# The picture stands still while the world is built, so the text has to be drawn first.
	await get_tree().process_frame
	await get_tree().process_frame
	_loading = false
	var manager := SaveManager.new()
	var ok := manager.load_into_new_scene(slot, get_tree())
	manager.free()
	if ok:
		_open = false
		visible = false
	else:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not event.is_pressed():
		return
	# The pause and death screens underneath use the same keys.
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause"):
		close_menu()
	elif event is InputEventKey:
		var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
		var index := key - KEY_1
		if index >= 0 and index < _slots.size():
			_load(_slots[index])


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.72)
	root.add_child(dim)
	var panel := PanelContainer.new()
	PirateTheme.apply(panel)
	root.add_child(panel)
	PirateTheme.fit_dialog(root, panel, Vector2(820, 520))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	var title := Label.new()
	title.text = "CHECKPOINTS"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.28))
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_hint = Label.new()
	_hint.text = BACK
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
	var footer := HBoxContainer.new()
	box.add_child(footer)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_hint)
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(close_menu)
	footer.add_child(back)
