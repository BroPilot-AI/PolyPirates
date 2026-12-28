extends RefCounted
## Stored inside StoryState so old saves start at equilibrium. Only the
## five staffed markets and six staples participate. Quotes never write.
const KEY := &"staple_markets"
const SPECIALTY := {&"port_royal": "timber", &"mansion_isle": "sugar", &"tortuga": "fish", &"fortaleza": "iron", &"skull_cove": "cloth"}
const GOODS := ["timber", "cloth", "iron", "sugar", "fish", "spices"]
const LIMIT := 48


static func tracked(port: StringName, item: String) -> bool:
	return SPECIALTY.has(port) and item in GOODS


static func quote(port: StringName, item: String) -> Dictionary:
	if not tracked(port, item):
		return {}
	var all: Dictionary = GameState.story_state.get_flag(KEY, {})
	var local: Dictionary = all.get(port, {})
	var record: Dictionary = local.get(item, {})
	var target := 30 if SPECIALTY[port] == item else 20
	var count := clampi(int(record.get("stock", target)), 0, LIMIT)
	return {"stock": count, "target": target, "demand": target - count,
		"production": 4 if SPECIALTY[port] == item else 1, "consumption": 2,
		"incident": String(record.get("incident", "")), "days": int(record.get("days", 0)),
		"local_purchases": int(record.get("local_purchases", 0))}


static func factor(port: StringName, item: String, delta := 0) -> float:
	var row := quote(port, item)
	if row.is_empty():
		return 1.0
	return clampf(1.0 + (float(row.demand) - delta) * 0.012, 0.84, 1.22)


static func _save(port: StringName, item: String, row: Dictionary) -> void:
	var all: Dictionary = GameState.story_state.get_flag(KEY, {})
	var local: Dictionary = all.get(port, {})
	local[item] = {"stock": clampi(int(row.stock), 0, LIMIT), "incident": row.incident, "days": row.days,
		"local_purchases": row.local_purchases}
	all[port] = local
	GameState.story_state.set_flag(KEY, all)


static func change(port: StringName, item: String, amount: int, cause := "") -> void:
	var row := quote(port, item)
	if row.is_empty():
		return
	row.stock += amount
	if not cause.is_empty():
		row.incident = cause
		row.days = 3
		row.local_purchases = 0
	_save(port, item, row)


## Only net imports can earn gratitude. A local buyback restores the
## shelf but cannot improve crew loyalty or settle a captain's grudge.
static func trade(port: StringName, item: String, buying: bool) -> bool:
	var row := quote(port, item)
	if row.is_empty():
		return false
	var disruption: bool = row.incident in ["Brig lost", "Blockade"]
	var relief: bool = disruption and not buying and row.demand >= 6 and row.local_purchases == 0
	row.stock += -1 if buying else 1
	if disruption:
		row.local_purchases = maxi(0, row.local_purchases + (1 if buying else -1))
	if relief:
		row.incident = "Relief landed"
		row.days = 3
	_save(port, item, row)
	return relief


static func advance_day() -> void:
	for port: StringName in SPECIALTY:
		for item: String in GOODS:
			var row := quote(port, item)
			# Production and consumption settle near the target. Background
			# trade closes even a complete shortage without needing a visit.
			var drift := int(row.production) - int(row.consumption)
			var supply := int(row.stock) + drift
			row.stock = int(move_toward(supply, row.target, 3.0))
			row.days = maxi(0, int(row.days) - 1)
			if row.days == 0:
				row.incident = ""
			_save(port, item, row)


static func need(port: StringName) -> String:
	if not SPECIALTY.has(port):
		return ""
	var largest := 5
	var cargo := ""
	for item: String in GOODS:
		var row := quote(port, item)
		if row.demand > largest:
			largest = row.demand
			cargo = item
	return cargo


static func shipment(port: StringName, item: String, arrived: bool) -> void:
	if not tracked(port, item):
		return
	change(port, item, 8 if arrived else -10, "Brig arrived" if arrived else "Brig lost")
	Events.market_supply_changed.emit(port, item, arrived)
