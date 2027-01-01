extends SkeletonModifier3D
## How a character holds a weapon. As a node under the skeleton it also closes the
## fist, after the animation, round whatever a hand's holders are showing.

const NODE_NAME := "WeaponGrip"
const HAND_BONE := &"Hand_R"
const OFF_HAND_BONE := &"Hand_L"
const FIST_CLIP := &"sword_run"
const FIST_CLIP_TIME := 0.3
## The pack meshes are in metres, the rig bones in centimetres.
const MODEL_SCALE := 100.0
## Centre of the curled fingers in the space of the right hand; the left mirrors it.
const FIST_CENTRE := Vector3(-8.0, 1.8, 0.3)
## Where mesh +Y (blade or shaft) points: out past the thumb, tipped toward the knuckles.
const BLADE_AXIS := Vector3(-0.34, 0.0, -0.94)
## Where mesh +X (knuckle bow, axe bit) faces.
const KNUCKLE_AXIS := Vector3(-0.8, 0.6, 0.0)
## Turns a +Z barrel onto the aim of the handgun and rifle clips.
const FIREARM_ROTATION := Vector3(-28.776, -76.574, 88.964)
const MIRROR := Vector3(1.0, -1.0, -1.0)
## Where each kind of pack gun is held, in mesh metres: the butt grip of a pistol,
## the wrist of the stock behind the trigger guard of a long gun.
const PISTOL_GRIP := Vector3(0.0, -0.044, -0.031)
const MUSKET_PISTOL_GRIP := Vector3(0.0, -0.036, -0.040)
const LONG_GUN_GRIP := Vector3(0.0, -0.015, -0.040)
## The pack shares one stock between the guns of a kind, told apart by how far it reaches back.
const LONG_GUN_BUTT := -0.2
const MUSKET_PISTOL_BUTT := -0.085
## A mesh no longer in any direction than this times its shortest is a ball.
const BALL_PROPORTION := 2.0
## Where a ball rests on the open right palm, in the space of the hand.
const PALM := Vector3(-8.0, 1.0, 0.3)
## The clips that point a pistol: the two-gun stance and every pistol clip but these.
const AIM_STANCE := "dual_pistol_idle"
const AIM_PREFIX := "pistol_"
const NOT_AIMING: Array[String] = ["pistol_death", "pistol_draw"]
## The forearm's part of the turn that lines up the second pistol; the wrist takes the rest.
const FOREARM_SHARE := 0.5
## Seconds for that turn to come on or go off with a change of clip.
const AIM_EASE := 0.15
## The aiming clips that also set the two pistols side by side, this far apart in rig units.
const PAIRED_PREFIXES: Array[String] = ["pistol_idle", "pistol_fire", "pistol_walk",
		"pistol_run", "pistol_strafe"]
const PAIR_SPACING := 25.5
## It also leads the other hand by up to this much, which keeps its wrist from cocking,
## but never past this part of the arm's length.
const PAIR_LEAD := 24.0
const PAIR_REACH := 0.995
## The clips that carry a long gun in both hands: every rifle clip but these.
const LONG_GUN_PREFIX := "rifle_"
const NOT_SUPPORTING: Array[String] = ["rifle_death", "rifle_draw", "rifle_sheath", "rifle_melee"]
## Where the left palm takes the stock: its underside ahead of the lock, in mesh metres.
const FORE_END := Vector3(-0.027, -0.013, 0.24)
## The skin of the left palm, in the space of the hand.
const OFF_PALM := Vector3(7.0, -2.6, 0.0)
## How far the fingers lie from straight across the stock toward the muzzle, and how far they close.
const FORE_END_YAW := deg_to_rad(35.0)
const FORE_END_CURL := 0.45
## A target this far past the arm's length is left to the clip.
const REACH_SLACK := 6.0

## Hand bone name to the nodes whose children that hand holds.
var _holders := {}
## Hand bone name to its finger bones and their rotations in a closed fist.
var _fists := {}
var _animations: AnimationPlayer
var _aim_weight := 0.0
var _pair_weight := 0.0
var _support_weight := 0.0
## The left hand's finger rotations in a closed fist, for wrapping a fore-end.
var _wrap := {}
## While a ReloadMotion has the arms, no clip aims or supports a gun.
var reloading := false


