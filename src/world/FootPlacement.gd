extends SkeletonModifier3D
## Adapt a flat-ground pose to the surface below each shoe. The body origin,
## combat collision and animation resources stay where their owners put them.

# Fade only the cosmetic shoe correction. Keep the authored pose and all
# collision, navigation and combat updates running beyond the detailed range.
const FULL_FIT_DISTANCE := 12.0
const END_FIT_DISTANCE := 18.0
const MAX_DROP := 0.28
const DROP_FADE := 0.2
const SOLE_PAD := 0.008
## The boot extends below the ball joint, even at the low point of a stride.
const BALL_CLEARANCE := 0.025
const HEEL_CLEARANCE := 0.065
## Boot sizes, measured from the ball joint: length to the tip, then half the
## width. Models not named here come close to the first size.
const BOOT := Vector2(0.108, 0.058)
const BOOTS := {
	"English": Vector2(0.08, 0.057), "Gentleman": Vector2(0.085, 0.064), "Wench": Vector2(0.088, 0.061),
	"Pirate_Seaman": Vector2(0.092, 0.058), "Female_Pirate": Vector2(0.095, 0.058),
	"First_Mate": Vector2(0.125, 0.067), "Pirate_Captain": Vector2(0.125, 0.077), "blackbeard": Vector2(0.125, 0.075),
	"Governors_Daughter": Vector2(0.125, 0.07), "Skeleton_01": Vector2(0.095, 0.062),
	"Skeleton_02": Vector2(0.141, 0.07), "Skeleton_03": Vector2(0.125, 0.074),
}
## The corners of the toe cap lie this share of the way to its tip.
const TOE_CORNER := 0.85
const HEEL_REACH := 0.056
const MAX_STEP_DROP := 0.07
const MIN_TREAD := 0.025
const STEP_SPEED := 1.7
## The knees can take up a quick change of tread while the pelvis catches up.
## On a slope the hips may not trail: the lower leg can't reach that far.
const HIP_SPEED := 0.55
const HIP_LAG := 0.05
## However late the lift starts, no more of the sole than this stays in a step.
const MAX_SINK := 0.02
const MAX_RIM_SINK := 0.035
const SOLE_RIM := 0.015
## A swinging foot starts to rise this long before it reaches the step.
# About a tenth of a metre at a town walk. A longer lead lifted the
# trailing boot before the front foot had reached the next tread.
const LOOK_AHEAD := 0.085
const MIN_ADJUST := 0.015
## The ankle and ball are about 10 cm apart. A sharper break is a step.
const MAX_GRADE := 0.7
var actor: Node3D
var island: Island
var solids
var _pose_terrain: TerrainGenerator
var _terrain_origin: Vector3
var _pelvis: int
var _left: int
var _right: int
var _leg_bones: Array[int] = []
var _boot := BOOT
var _shoe_on_step := false
var _easing := false
var _least := -INF
var _last_hip := 0.0
var _last_floor := Vector2.ZERO
var _last_origin := Vector3.INF
var _last_toe := {}


func attach(person: Node3D, land: Island, map) -> void:
	var rigs := person.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty() or rigs[0].has_node("FootPlacement"):
		queue_free()
		return
	var rig: Skeleton3D = rigs[0]
	_pelvis = rig.find_bone("Pelvis")
	_left = rig.find_bone("ball_l")
	_right = rig.find_bone("ball_r")
	if mini(_pelvis, mini(_left, _right)) < 0:
		queue_free()
		return
	for model: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if model.visible:
			for part: String in BOOTS:
				if part in model.name:
					_boot = BOOTS[part]
	for ball in [_left, _right]:
		var joint := rig.get_bone_parent(ball)
		for depth in 3: # ankle, knee, thigh
			if joint < 0 or joint == _pelvis:
				break
			_leg_bones.append(joint)
			joint = rig.get_bone_parent(joint)
	name = "FootPlacement"
	actor = person
	island = land
	solids = map
	rig.add_child(self)


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(island) or not is_instance_valid(actor) or not actor.is_visible_in_tree():
		return
	if actor is CharacterBody3D and (actor.is_defeated or not actor.is_on_floor()):
		return
	var rig := get_skeleton()
	if not rig.is_visible_in_tree():
		return
	var origin := actor.global_position
	var weight := 1.0
	var camera := get_viewport().get_camera_3d()
	if camera and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var distance := origin.distance_to(camera.global_position)
		if distance >= END_FIT_DISTANCE:
			# Re-enter with fresh contacts even when only the camera moved.
			if _last_origin != Vector3.INF:
				_last_origin = Vector3.INF
				_last_toe.clear()
				_easing = false
			return
		weight = 1.0 - smoothstep(FULL_FIT_DISTANCE, END_FIT_DISTANCE, distance)
	if weight >= 1.0:
		_fit_pose(rig, origin, delta)
		return
	# Slope pitch and knee bias can change rotation even at zero lift.
	# Blend the complete solution with this frame's animated pose.
	var pelvis := rig.get_bone_pose_position(_pelvis)
	var rotations: Array[Quaternion] = []
	for bone in _leg_bones:
		rotations.append(rig.get_bone_pose_rotation(bone))
	_fit_pose(rig, origin, delta)
	rig.set_bone_pose_position(_pelvis, pelvis.lerp(rig.get_bone_pose_position(_pelvis), weight))
	for i in _leg_bones.size():
		var bone := _leg_bones[i]
		rig.set_bone_pose_rotation(bone, rotations[i].slerp(rig.get_bone_pose_rotation(bone), weight))


