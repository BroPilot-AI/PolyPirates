class_name SeaTrafficDirector
extends Node

const Catalog := preload("res://src/ship/SeaTrafficCatalog.gd")
const TRAFFIC_SHIP_SCENE := preload("res://src/ship/SeaTrafficShip.tscn")
const ConflictRules := preload("res://src/ship/SeaConflictRules.gd")
const PrizeCatalog := preload("res://src/ship/LegendaryShipCatalog.gd")
const PrizeOutcomes := preload("res://src/ship/PrizeCaptainOutcomes.gd")
const Captains := preload("res://src/ship/CaptainLedger.gd")

## How long a sunk ship leaves a gap before its owner sends another.
const REPLACEMENT_SECONDS := 180.0

var world: Node3D
var ships: Array = []
var distress_interval: float = 300.0
var _distress_timer: float = 90.0
var _conflict_timer: float = 8.0
var _recovery_timer: float = 12.0
var _rival_timer: float = 45.0
var _ghost_timer: float = 20.0
var _replacement_timer: float = 0.0
var _ghost_ship: SeaTrafficShip
## prize_id -> the last ship sent to take it back.
var _recovery_hunters: Dictionary = {}
var _rival_spawned: Dictionary = {}


static func get_effective_spawn_count(profile_id: StringName, base_count: int, powder_destroyed: bool, martial_corridor: bool = false, raider_accord: bool = false, open_charter: bool = false, fort_navy_delta: int = 0, fort_raider_delta: int = 0, merchant_delta: int = 0) -> int:
	var result := base_count
	if powder_destroyed and profile_id == &"navy_cutters":
		result = maxi(result - 1, 0)
	if martial_corridor and profile_id == &"navy_cutters":
		result += 1
	if raider_accord and profile_id == &"unaffiliated_raider":
		result += 1
	if open_charter and profile_id == &"merchant_brig":
		result += 1
	if profile_id == &"navy_cutters":
		result = maxi(result + fort_navy_delta, 0)
	if profile_id == &"unaffiliated_raider":
		result = maxi(result + fort_raider_delta, 0)
	if profile_id == &"merchant_brig":
		result = maxi(result + merchant_delta, 0)
	return result


static func get_open_water_observer_position(reference_ship: Vector3, island_center: Vector3, separation: float = 42.0) -> Vector3:
	# Place encounter observers radially farther offshore. A fixed world-space
	# offset can point inland on half the archipelago and visibly bury a hull.
	var outward := Vector3(reference_ship.x - island_center.x, 0.0, reference_ship.z - island_center.z).normalized()
	if outward.is_zero_approx():
		outward = Vector3.RIGHT
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	return reference_ship + outward * 20.0 + tangent * maxf(separation, 42.0)


static func get_route_clearance(island_size: float) -> float:
	# The generated shelf, full Synty rig silhouette, and turning radius all need
	# water around them. Large Synty brigs remain visually enormous well beyond
	# their collision hull, so lanes also clear the authored shoreline cameras.
	return maxf(island_size * 0.8 + 220.0, 320.0)


func setup(owner_world: Node3D) -> void:
	world = owner_world
	Events.ship_sank.connect(_on_ship_sank)
	if not Events.regional_day.is_connected(Captains.advance_day):
		Events.regional_day.connect(Captains.advance_day)
		Events.market_supply_changed.connect(Captains.shipment)
		Events.relief_delivered.connect(Captains.relief)
	# Live battles do not survive a scene change. Allow time to regroup.
	for id in PrizeCatalog.get_ship_ids():
		Captains.recover(id)
	_spawn_roster()


func _process(delta: float) -> void:
	# ships is append-only, and freed hulls (nightly ghost ship, spent recovery
	# hunters, sunk rivals) would otherwise linger forever — every later typed
	# scan casts the stale entry. Mirrors PerditaSkeletonDirector._cull_dead.
	_cull_freed_ships()
	advance_distress_events(delta)
	advance_faction_conflicts(delta)
	advance_recovery_attempts(delta)
	advance_personal_rivals(delta)
	advance_night_ghost_ship(delta)
	advance_replacements(delta)


func _on_ship_sank(ship: Node) -> void:
	# Only a hunter who is sunk is dealt with; one he ran from comes again after a load.
	if ship.has_meta("recovery_prize_id"):
		var hunted: StringName = ship.get_meta("recovery_prize_id")
		GameState.story_state.set_flag(_recovery_waves_flag(hunted), _recovery_waves(hunted) + 1)
	if not ships.has(ship):
		return
	ships = ships.filter(func(other: Variant) -> bool: return other != ship)
	var prize := StringName(ship.get_meta("personal_rival_prize_id", &""))
	if prize != &"":
		Captains.recover(prize)
		_rival_spawned.erase(prize)
	if ship == _ghost_ship:
		_ghost_timer = REPLACEMENT_SECONDS
	if _replacement_timer <= 0.0:
		_replacement_timer = REPLACEMENT_SECONDS


