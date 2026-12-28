class_name SyntySandboxDressing
extends Node3D

const Catalog := preload("res://src/world/SyntySandboxCatalog.gd")
const VisibleSolids := preload("res://src/world/VisibleSolids.gd")

## How far a prop must stay from an interior door, metres.
const DOOR_CLEARANCE := 0.8
const CUT_ALLOWED := 0.1
const STEM_RADIUS := 0.35
const STEM_HEIGHT := 2.0
## A wanted poster is read from this far in front of it, at this height.
const POSTER_EYE := 1.3
const POSTER_NEAR := 0.8
const POSTER_FAR := 8.0
## Props whose shapes come this close were placed as one thing.
const TOUCH := 0.3
## A group moves level, so no member's ground may change by much more than the first's.
const SLOPE_ALLOWED := 0.2
## Walls and stilts may sink this far into a slope rather than come apart.
const STRUCTURE_SLOPE_ALLOWED := 1.2
const STEPS: Array[float] = [1.5, 3.0, 4.5, 6.0, 8.0, 10.0]
const DIRECTIONS := 8
## A structure of several pieces needs more room, so it looks further.
const GROUP_REACH := 40.0
const GROUP_STEP := 2.0
const GROUP_DIRECTIONS := 16

var world: WorldGame
var district_roots: Dictionary = {}
var placed_assets: Array[Node3D] = []
var moored_boats: Array[Node3D] = []
## One entry per set of ground props that move together: island_id, members.
var groups: Array[Dictionary] = []
## island id -> footprints and doors of that town, for the second look in fit_to.
var _town_bounds: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	for island_id in Catalog.RECIPES:
		_build_district(StringName(island_id))


func _build_district(island_id: StringName) -> void:
	var island := world.islands.get(String(island_id)) as Island
	if island == null or island.builder == null or island.builder.terrain_generator == null:
		return
	var root := Node3D.new()
	root.name = "%sLifeDressing" % String(island_id).to_pascal_case()
	root.set_meta("island_id", island_id)
	add_child(root)
	district_roots[island_id] = root
	var settlement := island.get_node_or_null("Content/PortSettlement")
	# Buildings only: the settlement also holds a ground mesh under the whole town.
	var buildings: Array = settlement.find_children("SM_Bld_*", "Node3D", false, false) if settlement else []
	var footprints := _footprints_of(buildings)
	var doors := _doors_of(buildings)
	_town_bounds[island_id] = {"footprints": footprints, "doors": doors}
	var grounded: Array[Node3D] = []
	for index in Catalog.get_recipe(island_id).size():
		var entry: Dictionary = Catalog.get_recipe(island_id)[index]
		var packed := load(String(entry.scene)) as PackedScene
		if packed == null:
			continue
		var instance := packed.instantiate() as Node3D
		instance.name = "Dressing%02d_%s" % [index + 1, String(entry.scene).get_file().get_basename()]
		instance.set_meta("syntystore_asset", true)
		instance.set_meta("island_id", island_id)
		instance.set_meta("source_scene", String(entry.scene))
		instance.set_meta("group", String(entry.get("group", "")))
		var scale_value := float(entry.get("scale", 1.0))
		instance.scale = Vector3.ONE * scale_value
		instance.rotation_degrees.y = float(entry.get("yaw", 0.0))
		# Keep collision on solid dressing (rocks, buildings, large props) so the
		# player does not walk through the map. Only strip soft flora/clutter.
		if _should_disable_collision(String(entry.scene)):
			_disable_collision(instance)
		else:
			_enable_walkable_collision(instance)
		_light_lantern(instance, String(entry.scene))
		root.add_child(instance)
		if StringName(entry.get("anchor", &"ground")) == &"dock":
			_place_at_dock(instance, island_id, entry.get("offset", Vector3.ZERO) as Vector3, float(entry.get("draft", 0.15)))
			moored_boats.append(instance)
			placed_assets.append(instance)
		else:
			var offset := entry.get("offset", Vector3.ZERO) as Vector3
			# "exact" pieces are laid out together on low flat ground: none is pulled toward town.
			instance.global_position = Grounding.ground_island_offset(island, offset, -INF) if entry.has("exact") else _ground_point(island, offset)
			if entry.has("foot_spread"):
				instance.set_meta(&"foot_spread", float(entry.foot_spread))
			Grounding.snap_node_to_island(instance, island)
			instance.set_meta("authored", instance.global_transform)
			grounded.append(instance)
	# Grouped where authored, before anything has stepped.
	for members in _group_props(grounded):
		if _step_group(members, footprints, doors, null, island):
			groups.append({"island_id": island_id, "members": members})
			placed_assets.append_array(members)
		else:
			_discard(members)


