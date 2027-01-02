extends RefCounted
## Finds a free place for people who would stand inside something or each other.

const WORLD_LAYER := 1
const FootPlacement := preload("res://src/world/FootPlacement.gd")
const MOVE_STEP := 0.3
const MOVE_RINGS := 10
const MOVE_SPOTS := 16
const FLOOR_TOLERANCE := 0.4
const FOOT_PAD := 0.02
const CHEST_HEIGHT := 0.9
const HEAD_HEIGHT := 1.75
const PERSON_SPACING := 1.0
## Leave a little room for idle gestures beside posts and shop walls.
const IDLE_RADIUS := 0.44
## Feet are stood on a visible floor found this far above or below them.
const SEAT_UP := 0.5
const SEAT_DOWN := 0.8
## Townsfolk under a roof with no room may walk this many rings to the open.
const OUTDOOR_RINGS := 24

var world: Node3D
var solids
## Kept by instance id, so each stuck person is reported once.
var warned: Dictionary = {}
var _people: Array[Node3D] = []
## People already settled: a later one gives way to them.
var _placed: Array[Node3D] = []
var _character_rids: Array[RID] = []


func _init(target: Node3D, map) -> void:
	world = target
	solids = map


## Moves a person who cannot stand, or stands on somebody, to the nearest free spot
## on the same floor and the same side of every wall. False if there is none within reach.
func settle(person: Node3D) -> bool:
	if try_settle(person):
		return true
	if not warned.has(person.get_instance_id()):
		warned[person.get_instance_id()] = true
		push_warning("No free place to stand near %s" % person.name)
	return false


## Callers testing a candidate may handle a failed search themselves.
func try_settle(person: Node3D) -> bool:
	# People settled earlier may have left the world since.
	_people = _people.filter(func(one) -> bool: return is_instance_valid(one))
	_placed = _placed.filter(func(one) -> bool: return is_instance_valid(one) and one != person)
	_seat(person)
	fit_feet(person)
	var from := person.global_position
	var fits: bool = solids.can_stand(from) and not _is_crowded(_placed, person, from)
	# Residents gesture at home before they take their first step, too.
	if fits and (not person is StoryNPC or _has_idle_room(person, from)):
		_placed.append(person)
		return true
	_character_rids.assign(world.find_children("*", "CharacterBody3D", true, false).map(
		func(body: CharacterBody3D) -> RID: return body.get_rid()))
	var cover: MeshInstance3D = solids.cover_over(from + Vector3.UP * HEAD_HEIGHT)
	if person is StoryNPC:
		# A resident forced out of a wide obstruction still needs room to
		# wave. Keep optional nudges and counter staff within two rings.
		var rings := MOVE_RINGS if not fits and _is_resident(person) else 2
		if _move_to_free_spot(person, cover != null, rings, true):
			return true
	# A tight counter can still be usable. Keep its keeper there if moving
	# farther would take them away from the counter.
	if fits:
		_placed.append(person)
		return true
	if _move_to_free_spot(person, cover != null):
		return true
	# A fountain or arch that someone stands inside is not a roof he was under.
	var blocker: MeshInstance3D = solids.blocker_at(from, solids.PERSON_RADIUS, solids.PERSON_HEIGHT, solids.STEP_HEIGHT)
	if cover != null and cover == blocker and _move_to_free_spot(person, false):
		return true
	if cover != null and _is_resident(person) and _move_to_free_spot(person, false, OUTDOOR_RINGS):
		return true
	return false


## Settled people who keep their spot: everyone but the strolling townsfolk.
func posted() -> Array[Node3D]:
	var town = world.get("town_population")
	var residents: Array = [] if town == null else town.people
	return _placed.filter(func(one: Node3D) -> bool:
		return is_instance_valid(one) and not one in residents)


func _is_resident(person: Node3D) -> bool:
	var town = world.get("town_population")
	return town != null and person in town.people


## Stands the feet on what can be seen there: a deck, footing or the sand, which
## the walkable collision does not follow exactly.
func _seat(person: Node3D) -> void:
	var from := person.global_position
	# A resident lifted onto a high deck could never walk down again.
	var up := Grounding.WALK_STEP if _is_resident(person) else SEAT_UP
	var floor_y: float = solids.floor_under(from + Vector3.UP * up, up + SEAT_DOWN)
	var sand := _sand_under(from)
	if sand <= from.y + up:
		floor_y = maxf(floor_y, sand)
	if floor_y >= from.y - SEAT_DOWN and absf(floor_y + FOOT_PAD - from.y) > FOOT_PAD:
		_move(person, Vector3(from.x, floor_y + FOOT_PAD, from.z))


func fit_feet(person: Node3D) -> void:
	if person is StoryNPC:
		person.solids = solids
	var land := _island_at(person.global_position)
	if land != null:
		var existing := person.find_child("FootPlacement", true, false) as FootPlacement
		if existing:
			existing.island = land
			existing.solids = solids
			return
		FootPlacement.new().attach(person, land, solids)