func advance_replacements(delta: float) -> void:
	if _replacement_timer <= 0.0:
		return
	_replacement_timer -= delta
	if _replacement_timer <= 0.0:
		refresh_campaign_outcomes()


func _cull_freed_ships() -> void:
	var live: Array = []
	for ship in ships:
		if is_instance_valid(ship):
			live.append(ship)
	if live.size() != ships.size():
		ships = live


func advance_faction_conflicts(delta: float) -> void:
	_conflict_timer -= delta
	if _conflict_timer > 0.0:
		return
	_conflict_timer = 20.0
	if get_active_conflict_count() > 0:
		return
	var closest_distance := INF
	var selected_first: SeaTrafficShip
	var selected_second: SeaTrafficShip
	for first_index in ships.size():
		var first := ships[first_index] as SeaTrafficShip
		if not is_instance_valid(first) or first.is_mission_disabled():
			continue
		for second_index in range(first_index + 1, ships.size()):
			var second := ships[second_index] as SeaTrafficShip
			if not is_instance_valid(second) or second.is_mission_disabled() \
					or not ConflictRules.are_hostile(first.faction_id, second.faction_id, second.traffic_role, first.traffic_role):
				continue
			var distance := first.global_position.distance_to(second.global_position)
			if distance < closest_distance:
				closest_distance = distance
				selected_first = first
				selected_second = second
	if is_instance_valid(selected_first) and is_instance_valid(selected_second):
		selected_first.set_combat_target(selected_second, &"faction_battle")
		selected_second.set_combat_target(selected_first, &"faction_battle")


func get_active_conflict_count() -> int:
	var participants := 0
	for ship: SeaTrafficShip in ships:
		if is_instance_valid(ship) and ship.conflict_origin == &"faction_battle" and ship.has_live_combat_target():
			participants += 1
	return participants / 2


func _recovery_waves_flag(prize_id: StringName) -> StringName:
	return StringName("recovery_waves_%s" % prize_id)


func _recovery_waves(prize_id: StringName) -> int:
	return int(GameState.story_state.get_flag(_recovery_waves_flag(prize_id), 0))


func advance_recovery_attempts(delta: float) -> void:
	_recovery_timer -= delta
	if _recovery_timer > 0.0 or not is_instance_valid(GameState.ship_ref):
		return
	_recovery_timer = 30.0
	var active_prize: StringName = GameState.campaign_state.active_prize_ship
	if active_prize == &"":
		return
	var next_attempt := _recovery_waves(active_prize)
	if next_attempt >= ConflictRules.get_max_recovery_attempts():
		return
	# Wait for prior hunter to die or leave before launching the next wave.
	if is_instance_valid(_recovery_hunters.get(active_prize)):
		return
	var definition := PrizeCatalog.get_ship(active_prize)
	if definition.is_empty():
		return
	var attempt := ConflictRules.get_recovery_attempt(active_prize, StringName(definition.faction), next_attempt)
	var profile_id := StringName(attempt.profile_id)
	var profile := Catalog.get_profile(profile_id)
	if profile.is_empty():
		return
	var player_ship := GameState.ship_ref as Ship
	var forward := player_ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var spread := 45.0 + float(next_attempt) * 20.0
	var origin := player_ship.find_open_water(lateral * spread - forward * (120.0 + float(next_attempt) * 30.0))
	if not origin.is_finite():
		return
	var route: Array[Vector3] = [origin, player_ship.global_position + forward * 120.0]
	_spawn_profile_ship(profile_id, profile, route, 0)
	var hunter := ships[-1] as SeaTrafficShip
	hunter.display_name = String(attempt.display_name)
	hunter.set_combat_target(player_ship, &"recovery")
	hunter.hostile_by_default = true
	hunter.set_meta("recovery_prize_id", active_prize)
	hunter.set_meta("recovery_attempt", next_attempt)
	_recovery_hunters[active_prize] = hunter
	var recovery_flag := StringName("%s_recovery_attempts" % String(definition.faction))
	GameState.story_state.set_flag(recovery_flag, int(GameState.story_state.get_flag(recovery_flag, 0)) + 1)


