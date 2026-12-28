class_name TreasureCatalog
extends RefCounted

const MAPS: Dictionary = {
	&"perdita_cache": {
		"name": "The Drowned Cartographer's Cache",
		"island_id": "isla_perdita",
		"riddle": "Where the lost island's palms lean away from the sunrise, red stone sleeps beneath the sand.",
		"local_offset": Vector3(18.0, 0.0, -13.0),
		"gold": 250,
		"loot_item": "gem_ruby",
	},
	&"skull_cove_relic": {
		"name": "The Grinning Saint",
		"island_id": "skull_cove",
		"riddle": "Beneath the cove's stony grin, count seven paces from the tallest black rock.",
		"cartographer_pages": [
			{
				"speaker": "CARTOGRAPHER CELESTE MARROW",
				"body": "You brought back Perdita's ruby, so you can read more than an easy chart. Here is my second riddle: beneath the cove's stony grin, count seven paces from the tallest black rock.",
				"hint": "[Enter] Continue",
			},
			{
				"speaker": "CARTOGRAPHER CELESTE MARROW",
				"body": "Skull Cove keeps its relics under sharper eyes than Perdita. Take the Grinning Saint chart, watch the black rocks, and bring me whatever answers the riddle.",
				"hint": "[Enter] Accept the treasure chart",
			},
		],
		"local_offset": Vector3(-21.0, 0.0, 16.0),
		"gold": 425,
		"loot_item": "relic",
	},
	&"mansion_sapphire": {
		"name": "The Governor's Blue Secret",
		"island_id": "mansion_isle",
		"riddle": "The old governor watched the western sea. His stolen blue eye waits below his garden wall.",
		"local_offset": Vector3(24.0, 0.0, 11.0),
		"gold": 600,
		"loot_item": "gem_sapphire",
	},
	&"fortaleza_ledger_stone": {
		"name": "The Fortaleza Ledger Stone",
		"island_id": "fortaleza",
		"riddle": "Where the tax-man's scale sits crooked, honest weight lies buried instead.",
		"local_offset": Vector3(8.0, 0.0, -6.0),
		"gold": 350,
		"loot_item": "ledger_stone",
		"flavor": "A stone weight scored with a second set of numbers. Whoever kept this scale never intended honest tally.",
	},
	&"tidewatch_old_debt": {
		"name": "Tidewatch's Old Debt",
		"island_id": "fortaleza",
		"riddle": "Where clan and crown once traded blows, the tide keeps what neither side chose to keep.",
		"local_offset": Vector3(36.0, 0.0, 22.0),
		"gold": 300,
		"loot_item": "clan_pearl_strand",
		"flavor": "A pearl strand knotted with Tidewatch cord. Cosmetic keepsake, not coin—unless a merchant lies.",
	},
}


static func get_map(map_id: StringName) -> Dictionary:
	return MAPS.get(map_id, {})


static func get_map_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for map_id in MAPS.keys():
		ids.append(map_id)
	return ids


static func get_cartographer_pages(map_id: StringName) -> Array:
	var pages: Variant = get_map(map_id).get("cartographer_pages", [])
	return pages as Array if pages is Array else []
