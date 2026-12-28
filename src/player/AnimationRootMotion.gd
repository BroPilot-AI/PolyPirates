class_name AnimationRootMotion
extends RefCounted
## Strips residual Mixamo root translation/rotation so in-place locomotion loops
## cleanly and idle↔walk does not snap or moonwalk.
##
## Mixamo FBX clips often keep travel on the armature Root empty. After glTF
## export that becomes POSITION (and sometimes ROTATION) tracks on "Root".
## Different clips also park Root at different rest poses; leaving those offsets
## makes the mesh teleport on every clip swap and read as "walking backwards".

## Swimming clips: the player's water code places the body, so their authored
## height would be added a second time. They are only raised to the surface.
const PLACED_BY_CODE: Array[StringName] = [&"swim", &"tread_water"]
## Clips whose pose is carried by the Root rotation: they keep it, turned to face
## the standing way.
const AUTHORED_TURN: Array[StringName] = [
	&"pistol_death", &"sword_duel_lose", &"swim", &"tread_water", &"swim_to_edge",
]
## Degrees that the standing way leaves the gun to the left of the nose in the clips
## that aim or fire it: they stand turned by that much, so it points ahead.
const AIM_TURN := {
	&"pistol_idle": 54.0, &"pistol_fire": 17.0,
	&"rifle_aim": 82.0, &"rifle_fire": 57.0, &"rifle_fire_alt": 50.0,
}
## Clips that rest on whatever part of the body is lowest, not only the feet.
const LIES_DOWN: Array[StringName] = [&"pistol_death", &"sword_duel_lose", &"swim_to_edge"]
## Strides and jumps leave the floor on purpose. Every other clip
## keeps its lowest foot on it frame by frame.
const KEEPS_FLIGHT: Array[StringName] = [
	&"run", &"sword_run", &"pistol_run_forward", &"pistol_run_backward",
	&"rifle_run_forward", &"rifle_run_backward", &"Run", &"jump", &"fall", &"land",
	&"pistol_jump", &"Jump",
	&"pistol_strafe_left", &"pistol_strafe_right", &"rifle_strafe_left",
	&"rifle_strafe_right", &"StrafeLeft", &"StrafeRight",
]
const GROUND_FEET: Array[String] = ["Foot_R", "ball_r", "toes_r", "Foot_L", "ball_l", "toes_l"]
const BODY_BONES: Array[String] = [
	"Pelvis", "spine_01", "spine_03", "neck_01", "head", "UpperArm_L", "UpperArm_R",
	"lowerarm_l", "lowerarm_r", "Hand_L", "Hand_R", "calf_l", "calf_r",
]
## How far the skin reaches below those bones.
const BODY_THICKNESS := 0.1
## Lowest the head bone gets over the body origin while swimming: the player's water
## code holds the origin 0.65 under the surface. The crawl lies in the water, so its
## face dips between strokes.
const SWIM_HEAD_HEIGHT := {&"swim": 0.5, &"tread_water": 0.72}
const GROUND_STEP := 1.0 / 30.0
const GROUNDED_META := &"root_grounded"


static func pin_horizontal_root(animation: Animation) -> void:
	pin_root_pose(animation, Quaternion.IDENTITY, false)


static func pin_root_pose(
	animation: Animation,
	canonical_rotation: Quaternion,
	apply_rotation: bool,
	keep_height: bool = true,
	keep_turn: bool = false
) -> void:
	if animation == null:
		return
	for track_index in range(animation.get_track_count()):
		if not is_root_path(String(animation.track_get_path(track_index))):
			continue
		var track_type := animation.track_get_type(track_index)
		var facing := Quaternion.IDENTITY
		if keep_turn and track_type == Animation.TYPE_ROTATION_3D:
			facing = _facing_fix(animation.track_get_key_value(track_index, 0), canonical_rotation)
		for key_index in range(animation.track_get_key_count(track_index)):
			if track_type == Animation.TYPE_POSITION_3D:
				var authored: Vector3 = animation.track_get_key_value(track_index, key_index)
				var height := authored.y if keep_height else 0.0
				animation.track_set_key_value(track_index, key_index, Vector3(0.0, height, 0.0))
			elif apply_rotation and track_type == Animation.TYPE_ROTATION_3D:
				var turn := canonical_rotation
				if keep_turn:
					turn = facing * (animation.track_get_key_value(track_index, key_index) as Quaternion)
				animation.track_set_key_value(track_index, key_index, turn)


## The yaw that turns a clip which opens facing elsewhere back to the standing way.
static func _facing_fix(first: Quaternion, standing: Quaternion) -> Quaternion:
	var delta := first * standing.inverse()
	if Vector2(delta.y, delta.w).length() < 0.001:
		return Quaternion.IDENTITY
	return Quaternion(0.0, delta.y, 0.0, delta.w).normalized().inverse()


