extends RefCounted
## Read-only terrain and scatter plans. No prefab meshes, gameplay nodes or save data.
## Bump REVISION when changing terrain math, random draws or placement rules.
const REVISION := 1
const FOLDER := "res://src/world/baked"


static func signature(id: String, t: TerrainGenerator, s: PropScatter) -> PackedByteArray:
	var inputs := [
		REVISION, Engine.get_version_info().hex, id,
		t.resolution, t.size, t.height_scale, t.noise_scale, t.noise_seed, t.beach_level,
		t.seabed_margin, t.deep_seabed_height, t.settlement_center, t.settlement_radius, t.settlement_height,
		s._rng.state, s.tree_count, s.rock_count, s.bush_count, s.grass_count, s.understory_count, s.beach_count,
		s.scatter_half_extent, s.settlement_clear_radius, s.settlement_clear_center, s.courtyard_grass_keep,
		s.max_tree_slope, s.max_rock_slope, s.max_bush_slope,
	]
	for group: Array in [s.tree_scenes, s.rock_scenes, s.bush_scenes, s.grass_scenes, s.understory_scenes, s.beach_scenes]:
		var paths := PackedStringArray()
		for scene: PackedScene in group:
			paths.append(scene.resource_path)
		inputs.append(paths)
	return var_to_bytes(inputs)


static func bake(id: String, terrain: TerrainGenerator, scatter: PropScatter) -> Error:
	if not id.is_valid_identifier():
		return ERR_INVALID_PARAMETER
	var key := signature(id, terrain, scatter)
	var mesh := terrain.generate_terrain_mesh()
	var payload := var_to_bytes([terrain._height_cache, scatter.plan(terrain)])
	mesh.set_meta(&"recipe", key)
	mesh.set_meta(&"scenery", payload)
	mesh.set_meta(&"checksum", hash(payload))
	return ResourceSaver.save(mesh, FOLDER.path_join(id + ".res"), ResourceSaver.FLAG_COMPRESS)


static func read(id: String, terrain: TerrainGenerator, scatter: PropScatter) -> Dictionary:
	if not id.is_valid_identifier():
		return {}
	var path := FOLDER.path_join(id + ".res")
	if not ResourceLoader.exists(path):
		return {}
	# Each voyage owns its mesh. Drop the serialized plan once unpacked.
	var mesh := ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if mesh == null or mesh.get_meta(&"recipe", PackedByteArray()) != signature(id, terrain, scatter):
		return {}
	var count := terrain.resolution * terrain.resolution
	if mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) != count:
		return {}
	var payload: PackedByteArray = mesh.get_meta(&"scenery", PackedByteArray())
	if payload.is_empty() or hash(payload) != mesh.get_meta(&"checksum", -1):
		return {}
	var data = bytes_to_var(payload)
	if not data is Array or data.size() != 2 or not data[0] is PackedFloat32Array or data[0].size() != count:
		return {}
	if not data[1] is Dictionary or not data[1].has_all(["trees", "rocks", "bushes", "grass", "understory", "beach", "rng_after"]):
		return {}
	terrain.restore_heights(data[0])
	mesh.remove_meta(&"scenery")
	mesh.remove_meta(&"recipe")
	mesh.remove_meta(&"checksum")
	return {"mesh": mesh, "layout": data[1]}