func _fit_pose(rig: Skeleton3D, origin: Vector3, delta: float) -> void:
	var hip := rig.global_transform * rig.get_bone_global_pose(_pelvis).origin
	if hip.y - origin.y < 0.58:
		return
	# Ignore the previous pose on spawn or after a teleport.
	var stride := Vector3.ZERO
	if origin.distance_to(_last_origin) < 0.5:
		stride = (origin - _last_origin).slide(Vector3.UP)
	else:
		delta = 0.0
	var rise := origin.y - _last_origin.y if delta > 0.0 else 0.0
	_last_origin = origin
	# Both soles sample the same island during this synchronous pose update.
	# Never keep the terrain bound between updates or across teleports.
	if island.builder != null:
		_pose_terrain = island.builder.terrain_generator
		_terrain_origin = island.global_position
	var left := _rise(rig, _left, origin.y, stride, delta)
	var left_step := _shoe_on_step
	var left_least := _least
	var right := _rise(rig, _right, origin.y, stride, delta)
	_pose_terrain = null
	# The look ahead can slip off a step for a frame: ease down, don't drop.
	var on_step := left_step or _shoe_on_step
	var stepping := (on_step or _easing) and delta > 0.0
	_easing = stepping and on_step
	if not stepping and maxf(absf(left), absf(right)) < MIN_ADJUST:
		left = 0.0
		right = 0.0
	# Ease in world space as the body changes level. Don't pull the hips
	# all the way down to the next tread while a foot is still on the lip.
	if stepping:
		var limit := STEP_SPEED * delta
		var drop := MAX_STEP_DROP if on_step and not stride.is_zero_approx() else MAX_DROP
		var goal := Vector2(maxf(left, -drop), maxf(right, -drop))
		left = maxf(move_toward(_last_floor.x - origin.y, goal.x, limit), left_least)
		right = maxf(move_toward(_last_floor.y - origin.y, goal.y, limit), _least)
		_easing = _easing or not goal.is_equal_approx(Vector2(left, right))
	_last_floor = Vector2(left, right) + Vector2.ONE * origin.y
	# Follow half the body's rise directly and ease the rest. Either knee
	# can bend to keep its boot on the tread, even as the lower foot changes.
	var lower := minf(left, right)
	if delta > 0.0:
		var previous := _last_hip - hip.y + rise * 0.5
		lower = clampf(move_toward(previous, lower, HIP_SPEED * delta), lower - MAX_DROP, lower + (HIP_LAG if stepping else 0.0))
	_last_hip = hip.y + lower
	if lower == 0.0 and left == 0.0 and right == 0.0:
		return
	var up := rig.global_basis.inverse() * Vector3.UP
	rig.set_bone_pose_position(_pelvis, rig.get_bone_pose_position(_pelvis) + up * lower)
	if absf(left - lower) > 0.002:
		_bend(rig, rig.get_bone_parent(_left), up * (left - lower))
	if absf(right - lower) > 0.002:
		_bend(rig, rig.get_bone_parent(_right), up * (right - lower))


