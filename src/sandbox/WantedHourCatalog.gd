class_name WantedHourCatalog
extends RefCounted

## A wanted hour is a plan, not a meter: fence, sleep, or hide.


static func next_move() -> Dictionary:
	var heat := 0
	if GameState.campaign_state:
		heat = GameState.campaign_state.navy_heat
	if HeatLedger.heat_stars(heat) < 2:
		return {}
	if _carrying_contraband():
		return {
			"kind": &"fence",
			"objective": "FENCE AT TORTUGA",
			"status": "Back-alley stalls pay for smuggled goods. Sleep the loft after.",
		}
	if bool(GameState.story_state.get_flag(&"safehouse_tortuga", false)):
		return {
			"kind": &"loft",
			"objective": "SLEEP THE TORTUGA LOFT",
			"status": "Heat dies in pirate beds. Port Royal lofts are thinner cover.",
		}
	if bool(GameState.story_state.get_flag(&"hidden_cove_discovered", false)):
		return {
			"kind": &"cove",
			"objective": "HIDE AT THE RIVER COVE",
			"status": "Tidewatch Isle's inlet. Crown glass cannot see it.",
		}
	return {
		"kind": &"run",
		"objective": "GET OFF CROWN WATER",
		"status": "Posters are up. Steal no more until the stars fall.",
	}


static func rest_drop(kind: StringName) -> int:
	match kind:
		&"tortuga_loft":
			return 12
		&"cove", &"spit":
			return 10
		&"port_royal_loft":
			return 4
		_:
			return 0


static func apply_rest(kind: StringName) -> int:
	var drop := rest_drop(kind)
	if drop <= 0 or GameState.campaign_state == null:
		return 0
	if GameState.campaign_state.navy_heat <= 0:
		return 0
	var key := StringName("wanted_rest_ticket_%s" % String(kind))
	var ticket := int(GameState.story_state.get_flag(&"wanted_rest_ticket", 0))
	if int(GameState.story_state.get_flag(key, -1)) == ticket:
		return 0
	GameState.story_state.set_flag(key, ticket)
	GameState.campaign_state.reduce_navy_heat(drop)
	return drop


static func _carrying_contraband() -> bool:
	for stack: ItemStack in GameState.get_inventory().items:
		if String(ItemDatabase.get_item(stack.item_id).get("category", "")) == "illegal":
			return true
	return false