func advance_night_ghost_ship(delta: float) -> void:
	_ghost_timer -= delta
	if _ghost_timer > 0.0:
		return
	_ghost_timer = 40.0
	var night := _is_night()
	if not night:
		if is_instance_valid(_ghost_ship):
			_ghost_ship.queue_free()
			_ghost_ship = null
		return
	if is_instance_valid(_ghost_ship) or not is_instance_valid(GameState.ship_ref):
		return
	var profile := Catalog.get_profile(&"ghost_requiem")
	if profile.is_empty():
		return
	var player_ship := GameState.ship_ref as Ship
	var forward := player_ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var origin := player_ship.find_open_water(forward * 160.0 + lateral * 70.0)
	if not origin.is_finite():
		return
	var route: Array[Vector3] = [
		origin,
		player_ship.global_position - forward * 40.0 + lateral * -90.0,
		player_ship.global_position + forward * 200.0,
	]
	_spawn_profile_ship(&"ghost_requiem", profile, route, 0)
	_ghost_ship = ships[-1] as SeaTrafficShip
	_ghost_ship.display_name = "Sable Lantern — Ghost"
	_ghost_ship.hostile_by_default = true
	_ghost_ship.set_meta("ghost_ship", true)
	# Ghost ships haunt nearby prizes and the player without joining faction wars.
	if is_instance_valid(player_ship):
		_ghost_ship.set_combat_target(player_ship, &"ghost_haunting")
	GameState.story_state.set_flag(&"ghost_ship_sightings", int(GameState.story_state.get_flag(&"ghost_ship_sightings", 0)) + 1)


func _is_night() -> bool:
	if not is_instance_valid(world) or world.get("day_night") == null:
		return false
	var time: float = world.day_night.time_of_day
	return time >= 0.75 or time < 0.22


func advance_personal_rivals(delta: float) -> void:
	_rival_timer -= delta
	if _rival_timer > 0.0 or not is_instance_valid(GameState.ship_ref):
		return
	_rival_timer = 55.0
	var active_prize: StringName = GameState.campaign_state.active_prize_ship
	if active_prize == &"" or _rival_spawned.has(active_prize):
		return
	if not PrizeOutcomes.should_spawn_personal_rival(active_prize, GameState.story_state.story_flags):
		return
	var captain := Captains.read(active_prize)
	if captain.is_empty() or captain.relation >= 0 or captain.activity != "Patrolling":
		return
	# Personal rivals appear after at least one recovery wave has been faced.
	if _recovery_waves(active_prize) < 1 and not _recovery_hunters.has(active_prize):
		return
	var definition := PrizeCatalog.get_ship(active_prize)
	if definition.is_empty():
		return
	var profile_id := PrizeOutcomes.get_rival_profile(StringName(definition.faction))
	var profile := Catalog.get_profile(profile_id)
	if profile.is_empty():
		return
	var player_ship := GameState.ship_ref as Ship
	var forward := player_ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var origin := player_ship.find_open_water(forward * 90.0 - lateral * 55.0)
	if not origin.is_finite():
		return
	var route: Array[Vector3] = [origin, player_ship.global_position - forward * 80.0]
	var crew: Array = profile.crew.duplicate()
	crew[0] = definition.captain_character
	profile.crew = crew
	_spawn_profile_ship(profile_id, profile, route, 0)
	var rival := ships[-1] as SeaTrafficShip
	Captains.pursue(active_prize, rival.display_name)
	rival.display_name = PrizeOutcomes.get_rival_display_name(String(definition.captain_name))
	rival.set_combat_target(player_ship, &"personal_rival")
	rival.hostile_by_default = true
	rival.set_meta("personal_rival_prize_id", active_prize)
	_rival_spawned[active_prize] = rival
	GameState.story_state.set_flag(PrizeOutcomes.rival_flag(active_prize), true)
	GameState.story_state.set_flag(&"prize_personal_rival_last", String(active_prize))


func advance_distress_events(delta: float) -> void:
	_distress_timer -= delta
	if _distress_timer > 0.0 or get_distressed_count() > 0:
		return
	for ship: SeaTrafficShip in ships:
		if is_instance_valid(ship) and ship.traffic_role == &"merchant" and ship.mark_distressed():
			_distress_timer = distress_interval
			return
	_distress_timer = distress_interval


func get_distressed_count() -> int:
	var result := 0
	for ship: SeaTrafficShip in ships:
		if is_instance_valid(ship) and ship.can_receive_assistance():
			result += 1
	return result


