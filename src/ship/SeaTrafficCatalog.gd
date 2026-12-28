class_name SeaTrafficCatalog
extends RefCounted

const PROFILES: Dictionary = {
	&"merchant_brig": {
		"display_name": "Mercy Bell",
		"role": &"merchant",
		"faction": &"merchants",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
		"crew": ["Character_Gentleman_01", "Character_Pirate_Seaman_01"],
		"route_islands": [&"port_royal", &"mansion_isle"],
		"count": 2,
		"sail_speed": 8.5,
		"cannon_count": 4,
		"lane_offset": 18.0,
	},
	&"royal_patrol": {
		"display_name": "HMS Resolute",
		"role": &"navy",
		"faction": &"navy",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Warship_01_Hull.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
		"crew": ["Character_English_Captain_01", "Character_English_Soldier_01"],
		"route_islands": [&"fortaleza", &"port_royal"],
		"count": 1,
		"sail_speed": 10.0,
		"cannon_count": 8,
		"lane_offset": -30.0,
	},
	&"navy_cutters": {
		"display_name": "Crown Patrol Cutter",
		"role": &"navy",
		"faction": &"navy",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
		"crew": ["Character_English_Soldier_01", "Character_English_Captain_01"],
		"route_islands": [&"fortaleza", &"mansion_isle", &"port_royal"],
		"count": 2,
		"sail_speed": 12.0,
		"cannon_count": 4,
		"lane_offset": -58.0,
	},
	&"tortuga_privateer": {
		"display_name": "Black Kestrel",
		"role": &"privateer",
		"faction": &"pirates",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull_Pirate.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn",
		"crew": ["Character_Pirate_Captain_01", "Character_Female_Pirate_01"],
		"route_islands": [&"tortuga", &"skull_cove"],
		"count": 1,
		"sail_speed": 10.5,
		"cannon_count": 6,
		"lane_offset": 44.0,
	},
	&"free_trader": {
		"display_name": "Wandering Gull",
		"role": &"neutral",
		"faction": &"unaffiliated",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Veh_Boat_Large_01_Hull.tscn",
		"flag_scene": "",
		"crew": ["Character_Pirate_First_Mate_01", "Character_Female_Wench_01"],
		"route_islands": [&"mansion_isle", &"tortuga"],
		"count": 1,
		"sail_speed": 7.5,
		"cannon_count": 4,
		"lane_offset": -48.0,
	},
	&"unaffiliated_raider": {
		"display_name": "Sea Wolf",
		"role": &"outlaw",
		"faction": &"unaffiliated",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull_Pirate.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_04.tscn",
		"crew": ["Character_Pirate_Seaman_01", "Character_Pirate_First_Mate_01"],
		"route_islands": [&"cannibal_cay", &"isla_perdita"],
		"count": 2,
		"sail_speed": 11.5,
		"cannon_count": 4,
		"lane_offset": 28.0,
		"hostile_by_default": true,
	},
	&"ghost_requiem": {
		"display_name": "Sable Lantern (Ghost)",
		"role": &"outlaw",
		"faction": &"unaffiliated",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull_Pirate.tscn",
		"flag_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_04.tscn",
		"crew": ["Character_Skeleton_01", "Character_Skeleton_02"],
		"route_islands": [&"isla_perdita", &"cannibal_cay", &"tortuga"],
		"count": 0,
		"sail_speed": 14.0,
		"cannon_count": 6,
		"lane_offset": 72.0,
		"hostile_by_default": true,
		"night_only": true,
	},
}


static func get_profile_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for profile_id in PROFILES.keys():
		result.append(StringName(profile_id))
	return result


static func get_profile(profile_id: StringName) -> Dictionary:
	return (PROFILES.get(profile_id, {}) as Dictionary).duplicate(true)
