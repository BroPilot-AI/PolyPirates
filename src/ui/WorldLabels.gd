extends Node
## Keeps the floating names and prompts readable: they never overlap, never
## fill the screen up close, and one person never shows two prompts.

const VisibleSolids := preload("res://src/world/VisibleSolids.gd")
const TICK := 0.1 ## Seconds between tidy passes.
const TEXT_HEIGHT := 0.14 ## Metres.
const LARGEST := 0.024 ## Share of the screen's height one line may take.
const SMALLEST := 0.017
const FONT_SIZE := 24 ## About what shows on screen, so the letters stay sharp.
const MAX_SCREEN_FONT := 104 ## Enough for the largest line at 4K.
const OUTLINE_SIZE := 8
const SIZE_STEP := 0.05
const NAME_RANGE := 25.0
const PROMPT_RANGE := 20.0 ## From the captain.
const FAR_GROUP := &"far_label" ## Labels read from a ship.
const FAR_RANGE := 120.0
const SAME_THING := 2.0 ## Metres.
const LABEL_LAYER := 1

var hud: Array[Control] = [] ## Screen panels: names hide behind them, prompts move below.
var captain: Node3D

var _labels: Array[Label3D] = []
var _timer: float = 0.0
var _sheet := Control.new() ## Under the HUD.


func _ready() -> void:
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_on_screen)
	add_child(_sheet)


## Collect every existing Label3D under root and connect node_added so later labels are collected too.
func setup(root: Node) -> void:
	var children: Array = root.find_children("*", "Label3D", true, false)
	for child in children:
		var label := child as Label3D
		if label:
			_labels.append(label)

	if is_inside_tree():
		get_tree().node_added.connect(_on_node_added)
	else:
		tree_entered.connect(func() -> void: get_tree().node_added.connect(_on_node_added), CONNECT_ONE_SHOT)


## Every TICK seconds, tidy labels using the current camera.
func _process(delta: float) -> void:
	_sheet.queue_redraw()
	_timer += delta
	if _timer >= TICK:
		_timer = 0.0
		var viewport := get_viewport()
		if viewport:
			var camera := viewport.get_camera_3d()
			tidy(camera)


## When a Label3D is added, collect it.
func _on_node_added(node: Node) -> void:
	if node is Label3D:
		var label := node as Label3D
		_labels.append(label)


## Main tidy pass: shrink, order, and hide labels that would overlap or be too far.
func tidy(camera: Camera3D) -> void:
	if not camera:
		return
	var world := get_parent() as WorldGame
	if world and ((world.coastal_director and world.coastal_director.dialogue_open) \
			or (world.story_director and world.story_director.attack_warning_left > 0.0)):
		for label in _labels:
			if is_instance_valid(label):
				label.layers = 0
		return
	# Reject out-of-range text before calculating font metrics and overlap.
	var candidates: Array[Label3D] = []
	for label in _candidates(camera):
		if _is_too_far(label, camera):
			label.layers = 0
			continue
		candidates.append(label)
		_resize(label, camera)
		_sharpen(label)
	var shown_rects: Array[Rect2] = []
	var shown_prompts: Array[Label3D] = []
	for label in _ordered(candidates, camera):
		label.offset.y = 0.0
		var rect := screen_rect(camera, label)
		var panel := _panel_over(rect)
		while panel and is_prompt(label.text):
			rect = _move_below(label, rect, panel)
			panel = _panel_over(rect)
		var hidden := panel != null or _is_doubled(label, shown_prompts) \
			or shown_rects.any(func(other: Rect2) -> bool: return other.intersects(rect)) \
			or _is_behind_a_wall(label, camera, rect)
		label.layers = 0 if hidden else LABEL_LAYER
		if hidden:
			continue
		shown_rects.append(rect)
		if is_prompt(label.text):
			shown_prompts.append(label)


