class_name RotatingContractSystem
extends Node

const Catalog := preload("res://src/sandbox/RotatingContractCatalog.gd")

var world: WorldGame


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	if not Events.fish_caught.is_connected(_on_fish_caught): Events.fish_caught.connect(_on_fish_caught)
	if not Events.sandbox_action.is_connected(record_action): Events.sandbox_action.connect(record_action)
	if not Events.enemy_killed.is_connected(_on_enemy_killed): Events.enemy_killed.connect(_on_enemy_killed)
	if not Events.ship_sank.is_connected(_on_ship_sank): Events.ship_sank.connect(_on_ship_sank)


func get_rotation() -> Array[Dictionary]:
	var cycle := world.day_night.completed_cycles if is_instance_valid(world) and is_instance_valid(world.day_night) else 0
	return Catalog.get_rotation(cycle, 3)


func get_active_id() -> StringName:
	return StringName(GameState.story_state.get_flag(&"rotating_contract_active", ""))


func get_active_entry() -> Dictionary:
	return Catalog.get_contract(get_active_id())


func accept(contract_id: StringName) -> bool:
	if get_active_id() != &"" or Catalog.get_contract(contract_id).is_empty():
		return false
	GameState.story_state.set_flag(&"rotating_contract_active", String(contract_id))
	GameState.story_state.set_flag(&"rotating_contract_progress", 0)
	return true


func abandon() -> void:
	GameState.story_state.set_flag(&"rotating_contract_active", "")
	GameState.story_state.set_flag(&"rotating_contract_progress", 0)


func record_action(action_kind: StringName, target_id: StringName, amount: int = 1) -> bool:
	var entry := get_active_entry()
	if entry.is_empty() or amount <= 0 or StringName(entry.kind) != action_kind:
		return false
	if StringName(entry.target) != target_id and not (action_kind == &"rescue" and target_id in [&"merchant", &"neutral"]):
		return false
	var progress := mini(int(entry.amount), int(GameState.story_state.get_flag(&"rotating_contract_progress", 0)) + amount)
	GameState.story_state.set_flag(&"rotating_contract_progress", progress)
	if progress >= int(entry.amount) and action_kind != &"shipping":
		_complete_active()
	return true


## Work done so far. A cargo posting counts what he carries right now.
static func get_progress() -> int:
	var entry := Catalog.get_contract(StringName(GameState.story_state.get_flag(&"rotating_contract_active", "")))
	if entry.get("kind", &"") == &"shipping":
		return mini(int(entry.amount), _count_item(String(entry.target)))
	return int(GameState.story_state.get_flag(&"rotating_contract_progress", 0))


func can_turn_in_shipping() -> bool:
	var entry := get_active_entry()
	return entry.get("kind", &"") == &"shipping" and get_progress() >= int(entry.amount)


func try_turn_in_shipping() -> bool:
	if not can_turn_in_shipping():
		return false
	var entry := get_active_entry()
	GameState.remove_item(String(entry.target), int(entry.amount))
	_complete_active()
	return true


static func _count_item(item_id: String) -> int:
	var total := 0
	for stack: ItemStack in GameState.get_inventory().items:
		if stack.item_id == item_id:
			total += stack.quantity
	return total


func get_status_text() -> String:
	var entry := get_active_entry()
	if entry.is_empty():
		return "Three postings, new ones after midnight."
	return "%s — %d/%d • %dG" % [String(entry.title), get_progress(), int(entry.amount), int(entry.reward)]


## What the job was, and how far along it is.
func get_active_text() -> String:
	return "%s\n\n%s" % [String(get_active_entry().get("summary", "")), get_status_text()]


func _complete_active() -> void:
	var entry := get_active_entry()
	if entry.is_empty():
		return
	var reward := int(entry.reward)
	var contract_id := StringName(entry.id)
	var title := String(entry.title)
	GameState.gold += reward
	Events.gold_changed.emit(reward)
	var faction := StringName(entry.faction)
	var reputation := GameState.campaign_state.modify_reputation(faction, 5)
	Events.reputation_changed.emit(String(faction), reputation)
	var completions := int(GameState.story_state.get_flag(&"rotating_contract_completions", 0)) + 1
	GameState.story_state.set_flag(&"rotating_contract_completions", completions)
	GameState.story_state.set_flag(&"rotating_contract_last", String(entry.id))
	GameState.story_state.set_flag(&"rotating_contract_active", "")
	GameState.story_state.set_flag(&"rotating_contract_progress", 0)
	Events.contract_completed.emit(contract_id, title, reward)
	Events.toast_requested.emit("POSTING COMPLETE", "%s  •  +%dG" % [title, reward])


func _on_fish_caught(item_id: String, _display_name: String) -> void:
	record_action(&"fishing", StringName(item_id), 1)


func _on_enemy_killed(enemy: Node, _killer: Node) -> void:
	var target := StringName(enemy.get_meta("contract_target", &"outlaw")) if is_instance_valid(enemy) else &"outlaw"
	record_action(&"bounty", target, 1)


func _on_ship_sank(ship: Node) -> void:
	if not is_instance_valid(ship):
		return
	var role := StringName(ship.get_meta("traffic_role", &""))
	# Traffic ships also sink each other. Only the player's own fights count.
	if role == &"outlaw" and ship.get("provoked") == true:
		record_action(&"naval", &"outlaw_ship", 1)
