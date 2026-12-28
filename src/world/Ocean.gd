class_name Ocean
extends Node3D

## Same as MAX_CALM_SPOTS in Ocean.gdshader.
const MAX_CALM_SPOTS: int = 8
## The long waves of Ocean.gdshader, so hulls ride the sea that is drawn.
const WAVE_HEIGHT := 0.52
const STORM_SWELL := 1.7
const WAVE_FADE_START := 140.0
const WAVE_FADE_END := 190.0
const LOOP_SECONDS := 12.8
const LOOP_TILE := 45.0
## Wave heights of ocean_waves.png at a quarter of the size: 8 x 8 frames.
const WAVE_HEIGHTS := preload("res://src/world/ocean_heights.png")
const FRAMES_PER_ROW := 8
const FRAME_COUNT := 64
const FRAME_SIZE := 64

@export var plane_size: float = 100.0
@export var subdivisions: int = 32
@export var inner_rings: int = 2
## Undivided rings around the fine grid, each three times wider than the last,
## so the sea runs to the horizon instead of stopping at the fine grid edge.
@export var skirt_rings: int = 3
@export var water_material: Material

## Seconds the waves have been running, shared with the shader.
var sea_time: float = 0.0
var _wave_heights: PackedByteArray = WAVE_HEIGHTS.get_data()
var _calm_spots := PackedVector3Array()
var _calm_waterlines := PackedVector3Array()

@onready var camera: Camera3D = get_viewport().get_camera_3d()


func _ready() -> void:
	add_to_group("ocean")
	generate_ocean_grid()


func _process(delta: float) -> void:
	sea_time += delta
	water_material.set_shader_parameter(&"sea_time", sea_time)
	follow_camera()
	_calm_water_around_ships()


func generate_ocean_grid() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(plane_size, plane_size)
	mesh.subdivide_width = subdivisions
	mesh.subdivide_depth = subdivisions
	for x in range(-inner_rings, inner_rings + 1):
		for z in range(-inner_rings, inner_rings + 1):
			_add_tile(mesh, Vector3(x * plane_size, 0.0, z * plane_size))

	# Ocean.gdshader fades waves flat (wave_fade_end) before the fine grid
	# edge, so these two-triangle tiles meet it without cracks.
	var block := plane_size * float(2 * inner_rings + 1)
	for _ring in range(skirt_rings):
		var skirt_mesh := PlaneMesh.new()
		skirt_mesh.size = Vector2(block, block)
		for x in range(-1, 2):
			for z in range(-1, 2):
				if x != 0 or z != 0:
					_add_tile(skirt_mesh, Vector3(x * block, 0.0, z * block))
		block *= 3.0


func _add_tile(mesh: PlaneMesh, offset: Vector3) -> void:
	var plane := MeshInstance3D.new()
	plane.mesh = mesh
	if water_material:
		plane.material_override = water_material
	plane.position = offset
	add_child(plane)


func follow_camera() -> void:
	if not is_instance_valid(camera) or not camera.current:
		camera = get_viewport().get_camera_3d()
		if not is_instance_valid(camera):
			return
	global_position = get_follow_origin(camera.global_position)


## Rounds rather than floors, so the camera always sits inside the centre tile
## and the fine grid reaches at least inner_rings * plane_size in every direction.
func get_follow_origin(camera_position: Vector3) -> Vector3:
	return Vector3(
		roundf(camera_position.x / plane_size) * plane_size,
		0.0,
		roundf(camera_position.z / plane_size) * plane_size)


