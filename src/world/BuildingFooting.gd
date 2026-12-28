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


static func settle_island(island: Node3D) -> void:
	var content := island.get_node_or_null("Content")
	var terrain: TerrainGenerator = island.builder.terrain_generator if content else null
	if terrain == null:
		return
	var ground := func(at: Vector3) -> float:
		var local := island.to_local(at)
		return island.global_position.y + Grounding.mesh_height(terrain, local.x, local.z)
	for holder in content.get_children():
		if holder.name != &"PortSettlement" and not String(holder.name).ends_with("Buildings"):
			continue
		for building: Node3D in holder.get_children():
			# A walk-in floor must stay above the ground.
			var walk_in := InteriorCatalog.DOOR_XZ_BY_SCENE.has(InteriorCatalog.scene_key(building))
			settle(building, ground, not walk_in)


## `ground` gives the height of the ground under a world position.
static func settle(building: Node3D, ground: Callable, may_lower: bool) -> void:
	var rise := floor_rise(building, ground)
	if rise > 0.0:
		building.global_position.y += rise + FLOOR_CLEAR
	var edges := _base_edges(building)
	if may_lower and rise <= 0.0:
		var gap := 0.0
		for edge: Array in edges:
			for at: Vector3 in edge:
				gap = maxf(gap, at.y - ground.call(at))
		var lower := minf(minf(gap, MAX_LOWER), maxf(-rise - FLOOR_CLEAR, 0.0))
		building.global_position.y -= lower
		for edge: Array in edges:
			edge[0].y -= lower
			edge[1].y -= lower
	_build(building, edges, ground)


## How far the ground stands above the floor where it is worst: negative is the
## room left under the lowest floor.
static func floor_rise(building: Node3D, ground: Callable) -> float:
	var faces := _faces(building)
	var lowest := _lowest(faces)
	var from := lowest + (STAIR_FOOT if String(building.name).contains("Stairs") else 0.0)
	var rise := -INF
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
				rise = maxf(rise, float(ground.call(at)) - at.y)
	return 0.0 if rise == -INF else rise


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
	for edge: Array in _base_edges(building):
		for at: Vector3 in edge:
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
			for at in mesh_node.mesh.get_faces():
				faces.append(mesh_node.global_transform * at)
	return faces


static func _lowest(faces: PackedVector3Array) -> float:
	var lowest := INF
	for at in faces:
		lowest = minf(lowest, at.y)
	return lowest


## The base outline in world space, cut into pieces no longer than STEP.
static func _base_edges(building: Node3D) -> Array:
	var faces := _faces(building)
	var lowest := _lowest(faces)
	var seen := {}
	var edges: Array = []
	for first in range(0, faces.size(), 3):
		for side in 3:
			var a := faces[first + side]
			var b := faces[first + (side + 1) % 3]
			var key := [a.snappedf(0.01), b.snappedf(0.01)]
			if maxf(a.y, b.y) > lowest + BASE_BAND or seen.has(key) or seen.has([key[1], key[0]]):
				continue
			seen[key] = true
			var pieces := maxi(ceili(a.distance_to(b) / STEP), 1)
			for piece in pieces:
				edges.append([a.lerp(b, float(piece) / pieces), a.lerp(b, float(piece + 1) / pieces)])
	return edges


static func _build(building: Node3D, edges: Array, ground: Callable) -> void:
	var to_local := building.global_transform.affine_inverse()
	var faces := PackedVector3Array()
	for edge: Array in edges:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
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
