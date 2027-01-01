class_name MinorLandingCatalog
extends RefCounted

## The six inner-ring rocks: a cache, a wreck, or a heat hide, restocked each day.

const LANDINGS: Dictionary = {
	&"gull_rock": {"kind": &"cache", "gold": 42, "item": "sugar", "qty": 1, "offset": Vector3(4.0, 0.0, 2.0)},
	&"mercy_bar": {"kind": &"wreck", "gold": 55, "item": "timber", "qty": 2, "offset": Vector3(-3.0, 0.0, 4.0)},
	&"tinder_key": {"kind": &"hide", "gold": 0, "item": "", "qty": 0, "offset": Vector3(2.0, 0.0, -3.0)},
	&"the_anvil": {"kind": &"cache", "gold": 48, "item": "iron", "qty": 1, "offset": Vector3(-4.0, 0.0, -2.0)},
	&"saltspit": {"kind": &"hide", "gold": 0, "item": "", "qty": 0, "offset": Vector3(3.0, 0.0, 3.0)},
	&"coral_ribs": {"kind": &"wreck", "gold": 60, "item": "cloth", "qty": 1, "offset": Vector3(5.0, 0.0, -1.0)},
}


static func island_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in LANDINGS.keys():
		ids.append(StringName(key))
	return ids


static func landing(island_id: StringName) -> Dictionary:
	return (LANDINGS.get(island_id, {}) as Dictionary).duplicate(true)


static func cycle_flag(island_id: StringName) -> StringName:
	return StringName("minor_landing_cycle_%s" % String(island_id))


static func last_cycle(island_id: StringName) -> int:
	return int(GameState.story_state.get_flag(cycle_flag(island_id), -1))


static func is_ready(island_id: StringName, current_cycle: int) -> bool:
	if landing(island_id).is_empty():
		return false
	return last_cycle(island_id) < current_cycle


static func loot(island_id: StringName, current_cycle: int) -> Dictionary:
	var entry := landing(island_id)
	if entry.is_empty():
		return {"ok": false, "reason": "unknown"}
	if not is_ready(island_id, current_cycle):
		return {"ok": false, "reason": "empty"}
	var item_id := String(entry.get("item", ""))
	var qty := int(entry.get("qty", 0))
	if not item_id.is_empty() and qty > ShipStats.player_room_for(item_id):
		return {"ok": false, "reason": "hold", "qty": qty}
	GameState.story_state.set_flag(cycle_flag(island_id), current_cycle)
	var kind := StringName(entry.get("kind", &"cache"))
	if kind == &"hide":
		var drop := WantedHourCatalog.apply_rest(&"spit")
		return {"ok": true, "kind": kind, "heat": drop}
	var gold := int(entry.get("gold", 0))
	if gold > 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)
	if not item_id.is_empty() and qty > 0:
		GameState.add_item(item_id, qty)
	return {"ok": true, "kind": kind, "gold": gold, "item": item_id, "qty": qty}