func _spawn_roster() -> void:
	for profile_id in Catalog.get_profile_ids():
		var profile := Catalog.get_profile(profile_id)
		var route := _build_route(profile.get("route_islands", []) as Array, float(profile.get("lane_offset", 0.0)))
		if route.size() < 2:
			continue
		var powder_destroyed := bool(GameState.story_state.get_flag(&"navy_powder_destroyed", false))
		var fort_mod := _fort_traffic_modifiers()
		var count := get_effective_spawn_count(
			profile_id,
			int(profile.get("count", 1)),
			powder_destroyed,
			bool(GameState.story_state.get_flag(&"crown_martial_corridor", false)),
			bool(GameState.story_state.get_flag(&"free_captain_raider_accord", false)),
			bool(GameState.story_state.get_flag(&"merchant_open_charter", false)),
			int(fort_mod.get("navy_cutters", 0)),
			int(fort_mod.get("unaffiliated_raider", 0)),
			int(fort_mod.get("merchant_brig", 0))
		)
		for index in range(count):
			_spawn_profile_ship(profile_id, profile, route, index)
	_assign_traffic_relationships()


func _fort_traffic_modifiers() -> Dictionary:
	var mod := {}
	var FortCatalog = load("res://src/story/FortCaptureCatalog.gd")
	if FortCatalog and FortCatalog.has_method("traffic_modifier_for_held_forts"):
		mod = FortCatalog.traffic_modifier_for_held_forts()
		if not (mod is Dictionary):
			mod = {}
	# Initiative 12: island ownership shifts patrol pressure without a reload.
	var WarCatalog = load("res://src/story/FactionWarCatalog.gd")
	if WarCatalog and GameState.campaign_state != null:
		var war: Dictionary = WarCatalog.traffic_modifier_from_owners(GameState.campaign_state.island_owners)
		for key in war.keys():
			mod[key] = int(mod.get(key, 0)) + int(war[key])
	return mod


func refresh_campaign_outcomes() -> void:
	# Territory verdicts can add patrol, raider, or merchant pressure without
	# requiring a save/reload. Existing vessels and their damage state survive.
	var fort_mod := _fort_traffic_modifiers()
	for profile_id in Catalog.get_profile_ids():
		var profile := Catalog.get_profile(profile_id)
		var expected := get_effective_spawn_count(
			profile_id,
			int(profile.get("count", 1)),
			bool(GameState.story_state.get_flag(&"navy_powder_destroyed", false)),
			bool(GameState.story_state.get_flag(&"crown_martial_corridor", false)),
			bool(GameState.story_state.get_flag(&"free_captain_raider_accord", false)),
			bool(GameState.story_state.get_flag(&"merchant_open_charter", false)),
			int(fort_mod.get("navy_cutters", 0)),
			int(fort_mod.get("unaffiliated_raider", 0)),
			int(fort_mod.get("merchant_brig", 0))
		)
		var existing := 0
		for ship in ships:
			if is_instance_valid(ship) and ship.profile_id == profile_id:
				existing += 1
		if existing >= expected:
			continue
		var route := _build_route(profile.get("route_islands", []) as Array, float(profile.get("lane_offset", 0.0)))
		for index in range(existing, expected):
			_spawn_profile_ship(profile_id, profile, route, index * route.size() + _get_farthest_point_index(route))
	_assign_traffic_relationships()


func _get_farthest_point_index(route: Array[Vector3]) -> int:
	# New arrivals start out of the player's sight.
	if not is_instance_valid(GameState.ship_ref):
		return 0
	var player_position := (GameState.ship_ref as Node3D).global_position
	var farthest := 0
	for index in route.size():
		if route[index].distance_to(player_position) > route[farthest].distance_to(player_position):
			farthest = index
	return farthest


func _spawn_profile_ship(profile_id: StringName, profile: Dictionary, route: Array[Vector3], index: int) -> void:
	if route.size() < 2:
		return
	var ship := TRAFFIC_SHIP_SCENE.instantiate() as SeaTrafficShip
	ship.name = "%s%02d" % [String(profile_id).to_pascal_case(), index + 1]
	var route_direction := (route[1] - route[0]).normalized()
	var lateral := Vector3(-route_direction.z, 0.0, route_direction.x) * float(index) * 14.0
	ship.position = route[index % route.size()] + lateral
	var next_point := route[(index + 1) % route.size()]
	if profile_id == &"merchant_brig":
		# Brigs begin under way. Keep the receiving berth free, including
		# when the same reinforcement index is reused after a sinking.
		next_point = SeaTrafficShip.BRIG_CHANNEL[0 if index % 2 == 0 else -1]
		next_point.y = ship.position.y
		var leg := (next_point - route[index % route.size()]).normalized()
		# Keep opposite headings on separate sides of the approach.
		ship.position = route[index % route.size()] + leg * 108.0 + leg.cross(Vector3.UP) * 28.0
		for attempt in ships.size() + 1:
			var occupied := false
			for other in ships:
				if is_instance_valid(other) and other.global_position.distance_to(ship.position) < 34.0:
					occupied = true
					break
			if not occupied:
				break
			ship.position += leg * 42.0
	ship.rotation.y = atan2(next_point.x - ship.position.x, next_point.z - ship.position.z)
	world.add_child(ship)
	ship.configure(profile_id, profile, route)
	if profile_id == &"merchant_brig":
		ship.route_index = (index + 1) % route.size()
		ship.load_manifest()
	ships.append(ship)


