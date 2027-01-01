class_name MarketStallCatalog
extends RefCounted

## Physical market rows. Prices reuse PortEconomy multipliers so Sallie / charter /
## monopoly / war ownership all hit the street stalls.

const INTERACT_RANGE := 4.0
const Ledger := preload("res://src/economy/MarketLedger.gd")

## Buy/sell multipliers by port. Local sell is always below local buy so you
## cannot flip a crate at the same stall. Spreads are the reason to sail.
const BUY_MULT: Dictionary = {
	&"port_royal": {"sugar": 0.85, "timber": 0.9, "cloth": 0.9, "rum": 1.0, "spices": 1.2, "powder": 1.1, "iron": 1.05, "fish": 0.9},
	&"tortuga": {"rum": 0.75, "cloth": 0.85, "timber": 0.95, "sugar": 1.1, "powder": 1.3, "rum_smuggled": 0.7, "fish": 0.85},
	&"fortaleza": {"powder": 0.8, "iron": 0.85, "cloth": 1.2, "sugar": 1.45, "rum": 1.4, "timber": 1.25},
	&"mansion_isle": {"sugar": 0.7, "spices": 0.75, "cloth": 1.1},
	&"skull_cove": {"rum": 0.85, "timber": 0.9, "weapons_trade": 0.8, "powder": 1.25},
}
const SELL_MULT: Dictionary = {
	&"port_royal": {"sugar": 0.5, "timber": 0.55, "cloth": 0.5, "rum": 0.55, "spices": 1.1, "powder": 0.55, "iron": 0.55, "fish": 0.5},
	&"tortuga": {"rum": 0.5, "cloth": 0.5, "timber": 0.55, "sugar": 0.7, "powder": 1.2, "rum_smuggled": 0.5, "fish": 0.5},
	&"fortaleza": {"powder": 0.5, "iron": 0.55, "cloth": 0.7, "sugar": 1.2, "rum": 1.25, "timber": 1.2},
	&"mansion_isle": {"sugar": 0.45, "spices": 0.5, "cloth": 0.6},
	&"skull_cove": {"rum": 0.55, "timber": 0.55, "weapons_trade": 0.7, "powder": 1.15},
}
const PORT_NAMES: Dictionary = {
	&"port_royal": "Port Royal",
	&"tortuga": "Tortuga",
	&"fortaleza": "Fortaleza",
	&"mansion_isle": "Mansion Isle",
	&"skull_cove": "Skull Cove",
}

const STALLS: Dictionary = {
	&"port_royal": [
		{"name": "Harbor Fruit", "goods": ["sugar", "fish", "rum"]},
		{"name": "Yard Stores", "goods": ["timber", "powder", "cloth"]},
		{"name": "Spice Walk", "goods": ["spices", "rum", "iron"]},
	],
	&"tortuga": [
		{"name": "Dice Row", "goods": ["rum", "fish", "cloth"]},
		{"name": "Back Alley", "goods": ["rum_smuggled", "powder", "timber"]},
		{"name": "Covered Walk", "goods": ["sugar", "spices", "cloth"]},
	],
	&"fortaleza": [
		{"name": "Crown Stores", "goods": ["powder", "iron", "cloth"]},
	],
	&"skull_cove": [
		{"name": "Cove Fence", "goods": ["rum", "timber", "weapons_trade"]},
	],
	&"mansion_isle": [
		{"name": "Estate Cart", "goods": ["sugar", "spices", "cloth"]},
	],
}


static func island_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in STALLS.keys():
		ids.append(StringName(key))
	return ids


static func stall_count(island_id: StringName) -> int:
	var rows: Array = STALLS.get(island_id, [])
	return rows.size()


static func stall_entry(island_id: StringName, index: int) -> Dictionary:
	var rows: Array = STALLS.get(island_id, [])
	if index < 0 or index >= rows.size():
		return {}
	return (rows[index] as Dictionary).duplicate(true)


static func goods_for(island_id: StringName, index: int) -> Array[String]:
	var entry := stall_entry(island_id, index)
	var raw: Array = entry.get("goods", [])
	var goods: Array[String] = []
	for item_id in raw:
		goods.append(String(item_id))
	return goods


static func is_illegal(item_id: String) -> bool:
	return String(ItemDatabase.get_item(item_id).get("category", "")) == "illegal"


