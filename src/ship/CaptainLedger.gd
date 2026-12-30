extends RefCounted
## A row exists only for a captain who could return. Identity and routes
## come from the prize catalogue, so old saves need only the original fate.
const KEY := &"returning_captains"
const TEMPER := {&"crimson_albatross": "Daring", &"kings_ransom": "Disciplined",
	&"mourning_star": "Elusive", &"jade_corsair": "Opportunistic", &"iron_penance": "Resolute"}
const TACTICS := {
	"Daring": {"label": "closing to pistol shot", "range": 28.0, "sail": 1.0, "astern": false, "close_below": 0.0},
	"Disciplined": {"label": "holding at long range", "range": 62.0, "sail": 0.84, "astern": false, "close_below": 0.0},
	"Elusive": {"label": "slipping astern", "range": 45.0, "sail": 0.95, "astern": true, "close_below": 0.0},
	"Opportunistic": {"label": "shadowing your wake", "range": 55.0, "sail": 0.9, "astern": true, "close_below": 0.5},
	"Resolute": {"label": "pressing the broadside", "range": 45.0, "sail": 0.9, "astern": false, "close_below": 0.0},
}
const HIT_LINES := {
	"Daring": "That one stings. I'll come close and answer it myself.",
	"Disciplined": "A fair hit. Hold the line and answer broadside for broadside.",
	"Elusive": "You found me once. You won't find me there again.",
	"Opportunistic": "Spend your powder. I only need your hull to tire before mine.",
	"Resolute": "We have taken worse. The chase goes on.",
}
const PURSUIT_LINES := {&"crimson_albatross": "Hold your course. I will close before your guns can answer.",
	&"kings_ransom": "Bring her about in formation. We chase by measured broadsides.",
	&"mourning_star": "I'll take the quiet water behind you. You won't see me coming.",
	&"jade_corsair": "Your wake is a trail I mean to follow until the prize is mine.",
	&"iron_penance": "No gap, no quarter. We will chase until one hull gives way."}


static func read(id: StringName) -> Dictionary:
	var story := GameState.story_state
	var fate := StringName(story.get_flag(PrizeCaptainOutcomes.fate_flag(id), ""))
	if fate not in [&"spared", &"ransomed"] or not TEMPER.has(id):
		return {}
	if id == &"mourning_star" and (story.get_flag(&"crew_nyx_marrow", false) or story.get_flag(&"nyx_resolution", "") in ["truth", "duel"]):
		return {}
	var rows: Dictionary = story.get_flag(KEY, {})
	if rows.has(id):
		return rows[id].duplicate(true)
	var def := LegendaryShipCatalog.get_ship(id)
	var old_rival := bool(story.get_flag(PrizeCaptainOutcomes.rival_flag(id), false))
	return {"home": String(def.patrol_islands[0]), "destination": String(def.patrol_islands[1]),
		"relation": -1 if fate == &"spared" else -2, "crew": 0 if old_rival else 3,
		"ship": "Shore leave" if old_rival else "Chartered sloop", "days": 4 if old_rival else 0,
		"activity": "Refitting" if old_rival else "Patrolling", "recent": [String(fate).capitalize()]}


static func _write(id: StringName, row: Dictionary, event := "") -> void:
	if not event.is_empty():
		row.recent.append(event)
		if row.recent.size() > 3:
			row.recent.pop_front()
	var rows: Dictionary = GameState.story_state.get_flag(KEY, {})
	rows[String(id)] = row
	GameState.story_state.set_flag(KEY, rows)


static func pursue(id: StringName, ship: String) -> void:
	var row := read(id)
	if row.is_empty():
		return
	row.ship = ship
	row.activity = "Pursuing"
	_write(id, row, "Gave chase")
	var def := LegendaryShipCatalog.get_ship(id)
	Events.toast_requested.emit(String(def.captain_name).to_upper(), PURSUIT_LINES.get(id, "%s is chasing you." % def.captain_name))


static func recover(id: StringName) -> void:
	var row := read(id)
	if row.is_empty() or row.activity != "Pursuing":
		return
	row.days = 4
	row.crew = 0
	row.ship = "Shore leave"
	row.destination = row.home
	row.activity = "Refitting"
	_write(id, row, "Lost the pursuit")


static func advance_day() -> void:
	for id in LegendaryShipCatalog.get_ship_ids():
		var row := read(id)
		if row.is_empty() or row.activity == "Pursuing":
			continue
		if row.days > 0:
			row.days -= 1
			row.crew = mini(3, row.crew + 1)
			if row.days == 0:
				row.ship = "Replacement sloop"
				row.activity = "Patrolling"
				GameState.story_state.story_flags.erase(PrizeCaptainOutcomes.rival_flag(id))
				_write(id, row, "New command")
			else:
				_write(id, row)
			continue
		if row.activity == "Seeking cargo" and MarketStallCatalog.Ledger.need(StringName(row.destination)) == row.item:
			continue
		if row.activity == "Running supplies":
			MarketStallCatalog.Ledger.change(StringName(row.destination), row.item, 3)
		var ports: Array = LegendaryShipCatalog.get_ship(id).patrol_islands
		row.destination = String(ports[1]) if row.destination == row.home else row.home
		row.activity = "Patrolling" if row.relation < 0 else "Guarding trade"
		_write(id, row)


static func shipment(port: StringName, item: String, arrived: bool) -> void:
	if arrived or MarketStallCatalog.Ledger.need(port) != item:
		return
	for id in LegendaryShipCatalog.get_ship_ids():
		var row := read(id)
		if row.is_empty() or row.activity not in ["Patrolling", "Guarding trade"]:
			continue
		row.destination = String(port)
		row.item = item
		row.activity = "Seeking cargo" if row.relation < 0 else "Running supplies"
		_write(id, row, "Lost " + item + " cargo")
		return


static func relief(port: StringName, item: String) -> void:
	for id in LegendaryShipCatalog.get_ship_ids():
		var row := read(id)
		if row.is_empty() or row.activity != "Seeking cargo" or row.destination != String(port) or row.item != item:
			continue
		row.relation += 1
		row.activity = "Running supplies"
		_write(id, row, "Helped with " + item)
		Events.toast_requested.emit(LegendaryShipCatalog.get_ship(id).captain_name, "I'll bring the next three crates. We sail in peace." if row.relation >= 0 else "I'll bring three crates. We still have a score to settle.")


static func journal() -> Array[String]:
	var lines: Array[String] = []
	for id in LegendaryShipCatalog.get_ship_ids():
		var row := read(id)
		if row.is_empty():
			continue
		var def := LegendaryShipCatalog.get_ship(id)
		lines.append("%s • %s %s • %s" % [def.captain_name, TEMPER[id], String(def.faction).capitalize(), "Rival" if row.relation < 0 else "Ally"])
		var destination: String = "your ship, " + String(TACTICS[TEMPER[id]].label) if row.activity == "Pursuing" else IslandBiomeCatalog.shown_name(StringName(row.destination))
		lines.append("%s • %d hands • %s → %s • %s" % [row.ship, row.crew, row.activity, destination, " / ".join(row.recent)])
	return lines