static func pin_horizontal_root_on_player(
	animation_player: AnimationPlayer,
	animation_names: Array
) -> void:
	if animation_player == null:
		return
	var canonical_rotation := _extract_root_rotation(animation_player, animation_names)
	var base := animation_player.get_node_or_null(animation_player.root_node)
	var skeletons: Array = base.find_children("*", "Skeleton3D", true, false) if base else []
	for animation_name in animation_names:
		var name := StringName(animation_name)
		if not animation_player.has_animation(name):
			continue
		var animation := animation_player.get_animation(name)
		# Actors share these clips: pinning again would undo where the first one set them.
		if animation.has_meta(GROUNDED_META):
			continue
		var keep_height := not name in PLACED_BY_CODE
		var aim := Quaternion(Vector3.UP, -deg_to_rad(AIM_TURN.get(name, 0.0)))
		pin_root_pose(animation, aim * canonical_rotation, true, keep_height, name in AUTHORED_TURN)
		if not skeletons.is_empty():
			_ground_clip(animation, name, base, skeletons[0])


## The imported clips froze the hips' vertical travel, so the authored root height
## only fits some frames. Put the lowest foot (or, lying down, the lowest part of
## the body) back on the floor; a clip with flight keeps its air and only loses what
## sinks, or floats from start to end. A swimming clip is raised to the surface.
static func _ground_clip(animation: Animation, name: StringName, base: Node, skeleton: Skeleton3D) -> void:
	var root := skeleton.get_parent() as Node3D
	var track := animation.find_track(base.get_path_to(root), Animation.TYPE_POSITION_3D)
	# "fall" is in the air from start to end.
	if track < 0 or name == &"fall" or animation.has_meta(GROUNDED_META):
		return
	animation.set_meta(GROUNDED_META, true)
	var allowances := _allowances(name, root, skeleton)
	var heights := _lowest_heights(animation, base, skeleton, allowances)
	var drops: Array = heights
	if name in PLACED_BY_CODE:
		drops = []
		drops.resize(heights.size())
		drops.fill(heights.min() - SWIM_HEAD_HEIGHT[name])
	elif name in KEEPS_FLIGHT:
		var drop := maxf(heights.min(), 0.0)
		drops = heights.map(func(height: float) -> float: return minf(height, drop))
	# Tipping level about the feet throws a swimmer ahead of the body that carries him.
	var lead := Vector3.ZERO
	if name in PLACED_BY_CODE:
		lead = _mean_flat_offset(animation, base, skeleton, "spine_01")
	var keys: Array[Vector3] = []
	for index in drops.size():
		var time := minf(index * GROUND_STEP, animation.length)
		var position := animation.position_track_interpolate(track, time)
		position -= lead + Vector3.UP * drops[index]
		keys.append(position)
	for key_index in range(animation.track_get_key_count(track) - 1, -1, -1):
		animation.track_remove_key(track, key_index)
	for index in keys.size():
		animation.position_track_insert_key(track, minf(index * GROUND_STEP, animation.length), keys[index])


## Where the bone sits beside and ahead of the body origin, averaged over the clip.
static func _mean_flat_offset(
	animation: Animation,
	base: Node,
	skeleton: Skeleton3D,
	bone_name: String
) -> Vector3:
	var root := skeleton.get_parent() as Node3D
	var rotation_track := animation.find_track(base.get_path_to(root), Animation.TYPE_ROTATION_3D)
	var chain := _bone_chain(animation, String(base.get_path_to(skeleton)), skeleton, skeleton.find_bone(bone_name))
	var steps := ceili(animation.length / GROUND_STEP) + 1
	var total := Vector3.ZERO
	for index in steps:
		var time := minf(index * GROUND_STEP, animation.length)
		var turn := root.quaternion
		if rotation_track >= 0:
			turn = animation.rotation_track_interpolate(rotation_track, time)
		total += Basis(turn).scaled_local(root.scale) * _chain_origin(animation, chain, time)
	return Vector3(total.x, 0.0, total.z) / steps


## The bones that may touch down in this clip, each with the height over the floor
## at which it does.
static func _allowances(name: StringName, root: Node3D, skeleton: Skeleton3D) -> Dictionary:
	if name in PLACED_BY_CODE:
		return {skeleton.find_bone("head"): 0.0}
	var rest_floor := INF
	for bone_name in GROUND_FEET:
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0:
			rest_floor = minf(rest_floor, (root.transform * skeleton.get_bone_global_rest(bone).origin).y)
	var allowances := {}
	for bone_name in GROUND_FEET:
		allowances[skeleton.find_bone(bone_name)] = rest_floor
	if name in LIES_DOWN:
		for bone_name in BODY_BONES:
			allowances[skeleton.find_bone(bone_name)] = BODY_THICKNESS
	allowances.erase(-1)
	return allowances


