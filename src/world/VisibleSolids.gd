extends RefCounted
## The true shapes of everything solid the player can see, on a private physics
## layer. Many props carry no collision, or a rough box, so placement checks
## against the walkable layer let plants and people end up inside them.

## Nothing moves against this layer: it only answers questions.
const LAYER := 1 << 19
## Tree trunks stop people, while their crowns and other plants do not count.
const TRUNK_LAYER := 1 << 18
const TRUNK_RADIUS := 0.35
## Also carried by large things, for the player's camera to stop against.
const CAMERA_LAYER := 1 << 17
## Large means at least this wide one way and this tall.
const CAMERA_MIN_WIDE := 2.0
const CAMERA_MIN_TALL := 1.5
## Large, but the camera should look past these.
const SEE_PAST_TOKENS: Array[String] = ["cloth", "awning", "tent", "mast", "pole", "post", "ladder", "net_", "gallows", "crane", "buoy"]
const TREE_TOKENS: Array[String] = ["env_tree", "palmtree", "mangrove_tree"]
## The terrain is the ground itself. Matched exactly, not as a token.
const TERRAIN_NAME := "TerrainMesh"
const PERSON_RADIUS := 0.28
const PERSON_HEIGHT := 1.7
## Low enough to notice a bench, high enough to ignore the floor and door sills.
const STEP_HEIGHT := 0.25
const ROOF_REACH := 30.0

## Soft or flat things: they may touch anything.
const SOFT_TOKENS: Array[String] = [
	"plant", "grass", "flower", "leaf", "vine", "bush", "fern", "weed", "reed",
	"tree", "palm", "seaweed", "coral", "flat_sand", "beach", "cloud", "water",
	"rope", "flag", "sail", "fx_", "leaves", "sugarcane", "mangrove", "mushroom",
]

var _space: RID
# Synchronous main-thread probes share parameters on this map only.
var _floor_ray := PhysicsRayQueryParameters3D.new()
var _cover_ray := PhysicsRayQueryParameters3D.new()
var _bodies: Array[RID] = []
var _shapes: Dictionary = {}
## Query cylinders by size: tens of thousands of tufts ask for the same one.
var _cylinders: Dictionary = {}
var _query := PhysicsShapeQueryParameters3D.new()
var _growth_box := BoxShape3D.new()


func _init(world_3d: World3D) -> void:
	_space = world_3d.space
	_floor_ray.collision_mask = LAYER
	_floor_ray.hit_back_faces = true
	_cover_ray.collision_mask = LAYER
	_cover_ray.hit_back_faces = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for body in _bodies:
			PhysicsServer3D.free_rid(body)


## Adds every solid mesh and tree trunk under `root`, leaving out the nodes that
## are keys of `skip`. Returns how many solid meshes were added.
func add_tree(root: Node, skip: Dictionary = {}) -> int:
	var added := 0
	var mesh_node := root as MeshInstance3D
	if _is_shown(mesh_node):
		if _is_solid(mesh_node):
			_add_mesh(mesh_node)
			added += 1
		elif _has_token(mesh_node, TREE_TOKENS):
			_add_trunk(mesh_node)
	for child in root.get_children():
		if child is CharacterBody3D or child is RigidBody3D or child is Skeleton3D or skip.has(child):
			continue
		added += add_tree(child, skip)
	return added


## Takes the solid meshes under `root` off the map again, before they are freed.
func remove_tree(root: Node) -> void:
	var ids := root.find_children("*", "MeshInstance3D", true, false).map(
		func(mesh_node: Node) -> int: return mesh_node.get_instance_id())
	for i in range(_bodies.size() - 1, -1, -1):
		if PhysicsServer3D.body_get_object_instance_id(_bodies[i]) in ids:
			PhysicsServer3D.free_rid(_bodies[i])
			_bodies.remove_at(i)


func _is_shown(mesh_node: MeshInstance3D) -> bool:
	return mesh_node != null and mesh_node.mesh != null and mesh_node.is_visible_in_tree()


func _is_solid(mesh_node: MeshInstance3D) -> bool:
	# The "flag" and "plant" exclusions must not hide poles or planter boxes.
	if mesh_node.name == &"flag_mast" or _has_token(mesh_node, ["sm_prop_planter"]):
		return true
	return String(mesh_node.name) != TERRAIN_NAME and not _has_token(mesh_node, SOFT_TOKENS)


func _has_token(mesh_node: MeshInstance3D, tokens: Array[String]) -> bool:
	var label := (String(mesh_node.name) + " " + mesh_node.mesh.resource_path.get_file()).to_lower()
	for token in tokens:
		if label.contains(token):
			return true
	return false


func _add_trunk(mesh_node: MeshInstance3D) -> void:
	var box := mesh_node.mesh.get_aabb()
	var scale_y := mesh_node.global_basis.get_scale().y
	var height := maxf(box.size.y * scale_y, 0.5)
	var radius := _trunk_radius(mesh_node)
	var size := Vector2(radius, height)
	if not _shapes.has(size):
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		_shapes[size] = shape
	var at := Transform3D(Basis.IDENTITY, mesh_node.global_position + Vector3.UP * (box.position.y * scale_y + height * 0.5))
	_add_body(_shapes[size] as Shape3D, at, TRUNK_LAYER, mesh_node)


## A wrapper scene can say its trunk is thicker, with `trunk_radius`.
func _trunk_radius(mesh_node: MeshInstance3D) -> float:
	var model := mesh_node.owner
	if model == null or model.owner == null or not model.owner.has_meta(&"trunk_radius"):
		return TRUNK_RADIUS
	return maxf(TRUNK_RADIUS, float(model.owner.get_meta(&"trunk_radius")) * mesh_node.global_basis.get_scale().x)