func _rise(rig: Skeleton3D, ball: int, base: float, stride := Vector3.ZERO, delta := 0.0) -> float:
	var ankle := rig.get_bone_parent(ball)
	var heel := rig.global_transform * rig.get_bone_global_pose(ankle).origin
	var toe := rig.global_transform * rig.get_bone_global_pose(ball).origin
	_shoe_on_step = false
	_least = -INF
	var last_toe: Vector3 = _last_toe.get(ball, toe)
	_last_toe[ball] = toe
	var front := _support(toe, base)
	var back := _support(heel, base)
	var along := (toe - heel).slide(Vector3.UP)
	var boot := _toe_tip(rig, ball, ankle)
	var forward := (boot.slide(Vector3.UP) if stride.is_zero_approx() else stride).normalized()
	# Check the edges of the sole, including the trailing heel on descent.
	var edge := _sole(toe, heel, forward, base).max(Vector2(front, back))
	# Look where the foot is going, so that a swinging foot clears the
	# lip of a step. Even a planted foot can slide a little in the walk pose.
	var travel := (toe - last_toe).slide(Vector3.UP)
	var glide := travel / delta * LOOK_AHEAD if delta > 0.0 else Vector3.ZERO
	var tip := toe + forward * _boot.x + glide
	# The far end can lie past the next tread, or on one too high to count.
	var next := Vector2(maxf(_support(tip, base), _support(tip - glide * 0.5, base)), _support(heel + glide, base))
	for side: float in [-_boot.y, _boot.y]:
		next.x = maxf(next.x, _support(toe + forward * _boot.x * TOE_CORNER + Vector3.UP.cross(forward) * side + glide, base))
	if _shoe_on_step:
		# Only lift what the stride hasn't already cleared.
		var gap := _sole_gap(toe, heel, boot, base)
		# The rim of the sole may brush a step. What lies further in may not sink.
		var core := Vector2(front, back)
		for side: float in [-_boot.y, _boot.y]:
			var out := Vector3.UP.cross(forward) * side
			core.x = maxf(core.x, maxf(_support(toe + forward * (_boot.x - SOLE_RIM) + out * 0.5, base), _support(toe + out * 0.8, base)))
			core.y = maxf(core.y, _support(heel - forward * (HEEL_REACH - SOLE_RIM) + out * 0.5, base))
		_least = maxf(_highest(core + gap) - MAX_SINK, _highest(edge + gap) - MAX_RIM_SINK)
		# A foot travelling slower than the body bears weight. Settle the
		# toe cap 1 cm closer, but keep looking ahead for a trailing heel.
		if delta > 0.0 and travel.length() < stride.length() * 0.9 and front <= back + MIN_TREAD:
			return maxf(edge.x + gap.x - 0.01, edge.y + gap.y)
		return maxf(maxf(_highest(edge + gap), minf(front, back)), _highest(next + gap))
	var rise := front - back
	# A shoe straddling a raised threshold rests on its higher side. On
	# continuous ground, pitch the shoe about the ankle to match the grade.
	var lift := back
	if absf(rise) > along.length() * MAX_GRADE:
		lift = maxf(front, back)
	elif absf(rise) > 0.005:
		var local := rig.global_basis.inverse()
		_turn(rig, ankle, local * along, local * (along + Vector3.UP * rise))
		toe = rig.global_transform * rig.get_bone_global_pose(ball).origin
		boot = _toe_tip(rig, ball, ankle)
	# Check the pitched sole too: the ball, the heel and the tip, each against
	# the ground right below it.
	var gap := maxf(front + BALL_CLEARANCE - toe.y, back + HEEL_CLEARANCE - heel.y)
	gap = maxf(gap, _support(toe + boot, base) - toe.y - boot.y)
	_least = gap + base - SOLE_PAD - MAX_SINK
	return maxf(lift, _least)


func _sole_gap(toe: Vector3, heel: Vector3, boot: Vector3, base: float) -> Vector2:
	return Vector2(maxf(BALL_CLEARANCE, -boot.y) - (toe.y - base), HEEL_CLEARANCE - (heel.y - base)) - Vector2.ONE * SOLE_PAD


func _highest(heights: Vector2) -> float:
	return maxf(heights.x, heights.y)


## The highest floor under the edges of the sole: x for the toe, y for the heel.
func _sole(toe: Vector3, heel: Vector3, forward: Vector3, base: float) -> Vector2:
	var tip := toe + forward * _boot.x
	var back := heel - forward * HEEL_REACH
	var top := Vector2(_support(tip, base), _support(back, base))
	for width: float in [-_boot.y, _boot.y]:
		var side := Vector3.UP.cross(forward) * width
		var corner := toe + forward * _boot.x * TOE_CORNER + side
		top.x = maxf(top.x, maxf(_support(toe + side, base), _support(corner, base)))
		top.y = maxf(top.y, maxf(_support(back + side, base), _support(heel + side, base)))
	return top


