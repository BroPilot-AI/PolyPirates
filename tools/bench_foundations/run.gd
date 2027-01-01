extends SceneTree
## Offline comparison. This directory is ignored by project import and excluded from exports.
const STOCK := "res://build/bench_foundations/BuildingFooting-v15.gd"
const ROUNDS := 12
var stock
var footing
var grounding
var rust
var islands := []
var initial := {}
var reference := {}
var surfaces := {}
var failures := 0
var supports := 0
var vertices := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var modes := ["stock", "gdscript"]
	if not FileAccess.file_exists(STOCK) or FileAccess.get_sha256(STOCK) != "36b46c0f1a4ca4e7600663bd97d863d661750e1373eb8151da5a93e04cc69d24":
		push_error("Stage the unmodified v1.5 reference first. See tools/bench_foundations/README.md.")
		_finish(1)
		return
	stock = load(STOCK)
	footing = load("res://src/world/BuildingFooting.gd")
	rust = footing._geometry
	if OS.get_cmdline_user_args().has("with-rust"):
		if rust == null:
			push_error("Build and import the native foundations extension first.")
			_finish(1)
			return
		modes.append("rust")
	grounding = load("res://src/world/Grounding.gd")
	_prepare()
	if initial.is_empty():
		push_error("No buildings to measure")
		_finish(1)
		return
	# Untimed warm-up and parity gate. Time the actual settlement, including mesh
	# and collision creation, then verify the result outside the stopwatch.
	if modes.has("rust"):
		_check_depth()
	for mode in modes:
		_trial(mode, -1)
	print("FOUNDATION islands=", islands.size(), " buildings=", initial.size(),
		" supports=", supports, " collision_vertices=", vertices, " differences=", failures)
	if failures == 0 and not OS.get_cmdline_user_args().has("check-only"):
		for iteration in ROUNDS:
			for i in modes.size():
				_trial(modes[(i + iteration) % modes.size()], iteration)
	print("FOUNDATION_DONE failures=", failures)
	_finish(int(failures > 0))


func _finish(code: int) -> void:
	initial.clear()
	reference.clear()
	surfaces.clear()
	rust = null
	for island in islands:
		island.free()
	islands.clear()
	preload("res://src/audio/GameExit.gd").request(self, code)


func _prepare() -> void:
	var data = load("res://src/world/island_data.tres")
	var layout = load("res://src/world/IslandLayout.gd")
	var named := []
	var minor := []
	for definition in data.island_definitions:
		(minor if definition.is_minor else named).append(definition)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in named.size():
		_spawn(named[i], layout.named_position(i, named.size(), rng))
	rng.seed = layout.MINOR_RING_SEED
	for i in minor.size():
		_spawn(minor[i], layout.minor_position(i, named.size(), rng))


func _spawn(definition, at: Vector3) -> void:
	var island = load("res://src/world/Island.gd").new()
	island.definition = definition
	island.position = at
	root.add_child(island)
	islands.append(island)
	grounding.ground_island_content(island)
	var terrain = island.builder.terrain_generator
	surfaces[terrain] = terrain.surface_grid
	for holder in island.get_node("Content").get_children():
		if holder.name == &"PortSettlement" or String(holder.name).ends_with("Buildings"):
			for building in holder.get_children():
				initial[building] = building.transform


func _trial(mode: String, iteration: int) -> void:
	footing._geometry = rust if mode == "rust" else null
	for terrain in surfaces:
		terrain.surface_grid = surfaces[terrain] if mode == "rust" else null
	var start := Time.get_ticks_usec()
	for island in islands:
		if mode == "stock":
			stock.settle_island(island)
		else:
			footing.settle_island(island)
	var elapsed := Time.get_ticks_usec() - start
	if iteration >= 0:
		print("TRIAL ", iteration, " ", mode, " ", elapsed)
	for building in initial:
		if iteration < 0 and mode == "rust":
			_check_geometry(building)
		var support = building.get_node_or_null("Footing")
		var state := [building.transform]
		if support != null:
			var shape = support.get_child(0).get_child(0).shape
			state.append(support.mesh.surface_get_arrays(0))
			state.append(shape.get_faces())
			if iteration < 0 and mode == "stock":
				supports += 1
				vertices += state[2].size()
			support.free()
		if iteration < 0 and mode == "stock":
			reference[building] = state
		elif reference[building] != state:
			failures += 1
			if failures <= 6:
				print("DIFF ", mode, " ", building.get_path(), " transform_match=", state[0] == reference[building][0],
					" support_count_match=", state.size() == reference[building].size())
		building.transform = initial[building]


# Compare packed arrays outside the timed section, including the lifted outlines.
func _check_geometry(building: Node3D) -> void:
	var faces: PackedVector3Array = footing._faces(building)
	var stairs := String(building.name).contains("Stairs")
	footing._geometry = null
	if rust.floor_points(faces, stairs) != footing._floor_points(faces, stairs):
		push_error("Floor sample mismatch at " + str(building.get_path()))
		failures += 1
	if rust.base_edges(faces) != footing._base_edges(faces):
		push_error("Outline mismatch at " + str(building.get_path()))
		failures += 1
	footing._geometry = rust


# Exercise the actual ship fallback against the same immutable island grids.
class DepthFixture extends Node3D:
	var islands := {}
	var sailing_depth: RefCounted


func _check_depth() -> void:
	if not ClassDB.class_exists(&"SailingDepth") or surfaces.values().has(null):
		push_error("Missing the native island or depth module")
		failures += 1
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 124
	var world := DepthFixture.new()
	var ship = load("res://src/ship/Ship.gd").new()
	ship._world_game = world
	var index: RefCounted = ClassDB.instantiate(&"SailingDepth")
	var probes := PackedVector3Array()
	for island in islands:
		world.islands[island.name] = island
		var terrain = island.builder.terrain_generator
		var grid = surfaces[terrain]
		index.add_island(island.global_position, island.definition.island_size, grid)
		terrain.surface_grid = null
		for i in 4096:
			var x := rng.randf_range(-280.0, 280.0)
			var z := rng.randf_range(-280.0, 280.0)
			if terrain.sample_surface_height(x, z) != grid.height(x, z):
				failures += 1
			if i < 320:
				probes.append(island.global_position + Vector3(x, 0, z))
	for point in probes:
		if ship._sample_shore(point) != index.sample(point):
			failures += 1
	print("DEPTH_CHECK heights=", islands.size() * 4096, " shore=", probes.size(), " differences=", failures)
	ship.free()
	world.free()
