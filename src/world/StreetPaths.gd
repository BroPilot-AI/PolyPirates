extends RefCounted
## The ways round walls and furniture in one patch of a town: a navigation mesh of
## its own, baked from the solid things standing there. It lasts as long as somebody
## holds it.

const Ground := preload("res://src/world/LandEncounterGround.gd")
const HALF_WIDTH := 22.5
const HALF_HEIGHT := 12.0
## Past this from the middle a walker wants a patch of his own.
const REACH := 17.0
const CELL_SIZE := 0.1
const CELL_HEIGHT := 0.1
const AGENT_RADIUS := 0.4
const AGENT_HEIGHT := 1.8
## Low enough that a bench or a table is something to go round, not to step on.
const AGENT_CLIMB := 0.2
const SOLID_MASK := 1
const MOST_SOLIDS := 4096
const PARSED_GROUP := &"street_paths_solids"
## A walker asks his way again about this often, and has passed a corner once he is
## this near it.
const ASK_SECONDS := 0.4
const CORNER_RANGE := 0.1

static var _patches: Array[WeakRef] = []

var parse_usec := 0
var bake_msec := 0
var _island: Island
var _centre := Vector3.ZERO
var _map := NavigationServer3D.map_create()
var _region := NavigationServer3D.region_create()
var _asked_msec := 0
var _ready_to_walk := false
## Each walker's corners and the time left before he asks again, by instance id.
var _ways := {}


## The patch holding `at`, baking a new one if nobody has it.
static func around(island: Island, at: Vector3) -> RefCounted:
	_patches = _patches.filter(func(ref: WeakRef) -> bool: return ref.get_ref() != null)
	for ref in _patches:
		var patch: RefCounted = ref.get_ref()
		if patch._island == island and patch.covers(at):
			return patch
	var made := new()
	made._bake(island, at)
	_patches.append(weakref(made))
	return made


func covers(at: Vector3) -> bool:
	return maxf(absf(at.x - _centre.x), absf(at.z - _centre.z)) <= REACH


## The corners from `from` to `to`, or to the nearest reachable spot. A walker off
## the mesh is led back onto it first. Empty while the mesh is still baking.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not _ready_to_walk:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(_map, from, to, true)


## Which way `walker` sets off for `to`: at the next corner of the way there,
## `straight` on while there is no way mapped, and nowhere once he is as near as he
## can get.
func heading(walker: Node3D, to: Vector3, straight: Vector3, delta: float) -> Vector3:
	var way: Dictionary = _ways.get_or_add(walker.get_instance_id(), {"path": PackedVector3Array(), "due": 0.0})
	way.due -= delta
	var path: PackedVector3Array = way.path
	if way.due <= 0.0:
		# Uneven, so that men do not all ask at once.
		way.due = ASK_SECONDS * randf_range(0.75, 1.25)
		path = route(walker.global_position, to)
	if path.is_empty():
		return straight
	while path.size() > 1 and _flat(walker.global_position, path[0]).length() <= CORNER_RANGE:
		path = path.slice(1)
	way.path = path
	var step := _flat(walker.global_position, path[0])
	return step.normalized() if step.length() > CORNER_RANGE else Vector3.ZERO


static func _flat(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z)


func _bake(island: Island, centre: Vector3) -> void:
	_island = island
	_centre = centre
	NavigationServer3D.map_set_cell_size(_map, CELL_SIZE)
	NavigationServer3D.map_set_cell_height(_map, CELL_HEIGHT)
	# Built in the background, a baked mesh is now and then never handed to the map.
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.region_set_use_async_iterations(_region, false)
	NavigationServer3D.map_set_active(_map, true)
	NavigationServer3D.region_set_map(_region, _map)
	# What is parsed is measured from the island, not from the world.
	NavigationServer3D.region_set_transform(_region, island.global_transform)
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	mesh.geometry_source_group_name = PARSED_GROUP
	mesh.geometry_collision_mask = SOLID_MASK
	mesh.cell_size = CELL_SIZE
	mesh.cell_height = CELL_HEIGHT
	mesh.agent_radius = AGENT_RADIUS
	mesh.agent_height = AGENT_HEIGHT
	mesh.agent_max_climb = AGENT_CLIMB
	mesh.agent_max_slope = rad_to_deg(atan(Ground.MAX_PATH_SLOPE))
	var half := Vector3(HALF_WIDTH, HALF_HEIGHT, HALF_WIDTH)
	# Level ground lying exactly between two layers of cells comes out cracked, so
	# the box is set half a layer off the round heights that towns are built on.
	# Keep overlapping patches on the same island grid. Sub-cell shifts
	# can collapse narrow street corners into duplicated navigation edges.
	var middle := island.to_local(centre)
	middle.x = snappedf(middle.x, CELL_SIZE)
	middle.z = snappedf(middle.z, CELL_SIZE)
	middle.y = snappedf(middle.y, 1.0) + CELL_HEIGHT * 0.5
	mesh.filter_baking_aabb = AABB(middle - half, half * 2.0)
	var source := NavigationMeshSourceGeometryData3D.new()
	var started := Time.get_ticks_usec()
	_parse(mesh, source, island)
	parse_usec = Time.get_ticks_usec() - started
	_asked_msec = Time.get_ticks_msec()
	# Bound so that the patch outlives the baking.
	NavigationServer3D.bake_from_source_geometry_data_async(mesh, source, _baked.bind(self, mesh))


## Gathers what stands in the box, wherever it hangs in the tree: towns are dressed
## beside their islands, not inside them.
##
## An island's ground is wound so that its triangles face down, and baking only
## walks on what faces up. It is left out of the parsing and given turned over:
## both ways round together leave seams nobody can cross.
func _parse(mesh: NavigationMesh, source: NavigationMeshSourceGeometryData3D, island: Island) -> void:
	var ground := island.find_child("TerrainCollision", true, false) as StaticBody3D
	var solids := _solids(mesh.filter_baking_aabb, island)
	solids.erase(ground)
	for body in solids:
		body.add_to_group(PARSED_GROUP)
	NavigationServer3D.parse_source_geometry_data(mesh, source, island)
	for body in solids:
		body.remove_from_group(PARSED_GROUP)
	if ground == null:
		return
	for child in ground.get_children():
		if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:
			var faces: PackedVector3Array = child.shape.get_faces()
			faces.reverse()
			source.add_faces(faces, child.global_transform)


## The fixed bodies within `bounds`, which is measured from the island.
func _solids(bounds: AABB, island: Island) -> Array[StaticBody3D]:
	var box := BoxShape3D.new()
	box.size = bounds.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = island.global_transform * Transform3D(Basis.IDENTITY, bounds.get_center())
	query.collision_mask = SOLID_MASK
	var found: Array[StaticBody3D] = []
	for hit in island.get_world_3d().direct_space_state.intersect_shape(query, MOST_SOLIDS):
		var body := hit.collider as StaticBody3D
		if body and not body in found:
			found.append(body)
	return found


static func _baked(patch: RefCounted, mesh: NavigationMesh) -> void:
	NavigationServer3D.region_set_navigation_mesh(patch._region, mesh)
	NavigationServer3D.map_force_update(patch._map)
	patch.bake_msec = Time.get_ticks_msec() - patch._asked_msec
	patch._ready_to_walk = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NavigationServer3D.free_rid(_region)
		NavigationServer3D.free_rid(_map)
