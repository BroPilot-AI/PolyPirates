extends RefCounted
## Store the last four notable events for each command, including the starter.
const KEY := &"ship_journals"


static func _ship() -> String:
	var id := GameState.campaign_state.active_prize_ship
	return String(id) if id != &"" else "starter"


static func record(line: String) -> void:
	var history: Dictionary = GameState.story_state.get_flag(KEY, {})
	var entries: Array = history.get(_ship(), [])
	entries.push_front(line)
	entries.resize(mini(4, entries.size()))
	history[_ship()] = entries
	GameState.story_state.set_flag(KEY, history)


static func current() -> Array[String]:
	var id := _ship()
	var history: Dictionary = GameState.story_state.get_flag(KEY, {})
	var entries: Array = history.get(id, [])
	var lines: Array[String] = []
	if entries.is_empty():
		return lines
	var title := String(LegendaryShipCatalog.get_ship(StringName(id)).get("ship_name", "First command"))
	lines.append("SHIP'S LOG • " + title)
	for entry in entries:
		lines.append("• " + String(entry))
	return lines
