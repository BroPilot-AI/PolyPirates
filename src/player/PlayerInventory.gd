class_name PlayerInventory extends Node

@export var max_slots: int = 20

var equipment: Dictionary = {
	"weapon": "",
	"off_hand": "",
	"trinket": "",
	"hat": "",
	"coat": ""
}


func get_inventory() -> Inventory:
	return GameState.get_inventory()


func add_item(item_id: String, quantity: int = 1) -> void:
	GameState.add_item(item_id, quantity)


func remove_item(item_id: String, quantity: int = 1) -> bool:
	return GameState.remove_item(item_id, quantity)


func has_item(item_id: String) -> bool:
	return GameState.has_item(item_id)


func equip(slot: String, item_id: String) -> void:
	equipment[slot] = item_id
	Events.item_equipped.emit(slot, item_id)


func unequip(slot: String) -> void:
	equipment[slot] = ""
	Events.item_equipped.emit(slot, "")


func is_equipped(item_id: String) -> bool:
	return item_id in equipment.values()
