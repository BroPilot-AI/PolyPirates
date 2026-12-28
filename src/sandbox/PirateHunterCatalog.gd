class_name PirateHunterCatalog
extends RefCounted

## Fixed pirate-hunter antagonist: Commodore Silas Vane of The Reckoning.

const HUNTER_ID := &"silas_vane"
const HUNTER_NAME := "Commodore Silas Vane"
const SHIP_NAME := "The Reckoning"
const PROFILE_ID := &"navy_cutters"

const STAGES: Array[StringName] = [
	&"dormant",
	&"probe_seen",
	&"ambush",
	&"showdown",
	&"setback",
	&"resolved_spare",
	&"resolved_kill",
	&"resolved_turn",
]


static func stage_flag() -> StringName:
	return &"pirate_hunter_stage"


static func get_stage() -> StringName:
	return StringName(GameState.story_state.get_flag(stage_flag(), "dormant"))


static func set_stage(stage: StringName) -> void:
	GameState.story_state.set_flag(stage_flag(), String(stage))


static func is_resolved() -> bool:
	return get_stage() in [&"resolved_spare", &"resolved_kill", &"resolved_turn"]


static func meets_infamy(morality: int, heat: int, piracy_count: int) -> bool:
	# Sustained high infamy: evil morality + heat and/or repeated piracy.
	if is_resolved():
		return false
	if morality <= -25 and heat >= 30:
		return true
	if morality <= -15 and piracy_count >= 3 and heat >= 20:
		return true
	return heat >= 55 and morality <= -10


static func advance_from_probe(defied: bool) -> StringName:
	var stage := get_stage()
	if stage in [&"dormant", &"probe_seen"]:
		set_stage(&"probe_seen")
		if defied:
			set_stage(&"ambush")
			return &"ambush"
		return &"probe_seen"
	return stage


static func advance_to_showdown() -> void:
	if get_stage() in [&"ambush", &"probe_seen", &"setback"]:
		set_stage(&"showdown")


static func resolve_showdown(outcome: StringName) -> Dictionary:
	## outcome: spare | kill | turn
	var deltas := {
		&"spare": {"morality": 8, "navy": 5, "pirates": -5, "heat": -10, "gold": 0, "stage": &"resolved_spare"},
		&"kill": {"morality": -12, "navy": -20, "pirates": 10, "heat": 15, "gold": 200, "stage": &"resolved_kill"},
		&"turn": {"morality": 4, "navy": 15, "pirates": -15, "heat": -25, "gold": 100, "stage": &"resolved_turn"},
	}
	return (deltas.get(outcome, {}) as Dictionary).duplicate(true)


static func apply_setback() -> void:
	# Defeat is a setback — he returns changed, not deleted.
	var count := int(GameState.story_state.get_flag(&"pirate_hunter_setbacks", 0)) + 1
	GameState.story_state.set_flag(&"pirate_hunter_setbacks", count)
	set_stage(&"setback")
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat:
		Heat.push_score_event(&"hunter", "%s limps off — the hunt is not over" % HUNTER_NAME)


static func showdown_intro(setbacks: int) -> String:
	if setbacks <= 0:
		return "%s stands the quarterdeck of %s. ‘Infamy has a cost. Pay it in steel, gold, or chains.’" % [HUNTER_NAME, SHIP_NAME]
	return "%s returns scarred — setback %d. ‘You humbled me once. The Crown does not hire soft men twice.’" % [HUNTER_NAME, setbacks]
