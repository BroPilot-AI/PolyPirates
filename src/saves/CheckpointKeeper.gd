class_name CheckpointKeeper extends Node

## Writes a checkpoint shortly after something worth keeping happens. Quest code still
## hands out rewards and sets flags after its signal, so a save waits a moment, and
## requests close together become one save.

const GROUP := &"checkpoint_keeper"
const DELAY := 1.0
const RETRY_DELAY := 10.0
const SET_SAIL := "Set sail"
const ASHORE := "Came ashore"
## Seconds. A ship that goes down sooner loads with no time to anchor and plank her leaks.
const MIN_TIME_AFLOAT := 10.0

var world: Node
var fight_watch: FightWatch
var _reason := ""
var _wait := 0.0
var _failed := false
## Left the shore and not landed yet. Saved, so a landing after loading counts too.
var at_sea := false


func setup(p_world: Node) -> void:
	world = p_world
	add_to_group(GROUP)
	fight_watch = FightWatch.new()
	fight_watch.name = "FightWatch"
	fight_watch.world = world
	add_child(fight_watch)
	Events.checkpoint_requested.connect(request)
	Events.quest_completed.connect(_on_quest_completed)
	Events.contract_completed.connect(_on_contract_completed)
	Events.treasure_found.connect(_on_treasure_found)
	Events.player_respawned.connect(func() -> void: at_sea = false)


func request(reason: String) -> void:
	_wait = DELAY
	# A mission's name says more than the trip it ended with.
	if _reason.is_empty() or reason not in [SET_SAIL, ASHORE]:
		_reason = reason


func _process(delta: float) -> void:
	_watch_for_landing()
	if _reason.is_empty():
		return
	_wait -= delta
	if _wait > 0.0 or not can_save():
		return
	if world._checkpoint(_reason):
		_reason = ""
		_failed = false
		return
	_wait = RETRY_DELAY
	if not _failed:
		_failed = true
		Events.toast_requested.emit("NOT SAVED", "The checkpoint could not be written. Trying again; check the space on the disk.")


## The captain is dead or went down with the ship.
func is_lost() -> bool:
	if not is_instance_valid(world.player) or world._ship_lost:
		return true
	return world.captain_down() if world.has_method("captain_down") else world.player.stats.current_hp <= 0


func is_fighting() -> bool:
	return (world.turf_director and world.turf_director.is_fighting()) or (fight_watch != null and fight_watch.is_fighting())


## A save must load as a moment you can play on from.
func can_save() -> bool:
	if is_lost() or world.prize_confrontation_open or is_instance_valid(world.captain_opponent) or is_instance_valid(world._duel_ship):
		return false
	if is_fighting() or not world.player.can_reach_air() or (world.player_aboard and world.player_ship.get_seconds_afloat() < MIN_TIME_AFLOAT):
		return false
	for child in world.get_children():
		if child.get("dialogue_open") == true:
			return false
	return true


func _on_quest_completed(quest_id: String) -> void:
	var title := quest_id.capitalize()
	var quests := world.get_node_or_null("QuestManager") as QuestManager
	if quests != null:
		var quest := quests.get_quest_data(StringName(quest_id))
		if quest != null and not quest.title.is_empty():
			title = quest.title
	request("Finished: %s" % title)


func _on_contract_completed(_contract_id: StringName, title: String, _reward_gold: int) -> void:
	request("Posting done: %s" % title)


func _on_treasure_found(_map_id: StringName, _value: int) -> void:
	request("Treasure found")


## Whichever way the captain gets off the ship: gangway, dinghy or a swim to the beach.
func _watch_for_landing() -> void:
	if world.player_aboard or world.dinghy_director.is_active():
		at_sea = true
	elif at_sea and can_save() and not world.harbor_craft_director.is_active() and world.player.is_on_land():
		at_sea = false
		request(ASHORE)
