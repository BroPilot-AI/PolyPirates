class_name SplashScreen extends CanvasLayer

## The game's name and "Made with Godot Engine" when the game starts. It fades
## out by itself, or at once on a key, click or pad button, which it keeps from
## the title screen underneath.

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const SHOW_TIME := 2.0
const FADE_TIME := 0.5
const BACKGROUND := Color(0.008, 0.02, 0.03)
## The Godot logo's licence asks for this credit.
const LOGO_CREDIT := "Godot Engine logo © 2017 Andrea Calabró, CC BY 4.0"

## The title screen comes back after a game; the splash doesn't.
static var seen := false

var _root: ColorRect
var _fading := false


func _ready() -> void:
	seen = true
	layer = 100
	_root = ColorRect.new()
	_root.color = BACKGROUND
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	box.add_child(_label("POLY PIRATES", 64, PirateTheme.GOLD))
	var logo := TextureRect.new()
	logo.texture = preload("res://Assets/ui/godot_icon.svg")
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(logo)
	box.add_child(_label("Made with Godot Engine", 24, PirateTheme.PARCHMENT))
	box.add_child(_label(LOGO_CREDIT, 14, Color(PirateTheme.PARCHMENT, 0.6)))
	get_tree().create_timer(SHOW_TIME).timeout.connect(fade_out)


func _input(event: InputEvent) -> void:
	if _fading:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		fade_out()


func fade_out() -> void:
	if _fading:
		return
	_fading = true
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
