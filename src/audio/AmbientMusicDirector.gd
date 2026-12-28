class_name AmbientMusicDirector
extends Node

## Fills MusicPlayer silence when ShantyDirector is not owning the mix.
## Yields automatically to tortuga/deck shanties via MusicPlayer context,
## except in a fight.

const TUNES := {
	&"combat": "res://Assets/music/blackmoor_tides.ogg",
	&"combat_high": "res://Assets/music/blackmoor_tides_chants.ogg",
	&"boss": "res://Assets/music/blackmoor_tides_chants.ogg",
	&"wanted": "res://Assets/music/rage_of_cornwallis.ogg",
	&"open_sea": "res://Assets/music/woffelsbacher_pirates.ogg",
	&"explore": "res://Assets/music/treasure_hunter.ogg",
	&"night": "res://Assets/music/tavern.ogg",
	&"harbor": "res://Assets/music/market_day.ogg",
	&"pirate_harbor": "res://Assets/music/kings_feast.ogg",
	&"crown_harbor": "res://Assets/music/lowlands_away.ogg",
}
## After dark these play slower and lower, through the night bus.
const NIGHT_MOODS: Array[StringName] = [&"open_sea", &"night", &"harbor", &"pirate_harbor", &"crown_harbor"]
const NIGHT_SPEED := 0.82
const BOSS_SPEED := 1.15
const BOSS_RANGE := 45.0
const EVAL_INTERVAL := 0.9
const COMBAT_MEMORY_SEC := 10.0
const COMBAT_HIGH_THRESHOLD := 0.55
const HARBOR_RANGE := 90.0

var world: WorldGame
var _eval_timer: float = 0.0
var _combat_timer: float = 0.0
var _combat_intensity: float = 0.0
var _active_ambient: StringName = &""


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	if not Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.connect(_on_player_damaged)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)
	if not Events.cannon_fired.is_connected(_on_cannon_fired):
		Events.cannon_fired.connect(_on_cannon_fired)
	if not Events.player_gun_fired.is_connected(_on_player_gun_fired):
		Events.player_gun_fired.connect(_on_player_gun_fired)
	if not Events.enemy_gun_fired.is_connected(_on_enemy_gun_fired):
		Events.enemy_gun_fired.connect(_on_enemy_gun_fired)
	if not Events.player_melee_swung.is_connected(_on_player_melee_swung):
		Events.player_melee_swung.connect(_on_player_melee_swung)
	if not Events.ship_damaged.is_connected(_on_ship_damaged):
		Events.ship_damaged.connect(_on_ship_damaged)


func _process(delta: float) -> void:
	if _combat_timer > 0.0:
		_combat_timer = maxf(_combat_timer - delta, 0.0)
	# Intensity decays slower than the combat window so the high bed can linger.
	_combat_intensity = move_toward(_combat_intensity, 0.0, delta * 0.08)
	_eval_timer -= delta
	if _eval_timer > 0.0:
		return
	_eval_timer = EVAL_INTERVAL
	_evaluate()


func get_active_ambient() -> StringName:
	return _active_ambient


func get_combat_intensity() -> float:
	return _combat_intensity


func _pulse_combat(amount: float = 0.28) -> void:
	_combat_timer = COMBAT_MEMORY_SEC
	_combat_intensity = clampf(_combat_intensity + amount, 0.0, 1.0)


func _on_player_damaged(amount: int, _attacker: Node) -> void:
	_pulse_combat(0.22 + minf(float(amount) * 0.01, 0.25))


func _on_enemy_killed(_enemy: Node, _killer: Node) -> void:
	_pulse_combat(0.35)


func _on_cannon_fired(ship: Node, _index: int) -> void:
	if ship == GameState.ship_ref or (is_instance_valid(world) and ship == world.player_ship):
		_pulse_combat(0.2)


func _on_player_gun_fired(_position: Vector3, _family: StringName) -> void:
	_pulse_combat(0.18)


func _on_enemy_gun_fired(_position: Vector3, _family: StringName) -> void:
	_pulse_combat(0.2)


func _on_player_melee_swung(connected: bool, heavy: bool) -> void:
	if connected:
		_pulse_combat(0.22 if heavy else 0.14)


func _on_ship_damaged(amount: int, _attacker: Node, ship: Node) -> void:
	if amount < 12:
		return
	if ship == GameState.ship_ref or (is_instance_valid(world) and ship == world.player_ship):
		_pulse_combat(0.25)


