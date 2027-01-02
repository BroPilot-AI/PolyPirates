class_name TurfDirector
extends Node
## Puts gangs on the streets of the town the captain is near: a mast in the
## holder's colors, a lookout beside it and men walking the beat.

const Ground := preload("res://src/world/LandEncounterGround.gd")
const Watch := preload("res://src/turf/DistrictWatch.gd")
var _attackers: LandEncounterCast
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")

const LOOK_SECONDS := 0.5
## The town comes alive inside the first distance and is packed away past the second.
const ENTER_RANGE := 110.0
const LEAVE_RANGE := 150.0
## Shoulder room round the foot of a mast.
const MAST_ROOM := 0.6
const MEN_PER_STREET := 3
const GANG_NEAR := 2.0
const GANG_FAR := 6.0
const REFILL_SECONDS := 180.0
const UNSEEN_RANGE := 45.0
const BEAT_NEAR := 3.0
const BEAT_FAR := 11.0
const BEAT_SPEED := 1.6
const BEAT_PAUSE_MIN := 5.0
const BEAT_PAUSE_MAX := 12.0
const WATCH_RANGE := 7.0
const HAIL_RANGE := 14.0
const HAIL_SECONDS := 3.5
const HAIL_AGAIN_SECONDS := 60.0
const CALM_RANGE := 40.0
const SWING_DELAY_MAX := 1.0
const STRUCK_REPUTATION := -6
const TAKEN_FLAG := &"turf_streets_taken"
const TAKE_RANGE := 3.0
const TAKE_REPUTATION := -6
## Taking streets alone never makes a gang hate you more than this.
const TURF_REPUTATION_FLOOR := -25
const EASY_LINE := &"street_friendly_fire"

## Off, the streets are empty.
var enabled := true
var world: WorldGame
var town := &""
## One record per street of the current town.
var streets: Array[Dictionary] = []
var fight: StreetFight
var life: TurfStreetLife
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _next_look := 0.0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_rng.randomize()
	life = TurfStreetLife.new(self, _rng)
	Events.regional_day.connect(_watch_day)
	if not Events.relief_delivered.is_connected(Watch.relief):
		Events.relief_delivered.connect(Watch.relief)
	Events.game_loaded.connect(func(_slot: int) -> void: _pack_up())


func _watch_day() -> void:
	if _attackers:
		return
	var officer := &""
	if world.crew_duty_system:
		for id in world.crew_duty_system.get_recruited_ids():
			if world.crew_duty_system.get_assignment(id) == &"first_captain" and not world.crew_duty_system.is_injured(id):
				officer = id
				break
	Watch.day(officer)


func _physics_process(delta: float) -> void:
	_clock += delta
	if _clock < _next_look or not is_instance_valid(world.player):
		return
	_next_look = _clock + LOOK_SECONDS
	var near := _town_near(world.player.global_position)
	if near != town:
		_pack_up()
		town = near
		life.arrive()
		return
	if town == &"":
		return
	if streets.size() < TurfCatalog.districts_on(town).size():
		# One street a look, so a town never arrives in a single frame.
		_open_street(TurfCatalog.districts_on(town)[streets.size()])
		return
	for street in streets:
		_tend(street)
	life.tick(LOOK_SECONDS)


func is_fighting() -> bool:
	return fight != null


func is_in_uproar() -> bool:
	return fight != null or life.raid != null


## The rival colors within reach of the captain's hands, or null.
func get_nearby_colours() -> Node3D:
	if fight or world.player_aboard or world.player._is_dead:
		return null
	for street in streets:
		if (street.holder != TurfLedger.PLAYER or street.id == Watch.warning()) and is_instance_valid(street.mast) \
				and street.at.distance_to(world.player.global_position) <= TAKE_RANGE:
			return street.mast
	return null


func prompt_text() -> String:
	var warning := Watch.warning()
	if warning != &"":
		for street in streets:
			if street.id == warning and street.at.distance_to(world.player.global_position) <= TAKE_RANGE:
				return "E  DEFEND " + String(TurfCatalog.DISTRICTS[warning].name).to_upper()
	return "E  TEAR DOWN THE COLORS (%s)" % StreetFight.tier_for(_streets_taken()).label


