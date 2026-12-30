class_name FightWatch extends Node

## Whether the captain is in a fight: blows are being traded, or somebody near is about to
## strike. A game saved now would load without the fight.

## Seconds after the last blow. A foe who is beaten counts no longer at once.
const BLOW_MEMORY := 10.0
const GUN_RANGE := 90.0
const HUNTER_RANGE := 25.0
const BEATEN: Array[StringName] = [&"is_defeated", &"is_dead", &"is_disabled", &"is_captured", &"_defeated", &"_harvested", &"_sunk", &"_mission_disabled"]
const Wildlife := preload("res://src/wildlife/WildlifeCatalog.gd")

var world: Node
## Instance id of a foe -> seconds until his last blow is forgotten.
var _foes: Dictionary[int, float] = {}


func _ready() -> void:
	Events.player_damaged.connect(func(_amount: int, attacker: Node) -> void: _remember(attacker))
	Events.enemy_damaged.connect(func(enemy: Node, _amount: int) -> void: _remember(enemy))
	Events.ship_damaged.connect(_on_ship_damaged)


func _process(delta: float) -> void:
	for id: int in _foes.keys():
		_foes[id] -= delta
		if _foes[id] <= 0.0:
			_foes.erase(id)


func is_fighting() -> bool:
	for id in _foes:
		var foe := instance_from_id(id) as Node
		if foe != null and not _is_beaten(foe):
			return true
	return _is_ship_under_guns() or _is_hunted() or _is_among_monsters()


func _remember(foe: Node) -> void:
	if is_instance_valid(foe) and not foe is PracticeDummy:
		_foes[foe.get_instance_id()] = BLOW_MEMORY


## Other ships' battles are none of the captain's business, and a fire on board is no foe.
func _on_ship_damaged(_amount: int, attacker: Node, ship: Node) -> void:
	if not is_instance_valid(attacker) or ship.is_ancestor_of(attacker):
		return
	if ship == GameState.ship_ref:
		_remember(attacker)
	elif attacker == GameState.ship_ref or attacker == GameState.player_ref:
		_remember(ship)


func _is_beaten(foe: Node) -> bool:
	return BEATEN.any(func(sign_of_it: StringName) -> bool: return foe.get(sign_of_it) is bool and foe.get(sign_of_it))


func _is_ship_under_guns() -> bool:
	var own := GameState.ship_ref as Node3D if is_instance_valid(GameState.ship_ref) else null
	if own == null:
		return false
	for ship: Ship in get_tree().get_nodes_in_group(Ship.GROUP):
		if ship == own or _is_beaten(ship) or ship.global_position.distance_to(own.global_position) > GUN_RANGE:
			continue
		var trader := ship as SeaTrafficShip
		var is_after_him := trader != null and trader.is_physics_processing() and (trader.combat_target == own \
				or (trader.is_hostile_to_player() and not trader.has_live_combat_target() \
				and trader.get_sighted_distance(own) <= SeaTrafficShip.PURSUIT_RANGE))
		if ship is PrizeShip or is_after_him:
			return true
	return false


func _is_hunted() -> bool:
	var captain := GameState.player_ref as Node3D if is_instance_valid(GameState.player_ref) else null
	if captain == null:
		return false
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		var distance := enemy.global_position.distance_to(captain.global_position)
		if distance <= HUNTER_RANGE and not _is_beaten(enemy) and _hunts(enemy, captain, distance):
			return true
	return false


func _hunts(enemy: Node3D, captain: Node3D, distance: float) -> bool:
	if enemy is WildlifeAnimal:
		return Wildlife.choose_response(enemy.species_id, distance, enemy.was_harmed) == &"attack"
	if enemy.get("combat_enabled") != true:
		return false
	# Loading puts an unhurt scavenger of the first mission back on the beach, and his fight goes on.
	var is_scavenger: bool = enemy == world.get("starter_enemy") or enemy == world.get("starter_melee_enemy")
	if is_scavenger and enemy.health.current_hp == enemy.max_hp:
		return false
	if not enemy is CutlassPirate:
		return true
	var target: Node3D = enemy._pick_target()
	return target != null and (target == captain or target.is_in_group(CutlassPirate.CREW_GROUP))


func _is_among_monsters() -> bool:
	var shark := world.get("offshore_shark") as SharkEncounter
	if shark != null and shark.is_hunting() and not shark.is_harvested():
		return true
	var kraken := world.get("kraken_sight_director") as KrakenSightDirector
	return kraken != null and kraken.is_active()
