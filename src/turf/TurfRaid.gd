class_name TurfRaid
extends RefCounted
## Another gang comes for a street and fights the men on it, with or without the
## captain, who picks a side by hitting the other one.

signal finished(taken: bool)

const RAIDERS_MIN := 2
const RAIDERS_MAX := 3
const LIMIT_SECONDS := 90.0

var street: Dictionary
var gang: StringName
var raiders: LandEncounterCast
## The gangs the captain has hit.
var against: Array[StringName] = []
var _left := LIMIT_SECONDS


func _init(world: WorldGame, on_street: Dictionary, by: StringName, at: Vector3, rng: RandomNumberGenerator) -> void:
	street = on_street
	gang = by
	raiders = LandEncounterCast.new(world, rng)
	raiders.spawn_gang(gang, rng.randi_range(RAIDERS_MIN, RAIDERS_MAX), street.cast.island, at)
	_set_on_each_other()


func tick(delta: float) -> void:
	_left -= delta
	if raiders.living().is_empty() or _left <= 0.0:
		finished.emit(false)
	elif street.cast.living().is_empty():
		finished.emit(true)
	else:
		_set_on_each_other()


## The gang the captain fought for, or an empty name if he hit both or neither.
func helped() -> StringName:
	if against.size() != 1:
		return &""
	return gang if against[0] == street.holder else street.holder


func turn_on_captain(struck: StringName) -> void:
	if struck not in against:
		against.append(struck)
	for man in (raiders if struck == gang else street.cast).living():
		man.force_hostile()
		man.get_node("EnemyMarker").visible = true


func _set_on_each_other() -> void:
	var holding: Array = street.cast.living()
	var coming := raiders.living()
	for man in holding:
		man.brawl(coming)
	for man in coming:
		man.brawl(holding)
