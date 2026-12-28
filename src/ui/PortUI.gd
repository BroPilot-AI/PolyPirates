class_name PortUI extends Control

@onready var trade_panel: Panel = $Panel/TradePanel
@onready var cargo_panel: Panel = $Panel/CargoPanel
@onready var buy_list: VBoxContainer = $Panel/TradePanel/BuyList
@onready var sell_list: VBoxContainer = $Panel/TradePanel/SellList
@onready var gold_label: Label = $Panel/GoldLabel
@onready var port_name_label: Label = $Panel/PortNameLabel
@onready var repair_button: Button = $Panel/Actions/Repair
@onready var restock_button: Button = $Panel/Actions/Restock

var current_port_id: String = ""


func open_port(port_id: String, port_name: String) -> void:
	current_port_id = port_id
	port_name_label.text = port_name
	_update_gold()
	_populate_buy_list()
	_populate_sell_list()
	show()


func close_port() -> void:
	hide()


func _update_gold() -> void:
	gold_label.text = "Gold: " + str(GameState.gold)


func _populate_buy_list() -> void:
	for child in buy_list.get_children():
		child.queue_free()
	var economy := PortEconomy.new()
	economy.port_id = current_port_id
	var items: Array[String] = ItemDatabase.get_items_by_type("trade")
	for item_id in items:
		var price: int = calculate_supply_price(economy.get_buy_price(item_id), _has_sallie_discount(), _has_faction_supply_discount(), _has_open_charter(), _has_merchant_monopoly(), _fort_price_mult())
		var hbox := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = ItemDatabase.get_item_name(item_id) + " (" + str(price) + "g)"
		hbox.add_child(name_label)
		var buy_btn := Button.new()
		buy_btn.text = "Buy"
		buy_btn.connect("pressed", Callable(self, "_on_buy_pressed").bind(item_id, 1))
		hbox.add_child(buy_btn)
		buy_list.add_child(hbox)


func _populate_sell_list() -> void:
	for child in sell_list.get_children():
		child.queue_free()
	var inventory: Array = GameState.get_inventory().items
	for stack in inventory:
		var item_id: String = stack.item_id
		var item_data: Dictionary = ItemDatabase.get_item(item_id)
		var value: int = item_data.get("value", 0)
		var hbox := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = ItemDatabase.get_item_name(item_id) + " x" + str(stack.quantity) + " (" + str(value) + "g)"
		hbox.add_child(name_label)
		var sell_btn := Button.new()
		sell_btn.text = "Sell"
		sell_btn.connect("pressed", Callable(self, "_on_sell_pressed").bind(item_id, 1))
		hbox.add_child(sell_btn)
		sell_list.add_child(hbox)


func _on_buy_pressed(item_id: String, quantity: int) -> void:
	if quantity > ShipStats.player_room_for(item_id):
		Events.toast_requested.emit("HOLD", ShipStats.HOLD_FULL)
		return
	var economy := PortEconomy.new()
	economy.port_id = current_port_id
	economy._init_stock()
	var price: int = economy.buy(item_id, quantity)
	price = calculate_supply_price(price, _has_sallie_discount(), _has_faction_supply_discount(), _has_open_charter(), _has_merchant_monopoly(), _fort_price_mult()) if price > 0 else price
	if price > 0 and GameState.gold >= price:
		GameState.gold -= price
		GameState.add_item(item_id, quantity)
		Events.gold_changed.emit(-price)
		_update_gold()
		_populate_sell_list()


func _on_sell_pressed(item_id: String, quantity: int) -> void:
	var economy := PortEconomy.new()
	economy.port_id = current_port_id
	economy._init_stock()
	var revenue: int = economy.sell(item_id, quantity)
	revenue = calculate_sale_revenue(revenue, _has_smuggler_manifest_market(), _has_merchant_monopoly()) if revenue > 0 else revenue
	if revenue > 0 and GameState.remove_item(item_id, quantity):
		GameState.gold += revenue
		Events.gold_changed.emit(revenue)
		_update_gold()
		_populate_buy_list()


