extends SkeletonModifier3D
## Loads a flintlock by hand, over whatever clip the legs are playing: powder and ramrod
## for a long gun, a swap with a loaded pistol from the belt for the others.

const WeaponGrip := preload("res://src/combat/WeaponGrip.gd")
const RAMROD := preload("res://src/combat/Ramrod.tscn")
const POWDER_FLASK := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Flask_01.tscn")
const RIGHT := WeaponGrip.HAND_BONE
const LEFT := WeaponGrip.OFF_HAND_BONE
const PELVIS := &"Pelvis"
## Metres (left, up, ahead) to the skeleton's own axes.
const BODY := Basis(Vector3(100, 0, 0), Vector3(0, 0, -100), Vector3(0, 100, 0))
## Seconds for the arms to leave the clip and to come back to it.
const EASE := 0.3

## The stood-up long gun, from between the shoulders: butt by the left foot, muzzle at the chest.
const BUTT := Vector3(0.36, 0.02, 0.4)
const LEAN := Vector3(-0.29, 1.0, 0.02)
## On the move the butt swings ahead of the feet and the muzzle comes to the hand.
const STRIDE_BUTT := Vector3(0.42, 0.14, 0.66)
const STRIDE_LEAN := Vector3(-0.42, 1.0, -0.28)
const BUTT_REACH := 0.43
## Along the musket's barrel, in mesh metres. A shorter gun is held up until its muzzle is
## as high, with the left hand and the ramrod in proportion.
const MUZZLE := 1.127
const BARREL_GRIP := Vector3(0.0, 0.025, 0.66)
const PIPE_HEIGHT := -0.008
const BORE_HEIGHT := 0.036
## Where the powder flask hangs.
const FLASK_HIP := Vector3(-0.24, 0.96, 0.12)
const FLASK_SCALE := 0.62
## Where the hand takes the flask, and how far its spout is from there.
const FLASK_GRIP := Vector3(0.0, 0.1, 0.0)
const FLASK_REACH := 0.09
const POUR := Vector3(0.75, -0.65, 0.0)
## The hand on the ramrod is this far below its end.
const KNOB := 0.03
## Of the arm's length, so the elbow never locks, and the wrist has its room.
const ARM_SHARE := 0.97
const CLASP_CURL := 0.75
const ELBOWS := {RIGHT: Vector3(-0.7, -0.7, -0.1), LEFT: Vector3(0.7, -0.7, -0.1)}
## The part of the loading done, and how far the ramrod stands out of the muzzle then.
const ROD_KEYS: Array[Vector2] = [Vector2(0.40, 0.05), Vector2(0.48, 0.36), Vector2(0.52, 0.36),
		Vector2(0.57, 0.08), Vector2(0.62, 0.30), Vector2(0.66, 0.06), Vector2(0.71, 0.30),
		Vector2(0.75, 0.05), Vector2(0.81, 0.36), Vector2(0.84, 0.36), Vector2(0.90, 0.02)]
const LONG_GUN_SOUNDS := {0.18: &"powder", 0.25: &"powder", 0.40: &"rod", 0.57: &"rod", 0.66: &"rod",
		0.75: &"rod", 0.90: &"rod"}

## The two places on the belt for each hand's pistols, from the pelvis at rest, and how a
## pistol points there.
const SLOTS := {
	RIGHT: [Vector3(-0.17, 0.97, 0.09), Vector3(-0.085, 0.98, 0.11)],
	LEFT: [Vector3(0.17, 0.97, 0.09), Vector3(0.085, 0.98, 0.11)],
}
const TUCKED := Vector3(0.0, -1.0, -0.08)
## Where an empty left hand waits meanwhile, from between the shoulders.
const WAITING := Vector3(0.2, 0.95, 0.2)
const TUCK_TIME := 0.36
const DRAW_TIME := 0.56

## Off while another action, a guard or death has the arms.
var free := true
## The legs are walking, so the gun is carried instead of stood on the ground.
var striding := false