## Tests each group's real shape against the visible world and against the groups
## before it. One that cuts into something steps outward whole, or goes whole.
func fit_to(solids) -> void:
	# Structures first: small things can step round them, not the other way.
	var order := groups.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.members.size() > b.members.size())
	for group in order:
		var island_id: StringName = group.island_id
		var town: Dictionary = _town_bounds[island_id]
		var island := world.islands.get(String(island_id)) as Island
		var members: Array[Node3D] = group.members
		if _step_group(members, town.footprints, town.doors, solids, island):
			for member in members:
				solids.add_tree(member)
		else:
			groups.erase(group)
			for member in members:
				placed_assets.erase(member)
			_discard(members)


func _discard(members: Array[Node3D]) -> void:
	for member in members:
		member.queue_free()


## Splits the props into sets that touch, rest on each other, or share a "group".
func _group_props(props: Array[Node3D]) -> Array:
	var sets: Array = []
	for prop in props:
		var mine: Array[Node3D] = [prop]
		for other in sets.duplicate():
			if other.any(func(member: Node3D) -> bool: return _belong_together(prop, member)):
				mine.append_array(other)
				sets.erase(other)
		sets.append(mine)
	for members: Array[Node3D] in sets:
		members.sort_custom(func(a: Node3D, b: Node3D) -> bool: return props.find(a) < props.find(b))
	sets.sort_custom(func(a: Array, b: Array) -> bool: return props.find(a[0]) < props.find(b[0]))
	return sets


func _belong_together(a: Node3D, b: Node3D) -> bool:
	var named := String(a.get_meta("group", ""))
	if named != "" and named == String(b.get_meta("group", "")):
		return true
	return _world_bounds(a).grow(TOUCH).intersects(_world_bounds(b)) and _reaches(a, b) and _reaches(b, a)


## True if the boxes of `b`'s meshes, grown a little, meet the real shape of `a`.
func _reaches(a: Node3D, b: Node3D) -> bool:
	var shape := VisibleSolids.new(a.get_world_3d())
	shape.add_tree(a)
	return shape.node_blocked(b, -TOUCH)


func _place_at_dock(instance: Node3D, island_id: StringName, offset: Vector3, draft: float = 0.15) -> void:
	for body in instance.find_children("*", "CollisionObject3D", true, false):
		body.add_to_group(Cannonball.SMALL_BOATS)
	var dock := world.get_fishing_activity_for_island(String(island_id)) as Node3D
	if is_instance_valid(dock):
		instance.global_position = dock.global_transform * offset
		# Every decorative hull owns an authored draft; rowboats default shallow,
		# while sailing hulls sit deep enough that decks—not keels—meet the camera.
		instance.global_position.y = -draft
	else:
		var island := world.islands.get(String(island_id)) as Island
		instance.global_position = island.global_position + Vector3(island.definition.island_size * 0.5, 0.18, 0.0)


func _ground_point(island: Island, offset: Vector3) -> Vector3:
	var center := island.get_settlement_center_world()
	var candidate := center + island.global_basis * offset
	var local := candidate - island.global_position
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	# Recipes live around the settlement core; if an aggressive terrain seed
	# puts an outer prop below the waterline, pull it halfway toward town.
	if height < 0.65:
		candidate = center + island.global_basis * (offset * 0.55)
		local = candidate - island.global_position
		height = Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	candidate.y = island.global_position.y + maxf(height, 0.65) + 0.02
	return candidate


## Recipe offsets are fixed while settlement layouts are not, so a stall could
## land inside a shop (it hid the Port Royal barber), or a wall across a doorway
## (Port Royal's Shanty_Preset_04). Steps the prop outward until it stands clear
## of every building and doorway; false if nothing nearby is clear.
func _step_clear_of(
	instance: Node3D, footprints: Array[AABB], doors: Array[Vector3] = [], solids = null, island: Island = null
) -> bool:
	var members: Array[Node3D] = [instance]
	return _step_group(members, footprints, doors, solids, island)


