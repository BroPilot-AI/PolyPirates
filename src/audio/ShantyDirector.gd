class_name ShantyDirector
extends Node

## Tortuga tavern shanty (truth/myth bard choice) plus under-sail deck shanty
## that the crew sings along to when loyalty is high and that stops when mutiny
## is pending.

const TUNES := {
	&"tortuga_shanty_truth": "res://Assets/music/old_tower_inn.ogg",
	&"tortuga_shanty_myth": "res://Assets/music/minstrel_dance.ogg",
	&"deck_shanty_normal": "res://Assets/music/pirate_game_tune.ogg",
	&"deck_shanty_high_loyalty": "res://Assets/music/blow_the_man_down.ogg",
}
const AUDIBLE_RANGE := 72.0

var world: WorldGame
var _active_version: StringName = &""
var _active_context: StringName = &"" ## tortuga | deck | none


func setup(owner_world: WorldGame) -> void:
	world = owner_world


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var ambient := world.get_node_or_null("AmbientMusicDirector") as AmbientMusicDirector
	if ambient and ambient.is_fighting():
		# The battle music takes over; the shanty starts again afterwards.
		_active_version = &""
		_active_context = &""
		return
	if _try_tortuga():
		return
	if ambient and ambient.is_night():
		_clear_if_deck()
		return
	_try_deck_shanty()


func get_active_version() -> StringName:
	return _active_version


func get_active_context() -> StringName:
	return _active_context


func get_deck_energy() -> StringName:
	return _compute_deck_energy()


func _try_tortuga() -> bool:
	var tortuga := world.islands.get("tortuga") as Island
	if tortuga == null:
		return false
	var listener: Node3D = world.player_ship if world.player_aboard else world.player
	var near_tavern := is_instance_valid(listener) and listener.global_position.distance_to(tortuga.get_settlement_center_world()) <= AUDIBLE_RANGE
	if not near_tavern:
		return false
	var saved_version := StringName(GameState.story_state.get_flag(&"tortuga_shanty_version", "truth"))
	var version: StringName = &"myth" if saved_version == &"myth" else &"truth"
	var context := StringName("tortuga_shanty_%s" % version)
	if context == _active_context and version == _active_version:
		return true
	_play(version, context)
	return true


func _try_deck_shanty() -> void:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		_clear_if_deck()
		return
	if world.player_ship.is_docked or world.player_ship.is_anchored:
		_clear_if_deck()
		return
	if world.player_ship.current_sail < 0.2:
		_clear_if_deck()
		return
	var energy := _compute_deck_energy()
	if energy == &"muted":
		if _active_context == &"deck_shanty" or String(_active_context).begins_with("deck_"):
			MusicPlayer.stop_music(1.5)
			_active_version = &""
			_active_context = &""
		return
	var context := StringName("deck_shanty_%s" % energy)
	if context == _active_context:
		return
	_play(&"deck", context)


func _compute_deck_energy() -> StringName:
	var crew = world.crew_duty_system if is_instance_valid(world) else null
	var recruited: Array = []
	if crew and crew.has_method("get_recruited_ids"):
		recruited = crew.get_recruited_ids() as Array
	var total := 0
	for recruit_id in recruited:
		total += int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % String(recruit_id)), 50))
	var average := 50 if recruited.is_empty() else int(round(float(total) / float(recruited.size())))
	var mutiny := bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false))
	return resolve_energy(average, mutiny, recruited.size())


static func resolve_energy(average_loyalty: int, mutiny_pending: bool, crew_count: int) -> StringName:
	if mutiny_pending or crew_count <= 0:
		return &"muted"
	if average_loyalty >= 55 and crew_count >= 2:
		return &"high_loyalty"
	return &"normal"


func _play(version: StringName, context: StringName) -> void:
	MusicPlayer.play_context_music(context, load(TUNES[context]), 2.0)
	_active_version = version
	_active_context = context


func _clear_if_deck() -> void:
	if _active_context == &"" or String(_active_context).begins_with("tortuga"):
		return
	if String(_active_context).begins_with("deck"):
		MusicPlayer.stop_music(2.0)
		_active_version = &""
		_active_context = &""