var _grip: WeaponGrip
var _seconds := 0.0
var _elapsed := 0.0
var _weight := 0.0
var _stride := 0.0
## Hand bone name to the gun that hand is loading, and to its place in the hand.
var _guns := {}
var _held := {}
## Hand bone name to the pistol on the belt, and to the slot it is in.
var _spares := {}
var _slot := {RIGHT: 0, LEFT: 0}
var _swapped := false
var _clasp := {}
var _rod: Node3D
var _muzzle := MUZZLE
var _flask: Node3D


static func attach(skeleton: Skeleton3D) -> Node:
	var motion := new()
	motion.name = "ReloadMotion"
	motion._grip = skeleton.get_node(WeaponGrip.NODE_NAME)
	# After the grip, so this has the last word on the arms.
	skeleton.add_child(motion)
	return motion


## Loads whatever the hands are showing.
func start(seconds: float) -> void:
	_finish()
	var long_gun := _grip.shown_gun(RIGHT, true)
	for hand: StringName in [RIGHT] if long_gun else [RIGHT, LEFT]:
		var gun := long_gun if long_gun else _grip.shown_gun(hand, false)
		if gun:
			_guns[hand] = gun
			_held[hand] = gun.transform
	_seconds = seconds
	_elapsed = 0.0
	_swapped = false
	if long_gun:
		_muzzle = (long_gun as MeshInstance3D).get_aabb().end.z
		_rod = RAMROD.instantiate()
		_rod.scale.z = _muzzle / MUZZLE
		long_gun.add_child(_rod)
		_flask = POWDER_FLASK.instantiate()
		_flask.get_node("MeshCollider").free()
		_flask.basis = Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN).scaled(
				Vector3.ONE * WeaponGrip.MODEL_SCALE * FLASK_SCALE)
		_flask.position = WeaponGrip.FIST_CENTRE - _flask.basis * FLASK_GRIP
		_flask.visible = false
		long_gun.get_parent().add_child(_flask)


func is_loading() -> bool:
	return not _guns.is_empty() and _elapsed < _seconds - EASE


func is_moving_arms() -> bool:
	return _weight > 0.0


func _sound(delta: float) -> void:
	var sounds: Dictionary = LONG_GUN_SOUNDS if _rod else {TUCK_TIME: &"belt", DRAW_TIME: &"belt"}
	for part: float in sounds:
		if free and _elapsed < part * _seconds and _elapsed + delta >= part * _seconds:
			Events.gun_loading_heard.emit(_grip.global_position, sounds[part])


func _finish() -> void:
	for hand: StringName in _guns:
		if is_instance_valid(_guns[hand]):
			_guns[hand].transform = _held[hand]
	for prop: Variant in [_rod, _flask]:
		if is_instance_valid(prop):
			prop.queue_free()
	_rod = null
	_flask = null
	_guns = {}
	_weight = 0.0
	_grip.reloading = false


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	_show_spares(skeleton)
	if _guns.is_empty():
		return
	if not _grip._animations.active:
		_finish()
		return
	for gun: Variant in _guns.values():
		if not is_instance_valid(gun) or not gun.visible:
			_finish()
			return
	_sound(delta)
	_elapsed += delta
	var loading := is_loading()
	_weight = move_toward(_weight, 1.0 if free and loading else 0.0, delta / EASE)
	_grip.reloading = free and loading
	if not loading and _weight == 0.0:
		_finish()
		return
	if _rod:
		_load_long_gun(skeleton, delta)
	else:
		_swap_pistols(skeleton)