static func list_price(item_id: String, island_id: StringName) -> int:
	var data: Dictionary = ItemDatabase.get_item(item_id)
	var base := int(data.get("base_price", data.get("value", 10)))
	var flags: Dictionary = GameState.story_state.story_flags if GameState.story_state else {}
	var sallie := island_id == &"port_royal" and bool(flags.get(&"sallie_supply_discount", false))
	var faction := bool(flags.get(&"merchant_insurance_access", false)) \
		or ((island_id == &"tortuga" or island_id == &"skull_cove") \
			and bool(flags.get(&"free_captain_powder_support", false)))
	var charter := bool(flags.get(&"merchant_open_charter", false))
	var monopoly := bool(flags.get(&"merchant_compact_monopoly", false)) \
		or bool(flags.get(&"merchant_monopoly", false))
	var fort_mult := 1.0
	var FortCatalog = load("res://src/story/FortCaptureCatalog.gd")
	if FortCatalog != null and island_id in [&"fortaleza", &"skull_cove"]:
		fort_mult = float(FortCatalog.port_price_modifier(island_id))
	var WarCatalog = load("res://src/story/FactionWarCatalog.gd")
	if WarCatalog != null and GameState.campaign_state != null:
		var owner: StringName = GameState.campaign_state.get_island_owner(island_id)
		if owner != &"" and owner != &"neutral":
			fort_mult *= float(WarCatalog.port_price_multiplier_for_owner(owner))
	var port := PortEconomy.calculate_supply_price(base, sallie, faction, charter, monopoly, fort_mult)
	var price := roundi(float(port) * _mult(BUY_MULT, island_id, item_id, 1.0))
	# Favours stack, so without a floor a port could buy goods back for more than it asked.
	price = roundi(price * Ledger.factor(island_id, item_id))
	# Cover the next bid, after one unit leaves the stall.
	return maxi(price, sell_price(item_id, island_id, -1) + 1)


static func sell_price(item_id: String, island_id: StringName, stock_delta := 0) -> int:
	var data: Dictionary = ItemDatabase.get_item(item_id)
	var base := int(data.get("base_price", data.get("value", 10)))
	var flags: Dictionary = GameState.story_state.story_flags if GameState.story_state else {}
	var smuggler := bool(flags.get(&"smuggler_manifest_market", false))
	var monopoly := bool(flags.get(&"merchant_compact_monopoly", false)) \
		or bool(flags.get(&"merchant_monopoly", false))
	var revenue := PortEconomy.calculate_sale_revenue(
		maxi(int(float(base) * _mult(SELL_MULT, island_id, item_id, 0.6)), 1),
		smuggler,
		monopoly,
	)
	if is_illegal(item_id) and _is_fence_port(island_id):
		revenue = maxi(roundi(float(revenue) * 1.1), revenue + 1)
	return maxi(roundi(revenue * Ledger.factor(island_id, item_id, stock_delta)), 1)


static func _mult(table: Dictionary, island_id: StringName, item_id: String, fallback: float) -> float:
	var row: Dictionary = table.get(island_id, {})
	if row.has(item_id):
		return float(row[item_id])
	return fallback


static func _is_fence_port(island_id: StringName) -> bool:
	return island_id == &"tortuga" or island_id == &"skull_cove"


static func _is_crown_port(island_id: StringName) -> bool:
	if GameState.campaign_state == null:
		return false
	var owner: StringName = GameState.campaign_state.get_island_owner(island_id)
	return owner == &"navy" or owner == &"french"


static func buy(item_id: String, island_id: StringName) -> Dictionary:
	if item_id.is_empty():
		return {"ok": false, "reason": "empty"}
	var row := Ledger.quote(island_id, item_id)
	if not row.is_empty() and row.stock < 1:
		return {"ok": false, "reason": "stock"}
	var price := list_price(item_id, island_id)
	if price <= 0 or GameState.gold < price:
		return {"ok": false, "reason": "gold", "price": price}
	if ShipStats.player_room_for(item_id) <= 0:
		return {"ok": false, "reason": "hold"}
	GameState.gold -= price
	Ledger.trade(island_id, item_id, true)
	GameState.add_item(item_id, 1)
	Events.gold_changed.emit(-price)
	if is_illegal(item_id):
		var owner := GameState.campaign_state.get_island_owner(island_id) if GameState.campaign_state else &""
		if owner == &"navy" or owner == &"french":
			HeatLedger.add_heat_with_crime(6, &"smuggling", "Bought contraband in a Crown market")
	return {"ok": true, "price": price, "item": item_id}


## Kept in the hold: something still asks for these.
const QUEST_GOODS: Array[String] = [
	"cursed_doubloon", "tidewatch_shrine_hoard", "crew_oath_page",
	"navy_signal_cannonball", "smuggler_manifest_crate",
]
const LEDGER_GOODS: Array[String] = ["relic", "gem_sapphire"]
const SALEABLE_TYPES: Array[String] = ["trade", "harvest", "treasure", "trophy"]


static func _may_sell(item_id: String) -> bool:
	if String(ItemDatabase.get_item(item_id).get("type", "")) not in SALEABLE_TYPES:
		return false
	if item_id in QUEST_GOODS:
		return false
	if item_id in LEDGER_GOODS:
		return GameState.campaign_state.is_quest_complete(&"the_ledger_of_the_lost")
	# Barrel fish stays stall cargo although one recipe takes it.
	if String(ItemDatabase.get_item(item_id).get("type", "")) == "trade":
		return true
	for recipe: Dictionary in LivelihoodCatalog.RECIPES.values():
		if (recipe.ingredients as Dictionary).has(item_id):
			return false
	return true


