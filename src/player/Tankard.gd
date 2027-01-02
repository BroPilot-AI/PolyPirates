extends SkeletonModifier3D
## The standing drink uses the left hand. The seated take uses the right.
## Move the wrist with the rim at the sip, preserving the clip's elbow bend.

const Grip := preload("res://src/combat/WeaponGrip.gd")
const CUP := preload("res://Assets/PolygonPirates/Models/extracted/SM_Item_Cup_01.res")
const ATLAS := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Material_01_A_mat.tres")
const CUP_SCALE := 0.68
const HALF_HEIGHT := 0.1505 * CUP_SCALE

var _animator: AnimationPlayer
var _cup: MeshInstance3D
var _hand: StringName
var _fist: Dictionary
var _model: Node3D


static func attach(model: Node3D, animator: AnimationPlayer, seated: bool) -> SkeletonModifier3D:
	var rig := model.get_node("Root/Skeleton3D") as Skeleton3D
	var holder := new()
	holder.name = "Tankard"
	holder._model = model
	holder._animator = animator
	holder._hand = Grip.HAND_BONE if seated else Grip.OFF_HAND_BONE
	if animator.has_animation(Grip.FIST_CLIP):
		holder._fist = Grip.sample_fist(rig, animator, holder._hand)
	rig.add_child(holder)
	holder._cup = MeshInstance3D.new()
	holder._cup.mesh = CUP
	holder._cup.material_override = ATLAS
	holder.add_child(holder._cup)
	return holder


func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	var right := _hand == Grip.HAND_BONE
	var time := _animator.current_animation_position
	var sip := smoothstep(1.05, 1.8, time) if right else smoothstep(2.72, 3.6, time) * (1.0 - smoothstep(4.5, 5.22, time))
	var wrist := rig.find_bone(_hand)
	var pose := rig.get_bone_global_pose(wrist)
	var offset := Grip.FIST_CENTRE if right else -Grip.FIST_CENTRE
	var head := rig.to_global(rig.get_bone_global_pose(rig.find_bone("head")).origin)
	var forward := _model.global_basis.z.normalized()
	var inward := _model.global_basis.x.normalized() * (1.0 if right else -1.0)
	var mouth := head + Vector3.UP * 0.035 + forward * 0.14
	var up := Vector3.UP.slerp((Vector3.UP * 0.28 - forward).normalized(), sip)
	var centre := inward * 0.066
	if sip > 0.0:
		var goal := rig.to_local(mouth - up * HALF_HEIGHT - centre) - pose.basis * offset
		Grip.reach(rig, _hand, goal, pose.basis.get_rotation_quaternion(), sip)
		pose = rig.get_bone_global_pose(wrist)
	Grip.curl(rig, _fist, 0.8, 1.0)
	var base := rig.to_global(pose * offset) + centre - up * HALF_HEIGHT
	var turn := Basis(Quaternion(Vector3.UP, up)) * _model.global_basis.orthonormalized()
	_cup.global_transform = Transform3D(turn.scaled(Vector3.ONE * CUP_SCALE), base)
