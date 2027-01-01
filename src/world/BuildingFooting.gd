extends RefCounted
## A building is stood at the ground height of its middle, so on a slope one side
## hangs. Shut houses sink a little, and whatever still hangs gets a footing
## drawn straight down from the outline of its base: a plinth under walls, longer
## legs under stilts, never wider than what stands on it.

const InteriorCatalog := preload("res://src/world/InteriorCatalog.gd")
## Edges this close to the lowest point of the mesh make up the base.
const BASE_BAND := 0.45
const TOLERANCE := 0.1
const MAX_LOWER := 0.5
const SINK := 0.2
const STEP := 0.5
const TIMBER := Color(0.3, 0.21, 0.14)
const NODE_NAME := "Footing"
## Upward faces this close to the lowest point are floor, not roof or furniture.
const FLOOR_BAND := 0.6
## The lowest steps of a stair are meant to meet the ground.
const STAIR_FOOT := 0.3
const FLOOR_MIN_AREA := 0.05
const FLOOR_MIN_UP := 0.75
## A lifted floor clears the ground by this much.
const FLOOR_CLEAR := 0.02

# The native library only receives packed vertex arrays. A source checkout
# without a compiled extension can still load the same islands in GDScript.
static var _geometry: RefCounted = ClassDB.instantiate(&"FoundationGeometry") \
		if ClassDB.class_exists(&"FoundationGeometry") else null


static func settle_island(island: Node3D) -> void:
	var content := island.get_node_or_null("Content")
	var terrain: TerrainGenerator = island.builder.terrain_generator if content else null
	if terrain == null:
		return
	# The batch path uses island-relative XZ. Keep the callable for arbitrary
	# transforms, custom ground probes and the script-only comparison.
	var grid := terrain.surface_grid if _geometry != null and island.global_basis == Basis.IDENTITY else null
	var ground := func(at: Vector3) -> float:
		var local := island.to_local(at)
		return island.global_position.y + Grounding.mesh_height(terrain, local.x, local.z)
	for holder in content.get_children():
		if holder.name != &"PortSettlement" and not String(holder.name).ends_with("Buildings"):
			continue
		for building: Node3D in holder.get_children():
			# A walk-in floor must stay above the ground.
			var walk_in := InteriorCatalog.DOOR_XZ_BY_SCENE.has(InteriorCatalog.scene_key(building))
			settle(building, ground, not walk_in, grid, island.global_position)


## `ground` gives the height of the ground under a world position.
static func settle(building: Node3D, ground: Callable, may_lower: bool,
		grid: RefCounted = null, origin := Vector3.ZERO) -> void:
	var faces := _faces(building)
	var rise := _rise(faces, String(building.name).contains("Stairs"), ground)
	if rise > 0.0:
		building.global_position.y += rise + FLOOR_CLEAR
		# Edge deduplication snaps world coordinates to centimetres after a lift.
		faces = _faces(building)
	var edges := _base_edges(faces)
	if may_lower and rise <= 0.0:
		var gap := 0.0
		for at in edges:
			gap = maxf(gap, at.y - ground.call(at))
		var lower := minf(minf(gap, MAX_LOWER), maxf(-rise - FLOOR_CLEAR, 0.0))
		building.global_position.y -= lower
		for i in edges.size():
			edges[i].y -= lower
	if grid == null:
		_build(building, edges, ground)
	else:
		var faces_world: PackedVector3Array = grid.skirts(edges, origin, SINK, TOLERANCE)
		if not faces_world.is_empty():
			_add_footing(building, building.global_transform.affine_inverse() * faces_world)


## How far the ground stands above the floor where it is worst: negative is the
## room left under the lowest floor.
static func floor_rise(building: Node3D, ground: Callable) -> float:
	return _rise(_faces(building), String(building.name).contains("Stairs"), ground)


static func _rise(faces: PackedVector3Array, stairs: bool, ground: Callable) -> float:
	var rise := -INF
	for at in _floor_points(faces, stairs):
		rise = maxf(rise, float(ground.call(at)) - at.y)
	return 0.0 if rise == -INF else rise


