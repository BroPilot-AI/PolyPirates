class_name Grounding
extends RefCounted
## Shared helpers so props, buildings, NPCs and dressing sit on the authored
## terrain mesh instead of continuous noise peaks / bad pivots.
##
## Avoid typing Island here — Island depends on Grounding, which would create a
## class_name cycle and break parsing.

## Sand cover pieces carry no collision, so characters walk the terrain under
## them: they are flattened to this height so nobody sinks past an ankle.
const GROUND_COVER_RELIEF := 0.3
## A leaning piece sits this deep, so its edges meet uneven ground.
const LEAN_SINK := 0.05
## Walking and the shoe pose must agree on which sills can be climbed.
const WALK_STEP := 0.30

## A rock on a ledge is buried by at most this share of its height.
const ROCK_BURY := 0.4
## The lowest points of each mesh, see overhang().
static var _base_points := {}


## Island-local Y of the terrain mesh surface at (mesh_x, mesh_z).
static func mesh_height(terrain: TerrainGenerator, mesh_x: float, mesh_z: float) -> float:
	if terrain == null:
		return 0.0
	if terrain.has_method("sample_surface_height"):
		return terrain.sample_surface_height(mesh_x, mesh_z)
	# Fallback: mesh Z is inverted vs noise Z used by get_height.
	return terrain.get_height(mesh_x, -mesh_z)


## World position with Y set to the terrain surface under xz, plus a small pad.
static func ground_world(island: Node3D, world_xz: Vector3, pad: float = 0.02) -> Vector3:
	var builder = island.get("builder") if island else null
	if builder == null or builder.terrain_generator == null:
		return world_xz
	var local := world_xz - island.global_position
	var height := mesh_height(builder.terrain_generator, local.x, local.z)
	return Vector3(world_xz.x, island.global_position.y + height + pad, world_xz.z)


## World position at `offset` from an island's settlement centre, grounded to
## the terrain mesh and never below `floor_guard`.
static func ground_island_offset(island: Node3D, offset: Vector3, floor_guard: float = 1.2) -> Vector3:
	var base := island.global_position + island.global_basis * offset
	if island.has_method("get_settlement_center_world"):
		var center: Vector3 = island.get_settlement_center_world()
		base = center + island.global_basis * offset
	var grounded := ground_world(island, base, 0.02)
	base.y = maxf(grounded.y, floor_guard)
	return base


## Island-local position with Y grounded to the mesh surface.
static func ground_local(terrain: TerrainGenerator, local_x: float, local_z: float, pad: float = 0.02) -> Vector3:
	return Vector3(local_x, mesh_height(terrain, local_x, local_z) + pad, local_z)


## Lowest visual Y of node geometry in world space.
static func global_bottom_y(node: Node3D) -> float:
	var aabb := _global_aabb(node)
	if aabb.size == Vector3.ZERO:
		return node.global_position.y
	return aabb.position.y


## Raycast to real layer-1 colliders and place the character origin just above.
## Use after add_child so physics is ready (or call deferred).
static func snap_to_physics_ground(node: Node3D, pad: float = 0.12, exclude: Array = []) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return false
	var world_3d := node.get_world_3d()
	if world_3d == null:
		return false
	var space := world_3d.direct_space_state
	if space == null:
		return false
	var from := node.global_position + Vector3.UP * 6.0
	var to := node.global_position + Vector3.DOWN * 16.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var rid_list: Array = exclude.duplicate()
	if node is CollisionObject3D:
		rid_list.append((node as CollisionObject3D).get_rid())
	query.exclude = rid_list
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	node.global_position.y = hit.position.y + pad
	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity.y = 0.0
	return true


