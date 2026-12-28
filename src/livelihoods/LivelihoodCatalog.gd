class_name LivelihoodCatalog
extends RefCounted

const LEVEL_THRESHOLDS: Array[int] = [0, 100, 275, 550, 900]
const RECIPES: Dictionary = {
	&"spiced_fish": {
		"name": "Spiced Dockside Fish",
		"ingredients": {"fish": 1, "island_herbs": 1},
		"result": "spiced_fish_meal",
		"quantity": 1,
		"xp": 35,
	},
	&"shark_stew": {
		"name": "Coop's Shark Stew",
		"ingredients": {"shark_meat": 1, "island_herbs": 1},
		"result": "shark_stew",
		"quantity": 2,
		"xp": 55,
	},
	&"crew_rations": {
		"name": "Preserved Crew Rations",
		"ingredients": {"raw_game_meat": 1, "wild_coconut": 1},
		"result": "food",
		"quantity": 3,
		"xp": 45,
	},
}


static func get_level_for_xp(xp: int) -> int:
	var level := 1
	for threshold in LEVEL_THRESHOLDS:
		if xp >= threshold:
			level += 1
	return clampi(level - 1, 1, LEVEL_THRESHOLDS.size())


static func get_catch_xp(item_id: String) -> int:
	var rarity := String(ItemDatabase.get_item(item_id).get("rarity", "common"))
	match rarity:
		"legendary": return 70
		"rare": return 40
		"uncommon": return 24
	return 14


static func get_recipe(recipe_id: StringName) -> Dictionary:
	return (RECIPES.get(recipe_id, {}) as Dictionary).duplicate(true)


static func can_cook(recipe_id: StringName, inventory: Inventory) -> bool:
	var recipe := get_recipe(recipe_id)
	if recipe.is_empty():
		return false
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for ingredient_id: String in ingredients:
		var required := int(ingredients[ingredient_id])
		if ingredient_id == "fish":
			if _count_type(inventory, "fish") < required:
				return false
		elif _count_item(inventory, ingredient_id) < required:
			return false
	return true


static func cook(recipe_id: StringName, inventory: Inventory) -> Dictionary:
	var recipe := get_recipe(recipe_id)
	if not can_cook(recipe_id, inventory):
		return {"success": false, "reason": "Missing ingredients"}
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for ingredient_id: String in ingredients:
		var required := int(ingredients[ingredient_id])
		if ingredient_id == "fish":
			_remove_type(inventory, "fish", required)
		else:
			_remove_item(inventory, ingredient_id, required)
	var result_id := String(recipe.get("result", "food"))
	var quantity := int(recipe.get("quantity", 1))
	_add_item(inventory, result_id, quantity)
	return {
		"success": true,
		"result": result_id,
		"quantity": quantity,
		"xp": int(recipe.get("xp", 0)),
	}


static func _count_item(inventory: Inventory, item_id: String) -> int:
	for stack: ItemStack in inventory.items:
		if stack.item_id == item_id:
			return stack.quantity
	return 0


static func _count_type(inventory: Inventory, item_type: String) -> int:
	var total := 0
	for stack: ItemStack in inventory.items:
		if String(ItemDatabase.get_item(stack.item_id).get("type", "")) == item_type:
			total += stack.quantity
	return total


static func _remove_item(inventory: Inventory, item_id: String, quantity: int) -> void:
	for index in range(inventory.items.size() - 1, -1, -1):
		var stack: ItemStack = inventory.items[index]
		if stack.item_id != item_id:
			continue
		var taken := mini(stack.quantity, quantity)
		stack.quantity -= taken
		quantity -= taken
		if stack.quantity <= 0:
			inventory.items.remove_at(index)
		if quantity <= 0:
			return


static func _remove_type(inventory: Inventory, item_type: String, quantity: int) -> void:
	for index in range(inventory.items.size() - 1, -1, -1):
		var stack: ItemStack = inventory.items[index]
		if String(ItemDatabase.get_item(stack.item_id).get("type", "")) != item_type:
			continue
		var taken := mini(stack.quantity, quantity)
		stack.quantity -= taken
		quantity -= taken
		if stack.quantity <= 0:
			inventory.items.remove_at(index)
		if quantity <= 0:
			return


static func _add_item(inventory: Inventory, item_id: String, quantity: int) -> void:
	for stack: ItemStack in inventory.items:
		if stack.item_id == item_id:
			stack.quantity += quantity
			return
	var stack := ItemStack.new()
	stack.item_id = item_id
	stack.quantity = quantity
	inventory.items.append(stack)
