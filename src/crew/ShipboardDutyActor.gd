class_name ShipboardDutyActor
extends Node

## Lightweight procedural work animation for the authored Synty skeletons.
## It deliberately changes only a few pose bones, leaving the mesh, skin and
## relaxed idle handling owned by StoryNPC.
var actor: StoryNPC
var task: StringName = &"gunner"
var attached_prop: Node3D
var _skeleton: Skeleton3D
var _spine := -1
var _left_arm := -1
var _right_arm := -1
var _left_forearm := -1
var _right_forearm := -1
var _base_actor_position := Vector3.ZERO
var _base_prop_position := Vector3.ZERO
var _time := 0.0
var _action_pulse := 0.0
var _animation_player: AnimationPlayer


func setup(target_actor: StoryNPC, work_task: StringName, prop: Node3D = null) -> void:
	actor = target_actor
	task = work_task
	attached_prop = prop
	_base_actor_position = actor.position
	if is_instance_valid(attached_prop):
		_base_prop_position = attached_prop.position
	_skeleton = _find_skeleton(actor)
	if _skeleton:
		# Animated Mixamo bodies use Synty-style mixed case (spine_03, lowerarm_l);
		# older static prefabs used Spine_03 / LowerArm_L. Resolve either.
		_spine = _find_bone(["spine_03", "Spine_03", "spine_02", "Spine_02"])
		_left_arm = _find_bone(["UpperArm_L", "upperarm_l", "LeftArm", "mixamorig:LeftArm"])
		_right_arm = _find_bone(["UpperArm_R", "upperarm_r", "RightArm", "mixamorig:RightArm"])
		_left_forearm = _find_bone(["lowerarm_l", "LowerArm_L", "LeftForeArm", "mixamorig:LeftForeArm"])
		_right_forearm = _find_bone(["lowerarm_r", "LowerArm_R", "RightForeArm", "mixamorig:RightForeArm"])
	# Keep Idle playing — disabling AnimationPlayer resets the skeleton to bind
	# pose (classic T-pose). Arm work is layered after the clip each frame.
	if is_instance_valid(actor):
		actor.enable_ambient_fidgets = false
		_animation_player = actor.animation_player
		if _animation_player == null:
			_animation_player = _find_animation_player(actor)
		if _animation_player:
			_animation_player.active = true
			if _animation_player.has_animation(&"Idle"):
				_animation_player.play(&"Idle")
			elif _animation_player.has_animation(&"idle"):
				_animation_player.play(&"idle")
	# Run after AnimationPlayer so bone overrides stick this frame.
	process_priority = 100


func set_task(next_task: StringName) -> void:
	task = next_task


func trigger_action() -> void:
	_action_pulse = 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(actor) or not actor.visible:
		return
	_time += delta
	_action_pulse = maxf(_action_pulse - delta * 2.8, 0.0)
	var wave := sin(_time * _task_speed())
	var reach := _task_reach(wave)
	actor.position = _base_actor_position + Vector3(0.0, absf(wave) * 0.018, 0.0)
	_set_rotation(_spine, Quaternion(Vector3.RIGHT, reach.x))
	_set_rotation(_left_arm, Quaternion(Vector3.RIGHT, reach.y) * Quaternion(Vector3.FORWARD, 1.0))
	_set_rotation(_right_arm, Quaternion(Vector3.RIGHT, reach.z) * Quaternion(Vector3.FORWARD, -1.0))
	_set_rotation(_left_forearm, Quaternion(Vector3.RIGHT, -0.25 - absf(wave) * 0.35))
	_set_rotation(_right_forearm, Quaternion(Vector3.RIGHT, -0.25 - absf(wave) * 0.35))
	if is_instance_valid(attached_prop):
		attached_prop.position = _base_prop_position + Vector3(0.0, maxf(wave, 0.0) * 0.16, 0.0)


func _task_speed() -> float:
	match task:
		&"gunner": return 3.1 + _action_pulse * 4.0
		&"carpenter": return 6.4
		&"bailing": return 4.2
		&"galley": return 3.8
	return 2.0


func _task_reach(wave: float) -> Vector3:
	match task:
		&"gunner": return Vector3(0.18 + _action_pulse * 0.24, -0.25 + wave * 0.18, -0.25 - wave * 0.18)
		&"carpenter": return Vector3(0.28, -0.65 + wave * 0.48, -0.15)
		&"bailing": return Vector3(0.48 + wave * 0.12, -0.52, -0.52)
		&"galley": return Vector3(0.22, -0.38 + wave * 0.22, -0.38 - wave * 0.22)
	return Vector3.ZERO


func _set_rotation(bone: int, rotation: Quaternion) -> void:
	if _skeleton and bone >= 0:
		_skeleton.set_bone_pose_rotation(bone, rotation)


func _find_bone(candidates: Array) -> int:
	if _skeleton == null:
		return -1
	for candidate in candidates:
		var bone := _skeleton.find_bone(String(candidate))
		if bone >= 0:
			return bone
	return -1


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null
