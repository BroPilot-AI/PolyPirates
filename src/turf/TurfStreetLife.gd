class_name TurfStreetLife
extends RefCounted
## What the gangs of a town do on their own account: raid each other's streets
## and lean on the people who live there.

const Ground := preload("res://src/world/LandEncounterGround.gd")

const FIRST_RAID_MIN := 45.0
const FIRST_RAID_MAX := 90.0
const RAID_MIN := 180.0
const RAID_MAX := 300.0
const CALM_SECONDS := 60.0
const RETRY_SECONDS := 5.0
## The captain hears of a raid this far off.
const HEAR_RANGE := 80.0
const SCATTER_RANGE := 14.0
const HELP_REPUTATION := 6
const HELP_PURSE := 25
const SHAKEDOWN_MIN := 25.0
const SHAKEDOWN_MAX := 50.0
const SHAKEDOWN_SEEN := 45.0
const SHAKEDOWN_REACH := 14.0
const SHAKEDOWN_WAIT := 14.0
const ARM_LENGTH := 1.3
const TALK_RANGE := 2.5
const ANSWER_SECONDS := 2.5

var raid: TurfRaid
var turf: TurfDirector
var _until_raid := 0.0
var _until_shakedown := 0.0
## The shakedown under way: its street, man, person and seconds until the answer.
var _shakedown := {}
var _rng: RandomNumberGenerator


func _init(director: TurfDirector, rng: RandomNumberGenerator) -> void:
	turf = director
	_rng = rng


func arrive() -> void:
	_until_raid = _rng.randf_range(FIRST_RAID_MIN, FIRST_RAID_MAX)
	_until_shakedown = _rng.randf_range(0.0, SHAKEDOWN_MIN)


func leave() -> void:
	_shakedown = {}
	if raid:
		raid.raiders.drop()
		raid = null


func is_raided(street: Dictionary) -> bool:
	return raid != null and raid.street.id == street.id


func tick(delta: float) -> void:
	if raid:
		turf.world.town_population.scatter_from(raid.street.at, SCATTER_RANGE)
		raid.tick(delta)
		return
	_until_raid -= delta
	if _until_raid <= 0.0:
		_look_for_a_raid()
	_until_shakedown -= delta
	if not _shakedown.is_empty():
		_carry_on(delta)
	elif _until_shakedown <= 0.0:
		_look_for_a_shakedown()


func _is_calm(street: Dictionary) -> bool:
	var men: Array = street.cast.living()
	return not men.is_empty() and TurfLedger.holder(street.id) == street.holder \
			and not men.any(func(man) -> bool: return man.combat_enabled)


func _look_for_a_raid() -> void:
	_until_raid = CALM_SECONDS
	var encounters = turf.world.land_encounter_director
	if turf.is_fighting() or turf.world.player._is_dead or encounters.is_active() or encounters.watch._world_is_busy():
		return
	var open := turf.streets.filter(func(street: Dictionary) -> bool:
		return street.holder != TurfLedger.PLAYER and _is_calm(street))
	if not open.is_empty() and not start_raid(open[_rng.randi_range(0, open.size() - 1)]):
		_until_raid = RETRY_SECONDS


## False if there is nowhere for the raiders to come from unseen.
func start_raid(street: Dictionary) -> bool:
	var at := Ground.find_point(turf.world, street.cast.island, street.post,
			StreetFight.ARRIVE_NEAR, StreetFight.ARRIVE_FAR, _rng, true)
	if at == Ground.NOWHERE:
		return false
	_shakedown = {}
	raid = TurfRaid.new(turf.world, street, TurfLedger.rival_for(street.id, _rng), at, _rng)
	raid.finished.connect(_on_raid_finished)
	raid.raiders.struck.connect(turf._on_struck.bind(street))
	turf._say(raid.raiders.living()[0], _any_of(TurfCatalog.RAID_LINES))
	_tell(street, "RAID ON %s", "%s are coming for it." % TurfCatalog.GANGS[raid.gang].name)
	return true


