class_name IslandBuilder extends Node
const SceneryCache := preload("res://src/world/SceneryCache.gd")
var used_scenery_cache := false
@export var terrain_generator: TerrainGenerator
@export var prop_scatter: PropScatter
@export var set_registry: ModularSetRegistry

var _layout_rng := RandomNumberGenerator.new()

## Walls may meet, so footprints are compared a little inside them.
const FOOTPRINT_SHRINK := 1.0

var _placed_footprints: Array[Rect2] = []


func build_island(definition: IslandDefinition, parent_node: Node) -> void:
	_placed_footprints.clear()
	var baked := SceneryCache.read(definition.island_id, terrain_generator, prop_scatter)
	used_scenery_cache = not baked.is_empty()
	var terrain_mesh: ArrayMesh = baked.mesh if used_scenery_cache else terrain_generator.generate_terrain_mesh()
	var terrain_instance := MeshInstance3D.new()
	terrain_instance.name = "TerrainMesh"
	terrain_instance.mesh = terrain_mesh
	var terrain_material := StandardMaterial3D.new()
	terrain_material.vertex_color_use_as_albedo = true
	terrain_material.roughness = 0.92
	# The generated shoreline includes steep transition triangles whose winding
	# can be seen from either side. Rendering both faces prevents holes that let
	# the ocean and sky show through beneath settlements.
	terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain_instance.material_override = terrain_material
	var collision := StaticBody3D.new()
	collision.name = "TerrainCollision"
	# Layer 1 matches Player.collision_mask so feet hit the ground, not fall through.
	collision.collision_layer = 1
	collision.collision_mask = 0
	var shape := CollisionShape3D.new()
	var terrain_shape := terrain_mesh.create_trimesh_shape() as ConcavePolygonShape3D
	# Procedural terrain must support downward character/grounding queries even
	# when its generated triangle winding presents the opposite face to physics.
	terrain_shape.backface_collision = true
	shape.shape = terrain_shape
	collision.add_child(shape)
	parent_node.add_child(collision)
	parent_node.add_child(terrain_instance)

	prop_scatter.scatter(terrain_generator, parent_node, baked.get("layout", {}))

	if definition.has_port:
		_place_port_settlement(definition, parent_node)
	else:
		# Fixed per island: quests and the haven are placed by hand on these islands.
		_layout_rng.seed = definition.building_layout_seed
		for set_name in definition.use_building_sets:
			_place_building_set(set_name, definition, parent_node)

	_place_enemy_spawns(definition, parent_node)

func _place_building_set(set_name: String, definition: IslandDefinition, parent: Node) -> void:
	var prefab_paths: Array[String] = set_registry.get_set(set_name)
	if prefab_paths.is_empty(): return

	var buildings_node := Node3D.new()
	buildings_node.name = set_name.capitalize() + "Buildings"
	parent.add_child(buildings_node)

	var count := int(definition.building_density * 15)
	var half := definition.island_size * 0.3
	var island := parent.get_parent() as Island
	for i in range(count):
		var mesh_x := _layout_rng.randf_range(-half, half)
		var mesh_z := _layout_rng.randf_range(-half, half)
		var y := Grounding.mesh_height(terrain_generator, mesh_x, mesh_z)
		if y < 0.3:
			continue
		if y > 6.0:
			continue
		if terrain_generator.sample_surface_slope(mesh_x, mesh_z) > 0.4:
			continue

		var path := prefab_paths[_layout_rng.randi() % prefab_paths.size()]
		var scene := ResourceLoader.load(path) as PackedScene
		if not scene:
			continue
		var instance := scene.instantiate() as Node3D
		instance.position = Vector3(mesh_x, y, mesh_z)
		instance.rotation_degrees = Vector3(0, _layout_rng.randi() % 4 * 90, 0)
		buildings_node.add_child(instance)
		if island:
			Grounding.snap_node_to_island(instance, island)
		# Tested after every random draw, so the other buildings do not move.
		if _overlaps_placed(instance, _placed_footprints):
			buildings_node.remove_child(instance)
			instance.free()

