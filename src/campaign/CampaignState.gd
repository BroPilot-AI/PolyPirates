class_name CampaignState
extends Resource

const LIVELIHOOD_LEVEL_THRESHOLDS: Array[int] = [0, 100, 275, 550, 900]

const FACTION_IDS: Array[StringName] = [
	&"navy",
	&"french",
	&"pirates",
	&"merchants",
	&"islanders",
	&"smugglers",
]

## Anglo-French rivalry: standing with one crown drags the other (Initiative 13).
const CROWN_RIVALS: Dictionary = {
	&"navy": &"french",
	&"french": &"navy",
}

@export var reputation: Dictionary = {}
@export var quest_stages: Dictionary = {}
@export var quest_objective_progress: Dictionary = {}
@export var completed_quests: Array[StringName] = []
@export var installed_ship_modules: Array[StringName] = []
@export var shipyard_unlocked: bool = false
@export var completed_lessons: Array[StringName] = []
@export var onboarding_complete: bool = false
@export var active_treasure_map: StringName = &""
@export var completed_treasures: Array[StringName] = []
@export var owned_prize_ships: Array[StringName] = []
@export var active_prize_ship: StringName = &""
@export var fleet_ship_records: Dictionary = {}
@export_range(0, 100, 1) var navy_heat: int = 0
@export var livelihood_xp: Dictionary = {}
@export var livelihood_catches: Dictionary = {}
@export var lawful_cycles: int = 0
## Initiative 12: runtime island ownership (string island_id -> string faction).
@export var island_owners: Dictionary = {}
## Player thumb on the scale: faction_id string -> int bonus/penalty.
@export var war_strength_bonus: Dictionary = {}
@export var war_ticks_completed: int = 0


func _init() -> void:
	ensure_factions()
	_ensure_fleet_record(&"starter_sloop")


func ensure_factions() -> void:
	for faction_id in FACTION_IDS:
		if not reputation.has(faction_id):
			reputation[faction_id] = 0


func ensure_island_owners(defaults: Dictionary) -> void:
	for island_id in defaults.keys():
		var key := String(island_id)
		if not island_owners.has(key):
			island_owners[key] = String(defaults[island_id])


func get_island_owner(island_id: StringName) -> StringName:
	var key := String(island_id)
	if island_owners.has(key):
		return StringName(island_owners[key])
	return &"neutral"


func set_island_owner(island_id: StringName, owner: StringName) -> void:
	island_owners[String(island_id)] = String(owner)


func add_war_strength(faction_id: StringName, amount: int) -> int:
	var key := String(faction_id)
	var next := int(war_strength_bonus.get(key, 0)) + amount
	# Soft clamp so one battle cannot permanently decide the war.
	war_strength_bonus[key] = clampi(next, -40, 40)
	return int(war_strength_bonus[key])


func get_reputation(faction_id: StringName) -> int:
	return int(reputation.get(faction_id, 0))


func modify_reputation(faction_id: StringName, amount: int, apply_crown_drag: bool = true) -> int:
	var previous := get_reputation(faction_id)
	var new_value := clampi(previous + amount, -100, 100)
	reputation[faction_id] = new_value
	var applied := new_value - previous
	# Half-weight opposite drag on the rival crown. No recursion — drag never
	# cascades into a second drag.
	if apply_crown_drag and applied != 0 and CROWN_RIVALS.has(faction_id):
		var rival: StringName = CROWN_RIVALS[faction_id]
		var drag_mag := maxi(1, absi(applied) / 2)
		var drag := -drag_mag if applied > 0 else drag_mag
		modify_reputation(rival, drag, false)
	return new_value


func get_reputation_tier(faction_id: StringName) -> StringName:
	var value := get_reputation(faction_id)
	if value >= 75:
		return &"allied"
	if value >= 30:
		return &"trusted"
	if value > -30:
		return &"neutral"
	if value > -75:
		return &"hostile"
	return &"hunted"


func add_navy_heat(amount: int) -> int:
	navy_heat = clampi(navy_heat + maxi(amount, 0), 0, 100)
	if amount > 0:
		lawful_cycles = 0
	return navy_heat


func reduce_navy_heat(amount: int) -> int:
	navy_heat = clampi(navy_heat - maxi(amount, 0), 0, 100)
	return navy_heat


