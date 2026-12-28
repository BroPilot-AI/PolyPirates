class_name SaveData extends Resource

@export var gold: int = 0
@export var player_level: int = 1
@export var player_xp: int = 0
@export var stat_ranks: Dictionary = {}
@export var current_hp: int = 100
@export var max_hp: int = 100
@export var player_position: Vector3 = Vector3.ZERO
@export var current_island: String = ""
@export var ship_hp: int = 500
@export var ship_position: Vector3 = Vector3.ZERO
@export var ship_heading: float = INF
@export var player_aboard: bool = false
@export var ship_anchored: bool = false
## DinghyDirector.get_save_state(); empty while it is stowed.
@export var dinghy: Dictionary = {}
## The harbour launch the captain was rowing, or empty.
@export var harbor_launch: Dictionary = {}
## CheckpointKeeper.at_sea.
@export var at_sea: bool = false
@export var commandeered_prize_id: String = ""
## Seized prizes left at anchor, not registered yet: prize id -> position.
@export var left_prizes: Dictionary = {}
@export var inventory_items: Array = []
@export var equipment: Dictionary = {}
@export var active_quests: Array[String] = []
@export var completed_quests: Array[String] = []
@export var reputation: Dictionary = {}
@export var discovered_islands: Array[String] = []
@export var world_time: float = 0.0
@export var morality: int = 0
@export var unlocked_memories: Array[String] = []
@export var story_flags: Dictionary = {}
@export var campaign_reputation: Dictionary = {}
@export var campaign_quest_stages: Dictionary = {}
@export var campaign_quest_objective_progress: Dictionary = {}
@export var campaign_completed_quests: Array[String] = []
@export var installed_ship_modules: Array[String] = []
@export var shipyard_unlocked: bool = false
@export var completed_lessons: Array[String] = []
@export var onboarding_complete: bool = false
@export var active_treasure_map: String = ""
@export var completed_treasures: Array[String] = []
@export var owned_prize_ships: Array[String] = []
@export var active_prize_ship: String = ""
@export var fleet_ship_records: Dictionary = {}
@export var navy_heat: int = 0
@export var livelihood_xp: Dictionary = {}
@export var livelihood_catches: Dictionary = {}
@export var lawful_cycles: int = 0
@export var island_owners: Dictionary = {}
@export var war_strength_bonus: Dictionary = {}
@export var war_ticks_completed: int = 0
@export var timestamp: String = ""
@export var reason: String = ""