## Place node so its visual bottom sits on the island mesh at its XZ.
static func snap_node_to_island(node: Node3D, island: Node3D, pad: float = 0.02) -> void:
	if not is_instance_valid(node) or not is_instance_valid(island):
		return
	var builder = island.get("builder")
	if builder == null or builder.terrain_generator == null:
		return
	var local: Vector3 = island.to_local(node.global_position)
	var surface := mesh_height(builder.terrain_generator, local.x, local.z)
	if node.has_meta(&"lean_spread"):
		var drop := _lean_with_slope(node, builder.terrain_generator, local, surface)
		node.global_position.y = island.global_position.y + surface - float(node.get_meta(&"lean_sink", LEAN_SINK)) - drop
		return
	if node.get_meta(&"ground_cover", false):
		surface = _rest_ground_cover(node, island, builder.terrain_generator, surface)
	elif node.get_meta(&"scattered_rock", false) and _mesh_of(node) != null:
		surface = _rock_base(_mesh_of(node), island, builder.terrain_generator, surface)
	elif node.has_meta(&"foot_spread"):
		surface = _foot_base(node, builder.terrain_generator, local, surface)
	var target_bottom := island.global_position.y + surface + pad
	var bottom := global_bottom_y(node)
	node.global_position.y += target_bottom - bottom


## The piece itself, or the model inside a wrapper scene.
static func _mesh_of(node: Node3D) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	var models := node.find_children("*", "MeshInstance3D", true, false)
	return null if models.is_empty() else models[0]


## Tilts a low, wide piece to lie along the ground. `lean_spread` is the radius of
## its base, set in its scene. Snapping it again gives the same tilt. Returns how
## far the ground falls away under its edge, up to a quarter of its height (ROCK_BURY for a rock).
static func _lean_with_slope(node: Node3D, terrain: TerrainGenerator, local: Vector3, surface: float) -> float:
	if not node.has_meta(&"upright"):
		node.set_meta(&"upright", node.basis)
	var reach: float = node.get_meta(&"lean_spread") * node.scale.x
	var rise_x := mesh_height(terrain, local.x + reach, local.z) - mesh_height(terrain, local.x - reach, local.z)
	var rise_z := mesh_height(terrain, local.x, local.z + reach) - mesh_height(terrain, local.x, local.z - reach)
	var normal := Vector3(-rise_x, 2.0 * reach, -rise_z).normalized()
	node.basis = Basis(Quaternion(Vector3.UP, normal)) * (node.get_meta(&"upright") as Basis)
	var drop := 0.0
	for step in 8:
		var edge := Vector2.from_angle(step * TAU / 8.0) * reach
		var plane := surface - (normal.x * edge.x + normal.z * edge.y) / normal.y
		drop = maxf(drop, plane - mesh_height(terrain, local.x + edge.x, local.z + edge.y))
	return minf(drop, _mesh_of(node).mesh.get_aabb().size.y * node.scale.y * (ROCK_BURY if node.get_meta(&"scattered_rock", false) else 0.25))


## Lowest ground around a flat-based plant or log, so its downhill edge does not
## hang in the air. `foot_spread` is the radius of its base, set in its scene.
static func _foot_base(node: Node3D, terrain: TerrainGenerator, local: Vector3, surface: float) -> float:
	var radius: float = node.get_meta(&"foot_spread") * node.scale.x
	var lowest := surface
	for step in 8:
		var edge := Vector2.from_angle(step * TAU / 8.0) * radius
		lowest = minf(lowest, mesh_height(terrain, local.x + edge.x, local.z + edge.y))
	return maxf(lowest, surface - _global_aabb(node).size.y * 0.25)


## A rock's pivot can lie uphill of every contact point, especially on arches.
## Sample the actual base so empty corners of a rotated box cannot bury it.
static func _rock_base(rock: MeshInstance3D, island: Node3D, terrain: TerrainGenerator, surface: float) -> float:
	if rock.mesh == null:
		return surface
	var box := rock.mesh.get_aabb()
	var base := box.position.y
	var local := island.global_transform.affine_inverse() * rock.global_transform
	var scale_y := local.basis.y.length()
	var lowest := surface
	var highest := -INF
	for index in rock.mesh.get_surface_count():
		var vertices: PackedVector3Array = rock.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if vertex.y <= base + 0.04:
				var point := local * vertex
				var ground := mesh_height(terrain, point.x, point.z)
				lowest = minf(lowest, ground)
				highest = maxf(highest, ground - (vertex.y - base) * scale_y)
	# Shallow clusters can span a drop deeper than the whole mesh. Limit
	# burial to a share of their height while keeping a real point of contact.
	var relief := box.size.y * scale_y
	return minf(highest, maxf(lowest, surface - relief * ROCK_BURY)) if highest > -INF else surface


