extends Node

## The captain's level. GameState.player_xp is all the XP ever earned and the level
## follows from it. Each level gives one point to spend in the captain's log.

const STATS: Dictionary = {
	&"vigor": {"name": "VIGOR", "effect": "+10 max health"},
	&"swordarm": {"name": "SWORDARM", "effect": "+10% blade damage"},
	&"marksmanship": {"name": "MARKSMANSHIP", "effect": "+10% gun damage"},
	&"seamanship": {"name": "SEAMANSHIP", "effect": "+10% cannon reload speed"},
}
const MAX_RANK := 5
const RANK_BONUS := 0.1
const VIGOR_HEALTH := 10
## Going from level N to the next takes N times this much XP.
const XP_STEP := 100

const ENEMY_XP := 15
const SHIP_SUNK_XP := 40
const TREASURE_XP := 50
const PRIZE_XP := 100
const FORT_XP := 150
## For quests whose data names no XP reward, the main story among them.
const QUEST_XP := 100


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.ship_sank.connect(_on_ship_sank)
	Events.quest_completed.connect(_on_quest_completed)
	Events.treasure_found.connect(_on_treasure_found)


static func xp_for_level(level: int) -> int:
	var steps := 0
	for step in range(1, level):
		steps += step
	return steps * XP_STEP


static func level_for_xp(xp: int) -> int:
	var level := 1
	while xp >= xp_for_level(level + 1):
		level += 1
	return level


static func add_xp(amount: int) -> void:
	GameState.player_xp += amount
	Events.xp_gained.emit(amount)
	var reached := level_for_xp(GameState.player_xp)
	while GameState.player_level < reached:
		GameState.player_level += 1
		Events.player_level_up.emit(GameState.player_level)


static func get_rank(stat: StringName) -> int:
	return int(GameState.stat_ranks.get(stat, 0))


static func get_multiplier(stat: StringName) -> float:
	return 1.0 + RANK_BONUS * get_rank(stat)


static func points_left() -> int:
	var spent := 0
	for stat: StringName in STATS:
		spent += get_rank(stat)
	return maxi(GameState.player_level - 1 - spent, 0)


static func spend_point(stat: StringName) -> bool:
	if points_left() <= 0 or get_rank(stat) >= MAX_RANK:
		return false
	GameState.stat_ranks[stat] = get_rank(stat) + 1
	var player := GameState.player_ref as Player
	if stat == &"vigor" and player != null:
		# The save keeps max_hp itself, so loading must not add this again.
		player.stats.max_hp += VIGOR_HEALTH
		if player.stats.current_hp > 0:
			player.stats.heal(VIGOR_HEALTH)
	return true


func _on_enemy_killed(_enemy: Node, killer: Node) -> void:
	if killer != null and (killer == GameState.player_ref or killer == GameState.ship_ref):
		add_xp(ENEMY_XP)


func _on_ship_sank(ship: Node) -> void:
	var traffic := ship as SeaTrafficShip
	# Ships of rival factions sink each other. Only the captain's own fights count.
	if traffic != null and traffic.provoked:
		add_xp(SHIP_SUNK_XP)


func _on_quest_completed(quest_id: String) -> void:
	var quests := get_parent().get_node_or_null("QuestManager") as QuestManager
	var quest := quests.get_quest_data(StringName(quest_id)) if quests != null else null
	add_xp(quest.reward_xp if quest != null and quest.reward_xp > 0 else QUEST_XP)


func _on_treasure_found(_map_id: StringName, _value: int) -> void:
	add_xp(TREASURE_XP)
