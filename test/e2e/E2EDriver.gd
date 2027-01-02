class_name E2EDriver
extends RefCounted

## Input-driven E2E playtest helpers. NOTE: melee is RIGHT mouse in this
## project (LMB is shoot). Every interaction goes through
## Input.parse_input_event — the same path a human's keyboard uses — so these
## runs exercise real input handling, not direct method calls. Milestones are
## printed so a failed soak run shows exactly which beat broke.

var tree: SceneTree
var failures: Array[String] = []
var _milestone_count := 0
var _frames_seen := 0
var _broken_bodies := {}
var _watched: Dictionary[Node3D, bool] = {}


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree
	# Track additions and removals, including bodies spawned after a reload.
	# Walking every node twice every 15 ticks dominated the harbor timing.
	for type: String in ["RigidBody3D", "PhysicalBone3D"]:
		for body in tree.root.find_children("*", type, true, false):
			_watch_body(body)
	tree.node_added.connect(_watch_body)
	tree.node_removed.connect(_forget_body)
	tree.physics_frame.connect(_check_bodies_are_finite)


func _watch_body(node: Node) -> void:
	if node is RigidBody3D or node is PhysicalBone3D:
		_watched[node as Node3D] = true


func _forget_body(node: Node) -> void:
	if node is RigidBody3D or node is PhysicalBone3D:
		_watched.erase(node as Node3D)


## Names the first bodies whose transform goes NaN/inf, which otherwise only shows
## up as an engine error flood with no culprit.
func _check_bodies_are_finite() -> void:
	_frames_seen += 1
	if _frames_seen % 15 != 0:
		return
	for body in _watched:
		if body.global_transform.is_finite() or _broken_bodies.has(body.get_instance_id()):
			continue
		_broken_bodies[body.get_instance_id()] = true
		expect(false, "non-finite transform on %s" % body.get_path())


func milestone(text: String) -> void:
	_milestone_count += 1
	print("E2E_MILESTONE %02d %s" % [_milestone_count, text])


func expect(condition: bool, message: String) -> bool:
	if not condition:
		failures.append(message)
		push_error("E2E: %s" % message)
	return condition


func tap_key(keycode: Key, hold_frames: int = 2) -> void:
	var press := InputEventKey.new()
	press.keycode = keycode
	press.physical_keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	for frame in range(hold_frames):
		await tree.physics_frame
	await _input_delivered()
	var release := InputEventKey.new()
	release.keycode = keycode
	release.physical_keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)
	await tree.physics_frame
	await _input_delivered()


## Parsed events only reach the game at the start of a rendered frame, and a busy
## machine fits several physics frames into one, so waiting on physics isn't enough.
func _input_delivered() -> void:
	await tree.process_frame
	await tree.process_frame


func hold_action(action: StringName, frames: int) -> void:
	Input.action_press(action)
	for frame in range(frames):
		await tree.physics_frame
	Input.action_release(action)
	await tree.physics_frame


func tap_action(action: StringName) -> void:
	await hold_action(action, 2)


func click_attack(times: int = 1, frames_between: int = 12, button: MouseButton = MOUSE_BUTTON_RIGHT) -> void:
	# Click screen-center: a (0,0) mouse event lands inside the HUD's top-left
	# panel and gets swallowed as GUI input before gameplay ever sees it.
	var center := Vector2(tree.root.size) * 0.5
	for attack in range(times):
		var press := InputEventMouseButton.new()
		press.button_index = button
		press.pressed = true
		press.position = center
		press.global_position = center
		Input.parse_input_event(press)
		await tree.physics_frame
		var release := InputEventMouseButton.new()
		release.button_index = button
		release.pressed = false
		release.position = center
		release.global_position = center
		Input.parse_input_event(release)
		for frame in range(frames_between):
			await tree.physics_frame


## Await a condition with a frame budget; returns whether it came true.
func wait_until(predicate: Callable, timeout_frames: int, label: String) -> bool:
	for frame in range(timeout_frames):
		if predicate.call():
			return true
		await tree.physics_frame
	failures.append("timeout waiting for: %s" % label)
	push_error("E2E TIMEOUT: %s" % label)
	return false


func finish(name: String, world: Node) -> void:
	# Audit the live set once outside the measured voyage.
	for type: String in ["RigidBody3D", "PhysicalBone3D"]:
		for body in tree.root.find_children("*", type, true, false):
			expect(_watched.has(body as Node3D), "untracked physics body %s" % body.get_path())
	tree.physics_frame.disconnect(_check_bodies_are_finite)
	tree.node_added.disconnect(_watch_body)
	tree.node_removed.disconnect(_forget_body)
	_watched.clear()
	if failures.is_empty():
		print("%s: PASS" % name)
	else:
		print("%s: FAIL (%d failures)" % [name, failures.size()])
	if is_instance_valid(world):
		world.queue_free()
	await tree.process_frame
