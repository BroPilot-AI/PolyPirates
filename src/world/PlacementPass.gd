extends RefCounted
## Runs once the world is built: takes away rocks and plants that cut into
## something visible, makes room for furniture and props, and moves people who
## would stand inside something.

const VisibleSolids := preload("res://src/world/VisibleSolids.gd")
const PersonSettler := preload("res://src/world/PersonSettler.gd")
## In a town, taller growth than this stays only beside something solid.
const LOW_PLANT := 0.35
const BESIDE := 1.2
## A prop is tested this far up, so the sand and floor under it do not count.
const STEP_CLEAR := 0.15
## Room kept bare round a door, a stall or a fixed post.
const WALKED_CLEARANCE := 2.5
## Open ground keeps one cell of growth in this many, cut down to these heights.
const CLUMP_CELL := 1.0
const CLUMP_ONE_IN := 3
const CLUMP_MIN_TOP := 0.15
const CLUMP_MAX_TOP := 0.3
## Ships, sea and sky are not places to build around.
const SKIPPED_NAMES: Array[String] = ["Ocean", "Sky"]
## World children that are moved to open ground: weapon tables and quest chests.
const STANDING_PROPS: Array[String] = ["ArmouryDisplay", "BlackMarketDisplay", "QuestEvidence", "CharterSeal"]
## How far round where they were put they look.
const PROP_RINGS := 10
const PROP_SPOTS := 12
const PROP_STEP := 0.5
## The top of a ruin stair, this far behind its middle.
const STAIR_LANDING := 1.8
## A scene from one of these, put down later, is a prop standing where it was put.
const PREFAB_DIRS: Array[String] = [
	"res://Assets/PolygonPirates/Prefabs/Props/",
	"res://Assets/PolygonPirates/Prefabs/Buildings/",
	"res://Assets/models/props/",
]

var world: Node3D
var solids
var done := false
## Working time of the last run, without the frames it waited for.
var msec := 0
## Plants and tufts taken off trodden town ground.
var trodden := 0
var _settler: PersonSettler
var _active_ticks := 0


func run(target: Node3D) -> void:
	world = target
	# Disabled worlds lose their collision shapes. Wait for two consecutive
	# active physics ticks so a resumed town has floors and settled walkers.
	world.get_tree().physics_frame.connect(_wait_for_floors)


func _wait_for_floors() -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	# A paused simulation may keep just the island roots active to inspect
	# settlement geometry. Partial coverage still leaves some towns floorless.
	var islands: Dictionary = world.get("islands")
	var ready := world.can_process() if islands.is_empty() else islands.values().all(
		func(island: Node3D) -> bool: return island.can_process())
	_active_ticks = _active_ticks + 1 if ready else 0
	if _active_ticks < 2:
		return
	world.get_tree().physics_frame.disconnect(_wait_for_floors)
	var started := Time.get_ticks_usec()
	solids = VisibleSolids.new(world.get_world_3d())
	var scatters: Array = world.get("islands").values().map(
		func(island) -> PropScatter: return island.builder.prop_scatter)
	_map_world(scatters)
	_clear_rocks(scatters)
	var interiors = world.get("interior_director")
	if interiors != null:
		interiors.fit_furniture(solids)
	var dressing = world.get("synty_dressing")
	if dressing != null:
		dressing.fit_to(solids)
	_settle_standing_props()
	for scatter in scatters:
		scatter.remove_blocked_plants(solids)
		for plant: Node3D in scatter.plants:
			solids.add_tree(plant)
	_people().settle_all()
	_settle_animals()
	_clear_trodden()
	if dressing != null:
		_clear_stairs(dressing)
	msec = (Time.get_ticks_usec() - started) / 1000
	done = true
	_people().free_walled_in()
	watch_late_spawns()


## Tables and chests set down by directors: each gets open ground to stand on.
func _settle_standing_props() -> void:
	for prop: Node3D in _standing_props():
		_move_to_open_ground(prop)
		solids.add_tree(prop)


func _standing_props() -> Array:
	return world.get_children().filter(func(child: Node) -> bool:
		return child is Node3D and STANDING_PROPS.any(
			func(part: String) -> bool: return String(child.name).contains(part)))