## The same for props that move as one rigid thing.
func _step_group(
	members: Array[Node3D], footprints: Array[AABB], doors: Array[Vector3], solids, island: Island
) -> bool:
	if _all_fit(members, footprints, doors, solids):
		return true
	var origins: Array = members.map(func(member: Node3D) -> Vector3: return member.global_position)
	var directions := DIRECTIONS if members.size() == 1 else GROUP_DIRECTIONS
	for radius: float in _search_radii(members.size()):
		for step in range(directions):
			var angle := TAU * float(step) / float(directions)
			if _move_group(members, origins, Vector3(cos(angle), 0.0, sin(angle)) * radius, island) \
					and members.all(func(member: Node3D) -> bool: return _is_dry(member, island)) \
					and _all_fit(members, footprints, doors, solids):
				return true
	for index in range(members.size()):
		members[index].global_position = origins[index]
	return false


func _search_radii(size: int) -> Array:
	if size == 1:
		return STEPS
	return range(1, int(GROUP_REACH / GROUP_STEP) + 1).map(
		func(ring: int) -> float: return ring * GROUP_STEP)


## A lone prop settles onto the new ground. A group keeps its shape and refuses
## ground too uneven for that; a wall or stilts sinks to its lowest footing.
func _move_group(members: Array[Node3D], origins: Array, shift: Vector3, island: Island) -> bool:
	var rise := 0.0
	if island != null and members.size() > 1:
		var changes: Array = origins.map(
			func(origin: Vector3) -> float: return _ground_change(island, origin, shift))
		var named := String(members[0].get_meta("group", "")) != ""
		rise = changes.min() if named else changes[0]
		if float(changes.max()) - float(changes.min()) > (STRUCTURE_SLOPE_ALLOWED if named else SLOPE_ALLOWED):
			return false
	for index in range(members.size()):
		members[index].global_position = origins[index] + shift + Vector3.UP * rise
	if island != null and members.size() == 1:
		Grounding.snap_node_to_island(members[0], island)
	return true


func _ground_change(island: Island, from: Vector3, shift: Vector3) -> float:
	var local := from - island.global_position
	var terrain := island.builder.terrain_generator
	return Grounding.mesh_height(terrain, local.x + shift.x, local.z + shift.z) \
		- Grounding.mesh_height(terrain, local.x, local.z)


func _all_fit(members: Array[Node3D], footprints: Array[AABB], doors: Array[Vector3], solids) -> bool:
	# A structure stands close against houses by design, so it is judged by doors
	# and real shapes, not by the building boxes a lone prop must stay out of.
	var boxes: Array[AABB] = footprints
	if members.size() > 1:
		boxes = []
	return members.all(func(member: Node3D) -> bool: return _fits(member, boxes, doors, solids))


## The minor sandbars are flat at their own beach height, under 0.65 m.
func _is_dry(instance: Node3D, island: Island) -> bool:
	return island == null or Grounding.global_bottom_y(instance) >= minf(island.definition.beach_height, 0.65)


func _fits(instance: Node3D, footprints: Array[AABB], doors: Array[Vector3], solids) -> bool:
	if _intrudes(instance, footprints, doors):
		return false
	return solids == null or not (_cuts_in(instance, solids) or _hides_a_poster(instance))


func _hides_a_poster(instance: Node3D) -> bool:
	var director = world.get("wanted_poster_director") if world != null else null
	if director == null:
		return false
	var meshes: Array = instance.find_children("*", "MeshInstance3D", true, false)
	if instance is MeshInstance3D:
		meshes.append(instance)
	for poster: Node3D in director.posters:
		var post := poster.get_child(0) as Node3D
		var eye := post.global_position + Vector3.UP * POSTER_EYE
		var front := post.global_basis.z.normalized()
		for mesh: MeshInstance3D in meshes:
			if mesh.mesh == null:
				continue
			var to_local := mesh.global_transform.affine_inverse()
			if mesh.get_aabb().intersects_segment(to_local * (eye + front * POSTER_NEAR), to_local * (eye + front * POSTER_FAR)) != null:
				return true
	return false