## Where the tip of the boot lies from the ball joint. It points down as the
## trailing foot leaves the ground.
func _toe_tip(rig: Skeleton3D, ball: int, ankle: int) -> Vector3:
	# The skeleton is in centimetres; the reach of the shoe is in metres.
	var world := rig.global_basis.orthonormalized()
	var up := world.inverse() * Vector3.UP
	var rest := rig.get_bone_global_rest(ball)
	var forward := (rest.origin - rig.get_bone_global_rest(ankle).origin).slide(up).normalized()
	var tilt := rig.get_bone_global_pose(ball).basis * rest.basis.inverse()
	return world * (tilt * (forward * _boot.x - up * BALL_CLEARANCE))


func _support(point: Vector3, base: float) -> float:
	point.y = base
	var floor_y: float
	if _pose_terrain != null:
		var local := point - _terrain_origin
		# Match the Vector3 precision of Grounding.ground_world at tread edges.
		point.y = _terrain_origin.y + _pose_terrain.sample_surface_height(local.x, local.z)
		floor_y = point.y
		point.y = base
	else:
		floor_y = Grounding.ground_world(island, point, 0.0).y
	# Start just above the highest walkable tread. The clearance under a
	# shoe must not subtract from the height the walker can climb.
	var reach := Grounding.WALK_STEP + 0.001
	var deck: float = solids.floor_under(point + Vector3.UP * reach, reach + MAX_DROP + DROP_FADE)
	if deck > floor_y + MIN_TREAD:
		_shoe_on_step = true
	var step := maxf(floor_y, deck) - base
	var rise := step + SOLE_PAD
	# A long stride downhill can reach just past the step limit. Do not
	# snap the foot back up to hip-relative height at that boundary.
	if rise < -MAX_DROP:
		if absf(Grounding.ground_world(island, actor.global_position).y - base) < 0.08:
			return -MAX_DROP
		# On a deck, ease back to the original pose over a deep drop. A
		# planted foot just beyond reach must not jerk the pelvis up a step.
		return -MAX_DROP * (1.0 - smoothstep(MAX_DROP, MAX_DROP + DROP_FADE, -rise))
	# The deck ray already limits steps. A continuous slope can rise higher
	# under the leading foot, especially at full stride.
	return minf(rise, MAX_DROP + DROP_FADE)


## Solve the hip-knee-ankle triangle in skeleton space. Keep the shoe's
## original orientation and the knee bending forward, even from a straight leg.
func _bend(rig: Skeleton3D, ankle: int, lift: Vector3) -> void:
	var knee := rig.get_bone_parent(ankle)
	var thigh := rig.get_bone_parent(knee) if knee >= 0 else -1
	if thigh < 0:
		return
	var hip := rig.get_bone_global_pose(thigh).origin
	var joint := rig.get_bone_global_pose(knee).origin
	var shoe := rig.get_bone_global_pose(ankle)
	var target := shoe.origin + lift
	var a := hip.distance_to(joint)
	var b := joint.distance_to(shoe.origin)
	# Keep a slight bend at full reach so the knee doesn't snap straight.
	var distance := clampf(hip.distance_to(target), absf(a - b) + 0.01, (a + b) * 0.997)
	var axis := hip.direction_to(target)
	var along := (a * a + distance * distance - b * b) / (2.0 * distance)
	var forward := (rig.global_basis.inverse() * -actor.global_basis.z).slide(axis).normalized()
	# Carry the animated bend into the new leg plane. Add forward support
	# continuously as the original leg straightens.
	var side := (joint - hip).slide(hip.direction_to(shoe.origin)).slide(axis)
	side += forward * maxf(0.0, a * 0.15 - side.dot(forward))
	var bent := axis * along + side.normalized() * sqrt(maxf(0.0, a * a - along * along))
	_turn(rig, thigh, joint - hip, bent)
	joint = rig.get_bone_global_pose(knee).origin
	_turn(rig, knee, rig.get_bone_global_pose(ankle).origin - joint, target - joint)
	var parent := rig.get_bone_global_pose(knee).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(ankle, parent.inverse() * shoe.basis.get_rotation_quaternion())


func _turn(rig: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var turn := Quaternion(from.normalized(), to.normalized())
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone, parent.inverse() * turn * parent * rig.get_bone_pose_rotation(bone))
