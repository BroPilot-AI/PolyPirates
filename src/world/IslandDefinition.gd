class_name IslandDefinition extends Resource
@export var island_id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var island_size: float = 200.0
@export var terrain_noise_seed: int = 0
@export var terrain_noise_scale: float = 0.05
@export var terrain_height_scale: float = 15.0
@export var beach_height: float = 1.0
@export var has_port: bool = false
@export var port_ids: Array[String] = []
@export var use_building_sets: Array[String] = []
@export var building_density: float = 0.3
## Picks the layout of `use_building_sets` on islands without a port. Chosen so no building covers a quest spot.
@export var building_layout_seed: int = 0
@export var tree_density: float = 0.4
@export var rock_density: float = 0.1
@export var enemy_spawn_points: int = 5
@export var treasure_spots: int = 2
@export var faction_owner: String = "neutral"
## Minor islands ride the inner ring (IslandLayout.minor_position) and are skipped
## by systems that assume an island can support authored infrastructure — a 70 m
## rock gets no fishing dock and no reef garden.
@export var is_minor: bool = false
@export var is_tutorial_island: bool = false
@export var required_quest: String = ""