## True if the prop's shape is inside something visible. Plants are tested by
## their stem only; wall vines belong on walls.
func _cuts_in(instance: Node3D, solids) -> bool:
	var file := String(instance.get_meta("source_scene", "")).get_file()
	if file.begins_with("SM_Env_") and not file.contains("Rock"):
		if file.contains("Vines_Wall"):
			return false
		var foot := Vector3(instance.global_position.x, Grounding.global_bottom_y(instance), instance.global_position.z)
		return not solids.can_grow(foot, STEM_RADIUS, STEM_HEIGHT)
	return solids.node_blocked(instance, CUT_ALLOWED)


## Tests where the prop stands, not its whole box: building bounds include
## porches and yards, where a barrel or cart belongs. Doorways are the exception:
## any part of the prop over one blocks it.
func _intrudes(instance: Node3D, footprints: Array[AABB], doors: Array[Vector3] = []) -> bool:
	var at := instance.global_position
	for footprint in footprints:
		if at.x > footprint.position.x and at.x < footprint.end.x \
				and at.z > footprint.position.z and at.z < footprint.end.z:
			return true
	return _covers_a_door(instance, doors)


## Oriented, per mesh: a long wall's world AABB would also cover doors it only
## passes diagonally near.
func _covers_a_door(instance: Node3D, doors: Array[Vector3]) -> bool:
	if doors.is_empty():
		return false
	var meshes: Array = instance.find_children("*", "MeshInstance3D", true, false)
	if instance is MeshInstance3D:
		meshes.append(instance)
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		var scale_xz := maxf(mesh.global_basis.get_scale().x, 0.01)
		var box := mesh.get_aabb().grow(DOOR_CLEARANCE / scale_xz)
		var to_local := mesh.global_transform.affine_inverse()
		for door in doors:
			var p := to_local * door
			if p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z:
				return true
	return false


## Where people walk in: InteriorDirector's door for every interior building.
func _doors_of(buildings: Array) -> Array[Vector3]:
	var doors: Array[Vector3] = []
	for building in buildings:
		if building is Node3D and InteriorCatalog.role_for_node(building) != &"":
			doors.append((building as Node3D).to_global(InteriorCatalog.door_local(building)))
	return doors


## Building bounds shrunk by a metre, so a prop against a wall still counts as clear.
func _footprints_of(buildings: Array) -> Array[AABB]:
	var footprints: Array[AABB] = []
	for building in buildings:
		if building is Node3D:
			footprints.append(_world_bounds(building).grow(-1.0))
	return footprints


func _world_bounds(node: Node3D) -> AABB:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		var part := mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(part) if found else part
		found = true
	return bounds


func _light_lantern(instance: Node3D, scene_path: String) -> void:
	if instance == null or not scene_path.contains("Lantern"):
		return
	if instance.get_node_or_null("StreetLamp") != null:
		return
	var lamp := OmniLight3D.new()
	lamp.name = "StreetLamp"
	lamp.light_energy = 1.25
	lamp.light_color = Color(1.0, 0.78, 0.42)
	lamp.omni_range = 8.5
	lamp.position = Vector3(0.0, 1.55, 0.0)
	instance.add_child(lamp)


func _should_disable_collision(scene_path: String) -> bool:
	var lower := scene_path.to_lower()
	for token in ["plant", "grass", "flower", "leaf", "vine", "bush", "fern", "weed", "reed"]:
		if lower.contains(token):
			return true
	return false


func _disable_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_collision(child)


func _enable_walkable_collision(node: Node) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		body.collision_layer = 1
		body.collision_mask = 0
	for child in node.get_children():
		_enable_walkable_collision(child)


func get_island_dressing_count(island_id: StringName) -> int:
	var total := 0
	for asset in placed_assets:
		if is_instance_valid(asset) and asset.get_meta("island_id", &"") == island_id:
			total += 1
	return total


func get_unique_asset_count() -> int:
	var names: Dictionary = {}
	for asset in placed_assets:
		if is_instance_valid(asset):
			names[String(asset.get_meta("source_scene", asset.name))] = true
	return names.size()


func get_moored_boat_count() -> int:
	return moored_boats.size()


func all_ground_dressing_is_dry() -> bool:
	for asset in placed_assets:
		if not is_instance_valid(asset) or asset in moored_boats:
			continue
		var island := world.islands.get(String(asset.get_meta("island_id", &""))) as Island
		if not _is_dry(asset, island):
			return false
	return not placed_assets.is_empty()
