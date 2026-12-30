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


## An attack under false colors costs three times the heat.
static func attack_heat_multiplier() -> int:
	return 3 if is_false_colors(get_active_flag()) else 1


## The colors of the ship the captain commands. Those of a moored ship count for nothing.
static func get_active_flag() -> StringName:
	if is_instance_valid(GameState.ship_ref) and GameState.ship_ref is Ship:
		for module_id in (GameState.ship_ref as Ship).installed_modules:
			var flag_id := StringName(ShipyardCatalog.get_module(module_id).get("flag_id", &""))
			if flag_id != &"":
				return flag_id
	return &"pirate_01"
