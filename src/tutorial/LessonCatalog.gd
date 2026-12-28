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
			{"speaker": "BOSUN GULLIVER PIKE", "body": "Fresh boots, are ye? WASD gets you walking, and holding Shift breaks that into a proper sprint.", "hint": "[Enter] Continue"},
			{"speaker": "BOSUN GULLIVER PIKE", "body": "Space puts a jump in your step, and mind the E key — that's how you talk to folk like me, or open whatever you're standing near.", "hint": "[Enter] Go stretch your legs"},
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
			{"speaker": "SGT. \"IRONSIDES\" VANE", "body": "Press Q and you'll cycle through cutlass, pistol, and bare knuckles. Left-click puts a ball downrange, right-click swings steel or pistol-whips. With the cutlass out, hold left-click to block a blade in front of you. It costs wind, and it won't stop a bullet.", "hint": "[Enter] Continue"},
			{"speaker": "SGT. \"IRONSIDES\" VANE", "body": "R reloads your pistol when it runs dry. Raise your block just as a blow lands and you'll parry it. He staggers, and you cut. Now put some steel into that dummy — teach it some manners.", "hint": "[Enter] Face the dummy"},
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
			{"speaker": "\"OLD SALT\" FINN", "body": "Mara sent you, did she? Then I owe you a lesson. E casts your line off this Tortuga dock. Wait for the splash, then press E again quick to set the hook.", "hint": "[Enter] Continue"},
			{"speaker": "\"OLD SALT\" FINN", "body": "Once you've a catch in your bag, F sells it right here for gold. Go on, give it a try.", "hint": "[Enter] Try the dock"},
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
			{"speaker": "DIVER \"PEARL\" NERISSA", "body": "Wade in past the shallows and you'll start swimming automatic. WASD strokes you through the water. Space rises, and at a nearby dock or shore it climbs you out.", "hint": "[Enter] Continue"},
			{"speaker": "DIVER \"PEARL\" NERISSA", "body": "C takes you under. Mind the deep water past the reef — something bigger than fish patrols out there.", "hint": "[Enter] Get your feet wet"},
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
			{"speaker": "SAILING MASTER \"TACK\" BOONE", "body": "Walk to the end of the pier and press E to take the harbor launch out to your ship. W raises sail, S lowers it, and A/D put the helm over.", "hint": "[Enter] Continue"},
			{"speaker": "SAILING MASTER \"TACK\" BOONE", "body": "Press E again at the helm to step back ashore. Now take her out and feel the wind.", "hint": "[Enter] Board your ship"},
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
			{"speaker": "CARTOGRAPHER CELESTE MARROW", "body": "A chart is more than islands and ink. Press M to read it; your blue mark shows where you stand, and gold anchors mark fishing grounds.", "hint": "[Enter] Continue"},
			{"speaker": "CARTOGRAPHER CELESTE MARROW", "body": "Take this riddle to Isla Perdita. Follow the red X when you draw close, then press E to dig. Bring back whatever the sand has kept.", "hint": "[Enter] Accept the treasure chart"},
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
			{"speaker": "MASTER SHIPWRIGHT ELIZA ROOKE", "body": "E talks to me at the yard, and once you're in my books, 1 through 3 buys a module straight onto your ship.", "hint": "[Enter] Visit the shipyard"},
		],
		"completion": &"ship_upgraded",
		"reward_gold": 0,
	},
}


static func get_lesson(lesson_id: StringName) -> Dictionary:
	return LESSONS.get(lesson_id, {})


static func get_lesson_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for lesson_id in LESSONS.keys():
		ids.append(lesson_id)
	return ids


static func has_lesson(lesson_id: StringName) -> bool:
	return LESSONS.has(lesson_id)


static func is_valid_completion_tag(tag: StringName) -> bool:
	return tag in VALID_COMPLETION_TAGS
