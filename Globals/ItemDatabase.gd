extends Node

var _items: Dictionary = {}


func _ready() -> void:
	_register_items()


func _register_items() -> void:
	_register_weapons()
	_register_trade_goods()
	_register_fish()
	_register_treasure()
	_register_consumables()
	_register_fishing_gear()
	_register_quest_items()


func _register_weapons() -> void:
	_register("cutlass_01", {"name": "Standard Cutlass", "type": "weapon", "category": "melee", "damage": 10, "speed": 1.0, "value": 50})
	_register("cutlass_02", {"name": "Fine Cutlass", "type": "weapon", "category": "melee", "damage": 15, "speed": 1.1, "value": 150})
	_register("sabre_01", {"name": "Cavalry Sabre", "type": "weapon", "category": "melee", "damage": 12, "speed": 1.2, "value": 100})
	_register("rapier_01", {"name": "Rapier", "type": "weapon", "category": "melee", "damage": 8, "speed": 1.5, "value": 120})
	_register("dagger_01", {"name": "Dagger", "type": "weapon", "category": "melee", "damage": 5, "speed": 1.8, "value": 30})
	_register("boarding_axe_01", {"name": "Boarding Axe", "type": "weapon", "category": "melee", "damage": 18, "speed": 0.7, "value": 80})
	_register("pistol_01", {"name": "Flintlock Pistol", "type": "weapon", "category": "ranged", "damage": 20, "range": 15.0, "reload_time": 2.0, "value": 100})
	_register("musket_01", {"name": "Musket", "type": "weapon", "category": "ranged", "damage": 35, "range": 30.0, "reload_time": 3.5, "value": 200})
	_register("blunderbuss_01", {"name": "Blunderbuss", "type": "weapon", "category": "ranged", "damage": 40, "range": 8.0, "reload_time": 3.0, "value": 180})
	_register("double_barrel_01", {"name": "Double-Barrel Pistol", "type": "weapon", "category": "ranged", "damage": 18, "range": 12.0, "reload_time": 2.5, "value": 160})
	_register("smuggler_pistol_02", {"name": "Ledger Double-Barrel", "type": "weapon", "category": "ranged", "damage": 28, "range": 16.0, "reload_time": 1.8, "value": 220})
	_register("bomb_01", {"name": "Powder Bomb", "type": "weapon", "category": "thrown", "damage": 45, "range": 12.0, "reload_time": 2.2, "value": 90, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bomb_01.tscn"})


func _register_trade_goods() -> void:
	_register("rum", {"name": "Rum", "type": "trade", "base_price": 15, "category": "luxury"})
	_register("sugar", {"name": "Sugar", "type": "trade", "base_price": 10, "category": "food"})
	_register("spices", {"name": "Spices", "type": "trade", "base_price": 25, "category": "luxury"})
	_register("cloth", {"name": "Cloth", "type": "trade", "base_price": 8, "category": "goods"})
	_register("timber", {"name": "Timber", "type": "trade", "base_price": 12, "category": "goods"})
	_register("iron", {"name": "Iron", "type": "trade", "base_price": 20, "category": "goods"})
	_register("rum_smuggled", {"name": "Smuggled Rum", "type": "trade", "base_price": 40, "category": "illegal"})
	_register("weapons_trade", {"name": "Trade Weapons", "type": "trade", "base_price": 35, "category": "illegal"})


func _register_fishing_gear() -> void:
	_register("fishing_rod_basic", {"name": "Dockside Cane Rod", "type": "fishing_gear", "category": "rod", "value": 0, "base_price": 0})
	_register("fishing_rod_ashwood", {"name": "Ashwood Shore Rod", "type": "fishing_gear", "category": "rod", "value": 85, "base_price": 85})
	_register("fishing_rod_ivory", {"name": "Ivory Deepwater Rod", "type": "fishing_gear", "category": "rod", "value": 220, "base_price": 220})
	_register("bait_scrap", {"name": "Scrap Bait", "type": "fishing_gear", "category": "bait", "value": 4, "base_price": 4})
	_register("bait_shrimp", {"name": "Live Shrimp", "type": "fishing_gear", "category": "bait", "value": 12, "base_price": 12})
	_register("bait_glow_worm", {"name": "Glow Worms", "type": "fishing_gear", "category": "bait", "value": 28, "base_price": 28})


func _register_fish() -> void:
	_register("blue_tang", {"name": "Blue Tang", "type": "fish", "base_price": 8, "category": "food", "rarity": "common"})
	_register("clownfish", {"name": "Clownfish", "type": "fish", "base_price": 10, "category": "food", "rarity": "common"})
	_register("red_snapper", {"name": "Red Snapper", "type": "fish", "base_price": 18, "category": "food"})
	_register("parrot_fish", {"name": "Parrot Fish", "type": "fish", "base_price": 22, "category": "food", "rarity": "uncommon"})
	_register("coral_grouper", {"name": "Coral Grouper", "type": "fish", "base_price": 28, "category": "food", "rarity": "uncommon"})
	_register("puffer", {"name": "Puffer", "type": "fish", "base_price": 32, "category": "food", "rarity": "uncommon"})
	_register("tuna", {"name": "Tuna", "type": "fish", "base_price": 40, "category": "food", "rarity": "uncommon"})
	_register("black_lion_fish", {"name": "Black Lion Fish", "type": "fish", "base_price": 48, "category": "food", "rarity": "rare"})
	_register("anglerfish", {"name": "Anglerfish", "type": "fish", "base_price": 55, "category": "food", "rarity": "rare"})
	_register("swordfish", {"name": "Swordfish", "type": "fish", "base_price": 75, "category": "food", "rarity": "rare"})
	_register("goblin_shark", {"name": "Goblin Shark", "type": "fish", "base_price": 110, "category": "food", "rarity": "legendary"})
	# Expanded catch-table candidates (Initiative 10) — regional hooks use rarity/tags.
	_register("moorish_idol", {"name": "Moorish Idol", "type": "fish", "base_price": 26, "category": "food", "rarity": "uncommon", "region": "colonial"})
	_register("butterfly_fish", {"name": "Butterfly Fish", "type": "fish", "base_price": 20, "category": "food", "rarity": "common", "region": "colonial"})
	_register("sunfish", {"name": "Sunfish", "type": "fish", "base_price": 95, "category": "food", "rarity": "legendary", "region": "open"})
	_register("blobfish", {"name": "Blobfish", "type": "fish", "base_price": 60, "category": "food", "rarity": "rare", "region": "deep_night"})


func _register_treasure() -> void:
	_register("gold_coins", {"name": "Gold Coins", "type": "treasure", "value": 100})
	_register("gem_ruby", {"name": "Ruby", "type": "treasure", "value": 250})
	_register("gem_emerald", {"name": "Emerald", "type": "treasure", "value": 300})
	_register("gem_sapphire", {"name": "Sapphire", "type": "treasure", "value": 350})
	_register("chalice", {"name": "Golden Chalice", "type": "treasure", "value": 500})
	_register("crown", {"name": "Pirate Crown", "type": "treasure", "value": 2000})
	_register("relic", {"name": "Ancient Relic", "type": "treasure", "value": 750})
	_register("cursed_doubloon", {"name": "Cursed Doubloon", "type": "treasure", "value": 1, "category": "cursed"})
	_register("siren_pearl", {"name": "Siren Pearl", "type": "treasure", "value": 180})
	_register("powder", {"name": "Powder", "type": "trade", "base_price": 18, "category": "goods"})
	_register("fish", {"name": "Barrel Fish", "type": "trade", "base_price": 8, "category": "food"})


func _register_consumables() -> void:
	_register("health_potion", {"name": "Health Potion", "type": "consumable", "heal": 50, "value": 25})
	_register("rum_drink", {"name": "Rum", "type": "consumable", "heal": 15, "value": 5})
	_register("food", {"name": "Ship's Rations", "type": "consumable", "value": 4})
	_register("island_herbs", {"name": "Island Herbs", "type": "harvest", "base_price": 7, "category": "ingredient"})
	_register("wild_coconut", {"name": "Wild Coconut", "type": "harvest", "base_price": 6, "category": "ingredient"})
	_register("raw_game_meat", {"name": "Raw Game Meat", "type": "harvest", "base_price": 14, "category": "ingredient"})
	_register("deer_pelt", {"name": "Deer Pelt", "type": "harvest", "base_price": 32, "category": "hunting"})
	_register("stag_pelt", {"name": "Prime Stag Pelt", "type": "harvest", "base_price": 55, "category": "hunting"})
	_register("fox_pelt", {"name": "Fox Pelt", "type": "harvest", "base_price": 44, "category": "hunting"})
	_register("wolf_pelt", {"name": "Wolf Pelt", "type": "harvest", "base_price": 62, "category": "hunting"})
	_register("cattle_hide", {"name": "Cattle Hide", "type": "harvest", "base_price": 26, "category": "hunting"})
	_register("shark_meat", {"name": "Shark Meat", "type": "harvest", "base_price": 24, "category": "ingredient"})
	_register("shark_tooth", {"name": "Shark Tooth", "type": "trophy", "base_price": 45, "category": "hunting"})
	_register("spiced_fish_meal", {"name": "Spiced Dockside Fish", "type": "consumable", "heal": 30, "value": 28, "buff": "sure_footed"})
	_register("shark_stew", {"name": "Coop's Shark Stew", "type": "consumable", "heal": 45, "value": 42, "buff": "deep_breath"})


func _register_quest_items() -> void:
	_register("treasure_map", {"name": "Treasure Map", "type": "quest"})
	_register("lost_dagger", {"name": "Lost Dagger of Tormenta", "type": "quest"})
	_register("navy_plans", {"name": "Navy Battle Plans", "type": "quest"})
	_register("crew_oath_page", {"name": "Waterlogged Crew-Oath Page", "type": "quest", "value": 0})
	_register("navy_signal_cannonball", {"name": "Coral-Encrusted Navy Signal Shot", "type": "quest", "value": 0})
	_register("smuggler_manifest_crate", {"name": "Sealed Smuggler Crate", "type": "quest", "value": 0})
	_register("kades_saltwarped_log", {"name": "Kade's Salt-Warped Log", "type": "quest", "value": 0})
	_register("tidewatch_shrine_hoard", {"name": "Stolen Tidewatch Shrine-Hoard", "type": "quest", "value": 0})
	_register("requiem_bell", {"name": "Bell of the Sable Requiem", "type": "treasure", "value": 400})
	_register("kades_cursed_cutlass", {"name": "Kade's Cursed Cutlass", "type": "weapon", "category": "melee", "damage": 24, "speed": 1.05, "value": 900})
	_register("ledger_cursed_scrip", {"name": "Ledger Cursed Scrip", "type": "treasure", "value": 250})


func _register(id: String, data: Dictionary) -> void:
	_items[id] = data


func get_item(id: String) -> Dictionary:
	if _items.has(id):
		return _items[id].duplicate()
	return {}


func get_item_name(id: String) -> String:
	return _items.get(id, {}).get("name", "Unknown")


func get_item_icon(id: String) -> Texture2D:
	var path := "res://Assets/icons/inventory/%s.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func get_item_value(id: String) -> int:
	return _items.get(id, {}).get("value", 0)


func get_all_items() -> Array[String]:
	var ids: Array[String] = []
	for key in _items:
		ids.append(key)
	return ids


func get_items_by_type(type: String) -> Array[String]:
	var ids: Array[String] = []
	for key in _items:
		if _items[key].get("type") == type:
			ids.append(key)
	return ids
