extends Node
## Keeps the floating names and prompts readable: they never overlap, never
## fill the screen up close, and one person never shows two prompts.

const VisibleSolids := preload("res://src/world/VisibleSolids.gd")
const TICK := 0.1 ## Seconds between tidy passes.
const TEXT_HEIGHT := 0.14 ## Metres.
const LARGEST := 0.024 ## Share of the screen's height one line may take.
const SMALLEST := 0.017
const FONT_SIZE := 24 ## About what shows on screen, so the letters stay sharp.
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
	_labels.assign(_labels.filter(func(l) -> bool: return is_instance_valid(l)))
	var candidates := _candidates(camera)
	for label in candidates:
		_resize(label, camera)
	var shown_rects: Array[Rect2] = []
	var shown_prompts: Array[Label3D] = []
	for label in _ordered(candidates, camera):
		label.offset.y = 0.0
		var rect := screen_rect(camera, label)
		var panel := _panel_over(rect)
		if panel and is_prompt(label.text):
			rect = _move_below(label, rect, panel)
			panel = null
		var hidden := panel != null or _is_too_far(label, camera) or _is_doubled(label, shown_prompts) \
			or shown_rects.any(func(other: Rect2) -> bool: return other.intersects(rect)) \
			or _is_behind_a_wall(label, camera)
		label.layers = 0 if hidden else LABEL_LAYER
		if hidden:
			continue
		shown_rects.append(rect)
		if is_prompt(label.text):
			shown_prompts.append(label)


## Collect billboard labels that are inside tree, visible, have text, and not behind camera.
func _candidates(camera: Camera3D) -> Array[Label3D]:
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
	return is_instance_valid(captain) and captain.global_position.distance_to(label.global_position) > PROMPT_RANGE


func _panel_over(rect: Rect2) -> Control:
	if not rect.has_area(): # Not drawn yet.
		return null
	for panel in hud:
		if panel.is_visible_in_tree() and panel.get_global_rect().intersects(rect):
			return panel
	return null


func _move_below(label: Label3D, rect: Rect2, panel: Control) -> Rect2:
	var moved := Rect2(Vector2(rect.position.x, panel.get_global_rect().end.y), rect.size)
	var text_pixels := label.get_aabb().size.y / label.pixel_size
	label.offset.y = (rect.position.y - moved.position.y) * text_pixels / rect.size.y
	return moved


## Prompts are left alone: they only show within reach.
func _is_behind_a_wall(label: Label3D, camera: Camera3D) -> bool:
	if is_prompt(label.text):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, label.global_position, VisibleSolids.CAMERA_LAYER)
	return not camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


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

	var size: Vector2 = Vector2(label.get_aabb().size.x, label.get_aabb().size.y) * label.global_basis.get_scale().y * pixels_per_metre

	return Rect2(centre - size / 2.0, size)


## A label is a prompt if its text contains "[E]" or begins with "E  " (E and two spaces).
static func is_prompt(text: String) -> bool:
	return text.contains("[E]") or text.begins_with("E  ")


## Distance between two positions measured flat (x and z only).
func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