## Collect billboard labels that are inside tree, visible, have text, and not behind camera.
func _candidates(camera: Camera3D) -> Array[Label3D]:
	_labels.assign(_labels.filter(func(l) -> bool: return is_instance_valid(l)))
	var candidates: Array[Label3D] = []
	for label in _labels:
		if not label.is_inside_tree():
			continue
		if label.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		if not label.is_visible_in_tree():
			continue
		if label.text.is_empty():
			continue
		if camera.is_position_behind(label.global_position):
			continue
		candidates.append(label)
	return candidates


## Every label is as tall as the next, and stays readable near and far.
func _resize(label: Label3D, camera: Camera3D) -> void:
	var distance := camera.global_position.distance_to(label.global_position)
	var screen := 2.0 * distance * tan(deg_to_rad(camera.fov) / 2.0) # Metres the screen covers at the label.
	var height := clampf(TEXT_HEIGHT, screen * SMALLEST, screen * LARGEST)
	label.font_size = FONT_SIZE
	label.outline_size = OUTLINE_SIZE
	var target := height / (FONT_SIZE * label.global_basis.get_scale().y)
	if absf(target / label.pixel_size - 1.0) > SIZE_STEP:
		label.pixel_size = target


## A name often moves with someone, and see-through letters smear when they move.
## Cut-out ones don't, but they can't show through things or be faint. The labels
## that must are drawn on the screen itself.
func _sharpen(label: Label3D) -> void:
	var cut_out := not is_prompt(label.text) and not label.is_in_group(FAR_GROUP) and label.modulate.a == 1.0
	label.transparency = 0.0 if cut_out else 1.0
	if cut_out:
		label.no_depth_test = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD


## The shown labels that are drawn on the screen.
func on_screen(camera: Camera3D) -> Array[Label3D]:
	return _candidates(camera).filter(func(label: Label3D) -> bool: return label.transparency == 1.0 and label.layers != 0)


## A prompt can cross the camera plane between tidy passes. Its projection can
## then be thousands of pixels tall. Bound it before caching any glyphs.
func _draw_scale(rect: Rect2, words: Vector2, offset_y: float, view: Rect2) -> float:
	if not rect.is_finite() or words.y <= 0.0:
		return 0.0
	var limit := minf(MAX_SCREEN_FONT, ceilf(view.size.y * LARGEST))
	var scale := minf(rect.size.y / words.y, limit / FONT_SIZE)
	var centre := rect.get_center() - Vector2(0.0, offset_y * scale)
	var size := words * scale
	return scale if Rect2(centre - size / 2.0, size).intersects(view) else 0.0


## Only partially visible prompts reach this edge correction. Leave room
## for the outline and keep a line wider than the window centred.
func _inset_prompt(centre: Vector2, size: Vector2, view: Rect2) -> Vector2:
	var room := ((view.size - size) / 2.0 - Vector2.ONE * 10.0).max(Vector2.ZERO)
	return centre.clamp(view.get_center() - room, view.get_center() + room)


func _draw_on_screen() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var view := get_viewport().get_visible_rect()
	for label in on_screen(camera):
		var rect := screen_rect(camera, label)
		var size := words_size(label)
		var scale := _draw_scale(rect, size, label.offset.y, view)
		if scale <= 0.0:
			continue
		var font := _font(label)
		var words := label.atr(label.text) # KeyNames puts the player's own buttons in.
		var letters := maxi(1, roundi(FONT_SIZE * scale)) # Never 0 in a tiny window.
		var measured := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, letters)
		var width := maxf(size.x * scale * 1.2, measured.x + 1.0)
		var centre := rect.get_center() - Vector2(0.0, label.offset.y * scale)
		if is_prompt(label.text):
			centre = _inset_prompt(centre, measured, view)
		var at := (centre - Vector2(width, measured.y) / 2.0).round()
		at.y += font.get_ascent(letters)
		_sheet.draw_multiline_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, width, letters, -1, roundi(OUTLINE_SIZE * scale), label.outline_modulate)
		_sheet.draw_multiline_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, width, letters, -1, label.modulate)