static func sell_one_trade_good(island_id: StringName = &"", requested := "") -> Dictionary:
	var inventory := GameState.get_inventory()
	var best_id := ""
	var best_pay := -1
	for stack: ItemStack in inventory.items:
		if (requested != "" and stack.item_id != requested) or not _may_sell(stack.item_id):
			continue
		var row := Ledger.quote(island_id, stack.item_id)
		if not row.is_empty() and row.stock >= Ledger.LIMIT:
			continue
		var pay := sell_price(stack.item_id, island_id) if island_id != &"" else _legacy_sell(stack.item_id)
		if pay > best_pay:
			best_pay = pay
			best_id = stack.item_id
	if best_id.is_empty():
		return {"ok": false, "reason": "none"}
	if not GameState.remove_item(best_id, 1):
		return {"ok": false, "reason": "none"}
	var relief := Ledger.trade(island_id, best_id, false)
	GameState.gold += best_pay
	Events.gold_changed.emit(best_pay)
	if relief:
		Events.relief_delivered.emit(island_id, best_id)
	if is_illegal(best_id) and _is_crown_port(island_id):
		HeatLedger.add_heat_with_crime(8, &"smuggling", "Fenced contraband in a Crown market")
	return {"ok": true, "item": best_id, "gold": best_pay}


static func _legacy_sell(item_id: String) -> int:
	var data: Dictionary = ItemDatabase.get_item(item_id)
	var base := int(data.get("base_price", data.get("value", 1)))
	return PortEconomy.calculate_sale_revenue(
		maxi(int(float(base) * 0.6), 1),
		bool(GameState.story_state.get_flag(&"smuggler_manifest_market", false)),
		bool(GameState.story_state.get_flag(&"merchant_monopoly", false)),
	)


static func best_held_route() -> Dictionary:
	var best: Dictionary = {}
	var best_profit := 0
	for stack: ItemStack in GameState.get_inventory().items:
		var data: Dictionary = ItemDatabase.get_item(stack.item_id)
		if String(data.get("type", "")) != "trade":
			continue
		var route := _best_sell_port(stack.item_id)
		if int(route.get("profit", 0)) > best_profit:
			best_profit = int(route.profit)
			best = route
	return best


static func _best_sell_port(item_id: String) -> Dictionary:
	var cheapest_buy := 9999
	var dearest_sell := 0
	var from_id := &""
	var to_id := &""
	for island_id in island_ids():
		var buy := list_price(item_id, island_id)
		var sell := sell_price(item_id, island_id)
		if buy < cheapest_buy:
			cheapest_buy = buy
			from_id = island_id
		if sell > dearest_sell:
			dearest_sell = sell
			to_id = island_id
	return {
		"item": item_id,
		"from": from_id,
		"to": to_id,
		"buy": cheapest_buy,
		"sell": dearest_sell,
		"profit": dearest_sell - cheapest_buy,
	}


static func sail_objective() -> Dictionary:
	var held := best_held_route()
	if not held.is_empty() and int(held.get("profit", 0)) > 0:
		var item_name := ItemDatabase.get_item_name(String(held.item)).to_upper()
		var dest := String(PORT_NAMES.get(held.to, held.to)).to_upper()
		return {
			"objective": "SAIL TO %s — %s PAYS %dG" % [dest, item_name, int(held.sell)],
			"status": "Bought cheaper elsewhere. Sell the crate at the dear counter.",
		}
	if GameState.gold < 20:
		return {}
	var theory := _best_sell_port("sugar")
	if int(theory.get("profit", 0)) < 3:
		return {}
	return {
		"objective": "BUY SUGAR IN %s" % String(PORT_NAMES.get(theory.from, theory.from)).to_upper(),
		"status": "%s pays %dG a crate." % [String(PORT_NAMES.get(theory.to, theory.to)), int(theory.sell)],
	}


static func local_tip(island_id: StringName) -> String:
	var wanted := Ledger.need(island_id)
	if wanted != "":
		var row := Ledger.quote(island_id, wanted)
		return "%s  •  Bring %s here for %dG each." % [row.incident if row.days > 0 else "Low stock", wanted, sell_price(wanted, island_id)]
	var held := best_held_route()
	if not held.is_empty() and StringName(held.get("to", &"")) == island_id:
		return "%s is dear here. Sell it." % ItemDatabase.get_item_name(String(held.item))
	if island_id == &"fortaleza":
		return "Sugar and rum fetch Crown prices. Powder is cheap in the magazine."
	if island_id == &"tortuga":
		return "Rum leaves cheap. Powder arriving from the fort pays."
	if island_id == &"mansion_isle":
		return "Cane and spice are plantation cheap. Don't sell them back to Kane."
	return "Buy cheap here only if another island pays more."

