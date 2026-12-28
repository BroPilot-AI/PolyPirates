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
	&"navy": {"name": "Crown Navy", "lines": ["Keep your blade sheathed here.", "The Crown is watching you.", "Move along, sailor."],
		"talk": {"line": "Papers. Now.", "answer": "Yes, sir. Here, sir."}},
	&"french": {"name": "French Colonials", "lines": ["These streets are ours, Captain.", "Mind your manners here.", "You are a long way from your ship."],
		"talk": {"line": "The Governor's tax is due.", "answer": "Again? I paid on Monday!"}},
	&"pirates": {"name": "Free Captains", "lines": ["You're on our street now.", "Nice boots. Shame if they walked off.", "Seen you about. Keep walking."],
		"talk": {"line": "Purse. Slowly.", "answer": "Take it! Take it!"}},
	&"merchants": {"name": "Merchant Compact", "lines": ["Buying? Then keep moving.", "We pay good men to watch this street.", "No trouble near the stalls."],
		"talk": {"line": "You owe the Compact, friend.", "answer": "I'll have it by Friday!"}},
	&"islanders": {"name": "Islander Clans", "lines": ["This was ours before the flags.", "Walk softly here.", "We know your sails."],
		"talk": {"line": "You built on our ground.", "answer": "I only rent, I swear!"}},
	&"player": {"name": "Your Crew", "lines": ["All quiet, Captain.", "Street's yours, Captain.", "Nobody's tried us today."],
		"talk": {"line": "Morning. Anyone bothering you?", "answer": "Not since your captain came."}},
}


const RAID_LINES: Array[String] = ["This street's ours now!", "Cut that flag down!", "Run them into the sea!"]
const TAKEN_TALK: Array[String] = ["New flag, same trouble.", "Did you see that? They ran!", "Best learn the new names."]
const HELD_TALK: Array[String] = ["That showed them.", "They'll be back. They always are.", "Is it over? Can I come out?"]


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
