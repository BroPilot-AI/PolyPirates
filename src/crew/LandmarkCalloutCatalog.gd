class_name LandmarkCalloutCatalog
extends RefCounted

## Pure lookout and state callout lines. Selection is unit-testable without a world.

const ISLAND_LINES: Dictionary = {
	&"port_royal": "Lookout: Port Royal on the bow — brick, brass, and unpaid debts.",
	&"tortuga": "Lookout: Tortuga's roofs. Dice and bad poetry ahead.",
	&"fortaleza": "Lookout: Fortaleza's walls. Crown guns sleep light.",
	&"skull_cove": "Lookout: Skull Cove — no port dues, no questions, no mercy.",
	&"isla_perdita": "Lookout: Isla Perdita. The reef keeps its own ledger.",
	&"cannibal_cay": "Lookout: Cannibal Cay smokes green. We keep distance.",
	&"mansion_isle": "Lookout: Mansion Isle. White stone, blue coats, deep pockets.",
}

const KIND_FLAVOR: Dictionary = {
	&"sandbar": "pale water, mind the keel",
	&"rock": "black teeth in the swell",
	&"wreck_field": "wreck ribs, someone's warning",
	&"cave": "cave mouth — lanterns first",
	&"cliff": "tall stone for marks, not hulls",
	&"volcano": "smoker on the horizon",
}

const STATE_LINES: Dictionary = {
	&"anchor_down": "Bosun: Anchor's down. Hold the chain.",
	&"anchor_up": "Bosun: Anchor aweigh. Fill what canvas you trust.",
	&"breach": "Carpenter: Breach in the planks! Get the oakum!",
	&"prize": "Lookout: Prize is ours. Name her and keep the powder dry.",
	&"storm": "Lookout: Storm front rolling in — reef early or regret loud.",
}


static func island_callout(island_id: StringName, display_name: String = "") -> String:
	if ISLAND_LINES.has(island_id):
		return String(ISLAND_LINES[island_id])
	var name := display_name if not display_name.is_empty() else String(island_id).replace("_", " ").capitalize()
	return "Lookout: %s rising from the haze." % name


static func minor_site_callout(_site_id: StringName, display_name: String, kind: StringName) -> String:
	var flavor := String(KIND_FLAVOR.get(kind, "uncharted mark off the bow"))
	if display_name.is_empty():
		return "Lookout: %s." % flavor.capitalize()
	return "Lookout: %s — %s." % [display_name, flavor]


static func legendary_callout(ship_name: String) -> String:
	if ship_name.is_empty():
		return "Lookout: Named hull under strange colors!"
	return "Lookout: %s on the horizon — legendary paint, real guns." % ship_name


static func state_callout(state: StringName) -> String:
	return String(STATE_LINES.get(state, ""))


static func should_suppress(dialogue_open: bool, sea_encounter_active: bool, combat_locked: bool = false) -> bool:
	return dialogue_open or sea_encounter_active or combat_locked


static func is_in_view_range(from: Vector3, target: Vector3, range_m: float) -> bool:
	if range_m <= 0.0:
		return false
	var flat_from := Vector3(from.x, 0.0, from.z)
	var flat_to := Vector3(target.x, 0.0, target.z)
	return flat_from.distance_to(flat_to) <= range_m
