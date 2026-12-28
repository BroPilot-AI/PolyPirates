class_name FalseColorsCatalog
extends RefCounted

## Flag locker: true colors vs false colors. Detection math is pure.

const FLAGS: Dictionary = {
	&"pirate_01": {"name": "Black Roger", "scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_01.tscn", "false": false},
	&"pirate_02": {"name": "Red Wake", "scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn", "false": false},
	&"british": {"name": "Crown Colors", "scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn", "false": true},
	&"spanish": {"name": "Spanish Colors", "scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Spanish_01.tscn", "false": true},
}


static func get_flag_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for fid in FLAGS.keys():
		result.append(StringName(fid))
	return result


static func get_flag(flag_id: StringName) -> Dictionary:
	return (FLAGS.get(flag_id, {}) as Dictionary).duplicate(true)


static func is_false_colors(flag_id: StringName) -> bool:
	return bool(get_flag(flag_id).get("false", false))


static func detection_range_multiplier(flag_id: StringName) -> float:
	## False colors reduce Navy/merchant detection range.
	return 0.55 if is_false_colors(flag_id) else 1.0


static func unmask_heat_multiplier() -> float:
	## Firing or boarding while false triples heat.
	return 3.0


static func heat_on_unmask(base_heat: int) -> int:
	return int(round(float(maxi(base_heat, 1)) * unmask_heat_multiplier()))


static func get_active_flag() -> StringName:
	return StringName(GameState.story_state.get_flag(&"ship_flag_colors", "pirate_01"))


static func set_active_flag(flag_id: StringName) -> bool:
	if not FLAGS.has(flag_id):
		return false
	GameState.story_state.set_flag(&"ship_flag_colors", String(flag_id))
	GameState.story_state.set_flag(&"ship_false_colors", is_false_colors(flag_id))
	return true


static func register_unmask(base_heat: int, reason: String) -> int:
	var heat := heat_on_unmask(base_heat)
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat:
		Heat.add_heat_with_crime(heat, &"false_colors", reason)
	else:
		GameState.campaign_state.add_navy_heat(heat)
	GameState.story_state.set_flag(&"false_colors_unmasked", true)
	return heat
