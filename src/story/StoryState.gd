class_name StoryState
extends RefCounted

signal morality_changed(value: int, tier: StringName, reason: String)
signal memory_unlocked(memory_id: StringName)

const MIN_MORALITY: int = -100
const MAX_MORALITY: int = 100

var morality: int = 0
var unlocked_memories: Array[StringName] = []
var story_flags: Dictionary = {}


func adjust_morality(amount: int, reason: String = "") -> int:
	var previous := morality
	morality = clampi(morality + amount, MIN_MORALITY, MAX_MORALITY)
	if morality != previous:
		morality_changed.emit(morality, get_morality_tier(), reason)
	return morality


func get_morality_tier() -> StringName:
	if morality >= 60:
		return &"virtuous"
	if morality >= 20:
		return &"honorable"
	if morality > -20:
		return &"uncharted"
	if morality > -60:
		return &"ruthless"
	return &"dreaded"


func get_npc_disposition(personal_bias: int = 0) -> StringName:
	var perceived_morality := clampi(morality + personal_bias, MIN_MORALITY, MAX_MORALITY)
	if perceived_morality >= 60:
		return &"devoted"
	if perceived_morality >= 20:
		return &"warm"
	if perceived_morality > -20:
		return &"neutral"
	if perceived_morality > -60:
		return &"wary"
	return &"hostile"


func unlock_memory(memory_id: StringName) -> bool:
	if memory_id in unlocked_memories:
		return false
	unlocked_memories.append(memory_id)
	memory_unlocked.emit(memory_id)
	return true


func has_memory(memory_id: StringName) -> bool:
	return memory_id in unlocked_memories


func set_flag(flag_id: StringName, value: Variant = true) -> void:
	story_flags[flag_id] = value


func get_flag(flag_id: StringName, default_value: Variant = false) -> Variant:
	return story_flags.get(flag_id, default_value)
