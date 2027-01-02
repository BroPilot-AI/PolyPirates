class_name LandmarkCalloutCatalog
extends RefCounted

## Pure lookout and state callout lines. Selection is unit-testable without a world.

const ISLAND_LINES: Dictionary = {
	&"port_royal": &"call_port_royal",
	&"tortuga": &"call_tortuga",
	&"fortaleza": &"call_fortaleza",
	&"skull_cove": &"call_skull_cove",
	&"isla_perdita": &"call_isla_perdita",
	&"cannibal_cay": &"call_cannibal_cay",
	&"mansion_isle": &"call_mansion_isle",
}

const KIND_FLAVOR: Dictionary = {
	&"sandbar": &"lookout_sandbar",
	&"rock": &"lookout_rock",
	&"wreck_field": &"lookout_wreck_field",
	&"cave": &"lookout_cave",
	&"cliff": &"lookout_cliff",
	&"volcano": &"lookout_volcano",
}

const STATE_LINES: Dictionary = {
	&"anchor_down": &"call_anchor_down",
	&"anchor_up": &"call_anchor_up",
	&"breach": &"call_breach",
	&"prize": &"call_prize",
	&"storm": &"call_storm",
}


static func _caption(cue: StringName) -> String:
	var entry := VoyageDialogue.line(cue)
	return "%s: %s" % [entry.character, entry.text]


static func island_callout(island_id: StringName, display_name: String = "") -> String:
	if ISLAND_LINES.has(island_id):
		return _caption(ISLAND_LINES[island_id])
	var name := display_name if not display_name.is_empty() else String(island_id).replace("_", " ").capitalize()
	return _caption(&"lookout_s_rising_from_the") % name


static func minor_site_callout(_site_id: StringName, display_name: String, kind: StringName) -> String:
	var flavor := VoyageDialogue.line(KIND_FLAVOR.get(kind, &"lookout_unknown")).text
	if display_name.is_empty():
		return _caption(&"lookout_s") % flavor.capitalize()
	return _caption(&"lookout_s_s") % [display_name, flavor]


static func legendary_callout(ship_name: String) -> String:
	if ship_name.is_empty():
		return _caption(&"lookout_named_hull_under_strange")
	return _caption(&"lookout_s_on_the_horizon") % ship_name


static func state_callout(state: StringName) -> String:
	return _caption(STATE_LINES[state]) if STATE_LINES.has(state) else ""


static func should_suppress(dialogue_open: bool, sea_encounter_active: bool, combat_locked: bool = false) -> bool:
	return dialogue_open or sea_encounter_active or combat_locked


static func is_in_view_range(from: Vector3, target: Vector3, range_m: float) -> bool:
	if range_m <= 0.0:
		return false
	var flat_from := Vector3(from.x, 0.0, from.z)
	var flat_to := Vector3(target.x, 0.0, target.z)
	return flat_from.distance_to(flat_to) <= range_m
