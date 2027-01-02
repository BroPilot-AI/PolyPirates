class_name QuestManager
extends Node

## Resource-authored quest definitions backed by CampaignState's single
## persistent ledger. The manager owns behavior, not a second copy of state.

const CATALOG: Registry = preload("res://src/quests/catalog.tres")

var _definitions: Dictionary = {}


static func authored(id: StringName) -> QuestData:
	var data := CATALOG.load_entry(id) as QuestData
	if not data or data.quest_id != String(id):
		push_error("Missing or mismatched quest catalog entry: " + String(id))
		return null
	return data


func register_quest(quest_data: QuestData) -> bool:
	if quest_data == null or quest_data.quest_id.is_empty():
		return false
	var id := StringName(quest_data.quest_id)
	# Authored quests share one registry. Keep runtime and test overrides local.
	if quest_data.resource_path.begins_with("res://src/quests/data/"):
		if CATALOG.load_entry(id) != quest_data:
			push_error("Quest catalog out of date for " + quest_data.quest_id)
			return false
	_definitions[id] = quest_data
	return true


func accept_quest(quest_data: QuestData) -> bool:
	if not register_quest(quest_data):
		return false
	var quest_id := StringName(quest_data.quest_id)
	if GameState.campaign_state.is_quest_active(quest_id) or GameState.campaign_state.is_quest_complete(quest_id):
		return false
	for required_id in quest_data.required_quests:
		if not GameState.campaign_state.is_quest_complete(StringName(required_id)):
			return false
	if quest_data.objectives.is_empty():
		return false
	GameState.campaign_state.start_quest(quest_id, StringName(quest_data.objectives[0].target_id))
	GameState.campaign_state.clear_quest_progress(quest_id)
	GameState.sync_campaign_views()
	Events.quest_accepted.emit(quest_data.quest_id)
	return true


func complete_objective(quest_id: String, objective_index: int) -> bool:
	var quest := get_quest_data(StringName(quest_id))
	if quest == null or objective_index < 0 or objective_index >= quest.objectives.size():
		return false
	var objective := quest.objectives[objective_index]
	return progress_objective(quest_id, objective.objective_type, objective.target_id, objective.target_count)


func progress_objective(quest_id: String, objective_type: String, target_id: String, amount: int = 1) -> bool:
	var id := StringName(quest_id)
	var quest := get_quest_data(id)
	if quest == null or not GameState.campaign_state.is_quest_active(id) or amount <= 0:
		return false
	for index in quest.objectives.size():
		var objective := quest.objectives[index]
		var current := GameState.campaign_state.get_quest_objective_progress(id, index)
		if current >= objective.target_count:
			continue
		# Objectives are sequential: unrelated world events cannot skip ahead.
		if objective.objective_type != objective_type or objective.target_id != target_id:
			return false
		var next_count := mini(current + amount, objective.target_count)
		GameState.campaign_state.set_quest_objective_progress(id, index, next_count)
		if next_count >= objective.target_count:
			_advance_after_objective(id, quest, index)
		else:
			Events.quest_updated.emit(quest_id)
		return true
	return false


func complete_quest(quest_id: String) -> bool:
	var id := StringName(quest_id)
	var quest := get_quest_data(id)
	if quest == null or not GameState.campaign_state.complete_quest(id):
		return false
	GameState.gold += quest.reward_gold
	for item_id in quest.reward_items:
		GameState.add_item(item_id, 1)
	if not quest.faction_id.is_empty() and quest.faction_rep_reward != 0:
		var value := GameState.campaign_state.modify_reputation(StringName(quest.faction_id), quest.faction_rep_reward)
		Events.reputation_changed.emit(quest.faction_id, value)
	if quest.reward_gold != 0:
		Events.gold_changed.emit(quest.reward_gold)
	GameState.sync_campaign_views()
	Events.quest_completed.emit(quest_id)
	if not quest.next_quest_id.is_empty():
		var next_quest := load(quest.next_quest_id) as QuestData
		if next_quest != null:
			accept_quest(next_quest)
	return true


func fail_quest(quest_id: String) -> bool:
	var id := StringName(quest_id)
	if not GameState.campaign_state.is_quest_active(id):
		return false
	GameState.campaign_state.quest_stages.erase(id)
	GameState.campaign_state.clear_quest_progress(id)
	GameState.sync_campaign_views()
	Events.quest_failed.emit(quest_id)
	return true


func get_active_quests() -> Array[String]:
	var result: Array[String] = []
	for quest_id in GameState.campaign_state.quest_stages.keys():
		if get_quest_data(StringName(quest_id)) != null:
			result.append(String(quest_id))
	return result


func has_completed(quest_id: String) -> bool:
	return GameState.campaign_state.is_quest_complete(StringName(quest_id))


func get_quest_data(quest_id: StringName) -> QuestData:
	# Logbook and restore can ask for an objective before its director spawns.
	if not _definitions.has(quest_id) and CATALOG.has_string_id(quest_id):
		var quest := authored(quest_id)
		if quest:
			_definitions[quest_id] = quest
	return _definitions.get(quest_id) as QuestData


## Things lying about the islands that an errand wants gathered. The quest only holds
## how many he has; the flag remembers which, so a load does not lay them out again.
func take_item(target_id: StringName, items: Array[Node3D], item: Node3D) -> void:
	_hide_taken(item)
	GameState.story_state.set_flag(_taken_flag(target_id, items.find(item)))


func restore_taken_items(quest_id: StringName, target_id: StringName, items: Array[Node3D]) -> void:
	var left := _count_taken(quest_id, target_id, items.size())
	for index in items.size():
		if GameState.story_state.get_flag(_taken_flag(target_id, index)):
			_hide_taken(items[index])
			left -= 1
	# Saves from before version 1.2 only know the number.
	for item in items:
		if left > 0 and is_instance_valid(item) and not item.get_meta("collected", false):
			_hide_taken(item)
			left -= 1


func _count_taken(quest_id: StringName, target_id: StringName, all: int) -> int:
	if GameState.campaign_state.is_quest_complete(quest_id):
		return all
	var quest := get_quest_data(quest_id)
	for index in quest.objectives.size():
		if quest.objectives[index].target_id == String(target_id):
			return GameState.campaign_state.get_quest_objective_progress(quest_id, index)
	return 0


func _hide_taken(item: Node3D) -> void:
	if is_instance_valid(item):
		item.set_meta("collected", true)
		item.visible = false


func _taken_flag(target_id: StringName, index: int) -> StringName:
	return StringName("taken_%s_%d" % [target_id, index])


func get_current_objective(quest_id: StringName) -> QuestObjective:
	var quest := get_quest_data(quest_id)
	if quest == null:
		return null
	for index in quest.objectives.size():
		if GameState.campaign_state.get_quest_objective_progress(quest_id, index) < quest.objectives[index].target_count:
			return quest.objectives[index]
	return null


func _advance_after_objective(quest_id: StringName, quest: QuestData, completed_index: int) -> void:
	var next_index := completed_index + 1
	if next_index >= quest.objectives.size():
		complete_quest(String(quest_id))
		return
	GameState.campaign_state.set_quest_stage(quest_id, StringName(quest.objectives[next_index].target_id))
	GameState.sync_campaign_views()
	Events.quest_updated.emit(String(quest_id))
