class_name RagdollPhysicalBone
extends PhysicalBone3D

## Physical corpse hit target. Follow-up bullets add a small one-shot impulse,
## keeping post-death reactions physical without re-running combat damage.


func take_damage(amount: int, attacker: Node = null) -> void:
	if amount <= 0:
		return
	var direction := Vector3.UP * 0.2
	if is_instance_valid(attacker) and attacker is Node3D:
		direction += (global_position - (attacker as Node3D).global_position).normalized()
	else:
		direction += -global_basis.z
	var impulse := direction.normalized() * clampf(float(amount) * 0.075, 0.7, 3.2)
	apply_central_impulse(impulse)
