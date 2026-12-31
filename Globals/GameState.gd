extends Node

const STORY_STATE_SCRIPT := preload("res://src/story/StoryState.gd")
const CAMPAIGN_STATE_SCRIPT := preload("res://src/campaign/CampaignState.gd")

var player_ref: Node
var ship_ref: Node
var gold: int = 0
var reputation: Dictionary = {}
var current_island: String = ""
var active_quests: Array[String] = []
var completed_quests: Array[String] = []
var discovered_islands: Array[String] = []
var world_time: float = 0.0
## Tells the saves of one new game from those of another.
var voyage: String = ""
## Only a pause from this play session may be replaced across story checkpoints.
var has_session_pause := false
var player_level: int = 1
var player_xp: int = 0
var stat_ranks: Dictionary = {}
var story_state: StoryState = STORY_STATE_SCRIPT.new()
var campaign_state: CampaignState = CAMPAIGN_STATE_SCRIPT.new()

var _inventory: Inventory
var pending_node_save_data: SaveData


func _ready() -> void:
	var inv := Inventory.new()
	inv.items = []
	_inventory = inv


func get_inventory() -> Inventory:
	return _inventory


func set_inventory(inv: Inventory) -> void:
	_inventory = inv


func has_item(item_id: String) -> bool:
	for stack in _inventory.items:
		if stack.item_id == item_id:
			return true
	return false


func add_item(item_id: String, quantity: int = 1) -> void:
	for stack in _inventory.items:
		if stack.item_id == item_id:
			stack.quantity += quantity
			return
	var new_stack := ItemStack.new()
	new_stack.item_id = item_id
	new_stack.quantity = quantity
	_inventory.items.append(new_stack)


func remove_item(item_id: String, quantity: int = 1) -> bool:
	for i in range(_inventory.items.size()):
		if _inventory.items[i].item_id == item_id:
			_inventory.items[i].quantity -= quantity
			if _inventory.items[i].quantity <= 0:
				_inventory.items.remove_at(i)
			return true
	return false


func begin_new_game() -> void:
	gold = 0
	player_level = 1
	player_xp = 0
	stat_ranks.clear()
	current_island = ""
	active_quests.clear()
	completed_quests.clear()
	reputation.clear()
	discovered_islands.clear()
	world_time = 0.0
	voyage = "%08x" % randi()
	has_session_pause = false

	story_state = STORY_STATE_SCRIPT.new()
	campaign_state = CAMPAIGN_STATE_SCRIPT.new()
	campaign_state.ensure_factions()

	player_ref = null
	ship_ref = null
	pending_node_save_data = null

	get_inventory().items.clear()

	sync_campaign_views()


func sync_campaign_views() -> void:
	reputation = campaign_state.reputation.duplicate(true)
	active_quests.clear()
	for quest_id in campaign_state.quest_stages.keys():
		active_quests.append(String(quest_id))
	completed_quests.clear()
	for quest_id in campaign_state.completed_quests:
		completed_quests.append(String(quest_id))