## Stays where it is when nothing round it is clear.
func _move_to_open_ground(prop: Node3D) -> void:
	var origin := prop.global_position
	var above := origin.y - _ground_height(origin)
	for ring in range(PROP_RINGS + 1):
		for spot in range(PROP_SPOTS):
			var at := origin + Vector3.RIGHT.rotated(Vector3.UP, TAU * spot / PROP_SPOTS) * PROP_STEP * ring
			at.y = _ground_height(at) + above
			prop.global_position = at + Vector3.UP * STEP_CLEAR
			var blocked: bool = solids.is_covered(at) or solids.node_blocked(prop, 0.0)
			prop.global_position = at
			if not blocked and not _blocks_door(prop):
				return
	prop.global_position = origin


func _blocks_door(prop: Node3D) -> bool:
	var interiors = world.get("interior_director")
	if interiors == null:
		return false
	var box := Grounding._global_aabb(prop).grow(0.45)
	for entry in interiors.interiors:
		if box.has_point(entry.door) or box.intersects_segment(entry.door, entry.stand) != null:
			return true
	return false


## Terrain height of the island nearest to `at`.
func _ground_height(at: Vector3) -> float:
	var nearest: Island = null
	for island: Island in world.get("islands").values():
		if nearest == null or at.distance_squared_to(island.global_position) < at.distance_squared_to(nearest.global_position):
			nearest = island
	var local := at - nearest.global_position
	return nearest.global_position.y + Grounding.mesh_height(nearest.builder.terrain_generator, local.x, local.z)


## The one place later spawns pass through: story people wherever they are added,
## and props put straight into the world.
func watch_late_spawns() -> void:
	world.get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is StoryNPC or (node is Node3D and node.get_parent() == world):
		# Deferred: whoever added it has not finished placing it.
		_settle_late.call_deferred(node)


