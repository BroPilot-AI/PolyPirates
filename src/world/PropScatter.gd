class_name PropScatter extends Node
## Wind-sway look-alike of each grass mesh's own surface material; see _sway_material_for.
const GRASS_SWAY_SHADER := preload("res://src/world/grass_sway.gdshader")
## Source StandardMaterial3D -> ShaderMaterial, shared by every island's layer of that variant.
## Scattered pieces that sway with the grass; rocks and driftwood stay still.
const SWAYING_PLANTS: Array[String] = ["Bush", "Fern", "Flowers", "GroundLeaves", "Plants", "SugarCane", "Sunflower", "Vines"]
static var _sway_materials := {}
const PLANT_TOKENS: Array[String] = [
	"Plant", "Grass", "Flower", "Bush", "Fern", "Vine", "Tree", "Palm",
	"Leaf", "Leaves", "Reed", "Seaweed", "SugarCane", "Sunflower", "Mangrove",
]

## Radius of the flat base of trees and vines whose scenes do not say it, see Grounding.
const FOOT_SPREADS := {
	"SM_Env_Tree_Large_01.tscn": 2.13,
	"SM_Env_Tree_Large_02.tscn": 1.42,
	"SM_Env_Tree_Dead_01.tscn": 0.79,
	"SM_Env_Mangrove_Tree_01.tscn": 1.32,
	"SM_Env_Mangrove_Tree_02.tscn": 1.25,
	"SM_Env_Tree_Vines_01.tscn": 1.18,
	"SM_Env_Tree_Vines_02.tscn": 1.16,
	"SM_Env_Tree_Vines_03.tscn": 0.91,
	"SM_Env_Tree_Vines_04.tscn": 0.89,
}
## Radius of low, wide pieces that lie along the slope.
const LEAN_SPREADS := {
	"SM_Env_Rocks_01.tscn": 2.1,
	"SM_Env_Rocks_02.tscn": 2.1,
	"SM_Env_Mangrove_Roots_01.tscn": 1.78,
	"SM_Env_GroundLeaves_01.tscn": 2.31,
	"SM_Env_GroundLeaves_02.tscn": 1.31,
}
## Leaf litter is thin, so it lies on the slope instead of Grounding.LEAN_SINK in it. The second one's pivot is in its middle.
const LEAF_SINKS := {"SM_Env_GroundLeaves_01.tscn": -0.02, "SM_Env_GroundLeaves_02.tscn": -0.11}
const TUFT_RADIUS := 0.25
const TILE_SPAN := 4.0
const TILE_PADDING := 1.0
const TUFT_HEIGHT := 0.6
## Tufts are sunk this far below the ground surface.
const TUFT_SINK := 0.05
## A blade tip may brush this far into something.
## Half width of a full sized tuft's foot.
const TUFT_FOOT_SPREAD := 0.5
## A tuft that would have to sink further than this to meet the slope is left out.
const TUFT_MAX_DROP := 0.25
## So is a plant or rock whose base would stand further than this above the ground.
const MAX_OVERHANG := 0.12
## A blade tip may brush this far into something.
const TUFT_BRUSH := 0.07
## Reaches are rounded to this, so that only a few query shapes are made.
const REACH_STEP := 0.05
## Foliage is loose: only the inner part of a mesh box counts.
const FULLNESS := 0.8
const TRUNK_RADIUS := 0.35
const CROWN_FULLNESS := 0.6
const CROWN_FROM := 0.45
## Extra room around a late prop inside which plants are tested again.
const RECHECK_MARGIN := 1.0
@export var tree_scenes: Array[PackedScene] = []
@export var rock_scenes: Array[PackedScene] = []
@export var bush_scenes: Array[PackedScene] = []
@export var grass_scenes: Array[PackedScene] = []
@export var understory_scenes: Array[PackedScene] = []
@export var beach_scenes: Array[PackedScene] = []
@export var tree_count: int = 200
@export var rock_count: int = 50
@export var bush_count: int = 80
@export var grass_count: int = 120
@export var understory_count: int = 100
@export var beach_count: int = 24
@export var scatter_half_extent: float = 100.0
@export var settlement_clear_radius: float = 0.0
@export var settlement_clear_center := Vector2.ZERO
## Inner plaza that stays clear. Grass/understory fill the shop ring beyond this.
@export var courtyard_grass_keep: float = 0.16
@export var max_tree_slope: float = 0.55
@export var max_rock_slope: float = 0.35
@export var max_bush_slope: float = 0.7
var rocks: Array[Node3D] = []
var plants: Array[Node3D] = []
## One entry per grass layer: layer, transforms, slopes, mesh_transform. Kept
## because a headless build cannot read MultiMesh transforms back.
var grass_layers: Array[Dictionary] = []
var _terrain: TerrainGenerator
var _rng := RandomNumberGenerator.new()