func _sand_under(at: Vector3) -> float:
	var island := _island_at(at)
	return Grounding.ground_world(island, at, 0.0).y if island != null else -INF


func _island_at(at: Vector3) -> Island:
	var islands = world.get("islands")
	if islands == null:
		return null
	for island: Island in islands.values():
		var local := at - island.global_position
		if Vector2(local.x, local.z).length() < island.definition.island_size * 0.5:
			return island
	return null


func _has_idle_room(person: Node3D, at: Vector3) -> bool:
	if _is_resident(person):
		return world.town_population.has_walking_room(solids, at) \
			and world.town_population.has_hem_room(solids, at)
	return solids.blocker_at(at, IDLE_RADIUS, solids.PERSON_HEIGHT, solids.STEP_HEIGHT,
		solids.LAYER | solids.TRUNK_LAYER) == null


func _move_to_free_spot(person: Node3D, roofed: bool, rings: int = MOVE_RINGS, idle_room := false) -> bool:
	var from := person.global_position
	for ring in range(1, rings + 1):
		for spot in range(MOVE_SPOTS):
			var angle := TAU * float(spot) / float(MOVE_SPOTS)
			var at := _floor_at(from + Vector3(cos(angle), 0.0, sin(angle)) * MOVE_STEP * ring, from.y)
			if idle_room and (at == Vector3.INF or not _has_idle_room(person, at)):
				continue
			if at != Vector3.INF and _is_free(person, from, at, roofed):
				_move(person, at)
				_seat(person)
				_placed.append(person)
				return true
	return false


func settle_all() -> void:
	_people.clear()
	_placed.clear()
	for node in world.find_children("*", "Node3D", true, false):
		if node is StoryNPC or node is CutlassPirate or node is CombatPirate:
			_people.append(node as Node3D)
	# Townsfolk go last, so a named story person keeps the spot.
	var town = world.get("town_population")
	var residents: Array = [] if town == null else town.people
	var order := _people.filter(func(one: Node3D) -> bool: return not one in residents)
	order.append_array(_people.filter(func(one: Node3D) -> bool: return one in residents))
	for person: Node3D in order:
		if not _is_left_alone(person):
			settle(person)


## Townsfolk who start with no way out get another place. Their path check
## needs the finished map, so this comes after everything else.
func free_walled_in() -> void:
	var town = world.get("town_population")
	if town == null:
		return
	for person: Node3D in town.people:
		if town.free_if_walled_in(person):
			settle(person)


## The crew follow the captain, walkers move every frame and anyone on a ship is
## carried by it.
func _is_left_alone(person: Node3D) -> bool:
	if person.is_in_group(CutlassPirate.CREW_GROUP):
		return true
	if person is StreetCutlassPirate and (person as StreetCutlassPirate).is_walking():
		return true
	var holder := person.get_parent()
	while holder != null and not holder is RigidBody3D:
		holder = holder.get_parent()
	return holder != null


## The walkable ground at `at`, if it is close to the height given.
func _floor_at(at: Vector3, height: float) -> Vector3:
	var hit := _ray(Vector3(at.x, height + 1.0, at.z), Vector3(at.x, height - 1.0, at.z))
	if hit.is_empty() or hit.collider is RigidBody3D or absf(hit.position.y - height) > FLOOR_TOLERANCE:
		return Vector3.INF
	return Vector3(at.x, hit.position.y + FOOT_PAD, at.z)


func _is_free(person: Node3D, from: Vector3, at: Vector3, roofed: bool) -> bool:
	if not solids.can_stand(at) or solids.is_covered(at + Vector3.UP * HEAD_HEIGHT) != roofed:
		return false
	# Front faces only: someone inside a wall must still be able to leave it.
	if not _ray(from + Vector3.UP * CHEST_HEIGHT, at + Vector3.UP * CHEST_HEIGHT, false).is_empty():
		return false
	return not _is_crowded(_people, person, at) and not _is_crowded(_placed, person, at)


func _is_crowded(others: Array[Node3D], person: Node3D, at: Vector3) -> bool:
	for other in others:
		if other != person and is_instance_valid(other) and other.global_position.distance_to(at) < PERSON_SPACING:
			return true
	return false


func _ray(from: Vector3, to: Vector3, back_faces := true) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER)
	ray.hit_back_faces = back_faces
	ray.exclude = _character_rids
	return world.get_world_3d().direct_space_state.intersect_ray(ray)


## Also corrects every remembered position, or the person would jump back.
func _move(person: Node3D, at: Vector3) -> void:
	var from := person.global_position
	person.global_position = at
	if person is CutlassPirate and person.get("_post") != Vector3.INF:
		(person as CutlassPirate).hold_post(at)
	var interiors = world.get("interior_director")
	if interiors != null:
		for entry in interiors.interiors:
			if (entry.stand as Vector3).distance_to(from) < 0.2:
				entry.stand = at
	var town = world.get("town_population")
	if town != null:
		for record in town._records:
			if record.get("person") == person:
				record["home"] = at
				record["target"] = at
				record["route"] = []
