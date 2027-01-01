extends SceneTree
## Headless cache parity check. Also runs as an external script against an exported pack.

var failures := 0
var cached_usec := 0
var live_usec := 0
var tufts := 0
var props := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _new_island(definition):
	var island = load("res://src/world/Island.gd").new()
	island.definition = definition
	island.configure_builder()
	return island


func _check(definition, cache) -> void:
	var id: String = definition.island_id
	var island = _new_island(definition)
	var terrain = island.builder.terrain_generator
	var scatter = island.builder.prop_scatter
	var start := Time.get_ticks_usec()
	var entry: Dictionary = cache.read(id, terrain, scatter)
	cached_usec += Time.get_ticks_usec() - start
	_expect(not entry.is_empty(), id + " has no current bake")
	if entry.is_empty():
		island.free()
		return

	var live = _new_island(definition)
	var generator = live.builder.terrain_generator
	var planner = live.builder.prop_scatter
	start = Time.get_ticks_usec()
	var mesh: ArrayMesh = generator.generate_terrain_mesh()
	var plan: Dictionary = planner.plan(generator)
	live_usec += Time.get_ticks_usec() - start
	_expect(terrain._height_cache == generator._height_cache, id + " heights")
	_expect(terrain._half == generator._half and terrain._step == generator._step, id + " grid")
	_expect(entry.mesh.surface_get_arrays(0) == mesh.surface_get_arrays(0), id + " terrain surface")
	for key in plan:
		_expect(entry.layout.get(key) == plan[key], id + " placement mismatch in " + str(key))
	for layer in plan.grass.transforms:
		tufts += layer.size()
	for key in ["trees", "rocks", "bushes", "understory", "beach"]:
		props += plan[key].size()
	island.free()
	live.free()


func _check_misses(definition, cache) -> void:
	var island = _new_island(definition)
	var t = island.builder.terrain_generator
	var s = island.builder.prop_scatter
	var id: String = definition.island_id
	var state: int = s._rng.state
	_expect(cache.read("unbaked_island", t, s).is_empty(), "unknown island")
	t.noise_seed += 1
	_expect(cache.read(id, t, s).is_empty(), "stale terrain seed")
	t.noise_seed -= 1
	s.grass_count += 1
	_expect(cache.read(id, t, s).is_empty(), "stale biome")
	s.grass_count -= 1
	s.grass_scenes.reverse()
	_expect(cache.read(id, t, s).is_empty(), "variant order changed")
	s.grass_scenes.reverse()
	_expect(not t._cache_ready and s._rng.state == state, "cache miss changed generation state")
	s._rng.randi()
	_expect(cache.read(id, t, s).is_empty(), "incoming RNG changed")
	island.free()


func _run() -> void:
	var data = load("res://src/world/island_data.tres")
	var cache = load("res://src/world/SceneryCache.gd")
	for definition in data.island_definitions:
		_check(definition, cache)
	_check_misses(data.island_definitions[0], cache)
	print("SCENERY_CHECK islands=", data.island_definitions.size(), " grass=", tufts, " prop_candidates=", props,
		" live_us=", live_usec, " cached_us=", cached_usec, " failures=", failures)
	preload("res://src/audio/GameExit.gd").request(self, int(failures != 0))
