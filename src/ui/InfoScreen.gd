class_name InfoScreen extends CanvasLayer

## A page to read with a Back button. Built each time it opens, so it is never out of date.

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")

signal closed

var _open := false
var _root: Control
var _back: Button
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 46


func is_open() -> bool:
	return _open


func open_menu() -> void:
	_open = true
	_build()
	_back.grab_focus()


func close_menu() -> void:
	_open = false
	_root.queue_free()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _open and (event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true)):
		_scroll.scroll_vertical += -54 if event.is_action("ui_up") else 54
		get_viewport().set_input_as_handled()
		return
	if _open and event is InputEventKey and event.pressed:
		var distance := 0
		match event.keycode:
			KEY_PAGEUP: distance = -int(_scroll.size.y) + 24
			KEY_PAGEDOWN: distance = int(_scroll.size.y) - 24
		if distance != 0:
			_scroll.scroll_vertical += distance
			get_viewport().set_input_as_handled()
			return
	if _open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause")):
		get_viewport().set_input_as_handled()
		close_menu()


## What is on the page.
func _fill(_box: VBoxContainer) -> void:
	pass


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	PirateTheme.apply(_root)
	add_child(_root)
	var panel := PanelContainer.new()
	_root.add_child(panel)
	PirateTheme.fit_dialog(_root, panel, Vector2(1180, 690))
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	_fill(content)
	_back = Button.new()
	_back.text = "Back"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(close_menu)
	box.add_child(_back)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