## Height of the lowest of those bones over its allowance, one entry per GROUND_STEP.
static func _lowest_heights(
	animation: Animation,
	base: Node,
	skeleton: Skeleton3D,
	allowances: Dictionary
) -> Array:
	var root := skeleton.get_parent() as Node3D
	var path := base.get_path_to(root)
	var position_track := animation.find_track(path, Animation.TYPE_POSITION_3D)
	var rotation_track := animation.find_track(path, Animation.TYPE_ROTATION_3D)
	var chains := {}
	for bone: int in allowances:
		chains[bone] = _bone_chain(animation, String(base.get_path_to(skeleton)), skeleton, bone)
	var heights: Array = []
	for index in ceili(animation.length / GROUND_STEP) + 1:
		var time := minf(index * GROUND_STEP, animation.length)
		var turn := root.quaternion
		if rotation_track >= 0:
			turn = animation.rotation_track_interpolate(rotation_track, time)
		var root_basis := Basis(turn).scaled_local(root.scale)
		var lowest := INF
		for bone: int in chains:
			var height := (root_basis * _chain_origin(animation, chains[bone], time)).y
			lowest = minf(lowest, height - allowances[bone])
		heights.append(lowest + animation.position_track_interpolate(position_track, time).y)
	return heights


## Links from the hips down to the bone, each with its rest pose and tracks.
static func _bone_chain(animation: Animation, skeleton_path: String, skeleton: Skeleton3D, bone: int) -> Array:
	var chain: Array = []
	while bone >= 0:
		var path := NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)])
		chain.push_front([
			skeleton.get_bone_rest(bone),
			animation.find_track(path, Animation.TYPE_POSITION_3D),
			animation.find_track(path, Animation.TYPE_ROTATION_3D),
		])
		bone = skeleton.get_bone_parent(bone)
	return chain


static func _chain_origin(animation: Animation, chain: Array, time: float) -> Vector3:
	var pose := Transform3D.IDENTITY
	for link: Array in chain:
		var rest: Transform3D = link[0]
		var position := rest.origin
		var turn := rest.basis.get_rotation_quaternion()
		if link[1] >= 0:
			position = animation.position_track_interpolate(link[1], time)
		if link[2] >= 0:
			turn = animation.rotation_track_interpolate(link[2], time)
		pose *= Transform3D(Basis(turn).scaled_local(rest.basis.get_scale()), position)
	return pose.origin


static func _extract_root_rotation(animation_player: AnimationPlayer, preferred_names: Array) -> Quaternion:
	## Idle comes first whatever the caller passes: actors share these clips, and
	## the grounding below only holds while they all stand them up the same way.
	var probe_order: Array = ["idle", "Idle", "idle_2", "Idle2", "walk", "Walk"]
	probe_order.append_array(preferred_names)
	for probe in probe_order:
		var name := StringName(probe)
		if not animation_player.has_animation(name):
			continue
		var animation := animation_player.get_animation(name)
		for track_index in range(animation.get_track_count()):
			if animation.track_get_type(track_index) != Animation.TYPE_ROTATION_3D:
				continue
			if not is_root_path(String(animation.track_get_path(track_index))):
				continue
			if animation.track_get_key_count(track_index) < 1:
				continue
			return animation.track_get_key_value(track_index, 0) as Quaternion
	return Quaternion.IDENTITY


static func is_root_position_path(path: String) -> bool:
	return is_root_path(path)


static func is_root_path(path: String) -> bool:
	if path == "Root" or path.ends_with("/Root"):
		return true
	if path == "." or path.is_empty():
		return false
	if path.ends_with(":Pelvis") or path.ends_with(":Hips"):
		return true
	if path.ends_with(":mixamorig:Hips") or path.ends_with(":mixamorig_Hips"):
		return true
	return false


static func measure_planar_root_delta(animation: Animation) -> float:
	if animation == null:
		return 0.0
	var max_delta := 0.0
	for track_index in range(animation.get_track_count()):
		if animation.track_get_type(track_index) != Animation.TYPE_POSITION_3D:
			continue
		if not is_root_path(String(animation.track_get_path(track_index))):
			continue
		var key_count := animation.track_get_key_count(track_index)
		if key_count < 2:
			continue
		var base: Vector3 = animation.track_get_key_value(track_index, 0)
		for key_index in range(key_count):
			var value: Vector3 = animation.track_get_key_value(track_index, key_index)
			var planar := Vector2(value.x - base.x, value.z - base.z).length()
			max_delta = maxf(max_delta, planar)
	return max_delta


static func measure_root_rotation_spread(animation_player: AnimationPlayer, animation_names: Array) -> float:
	## Max angle between Root rotations across clips (should be ~0 after pin).
	if animation_player == null:
		return 0.0
	var rotations: Array[Quaternion] = []
	for animation_name in animation_names:
		var name := StringName(animation_name)
		if not animation_player.has_animation(name):
			continue
		var animation := animation_player.get_animation(name)
		for track_index in range(animation.get_track_count()):
			if animation.track_get_type(track_index) != Animation.TYPE_ROTATION_3D:
				continue
			if not is_root_path(String(animation.track_get_path(track_index))):
				continue
			if animation.track_get_key_count(track_index) < 1:
				continue
			rotations.append(animation.track_get_key_value(track_index, 0) as Quaternion)
			break
	if rotations.size() < 2:
		return 0.0
	var max_angle := 0.0
	for i in range(rotations.size()):
		for j in range(i + 1, rotations.size()):
			max_angle = maxf(max_angle, rotations[i].angle_to(rotations[j]))
	return max_angle