func _on_repair_pressed() -> void:
	if not GameState.ship_ref:
		return
	var s: Ship = GameState.ship_ref as Ship
	var cost: int = preload("res://src/campaign/PortRoyalShipyard.gd").calculate_repair_cost(s.stats.max_hp - s.stats.current_hp, bool(GameState.story_state.get_flag(&"quince_repair_discount", false)))
	if GameState.gold >= cost:
		GameState.gold -= cost
		s.full_repair()
		Events.gold_changed.emit(-cost)


func _on_restock_pressed() -> void:
	var cost: int = calculate_supply_price(50, _has_sallie_discount(), _has_faction_supply_discount(), _has_open_charter(), _has_merchant_monopoly(), _fort_price_mult())
	if GameState.gold >= cost:
		GameState.gold -= cost
		Events.gold_changed.emit(-cost)
		GameState.add_item("food", 10)
		GameState.add_item("rum_drink", 5)


static func calculate_supply_price(base_price: int, has_sallie_favor: bool, has_faction_favor: bool = false, has_open_charter: bool = false, has_merchant_monopoly: bool = false, fort_price_mult: float = 1.0) -> int:
	var multiplier := 1.0
	if has_sallie_favor:
		multiplier *= 0.85
	if has_faction_favor:
		multiplier *= 0.90
	if has_open_charter:
		multiplier *= 0.90
	if has_merchant_monopoly:
		multiplier *= 1.10
	multiplier *= fort_price_mult
	return roundi(float(maxi(base_price, 0)) * multiplier)


static func calculate_sale_revenue(base_revenue: int, has_smuggler_market: bool, has_merchant_monopoly: bool = false) -> int:
	var multiplier := 1.25 if has_smuggler_market else 1.0
	if has_merchant_monopoly:
		multiplier *= 1.15
	return roundi(float(maxi(base_revenue, 0)) * multiplier)


func _has_sallie_discount() -> bool:
	return current_port_id.begins_with("port_royal") and bool(GameState.story_state.get_flag(&"sallie_supply_discount", false))


func _has_faction_supply_discount() -> bool:
	if bool(GameState.story_state.get_flag(&"merchant_insurance_access", false)):
		return true
	return (current_port_id.begins_with("tortuga") or current_port_id.begins_with("skull_cove")) \
		and bool(GameState.story_state.get_flag(&"free_captain_powder_support", false))


func _has_smuggler_manifest_market() -> bool:
	return current_port_id.begins_with("tortuga") and bool(GameState.story_state.get_flag(&"smuggler_manifest_market", false))


func _has_open_charter() -> bool:
	return bool(GameState.story_state.get_flag(&"merchant_open_charter", false))


func _has_merchant_monopoly() -> bool:
	return bool(GameState.story_state.get_flag(&"merchant_monopoly", false))


func _fort_price_mult() -> float:
	var mult := 1.0
	var island := _port_island_id()
	var FortCatalog = load("res://src/story/FortCaptureCatalog.gd")
	if FortCatalog != null and island in [&"fortaleza", &"skull_cove"]:
		mult = float(FortCatalog.port_price_modifier(island))
	# Initiative 12: live island ownership prices the market by reputation with the owner.
	var WarCatalog = load("res://src/story/FactionWarCatalog.gd")
	if WarCatalog != null and island != &"" and GameState.campaign_state != null:
		var owner: StringName = GameState.campaign_state.get_island_owner(island)
		if owner != &"" and owner != &"neutral":
			mult *= float(WarCatalog.port_price_multiplier_for_owner(owner))
	return mult


func _port_island_id() -> StringName:
	var pid := String(current_port_id)
	for key in ["port_royal", "fortaleza", "tortuga", "skull_cove", "mansion_isle", "cannibal_cay", "isla_perdita"]:
		if pid.begins_with(key) or pid.contains(key):
			return StringName(key)
	return &""


func _on_depart_pressed() -> void:
	close_port()
	Events.left_port.emit()