static func align_blade(model: Node3D) -> void:
	if is_ball(model):
		_rest_on_palm(model as MeshInstance3D)
		return
	var blade := BLADE_AXIS.normalized()
	var knuckles := KNUCKLE_AXIS.slide(blade).normalized()
	var basis := Basis(knuckles, blade, knuckles.cross(blade))
	model.transform = Transform3D(basis.scaled(Vector3.ONE * MODEL_SCALE), FIST_CENTRE)


## Turns a gun onto the aim of the clips and puts its grip in the middle of the fist.
static func align_firearm(model: Node3D, off_hand := false) -> void:
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation_degrees = FIREARM_ROTATION * MIRROR if off_hand else FIREARM_ROTATION
	if off_hand:
		# The mirrored turn keeps the aim but leaves the lock underneath.
		model.rotate_object_local(Vector3.BACK, PI)
	var fist := -FIST_CENTRE if off_hand else FIST_CENTRE
	model.position = fist - model.basis * grip_point(model)


static func grip_point(model: Node3D) -> Vector3:
	var mesh_instance := model as MeshInstance3D
	if mesh_instance == null:
		return Vector3.ZERO
	var butt := mesh_instance.get_aabb().position.z
	if butt < LONG_GUN_BUTT:
		return LONG_GUN_GRIP
	return MUSKET_PISTOL_GRIP if butt < MUSKET_PISTOL_BUTT else PISTOL_GRIP


## The end of the barrel in the world, where shots and flashes start.
static func muzzle(model: Node3D) -> Vector3:
	var mesh_instance := model as MeshInstance3D
	var reach := mesh_instance.get_aabb().end.z if mesh_instance else 0.0
	return model.to_global(Vector3(0.0, 0.0, reach))


## Pack guns are longest along their barrel (+Z); blades and shafts along +Y.
static func is_firearm(model: Node3D) -> bool:
	var mesh_instance := model as MeshInstance3D
	if mesh_instance == null or is_ball(model):
		return false
	return mesh_instance.get_aabb().size.max_axis_index() == Vector3.AXIS_Z


static func is_long_gun(model: Node3D) -> bool:
	return is_firearm(model) and grip_point(model) == LONG_GUN_GRIP


static func is_ball(model: Node3D) -> bool:
	var mesh_instance := model as MeshInstance3D
	if mesh_instance == null:
		return false
	var size := mesh_instance.get_aabb().size
	return size[size.max_axis_index()] < size[size.min_axis_index()] * BALL_PROPORTION


## The round of the bomb sits on the palm, its fuse out past the thumb.
static func _rest_on_palm(ball: MeshInstance3D) -> void:
	var box := ball.get_aabb()
	var radius := box.size.x * 0.5
	# The fuse stands above the round, so its middle is one radius up from the base.
	var middle := Vector3(box.get_center().x, box.position.y + radius, box.get_center().z)
	var basis := Basis(Quaternion(Vector3.UP, BLADE_AXIS.normalized())).scaled(Vector3.ONE * MODEL_SCALE)
	ball.transform = Transform3D(basis, PALM + Vector3(0.0, radius * MODEL_SCALE, 0.0) - basis * middle)


## Closes the fist of `hand` whenever a child of `holder` is visible.
static func close_fist_on(skeleton: Skeleton3D, holder: Node3D, animations: AnimationPlayer,
		hand: StringName = HAND_BONE) -> void:
	var grip := skeleton.get_node_or_null(NODE_NAME)
	if grip == null:
		grip = new()
		grip.name = NODE_NAME
		skeleton.add_child(grip)
		grip._animations = animations
	if not grip._fists.has(hand):
		grip._fists[hand] = sample_fist(skeleton, animations, hand)
		grip._holders[hand] = []
	var holders: Array = grip._holders[hand].filter(
			func(node: Variant) -> bool: return is_instance_valid(node))
	if holder not in holders:
		holders.append(holder)
	grip._holders[hand] = holders