static func _floor_points(faces: PackedVector3Array, stairs: bool) -> PackedVector3Array:
	if _geometry != null:
		return _geometry.floor_points(faces, stairs)
	var lowest := _lowest(faces)
	var from := lowest + (STAIR_FOOT if stairs else 0.0)
	var points := PackedVector3Array()
	for first in range(0, faces.size(), 3):
		var a := faces[first]
		var b := faces[first + 1]
		var c := faces[first + 2]
		var normal := (c - a).cross(b - a)
		var area := normal.length() * 0.5
		if area < FLOOR_MIN_AREA or normal.y / (area * 2.0) < FLOOR_MIN_UP:
			continue
		for at: Vector3 in [(a + b + c) / 3.0, (a * 4.0 + b + c) / 6.0, (a + b * 4.0 + c) / 6.0, (a + b + c * 4.0) / 6.0]:
			if at.y >= from and at.y <= lowest + FLOOR_BAND:
				points.append(at)
	return points


## Base points still hanging with no footing under them.
static func hanging_points(building: Node3D, ground: Callable) -> Array[Vector3]:
	var feet := PackedVector3Array()
	var footing := building.get_node_or_null(NODE_NAME) as MeshInstance3D
	if footing != null:
		for at in footing.mesh.get_faces():
			var world_at := footing.global_transform * at
			if world_at.y <= float(ground.call(world_at)):
				feet.append(world_at)
	var hanging: Array[Vector3] = []
	for at in _base_edges(_faces(building)):
		if at.y - float(ground.call(at)) > TOLERANCE and not Array(feet).any(func(foot: Vector3) -> bool:
				return Vector2(foot.x - at.x, foot.z - at.z).length() < 0.05):
			hanging.append(at)
	return hanging


## Every triangle of the building itself, in world space.
static func _faces(building: Node3D) -> PackedVector3Array:
	var faces := PackedVector3Array()
	# Owned nodes only: furniture hung in the building is not its base.
	var meshes: Array = building.find_children("*", "MeshInstance3D", true)
	if building is MeshInstance3D:
		meshes.append(building)
	for mesh_node: MeshInstance3D in meshes:
		if mesh_node.mesh != null and mesh_node.name != NODE_NAME:
			faces.append_array(mesh_node.global_transform * mesh_node.mesh.get_faces())
	return faces


static func _lowest(faces: PackedVector3Array) -> float:
	var lowest := INF
	for at in faces:
		lowest = minf(lowest, at.y)
	return lowest


## Consecutive pairs are oriented world-space segments no longer than STEP.
static func _base_edges(faces: PackedVector3Array) -> PackedVector3Array:
	if _geometry != null:
		return _geometry.base_edges(faces)
	var top := _lowest(faces) + BASE_BAND
	var seen := {}
	var edges := PackedVector3Array()
	for first in range(0, faces.size(), 3):
		for side in 3:
			var a := faces[first + side]
			var b := faces[first + (side + 1) % 3]
			if maxf(a.y, b.y) > top:
				continue
			var key := [a.snappedf(0.01), b.snappedf(0.01)]
			if seen.has(key) or seen.has([key[1], key[0]]):
				continue
			seen[key] = true
			var pieces := maxi(ceili(a.distance_to(b) / STEP), 1)
			for piece in pieces:
				edges.append(a.lerp(b, float(piece) / pieces))
				edges.append(a.lerp(b, float(piece + 1) / pieces))
	return edges


static func _build(building: Node3D, edges: PackedVector3Array, ground: Callable) -> void:
	var to_local := building.global_transform.affine_inverse()
	var faces := PackedVector3Array()
	for i in range(0, edges.size(), 2):
		var a := edges[i]
		var b := edges[i + 1]
		var under_a := Vector3(a.x, minf(float(ground.call(a)) - SINK, a.y), a.z)
		var under_b := Vector3(b.x, minf(float(ground.call(b)) - SINK, b.y), b.z)
		if maxf(a.y - under_a.y, b.y - under_b.y) <= TOLERANCE + SINK:
			continue
		for corner: Vector3 in [a, b, under_b, a, under_b, under_a]:
			faces.append(to_local * corner)
	if not faces.is_empty():
		_add_footing(building, faces)


static func _add_footing(building: Node3D, faces: PackedVector3Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for at in faces:
		tool.add_vertex(at)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = TIMBER
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var footing := MeshInstance3D.new()
	footing.name = NODE_NAME
	footing.mesh = tool.commit()
	footing.material_override = material
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	footing.add_child(body)
	building.add_child(footing)