func _add_mesh(mesh_node: MeshInstance3D) -> void:
	var mesh := mesh_node.mesh
	if not _shapes.has(mesh):
		var shape := mesh.create_trimesh_shape()
		if shape != null:
			shape.backface_collision = true
		_shapes[mesh] = shape
	var cached := _shapes[mesh] as Shape3D
	if cached == null:
		return
	var layer := LAYER
	if _stops_camera(mesh_node):
		layer |= CAMERA_LAYER
	_add_body(cached, mesh_node.global_transform, layer, mesh_node)


func _stops_camera(mesh_node: MeshInstance3D) -> bool:
	var size := (mesh_node.global_transform * mesh_node.mesh.get_aabb()).size
	return maxf(size.x, size.z) >= CAMERA_MIN_WIDE and size.y >= CAMERA_MIN_TALL \
		and not _has_token(mesh_node, SEE_PAST_TOKENS)


func _add_body(shape: Shape3D, at: Transform3D, layer: int, owner_node: Node) -> void:
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shape.get_rid())
	PhysicsServer3D.body_set_collision_layer(body, layer)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_set_space(body, _space)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	PhysicsServer3D.body_attach_object_instance_id(body, owner_node.get_instance_id())
	_bodies.append(body)


## The solid mesh an upright cylinder standing at `foot` would cut through, or null.
func blocker_at(foot: Vector3, radius: float, height: float, lift: float = 0.0, mask: int = LAYER) -> MeshInstance3D:
	var size := Vector2(radius, maxf(height - lift, 0.05))
	var shape := _cylinders.get(size) as CylinderShape3D
	if shape == null:
		shape = CylinderShape3D.new()
		shape.radius = size.x
		shape.height = size.y
		_cylinders[size] = shape
	var at := Transform3D(Basis.IDENTITY, foot + Vector3.UP * (lift + shape.height * 0.5))
	return _first_hit(shape, at, mask)


## True if the box of a mesh under `node`, shrunk by `inset` on every face, cuts
## into the map. Shrinking lets things rest on and against each other.
func node_blocked(node: Node, inset: float) -> bool:
	var mesh_node := node as MeshInstance3D
	if _is_shown(mesh_node):
		var box := mesh_node.mesh.get_aabb()
		var scale := mesh_node.global_basis.get_scale().abs()
		var shape := BoxShape3D.new()
		shape.size = (box.size * scale - Vector3.ONE * inset * 2.0).max(Vector3.ONE * 0.02)
		var at := Transform3D(mesh_node.global_basis.orthonormalized(), mesh_node.global_transform * box.get_center())
		if _first_hit(shape, at, LAYER) != null:
			return true
	return node.get_children().any(func(child: Node) -> bool: return node_blocked(child, inset))


func _first_hit(shape: Shape3D, at: Transform3D, mask: int) -> MeshInstance3D:
	_query.shape = shape
	_query.collision_mask = mask
	_query.transform = at
	var hits := PhysicsServer3D.space_get_direct_state(_space).intersect_shape(_query, 1)
	return null if hits.is_empty() else instance_from_id(hits[0].collider_id) as MeshInstance3D


## True if there is a visible roof or deck over `foot`, so nothing can grow there.
func is_covered(foot: Vector3) -> bool:
	return cover_over(foot) != null


## The mesh that makes that roof or deck, or null.
func cover_over(foot: Vector3) -> MeshInstance3D:
	_cover_ray.from = foot + Vector3.UP * 0.05
	_cover_ray.to = foot + Vector3.UP * ROOF_REACH
	var hit := PhysicsServer3D.space_get_direct_state(_space).intersect_ray(_cover_ray)
	return null if hit.is_empty() else instance_from_id(hit.collider_id) as MeshInstance3D


## Height of the first solid surface under `from`, or -INF if there is none within `depth`.
func floor_under(from: Vector3, depth: float) -> float:
	_floor_ray.from = from
	_floor_ray.to = from + Vector3.DOWN * depth
	var hit := PhysicsServer3D.space_get_direct_state(_space).intersect_ray(_floor_ray)
	return -INF if hit.is_empty() else (hit.position as Vector3).y


## True if nothing solid lies between the two points.
func sees(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, LAYER)
	ray.hit_back_faces = true
	return PhysicsServer3D.space_get_direct_state(_space).intersect_ray(ray).is_empty()


## True if a person can stand at `foot` without touching anything visible.
func can_stand(foot: Vector3) -> bool:
	return blocker_at(foot, PERSON_RADIUS, PERSON_HEIGHT, STEP_HEIGHT, LAYER | TRUNK_LAYER) == null


## True if a plant this wide and tall can grow at `foot`.
func can_grow(foot: Vector3, radius: float, height: float) -> bool:
	return not is_covered(foot) and blocker_at(foot, radius, height) == null

## Negative broad-phase test for a batch of plant probes. Include the entire
## vertical clearance ray and the radius of the widest cylinder. A positive
## result only means we need the usual per-plant checks.
func growth_tile_empty(tile: Vector3i, span: float, padding: float, height: float) -> bool:
	var reach := maxf(ROOF_REACH, height)
	var center := (Vector3(tile) + Vector3.ONE * 0.5) * span + Vector3.UP * (reach * 0.5)
	var size := Vector3.ONE * (span + 2.0 * padding) + Vector3.UP * reach
	if _growth_box.size != size:
		_growth_box.size = size
	_query.shape = _growth_box
	_query.collision_mask = LAYER
	_query.transform = Transform3D(Basis.IDENTITY, center)
	return PhysicsServer3D.space_get_direct_state(_space).intersect_shape(_query, 1).is_empty()
