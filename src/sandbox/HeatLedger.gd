class_name HeatLedger
extends RefCounted

## Pure heat-star math and witnessed-crime ledger for wanted posters.

const MAX_ENTRIES := 12


static func heat_stars(heat: int) -> int:
	if heat <= 0:
		return 0
	if heat < 25:
		return 1
	if heat < 50:
		return 2
	if heat < 75:
		return 3
	if heat < 100:
		return 4
	return 5


static func posters_active(heat: int) -> bool:
	return heat_stars(heat) >= 2


static func get_ledger() -> Array:
	var raw = GameState.story_state.get_flag(&"heat_ledger", [])
	return (raw as Array).duplicate() if raw is Array else []


static func record_crime(kind: StringName, label: String, heat_amount: int = 0) -> void:
	if label.is_empty():
		return
	var ledger: Array = get_ledger()
	var entry := {
		"kind": String(kind),
		"label": label,
		"heat": heat_amount,
		"cycle": int(GameState.campaign_state.lawful_cycles),
	}
	ledger.append(entry)
	while ledger.size() > MAX_ENTRIES:
		ledger.remove_at(0)
	GameState.story_state.set_flag(&"heat_ledger", ledger)
	GameState.story_state.set_flag(&"heat_ledger_last", label)
	_push_world_score("crime", label)


static func add_heat_with_crime(amount: int, kind: StringName, label: String) -> int:
	var heat := GameState.campaign_state.add_navy_heat(amount)
	if amount > 0:
		record_crime(kind, label, amount)
		var ticket := int(GameState.story_state.get_flag(&"wanted_rest_ticket", 0)) + 1
		GameState.story_state.set_flag(&"wanted_rest_ticket", ticket)
	return heat


## Persist the name the street, posters, and criers should use.
static func apply_public_identity(identity: StringName) -> void:
	if identity == &"rest":
		GameState.story_state.set_flag(&"player_title", "the Castaway Captain")
	else:
		GameState.story_state.set_flag(&"player_title", "Captain Returned")
	GameState.story_state.set_flag(&"player_alias", "")


static func player_wanted_name() -> String:
	var title := String(GameState.story_state.get_flag(&"player_title", ""))
	if title.is_empty():
		match String(GameState.story_state.get_flag(&"final_identity", "")):
			"rest":
				title = "the Castaway Captain"
			"return":
				title = "Captain Returned"
	if not title.is_empty():
		return title
	var tier := GameState.story_state.get_morality_tier()
	match tier:
		&"dreaded":
			return "the Dreaded Castaway"
		&"ruthless":
			return "the Ruthless Castaway"
		&"virtuous":
			return "the Honorable Castaway"
		_:
			return "the Castaway Captain"


static func poster_body(max_crimes: int = 3) -> String:
	var name := player_wanted_name()
	var stars := heat_stars(GameState.campaign_state.navy_heat)
	var lines: Array[String] = [
		"WANTED — %s" % name.to_upper(),
		"Crown heat: %d★" % stars,
	]
	var ledger := get_ledger()
	var shown := 0
	for i in range(ledger.size() - 1, -1, -1):
		if shown >= max_crimes:
			break
		var entry: Dictionary = ledger[i]
		lines.append("• %s" % String(entry.get("label", "Unnamed offense")))
		shown += 1
	if shown == 0:
		lines.append("• General piracy and disorder")
	return "\n".join(lines)


static func push_score_event(kind: StringName, line: String) -> void:
	_push_world_score(kind, line)


static func get_score_events() -> Array:
	var raw = GameState.story_state.get_flag(&"world_score_events", [])
	return (raw as Array).duplicate() if raw is Array else []


static func _push_world_score(kind: StringName, line: String) -> void:
	if line.is_empty():
		return
	var events: Array = get_score_events()
	events.append({"kind": String(kind), "line": line})
	while events.size() > 16:
		events.remove_at(0)
	GameState.story_state.set_flag(&"world_score_events", events)
	GameState.story_state.set_flag(&"world_score_last", line)