func configure_for_definition(definition: IslandDefinition) -> void:
	scatter_half_extent = definition.island_size * 0.43
	tree_count = maxi(8, int(round(definition.tree_density * definition.island_size)))
	rock_count = maxi(4, int(round(definition.rock_density * definition.island_size)))
	bush_count = maxi(8, int(round(definition.tree_density * definition.island_size * 0.6)))
	understory_count = maxi(16, int(round(definition.tree_density * definition.island_size * 1.4)))
	beach_count = maxi(8, int(round(definition.island_size * 0.14)))
	settlement_clear_radius = definition.island_size * 0.13 if definition.has_port else 0.0
	settlement_clear_center = Vector2(definition.island_size * 0.24, 0.0) if definition.has_port else Vector2.ZERO
	# MultiMesh carpet density scales with island area, not tree density.
	grass_count = clampi(int(round(definition.island_size * 26.0)), 800, 6500)
	_rng.seed = definition.terrain_noise_seed * 7919 + 37


## Keep this order fixed. Each layer consumes the random stream left by the previous one.
func plan(terrain: TerrainGenerator) -> Dictionary:
	_terrain = terrain
	var layout := {}
	layout.trees = _plan_instances(tree_scenes, tree_count, 5.5, max_tree_slope, false)
	layout.rocks = _plan_instances(rock_scenes, rock_count, 4.0, max_rock_slope, true)
	layout.bushes = _plan_instances(bush_scenes, bush_count, 3.0, max_bush_slope, false)
	layout.grass = _plan_grass()
	layout.understory = _plan_instances(understory_scenes, understory_count, 1.4, 0.9, false, &"land", true)
	layout.beach = _plan_instances(beach_scenes, beach_count, 3.5, 0.45, false, &"beach", true)
	layout.rng_after = _rng.state
	return layout


func scatter(terrain: TerrainGenerator, parent_node: Node, layout: Dictionary = {}) -> void:
	_terrain = terrain
	if layout.is_empty():
		layout = plan(terrain)
	_rng.state = layout.rng_after
	_place_instances(tree_scenes, layout.trees, parent_node)
	_place_instances(rock_scenes, layout.rocks, parent_node)
	_place_instances(bush_scenes, layout.bushes, parent_node)
	_scatter_grass_layers(parent_node, layout.grass)
	_place_instances(understory_scenes, layout.understory, parent_node, &"land", true)
	_place_instances(beach_scenes, layout.beach, parent_node, &"beach", true)


func _plan_grass() -> Dictionary:
	if grass_scenes.is_empty() or grass_count <= 0 or _terrain == null:
		return {"transforms": [], "slopes": []}
	var variant_transforms: Array = []
	var variant_slopes: Array = []
	var variant_count := grass_scenes.size()
	for _i in range(variant_count):
		var no_transforms: Array[Transform3D] = []
		var no_slopes: Array[Vector2] = []
		variant_transforms.append(no_transforms)
		variant_slopes.append(no_slopes)
	var placed := 0
	for _attempt in range(grass_count * 6):
		if placed >= grass_count:
			break
		var mesh_x := _rng.randf_range(-scatter_half_extent, scatter_half_extent)
		var mesh_z := _rng.randf_range(-scatter_half_extent, scatter_half_extent)
		if Vector2(mesh_x, mesh_z).distance_to(settlement_clear_center) < settlement_clear_radius * courtyard_grass_keep:
			continue
		var surface_y := Grounding.mesh_height(_terrain, mesh_x, mesh_z)
		# Terrain vertex color turns green above beach_level + 0.5; keep tufts on
		# green ground so dark grass never sits on the sand band.
		if surface_y < _terrain.beach_level + 0.6:
			continue
		if _terrain.sample_surface_slope(mesh_x, mesh_z) > 0.7:
			continue
		# Skew toward earlier entries so plain tufts outnumber flowers/ferns.
		var variant := clampi(int(pow(_rng.randf(), 1.6) * float(variant_count)), 0, variant_count - 1)
		var yaw := _rng.randf_range(0.0, TAU)
		# Native tuft mesh is chest-high on the player; shin height reads right.
		var uniform_scale := _rng.randf_range(0.4, 0.65)
		var tuft_basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * uniform_scale)
		# Slight sink keeps tuft bases inside the triangle mesh on gentle slopes.
		# Counted even when left out, so the random draws stay the same.
		placed += 1
		var drop := surface_y - _lowest_ground(mesh_x, mesh_z, uniform_scale * TUFT_FOOT_SPREAD)
		if drop > TUFT_MAX_DROP:
			continue
		var origin := Vector3(mesh_x, surface_y - maxf(drop, TUFT_SINK), mesh_z)
		(variant_transforms[variant] as Array).append(Transform3D(tuft_basis, origin))
		(variant_slopes[variant] as Array).append(_ground_gradient(mesh_x, mesh_z))
	return {"transforms": variant_transforms, "slopes": variant_slopes}


