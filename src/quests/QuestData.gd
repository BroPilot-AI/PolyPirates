class_name QuestData extends Resource

@export var quest_id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var objectives: Array[QuestObjective] = []
@export var reward_gold: int = 0
@export var reward_xp: int = 0
@export var reward_items: Array[String] = []
@export var required_quests: Array[String] = []
@export var faction_id: String = ""
@export var faction_rep_reward: int = 0
@export var next_quest_id: String = ""
