class_name SaveData extends Resource

## ship_port in saves from before it was written down.
const PORT_UNKNOWN := "unknown"
## drawn_weapon in saves from before it was written down.
const WEAPON_UNKNOWN := "unknown"
## Saves from 1.1 and before have no format: 0.
const FORMAT := 1

@export var format: int = 0
@export var gold: int = 0
@export var player_level: int = 1
@export var player_xp: int = 0
@export var stat_ranks: Dictionary = {}
@export var current_hp: int = 100
@export var max_hp: int = 100
@export var player_position: Vector3 = Vector3.ZERO
## Seconds of air left. Below zero in saves from before it was written down.
@export var player_breath: float = -1.0
@export var player_stamina: int = -1
@export var current_island: String = ""
@export var ship_hp: int = 500
@export var ship_position: Vector3 = Vector3.ZERO
@export var ship_heading: float = INF
@export var ship_breaches: int = 0
@export var ship_flood: float = 0.0
## Ship.get_damage_stage(); -1 in saves from before it was written down.
@export var ship_rig_damage: int = -1
@export var ship_fire: float = 0.0
@export var ship_sail: float = 0.0
## Ship.active_broadside.
@export var ship_broadside: int = 1
## Seconds until each gun is loaded, in the order of Ship.cannons.
@export var ship_reloads: Array = []
@export var player_aboard: bool = false
@export var ship_anchored: bool = false
## Ship.current_port_id: empty when she is not moored.
@export var ship_port: String = PORT_UNKNOWN
## DinghyDirector.get_save_state(); empty while it is stowed.
@export var dinghy: Dictionary = {}
## The harbour launch the captain was rowing, or empty.
@export var harbor_launch: Dictionary = {}
## CheckpointKeeper.at_sea.
@export var at_sea: bool = false
@export var commandeered_prize_id: String = ""
## Seized prizes left at anchor, not registered yet: prize id -> position.
@export var left_prizes: Dictionary = {}
## His other ships and the prizes still to be taken: id -> Ship.get_condition().
@export var other_ships: Dictionary = {}
## The levy ship with her raiders and the powder ship: World.get_story_ships().
@export var story_ships: Dictionary = {}
@export var inventory_items: Array = []
@export var equipment: Dictionary = {}
## The weapon in the captain's hand, or empty.
@export var drawn_weapon: String = WEAPON_UNKNOWN
## Rounds left in each gun he has drawn. Any other is loaded.
@export var gun_loads: Dictionary = {}
@export var active_quests: Array[String] = []
@export var completed_quests: Array[String] = []
@export var reputation: Dictionary = {}
@export var discovered_islands: Array[String] = []
## Which new game this belongs to. Empty in saves from before this was kept.
@export var voyage: String = ""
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
## SaveManager knows a cut-off file by this one: new fields go above it.
@export var complete: bool = false