## Butt on the ground, powder down the barrel, a few strokes of the ramrod, and up again.
func _load_long_gun(skeleton: Skeleton3D, delta: float) -> void:
	var gun: Node3D = _guns[RIGHT]
	var part := _elapsed / _seconds
	var weight := smoothstep(0.0, 1.0, _weight)
	_stride = move_toward(_stride, 1.0 if striding else 0.0, delta / EASE)
	var chest := _chest(skeleton)
	var barrel := LEAN.lerp(STRIDE_LEAN, _stride).normalized()
	var top := Vector3.BACK.slide(barrel).normalized()
	var stood := chest * Transform3D(Basis(top.cross(barrel), top, barrel),
			BUTT.lerp(STRIDE_BUTT, _stride) + barrel * (BUTT_REACH + MUZZLE - _muzzle))
	var carried := skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT)) * (_held[RIGHT] as Transform3D)
	barrel = stood.basis.z.normalized()

	var bore := smoothstep(0.48, 0.52, part) - smoothstep(0.81, 0.84, part)
	var rod_height := lerpf(PIPE_HEIGHT, BORE_HEIGHT, bore)
	var out := minf(_rod_out(part), _arm_limit(skeleton, stood, rod_height))
	_rod.position = Vector3(0.0, rod_height, _muzzle + out)

	var hip := _hold(RIGHT, chest * FLASK_HIP, chest.basis.y, chest.basis.z)
	var tilt := (chest.basis * POUR).normalized()
	var spout := stood * Vector3(0.0, BORE_HEIGHT, _muzzle + 0.02) - tilt * FLASK_REACH * WeaponGrip.MODEL_SCALE
	var pour := _hold(RIGHT, spout, tilt, chest.basis.z)
	var knob := stood * (_rod.position - Vector3(0.0, 0.0, KNOB))
	var ram := _hold(RIGHT, knob, barrel, knob - _shoulder(skeleton, RIGHT))
	var hand := hip.interpolate_with(pour, smoothstep(0.10, 0.18, part))
	hand = hand.interpolate_with(hip, smoothstep(0.28, 0.35, part))
	hand = hand.interpolate_with(ram, smoothstep(0.35, 0.40, part))
	_move(skeleton, RIGHT, hand, weight, chest)
	_flask.visible = part > 0.07 and part < 0.34 and free

	var clasp := stood * Vector3(BARREL_GRIP.x, BARREL_GRIP.y, BARREL_GRIP.z * _muzzle / MUZZLE)
	_move(skeleton, LEFT, _hold(LEFT, clasp, barrel, clasp - _shoulder(skeleton, LEFT)), weight, chest)
	if _clasp.is_empty():
		_clasp = WeaponGrip.sample_fist(skeleton, _grip._animations, LEFT)
	WeaponGrip.curl(skeleton, _clasp, CLASP_CURL, weight)
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT))
	gun.transform = wrist.affine_inverse() * carried.interpolate_with(stood, weight)


## The empty pistol goes into the free slot on the belt and the loaded one comes out.
func _swap_pistols(skeleton: Skeleton3D) -> void:
	var part := _elapsed / _seconds
	if part >= TUCK_TIME and not _swapped:
		_swapped = true
		for hand: StringName in _guns:
			_slot[hand] = 1 - _slot[hand]
	var weight := smoothstep(0.0, TUCK_TIME, part) - smoothstep(DRAW_TIME, 1.0, part)
	weight *= smoothstep(0.0, 1.0, _weight)
	var pelvis := skeleton.find_bone(PELVIS)
	var hips := skeleton.get_bone_global_pose(pelvis) * skeleton.get_bone_global_rest(pelvis).affine_inverse()
	var chest := _chest(skeleton)
	for hand: StringName in _guns:
		var gun: Node3D = _guns[hand]
		var held: Transform3D = _held[hand]
		# The free slot before the swap is the one the spare is in after it.
		var spare: int = _slot[hand]
		var into := hips * _tucked(gun, hand, spare if _swapped else 1 - spare)
		var from := hips * _tucked(gun, hand, 1 - spare if _swapped else spare)
		var at := into.interpolate_with(from, smoothstep(TUCK_TIME, DRAW_TIME, part)) * held.affine_inverse()
		WeaponGrip.reach(skeleton, hand, at.origin, at.basis.get_rotation_quaternion(), weight,
				chest.basis * ELBOWS[hand])
		if _weight == 1.0 and part > TUCK_TIME and part < DRAW_TIME:
			gun.transform = skeleton.get_bone_global_pose(skeleton.find_bone(hand)).affine_inverse() * from
		else:
			gun.transform = held
	if not _guns.has(LEFT):
		var rest := _hold(LEFT, chest * WAITING, chest.basis.y, chest.basis * Vector3(-1.0, 0.0, 0.3))
		_move(skeleton, LEFT, rest, weight, chest)