## Each patch owns its mutable arrays so later trimming leaves the plan intact.
func _scatter_grass_layers(parent: Node, grass: Dictionary) -> void:
	var variant_transforms: Array = grass.transforms
	var variant_slopes: Array = grass.slopes
	for variant in range(variant_transforms.size()):
		var transforms: Array[Transform3D] = variant_transforms[variant]
		if transforms.is_empty():
			continue
		var source := _extract_layer_mesh(grass_scenes[variant])
		if source.mesh == null:
			continue
		var slopes: Array[Vector2] = variant_slopes[variant]
		# MultiMesh culls the whole AABB. Keep every tuft and its slope in
		# one patch so placement and later trimming use the same indices.
		var cells := {}
		for i in transforms.size():
			var at := transforms[i].origin
			var cell := Vector2i(floori(at.x / 32.0), floori(at.z / 32.0))
			cells.get_or_add(cell, []).append(i)
		for cell: Vector2i in cells:
			var patch: Array[Transform3D] = []
			var gradients: Array[Vector2] = []
			for index: int in cells[cell]:
				patch.append(transforms[index])
				gradients.append(slopes[index])
			var label := "GrassLayer_%d_%d_%d" % [variant, cell.x, cell.y]
			add_grass_layer(parent, label, source.mesh, source.mesh_transform, patch, gradients)


func add_grass_layer(
	parent: Node, layer_name: String, mesh: Mesh, mesh_transform: Transform3D,
	transforms: Array[Transform3D], slopes: Array[Vector2]
) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	# Custom data = ground slope under each tuft, so grass_sway bends from the soil line.
	multi.use_custom_data = true
	multi.mesh = mesh
	_fill_layer(multi, transforms, slopes, mesh_transform)
	var layer := MultiMeshInstance3D.new()
	layer.name = layer_name
	layer.multimesh = multi
	# Null for a non-StandardMaterial3D surface: that layer then stays static.
	layer.material_override = _sway_material_for(mesh)
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visibility_range_end = 64.0
	layer.visibility_range_end_margin = 12.0
	layer.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(layer)
	grass_layers.append({"layer": layer, "transforms": transforms, "slopes": slopes, "mesh_transform": mesh_transform})


func _fill_layer(multi: MultiMesh, transforms: Array[Transform3D], slopes: Array[Vector2], mesh_transform: Transform3D) -> void:
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index] * mesh_transform)
		multi.set_instance_custom_data(index, Color(slopes[index].x, slopes[index].y, 0.0, 0.0))


## Sorts a scattered piece so that it can be taken away again. Ground cover such
## as sand patches and driftwood is in neither list.
func remember(instance: Node3D, scene_file: String) -> void:
	if LEAN_SPREADS.has(scene_file):
		instance.set_meta(&"lean_spread", LEAN_SPREADS[scene_file])
	if LEAF_SINKS.has(scene_file):
		instance.set_meta(&"lean_sink", LEAF_SINKS[scene_file])
	if scene_file.contains("Rock"):
		instance.set_meta(&"scattered_rock", true)
		rocks.append(instance)
	elif PLANT_TOKENS.any(func(token: String) -> bool: return scene_file.contains(token)):
		if FOOT_SPREADS.has(scene_file):
			instance.set_meta(&"foot_spread", FOOT_SPREADS[scene_file])
		plants.append(instance)


## `solids` must not contain the rocks themselves.
func remove_blocked_rocks(solids) -> void:
	rocks = _without_blocked(rocks, func(rock: Node3D) -> bool:
		var size := _size_of(rock)
		return not solids.can_grow(_foot_of(rock), size.x * FULLNESS, size.y))