func try_interact() -> bool:
	var mast := get_nearby_colours()
	if mast == null:
		return false
	if life.raid:
		Events.toast_requested.emit("NOT NOW", "Wait for the raid to blow over.")
		return true
	var encounters = world.land_encounter_director
	if encounters.is_active() or encounters.watch._world_is_busy():
		Events.toast_requested.emit("NOT NOW", "Finish what you're in the middle of first.")
		return true
	for street in streets:
		if street.mast == mast:
			if street.id == Watch.warning():
				_defend(street)
			else:
				_start_fight(street)
	return true


func _defend(street: Dictionary) -> void:
	# Use a separate cast so our own sentries never become opponents.
	_attackers = LandEncounterCast.new(world, _rng)
	var rivals := street.duplicate()
	rivals.holder = TurfLedger.rival_for(street.id, _rng)
	rivals.cast = _attackers
	fight = StreetFight.new(world, rivals, 0, _rng)
	fight.defending = true
	fight.finished.connect(_end_defence.bind(street.id))
	Events.toast_requested.emit("HOLD THE STREET", TurfCatalog.GANGS[rivals.holder].name + " are coming.")


func _end_defence(won: bool, id: StringName) -> void:
	_attackers.drop()
	_attackers = null
	fight = null
	Watch.result(id, won)
	Events.toast_requested.emit(TurfCatalog.DISTRICTS[id].name, "The watch held. Shops stay open." if won else "Trade suffered, but the street is still yours.")
	Events.checkpoint_requested.emit("District defence")


func _streets_taken() -> int:
	return GameState.story_state.get_flag(TAKEN_FLAG, 0)


func _start_fight(street: Dictionary) -> void:
	fight = StreetFight.new(world, street, _streets_taken(), _rng)
	fight.finished.connect(_on_fight_finished.bind(street))
	Events.toast_requested.emit("STREET FIGHT", "%s want their colors back." % TurfCatalog.GANGS[street.holder].name)


func _on_fight_finished(won: bool, street: Dictionary) -> void:
	var tier := fight.tier
	fight = null
	var place: String = TurfCatalog.DISTRICTS[street.id].name
	if not won:
		for man in street.cast.living():
			man.stand_down()
		Events.toast_requested.emit("STREET LOST", "%s still fly their colors over %s." % [TurfCatalog.GANGS[street.holder].name, place])
		return
	_pay_for_street(street.holder, tier)
	TurfLedger.set_holder(street.id, TurfLedger.PLAYER)
	GameState.story_state.set_flag(TAKEN_FLAG, _streets_taken() + 1)
	Events.toast_requested.emit("%s IS YOURS" % place.to_upper(), "+%dg now, +%dg every day you hold it" % [tier.purse, TurfCatalog.INCOME])
	HeatLedger.push_score_event(&"turf", "Your crew runs %s now." % place)
	var owner := GameState.campaign_state.get_island_owner(town)
	if TurfLedger.island_owner_after(town, owner, street.holder) != owner:
		world.get_node("FactionWarDirector").hand_over_island(town, owner, TurfLedger.PLAYER)
	Events.checkpoint_requested.emit("%s taken" % place)


func _pay_for_street(loser: StringName, tier: Dictionary) -> void:
	GameState.gold += tier.purse
	Events.gold_changed.emit(tier.purse)
	CaptainProgress.add_xp(tier.xp)
	var campaign: CampaignState = GameState.campaign_state
	var cost := clampi(TURF_REPUTATION_FLOOR - campaign.get_reputation(loser), TAKE_REPUTATION, 0)
	Events.reputation_changed.emit(String(loser), campaign.modify_reputation(loser, cost))


## The street the captain is standing in, with its gang, or nothing.
func street_text() -> String:
	var id := _captains_street()
	if id == &"":
		return ""
	if life.is_raided({"id": id}):
		return "%s (raid: %s)" % [TurfCatalog.DISTRICTS[id].name, TurfCatalog.GANGS[life.raid.gang].name]
	if id == Watch.warning():
		if _attackers:
			return "%s • Under attack" % TurfCatalog.DISTRICTS[id].name
		return "%s • E at flag before midnight" % TurfCatalog.DISTRICTS[id].name
	if TurfLedger.holder(id) == TurfLedger.PLAYER:
		return "%s\n%s" % [TurfCatalog.DISTRICTS[id].name, Watch.sign_text(id)]
	return "%s (%s)" % [TurfCatalog.DISTRICTS[id].name, TurfCatalog.GANGS[TurfLedger.holder(id)].name]