## Remembers the footprint of a building that has room; true if it has none.
func _overlaps_placed(building: Node3D, placed: Array[Rect2]) -> bool:
	var box := Grounding._global_aabb(building)
	# A shed narrower than the shrink must not turn inside out.
	var shrink := minf(FOOTPRINT_SHRINK, minf(box.size.x, box.size.z) * 0.5)
	var footprint := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(-shrink)
	if placed.any(func(other: Rect2) -> bool: return other.intersects(footprint)):
		return true
	placed.append(footprint)
	return false

func _place_port_settlement(definition: IslandDefinition, parent: Node) -> void:
	var settlement := Node3D.new()
	settlement.name = "PortSettlement"
	parent.add_child(settlement)
	var town_x := definition.island_size * 0.24
	var pirate_town := definition.faction_owner == "pirates"
	var mansion_service_ring := definition.island_id == "mansion_isle"
	var scene_paths: Array[String] = []
	if mansion_service_ring:
		scene_paths = [
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_06.tscn",
		]
	elif pirate_town:
		scene_paths = [
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_House_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_House_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_House_03.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_03.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_04.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_05.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_06.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_07.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_Bar_01.tscn",
		]
	else:
		scene_paths = [
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_03.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_03.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_04.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_05.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_06.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_07.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_06.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_Bar_01.tscn",
		]
	var offsets: Array[Vector3] = [
		Vector3(-13.0, 0.0, -12.0), Vector3(0.0, 0.0, -15.0), Vector3(13.0, 0.0, -11.0),
		Vector3(-14.0, 0.0, 11.0), Vector3(0.0, 0.0, 16.0), Vector3(14.0, 0.0, 10.0),
		Vector3(-20.0, 0.0, 0.0), Vector3(20.0, 0.0, 0.0),
		Vector3(-22.0, 0.0, -17.0), Vector3(22.0, 0.0, -17.0),
		Vector3(-22.0, 0.0, 18.0), Vector3(22.0, 0.0, 18.0),
	]
	if mansion_service_ring:
		# Leave the central plateau to Kane's authored modular estate; servants,
		# tradespeople and dock offices form an outer service ring.
		offsets = [
			Vector3(-28.0, 0.0, -18.0), Vector3(28.0, 0.0, -17.0),
			Vector3(-30.0, 0.0, 15.0), Vector3(30.0, 0.0, 16.0),
		]
	var island := parent.get_parent() as Island
	for index in range(offsets.size()):
		var scene := load(scene_paths[index % scene_paths.size()]) as PackedScene
		if scene == null:
			continue
		var offset := offsets[index]
		var mesh_x := town_x + offset.x
		var mesh_z := offset.z
		var y := Grounding.mesh_height(terrain_generator, mesh_x, mesh_z)
		var instance := scene.instantiate() as Node3D
		instance.position = Vector3(mesh_x, y, mesh_z)
		instance.rotation.y = atan2(-offset.x, -offset.z)
		settlement.add_child(instance)
		if island:
			Grounding.snap_node_to_island(instance, island)

func _place_enemy_spawns(definition: IslandDefinition, parent: Node) -> void:
	var spawns := Node3D.new()
	spawns.name = "EnemySpawns"
	parent.add_child(spawns)
	for i in range(definition.enemy_spawn_points):
		var marker := Marker3D.new()
		marker.name = "Spawn_" + str(i)
		var x := randf_range(-80, 80)
		var z := randf_range(-80, 80)
		# Markers use mesh XZ so later systems querying mesh_height stay consistent.
		var mesh_x := x
		var mesh_z := -z
		marker.position = Grounding.ground_local(terrain_generator, mesh_x, mesh_z, 0.06)
		spawns.add_child(marker)