## Every pistol in a hand has a second one like it waiting on the belt.
func _show_spares(skeleton: Skeleton3D) -> void:
	for hand: StringName in [RIGHT, LEFT]:
		var gun := _grip.shown_gun(hand, false) as MeshInstance3D
		if gun == null:
			if _spares.has(hand):
				_spares[hand].visible = false
			continue
		if not _spares.has(hand):
			var belt := BoneAttachment3D.new()
			belt.bone_name = PELVIS
			skeleton.add_child(belt)
			_spares[hand] = MeshInstance3D.new()
			belt.add_child(_spares[hand])
		var spare: MeshInstance3D = _spares[hand]
		if spare.mesh != gun.mesh:
			spare.mesh = gun.mesh
			for surface in gun.mesh.get_surface_count():
				spare.set_surface_override_material(surface, gun.get_surface_override_material(surface))
		spare.visible = true
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone(PELVIS))
		spare.transform = rest.affine_inverse() * _tucked(gun, hand, _slot[hand])


## A pistol through the belt, butt outward, on the skeleton at rest.
static func _tucked(gun: Node3D, hand: StringName, slot: int) -> Transform3D:
	var barrel := TUCKED.normalized()
	var top := Vector3(1.0 if hand == RIGHT else -1.0, 0.0, 0.0).slide(barrel).normalized()
	var turn := BODY * Basis(top.cross(barrel), top, barrel)
	return Transform3D(turn, BODY * SLOTS[hand][slot] - turn * WeaponGrip.grip_point(gun))


## Metres from between the shoulders, on the ground, facing as the chest does.
static func _chest(skeleton: Skeleton3D) -> Transform3D:
	var right := BODY.inverse() * _shoulder(skeleton, RIGHT)
	var left := BODY.inverse() * _shoulder(skeleton, LEFT)
	var across := (left - right).slide(Vector3.UP).normalized()
	var middle := ((left + right) * 0.5).slide(Vector3.UP)
	return Transform3D(BODY * Basis(across, Vector3.UP, across.cross(Vector3.UP)), BODY * middle)


static func _shoulder(skeleton: Skeleton3D, hand: StringName) -> Vector3:
	var forearm := skeleton.get_bone_parent(skeleton.find_bone(hand))
	return skeleton.get_bone_global_pose(skeleton.get_bone_parent(forearm)).origin


## A fist closed at `point`, its thumb and its fingers pointing these ways.
static func _hold(hand: StringName, point: Vector3, thumb: Vector3, fingers: Vector3) -> Transform3D:
	var up := thumb.normalized()
	var ahead := fingers.slide(up).normalized()
	var side := 1.0 if hand == LEFT else -1.0
	return Transform3D(Basis(ahead * side, up.cross(ahead), up * side), point)


func _move(skeleton: Skeleton3D, hand: StringName, fist: Transform3D, weight: float, chest: Transform3D) -> void:
	var centre := WeaponGrip.FIST_CENTRE if hand == RIGHT else -WeaponGrip.FIST_CENTRE
	WeaponGrip.reach(skeleton, hand, fist * -centre, fist.basis.get_rotation_quaternion(), weight,
			chest.basis * ELBOWS[hand])


## How far out the arm can hold the rod: a runner's shoulders are low.
func _arm_limit(skeleton: Skeleton3D, gun: Transform3D, rod_height: float) -> float:
	var hand := skeleton.find_bone(RIGHT)
	var forearm := skeleton.get_bone_parent(hand)
	var arm := skeleton.get_bone_rest(hand).origin.length() + skeleton.get_bone_rest(forearm).origin.length()
	var shoulder := gun.affine_inverse() * _shoulder(skeleton, RIGHT)
	var aside := Vector2(shoulder.x, shoulder.y - rod_height).length()
	arm = arm / WeaponGrip.MODEL_SCALE * ARM_SHARE
	return shoulder.z + sqrt(maxf(0.0, arm * arm - aside * aside)) - _muzzle + KNOB


static func _rod_out(part: float) -> float:
	var before := ROD_KEYS[0]
	for key in ROD_KEYS:
		if part < key.x:
			return lerpf(before.y, key.y, smoothstep(before.x, key.x, part))
		before = key
	return before.y
