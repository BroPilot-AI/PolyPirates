class_name RagdollService
extends RefCounted

## Runtime ragdoll builder for the shared 48-bone Synty/Mixamo-compatible rig.
## Godot 4.7's PhysicalBoneSimulator3D is the supported owner of physical
## bones; the deprecated Skeleton3D convenience API is intentionally avoided.

const BoneScript := preload("res://src/combat/RagdollPhysicalBone.gd")

const BODY_SPECS: Array[Dictionary] = [
	{"bone": &"Pelvis", "child": &"spine_01", "radius": 0.2, "mass": 7.0, "root": true},
	{"bone": &"spine_01", "child": &"spine_02", "radius": 0.19, "mass": 4.0},
	{"bone": &"spine_02", "child": &"spine_03", "radius": 0.2, "mass": 4.5},
	{"bone": &"spine_03", "child": &"neck_01", "radius": 0.2, "mass": 4.0},
	{"bone": &"head", "child": &"", "radius": 0.18, "mass": 2.8, "length": 0.32},
	{"bone": &"UpperArm_L", "child": &"lowerarm_l", "radius": 0.105, "mass": 1.8},
	{"bone": &"lowerarm_l", "child": &"Hand_L", "radius": 0.09, "mass": 1.3},
	{"bone": &"UpperArm_R", "child": &"lowerarm_r", "radius": 0.105, "mass": 1.8},
	{"bone": &"lowerarm_r", "child": &"Hand_R", "radius": 0.09, "mass": 1.3},
	{"bone": &"Thigh_L", "child": &"calf_l", "radius": 0.14, "mass": 3.8},
	{"bone": &"calf_l", "child": &"Foot_L", "radius": 0.115, "mass": 2.2},
	{"bone": &"Thigh_R", "child": &"calf_r", "radius": 0.14, "mass": 3.8},
	{"bone": &"calf_r", "child": &"Foot_R", "radius": 0.115, "mass": 2.2},
]


static func activate(
		character: CharacterBody3D,
		model: Node3D,
		attacker: Node = null,
		impact_strength: float = 4.0,
) -> bool:
	if not is_instance_valid(character) or not is_instance_valid(model):
		return false
	# Some authored characters replace the animated rig with a visible static
	# Synty prefab (notably skeletons). Never simulate an intentionally hidden rig.
	if not model.visible:
		return false
	var skeleton := find_skeleton(model)
	if skeleton == null:
		return false
	_stop_animation(model)
	var simulator := _get_or_build_simulator(skeleton)
	if simulator == null or simulator.get_child_count() < 2:
		return false
	simulator.active = true
	simulator.physical_bones_start_simulation()
	await character.get_tree().physics_frame
	if not is_instance_valid(character) or not is_instance_valid(simulator):
		return false
	_apply_death_impulse(simulator, character, attacker, impact_strength)
	return true


static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := find_skeleton(child)
		if found != null:
			return found
	return null


static func get_supported_bone_names(skeleton: Skeleton3D) -> Array[StringName]:
	var names: Array[StringName] = []
	if skeleton == null:
		return names
	for spec in BODY_SPECS:
		var bone_name := StringName(spec.get("bone", &""))
		if skeleton.find_bone(bone_name) >= 0:
			names.append(bone_name)
	return names


static func calculate_impulse(
		victim_position: Vector3,
		attacker_position: Vector3,
		impact_strength: float,
) -> Vector3:
	var direction := victim_position - attacker_position
	direction.y = maxf(direction.y, 0.0) + 0.32
	if direction.length_squared() < 0.001:
		direction = Vector3(0.0, 0.35, 1.0)
	return direction.normalized() * clampf(impact_strength, 2.0, 10.0)


static func _get_or_build_simulator(skeleton: Skeleton3D) -> PhysicalBoneSimulator3D:
	for child in skeleton.get_children():
		if child is PhysicalBoneSimulator3D:
			return child as PhysicalBoneSimulator3D
	var simulator := PhysicalBoneSimulator3D.new()
	simulator.name = "RuntimeRagdoll"
	skeleton.add_child(simulator)
	for spec in BODY_SPECS:
		_build_physical_bone(skeleton, simulator, spec)
	return simulator


