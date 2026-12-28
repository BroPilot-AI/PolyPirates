class_name StreetFight
extends RefCounted
## The captain against one street's gang: short waves with a breather between
## them. The men already standing there come first, the rest run in.

signal finished(won: bool)

## Later streets are better guarded; the count is how many you have taken.
const TIERS: Array[Dictionary] = [
	{"from": 0, "label": "THIN GUARD", "waves": [1, 2, 2], "hp": 60, "damage": 7, "purse": 40, "xp": 40},
	{"from": 1, "label": "FAIR GUARD", "waves": [2, 2, 3], "hp": 75, "damage": 9, "purse": 60, "xp": 60},
	{"from": 3, "label": "FULL GUARD", "waves": [2, 3, 3], "hp": 90, "damage": 9, "purse": 90, "xp": 90},
]
const BREATHER_SECONDS := 5.0
const BREATHER_HEAL := 30
const AWAY_RANGE := 35.0
const AWAY_SECONDS := 10.0
const ARRIVE_NEAR := 12.0
const ARRIVE_FAR := 20.0
const SWING_GAP := 0.6

var world: WorldGame
var street: Dictionary
var tier: Dictionary
var foes: Array = []
var defending := false
var _rng: RandomNumberGenerator
var _wave := 0
var _breather := 0.0
var _away := 0.0


func _init(owner_world: WorldGame, on_street: Dictionary, taken: int, rng: RandomNumberGenerator) -> void:
	world = owner_world
	street = on_street
	tier = tier_for(taken)
	_rng = rng
	_call_up()


static func tier_for(taken: int) -> Dictionary:
	var best := TIERS[0]
	for candidate in TIERS:
		if taken >= candidate.from:
			best = candidate
	return best


func tick(delta: float) -> void:
	var player := world.player
	if player._is_dead or world.player_aboard:
		finished.emit(false)
		return
	_away = _away + delta if player.global_position.distance_to(street.at) > AWAY_RANGE else 0.0
	if _away >= AWAY_SECONDS:
		finished.emit(false)
		return
	if _breather > 0.0:
		_breather -= delta
		return
	if foes.is_empty():
		_call_up()
	elif _standing().is_empty():
		_wave_is_down()


## A man hit before his turn joins in early.
func join(man: StreetCutlassPirate) -> void:
	_ready_man(man)
	foes.append(man)


func objective_text() -> String:
	if defending:
		return "DEFEND " + String(TurfCatalog.DISTRICTS[street.id].name).to_upper()
	return "TAKE %s" % String(TurfCatalog.DISTRICTS[street.id].name).to_upper()


func status_text() -> String:
	if _away > 0.0:
		return "Get back to the street! Lost in %d s" % ceili(AWAY_SECONDS - _away)
	if _breather > 0.0:
		return "Catch your breath. More are coming."
	return "Wave %d of %d  •  %d standing" % [_wave + 1, tier.waves.size(), _standing().size()]


func target_position() -> Vector3:
	var player_at := world.player.global_position
	var nearest: Vector3 = street.at
	var best := INF
	if _away > 0.0:
		return nearest
	for man in _standing():
		var distance: float = man.global_position.distance_to(player_at)
		if distance < best:
			best = distance
			nearest = man.global_position
	return nearest


func _standing() -> Array:
	return foes.filter(func(man) -> bool: return is_instance_valid(man) and not man.is_defeated)


func _wave_is_down() -> void:
	_wave += 1
	foes.clear()
	if _wave >= tier.waves.size():
		finished.emit(true)
		return
	world.player.heal(BREATHER_HEAL)
	_breather = BREATHER_SECONDS


func _call_up() -> void:
	var cast: LandEncounterCast = street.cast
	var count: int = tier.waves[_wave]
	var here := cast.living()
	var missing := count - here.size()
	if missing > 0:
		cast.spawn_gang(street.holder, missing, world.islands[TurfCatalog.town_of(street.id)], _arrival())
		here = cast.living()
	# Anyone already swinging counts first.
	here.sort_custom(func(a, b) -> bool: return a.combat_enabled and not b.combat_enabled)
	for man in here:
		if foes.size() < count or man.combat_enabled:
			_ready_man(man)
			foes.append(man)


func _ready_man(man: StreetCutlassPirate) -> void:
	man.attack_damage = mini(man.attack_damage, tier.damage)
	man.max_hp = tier.hp
	man.health.max_hp = tier.hp
	man.health.current_hp = tier.hp
	if not man.combat_enabled:
		man.turn_hostile(SWING_GAP * (foes.size() + 1))


func _arrival() -> Vector3:
	var island: Island = world.islands[TurfCatalog.town_of(street.id)]
	for unseen in [true, false]:
		var spot := LandEncounterGround.find_point(world, island, street.post, ARRIVE_NEAR, ARRIVE_FAR, _rng, unseen)
		if spot != LandEncounterGround.NOWHERE:
			return spot
	return street.post
