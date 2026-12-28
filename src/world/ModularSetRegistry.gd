class_name ModularSetRegistry extends Node
var _sets: Dictionary = {}

func _ready() -> void:
	_register_all()

func _register_all() -> void:
	_register_set("shanty", [
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_02.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_03.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_04.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_05.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_06.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_07.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_Bar_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Base_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Base_Stilts_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Roof_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Stairs_01.tscn",
	])
	_register_set("fort", [
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Base_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Base_Circle_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Base_Circle_02.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Door_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Room_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Room_02.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Room_03.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Tower_Room_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Wall_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Wall_02.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Stairs_01.tscn",
	])
	_register_set("cuba", [
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Arch_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Balcony_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Hall_Front_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Hall_Room_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Hall_Tower_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Roof_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Roof_Square_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Room_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Room_Long_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Room_Short_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_Sunshade_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Cuba_VineWall_01.tscn",
	])
	_register_set("mansion", [
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Corner_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Door_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_End_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_End_Flat_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Middle_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Pole_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Roof_Corner_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Roof_End_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Roof_Middle_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Roof_Single_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Stairs_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Tower_01.tscn",
		"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Mansion_Window_01.tscn",
	])

func _register_set(name: String, scenes: Array[String]) -> void:
	_sets[name] = scenes

func get_set(name: String) -> Array[String]:
	return _sets.get(name, [])

func get_random_from_set(name: String) -> String:
	var arr: Array[String] = _sets.get(name, [])
	if arr.is_empty(): return ""
	return arr[randi() % arr.size()]

func get_all_set_names() -> Array[String]:
	var names: Array[String] = []
	for key in _sets:
		names.append(key)
	return names