## Removes plants and tufts that are covered or cut into something solid. With
## `area`, only those around it are tested.
func remove_blocked_plants(solids, area := AABB()) -> void:
	var near := Rect2(area.position.x, area.position.z, area.size.x, area.size.z)
	if near.has_area():
		near = near.grow(RECHECK_MARGIN)
	plants = _without_blocked(plants, func(plant: Node3D) -> bool:
		return _is_near(near, plant.global_position) and _is_plant_blocked(solids, plant))
	# No bodies change during this synchronous loop. Discard the answers
	# before the next scatter or a late spawn can add a new obstacle.
	var empty_tiles := {}
	var full_pass: bool = not near.has_area() and solids.has_method(&"growth_tile_empty")
	for entry in grass_layers:
		var spread := _blade_spread(entry)
		_remove_tufts(entry, func(foot: Vector3, tuft: Transform3D) -> bool:
			if not _is_near(near, foot):
				return false
			var reach := spread * tuft.basis.get_scale().x
			if full_pass and maxf(TUFT_RADIUS, reach + REACH_STEP) < TILE_PADDING:
				var tile := Vector3i((foot / TILE_SPAN).floor())
				if not empty_tiles.has(tile):
					empty_tiles[tile] = solids.growth_tile_empty(tile, TILE_SPAN, TILE_PADDING, TUFT_HEIGHT)
				if empty_tiles[tile]:
					return false
			return _is_tuft_blocked(solids, foot, reach))




## `allowed_height` answers how tall growth at a foot may stand. A plant over that
## goes; a grass tuft shrinks to it, or goes when the answer is nothing.
func remove_trodden_plants(allowed_height: Callable) -> int:
	var before := _plant_count()
	plants = _without_blocked(plants, func(plant: Node3D) -> bool:
		var height := _size_of(plant).y
		return not _is_tree(plant) and allowed_height.call(_foot_of(plant), height) < height)
	for entry in grass_layers:
		_trim_tufts(entry, allowed_height)
	return before - _plant_count()


func _trim_tufts(entry: Dictionary, allowed_height: Callable) -> void:
	var layer := entry.layer as MultiMeshInstance3D
	var parent := layer.get_parent() as Node3D
	var box := layer.multimesh.mesh.get_aabb()
	var mesh_transform := entry.mesh_transform as Transform3D
	var transforms: Array[Transform3D] = []
	var slopes: Array[Vector2] = []
	for index in range(entry.transforms.size()):
		var tuft: Transform3D = entry.transforms[index]
		var foot := parent.to_global(tuft.origin + Vector3.UP * TUFT_SINK)
		var height := box.size.y * absf((tuft * mesh_transform).basis.get_scale().y)
		var allowed: float = allowed_height.call(foot, height)
		if allowed <= 0.0:
			continue
		if allowed < height:
			var top := (Transform3D(tuft.basis) * mesh_transform * box).end.y
			tuft = Transform3D(tuft.basis.scaled(Vector3.ONE * ((allowed + TUFT_SINK) / top)), tuft.origin)
		transforms.append(tuft)
		slopes.append(entry.slopes[index])
	entry.transforms = transforms
	entry.slopes = slopes
	_fill_layer(layer.multimesh, transforms, slopes, mesh_transform)


func _plant_count() -> int:
	return grass_layers.reduce(func(sum: int, entry: Dictionary) -> int: return sum + entry.transforms.size(), plants.size())


func _is_tree(plant: Node3D) -> bool:
	return String(plant.scene_file_path + plant.name).contains("Tree")


func _without_blocked(pieces: Array[Node3D], is_blocked: Callable) -> Array[Node3D]:
	var kept: Array[Node3D] = []
	for piece in pieces:
		if not is_instance_valid(piece):
			continue
		if not is_blocked.call(piece):
			kept.append(piece)
			continue
		piece.get_parent().remove_child(piece)
		piece.queue_free()
	return kept


func _is_near(near: Rect2, at: Vector3) -> bool:
	return not near.has_area() or near.has_point(Vector2(at.x, at.z))


func _foot_of(piece: Node3D) -> Vector3:
	return Vector3(piece.global_position.x, Grounding.global_bottom_y(piece), piece.global_position.z)


## Half width (x) and height (y) of the piece's mesh.
func _size_of(piece: Node3D) -> Vector2:
	var mesh_node := _find_mesh_instance(piece)
	if mesh_node == null:
		return Vector2(TUFT_RADIUS, TUFT_HEIGHT)
	var box := mesh_node.mesh.get_aabb()
	var scale := mesh_node.global_basis.get_scale().abs()
	return Vector2(maxf(box.size.x * scale.x, box.size.z * scale.z) * 0.5, box.size.y * scale.y)


