class_name ShantyDirector
extends Node

## Tortuga tavern shanty (truth/myth bard choice) plus under-sail deck shanty
## that gains hum/clap energy when crew loyalty is high and drops when mutiny
## is pending.

const Composer := preload("res://src/audio/ProceduralShanty.gd")
const TuneCache := preload("res://src/audio/TuneCache.gd")
const AUDIBLE_RANGE := 72.0

var world: WorldGame
var _tunes := TuneCache.new()
var _active_version: StringName = &""
var _active_context: StringName = &"" ## tortuga | deck | none


func setup(owner_world: WorldGame) -> void:
	world = owner_world


func _exit_tree() -> void:
	_tunes.finish()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	if _try_tortuga():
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
	_play(version, &"normal", context)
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
	_play(&"deck", energy, context)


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
	return Composer.resolve_energy(average, mutiny, recruited.size())


func _play(version: StringName, energy: StringName, context: StringName) -> void:
	var tune := _tunes.fetch(context, Composer.build_stream.bind(version, energy))
	if tune == null:
		return
	MusicPlayer.play_context_music(context, tune, 2.0)
	_active_version = version
	_active_context = context


func _clear_if_deck() -> void:
	if _active_context == &"" or String(_active_context).begins_with("tortuga"):
		return
	if String(_active_context).begins_with("deck"):
		MusicPlayer.stop_music(2.0)
		_active_version = &""
		_active_context = &""