## How far the base of a snapped piece still stands above the ground at its worst edge.
static func overhang(node: Node3D, island: Node3D, terrain: TerrainGenerator) -> float:
	var model := _mesh_of(node)
	if model == null or model.mesh == null:
		return 0.0
	if not _base_points.has(model.mesh):
		_base_points[model.mesh] = _base_of(model.mesh)
	var local := island.global_transform.affine_inverse() * model.global_transform
	var worst := 0.0
	for vertex: Vector3 in _base_points[model.mesh]:
		var point := local * vertex
		worst = maxf(worst, point.y - mesh_height(terrain, point.x, point.z))
	return worst


static func _base_of(mesh: Mesh) -> PackedVector3Array:
	var points := PackedVector3Array()
	var base := mesh.get_aabb().position.y
	for index in mesh.get_surface_count():
		for vertex: Vector3 in mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]:
			if vertex.y <= base + 0.04:
				points.append(vertex)
	return points


## Flattens a sand cover piece and returns the lowest sand under its footprint,
## so it rests on its downhill edge instead of floating off the slope.
static func _rest_ground_cover(node: Node3D, island: Node3D, terrain: TerrainGenerator, surface: float) -> float:
	var box := _global_aabb(node)
	if box.size.y > GROUND_COVER_RELIEF:
		node.scale.y *= GROUND_COVER_RELIEF / box.size.y
		box = _global_aabb(node)
	var lowest := surface
	for corner in [box.position, box.position + Vector3(box.size.x, 0.0, 0.0), box.position + Vector3(0.0, 0.0, box.size.z), box.end]:
		var corner_local: Vector3 = island.to_local(corner)
		lowest = minf(lowest, mesh_height(terrain, corner_local.x, corner_local.z))
	return lowest


## Ground every environment prop / building under an island Content node.
static func ground_island_content(island: Node3D) -> int:
	if not is_instance_valid(island):
		return 0
	var content := island.get_node_or_null("Content") as Node
	if content == null:
		return 0
	var adjusted := 0
	for child in content.get_children():
		if child is MeshInstance3D or child is StaticBody3D:
			continue
		if child is Node3D and _is_placeable_prop(child as Node3D):
			snap_node_to_island(child as Node3D, island)
			adjusted += 1
		elif child is Node3D:
			for grand in child.get_children():
				if grand is Node3D and _is_placeable_prop(grand as Node3D):
					snap_node_to_island(grand as Node3D, island)
					adjusted += 1
	return adjusted


static func _is_placeable_prop(node: Node3D) -> bool:
	var path := node.scene_file_path
	if path.is_empty():
		return String(node.name).begins_with("SM_Env") or String(node.name).begins_with("SM_Bld")
	return path.contains("/Environments/") or path.contains("/Buildings/")


static func _global_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mesh_node := node as MeshInstance3D
		var local := mesh_node.mesh.get_aabb()
		var xf := mesh_node.global_transform
		for dx in [0.0, 1.0]:
			for dy in [0.0, 1.0]:
				for dz in [0.0, 1.0]:
					var corner: Vector3 = xf * (local.position + Vector3(local.size.x * dx, local.size.y * dy, local.size.z * dz))
					if not has_any:
						result = AABB(corner, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(corner)
	for child in node.get_children():
		var child_aabb := _global_aabb(child)
		if child_aabb.size != Vector3.ZERO or child is MeshInstance3D:
			if not has_any:
				result = child_aabb
				has_any = true
			else:
				result = result.merge(child_aabb)
	return result