func _evaluate() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var owned := MusicPlayer.get_music_context()
	if _shanty_owns(owned) and not is_fighting():
		_active_ambient = &""
		return
	var mood := _desired_mood()
	if mood == &"":
		if String(owned).begins_with("ambient_"):
			MusicPlayer.stop_music(2.0)
		_active_ambient = &""
		return
	var dark := is_night() and mood in NIGHT_MOODS
	var context := StringName("ambient_%s%s" % [mood, "_after_dark" if dark else ""])
	if context == owned:
		_active_ambient = mood
		return
	if dark:
		MusicPlayer.play_context_music(context, load(TUNES[mood]), 2.4, NIGHT_SPEED, AudioBusSetup.NIGHT_BUS)
	else:
		MusicPlayer.play_context_music(context, load(TUNES[mood]), 2.4, BOSS_SPEED if mood == &"boss" else 1.0)
	_active_ambient = mood


func _shanty_owns(context: StringName) -> bool:
	var key := String(context)
	return key.begins_with("tortuga_") or key.begins_with("deck_shanty")


func is_fighting() -> bool:
	return _combat_timer > 0.0 or _boss_fight()


func _boss_fight() -> bool:
	if is_instance_valid(world.kraken_sight_director) and world.kraken_sight_director.is_active():
		return true
	for boss: Node3D in get_tree().get_nodes_in_group("bosses"):
		if not boss.is_defeated and boss.global_position.distance_to(world.player.global_position) <= BOSS_RANGE:
			return true
	return false


func _desired_mood() -> StringName:
	if _boss_fight():
		return &"boss"
	if _combat_timer > 0.0:
		return &"combat_high" if _combat_intensity >= COMBAT_HIGH_THRESHOLD else &"combat"
	# Wanted heat thickens the bed the way SA's stars thicken the chase music.
	if _heat_stars() >= 3:
		return &"wanted"
	if is_instance_valid(world.player_ship) and world.player_aboard:
		if world.player_ship.is_docked:
			return _harbor_mood_for_location()
		return &"open_sea"
	if _near_settlement():
		return _harbor_mood_for_location()
	if is_night():
		return &"night"
	return &"explore"


func _heat_stars() -> int:
	if GameState.campaign_state == null:
		return 0
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat and Heat.has_method("heat_stars"):
		return int(Heat.heat_stars(GameState.campaign_state.navy_heat))
	return 0


func _harbor_mood_for_location() -> StringName:
	# Contested crown ground reads tenser than a free pirate dock.
	var owner := _nearest_island_owner()
	if owner == &"french" or owner == &"navy":
		return &"crown_harbor"
	if owner == &"pirates" or owner == &"player":
		return &"pirate_harbor"
	return &"harbor"


func _nearest_island_owner() -> StringName:
	if not is_instance_valid(world) or not is_instance_valid(world.player) or world.islands.is_empty():
		return &""
	var listener: Vector3 = world.player.global_position
	var best_id := &""
	var best_dist := 99999.0
	for island_id in world.islands:
		var island = world.islands[island_id]
		if island == null or not island.has_method("get_settlement_center_world"):
			continue
		var dist: float = listener.distance_to(island.get_settlement_center_world())
		if dist < best_dist:
			best_dist = dist
			best_id = StringName(island_id)
	if best_id == &"" or best_dist > HARBOR_RANGE * 1.4:
		return &""
	if GameState.campaign_state != null and GameState.campaign_state.island_owners.has(String(best_id)):
		return GameState.campaign_state.get_island_owner(best_id)
	var island2 = world.islands.get(String(best_id))
	if island2 != null and island2.definition != null:
		return StringName(island2.definition.faction_owner)
	return &""


func _near_settlement() -> bool:
	if not is_instance_valid(world.player) or world.islands.is_empty():
		return false
	var listener: Vector3 = world.player.global_position
	for island_id in world.islands:
		var island = world.islands[island_id]
		if island == null or not island.has_method("get_settlement_center_world"):
			continue
		if listener.distance_to(island.get_settlement_center_world()) <= HARBOR_RANGE:
			return true
	return false


func is_night() -> bool:
	var day_night = world.day_night if is_instance_valid(world) else null
	if day_night == null:
		return false
	# DayNight.time_of_day is 0..1 over a full cycle; night is the low sun band.
	return day_night.time_of_day >= 0.75 or day_night.time_of_day < 0.25
