class_name Cannonball
extends Area3D

const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const SHOT_EFFECTS := preload("res://src/combat/ShotEffects.gd")
## Rowing boats sit as high as the guns, so shots pass over them.
const SMALL_BOATS := &"small_boats"

@export var speed: float = 42.0
@export var gravity_strength: float = 4.5
@export var lifetime: float = 5.0

var damage: int = 30
var shooter: Node
var velocity: Vector3 = Vector3.ZERO
var _resolved: bool = false


func _ready() -> void:
	body_entered.connect(resolve_impact)
	var trail := TRAIL_RIBBON.build(0.3, 0.25, Color(0.72, 0.72, 0.7, 0.55))
	trail.name = "FlightTrail"
	add_child(trail)


func launch(direction: Vector3, source: Node, shot_damage: int, inherited_velocity: Vector3 = Vector3.ZERO) -> void:
	shooter = source
	damage = maxi(shot_damage, 0)
	velocity = direction.normalized() * speed + inherited_velocity


func _physics_process(delta: float) -> void:
	velocity.y -= gravity_strength * delta
	var next_position := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, collision_mask)
	var ignored: Array[RID] = []
	for boat: CollisionObject3D in get_tree().get_nodes_in_group(SMALL_BOATS):
		ignored.append(boat.get_rid())
	if is_instance_valid(shooter) and shooter is CollisionObject3D:
		ignored.append((shooter as CollisionObject3D).get_rid())
		var own_topsides := shooter.get_node_or_null("HitBody") as CollisionObject3D
		if own_topsides != null:
			ignored.append(own_topsides.get_rid())
	query.exclude = ignored
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.get("position", global_position)
		resolve_impact(hit.get("collider"))
		return
	global_position = next_position
	lifetime -= delta
	if global_position.y < 0.0:
		SHOT_EFFECTS.splash(get_parent(), global_position)
	if lifetime <= 0.0 or global_position.y < 0.0:
		queue_free()


func resolve_impact(body: Node) -> bool:
	if body != null and body.name == &"HitBody":
		body = body.get_parent()
	if body == null or body == shooter or body.is_in_group(SMALL_BOATS):
		return false
	# body_entered and the _physics_process raycast can both land in one frame,
	# and queue_free() is deferred, so latch or the shot deals double damage.
	if _resolved:
		return false
	_resolved = true
	if body.has_method("take_damage"):
		body.take_damage(damage, shooter if is_instance_valid(shooter) else null)
	Events.projectiles_impacted.emit(global_position, damage)
	queue_free()
	return true
