class_name LessonCatalog
extends RefCounted

## Static data for the Part A "Teaching Mentor" onboarding NPCs. Mirrors
## ShipyardCatalog.gd: pure data + static getters, no state.
##
## position_offset is shore-x-relative, matching the convention used across
## World.gd/CampaignDirector.gd: the mentor spawns at
## island.position + Vector3(shore_x + offset.x, offset.y, offset.z).

const VALID_COMPLETION_TAGS: Array[StringName] = [
	&"velocity_jump",
	&"enemy_damaged",
	&"fish_caught",
	&"underwater_depth",
	&"ship_moving",
	&"ship_upgraded",
	&"treasure_found",
]

const LESSONS: Dictionary = {
	&"move": {
		"mentor_name": "Bosun Gulliver Pike",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_Pirate_Seaman_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Seaman_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Seaman_01_skin.tres",
		"position_offset": Vector3(-35.0, 1.35, 10.0),
		"pages": [
			{"cue": &"lesson_move", "hint": "[Enter] Continue"},
			{"cue": &"lesson_move_2", "hint": "[Enter] Go stretch your legs"},
		],
		"completion": &"velocity_jump",
		"reward_gold": 15,
	},
	&"combat": {
		"mentor_name": "Sgt. \"Ironsides\" Vane",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_English_Soldier_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Soldier_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_English_Soldier_01_skin.tres",
		"position_offset": Vector3(-32.0, 1.35, -14.0),
		"dummy_offset": Vector3(-30.0, 1.35, -18.0),
		"pages": [
			{"cue": &"lesson_combat", "hint": "[Enter] Continue"},
			{"cue": &"lesson_combat_2", "hint": "[Enter] Face the dummy"},
		],
		"completion": &"enemy_damaged",
		"reward_gold": 20,
	},
	&"fishing": {
		"mentor_name": "\"Old Salt\" Finn",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_Pirate_Seaman_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Seaman_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Seaman_01_skin.tres",
		"dock_island": "tortuga",
		"position_offset": Vector3(7.0, 1.35, 5.0),
		"pages": [
			{"cue": &"lesson_fishing", "hint": "[Enter] Continue"},
			{"cue": &"lesson_fishing_2", "hint": "[Enter] Try the dock"},
		],
		"completion": &"fish_caught",
		"reward_gold": 10,
	},
	&"swimming": {
		"mentor_name": "Diver \"Pearl\" Nerissa",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_Female_Pirate_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Pirate_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Female_Pirate_01_skin.tres",
		"position_offset": Vector3(-30.0, 1.0, 2.0),
		"look": &"pearl",
		"pages": [
			{"cue": &"lesson_swimming", "hint": "[Enter] Continue"},
			{"cue": &"lesson_swimming_2", "hint": "[Enter] Get your feet wet"},
		],
		"completion": &"underwater_depth",
		"reward_gold": 15,
	},
	&"sailing": {
		"mentor_name": "Sailing Master \"Tack\" Boone",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_Pirate_Captain_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Captain_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_Captain_01_skin.tres",
		"position_offset": Vector3(-26.0, 1.35, -3.0),
		"pages": [
			{"cue": &"lesson_sailing", "hint": "[Enter] Continue"},
			{"cue": &"lesson_sailing_2", "hint": "[Enter] Board your ship"},
		],
		"completion": &"ship_moving",
		"reward_gold": 20,
	},
	&"treasure": {
		"mentor_name": "Cartographer Celeste Marrow",
		"scene": "res://Assets/PolygonPirates/Prefabs/Characters/Character_Governors_Daughter_01.tscn",
		"mesh": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Governors_Daughter_01.mesh",
		"skin": "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Governors_Daughter_01_skin.tres",
		"position_offset": Vector3(-35.0, 1.35, 16.0),
		"pages": [
			{"cue": &"lesson_treasure", "hint": "[Enter] Continue"},
			{"cue": &"lesson_treasure_2", "hint": "[Enter] Accept the treasure chart"},
		],
		"completion": &"treasure_found",
		"reward_gold": 25,
	},
	&"upgrades": {
		"mentor_name": "Master Shipwright Eliza Rooke",
		"mesh": "",
		"skin": "",
		"position_offset": Vector3.ZERO,
		"pages": [
			{"cue": &"lesson_upgrades", "hint": "[Enter] Visit the shipyard"},
		],
		"completion": &"ship_upgraded",
		"reward_gold": 0,
	},
}


static func get_lesson(lesson_id: StringName) -> Dictionary:
	var lesson: Dictionary = LESSONS.get(lesson_id, {}).duplicate(true)
	for page: Dictionary in lesson.get("pages", []):
		var entry := VoyageDialogue.line(page.cue)
		page.speaker = entry.character
		page.body = entry.text
	return lesson


static func get_lesson_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for lesson_id in LESSONS.keys():
		ids.append(lesson_id)
	return ids


static func has_lesson(lesson_id: StringName) -> bool:
	return LESSONS.has(lesson_id)


static func is_valid_completion_tag(tag: StringName) -> bool:
	return tag in VALID_COMPLETION_TAGS
