class_name LegendaryShipCatalog
extends RefCounted

## Authored prize vessels. These identities are content, not procedural rolls:
## quests, rumors, faction reactions and later captain encounters can safely
## refer to these stable ids.

const SHIPS: Dictionary = {
	&"crimson_albatross": {
		"ship_name": "The Crimson Albatross",
		"captain_name": "Captain Isolde ‘Red Wake’ Vale",
		"faction": &"pirates",
		"history": "Vale stole a Navy courier and rebuilt her into the fastest red-sailed hunter in the Leeward Passage.",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull_Pirate.tscn",
		"captain_character": "Character_Female_Pirate_01",
		"captain_mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Pirate_01.mesh",
		"captain_skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Pirate_01_skin.tres",
		"banner_color": Color("b82732"),
		"sail_speed": 18.0,
		"turn_speed": 5.4,
		"max_hp": 650,
		"armor": 4,
		"cannon_count": 6,
		"cannon_damage": 45,
		"patrol_islands": [&"tortuga", &"skull_cove"],
	},
	&"kings_ransom": {
		"ship_name": "King's Ransom",
		"captain_name": "Commodore Gideon Ashcroft",
		"faction": &"navy",
		"history": "Ashcroft's captured warship carries Crown gold, twelve long guns and the names of every privateer he hanged from her yardarms.",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Warship_01_Hull.tscn",
		"captain_character": "Character_English_Captain_01",
		"captain_mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Captain_01.mesh",
		"captain_skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Captain_01_skin.tres",
		"banner_color": Color("244f8f"),
		"sail_speed": 13.5,
		"turn_speed": 3.7,
		"max_hp": 1200,
		"armor": 12,
		"cannon_count": 12,
		"cannon_damage": 60,
		"patrol_islands": [&"fortaleza", &"mansion_isle"],
	},
	&"mourning_star": {
		"ship_name": "The Mourning Star",
		"captain_name": "Captain Nyx ‘Ghostlight’ Marrow",
		"faction": &"smugglers",
		"history": "A black-hulled contraband runner said to vanish in rain squalls; Nyx sells secrets and never fires a warning shot.",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Veh_Boat_Large_01_Hull_Pirate.tscn",
		"captain_character": "Character_Female_Wench_01",
		"captain_mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Wench_01.mesh",
		"captain_look": &"nyx",
		"captain_skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Wench_01_skin.tres",
		"banner_color": Color("6e4b91"),
		"sail_speed": 20.0,
		"turn_speed": 4.8,
		"max_hp": 550,
		"armor": 2,
		"cannon_count": 4,
		"cannon_damage": 70,
		"patrol_islands": [&"isla_perdita", &"cannibal_cay"],
	},
	&"jade_corsair": {
		"ship_name": "The Jade Corsair",
		"captain_name": "Captain Brask ‘Greenwake’",
		"faction": &"pirates",
		"history": "Vale's former lieutenant runs a low green-sailed sloop that outruns cutters and never pays port dues twice.",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull.tscn",
		"captain_character": "Character_Pirate_First_Mate_01",
		"captain_mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_First_Mate_01.mesh",
		"captain_skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_First_Mate_01_skin.tres",
		"banner_color": Color("1f8a4c"),
		"sail_speed": 21.5,
		"turn_speed": 6.2,
		"max_hp": 420,
		"armor": 1,
		"cannon_count": 4,
		"cannon_damage": 38,
		"patrol_islands": [&"tortuga", &"port_royal"],
	},
	&"iron_penance": {
		"ship_name": "Iron Penance",
		"captain_name": "Captain-Major Hestor Quill",
		"faction": &"navy",
		"history": "A black-iron prize-hunter pressed into Crown service; Quill collects debts the courts no longer bother to name.",
		"hull_scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Warship_01_Hull_Pirate.tscn",
		"captain_character": "Character_English_Captain_01",
		"captain_mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Captain_01.mesh",
		"captain_skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Captain_01_skin.tres",
		"banner_color": Color("3a3a48"),
		"sail_speed": 13.0,
		"turn_speed": 3.2,
		"max_hp": 1050,
		"armor": 14,
		"cannon_count": 10,
		"cannon_damage": 55,
		"patrol_islands": [&"fortaleza", &"isla_perdita"],
	},
}


static func get_ship_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for prize_id in SHIPS.keys():
		result.append(StringName(prize_id))
	return result


static func get_ship(prize_id: StringName) -> Dictionary:
	return (SHIPS.get(prize_id, {}) as Dictionary).duplicate(true)