## Decks lie close to the water and waves are shorter than some hulls, so the
## shader sinks the crests at the nearest ships to each hull's own waterline.
func _calm_water_around_ships() -> void:
	if not is_instance_valid(camera):
		return
	var from := camera.global_position
	var ships := get_tree().get_nodes_in_group(Ship.GROUP).filter(
		func(ship: Ship) -> bool: return ship.is_visible_in_tree())
	ships.sort_custom(func(a: Ship, b: Ship) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	var spots := PackedVector3Array()
	var waterlines := PackedVector3Array()
	for ship: Ship in ships.slice(0, MAX_CALM_SPOTS):
		var ends: Array = Ship.HULL_ENDS[ship._get_hull_size()]
		var middle := ship.to_global(Vector3(0.0, 0.0, (ends[0] + ends[1]) * 0.5))
		spots.append(Vector3(middle.x, middle.z, (ends[1] - ends[0]) * 0.5))
		var up := Basis.from_euler(Vector3(ship.swell.y, ship.global_rotation.y, ship.swell.z)).y
		var rise := Vector2(-up.x / up.y, -up.z / up.y)
		var away := Vector2(middle.x - ship.global_position.x, middle.z - ship.global_position.z)
		waterlines.append(Vector3(ship.swell.x + rise.dot(away), rise.x, rise.y))
	_calm_spots = spots.duplicate()
	_calm_waterlines = waterlines.duplicate()
	water_material.set_shader_parameter(&"calm_spot_count", spots.size())
	spots.resize(MAX_CALM_SPOTS)
	water_material.set_shader_parameter(&"calm_spots", spots)
	waterlines.resize(MAX_CALM_SPOTS)
	water_material.set_shader_parameter(&"calm_waterlines", waterlines)


func sample_water_height(_world_pos: Vector3) -> float:
	# The calm sea level, for depth checks. get_swell() has the waves on top of it.
	return 0.0


func get_height(world_pos: Vector3) -> float:
	return sample_water_height(world_pos)


## How far the waves lift the sea at this place, for anything in the scene.
static func swell_at(node: Node, world_pos: Vector3) -> float:
	var ocean := node.get_tree().get_first_node_in_group(&"ocean") as Ocean if node.is_inside_tree() else null
	return ocean.get_swell(world_pos) if ocean != null else 0.0


## The water as it is drawn, for small boats: the waves, with the crests at a ship cut
## to her waterline by the same loop as in vertex().
static func surface_at(node: Node, world_pos: Vector3) -> float:
	var ocean := node.get_tree().get_first_node_in_group(&"ocean") as Ocean if node.is_inside_tree() else null
	if ocean == null:
		return 0.0
	var rise := ocean.get_swell(world_pos)
	for i in ocean._calm_spots.size():
		var spot := ocean._calm_spots[i]
		var line := ocean._calm_waterlines[i]
		var away := Vector2(world_pos.x - spot.x, world_pos.z - spot.y)
		var crest := maxf(rise - line.x - Vector2(line.y, line.z).dot(away), 0.0)
		rise -= crest * (1.0 - smoothstep(spot.z, spot.z * 2.0, away.length()))
	return rise


## The same sum as vertex() in Ocean.gdshader.
func get_swell(world_pos: Vector3) -> float:
	if not is_instance_valid(camera):
		return 0.0
	var place := Vector2(world_pos.x, world_pos.z)
	var away := place.distance_to(Vector2(camera.global_position.x, camera.global_position.z))
	if away >= WAVE_FADE_END:
		return 0.0
	var storm = water_material.get_shader_parameter(&"storm")
	var height := WAVE_HEIGHT * lerpf(1.0, STORM_SWELL, float(storm) if storm != null else 0.0)
	return height * (1.0 - smoothstep(WAVE_FADE_START, WAVE_FADE_END, away)) \
		* clampf(_patch_height(place, 190.0, 0.4) * 0.8 + _patch_height(place, 67.0, 2.3) * 0.55, -1.0, 1.0)


func _patch_height(place: Vector2, tile: float, angle: float) -> float:
	var axis := Vector2.from_angle(angle)
	var texel := Vector2(place.dot(axis), place.dot(Vector2(-axis.y, axis.x))) / tile * FRAME_SIZE - Vector2(0.5, 0.5)
	var frame := fposmod(sea_time / LOOP_SECONDS * sqrt(LOOP_TILE / tile) + angle, 1.0) * FRAME_COUNT
	var first := floori(frame)
	return lerpf(_frame_height(first, texel), _frame_height((first + 1) % FRAME_COUNT, texel), frame - first) / 127.5 - 1.0


func _frame_height(frame: int, texel: Vector2) -> float:
	var row := FRAMES_PER_ROW * FRAME_SIZE
	var corner := floori(frame / float(FRAMES_PER_ROW)) * FRAME_SIZE * row + frame % FRAMES_PER_ROW * FRAME_SIZE
	var x := floori(texel.x)
	var y := floori(texel.y)
	var left := posmod(x, FRAME_SIZE)
	var right := posmod(x + 1, FRAME_SIZE)
	var top := corner + posmod(y, FRAME_SIZE) * row
	var bottom := corner + posmod(y + 1, FRAME_SIZE) * row
	return lerpf(
		lerpf(_wave_heights[top + left], _wave_heights[top + right], texel.x - x),
		lerpf(_wave_heights[bottom + left], _wave_heights[bottom + right], texel.x - x), texel.y - y)