static func _build_physical_bone(
		skeleton: Skeleton3D,
		simulator: PhysicalBoneSimulator3D,
		spec: Dictionary,
) -> void:
	var bone_name := StringName(spec.get("bone", &""))
	var bone_index := skeleton.find_bone(bone_name)
	if bone_index < 0:
		return
	var physical_bone := BoneScript.new() as RagdollPhysicalBone
	physical_bone.name = "Physical Bone %s" % String(bone_name)
	simulator.add_child(physical_bone)
	physical_bone.bone_name = bone_name
	physical_bone.mass = float(spec.get("mass", 2.0))
	physical_bone.friction = 0.78
	physical_bone.bounce = 0.05
	physical_bone.linear_damp = 0.65
	physical_bone.angular_damp = 1.15
	physical_bone.can_sleep = true
	# Corpse layer 8: out of live-combatant queries (layer 2) so a fresh ragdoll
	# cannot crowd live targets from the player's melee sweep.
	physical_bone.collision_layer = 8
	physical_bone.collision_mask = 1
	var segment := _get_segment_vector(skeleton, bone_index, spec)
	# The rig is authored in centimetres under a 0.01 node; physics is in metres.
	var unit := skeleton.global_basis.get_scale().x
	var length := segment.length() * unit
	var direction := segment.normalized() if segment.length_squared() > 0.0001 else Vector3.UP
	physical_bone.body_offset = Transform3D(
		Basis(Quaternion(Vector3.UP, direction)).scaled(Vector3.ONE / unit),
		direction * length * 0.5 / unit,
	)
	# After body_offset: Godot builds the joint frame here and never refreshes it.
	physical_bone.joint_type = PhysicalBone3D.JOINT_TYPE_NONE \
			if bool(spec.get("root", false)) else PhysicalBone3D.JOINT_TYPE_CONE
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	var radius := float(spec.get("radius", 0.12))
	capsule.radius = radius
	capsule.height = maxf(length, radius * 2.05)
	collider.shape = capsule
	physical_bone.add_child(collider)


static func _get_segment_vector(
		skeleton: Skeleton3D,
		bone_index: int,
		spec: Dictionary,
) -> Vector3:
	var child_name := StringName(spec.get("child", &""))
	var child_index := skeleton.find_bone(child_name) if child_name != &"" else -1
	if child_index < 0:
		return Vector3.UP * float(spec.get("length", 0.28)) / skeleton.global_basis.get_scale().x
	var bone_rest := skeleton.get_bone_global_rest(bone_index)
	var child_origin := skeleton.get_bone_global_rest(child_index).origin
	return bone_rest.affine_inverse() * child_origin


static func _apply_death_impulse(
		simulator: PhysicalBoneSimulator3D,
		character: CharacterBody3D,
		attacker: Node,
		impact_strength: float,
) -> void:
	var attacker_position := character.global_position - character.global_basis.z
	if is_instance_valid(attacker) and attacker is Node3D:
		attacker_position = (attacker as Node3D).global_position
	var impulse := calculate_impulse(character.global_position, attacker_position, impact_strength)
	for child in simulator.get_children():
		if not child is PhysicalBone3D:
			continue
		var physical_bone := child as PhysicalBone3D
		if physical_bone.bone_name == &"Pelvis":
			physical_bone.apply_impulse(impulse, Vector3(0.0, 0.15, 0.0))
		elif physical_bone.bone_name == &"spine_02":
			physical_bone.apply_central_impulse(impulse * 0.55)


static func _stop_animation(node: Node) -> void:
	if node is AnimationPlayer:
		var player := node as AnimationPlayer
		player.stop(false)
		player.active = false
	for child in node.get_children():
		_stop_animation(child)
