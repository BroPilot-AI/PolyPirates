class_name PrizeCaptainOutcomes
extends RefCounted

## Authored consequences for legendary prize confrontations.
## Keep pure so unit tests and World agree without a live scene.

const OUTCOMES: Dictionary = {
	&"quarter": {
		"morality": 5,
		"faction": -8,
		"gold": 0,
		"heat": 5,
		"captain_fate": &"spared",
		"rival_later": true,
		"label": "Offered quarter",
	},
	&"duel": {
		"morality": -5,
		"faction": -18,
		"gold": 80,
		"heat": 12,
		"captain_fate": &"killed",
		"rival_later": false,
		"label": "Cut down the captain",
	},
	&"ransom": {
		"morality": 0,
		"faction": -5,
		"gold": 280,
		"heat": 8,
		"captain_fate": &"ransomed",
		"rival_later": true,
		"label": "Took the ship and the captain's ransom chest",
	},
	&"press": {
		"morality": -8,
		"faction": -12,
		"gold": 40,
		"heat": 10,
		"captain_fate": &"pressed",
		"rival_later": false,
		"label": "Pressed the captain into service",
	},
	&"plank": {
		"morality": -18,
		"faction": -20,
		"gold": 20,
		"heat": 22,
		"captain_fate": &"planked",
		"rival_later": false,
		"label": "Walked the captain off the plank",
		"heat_unwitnessed": 8,
	},
}


static func get_outcome(outcome_id: StringName) -> Dictionary:
	return (OUTCOMES.get(outcome_id, {}) as Dictionary).duplicate(true)


static func get_outcome_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for key in OUTCOMES.keys():
		result.append(StringName(key))
	return result


static func fate_flag(prize_id: StringName) -> StringName:
	return StringName("prize_captain_fate_%s" % String(prize_id))


static func rival_flag(prize_id: StringName) -> StringName:
	return StringName("prize_captain_rival_%s" % String(prize_id))


static func should_spawn_personal_rival(prize_id: StringName, story_flags: Dictionary) -> bool:
	var fate := StringName(story_flags.get(fate_flag(prize_id), &""))
	if fate != &"spared" and fate != &"ransomed":
		return false
	if bool(story_flags.get(rival_flag(prize_id), false)):
		return false
	return true


static func get_rival_profile(former_faction: StringName) -> StringName:
	match former_faction:
		&"navy":
			return &"royal_patrol"
		&"pirates":
			return &"tortuga_privateer"
		&"smugglers":
			return &"unaffiliated_raider"
		_:
			return &"tortuga_privateer"


static func get_rival_display_name(captain_name: String) -> String:
	return "%s — Seeking Reprisal" % captain_name


## True where the captain's menu of an older save ended Nyx Marrow's own story.
static func is_nyx_lost() -> bool:
	return StringName(GameState.story_state.get_flag(fate_flag(&"mourning_star"), "")) in [&"killed", &"planked", &"pressed"]


## Older versions asked for Nyx's fate in the captain's menu too. One of the two stories stands:
## her own, unless she never joined after it and then met the captain at her ship.
## An officer who was pressed and paid stays aboard as a hand of her crew.
static func settle_nyx() -> void:
	if not is_nyx_lost():
		return
	var story := GameState.story_state
	if String(story.get_flag(&"nyx_resolution", "")) == "truth" and not story.get_flag(&"crew_nyx_marrow", false):
		GameState.campaign_state.quest_stages.erase(&"nyxs_captains_oath")
		GameState.campaign_state.quest_objective_progress.erase(&"nyxs_captains_oath")
		return
	story.story_flags.erase(fate_flag(&"mourning_star"))
	for key: Variant in story.story_flags.keys():
		if String(key).begins_with("pressed_captain_mourning_star"):
			story.story_flags.erase(key)