func advance_lawful_cycle() -> int:
	lawful_cycles += 1
	# Heat falls slowly while the player avoids fresh reported crimes. This is
	# intentionally measured in full day/night cycles, not frame time.
	reduce_navy_heat(5)
	return navy_heat


func get_navy_heat_tier() -> StringName:
	if navy_heat >= 75:
		return &"hunted"
	if navy_heat >= 25:
		return &"wanted"
	if navy_heat > 0:
		return &"noticed"
	return &"calm"


func get_livelihood_xp(livelihood_id: StringName) -> int:
	return maxi(int(livelihood_xp.get(livelihood_id, 0)), 0)


func add_livelihood_xp(livelihood_id: StringName, amount: int) -> int:
	var total := get_livelihood_xp(livelihood_id) + maxi(amount, 0)
	livelihood_xp[livelihood_id] = total
	return get_livelihood_level(livelihood_id)


func get_livelihood_level(livelihood_id: StringName) -> int:
	var xp := get_livelihood_xp(livelihood_id)
	var level := 1
	for threshold in LIVELIHOOD_LEVEL_THRESHOLDS:
		if xp >= threshold:
			level += 1
	return clampi(level - 1, 1, LIVELIHOOD_LEVEL_THRESHOLDS.size())


func get_livelihood_bonus(livelihood_id: StringName) -> float:
	return float(get_livelihood_level(livelihood_id) - 1) * 0.08


func record_livelihood_yield(livelihood_id: StringName, item_id: String, xp: int) -> void:
	add_livelihood_xp(livelihood_id, xp)
	var key := "%s:%s" % [String(livelihood_id), item_id]
	livelihood_catches[key] = int(livelihood_catches.get(key, 0)) + 1


func get_livelihood_catch_count(item_id: String) -> int:
	var total := 0
	for key: String in livelihood_catches:
		if key.ends_with(":" + item_id):
			total += int(livelihood_catches[key])
	return total


func start_quest(quest_id: StringName, initial_stage: StringName) -> bool:
	if is_quest_active(quest_id) or is_quest_complete(quest_id):
		return false
	quest_stages[quest_id] = initial_stage
	return true


func set_quest_stage(quest_id: StringName, stage: StringName) -> bool:
	if not is_quest_active(quest_id):
		return false
	quest_stages[quest_id] = stage
	return true


func get_quest_stage(quest_id: StringName) -> StringName:
	return StringName(quest_stages.get(quest_id, &""))


func is_quest_active(quest_id: StringName) -> bool:
	return quest_stages.has(quest_id)


func is_quest_complete(quest_id: StringName) -> bool:
	return quest_id in completed_quests


func complete_quest(quest_id: StringName) -> bool:
	if not is_quest_active(quest_id):
		return false
	quest_stages.erase(quest_id)
	quest_objective_progress.erase(quest_id)
	if quest_id not in completed_quests:
		completed_quests.append(quest_id)
	return true


func set_quest_objective_progress(quest_id: StringName, objective_index: int, count: int) -> void:
	var progress: Dictionary = quest_objective_progress.get(quest_id, {})
	progress[objective_index] = maxi(count, 0)
	quest_objective_progress[quest_id] = progress


func get_quest_objective_progress(quest_id: StringName, objective_index: int) -> int:
	var progress: Dictionary = quest_objective_progress.get(quest_id, {})
	return int(progress.get(objective_index, 0))


func clear_quest_progress(quest_id: StringName) -> void:
	quest_objective_progress.erase(quest_id)


func unlock_shipyard() -> void:
	shipyard_unlocked = true


func install_ship_module(module_id: StringName) -> bool:
	if module_id in installed_ship_modules:
		return false
	installed_ship_modules.append(module_id)
	install_fleet_ship_module(&"starter_sloop", module_id)
	return true


func mark_lesson(lesson_id: StringName) -> bool:
	if lesson_id in completed_lessons:
		return false
	completed_lessons.append(lesson_id)
	return true


func is_lesson_done(lesson_id: StringName) -> bool:
	return lesson_id in completed_lessons


func mark_onboarding_complete() -> void:
	onboarding_complete = true


func start_treasure_map(map_id: StringName) -> bool:
	if map_id == &"" or active_treasure_map != &"" or map_id in completed_treasures:
		return false
	active_treasure_map = map_id
	return true


func complete_treasure_map(map_id: StringName) -> bool:
	if map_id == &"" or active_treasure_map != map_id or map_id in completed_treasures:
		return false
	active_treasure_map = &""
	completed_treasures.append(map_id)
	return true