func _is_plant_blocked(solids, plant: Node3D) -> bool:
	var size := _size_of(plant)
	var foot := _foot_of(plant)
	if not _is_tree(plant):
		return not solids.can_grow(foot, size.x * FULLNESS, size.y)
	# A tree is a thin trunk with a wide crown well above the ground.
	return not solids.can_grow(foot, TRUNK_RADIUS, size.y) \
		or solids.blocker_at(foot, size.x * CROWN_FULLNESS, size.y, size.y * CROWN_FROM) != null


## How far the blades of a full sized tuft reach out from its foot.
func _blade_spread(entry: Dictionary) -> float:
	var box := (entry.mesh_transform as Transform3D) * (entry.layer as MultiMeshInstance3D).multimesh.mesh.get_aabb()
	return maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))


func _is_tuft_blocked(solids, foot: Vector3, reach: float) -> bool:
	if not solids.can_grow(foot, TUFT_RADIUS, TUFT_HEIGHT):
		return true
	var radius := snappedf(reach - TUFT_BRUSH, REACH_STEP)
	return radius > TUFT_RADIUS and solids.blocker_at(foot, radius, TUFT_HEIGHT) != null


func _remove_tufts(entry: Dictionary, is_blocked: Callable) -> void:
	var layer := entry.layer as MultiMeshInstance3D
	var parent := layer.get_parent() as Node3D
	var transforms: Array[Transform3D] = []
	var slopes: Array[Vector2] = []
	for index in range(entry.transforms.size()):
		var tuft: Transform3D = entry.transforms[index]
		var foot := parent.to_global(tuft.origin + Vector3.UP * TUFT_SINK)
		if is_blocked.call(foot, tuft):
			continue
		transforms.append(tuft)
		slopes.append(entry.slopes[index])
	if transforms.size() == entry.transforms.size():
		return
	entry.transforms = transforms
	entry.slopes = slopes
	_fill_layer(layer.multimesh, transforms, slopes, entry.mesh_transform)


func _lowest_ground(mesh_x: float, mesh_z: float, radius: float) -> float:
	var lowest := Grounding.mesh_height(_terrain, mesh_x, mesh_z)
	for offset: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		lowest = minf(lowest, Grounding.mesh_height(_terrain, mesh_x + offset.x * radius, mesh_z + offset.y * radius))
	return lowest


## Terrain height change per metre along mesh X and Z at a tuft. Islands are only
## translated, so this is also the world-space slope the sway shader reads.
func _ground_gradient(mesh_x: float, mesh_z: float) -> Vector2:
	var span := 0.5
	return Vector2(
		Grounding.mesh_height(_terrain, mesh_x + span, mesh_z) - Grounding.mesh_height(_terrain, mesh_x - span, mesh_z),
		Grounding.mesh_height(_terrain, mesh_x, mesh_z + span) - Grounding.mesh_height(_terrain, mesh_x, mesh_z - span)
	) / (2.0 * span)


## Mesh and baked relative transform of a prefab's first MeshInstance3D.
func _extract_layer_mesh(scene: PackedScene) -> Dictionary:
	var result := {"mesh": null, "mesh_transform": Transform3D.IDENTITY}
	if scene == null:
		return result
	var instance := scene.instantiate()
	var found := _find_mesh_instance(instance)
	if found != null:
		result.mesh = found.mesh
		var xform := found.transform
		var walker := found.get_parent()
		while walker != null and walker != instance:
			if walker is Node3D:
				xform = (walker as Node3D).transform * xform
			walker = walker.get_parent()
		result.mesh_transform = xform
	instance.free()
	return result


## Sway twin of the material a grass layer drew before sway (the mesh's own
## surface material, not the prefab's surface override), so the look is unchanged.
static func _sway_material_for(mesh: Mesh) -> ShaderMaterial:
	return _sway_twin(mesh.surface_get_material(0) as StandardMaterial3D)