## The right hand's curl from the armed run, given to the same fingers of `hand`.
static func sample_fist(skeleton: Skeleton3D, animations: AnimationPlayer, hand: StringName) -> Dictionary:
	var fist := {}
	if animations == null or not animations.has_animation(FIST_CLIP):
		push_warning("No %s clip: the hand stays open round its weapon" % FIST_CLIP)
		return fist
	var clip := animations.get_animation(FIST_CLIP)
	var right := skeleton.find_bone(HAND_BONE)
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone_name := String(clip.track_get_path(track).get_concatenated_subnames())
		var bone := skeleton.find_bone(bone_name)
		if bone < 0 or not _is_below(skeleton, bone, right):
			continue
		if hand == OFF_HAND_BONE:
			bone = skeleton.find_bone(bone_name.trim_suffix("_r") + "_l")
		if bone >= 0:
			fist[bone] = clip.rotation_track_interpolate(track, FIST_CLIP_TIME)
	return fist


## Closes the fingers of `fist` part of the way from an open hand.
static func curl(skeleton: Skeleton3D, fist: Dictionary, amount: float, weight: float) -> void:
	for bone: int in fist:
		var wrapped := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().slerp(
				fist[bone], amount)
		var clips := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, clips.slerp(wrapped, weight))


static func _is_below(skeleton: Skeleton3D, bone: int, ancestor: int) -> bool:
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0 and parent != ancestor:
		parent = skeleton.get_bone_parent(parent)
	return parent >= 0


## NPCs refresh the target only while holding their firing stance. Aim the
## dominant hand before placing the support hand. Include the first fire
## pose, then allow recoil and reload to take over.
var _aim_frame := -2
var _aim_point := Vector3.ZERO
var _aim_gun: Node3D


static func sight(gun: Node3D, point: Vector3) -> void:
	if not is_instance_valid(gun) or not gun.get_parent() is BoneAttachment3D:
		return
	var grip := gun.get_parent().get_parent().get_node_or_null(NODE_NAME)
	if grip:
		grip._aim_frame = Engine.get_physics_frames()
		grip._aim_point = point
		grip._aim_gun = gun


func _sight_barrel(skeleton: Skeleton3D) -> void:
	if Engine.get_physics_frames() - _aim_frame > 1 or reloading or not is_instance_valid(_aim_gun):
		return
	if not _animations or not _animations.active:
		return
	if _animations.assigned_animation not in [&"pistol_idle", &"rifle_aim", &"pistol_fire", &"rifle_fire"]:
		return
	var hand := skeleton.find_bone(HAND_BONE)
	if hand < 0:
		return
	var pose := skeleton.get_bone_global_pose(hand) * _aim_gun.transform
	var forward := pose.basis.z.normalized()
	var toward := (skeleton.to_local(_aim_point) - pose.origin).normalized()
	# Limit wrist travel when the torso has yet to turn into the shot.
	if forward.dot(toward) > 0.0:
		var angle := forward.angle_to(toward)
		if angle > 0.001:
			var weight := minf(1.0, deg_to_rad(16.0) / angle)
			_swing(skeleton, hand, forward, forward.slerp(toward, weight))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	_sight_barrel(skeleton)
	_aim_off_hand(skeleton, delta)
	_support_long_gun(skeleton, delta)
	for hand: StringName in _fists:
		if not _holders[hand].any(_is_holding):
			continue
		var fist: Dictionary = _fists[hand]
		for bone: int in fist:
			skeleton.set_bone_pose_rotation(bone, fist[bone])


