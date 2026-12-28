class_name AmbientDialogueUI
extends CanvasLayer

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")

var panel: PanelContainer
var speaker_label: Label
var dialogue_label: Label
var _remaining_time: float = 0.0


func _ready() -> void:
	layer = 10
	_build_interface()
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_remaining_time -= delta
	if _remaining_time <= 0.0:
		hide()


func show_line(speaker_name: String, dialogue: String, duration: float = 5.0) -> void:
	speaker_label.text = speaker_name.to_upper()
	dialogue_label.text = dialogue
	_remaining_time = duration
	show()


func uses_kenney_rpg_ui() -> bool:
	return panel != null and panel.get_meta("kenney_rpg_ui", false)


func _build_interface() -> void:
	panel = PanelContainer.new()
	panel.name = "AmbientDialoguePanel"
	panel.set_meta("kenney_rpg_ui", true)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Leave the bottom-right navigation instruments unobstructed at 1280x720.
	panel.position = Vector2(-350.0, -170.0)
	panel.size = Vector2(700.0, 128.0)
	PirateTheme.apply(panel)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		margin.add_theme_constant_override("margin_%s" % _side_name(side), 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	speaker_label = Label.new()
	speaker_label.add_theme_color_override("font_color", PirateTheme.GOLD)
	speaker_label.add_theme_font_size_override("font_size", 19)
	column.add_child(speaker_label)
	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.add_theme_font_size_override("font_size", 18)
	column.add_child(dialogue_label)


func _side_name(side: Side) -> String:
	match side:
		SIDE_LEFT: return "left"
		SIDE_TOP: return "top"
		SIDE_RIGHT: return "right"
	return "bottom"
