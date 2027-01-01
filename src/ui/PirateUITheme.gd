class_name PirateUITheme
extends RefCounted

## Shared UI skin: light "glass" panels with thin gold borders over the 3D
## world, parchment/gold/ink palette, and Kenney RPG bar art kept for identity.
## Keeping every reachable interface on one theme prevents story, tutorial, and
## sandbox screens from drifting back to Godot's default controls.

const ASSET_ROOT := "res://Assets/kenney/ui_rpg_expansion/PNG/"
const HEALTH_BAR_TEXTURE := ASSET_ROOT + "barRed_horizontalMid.png"
const BREATH_BAR_TEXTURE := ASSET_ROOT + "barBlue_horizontalBlue.png"
const BAR_BACK_TEXTURE := ASSET_ROOT + "barBack_horizontalMid.png"

const PARCHMENT := Color("f4dfae")
const INK := Color("34251b")
const GOLD := Color("f2bd4b")
const SEA_BLUE := Color("7dd7e8")

const GLASS_BG := Color(0.05, 0.08, 0.11, 0.66)
const GLASS_BORDER := Color(0.86, 0.7, 0.32, 0.5)


static func create_theme() -> Theme:
	var result := Theme.new()
	result.set_stylebox("panel", "PanelContainer", panel_style())
	result.set_stylebox("normal", "Button", _button_style(Color(0.09, 0.13, 0.17, 0.85), Color(0.86, 0.7, 0.32, 0.45)))
	result.set_stylebox("hover", "Button", _button_style(Color(0.13, 0.18, 0.23, 0.9), Color(0.95, 0.78, 0.36, 0.8)))
	result.set_stylebox("focus", "Button", _focus_style())
	result.set_stylebox("pressed", "Button", _button_style(Color(0.83, 0.66, 0.3, 0.92), Color(0.95, 0.78, 0.36, 0.9)))
	result.set_stylebox("hover_pressed", "Button", result.get_stylebox("pressed", "Button"))
	result.set_stylebox("disabled", "Button", _button_style(Color(0.07, 0.1, 0.13, 0.6), Color(0.86, 0.7, 0.32, 0.18)))
	result.set_stylebox("background", "ProgressBar", _texture_style(BAR_BACK_TEXTURE, 9.0, 5.0))
	result.set_stylebox("fill", "ProgressBar", _texture_style(HEALTH_BAR_TEXTURE, 9.0, 5.0))
	result.set_color("font_color", "ProgressBar", PARCHMENT)
	result.set_color("font_outline_color", "ProgressBar", INK)
	result.set_constant("outline_size", "ProgressBar", 3)
	result.set_color("font_color", "Label", PARCHMENT)
	result.set_color("font_shadow_color", "Label", Color(0.05, 0.03, 0.02, 0.8))
	result.set_constant("shadow_offset_x", "Label", 1)
	result.set_constant("shadow_offset_y", "Label", 2)
	result.set_color("font_color", "Button", PARCHMENT)
	result.set_color("font_hover_color", "Button", GOLD)
	result.set_color("font_pressed_color", "Button", INK)
	result.set_color("font_hover_pressed_color", "Button", INK)
	result.set_color("font_disabled_color", "Button", Color(PARCHMENT, 0.45))
	result.set_font_size("font_size", "Button", 17)
	return result


static func apply(root: Control) -> void:
	root.theme = create_theme()
	root.set_meta("kenney_rpg_ui", true)


## Keep the original desktop dimensions when they fit. Reflow the contents on resize.
static func fit_dialog(root: Control, panel: Control, preferred: Vector2) -> void:
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var resize := func() -> void:
		var half := (preferred.min(root.size - Vector2(24, 24)) * 0.5).floor()
		panel.offset_left = -half.x
		panel.offset_right = half.x
		panel.offset_top = -half.y
		panel.offset_bottom = half.y
	root.resized.connect(resize)
	resize.call()


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = GLASS_BG
	style.border_color = GLASS_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 14.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 10.0)
	return style


static func inset_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.06, 0.5)
	style.border_color = Color(0.86, 0.7, 0.32, 0.22)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10.0)
	return style


static func bar_fill_style(texture_path: String) -> StyleBoxTexture:
	return _texture_style(texture_path, 9.0, 5.0)


static func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 18.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 9.0)
	return style


static func _focus_style() -> StyleBoxFlat:
	var style := _button_style(Color.TRANSPARENT, GOLD)
	style.draw_center = false
	style.set_border_width_all(2)
	return style


static func _texture_style(path: String, patch: float, content: float) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(path) as Texture2D
	style.draw_center = true
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, patch)
		style.set_content_margin(side, content)
	return style
