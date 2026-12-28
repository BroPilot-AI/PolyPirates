extends SkeletonModifier3D
## Keeps a shovel or a fishing rod in the captain's fists while a clip works it.

const WeaponGrip := preload("res://src/combat/WeaponGrip.gd")
const RIGHT := WeaponGrip.HAND_BONE
const LEFT := WeaponGrip.OFF_HAND_BONE
## How far up its shaft (+Y, metres) the right fist holds each tool, and where the shaft points
## in the space of that hand. Without an axis it runs on through the left fist.
const TOOLS := {
	&"shovel": {
		"scene": preload("res://Assets/models/props/prop_shovel.glb"),
		"grip": 0.0,
	},
	&"rod": {
		"scene": preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_FishingRod_01.tscn"),
		"grip": 0.1,
		"axis": Vector3(-0.58, -0.5, -0.64),
	},
}
## Where the upper side (+X) of a tool faces: up and a little ahead, in the skeleton's axes.
const TOP := Vector3(0.0, 0.5, -1.0)

var _tool: Node3D
var _grip := 0.0
var _axis := Vector3.ZERO


static func attach(skeleton: Skeleton3D, animations: AnimationPlayer) -> Node3D:
	var held := new()
	held.name = "HeldTool"
	skeleton.add_child(held)
	for hand: StringName in [RIGHT, LEFT]:
		WeaponGrip.close_fist_on(skeleton, held, animations, hand)
	return held


func take(tool_name: StringName) -> void:
	drop()
	var entry: Dictionary = TOOLS[tool_name]
	_grip = entry.grip
	_axis = entry.get("axis", Vector3.ZERO)
	_tool = (entry.scene as PackedScene).instantiate() as Node3D
	for body: Node in _tool.find_children("*", "CollisionObject3D", true, false):
		body.free()
	add_child(_tool)


func drop() -> void:
	if _tool:
		_tool.free()
		_tool = null


## The far end of the rod in the world, where its line starts.
func tip() -> Vector3:
	return _tool.to_global(Vector3.UP * (_tool as MeshInstance3D).get_aabb().end.y)


func _process_modification_with_delta(_delta: float) -> void:
	if _tool == null:
		return
	var skeleton := get_skeleton()
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT))
	var fist := hand * WeaponGrip.FIST_CENTRE
	var along := hand.basis * _axis
	if _axis == Vector3.ZERO:
		along = skeleton.get_bone_global_pose(skeleton.find_bone(LEFT)) * -WeaponGrip.FIST_CENTRE - fist
	along = along.normalized()
	var top := TOP.slide(along).normalized()
	var turn := Basis(top, along, top.cross(along)).scaled(Vector3.ONE * WeaponGrip.MODEL_SCALE)
	_tool.transform = Transform3D(turn, fist - turn * Vector3(0.0, _grip, 0.0))