## In the aiming clips, turns the off hand until its pistol points as the other one does,
## and in most of them brings it level with the other hand, a little to its left.
func _aim_off_hand(skeleton: Skeleton3D, delta: float) -> void:
	var leading := shown_gun(HAND_BONE, false)
	var off := shown_gun(OFF_HAND_BONE, false)
	if leading == null or off == null or _animations == null or not _animations.active:
		_aim_weight = 0.0
		_pair_weight = 0.0
		return
	var paired := _is_aiming() and _is_paired()
	_aim_weight = move_toward(_aim_weight, 1.0 if _is_aiming() else 0.0, delta / AIM_EASE)
	_pair_weight = move_toward(_pair_weight, 1.0 if paired else 0.0, delta / AIM_EASE)
	if _aim_weight == 0.0:
		return
	var hand := skeleton.find_bone(OFF_HAND_BONE)
	var right := skeleton.get_bone_global_pose(skeleton.find_bone(HAND_BONE))
	var wanted := right.basis.get_rotation_quaternion() \
			* leading.basis.get_rotation_quaternion() * off.basis.get_rotation_quaternion().inverse()
	var turn := _bone_turn(skeleton, hand).slerp(wanted, _aim_weight)
	if _pair_weight > 0.0:
		var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
		var forward := (right.basis * leading.basis.z).slide(up).normalized()
		var wrist := right * FIST_CENTRE + up.cross(forward) * PAIR_SPACING - turn * -FIST_CENTRE
		reach(skeleton, OFF_HAND_BONE, wrist + forward * _lead(skeleton, wrist, forward), turn, _pair_weight)
		if _pair_weight == 1.0:
			return
	var forearm := skeleton.get_bone_parent(hand)
	var full := turn * _bone_turn(skeleton, hand).inverse()
	var share := Quaternion.IDENTITY.slerp(full, FOREARM_SHARE)
	_set_bone_turn(skeleton, forearm, share * _bone_turn(skeleton, forearm))
	_set_bone_turn(skeleton, hand, turn)


## In the rifle clips, puts the left palm under the fore-end and closes the fingers round it.
func _support_long_gun(skeleton: Skeleton3D, delta: float) -> void:
	var gun := shown_gun(HAND_BONE, true)
	if gun == null or _animations == null or not _animations.active:
		_support_weight = 0.0
		return
	var clip := _animations.assigned_animation
	var supporting := clip.begins_with(LONG_GUN_PREFIX) and clip not in NOT_SUPPORTING \
			and not reloading
	_support_weight = move_toward(_support_weight, 1.0 if supporting else 0.0, delta / AIM_EASE)
	if _support_weight == 0.0:
		return
	var stock := skeleton.get_bone_global_pose(skeleton.find_bone(HAND_BONE)) * gun.transform
	var across := -stock.basis.x.normalized()
	var along := stock.basis.z.normalized()
	var under := -stock.basis.y.normalized()
	var fingers := across * cos(FORE_END_YAW) + along * sin(FORE_END_YAW)
	var turn := Basis(fingers, under, fingers.cross(under)).get_rotation_quaternion()
	reach(skeleton, OFF_HAND_BONE, stock * FORE_END - turn * OFF_PALM, turn, _support_weight)
	if _wrap.is_empty():
		_wrap = sample_fist(skeleton, _animations, OFF_HAND_BONE)
	curl(skeleton, _wrap, FORE_END_CURL, _support_weight)


## How far ahead of `wrist` the arm can still carry its hand along `forward`.
static func _lead(skeleton: Skeleton3D, wrist: Vector3, forward: Vector3) -> float:
	var hand := skeleton.find_bone(OFF_HAND_BONE)
	var forearm := skeleton.get_bone_parent(hand)
	var elbow := skeleton.get_bone_global_pose(forearm).origin
	var shoulder := skeleton.get_bone_global_pose(skeleton.get_bone_parent(forearm)).origin
	var length := (shoulder.distance_to(elbow)
			+ elbow.distance_to(skeleton.get_bone_global_pose(hand).origin)) * PAIR_REACH
	var to := wrist - shoulder
	var along := to.dot(forward)
	var room := along * along - to.length_squared() + length * length
	return clampf(sqrt(maxf(0.0, room)) - along, 0.0, PAIR_LEAD)