func _assign_traffic_relationships() -> void:
	var leaders_by_profile: Dictionary = {}
	var first_merchant: SeaTrafficShip
	for ship: SeaTrafficShip in ships:
		if not is_instance_valid(ship):
			continue
		if ship.traffic_role == &"merchant" and not is_instance_valid(first_merchant):
			first_merchant = ship
		if not leaders_by_profile.has(ship.profile_id):
			leaders_by_profile[ship.profile_id] = ship
		elif ship.convoy_leader == null:
			ship.set_convoy(leaders_by_profile[ship.profile_id] as SeaTrafficShip, 18.0)
	if is_instance_valid(first_merchant):
		for ship: SeaTrafficShip in ships:
			if is_instance_valid(ship) and ship.traffic_role == &"privateer":
				ship.set_escort_target(first_merchant)


func get_witness_snapshots(victim: CollisionObject3D) -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = []
	for witness: SeaTrafficShip in ships:
		if not is_instance_valid(witness) or witness == victim or witness.is_mission_disabled():
			continue
		var distance := victim.global_position.distance_to(witness.global_position)
		if distance > 140.0:
			continue
		snapshots.append({
			"role": witness.traffic_role,
			"distance": distance,
			"line_of_sight": _has_line_of_sight(victim, witness),
		})
	return snapshots


func _has_line_of_sight(victim: CollisionObject3D, witness: SeaTrafficShip) -> bool:
	if not is_instance_valid(world) or world.get_world_3d() == null:
		return true
	var origin := victim.global_position + Vector3.UP * 3.0
	var destination := witness.global_position + Vector3.UP * 3.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination, 1)
	query.exclude = [victim.get_rid(), witness.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _build_route(island_ids: Array, lane_offset: float) -> Array[Vector3]:
	var route: Array[Vector3] = []
	for island_id in island_ids:
		var island := world.islands.get(String(island_id)) as Island
		if island == null:
			continue
		var outward := Vector3(island.global_position.x, 0.0, island.global_position.z).normalized()
		if outward.is_zero_approx():
			outward = Vector3.RIGHT
		var tangent := Vector3(-outward.z, 0.0, outward.x)
		# Sit at the shared waterline depth so traffic hulls rest in the ocean,
		# not hover above it casting shadows on the surface.
		route.append(island.global_position + outward * get_route_clearance(island.definition.island_size) + tangent * lane_offset + Vector3.DOWN * 2.15)
	return route


func get_role_count(role: StringName) -> int:
	var total := 0
	for ship in ships:
		if is_instance_valid(ship) and ship.traffic_role == role:
			total += 1
	return total


func get_first_ship_for_role(role: StringName) -> Node:
	for ship in ships:
		if is_instance_valid(ship) and ship.traffic_role == role:
			return ship
	return null


func all_ships_have_routes() -> bool:
	for ship in ships:
		if not is_instance_valid(ship) or ship.route_points.size() < 2:
			return false
	return not ships.is_empty()


func all_ships_have_visible_crew() -> bool:
	for ship in ships:
		if not is_instance_valid(ship) or not ship.has_visible_crew():
			return false
	return not ships.is_empty()


func only_outlaws_begin_hostile() -> bool:
	for ship in ships:
		if not is_instance_valid(ship):
			return false
		if ship.is_hostile_to_player() != (ship.traffic_role == &"outlaw"):
			return false
	return not ships.is_empty()


func get_ship_positions() -> Dictionary:
	var result: Dictionary = {}
	for ship in ships:
		if is_instance_valid(ship):
			result[ship.name] = ship.global_position
	return result


func count_ships_moved_from(original_positions: Dictionary, minimum_distance: float) -> int:
	var total := 0
	for ship in ships:
		if is_instance_valid(ship) and original_positions.has(ship.name):
			var original: Vector3 = original_positions[ship.name]
			if Vector2(ship.global_position.x, ship.global_position.z).distance_to(Vector2(original.x, original.z)) >= minimum_distance:
				total += 1
	return total