## Order candidates: prompts first (by text length desc, then distance asc), then names (by distance asc).
func _ordered(labels: Array[Label3D], camera: Camera3D) -> Array[Label3D]:
	var prompts: Array[Label3D] = []
	var names: Array[Label3D] = []

	for label in labels:
		if is_prompt(label.text):
			prompts.append(label)
		else:
			names.append(label)

	prompts.sort_custom(func(a: Label3D, b: Label3D) -> bool:
		var len_a := a.text.length()
		var len_b := b.text.length()
		if len_a != len_b:
			return len_a > len_b
		return camera.global_position.distance_to(a.global_position) < camera.global_position.distance_to(b.global_position))

	names.sort_custom(func(a: Label3D, b: Label3D) -> bool:
		return camera.global_position.distance_to(a.global_position) < camera.global_position.distance_to(b.global_position))

	var ordered: Array[Label3D] = []
	ordered.append_array(prompts)
	ordered.append_array(names)
	return ordered


func _is_too_far(label: Label3D, camera: Camera3D) -> bool:
	if label.is_in_group(FAR_GROUP):
		return camera.global_position.distance_to(label.global_position) > FAR_RANGE
	if not is_prompt(label.text):
		return camera.global_position.distance_to(label.global_position) > NAME_RANGE
	# A detached view must not show a prompt back on the captain's shore.
	if camera.global_position.distance_to(label.global_position) > PROMPT_RANGE + NAME_RANGE:
		return true
	return is_instance_valid(captain) and captain.global_position.distance_to(label.global_position) > PROMPT_RANGE


func _panel_over(rect: Rect2) -> Control:
	for panel in hud:
		if panel.is_visible_in_tree() and panel.get_global_rect().intersects(rect):
			return panel
	return null


func _move_below(label: Label3D, rect: Rect2, panel: Control) -> Rect2:
	var moved := Rect2(Vector2(rect.position.x, panel.get_global_rect().end.y), rect.size)
	label.offset.y += (rect.position.y - moved.position.y) * words_size(label).y / rect.size.y
	return moved


## Prompts are left alone: they only show within reach.
func _is_behind_a_wall(label: Label3D, camera: Camera3D, rect: Rect2) -> bool:
	if is_prompt(label.text):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, label.global_position, VisibleSolids.CAMERA_LAYER)
	var space := camera.get_world_3d().direct_space_state
	if not space.intersect_ray(ray).is_empty():
		return true
	# A narrow pier post can clip a word while leaving the central ray clear.
	var depth := -camera.to_local(label.global_position).z
	for side in [-0.44, 0.44]:
		var pixel := rect.get_center() + Vector2(rect.size.x * side, 0)
		ray.to = camera.project_position(pixel, depth)
		if not space.intersect_ray(ray).is_empty():
			return true
	return false


## A prompt beside a shown prompt, or a name that a prompt beside it already gives.
func _is_doubled(label: Label3D, shown: Array[Label3D]) -> bool:
	for other in shown:
		if _flat_distance(label.global_position, other.global_position) > SAME_THING:
			continue
		if is_prompt(label.text) or other.text.to_upper().contains(label.text.to_upper()):
			return true
	return false


## Calculate the screen rectangle for a label.
func screen_rect(camera: Camera3D, label: Label3D) -> Rect2:
	var centre: Vector2 = camera.unproject_position(label.global_position)
	var pixels_per_metre: float = centre.distance_to(camera.unproject_position(label.global_position + camera.global_basis.y))

	var size := words_size(label) * label.pixel_size * label.global_basis.get_scale().y * pixels_per_metre

	return Rect2(centre - size / 2.0, size)


## In the label's own pixels. Not from get_aabb(): that is a cube, as tall as the words are wide.
func words_size(label: Label3D) -> Vector2:
	return _font(label).get_multiline_string_size(label.atr(label.text), HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size)


func _font(label: Label3D) -> Font:
	return label.font if label.font else _sheet.get_theme_font(&"font", &"Label3D")


## A label is a prompt if its text contains "[E]" or begins with "E  " (E and two spaces).
static func is_prompt(text: String) -> bool:
	return text.contains("[E]") or text.begins_with("E  ")


## Distance between two positions measured flat (x and z only).
func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
