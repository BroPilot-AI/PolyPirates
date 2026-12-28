class_name PirateHavenCatalog
extends RefCounted

## Pure rules for Skull Cove haven claim, growth unlocks, and fleet dispatch.

const HAVEN_FLAG := &"haven_claimed"
const REPAIR_WORKSHOP := &"repair_workshop"
const BELL_TOWER := &"bell_tower"
const BELL_DISPATCH_MULTIPLIER := 0.75
const STRUCTURES: Dictionary = {
	&"pier": {"name": "Claim Pier", "requires": &"claim", "deed": &""},
	&"campfire": {"name": "Campfire", "requires": &"claim", "deed": &""},
	&"flag": {"name": "Haven Flag", "requires": &"claim", "deed": &""},
	&"second_berth": {"name": "Second Berth", "requires": &"prize", "deed": &"owned_prize"},
	&"cookfire": {"name": "Cook's Fire", "requires": &"specialist", "deed": &"crew_coop_barrett"},
	&"fence_stall": {"name": "Fence Stall", "requires": &"specialist", "deed": &"crew_nell_finch"},
	&"rumor_board": {"name": "Rumor Board", "requires": &"specialist", "deed": &"crew_nyx_marrow"},
	&"battery": {"name": "Defense Battery", "requires": &"verdict", "deed": &"faction_verdict"},
	&"repair_workshop": {"name": "Repair Workshop", "requires": &"workbench", "deed": &"the_widows_keel"},
	&"bell_tower": {"name": "Bell Tower", "requires": &"workbench", "deed": &"the_bell_below"},
}

const DISPATCH_ROUTES: Array[Dictionary] = [
	{"id": &"trade_lane", "title": "Trade Run", "kind": &"trade", "hours": 1.0, "danger": 0.25, "gold_min": 40, "gold_max": 90, "goods": "rum"},
	{"id": &"raid_lane", "title": "Raid Sweep", "kind": &"raid", "hours": 1.5, "danger": 0.55, "gold_min": 70, "gold_max": 160, "goods": "powder"},
	{"id": &"fish_lane", "title": "Fishing Fleet", "kind": &"fish", "hours": 0.8, "danger": 0.15, "gold_min": 25, "gold_max": 55, "goods": "fish"},
]


static func can_claim(completed_quest_count: int, pirate_rep: int, opening_complete: bool, already_claimed: bool = false) -> bool:
	## When already_claimed is passed, uses that; otherwise reads GameState.
	var claimed := already_claimed
	if not already_claimed:
		claimed = bool(GameState.story_state.get_flag(HAVEN_FLAG, false))
	if claimed:
		return false
	if not opening_complete:
		return false
	# Mid-game: enough story progress OR Free Captains standing.
	return completed_quest_count >= 5 or pirate_rep >= 25


static func is_claimed() -> bool:
	return bool(GameState.story_state.get_flag(HAVEN_FLAG, false))


static func claim() -> bool:
	if is_claimed():
		return false
	GameState.story_state.set_flag(HAVEN_FLAG, true)
	GameState.story_state.set_flag(&"haven_structure_pier", true)
	GameState.story_state.set_flag(&"haven_structure_campfire", true)
	GameState.story_state.set_flag(&"haven_structure_flag", true)
	return true


static func structure_unlocked(structure_id: StringName) -> bool:
	return bool(GameState.story_state.get_flag(StringName("haven_structure_%s" % String(structure_id)), false))


static func can_build(structure_id: StringName) -> bool:
	if not is_claimed() or structure_unlocked(structure_id):
		return false
	if structure_id == REPAIR_WORKSHOP:
		return GameState.campaign_state.is_quest_complete(&"the_widows_keel")
	if structure_id == BELL_TOWER:
		return GameState.campaign_state.is_quest_complete(&"the_bell_below")
	return false


static func mark_built(structure_id: StringName) -> bool:
	if not can_build(structure_id):
		return false
	GameState.story_state.set_flag(StringName("haven_structure_%s" % structure_id), true)
	return true


