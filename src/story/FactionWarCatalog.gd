class_name FactionWarCatalog
extends RefCounted

## Pure rules for Initiative 12 faction wars — no scene tree.
## Smugglers are cut from the war (no authored holdings). Neutral islands can be
## seized; player-held islands are not flipped by the automatic tick (player forts
## still use FortCaptureDirector recapture).

const WAR_FACTIONS: Array[StringName] = [
	&"navy", &"french", &"pirates", &"merchants", &"islanders",
]

## Authored adjacency (named + minor). Only these pairs may change hands.
const ADJACENCY: Array = [
	[&"fortaleza", &"mansion_isle"],
	[&"fortaleza", &"port_royal"],
	[&"port_royal", &"tortuga"],
	[&"port_royal", &"gull_rock"],
	[&"port_royal", &"mercy_bar"],
	[&"tortuga", &"skull_cove"],
	[&"tortuga", &"tinder_key"],
	[&"mansion_isle", &"saltspit"],
	[&"mansion_isle", &"coral_ribs"],
	[&"cannibal_cay", &"isla_perdita"],
	[&"skull_cove", &"the_anvil"],
	[&"gull_rock", &"mercy_bar"],
]

const FORT_FOR_ISLAND: Dictionary = {
	&"fortaleza": &"fortaleza_citadel",
	&"skull_cove": &"skull_cove_battery",
}

const BASE_STRENGTH: Dictionary = {
	&"navy": 14,
	&"french": 13,
	&"pirates": 11,
	&"merchants": 9,
	&"islanders": 8,
}

## Minimum strength gap (attacker - defender) required to flip an island.
const FLIP_MARGIN := 6

## Major islands that field ambient owner patrols (not fort assault garrisons).
## Mansion Isle uses Kane's estate combat guards instead.
const PATROL_ISLANDS: Array[StringName] = [
	&"fortaleza", &"tortuga", &"skull_cove", &"cannibal_cay", &"saltspit", &"tinder_key",
]


static func is_war_faction(faction_id: StringName) -> bool:
	return WAR_FACTIONS.has(faction_id)


## Sea traffic pressure from who holds the archipelago right now.
static func traffic_modifier_from_owners(owners: Dictionary) -> Dictionary:
	var navy := count_holdings(owners, &"navy")
	var french := count_holdings(owners, &"french")
	var pirates := count_holdings(owners, &"pirates")
	var merchants := count_holdings(owners, &"merchants")
	return {
		"navy_cutters": clampi((navy - 2) + (1 if french >= 3 else 0), -1, 2),
		"unaffiliated_raider": clampi(pirates - 2, -1, 2),
		"merchant_brig": clampi(merchants - 1, -1, 1),
	}


## SA-style turf assets: player-held islands and forts pay gold each full day.
## Major islands pay more than minor rockholds; forts pay the real rent.
static func turf_income_for_player(owners: Dictionary, fort_owners: Dictionary, minor_ids: Array = []) -> int:
	var gold := 0
	for island_id in owners.keys():
		if StringName(owners[island_id]) != &"player":
			continue
		var key := String(island_id)
		var is_minor := false
		for mid in minor_ids:
			if String(mid) == key:
				is_minor = true
				break
		gold += 18 if is_minor else 45
	for fort_id in fort_owners.keys():
		if StringName(fort_owners[fort_id]) == &"player":
			gold += 90
	return gold


## Port markup when the island owner distrusts you (or discount when trusted).
static func port_price_multiplier_for_owner(owner: StringName) -> float:
	if owner == &"" or owner == &"neutral":
		return 1.0
	if owner == &"player":
		return 0.88
	if GameState.campaign_state == null:
		return 1.0
	if not is_war_faction(owner) and owner != &"smugglers":
		return 1.0
	var rep := GameState.campaign_state.get_reputation(owner)
	if rep >= 30:
		return 0.9
	if rep <= -30:
		return 1.22
	if rep <= -75:
		return 1.35
	return 1.0


static func default_owners_from_island_data(island_data: Resource) -> Dictionary:
	var owners := {}
	if island_data == null or not ("island_definitions" in island_data):
		return owners
	for definition in island_data.island_definitions:
		if definition == null:
			continue
		var island_id := String(definition.island_id)
		owners[island_id] = String(definition.faction_owner)
	return owners