func _on_raid_finished(taken: bool) -> void:
	var over := raid
	var street := over.street
	raid = null
	_until_raid = _rng.randf_range(RAID_MIN, RAID_MAX)
	var helped := over.helped()
	var winner: StringName = over.gang if taken else street.holder
	if taken:
		street.cast.men = over.raiders.living()
		TurfLedger.set_holder(street.id, winner)
		turf._raise_colours(street)
	else:
		street.cast.see_off(over.raiders.living())
	turf._settle(street)
	_tell(street, "%s FALLS" if taken else "%s HOLDS", "%s fly their colors there." % TurfCatalog.GANGS[winner].name)
	if helped == winner:
		_thank_the_captain(winner)
	_talk_of_it(taken)


func _thank_the_captain(gang: StringName) -> void:
	GameState.gold += HELP_PURSE
	Events.gold_changed.emit(HELP_PURSE)
	Events.reputation_changed.emit(String(gang), GameState.campaign_state.modify_reputation(gang, HELP_REPUTATION))
	Events.toast_requested.emit("GOOD FIGHT, CAPTAIN", "%s won't forget it. +%dg" % [TurfCatalog.GANGS[gang].name, HELP_PURSE])


func _talk_of_it(taken: bool) -> void:
	var people = turf.world.town_population
	var person: Node3D = people.resident_near(turf.world.player.global_position, HEAR_RANGE)
	if person:
		people._show_street_bark(person, _any_of(TurfCatalog.TAKEN_TALK if taken else TurfCatalog.HELD_TALK))


func _tell(street: Dictionary, title: String, line: String) -> void:
	if street.at.distance_to(turf.world.player.global_position) <= HEAR_RANGE:
		Events.toast_requested.emit(title % String(TurfCatalog.DISTRICTS[street.id].name).to_upper(), line)


func _look_for_a_shakedown() -> void:
	_until_shakedown = _rng.randf_range(SHAKEDOWN_MIN, SHAKEDOWN_MAX)
	var player_at := turf.world.player.global_position
	for street in turf.streets:
		var men: Array = street.cast.living()
		if turf.is_fighting() or men.size() < 2 or not _is_calm(street) or street.at.distance_to(player_at) > SHAKEDOWN_SEEN:
			continue
		var person: Node3D = turf.world.town_population.resident_near(street.post, SHAKEDOWN_REACH)
		if person:
			_walk_up(street, men[1], person)
			return


func _walk_up(street: Dictionary, man: StreetCutlassPirate, person: Node3D) -> void:
	var gap := man.global_position - person.global_position
	gap.y = 0.0
	turf.world.town_population.hold(person, SHAKEDOWN_WAIT, gap)
	street.walk = turf._clock + SHAKEDOWN_WAIT
	# His eyes are on the resident, not on the captain.
	man.watch_range = 0.0
	man.walk_to(person.global_position + gap.normalized() * ARM_LENGTH, TurfDirector.BEAT_SPEED, street.cast.island)
	_shakedown = {"street": street, "man": man, "person": person, "answer": INF}


func _carry_on(delta: float) -> void:
	var man = _shakedown.man
	var person = _shakedown.person
	if not is_instance_valid(man) or not is_instance_valid(person) or man.is_defeated or man.combat_enabled:
		_shakedown = {}
		return
	if man.is_walking():
		return
	var talk: Dictionary = TurfCatalog.GANGS[_shakedown.street.holder].talk
	_shakedown.answer -= delta
	if _shakedown.answer == INF:
		if man.global_position.distance_to(person.global_position) > TALK_RANGE:
			_end_shakedown(man)
			return
		turf._say(man, VoyageDialogue.line(talk.line).text)
		_shakedown.answer = ANSWER_SECONDS
	elif _shakedown.answer <= 0.0:
		turf.world.town_population._show_street_bark(person, VoyageDialogue.line(talk.answer).text)
		if _shakedown.street.holder != TurfLedger.PLAYER:
			turf.world.town_population.send_away(person, man.global_position)
		_end_shakedown(man)


func _end_shakedown(man: StreetCutlassPirate) -> void:
	man.watch_range = TurfDirector.WATCH_RANGE
	_shakedown = {}


func _any_of(lines: Array) -> String:
	return VoyageDialogue.line(lines[_rng.randi_range(0, lines.size() - 1)]).text
