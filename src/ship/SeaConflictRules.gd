class_name SeaConflictRules
extends RefCounted

## Relationship rules live outside the traffic actors so campaign directors,
## tests and future encounter spawners all agree on who may open fire.
const HOSTILE_PAIRS: Array[Array] = [
	[&"navy", &"pirates"],
	[&"navy", &"smugglers"],
	[&"navy", &"unaffiliated"],
	[&"merchants", &"unaffiliated"],
	[&"pirates", &"unaffiliated"],
]


static func are_hostile(first_faction: StringName, second_faction: StringName, second_role: StringName = &"", first_role: StringName = &"") -> bool:
	if first_faction == second_faction:
		return false
	if second_faction == &"unaffiliated" and second_role != &"outlaw":
		return false
	if first_faction == &"unaffiliated" and first_role != &"outlaw":
		return false
	for pair: Array in HOSTILE_PAIRS:
		if (pair[0] == first_faction and pair[1] == second_faction) \
				or (pair[1] == first_faction and pair[0] == second_faction):
			return true
	return false


static func get_recovery_attempt(prize_id: StringName, former_faction: StringName, attempt_index: int) -> Dictionary:
	var attempt := maxi(attempt_index, 0)
	var profile_id: StringName = &"royal_patrol"
	var display := "Crown Recovery Squadron"
	match former_faction:
		&"navy":
			profile_id = &"royal_patrol" if attempt == 0 else &"navy_cutters"
			display = "Crown Recovery Squadron" if attempt == 0 else "Crown Pursuit Cutters"
		&"pirates":
			profile_id = &"tortuga_privateer"
			display = "Old Crew Recovery Party" if attempt == 0 else "Free Captain Reprisal Wing"
		&"smugglers":
			profile_id = &"unaffiliated_raider"
			display = "Ghostlight Recovery Skiff" if attempt == 0 else "Ring Reprisal Skiffs"
		_:
			profile_id = &"tortuga_privateer"
			display = "Old Crew Recovery Party"
	return {
		"profile_id": profile_id,
		"target_prize_id": prize_id,
		"attempt": attempt,
		"reward": 125 + attempt * 75,
		"display_name": display,
		"max_attempts": 2,
	}


static func get_max_recovery_attempts() -> int:
	return 2