func is_treasure_complete(map_id: StringName) -> bool:
	return map_id in completed_treasures


func claim_prize_ship(prize_id: StringName) -> bool:
	if prize_id == &"" or prize_id in owned_prize_ships:
		return false
	owned_prize_ships.append(prize_id)
	_ensure_fleet_record(prize_id)
	active_prize_ship = prize_id
	return true


func owns_prize_ship(prize_id: StringName) -> bool:
	return prize_id in owned_prize_ships


func set_active_prize_ship(prize_id: StringName) -> bool:
	if not owns_prize_ship(prize_id):
		return false
	active_prize_ship = prize_id
	return true


func get_owned_fleet_ship_ids() -> Array[StringName]:
	var result: Array[StringName] = [&"starter_sloop"]
	result.append_array(owned_prize_ships)
	return result


func set_active_fleet_ship(ship_id: StringName) -> bool:
	if ship_id == &"starter_sloop":
		active_prize_ship = &""
		return true
	return set_active_prize_ship(ship_id)


func get_fleet_ship_record(ship_id: StringName) -> Dictionary:
	if not _is_owned_fleet_id(ship_id):
		return {}
	_ensure_fleet_record(ship_id)
	return (fleet_ship_records[ship_id] as Dictionary).duplicate(true)


func rename_fleet_ship(ship_id: StringName, custom_name: String) -> bool:
	var clean_name := custom_name.strip_edges().substr(0, 28)
	if not _is_owned_fleet_id(ship_id) or clean_name.is_empty():
		return false
	_ensure_fleet_record(ship_id)
	var record := fleet_ship_records[ship_id] as Dictionary
	record["custom_name"] = clean_name
	fleet_ship_records[ship_id] = record
	return true


func set_fleet_ship_condition(ship_id: StringName, current_hp: int) -> bool:
	if not _is_owned_fleet_id(ship_id) or current_hp < 0:
		return false
	_ensure_fleet_record(ship_id)
	var record := fleet_ship_records[ship_id] as Dictionary
	record["current_hp"] = current_hp
	fleet_ship_records[ship_id] = record
	return true


func install_fleet_ship_module(ship_id: StringName, module_id: StringName) -> bool:
	if not _is_owned_fleet_id(ship_id) or module_id == &"":
		return false
	_ensure_fleet_record(ship_id)
	var record := fleet_ship_records[ship_id] as Dictionary
	var modules: Array = record.get("modules", [])
	if module_id in modules:
		return false
	modules.append(module_id)
	record["modules"] = modules
	fleet_ship_records[ship_id] = record
	return true


func remove_fleet_ship_module(ship_id: StringName, module_id: StringName) -> bool:
	if not _is_owned_fleet_id(ship_id):
		return false
	_ensure_fleet_record(ship_id)
	var record := fleet_ship_records[ship_id] as Dictionary
	var modules: Array = record.get("modules", [])
	if module_id not in modules:
		return false
	modules.erase(module_id)
	record["modules"] = modules
	fleet_ship_records[ship_id] = record
	if ship_id == &"starter_sloop":
		installed_ship_modules.erase(module_id)
	return true


func replace_fleet_ship_module(ship_id: StringName, current_id: StringName, replacement_id: StringName) -> bool:
	if not remove_fleet_ship_module(ship_id, current_id):
		return false
	if install_fleet_ship_module(ship_id, replacement_id):
		if ship_id == &"starter_sloop" and replacement_id not in installed_ship_modules:
			installed_ship_modules.append(replacement_id)
		return true
	install_fleet_ship_module(ship_id, current_id)
	if ship_id == &"starter_sloop" and current_id not in installed_ship_modules:
		installed_ship_modules.append(current_id)
	return false


func get_fleet_ship_modules(ship_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var record := get_fleet_ship_record(ship_id)
	for module_id in record.get("modules", []):
		result.append(StringName(module_id))
	return result


func _ensure_fleet_record(ship_id: StringName) -> void:
	if fleet_ship_records.has(ship_id):
		return
	fleet_ship_records[ship_id] = {
		"custom_name": "",
		"current_hp": -1,
		"modules": [],
	}


func _is_owned_fleet_id(ship_id: StringName) -> bool:
	return ship_id == &"starter_sloop" or ship_id in owned_prize_ships
