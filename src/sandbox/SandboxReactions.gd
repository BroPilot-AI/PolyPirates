class_name SandboxReactions
extends RefCounted


static func get_bounty_cost(heat: int) -> int:
	return maxi(heat, 0) * 4


static func get_illegal_cargo_count(inventory: Inventory) -> int:
	var count := 0
	for stack: ItemStack in inventory.items:
		if String(ItemDatabase.get_item(stack.item_id).get("category", "")) == "illegal":
			count += stack.quantity
	return count


static func should_inspect(campaign: CampaignState, inventory: Inventory) -> bool:
	if get_illegal_cargo_count(inventory) > 0:
		return true
	return campaign.navy_heat >= 25 or campaign.get_reputation(&"navy") <= -30


static func surrender_contraband() -> Dictionary:
	var inventory := GameState.get_inventory()
	var confiscated := get_illegal_cargo_count(inventory)
	if confiscated <= 0:
		return {"success": false, "confiscated": 0}
	for index in range(inventory.items.size() - 1, -1, -1):
		var stack: ItemStack = inventory.items[index]
		if String(ItemDatabase.get_item(stack.item_id).get("category", "")) == "illegal":
			inventory.items.remove_at(index)
	GameState.campaign_state.reduce_navy_heat(10 + confiscated * 5)
	GameState.campaign_state.modify_reputation(&"navy", 4)
	GameState.story_state.adjust_morality(2, "Surrendered contraband at customs")
	return {"success": true, "confiscated": confiscated}


static func pay_bounty() -> bool:
	var cost := get_bounty_cost(GameState.campaign_state.navy_heat)
	if cost <= 0 or GameState.gold < cost:
		return false
	GameState.gold -= cost
	GameState.campaign_state.reduce_navy_heat(GameState.campaign_state.navy_heat)
	Events.gold_changed.emit(-cost)
	return true


static func get_bribe_cost(heat: int) -> int:
	return maxi(30, heat * 2)


static func bribe_customs() -> bool:
	var cost := get_bribe_cost(GameState.campaign_state.navy_heat)
	if GameState.gold < cost:
		return false
	GameState.gold -= cost
	GameState.campaign_state.reduce_navy_heat(8)
	GameState.campaign_state.modify_reputation(&"smugglers", 2)
	GameState.story_state.adjust_morality(-1, "Bribed a customs officer")
	Events.gold_changed.emit(-cost)
	return true


static func resolve_rescue(role: StringName, storm_bonus: bool = false) -> Dictionary:
	var reward := 35 if role == &"merchant" else 20
	if storm_bonus:
		reward += 40
	var faction: StringName = &"merchants" if role == &"merchant" else &"islanders"
	GameState.gold += reward
	GameState.campaign_state.modify_reputation(faction, 8 + (4 if storm_bonus else 0))
	GameState.campaign_state.reduce_navy_heat(5 + (3 if storm_bonus else 0))
	GameState.story_state.adjust_morality(6 + (2 if storm_bonus else 0), "Rescued a distressed crew" + (" in a squall" if storm_bonus else ""))
	if storm_bonus:
		GameState.story_state.set_flag(&"storm_rescues", int(GameState.story_state.get_flag(&"storm_rescues", 0)) + 1)
	Events.gold_changed.emit(reward)
	Events.sandbox_action.emit(&"rescue", role, 1)
	return {"success": true, "gold": reward, "faction": faction, "storm_bonus": storm_bonus}


static func resolve_storm_salvage() -> Dictionary:
	var gold := 55 + int(GameState.story_state.get_flag(&"storm_salvage_runs", 0)) * 5
	gold = mini(gold, 120)
	GameState.gold += gold
	GameState.add_item("timber", 1)
	GameState.campaign_state.modify_reputation(&"merchants", 3)
	GameState.story_state.set_flag(&"storm_salvage_runs", int(GameState.story_state.get_flag(&"storm_salvage_runs", 0)) + 1)
	Events.gold_changed.emit(gold)
	Events.item_collected.emit("timber", 1)
	Events.sandbox_action.emit(&"storm_salvage", &"wreck", 1)
	return {"success": true, "gold": gold, "item": "timber"}


static func resolve_mutiny(choice: StringName) -> Dictionary:
	if not bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)):
		return {"success": false, "reason": "No mutiny is pending"}
	match choice:
		&"pay":
			var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
			if arrears <= 0 or GameState.gold < arrears:
				return {"success": false, "reason": "Cannot cover arrears"}
			GameState.gold -= arrears
			GameState.story_state.set_flag(&"crew_wage_arrears", 0)
			GameState.story_state.set_flag(&"crew_mutiny_pending", false)
			Events.gold_changed.emit(-arrears)
			return {"success": true, "resolution": &"paid"}
		&"parley":
			if GameState.story_state.morality < 20:
				return {"success": false, "reason": "The crew does not trust your word"}
			GameState.story_state.set_flag(&"crew_mutiny_pending", false)
			GameState.story_state.set_flag(&"crew_mutiny_parleyed", true)
			return {"success": true, "resolution": &"parleyed"}
		&"maroon":
			var officers: Array = GameState.story_state.get_flag(&"crew_mutiny_officers", []) as Array
			if officers.is_empty():
				return {"success": false, "reason": "No ringleader identified"}
			var officer_id := StringName(officers[0])
			GameState.story_state.set_flag(StringName("crew_%s" % officer_id), false)
			GameState.story_state.set_flag(StringName("crew_%s_departed" % officer_id), true)
			GameState.story_state.set_flag(&"crew_mutiny_pending", false)
			GameState.story_state.adjust_morality(-10, "Marooned a mutiny ringleader")
			return {"success": true, "resolution": &"marooned", "officer": officer_id}
	return {"success": false, "reason": "Unknown resolution"}


static func get_public_disposition(faction_id: StringName) -> StringName:
	var reputation := GameState.campaign_state.get_reputation(faction_id)
	var morality: int = int(GameState.story_state.morality)
	if reputation >= 30:
		return &"warm" if morality >= -20 else &"wary_ally"
	if reputation <= -30:
		return &"reluctant_respect" if morality >= 25 else &"fearful_hostility"
	if morality >= 30:
		return &"hopeful"
	if morality <= -30:
		return &"afraid"
	return &"neutral"
