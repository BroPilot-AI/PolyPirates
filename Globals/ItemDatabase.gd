extends Node

const CATALOG: Registry = preload("res://src/items/catalog.tres")
var _items: Dictionary = {}


func _ready() -> void:
	# Keep inventory and shop order independent of filenames and generated UIDs.
	var entries := CATALOG.load_all_blocking().values()
	entries.sort_custom(func(a: InventoryItem, b: InventoryItem) -> bool: return a.sort_order < b.sort_order)
	for item: InventoryItem in entries:
		var stats := item.stats.duplicate()
		stats["type"] = String(item.item_type)
		_items[String(item.item_id)] = stats


func get_item(id: String) -> Dictionary:
	if _items.has(id):
		return _items[id].duplicate()
	return {}


func get_item_name(id: String) -> String:
	return _items.get(id, {}).get("name", "Unknown")


func get_item_icon(id: String) -> Texture2D:
	var path := "res://Assets/icons/inventory/%s.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func get_item_value(id: String) -> int:
	return _items.get(id, {}).get("value", 0)


func get_all_items() -> Array[String]:
	var ids: Array[String] = []
	for key in _items:
		ids.append(key)
	return ids


func get_items_by_type(type: String) -> Array[String]:
	var matches := CATALOG.filter(&"item_type", StringName(type))
	var ids: Array[String] = []
	for key in _items:
		if StringName(key) in matches:
			ids.append(key)
	return ids
