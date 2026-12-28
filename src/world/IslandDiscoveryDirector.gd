class_name IslandDiscoveryDirector
extends Node

## Per-frame radius check that charts islands when the player (or their ship)
## sails close enough. Mirrors MinorSiteDirector's discovery shape so the
## chart, minimap and fog of war all stay consistent.

const IslandLayout := preload("res://src/world/IslandLayout.gd")

## The chart is covered in squares, and each stays off for good once you have been near.
const CHART_GRID := 48
const CHARTED_FLAG := &"charted_sea"
## How far round the captain the cover comes off.
const SIGHT := 110.0

@export var discovery_margin: float = 50.0

var world: WorldGame
var _last_tile := Vector2i(-1, -1)
var _known_islands := -1


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_chart_starting_island()


func _process(_delta: float) -> void:
	if not is_instance_valid(world):
		return
	var tracker := _tracker()
	if not is_instance_valid(tracker):
		return
	var tracker_pos := _node_position(tracker)
	for island_value in world.islands.values():
		var island := island_value as Island
		if island == null or island.definition == null:
			continue
		var island_id := island.definition.island_id
		if island_id == world.starting_island:
			continue
		if GameState.discovered_islands.has(island_id):
			continue
		var radius := _discovery_radius(island.definition)
		if tracker_pos.distance_to(_node_position(island)) <= radius:
			_discover(island)
	_uncover_chart(tracker_pos)


static func tile_at(position: Vector3) -> Vector2i:
	var share := Vector2(position.x, position.z) / (IslandLayout.CHART_BOUNDS * 2.0) + Vector2(0.5, 0.5)
	return Vector2i((share * CHART_GRID).floor())


static func is_charted(position: Vector3) -> bool:
	return is_tile_charted(tile_at(position))


static func is_tile_charted(tile: Vector2i) -> bool:
	return Rect2i(0, 0, CHART_GRID, CHART_GRID).has_point(tile) \
		and (GameState.story_state.get_flag(CHARTED_FLAG, {}) as Dictionary).has(tile.y * CHART_GRID + tile.x)


## Only when the captain has moved a square on, or an island was added by finding it or by loading a save.
func _uncover_chart(here: Vector3) -> void:
	if tile_at(here) != _last_tile:
		_last_tile = tile_at(here)
		_uncover_round(here, SIGHT)
	if GameState.discovered_islands.size() == _known_islands:
		return
	_known_islands = GameState.discovered_islands.size()
	for island_value in world.islands.values():
		var island := island_value as Island
		if island != null and island.definition != null and GameState.discovered_islands.has(island.definition.island_id):
			_uncover_round(_node_position(island), _discovery_radius(island.definition))


func _uncover_round(center: Vector3, radius: float) -> void:
	var charted := (GameState.story_state.get_flag(CHARTED_FLAG, {}) as Dictionary).duplicate()
	var side := IslandLayout.CHART_BOUNDS * 2.0 / CHART_GRID
	var first := tile_at(center - Vector3(radius, 0.0, radius)).clampi(0, CHART_GRID - 1)
	var last := tile_at(center + Vector3(radius, 0.0, radius)).clampi(0, CHART_GRID - 1)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var middle := (Vector2(x, y) + Vector2(0.5, 0.5)) * side - Vector2.ONE * IslandLayout.CHART_BOUNDS
			if middle.distance_to(Vector2(center.x, center.z)) <= radius:
				charted[y * CHART_GRID + x] = true
	GameState.story_state.set_flag(CHARTED_FLAG, charted)


func _tracker() -> Node3D:
	if world.player_aboard and is_instance_valid(world.player_ship):
		return world.player_ship
	return world.player


func _node_position(node: Node3D) -> Vector3:
	# Tests may stub islands/ships outside the tree; fall back to local position.
	return node.global_position if node.is_inside_tree() else node.position


func _discovery_radius(definition: IslandDefinition) -> float:
	return IslandLayout.shore_radius(definition.island_size) + discovery_margin


func _discover(island: Island) -> void:
	var island_id := island.definition.island_id
	if GameState.discovered_islands.has(island_id):
		return
	GameState.discovered_islands.append(island_id)
	Events.toast_requested.emit("DISCOVERED", island.definition.display_name)
	Events.island_discovered.emit(island_id)


func _chart_starting_island() -> void:
	if not is_instance_valid(world):
		return
	var start_id := world.starting_island
	if start_id.is_empty():
		return
	if not GameState.discovered_islands.has(start_id):
		GameState.discovered_islands.append(start_id)