static func evaluate_unlocks() -> Array[StringName]:
	## Returns newly unlocked structure ids (also sets flags).
	var unlocked: Array[StringName] = []
	if not is_claimed():
		return unlocked
	# Prize berth: any legendary prize owned.
	if not structure_unlocked(&"second_berth") and not GameState.campaign_state.owned_prize_ships.is_empty():
		GameState.story_state.set_flag(&"haven_structure_second_berth", true)
		unlocked.append(&"second_berth")
	# Specialist stalls from named officers.
	if not structure_unlocked(&"cookfire") and bool(GameState.story_state.get_flag(&"crew_coop_barrett", false)):
		GameState.story_state.set_flag(&"haven_structure_cookfire", true)
		unlocked.append(&"cookfire")
	if not structure_unlocked(&"fence_stall") and bool(GameState.story_state.get_flag(&"crew_nell_finch", false)):
		GameState.story_state.set_flag(&"haven_structure_fence_stall", true)
		unlocked.append(&"fence_stall")
	if not structure_unlocked(&"rumor_board") and bool(GameState.story_state.get_flag(&"crew_nyx_marrow", false)):
		GameState.story_state.set_flag(&"haven_structure_rumor_board", true)
		unlocked.append(&"rumor_board")
	# Allied faction verdict: any territory or chain outcome flag.
	var verdict := bool(GameState.story_state.get_flag(&"free_captain_open_accord", false)) \
		or bool(GameState.story_state.get_flag(&"free_captain_raider_accord", false)) \
		or bool(GameState.story_state.get_flag(&"crown_protected_corridor", false)) \
		or bool(GameState.story_state.get_flag(&"merchant_open_charter", false)) \
		or Catalog_fort_held()
	if not structure_unlocked(&"battery") and verdict:
		GameState.story_state.set_flag(&"haven_structure_battery", true)
		unlocked.append(&"battery")
	return unlocked


static func Catalog_fort_held() -> bool:
	var skull := String(GameState.story_state.get_flag(&"fort_owner_skull_cove_battery", ""))
	var citadel := String(GameState.story_state.get_flag(&"fort_owner_fortaleza_citadel", ""))
	return skull == "player" or citadel == "player"


static func get_unlocked_structures() -> Array[StringName]:
	var result: Array[StringName] = []
	for structure_id in STRUCTURES.keys():
		if structure_unlocked(StringName(structure_id)):
			result.append(StringName(structure_id))
	return result


static func get_route(route_id: StringName) -> Dictionary:
	for route in DISPATCH_ROUTES:
		if route.id == route_id:
			return route.duplicate(true)
	return {}


static func get_routes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for route in DISPATCH_ROUTES:
		result.append(route.duplicate(true))
	return result


static func resolve_dispatch(route_id: StringName, ship_hp_frac: float, crew_count: int, seed_value: int) -> Dictionary:
	var route := get_route(route_id)
	if route.is_empty():
		return {"success": false, "reason": "unknown_route"}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var danger := float(route.danger)
	var skill := clampf(ship_hp_frac, 0.2, 1.0) * (1.0 + float(crew_count) * 0.08)
	var roll := rng.randf()
	var success_chance := clampf(1.0 - danger + skill * 0.25, 0.15, 0.92)
	if roll > success_chance:
		# Rare capture vs injury.
		if rng.randf() < 0.22:
			return {
				"success": false,
				"outcome": &"captured",
				"gold": 0,
				"reason": "Ship taken on the return leg — rescue lead opened.",
			}
		return {
			"success": false,
			"outcome": &"injured",
			"gold": 0,
			"reason": "Crew injured; ship limps home empty-handed.",
		}
	var gold := rng.randi_range(int(route.gold_min), int(route.gold_max))
	gold = int(round(float(gold) * skill))
	return {
		"success": true,
		"outcome": &"success",
		"gold": gold,
		"goods": String(route.goods),
		"reason": "Run complete.",
	}


static func dispatch_state_key(ship_id: StringName) -> StringName:
	return StringName("haven_dispatch_%s" % String(ship_id))


static func dispatch_time_multiplier() -> float:
	return BELL_DISPATCH_MULTIPLIER if structure_unlocked(BELL_TOWER) else 1.0
