class_name TurfCatalog
extends RefCounted
## The streets gangs fight over. Only towns with real streets have any: the other
## islands are broken up by shallows, with nowhere to walk a beat.

const TOWNS: Array[StringName] = [&"port_royal", &"tortuga", &"fortaleza", &"mansion_isle"]
## Metres from the middle of a street that still count as that street.
const RADIUS := 14.0
## Gold a day from each street under the player's colours.
const INCOME := 12

## `at` is measured from the middle of the settlement; `home` is the gang that
## holds the street in a new game and wants it back after losing it.
const DISTRICTS: Dictionary = {
	&"port_royal/quays": {"name": "King's Quays", "at": Vector3(28, 0, -6), "home": &"navy"},
	&"port_royal/market": {"name": "Market Cross", "at": Vector3(4, 0, -6), "home": &"merchants"},
	&"port_royal/lanes": {"name": "Fountain Lanes", "at": Vector3(-11, 0, 8), "home": &"pirates"},
	&"tortuga/bonfire": {"name": "Bonfire Yard", "at": Vector3(-10, 0, 9), "home": &"pirates"},
	&"tortuga/harbour": {"name": "Wreckers' Landing", "at": Vector3(28, 0, -8), "home": &"pirates"},
	&"tortuga/market": {"name": "Thieves' Market", "at": Vector3(6, 0, -6), "home": &"merchants"},
	&"fortaleza/barracks": {"name": "Barracks Yard", "at": Vector3(-12, 0, 8), "home": &"navy"},
	&"fortaleza/harbour": {"name": "Citadel Landing", "at": Vector3(28, 0, -8), "home": &"navy"},
	&"fortaleza/north": {"name": "Smugglers' Road", "at": Vector3(2, 0, -24), "home": &"pirates"},
	&"mansion_isle/lawns": {"name": "Governor's Lawns", "at": Vector3(0, 0, 14), "home": &"french"},
	&"mansion_isle/landing": {"name": "Estate Landing", "at": Vector3(23, 0, -4), "home": &"french"},
	&"mansion_isle/cane": {"name": "Cane Rows", "at": Vector3(-20, 0, -4), "home": &"islanders"},
}

## What each gang is called on the street, and what its men say as you walk in.
const GANGS: Dictionary = {
	&"navy": {"name": "Crown Navy", "lines": [&"turf_navy", &"turf_navy_2", &"turf_navy_3"],
		"talk": {"line": &"turf_navy_demand", "answer": &"turf_navy_reply"}},
	&"french": {"name": "French Colonials", "lines": [&"turf_french", &"turf_french_2", &"turf_french_3"],
		"talk": {"line": &"turf_french_demand", "answer": &"turf_french_reply"}},
	&"pirates": {"name": "Free Captains", "lines": [&"turf_pirates", &"turf_pirates_2", &"turf_pirates_3"],
		"talk": {"line": &"turf_pirates_demand", "answer": &"turf_pirates_reply"}},
	&"merchants": {"name": "Merchant Compact", "lines": [&"turf_merchants", &"turf_merchants_2", &"turf_merchants_3"],
		"talk": {"line": &"turf_merchants_demand", "answer": &"turf_merchants_reply"}},
	&"islanders": {"name": "Islander Clans", "lines": [&"turf_islanders", &"turf_islanders_2", &"turf_islanders_3"],
		"talk": {"line": &"turf_islanders_demand", "answer": &"turf_islanders_reply"}},
	&"player": {"name": "Your Crew", "lines": [&"turf_player", &"turf_player_2", &"turf_player_3"],
		"talk": {"line": &"turf_player_demand", "answer": &"turf_player_reply"}},
}


const RAID_LINES: Array[StringName] = [&"raid_lines", &"raid_lines_2", &"raid_lines_3"]
const TAKEN_TALK: Array[StringName] = [&"taken_talk", &"taken_talk_2", &"taken_talk_3"]
const HELD_TALK: Array[StringName] = [&"held_talk", &"held_talk_2", &"held_talk_3"]


static func town_of(id: StringName) -> StringName:
	return StringName(String(id).get_slice("/", 0))


static func districts_on(island_id: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in DISTRICTS:
		if town_of(id) == island_id:
			found.append(id)
	return found


## Every gang with a home street in that town.
static func gangs_on(island_id: StringName) -> Array[StringName]:
	var gangs: Array[StringName] = []
	for id in districts_on(island_id):
		if DISTRICTS[id].home not in gangs:
			gangs.append(DISTRICTS[id].home)
	return gangs


## The street at `offset` from the middle of the settlement, or an empty name.
static func district_at(island_id: StringName, offset: Vector3) -> StringName:
	var best := &""
	var nearest := RADIUS
	for id in districts_on(island_id):
		var at: Vector3 = DISTRICTS[id].at
		var distance := Vector2(at.x - offset.x, at.z - offset.z).length()
		if distance <= nearest:
			nearest = distance
			best = id
	return best
