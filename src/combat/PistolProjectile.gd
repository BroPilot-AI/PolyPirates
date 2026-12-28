class_name PistolProjectile
extends Area3D

const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")

@export var speed: float = 22.0
@export var damage: int = 15
@export var lifetime: float = 2.0

var direction: Vector3 = Vector3.FORWARD
var shooter: Node
var _resolved: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var trail := TRAIL_RIBBON.build(0.06, 0.14, Color(1.0, 0.86, 0.62, 0.6))
	trail.name = "FlightTrail"
	add_child(trail)


func launch(shot_direction: Vector3, source: Node) -> void:
	direction = shot_direction.normalized()
	shooter = source


func _physics_process(delta: float) -> void:
	if is_instance_valid(shooter) and shooter.has_method("record_projectile_position"):
		shooter.record_projectile_position(global_position)
	var next_position := global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, collision_mask)
	if is_instance_valid(shooter):
		query.exclude = _get_shooter_collision_rids(shooter)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		if _resolved:
			return
		_resolved = true
		var body: Node = hit.get("collider")
		if is_instance_valid(shooter) and shooter.has_method("record_projectile_hit"):
			shooter.record_projectile_hit(body, hit.get("position", global_position))
		if body and body.has_method("take_damage"):
			body.take_damage(damage, shooter if is_instance_valid(shooter) else null)
		queue_free()
		return
	global_position = next_position
	lifetime -= delta
	if lifetime <= 0.0:
		if is_instance_valid(shooter) and shooter.has_method("record_projectile_hit"):
			shooter.record_projectile_hit(null, global_position)
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter or (is_instance_valid(shooter) and shooter.is_ancestor_of(body)):
		return
	# The raycast in _physics_process resolves the same hit, and queue_free() is
	# deferred, so latch or a single shot lands twice in one frame.
	if _resolved:
		return
	_resolved = true
	if is_instance_valid(shooter) and shooter.has_method("record_projectile_hit"):
		shooter.record_projectile_hit(body, global_position)
	if body.has_method("take_damage"):
		body.take_damage(damage, shooter if is_instance_valid(shooter) else null)
	queue_free()


func _get_shooter_collision_rids(node: Node) -> Array[RID]:
	var result: Array[RID] = []
	if node is CollisionObject3D:
		result.append((node as CollisionObject3D).get_rid())
	for child in node.get_children():
		result.append_array(_get_shooter_collision_rids(child))
	return result