func _captains_street() -> StringName:
	if town == &"" or world.player_aboard:
		return &""
	var centre: Vector3 = _island().get_settlement_center_world()
	return TurfCatalog.district_at(town, world.player.global_position - centre)


func _island() -> Island:
	return world.islands[town] as Island


func _town_near(at: Vector3) -> StringName:
	if not enabled or not GameState.story_state.get_flag(&"opening_complete", false):
		return &""
	for id: StringName in TurfCatalog.TOWNS:
		var island := world.islands.get(id) as Island
		var reach := LEAVE_RANGE if id == town else ENTER_RANGE
		if island and island.get_settlement_center_world().distance_to(at) < reach:
			return id
	return &""


func _open_street(id: StringName) -> void:
	var cast := LandEncounterCast.new(world, _rng)
	var street := {"id": id, "at": _mast_spot(id), "cast": cast, "mast": null, "refill": 0.0, "walk": 0.0, "hail": 0.0}
	cast.struck.connect(_on_struck.bind(street))
	# Where the gang gathers. Beside the mast, whose foot is solid once it stands.
	var post := Ground.find_point(world, _island(), street.at, GANG_NEAR, GANG_FAR, _rng, false)
	street.post = street.at if post == Ground.NOWHERE else post
	streets.append(street)
	_raise_colours(street)
	_fill(street)


## The open ground nearest the middle of the street.
func _mast_spot(id: StringName) -> Vector3:
	var middle: Vector3 = _island().get_settlement_center_world() + TurfCatalog.DISTRICTS[id].at
	for ring in 8:
		for step in 8:
			var angle := TAU * step / 8.0
			var spot := Ground.standing_point(_island(), middle + Vector3(cos(angle), 0.0, sin(angle)) * ring)
			if spot != Ground.NOWHERE:
				return spot
	return Grounding.ground_world(_island(), middle)


func _raise_colours(street: Dictionary) -> void:
	_strike_mast(street)
	street.holder = TurfLedger.holder(street.id)
	street.mast = TurfColours.make(world, street.id, street.holder)
	world.add_child(street.mast)
	street.mast.global_position = street.at
	# Walkers go round the pole, and nobody is left standing in it.
	if world.placement_pass.solids:
		world.placement_pass.solids.add_tree(street.mast)
		var resident: Node3D = world.town_population.resident_near(street.at, MAST_ROOM)
		if resident:
			world.placement_pass.settle_person(resident)


func _strike_mast(street: Dictionary) -> void:
	if not is_instance_valid(street.mast):
		return
	if world.placement_pass.solids:
		world.placement_pass.solids.remove_tree(street.mast)
	street.mast.queue_free()


func _fill(street: Dictionary) -> void:
	var cast: LandEncounterCast = street.cast
	cast.spawn_gang(street.holder, MEN_PER_STREET - cast.living().size(), _island(), street.post)
	for man in cast.men:
		man.watch_range = WATCH_RANGE


## After a raid: at ease again, except with a captain who joined in against them.
func _settle(street: Dictionary) -> void:
	for man in street.cast.living():
		man.watch_range = WATCH_RANGE
		man.rivals = []
		if not man._aggro_forced:
			man.stand_down()


func _tend(street: Dictionary) -> void:
	var cast: LandEncounterCast = street.cast
	var player_at := world.player.global_position
	if fight and fight.street.id == street.id:
		fight.tick(LOOK_SECONDS)
		return
	if life.is_raided(street):
		return
	if TurfLedger.holder(street.id) != street.holder:
		_raise_colours(street)
		cast.dismiss()
		street.refill = _clock
	cast.sweep_leftovers(player_at)
	if street.holder == TurfLedger.PLAYER and is_instance_valid(street.mast):
		var sign_board := street.mast.get_node("StreetSign") as Label3D
		sign_board.text = "%s\n%s" % [TurfCatalog.DISTRICTS[street.id].name, Watch.sign_text(street.id)]
	_replace_the_fallen(street)
	_calm_down(cast)
	_hail(street)
	_walk_the_beat(street)


