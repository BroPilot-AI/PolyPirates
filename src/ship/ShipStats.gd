class_name ShipStats
extends Node

signal hp_changed(new_hp: int, max_hp: int)
signal ship_sinking

## Only what the captain chooses to load is held to the limit.
const CARGO_TYPES: Array[String] = ["trade", "harvest"]
const BASE_CARGO_CAPACITY := 100
const HOLD_FULL := "The hold is full."
const NO_LIMIT := 1 << 30

@export var max_hp: int = 500
@export var current_hp: int = 500
@export var armor: int = 0
@export var cargo_capacity: int = BASE_CARGO_CAPACITY
@export var cannon_count: int = 4
@export var cannon_damage: int = 30

var upgrades: Dictionary = {"hull": 0, "sails": 0, "cannons": 0, "special": ""}


func take_damage(amount: int, attacker: Node = null) -> void:
	var effective_damage: int = maxi(amount - armor, 0)
	current_hp = maxi(current_hp - effective_damage, 0)
	Events.ship_damaged.emit(effective_damage, attacker, get_parent())
	hp_changed.emit(current_hp, max_hp)
	if is_sinking():
		ship_sinking.emit()


func repair(amount: int) -> void:
	current_hp = mini(current_hp + amount, max_hp)
	hp_changed.emit(current_hp, max_hp)


func is_sinking() -> bool:
	return current_hp <= 0


func get_cargo_remaining() -> int:
	return maxi(cargo_capacity - count_cargo(), 0)


static func is_cargo(item_id: String) -> bool:
	return String(ItemDatabase.get_item(item_id).get("type", "")) in CARGO_TYPES


static func count_cargo() -> int:
	var total := 0
	for stack: ItemStack in GameState.get_inventory().items:
		if is_cargo(stack.item_id):
			total += stack.quantity
	return total


static func player_capacity() -> int:
	var ship: Ship = GameState.ship_ref as Ship if is_instance_valid(GameState.ship_ref) else null
	return ship.stats.cargo_capacity if ship and ship.stats else BASE_CARGO_CAPACITY


## How many more units of this item the captain may load.
static func player_room_for(item_id: String) -> int:
	return maxi(player_capacity() - count_cargo(), 0) if is_cargo(item_id) else NO_LIMIT


static func hold_label() -> String:
	return "HOLD %d / %d" % [count_cargo(), player_capacity()]


func apply_upgrade(upgrade_id: String) -> void:
	match upgrade_id:
		"hull_1":
			upgrades.hull = 1
			max_hp = 750
			armor = 5
		"hull_2":
			upgrades.hull = 2
			max_hp = 1000
			armor = 10
		"sails_1":
			upgrades.sails = 1
		"sails_2":
			upgrades.sails = 2
		"cannons_1":
			upgrades.cannons = 1
			cannon_damage = 45
			cannon_count = 6
		"cannons_2":
			upgrades.cannons = 2
			cannon_damage = 60
			cannon_count = 8
		_:
			upgrades.special = upgrade_id