static func get_contested_fronts(owners: Dictionary) -> Array[Dictionary]:
	var fronts: Array[Dictionary] = []
	for pair in ADJACENCY:
		if pair.size() < 2:
			continue
		var a := String(pair[0])
		var b := String(pair[1])
		var owner_a := StringName(owners.get(a, "neutral"))
		var owner_b := StringName(owners.get(b, "neutral"))
		if owner_a == owner_b:
			continue
		# Need at least one war faction on the front.
		if not is_war_faction(owner_a) and not is_war_faction(owner_b):
			continue
		if owner_a == &"player" and owner_b == &"player":
			continue
		fronts.append({
			"island_a": StringName(a),
			"island_b": StringName(b),
			"owner_a": owner_a,
			"owner_b": owner_b,
		})
	return fronts


static func count_holdings(owners: Dictionary, faction_id: StringName) -> int:
	var count := 0
	for island_id in owners.keys():
		if StringName(owners[island_id]) == faction_id:
			count += 1
	return count


static func holds_fort(faction_id: StringName, fort_owners: Dictionary) -> bool:
	for fort_id in fort_owners.keys():
		if StringName(fort_owners[fort_id]) == faction_id:
			return true
	return false


static func faction_strength(
	faction_id: StringName,
	owners: Dictionary,
	fort_owners: Dictionary,
	player_bonus: Dictionary = {}
) -> int:
	if not is_war_faction(faction_id):
		return 0
	var strength := int(BASE_STRENGTH.get(faction_id, 8))
	strength += count_holdings(owners, faction_id) * 3
	if holds_fort(faction_id, fort_owners):
		strength += 8
	strength += int(player_bonus.get(String(faction_id), 0))
	return strength


## Pure tick. Returns a result dict; never mutates inputs.
## `rng_seed` + `tick_index` pick which contested front is resolved this tick.
static func resolve_war_tick(
	owners: Dictionary,
	fort_owners: Dictionary,
	player_bonus: Dictionary,
	tick_index: int,
	rng_seed: int = 1337
) -> Dictionary:
	var fronts := get_contested_fronts(owners)
	if fronts.is_empty():
		return {"flipped": false, "reason": "no_fronts"}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rng_seed) + int(tick_index) * 9176
	var front: Dictionary = fronts[rng.randi_range(0, fronts.size() - 1)]
	var island_a: StringName = front["island_a"]
	var island_b: StringName = front["island_b"]
	var owner_a: StringName = front["owner_a"]
	var owner_b: StringName = front["owner_b"]
	var str_a := faction_strength(owner_a, owners, fort_owners, player_bonus)
	var str_b := faction_strength(owner_b, owners, fort_owners, player_bonus)
	# Neutral holdings: strength 0 so any war neighbour can seize them when ahead.
	if not is_war_faction(owner_a):
		str_a = 0
	if not is_war_faction(owner_b):
		str_b = 0
	var attacker: StringName = owner_a
	var defender: StringName = owner_b
	var target_island: StringName = island_b
	var atk_str := str_a
	var def_str := str_b
	if str_b > str_a:
		attacker = owner_b
		defender = owner_a
		target_island = island_a
		atk_str = str_b
		def_str = str_a
	# Never auto-flip player territory (player forts use their own recapture).
	if defender == &"player" or String(owners.get(String(target_island), "")) == "player":
		return {
			"flipped": false,
			"reason": "player_held",
			"front": front,
			"attacker": attacker,
			"defender": defender,
		}
	if not is_war_faction(attacker):
		return {"flipped": false, "reason": "no_attacker", "front": front}
	if atk_str < def_str + FLIP_MARGIN:
		return {
			"flipped": false,
			"reason": "stalemate",
			"front": front,
			"attacker": attacker,
			"defender": defender,
			"atk_str": atk_str,
			"def_str": def_str,
		}
	return {
		"flipped": true,
		"island_id": target_island,
		"from": defender,
		"to": attacker,
		"front": front,
		"atk_str": atk_str,
		"def_str": def_str,
	}
