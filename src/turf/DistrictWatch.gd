extends RefCounted
## Lightweight daily activity. Only a captain who answers a warning at the
## mast brings the rival crew onstage. Absence can cost income, never land.
const KEY := &"district_watch"
const WARNING := &"district_warning"
const CLOCK := &"district_day"


static func read(id: StringName) -> Dictionary:
	var rows: Dictionary = GameState.story_state.get_flag(KEY, {})
	return rows.get(String(id), {"grace": 2, "security": 60, "loyalty": 50, "prosperity": 50, "tension": 10}).duplicate()


static func write(id: StringName, row: Dictionary) -> void:
	var rows: Dictionary = GameState.story_state.get_flag(KEY, {})
	for field in ["security", "loyalty", "prosperity", "tension"]:
		row[field] = clampi(int(row[field]), 0, 100)
	rows[String(id)] = row
	GameState.story_state.set_flag(KEY, rows)


static func warning() -> StringName:
	var id := StringName(GameState.story_state.get_flag(WARNING, ""))
	return id if id != &"" and TurfLedger.holder(id) == TurfLedger.PLAYER else &""


static func result(id: StringName, won: bool) -> void:
	if id == &"" or warning() != id:
		return
	var row := read(id)
	row.security += 20 if won else -15
	row.loyalty += 10 if won else -5
	row.prosperity += 10 if won else -10
	row.tension = 10
	row.grace = 3
	write(id, row)
	GameState.story_state.story_flags.erase(WARNING)


static func day(officer: StringName) -> void:
	var story := GameState.story_state
	var today := int(story.get_flag(CLOCK, 0)) + 1
	story.set_flag(CLOCK, today)
	var current := warning()
	if current != &"":
		result(current, officer != &"")
		var place: String = TurfCatalog.DISTRICTS[current].name
		var line := "The shops closed early. Your flag still flies." if officer == &"" else "Your first captain led the watch. The market stayed open."
		Events.toast_requested.emit(place, line)
	var pick := &""
	var peak := 59
	for id in TurfLedger.held_by(TurfLedger.PLAYER):
		var row := read(id)
		var port := TurfCatalog.town_of(id)
		var short_stock := not MarketStallCatalog.Ledger.need(port).is_empty()
		row.prosperity += -3 if short_stock else signi(50 - int(row.prosperity))
		row.security += signi(60 - int(row.security))
		if row.grace > 0:
			row.grace -= 1
		else:
			row.tension += 25 if short_stock else 18
			if int(row.tension) > peak:
				peak = row.tension
				pick = id
		write(id, row)
	if pick != &"" and current == &"" and today >= int(story.get_flag(&"watch_next_day", 0)):
		story.set_flag(WARNING, String(pick))
		story.set_flag(&"watch_next_day", today + 4)
		Events.toast_requested.emit("WATCH NEEDED", "%s • E at your flag before midnight or assign a first captain. Your colors are safe." % TurfCatalog.DISTRICTS[pick].name)


static func relief(port: StringName, item: String) -> void:
	for id in TurfLedger.held_by(TurfLedger.PLAYER):
		if TurfCatalog.town_of(id) != port:
			continue
		var row := read(id)
		row.prosperity += 4
		row.loyalty += 2
		row.tension -= 5
		write(id, row)
	GameState.story_state.set_flag(StringName("relief_" + String(port)), item)


static func bonus(id: StringName) -> int:
	var row := read(id)
	return clampi(roundi((row.prosperity + row.security + row.loyalty - 160) / 15.0), -4, 4)


static func sign_text(id: StringName) -> String:
	if id == warning():
		return "Rivals gathering • Defend before midnight"
	var row := read(id)
	return "Watch %d  •  Trade %d  •  Loyalty %d" % [row.security, row.prosperity, row.loyalty]
