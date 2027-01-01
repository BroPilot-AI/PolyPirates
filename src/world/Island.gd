class_name Island extends Node3D
@export var definition: IslandDefinition
@onready var builder: IslandBuilder
@onready var spawn_points: Node3D = get_node_or_null("SpawnPoints")
const BiomeCatalog := preload("res://src/world/IslandBiomeCatalog.gd")
const BuildingFooting := preload("res://src/world/BuildingFooting.gd")

func _ready() -> void:
	if not definition: return
	name = definition.display_name
	if not Engine.is_editor_hint():
		_build()

func _build() -> void:
	configure_builder()
	var content := Node3D.new()
	content.name = "Content"
	add_child(content)
	builder.build_island(definition, content)
	# Discovery is handled when the player sails within range.


## Also used by the offline scenery baker, without spawning any gameplay nodes.
func configure_builder() -> void:
	builder = IslandBuilder.new()
	builder.name = "IslandBuilder"
	add_child(builder)
	var terrain_gen := TerrainGenerator.new()
	terrain_gen.noise_seed = definition.terrain_noise_seed
	terrain_gen.noise_scale = definition.terrain_noise_scale
	terrain_gen.height_scale = definition.terrain_height_scale
	terrain_gen.size = definition.island_size
	terrain_gen.beach_level = definition.beach_height
	if definition.has_port:
		terrain_gen.settlement_center = Vector2(definition.island_size * 0.24, 0.0)
		# Mansion Isle owns a full multi-wing estate, courtyard, artillery and
		# service ring. Give that authored composition a broad formal plateau;
		# ordinary ports retain their tighter waterfront shelf.
		terrain_gen.settlement_radius = definition.island_size * (0.23 if definition.island_id == "mansion_isle" else 0.13)
		terrain_gen.settlement_height = maxf(definition.beach_height + 0.9, 2.4)
	builder.terrain_generator = terrain_gen
	add_child(terrain_gen)

	var scatter := PropScatter.new()
	BiomeCatalog.apply_to_scatter(scatter, StringName(definition.island_id), definition)
	# Fallback if biome assets failed to load.
	if scatter.tree_scenes.is_empty():
		scatter.tree_scenes = [
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_PalmTree_01.tscn"),
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_PalmTree_Tall_01.tscn"),
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Tree_Large_01.tscn"),
		]
	if scatter.rock_scenes.is_empty():
		scatter.rock_scenes = [
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Large_01.tscn"),
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rocks_01.tscn"),
		]
	if scatter.bush_scenes.is_empty():
		scatter.bush_scenes = [
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Bush_01.tscn"),
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Plants_01.tscn"),
		]
	if scatter.grass_scenes.is_empty():
		scatter.grass_scenes = [
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Grass_01.tscn"),
			preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_GrassPatch_01.tscn"),
		]
	builder.prop_scatter = scatter
	add_child(scatter)

	var registry := ModularSetRegistry.new()
	builder.set_registry = registry
	add_child(registry)


func get_spawn_point(index: int = 0) -> Vector3:
	if spawn_points and spawn_points.get_child_count() > index:
		return spawn_points.get_child(index).global_position
	return global_position


func get_settlement_center_world() -> Vector3:
	if definition == null or builder == null or builder.terrain_generator == null:
		return global_position
	var local_x := definition.island_size * 0.24
	var height := Grounding.mesh_height(builder.terrain_generator, local_x, 0.0)
	return global_position + Vector3(local_x, height, 0.0)


## Snap scattered props/buildings to the triangle mesh after the island is ready.
func ground_content() -> int:
	var adjusted := Grounding.ground_island_content(self)
	# After the last snap, which would undo it.
	BuildingFooting.settle_island(self)
	return adjusted
