class_name LandEncounterGround
extends RefCounted
## Finds places on an island where people can stand and walk: open ground, off
## roofs and out of the sea, with a walkable line back to the player.

const NOWHERE := Vector3.INF
const LAND_EDGE := 0.45
const MIN_HEIGHT := 1.0
const MAX_HEIGHT := 7.5
const MAX_SLOPE := 0.55
# People cross steeper and wetter ground than they would choose to stand on.
const MIN_PATH_HEIGHT := 0.4
const MAX_PATH_SLOPE := 0.9
const ROOF_TOLERANCE := 0.75
const BODY_RADIUS := 0.35
const BODY_CENTRE := 0.95
const PATH_STEP := 1.0
const SOLID_MASK := 1
const TRIES := 24
const EYE_HEIGHT := 1.4


## The island whose land `position` is over, or null when it is out at sea.
static func island_under(world: Node, position: Vector3) -> Island:
	var island := world.get_island_at_position(position) as Island
	if island == null or island.definition == null:
		return null
	var offset := position - island.global_position
	if Vector2(offset.x, offset.z).length() > island.definition.island_size * LAND_EDGE:
		return null
	return island


## Ground a person can stand on at `xz`, or NOWHERE.
static func standing_point(island: Island, xz: Vector3, min_height: float = MIN_HEIGHT,
		max_slope: float = MAX_SLOPE) -> Vector3:
	if island == null or island.builder == null or island.builder.terrain_generator == null:
		return NOWHERE
	var terrain := island.builder.terrain_generator
	var local := xz - island.global_position
	var height := Grounding.mesh_height(terrain, local.x, local.z)
	if height < min_height or height > MAX_HEIGHT:
		return NOWHERE
	if terrain.sample_surface_slope(local.x, local.z) > max_slope:
		return NOWHERE
	var ground := Vector3(xz.x, island.global_position.y + height, xz.z)
	if _is_under_structure(island, ground) or not _has_body_room(island, ground):
		return NOWHERE
	return ground


## True when someone can walk a straight line between two points on `island`.
static func path_clear(island: Island, from: Vector3, to: Vector3) -> bool:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var steps := maxi(1, ceili(flat.length() / PATH_STEP))
	for step in range(1, steps + 1):
		var spot := from + flat * (float(step) / float(steps))
		if standing_point(island, spot, MIN_PATH_HEIGHT, MAX_PATH_SLOPE) == NOWHERE:
			return false
	return true


## A standing point between `near` and `far` metres of `from` with a clear walk
## back to it. `unseen` also asks for a spot the player cannot see right now.
static func find_point(world: Node, island: Island, from: Vector3, near: float, far: float,
		rng: RandomNumberGenerator, unseen: bool = true) -> Vector3:
	for attempt in range(TRIES):
		var angle := rng.randf_range(0.0, TAU)
		var reach := rng.randf_range(near, far)
		var point := standing_point(island, from + Vector3(cos(angle), 0.0, sin(angle)) * reach)
		if point == NOWHERE or (unseen and is_in_view(world, point)):
			continue
		if path_clear(island, point, from):
			return point
	return NOWHERE


## True when a person standing at `point` would show on screen.
static func is_in_view(world: Node, point: Vector3) -> bool:
	var camera := (world as Node3D).get_viewport().get_camera_3d()
	if camera == null:
		return false
	var head := point + Vector3.UP * EYE_HEIGHT
	if not camera.is_position_in_frustum(head):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, head, SOLID_MASK)
	return (world as Node3D).get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _is_under_structure(island: Island, ground: Vector3) -> bool:
	# The closed shanty beside Port Royal's fountain has a roof over 5 m up.
	var probe := ground + Vector3.UP * 12.0
	var query := PhysicsRayQueryParameters3D.create(probe, ground + Vector3.DOWN, SOLID_MASK)
	var hit := island.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or absf((hit.position as Vector3).y - ground.y) > ROOF_TOLERANCE


static func _has_body_room(island: Island, ground: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = BODY_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * BODY_CENTRE)
	query.collision_mask = SOLID_MASK
	return island.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