## Untyped: the node may be gone again by now.
func _settle_late(node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or not is_instance_valid(world) or not world.is_ancestor_of(node):
		return
	if node is StoryNPC:
		# Below sea level is a swimmer's place, not a post.
		if node.global_position.y >= 0.0 and not _people()._is_left_alone(node):
			settle_person(node)
	elif node is CutlassPirate or node is CombatPirate:
		if not node.is_in_group(CutlassPirate.CREW_GROUP):
			_people().fit_feet(node)
	elif _is_fixed_prop(node):
		settle_prop(node)


func _is_fixed_prop(node: Node) -> bool:
	if node is CollisionObject3D and not node is StaticBody3D:
		return false
	return ([node] + node.get_children()).any(func(part: Node) -> bool:
		return PREFAB_DIRS.any(func(dir: String) -> bool: return part.scene_file_path.begins_with(dir)))


## Townsfolk wade through nothing: tall growth goes from open ground in a
## settlement, and from doors, stalls, fixed posts and gang meeting grounds.
func _clear_trodden() -> void:
	trodden = 0
	var posts := _walked_points()
	for id: String in world.get("islands"):
		var island: Island = world.get("islands")[id]
		var radius: float = island.builder.terrain_generator.settlement_radius
		if radius <= 0.0:
			continue
		var centre := island.get_settlement_center_world()
		# Only posts within reach of the settlement circle can affect its grass.
		var nearby := posts.filter(func(at: Vector3) -> bool:
			return _flat_distance(at, centre) <= radius + WALKED_CLEARANCE + 0.01)
		var meetings: Array = TurfCatalog.districts_on(StringName(id)).map(
			func(street: StringName) -> Vector3: return centre + TurfCatalog.DISTRICTS[street].at)
		trodden += island.builder.prop_scatter.remove_trodden_plants(func(foot: Vector3, height: float) -> float:
			if _flat_distance(foot, centre) > radius:
				return height
			return _allowed_height(foot, height, nearby, meetings))


## A ruin stair leads somewhere: nothing tall grows at its top.
func _clear_stairs(dressing: Node) -> void:
	for asset: Node3D in dressing.placed_assets:
		if not asset.scene_file_path.contains("Temple_Stairs"):
			continue
		var top := asset.to_global(Vector3.FORWARD * STAIR_LANDING)
		var island: Island = world.get("islands")[String(asset.get_meta("island_id"))]
		trodden += island.builder.prop_scatter.remove_trodden_plants(func(foot: Vector3, height: float) -> float:
			return 0.0 if height > LOW_PLANT and _flat_distance(foot, top) < WALKED_CLEARANCE else height)


## How tall growth may stand here, inside a settlement: nothing where people walk,
## low clumps on open ground, as it grew against something.
func _allowed_height(foot: Vector3, height: float, posts: Array[Vector3], meetings: Array) -> float:
	if height <= LOW_PLANT:
		return height
	# The clump test is cheap and fails most open ground before the walked one.
	var top := height if _is_beside_something(foot) else _clump_height(foot)
	if top <= 0.0 or _is_walked(foot, posts, meetings):
		return 0.0
	return top


## Read from the position alone, so no random stream moves.
func _clump_height(foot: Vector3) -> float:
	var at := Vector2(foot.x, foot.z)
	if hash(Vector2i((at / CLUMP_CELL).floor())) % CLUMP_ONE_IN != 0:
		return 0.0
	return lerpf(CLUMP_MIN_TOP, CLUMP_MAX_TOP, float(hash(Vector2i(at * 100.0)) % 101) / 100.0)


func _walked_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var interiors = world.get("interior_director")
	if interiors != null:
		for entry: Dictionary in interiors.interiors:
			points.append(entry.door)
	var market = world.get("market_stall_director")
	if market != null:
		for stall: Node3D in market.stalls:
			points.append(stall.global_position)
	for person: Node3D in _people().posted():
		points.append(person.global_position)
	return points


func _is_walked(foot: Vector3, posts: Array[Vector3], meetings: Array) -> bool:
	for post in posts:
		if _flat_distance(foot, post) < WALKED_CLEARANCE:
			return true
	for meeting: Vector3 in meetings:
		if _flat_distance(foot, meeting) < TurfDirector.GANG_FAR:
			return true
	return false


func _is_beside_something(foot: Vector3) -> bool:
	return solids.blocker_at(foot, BESIDE, 1.0, solids.STEP_HEIGHT, VisibleSolids.LAYER | VisibleSolids.TRUNK_LAYER) != null


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## For a prop built after the pass.
func settle_prop(node: Node3D) -> void:
	if solids == null:
		return
	solids.add_tree(node)
	var area: AABB = Grounding._global_aabb(node)
	for island in world.get("islands").values():
		island.builder.prop_scatter.remove_blocked_plants(solids, area)


## False if there is no free spot within reach: see PersonSettler.
func settle_person(person: Node3D) -> bool:
	return solids != null and _people().settle(person)


func _settle_animals() -> void:
	var wildlife = world.get("wildlife_director")
	if wildlife == null:
		return
	for animal in wildlife.animals:
		if is_instance_valid(animal):
			animal.settle(solids)


func _people() -> PersonSettler:
	if _settler == null:
		_settler = PersonSettler.new(world, solids)
	return _settler


func _map_world(scatters: Array) -> void:
	var skip := {}
	for child in world.get_children():
		if (SKIPPED_NAMES + STANDING_PROPS).any(func(part: String) -> bool: return String(child.name).contains(part)):
			skip[child] = true
	for scatter in scatters:
		for piece: Node3D in scatter.rocks + scatter.plants:
			skip[piece] = true
	var dressing = world.get("synty_dressing")
	if dressing != null:
		for asset: Node3D in dressing.placed_assets:
			if not asset in dressing.moored_boats:
				skip[asset] = true
	for hung in world.find_children("InteriorDressing", "Node3D", true, false):
		skip[hung] = true
	solids.add_tree(world, skip)


func _clear_rocks(scatters: Array) -> void:
	for scatter in scatters:
		scatter.remove_blocked_rocks(solids)
	for scatter in scatters:
		for rock: Node3D in scatter.rocks:
			solids.add_tree(rock)