static func _sway_twin(source: StandardMaterial3D) -> ShaderMaterial:
	if source == null:
		return null
	if not _sway_materials.has(source):
		var sway := ShaderMaterial.new()
		sway.shader = GRASS_SWAY_SHADER
		sway.set_shader_parameter(&"albedo", source.albedo_color)
		sway.set_shader_parameter(&"texture_albedo", source.albedo_texture)
		_sway_materials[source] = sway
	return _sway_materials[source]


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _plan_instances(
	scenes: Array[PackedScene],
	count: int,
	min_spacing: float,
	max_slope: float,
	prefer_flat_large: bool,
	band: StringName = &"land",
	no_collision: bool = false
) -> Array:
	var placements := []
	if scenes.is_empty() or count <= 0:
		return placements
	var placed: Array[Vector2] = []
	for _attempt in range(count * 12):
		if placed.size() >= count:
			break
		var mesh_x := _rng.randf_range(-scatter_half_extent, scatter_half_extent)
		var mesh_z := _rng.randf_range(-scatter_half_extent, scatter_half_extent)
		if Vector2(mesh_x, mesh_z).distance_to(settlement_clear_center) < settlement_clear_radius * (0.28 if no_collision else 1.0):
			continue
		var surface_y := Grounding.mesh_height(_terrain, mesh_x, mesh_z)
		if band == &"beach":
			# Shore strip around beach_level.
			if surface_y < -0.15 or surface_y > _terrain.beach_level + 1.1:
				continue
		else:
			if surface_y < 0.0:
				continue
			if surface_y < _terrain.beach_level + 0.3 and not no_collision:
				continue
		var slope := _terrain.sample_surface_slope(mesh_x, mesh_z)
		if slope > max_slope:
			continue
		var too_close := false
		for p in placed:
			if Vector2(mesh_x, mesh_z).distance_squared_to(p) < min_spacing * min_spacing:
				too_close = true
				break
		if too_close:
			continue
		var index := _rng.randi_range(0, scenes.size() - 1)
		var scene := scenes[index]
		if prefer_flat_large and String(scene.resource_path).contains("Rock_Huge"):
			if slope > 0.22 or surface_y > 8.0:
				continue
		placed.append(Vector2(mesh_x, mesh_z))
		var scale_factor := _rng.randf_range(0.75, 1.25) if no_collision else _rng.randf_range(0.8, 1.2)
		if prefer_flat_large and String(scene.resource_path).contains("Rock_Huge"):
			scale_factor = _rng.randf_range(0.45, 0.75)
		placements.append([index, Vector3(mesh_x, surface_y, mesh_z), scale_factor, _rng.randf_range(0.0, 360.0)])
	return placements


func _place_instances(
	scenes: Array[PackedScene], placements: Array, parent: Node,
	band: StringName = &"land", no_collision: bool = false
) -> void:
	var island := parent.get_parent() as Island
	for placement: Array in placements:
		var scene := scenes[placement[0]]
		var instance := scene.instantiate() as Node3D
		if instance == null:
			continue
		instance.scale = Vector3.ONE * float(placement[2])
		instance.rotation_degrees = Vector3(0.0, placement[3], 0.0)
		instance.position = placement[1]
		if no_collision:
			_strip_collision(instance)
		var scene_file := String(scene.resource_path).get_file()
		if band == &"beach" and (scene_file.contains("Beach") or scene_file.contains("Flat_Sand")):
			instance.set_meta(&"ground_cover", true)
		if SWAYING_PLANTS.any(func(plant: String) -> bool: return scene_file.contains(plant)):
			var plant_mesh := _find_mesh_instance(instance)
			var sway := _sway_twin(plant_mesh.get_active_material(0) as StandardMaterial3D) if plant_mesh else null
			if sway:
				plant_mesh.set_surface_override_material(0, sway)
		# Low leaf litter has no navigational silhouette. Leave trunks,
		# harvestables and collision-bearing scenery at their authored range.
		if no_collision and ("Fern" in scene_file or "GroundLeaves" in scene_file or "Flowers" in scene_file):
			var detail := _find_mesh_instance(instance)
			if detail:
				detail.visibility_range_end = 60.0
				detail.visibility_range_end_margin = 9.0
				detail.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(instance)
		remember(instance, scene_file)
		if island:
			Grounding.snap_node_to_island(instance, island)
			_leave_out_if_hanging(instance, island)
		else:
			var bottom := Grounding.global_bottom_y(instance)
			instance.global_position.y += (placement[1].y + 0.02) - bottom


## A ledge too sharp to sink into or lie along: the piece would hang in the air.
func _leave_out_if_hanging(piece: Node3D, island: Node3D) -> void:
	if not (rocks.has(piece) or plants.has(piece)) or Grounding.overhang(piece, island, _terrain) <= MAX_OVERHANG:
		return
	rocks.erase(piece)
	plants.erase(piece)
	piece.free()


func _strip_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_strip_collision(child)
