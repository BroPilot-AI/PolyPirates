class_name PortEconomy extends Node

@export var port_id: String = ""
@export var buy_price_modifiers: Dictionary = {}
@export var sell_price_modifiers: Dictionary = {}

var stock: Dictionary = {}


func _ready() -> void:
	_init_stock()


func _init_stock() -> void:
	var trade_items: Array[String] = ItemDatabase.get_items_by_type("trade")
	for item_id in trade_items:
		var item_data: Dictionary = ItemDatabase.get_item(item_id)
		if item_data.get("base_price", 0) > 0:
			stock[item_id] = randi_range(10, 50)


func get_buy_price(item_id: String) -> int:
	var item_data: Dictionary = ItemDatabase.get_item(item_id)
	var base: int = item_data.get("base_price", 10)
	var modifier: float = buy_price_modifiers.get(item_id, 1.0) as float
	var variance: int = randi_range(-2, 2)
	return maxi(int(base * modifier) + variance, 1)


func get_sell_price(item_id: String) -> int:
	var item_data: Dictionary = ItemDatabase.get_item(item_id)
	var base: int = item_data.get("base_price", 10)
	var modifier: float = sell_price_modifiers.get(item_id, 1.0) as float
	return maxi(int(base * modifier * 0.6), 1)


func buy(item_id: String, quantity: int) -> int:
	var current: int = stock.get(item_id, 0)
	if current < quantity:
		return -1
	stock[item_id] = current - quantity
	return get_buy_price(item_id) * quantity


func sell(item_id: String, quantity: int) -> int:
	var current: int = stock.get(item_id, 0)
	stock[item_id] = current + quantity
	return get_sell_price(item_id) * quantity


func restock() -> void:
	_init_stock()
