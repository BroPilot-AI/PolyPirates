class_name ShipyardCatalog
extends RefCounted

## One authoritative construction catalog drives compatibility, pricing, ship
## stat recomputation, visible parts, persistence, and the yard interface.

const MODULE_ORDER: Array[StringName] = [
	&"cargo_rack", &"reinforced_hull", &"deck_gun", &"cutter_rig",
	&"storm_canvas", &"smuggler_hold", &"carpenter_station",
	&"fishing_well", &"captain_pennant", &"flag_locker_british", &"flag_locker_spanish", &"long_nines",
]

const ALL_HULLS: Array[StringName] = [&"small", &"medium", &"large", &"warship"]
const HEAVY_HULLS: Array[StringName] = [&"medium", &"large", &"warship"]

const MODULES: Dictionary = {
	&"cargo_rack": {
		"name": "Cargo Rack", "slot": &"cargo", "base_price": 250,
		"description": "+50 cargo; +12 mass; -0.2 speed",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Extra_Cargo_01.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 0.76, 1.75), "rotation": Vector3(0.0, 90.0, 0.0), "scale": 0.52,
		"big_position": Vector3(1.29, 0.76, 0.26), "big_rotation": Vector3(0.0, 90.0, 0.0),
		"effects": {"cargo": 50, "mass": 12.0, "sail_speed": -0.2},
	},
	&"reinforced_hull": {
		"name": "Reinforced Hull", "slot": &"hull", "base_price": 350,
		"description": "+250 hull; +5 armor; +30 mass; -0.25 turn",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Extra_Barrels_01.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 0.49, -4.92), "rotation": Vector3.ZERO, "scale": 0.4,
		"big_position": Vector3(-1.29, 0.49, -0.26), "big_rotation": Vector3(0.0, 90.0, 0.0),
		"effects": {"max_hp": 250, "armor": 5, "mass": 30.0, "turn_speed": -0.25},
	},
	&"deck_gun": {
		"name": "Deck Gun", "slot": &"battery", "base_price": 450,
		"description": "+2 cannons; +15 damage; +18 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Extra_Gun_01_Pirate.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.45, 0.25, 3.6), "rotation": Vector3.ZERO, "scale": 0.55,
		"effects": {"cannons": 2, "cannon_damage": 15, "mass": 18.0},
	},
	&"cutter_rig": {
		"name": "Cutter Rig", "slot": &"rigging", "base_price": 420,
		"description": "+2.5 speed; +0.4 turn; +6 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_03.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 4.2, -0.25), "rotation": Vector3.ZERO, "scale": 0.75,
		"effects": {"sail_speed": 2.5, "turn_speed": 0.4, "mass": 6.0},
	},
	&"storm_canvas": {
		"name": "Storm Canvas", "slot": &"rigging", "base_price": 380,
		"description": "+1 speed; +120 hull; +10 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_04.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 4.0, -0.3), "rotation": Vector3.ZERO, "scale": 0.8,
		"effects": {"sail_speed": 1.0, "max_hp": 120, "mass": 10.0},
	},
	&"smuggler_hold": {
		"name": "Smuggler Hold", "slot": &"cargo", "base_price": 520,
		"description": "+90 cargo; -2 armor; +18 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_03.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 0.0, 1.0), "rotation": Vector3(0.0, 90.0, 0.0), "scale": 0.8,
		"effects": {"cargo": 90, "armor": -2, "mass": 18.0},
	},
	&"carpenter_station": {
		"name": "Carpenter Station", "slot": &"crew", "base_price": 460,
		"description": "+25 field repair; 15% slower flooding; +10 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_02.tscn",
		"hulls": ALL_HULLS, "position": Vector3(-0.4, 0.0, -2.16), "rotation": Vector3.ZERO, "scale": 0.55,
		"big_position": Vector3(-1.29, 0.0, 2.45), "big_rotation": Vector3(0.0, 90.0, 0.0),
		"effects": {"field_repair": 25, "flood_multiplier": -0.15, "mass": 10.0},
	},
	&"fishing_well": {
		"name": "Fishing Well", "slot": &"crew", "base_price": 320,
		"description": "+30 cargo and preserves livelihood catches; +8 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_FishRack_01.tscn",
		"hulls": ALL_HULLS, "position": Vector3(-0.4, 0.0, -2.16), "rotation": Vector3(0.0, 90.0, 0.0), "scale": 0.55,
		"big_position": Vector3(-1.29, 0.0, 2.45), "big_rotation": Vector3(0.0, 180.0, 0.0),
		"effects": {"cargo": 30, "mass": 8.0},
	},
	&"flag_locker_british": {
		"name": "Flag Locker — Crown Colors", "slot": &"cosmetic", "base_price": 120,
		"description": "Fly British colors. Lowers detection; triple heat if unmasked by fire or boarding.",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 5.1, 0.2), "rotation": Vector3.ZERO, "scale": 0.7,
		"effects": {}, "flag_id": &"british",
	},
	&"flag_locker_spanish": {
		"name": "Flag Locker — Spanish Colors", "slot": &"cosmetic", "base_price": 120,
		"description": "Fly Spanish colors. Lowers detection; triple heat if unmasked.",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Spanish_01.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 5.1, 0.2), "rotation": Vector3.ZERO, "scale": 0.7,
		"effects": {}, "flag_id": &"spanish",
	},
	&"captain_pennant": {
		"name": "Captain's Pennant", "slot": &"cosmetic", "base_price": 180,
		"description": "A black-and-gold fleet pennant; no stat advantage",
		"scene": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn",
		"hulls": ALL_HULLS, "position": Vector3(0.0, 5.0, 0.15), "rotation": Vector3.ZERO, "scale": 0.72,
		"effects": {}, "flag_id": &"pirate_02",
	},
	&"long_nines": {
		"name": "Long Nines", "slot": &"battery", "base_price": 760,
		"description": "+4 cannons; +8 damage; slower reload; +28 mass",
		"scene": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Cannonballs_01.tscn",
		"hulls": HEAVY_HULLS, "position": Vector3(0.45, 0.0, 3.6), "rotation": Vector3(0.0, 90.0, 0.0), "scale": 0.8,
		"effects": {"cannons": 4, "cannon_damage": 8, "reload_seconds": 0.5, "mass": 28.0},
	},
}


static func get_module_ids() -> Array[StringName]:
	return MODULE_ORDER.duplicate()


static func get_module(module_id: StringName) -> Dictionary:
	return (MODULES.get(module_id, {}) as Dictionary).duplicate(true)


static func get_modules_for_hull(hull_class: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for module_id in MODULE_ORDER:
		if is_compatible(module_id, hull_class):
			result.append(module_id)
	return result


static func is_compatible(module_id: StringName, hull_class: StringName) -> bool:
	var module := get_module(module_id)
	return hull_class in module.get("hulls", [])


static func get_price(module_id: StringName, merchant_reputation: int) -> int:
	var module := get_module(module_id)
	if module.is_empty():
		return -1
	var multiplier := 1.0
	if merchant_reputation >= 40:
		multiplier = 0.8
	elif merchant_reputation <= -40:
		multiplier = 1.2
	return roundi(int(module.base_price) * multiplier)


static func get_display_name(module_id: StringName) -> String:
	return str(get_module(module_id).get("name", "Unknown Module"))


static func get_description(module_id: StringName) -> String:
	return str(get_module(module_id).get("description", ""))