## Bends an arm so its wrist reaches `wrist` with the hand turned to `turn`, both in skeleton
## space, with the elbow toward `pole`, or on the side the clip has it.
static func reach(skeleton: Skeleton3D, hand_bone: StringName, wrist: Vector3, turn: Quaternion,
		weight: float, pole := Vector3.ZERO) -> void:
	var hand := skeleton.find_bone(hand_bone)
	var forearm := skeleton.get_bone_parent(hand)
	var upper := skeleton.get_bone_parent(forearm)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(forearm).origin
	var from := skeleton.get_bone_global_pose(hand).origin
	var near := shoulder.distance_to(elbow)
	var far := elbow.distance_to(from)
	var past := shoulder.distance_to(wrist) - near - far
	var blend := weight * clampf(1.0 - past / REACH_SLACK, 0.0, 1.0)
	if blend == 0.0:
		return
	var held := _bone_turn(skeleton, hand).slerp(turn, blend)
	var to := from.lerp(wrist, blend) - shoulder
	var length := clampf(to.length(), absf(near - far) + 1.0, near + far - 0.01)
	var line := to.normalized()
	var cosine := (near * near + length * length - far * far) / (2.0 * near * length)
	var side := (elbow - shoulder).slide(line).normalized()
	if pole != Vector3.ZERO:
		side = side.lerp(pole.slide(line).normalized(), blend).normalized()
	var bent := line * cosine + side * sqrt(maxf(0.0, 1.0 - cosine * cosine))
	_swing(skeleton, upper, elbow - shoulder, bent)
	elbow = skeleton.get_bone_global_pose(forearm).origin
	_swing(skeleton, forearm, skeleton.get_bone_global_pose(hand).origin - elbow,
			shoulder + line * length - elbow)
	_twist_forearm(skeleton, hand, held)
	_set_bone_turn(skeleton, hand, held)


static func _swing(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var turn := Quaternion(from.normalized(), to.normalized())
	_set_bone_turn(skeleton, bone, turn * _bone_turn(skeleton, bone))


## Rolls the forearm about its own length toward the hand, so the wrist does not take it all.
static func _twist_forearm(skeleton: Skeleton3D, hand: int, held: Quaternion) -> void:
	var forearm := skeleton.get_bone_parent(hand)
	var axis := (skeleton.get_bone_global_pose(hand).origin
			- skeleton.get_bone_global_pose(forearm).origin).normalized()
	var turn := held * (_bone_turn(skeleton, forearm) * skeleton.get_bone_pose_rotation(hand)).inverse()
	var part := axis * Vector3(turn.x, turn.y, turn.z).dot(axis)
	var roll := Quaternion(part.x, part.y, part.z, turn.w)
	if roll.length_squared() > 0.0001:
		_set_bone_turn(skeleton, forearm, roll.normalized() * _bone_turn(skeleton, forearm))


func _is_aiming() -> bool:
	var clip := _animations.assigned_animation
	if reloading:
		return false
	return clip == AIM_STANCE or (clip.begins_with(AIM_PREFIX) and clip not in NOT_AIMING)


func _is_paired() -> bool:
	var clip := _animations.assigned_animation
	return PAIRED_PREFIXES.any(func(prefix: String) -> bool: return clip.begins_with(prefix))


func shown_gun(hand: StringName, long: bool) -> Node3D:
	for holder: Variant in _holders.get(hand, []):
		if not is_instance_valid(holder):
			continue
		for node: Node in holder.get_children():
			if _is_shown(node) and is_firearm(node as Node3D) and is_long_gun(node as Node3D) == long:
				return node as Node3D
	return null


static func _bone_turn(skeleton: Skeleton3D, bone: int) -> Quaternion:
	return skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()


## Gives a bone the rotation it should have in skeleton space.
static func _set_bone_turn(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var parent := _bone_turn(skeleton, skeleton.get_bone_parent(bone))
	skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn)


static func _is_holding(holder: Variant) -> bool:
	return is_instance_valid(holder) and holder.get_children().any(_is_shown)


static func _is_shown(node: Node) -> bool:
	return node is Node3D and (node as Node3D).visible and not is_ball(node as Node3D)