func _replace_the_fallen(street: Dictionary) -> void:
	if street.cast.living().size() >= MEN_PER_STREET:
		street.refill = 0.0
	elif street.refill == 0.0:
		street.refill = _clock + REFILL_SECONDS
	elif _clock >= street.refill and _is_out_of_sight(street.at):
		_fill(street)


func _is_out_of_sight(at: Vector3) -> bool:
	return at.distance_to(world.player.global_position) > UNSEEN_RANGE or not Ground.is_in_view(world, at)


func _calm_down(cast: LandEncounterCast) -> void:
	var player := world.player
	for man in cast.living():
		if man.combat_enabled and (player._is_dead or world.player_aboard
				or man.global_position.distance_to(player.global_position) > CALM_RANGE):
			man.stand_down()


func _hail(street: Dictionary) -> void:
	if _clock < street.hail or _captains_street() != street.id:
		return
	for man in street.cast.living():
		if not man.combat_enabled and man.global_position.distance_to(world.player.global_position) <= HAIL_RANGE:
			street.hail = _clock + HAIL_AGAIN_SECONDS
			var lines: Array = TurfCatalog.GANGS[street.holder].lines
			_say(man, VoyageDialogue.line(lines[_rng.randi_range(0, lines.size() - 1)]).text)
			return


## The first man keeps watch by the mast; the others stroll together.
func _walk_the_beat(street: Dictionary) -> void:
	var walkers: Array = street.cast.living().slice(1)
	if _clock < street.walk or walkers.any(func(man) -> bool: return man.is_walking() or man.combat_enabled):
		return
	# Check both lanes from where the walkers actually stopped. A path
	# from the post can cut through a house on the way back from a corner.
	street.walk = _clock + 1.8
	var goal := Ground.find_point(world, _island(), street.post, BEAT_NEAR, BEAT_FAR, _rng, false)
	if goal == Ground.NOWHERE:
		return
	for index in walkers.size():
		var beside := goal + Vector3(index * LandEncounterCast.SPACING, 0.0, 0.0)
		if beside.distance_to(street.at) > 16.0 or beside.distance_to(walkers[index].global_position) < 2.0:
			continue
		if not Ground.path_clear(_island(), walkers[index].global_position, beside):
			continue
		walkers[index].walk_to(beside, BEAT_SPEED, _island())
		if walkers[index].is_walking():
			street.walk = _clock + _rng.randf_range(BEAT_PAUSE_MIN, BEAT_PAUSE_MAX)


func _say(man: StreetCutlassPirate, line: String) -> void:
	var label := man.get_node("TurfLabel") as Label3D
	if man.has_meta("speaking"):
		return
	var title := label.text
	man.set_meta("speaking", true)
	label.text = line
	var hush := man.create_tween()
	hush.tween_interval(HAIL_SECONDS)
	hush.tween_callback(func() -> void:
		label.text = title
		man.remove_meta("speaking"))


## Hit one and every man on that street comes for you.
func _on_struck(man: StreetCutlassPirate, street: Dictionary) -> void:
	if man.garrison_owner == TurfLedger.PLAYER:
		_say(man, VoyageDialogue.line(EASY_LINE).text)
		return
	if fight and fight.street.id == street.id:
		fight.join(man)
		return
	var campaign: CampaignState = GameState.campaign_state
	var standing: int = campaign.modify_reputation(man.garrison_owner, STRUCK_REPUTATION)
	Events.reputation_changed.emit(String(man.garrison_owner), standing)
	if life.is_raided(street):
		life.raid.turn_on_captain(man.garrison_owner)
		return
	man.turn_hostile()
	for mate in street.cast.living():
		if not mate.combat_enabled:
			mate.turn_hostile(_rng.randf_range(0.0, SWING_DELAY_MAX))


func _pack_up() -> void:
	if _attackers:
		_attackers.drop()
		_attackers = null
	fight = null
	life.leave()
	for street in streets:
		street.cast.drop()
		_strike_mast(street)
	streets.clear()
	town = &""
