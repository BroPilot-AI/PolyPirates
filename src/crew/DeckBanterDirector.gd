class_name DeckBanterDirector
extends Node

## While under sail with named officers, plays short two-line deck banter as
## world-space captions (Kenney-friendly Labels), not full dialogue locks.

const Catalog := preload("res://src/crew/DeckBanterCatalog.gd")
const BANTER_INTERVAL := 38.0
const LINE_HOLD := 4.2

var world: WorldGame
var _timer: float = 12.0
var _caption: Label3D
var _line_queue: Array[String] = []
var _line_timer: float = 0.0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_caption = Label3D.new()
	_caption.name = "DeckBanterCaption"
	_caption.add_to_group(&"far_label")
	_caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_caption.font_size = 22
	_caption.outline_size = 7
	_caption.no_depth_test = true
	_caption.modulate = Color(1.0, 0.92, 0.75)
	_caption.visible = false
	world.add_child(_caption)


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_advance_lines(delta)
	if not _can_banter():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = BANTER_INTERVAL
	_try_play_exchange()


func _can_banter() -> bool:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return false
	if world.player_ship.is_docked or world.player_ship.is_anchored:
		return false
	if world.player_ship.current_sail < 0.2:
		return false
	# No banter over story dialogue or active combat events.
	if not world.get_open_dialogue_directors().is_empty():
		return false
	if world.sea_encounter_director and world.sea_encounter_director.has_method("get_active_encounter_id"):
		if world.sea_encounter_director.get_active_encounter_id() != &"":
			return false
	var crew = world.crew_duty_system
	if crew == null or not crew.has_method("get_recruited_ids"):
		return false
	return (crew.get_recruited_ids() as Array).size() >= 2


func _try_play_exchange() -> void:
	var crew = world.crew_duty_system
	var recruited: Array[StringName] = crew.get_recruited_ids()
	var loyalty: Dictionary = {}
	for recruit_id in recruited:
		loyalty[recruit_id] = int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % String(recruit_id)), 50))
	var flags := Catalog.build_context_flags(
		GameState.story_state.morality,
		GameState.campaign_state.navy_heat,
		bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)),
		GameState.campaign_state.owns_prize_ship(&"crimson_albatross") \
			or GameState.campaign_state.owns_prize_ship(&"kings_ransom") \
			or GameState.campaign_state.owns_prize_ship(&"mourning_star"),
		bool(GameState.story_state.get_flag(&"storm_brig", false)) \
			or GameState.story_state.unlocked_memories.has(&"storm_brig"),
	)
	var last := StringName(GameState.story_state.get_flag(&"deck_banter_last", ""))
	var seed_value := int(GameState.story_state.get_flag(&"deck_banter_count", 0)) * 17 \
		+ int(world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0)
	var exchange_id := Catalog.choose_exchange(recruited, loyalty, flags, last, seed_value)
	if exchange_id == &"":
		return
	var entry := Catalog.get_exchange(exchange_id)
	_line_queue.clear()
	for line in entry.get("lines", []):
		_line_queue.append(String(line))
	GameState.story_state.set_flag(&"deck_banter_last", String(exchange_id))
	GameState.story_state.set_flag(&"deck_banter_count", int(GameState.story_state.get_flag(&"deck_banter_count", 0)) + 1)
	_show_next_line()


func _advance_lines(delta: float) -> void:
	if _line_queue.is_empty() and not _caption.visible:
		return
	if not _caption.visible:
		return
	_line_timer -= delta
	if _line_timer > 0.0:
		_follow_ship()
		return
	_show_next_line()


func _show_next_line() -> void:
	if _line_queue.is_empty():
		_caption.visible = false
		return
	_caption.text = _line_queue.pop_front()
	_caption.visible = true
	_line_timer = LINE_HOLD
	_follow_ship()


func _follow_ship() -> void:
	if is_instance_valid(world.player_ship):
		_caption.global_position = world.player_ship.global_position + Vector3(0.0, 6.5, 0.0)
