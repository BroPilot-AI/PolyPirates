class_name WorldGame extends Node3D

const LegendaryCatalog := preload("res://src/ship/LegendaryShipCatalog.gd")
const PrizeShipScene := preload("res://src/ship/PrizeShip.tscn")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const STARTER_DOCK_PLATFORM := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Dock_01.tscn")
const STARTER_DOCK_END := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Dock_02.tscn")
const STARTER_DOCK_STAIRS := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Dock_Stairs_01.tscn")
## Matches Ship.waterline_depth so berths, prizes and traffic all sit in the water.
const SHIP_WATERLINE_DEPTH := 2.15
## Walk surface Y for the Port Royal pier (above water, below building floors).
const PIER_DECK_WORLD_Y := 1.25
## Vertex density peaks at local Y≈5.40 on SM_Bld_Dock_01/02 planks (rails sit
## higher ~5.6–5.9). Parent origin must match that plank plane so feet and
## collision share the same surface.
const DOCK_MODULE_DECK_LOCAL_Y := 5.40
const DOCK_STAIRS_TOP_LOCAL_Y := 1.35
## Module length along the pier after 90° yaw (mesh Z ≈ 3.6–4.0).
const DOCK_MODULE_SPACING := 3.7
const LAUNCH_REACH := 42.0
const HavenDock := preload("res://src/campaign/HavenDock.gd")
const TOWN_POPULATION_SCRIPT := preload("res://src/world/TownPopulation.gd")
const SEA_TRAFFIC_SCRIPT := preload("res://src/world/SeaTrafficDirector.gd")
const WILDLIFE_DIRECTOR_SCRIPT := preload("res://src/wildlife/WildlifeDirector.gd")
const SYNTY_DRESSING_SCRIPT := preload("res://src/world/SyntySandboxDressing.gd")
const ISLAND_DISCOVERY_SCRIPT := preload("res://src/world/IslandDiscoveryDirector.gd")
const FENDER_SCENE := preload("res://Assets/models/props/dock_fender.glb")
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")
## Even the deepest hull must be able to deliver: they ground up to 90 m from the yard.
const PRIZE_DELIVERY_RANGE := 100.0
## Berths lie 20 m apart.
const BERTH_CLEARANCE := 15.0
const FLEET_ANCHORAGE := "port_royal_fleet_anchorage"
## The berths face this island: a straight first sail passes Port Royal and finds it.
const FIRST_LANDFALL := "skull_cove"
## Keeps a jump pressed as he falls from choosing an answer.
const DEATH_FOCUS_DELAY := 0.8
## Steps he can take from where he began a talk before he has left it.
const TALK_REACH := 4.0
const PRIZE_ANSWERS := [
	["1  OFFER QUARTER — spare the captain, take the helm (+Honor; may return as rival)", &"quarter"],
	["2  DRAW CUTLASS — defeat the captain and seize the ship", &"duel"],
	["3  DEMAND RANSOM — take ship and chest; captain walks free as a rival", &"ransom"],
	["4  PRESS INTO SERVICE — force the captain under your flag (no personal rival)", &"press"],
	["5  WALK THE PLANK — heavy evil; heat if witnessed; sharks may attend", &"plank"],
]

const FISHING_PROFILES: Dictionary = {
	&"harbor": [
		{"id": "blue_tang", "weight": 5.0},
		{"id": "red_snapper", "weight": 3.0},
		{"id": "tuna", "weight": 1.0},
	],
	&"reef": [
		{"id": "clownfish", "weight": 5.0},
		{"id": "parrot_fish", "weight": 3.0},
		{"id": "coral_grouper", "weight": 1.0},
	],
	&"deepwater": [
		{"id": "tuna", "weight": 5.0},
		{"id": "anglerfish", "weight": 2.0, "time_gate": &"deep_night"},
		{"id": "swordfish", "weight": 1.0, "time_gate": &"day"},
	],
	&"dangerous": [
		{"id": "puffer", "weight": 5.0},
		{"id": "black_lion_fish", "weight": 2.0, "weather_gate": &"storm_only"},
		{"id": "goblin_shark", "weight": 0.5, "time_gate": &"deep_night"},
	],
}

@export var ocean_scene: PackedScene
@export var island_data: IslandData
@export var player_scene: PackedScene
@export var ship_scene: PackedScene
@export var enemy_scene: PackedScene
@export var melee_enemy_scene: PackedScene
@export var fish_school_scene: PackedScene
@export var shark_encounter_scene: PackedScene
@export var underwater_habitat_scene: PackedScene
@export var fishing_activity_scene: PackedScene
@export var starting_island: String = "port_royal"
@export var boarding_distance: float = 15.0
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var story_director: Node = get_node_or_null("StoryDirector")
@onready var campaign_director: Node = get_node_or_null("CampaignDirector")
@onready var mentor_director: Node = get_node_or_null("MentorDirector")
@onready var treasure_director: Node = get_node_or_null("TreasureDirector")
@onready var memory_quest_director: Node = get_node_or_null("MemoryQuestDirector")
@onready var kings_seal_director: Node = get_node_or_null("KingsSealDirector")
@onready var ledger_lost_director: Node = get_node_or_null("LedgerLostDirector")
@onready var faction_quest_director: Node = get_node_or_null("FactionQuestDirector")
@onready var faction_work_director: Node = get_node_or_null("FactionWorkDirector")
@onready var side_story_director: Node = get_node_or_null("SideStoryDirector")
@onready var long_vision_director: Node = get_node_or_null("LongVisionDirector")
@onready var armoury_director: Node = get_node_or_null("ArmouryDirector")
@onready var faction_territory_director: Node = get_node_or_null("FactionTerritoryDirector")
@onready var tortuga_hub_director: Node = get_node_or_null("TortugaHubDirector")
@onready var coldwater_curse_director: Node = get_node_or_null("ColdwaterCurseDirector")
@onready var final_story_director: Node = get_node_or_null("FinalStoryDirector")
@onready var faction_leader_director: Node = get_node_or_null("FactionLeaderDirector")
@onready var faction_chain_director: Node = get_node_or_null("FactionChainDirector")
@onready var crew_recruitment_director: Node = get_node_or_null("CrewRecruitmentDirector")
@onready var resident_quest_director: Node = get_node_or_null("ResidentQuestDirector")
@onready var crew_duty_system: Node = get_node_or_null("CrewDutySystem")
@onready var day_night: DayNight = get_node_or_null("DayNight") as DayNight
@onready var livelihood_system: Node = get_node_or_null("LivelihoodSystem")
@onready var sandbox_reaction_system: Node = get_node_or_null("SandboxReactionSystem")
@onready var shanty_director: Node = get_node_or_null("ShantyDirector")
@onready var safehouse_director: Node = get_node_or_null("SafehouseDirector")
@onready var appearance_shop_director: Node = get_node_or_null("AppearanceShopDirector")
@onready var minor_site_director: Node = get_node_or_null("MinorSiteDirector")
@onready var island_discovery_director: Node = get_node_or_null("IslandDiscoveryDirector")
@onready var kraken_sight_director: Node = get_node_or_null("KrakenSightDirector")
@onready var sea_encounter_director: Node = get_node_or_null("SeaEncounterDirector")
@onready var deck_banter_director: Node = get_node_or_null("DeckBanterDirector")
@onready var landmark_callout_director: Node = get_node_or_null("LandmarkCalloutDirector")
@onready var deck_dice_director: Node = get_node_or_null("DeckDiceDirector")
@onready var fort_capture_director: Node = get_node_or_null("FortCaptureDirector")
@onready var earned_marks_director: Node = get_node_or_null("EarnedMarksDirector")
@onready var wanted_poster_director: Node = get_node_or_null("WantedPosterDirector")
@onready var town_crier_director: Node = get_node_or_null("TownCrierDirector")
@onready var pirate_hunter_director: Node = get_node_or_null("PirateHunterDirector")
@onready var pirate_haven_director: Node = get_node_or_null("PirateHavenDirector")
@onready var myth_director: Node = get_node_or_null("MythDirector")
@onready var sandbox_toys_director: Node = get_node_or_null("SandboxToysDirector")
@onready var perdita_skeleton_director: Node = get_node_or_null("PerditaSkeletonDirector")
@onready var justice_director: Node = get_node_or_null("JusticeDirector")
@onready var dinghy_director: Node = get_node_or_null("DinghyDirector")
@onready var hidden_cove_director: Node = get_node_or_null("HiddenCoveDirector")
var market_stall_director: Node
var harbor_craft_director: Node
var interior_director: Node
var land_encounter_director: Node
var turf_director: Node
var coastal_director: Node
const VoyageChart := preload("res://src/world/VoyageChart.gd")
var voyage_chart: VoyageChart
var minor_landing_director: Node
var pause_menu: Node
var ocean: Ocean
var islands: Dictionary = {}
var sailing_depth: RefCounted
# Remember the actors hidden on entry. No scene-wide search on surfacing.
var _submerged_actors: Array[Node3D] = []
var player: Player
var player_ship: Ship
var player_aboard: bool = false
var _loaded_from_save: bool = false
var starter_dock: StaticBody3D
var starter_dock_board_prompt: Label3D
var starter_enemy: Node
var starter_melee_enemy: Node
var ambient_fish_school: AmbientFishSchool
var offshore_shark: Node3D
var underwater_habitat: Node3D
var fishing_activity: FishingActivity
var fishing_activities: Array[FishingActivity] = []
var fishing_fish_schools: Array[AmbientFishSchool] = []
var legendary_prize_ships: Array = []
var fleet_ship_nodes: Dictionary = {}
var pending_prize = null
var commandeered_prize = null
var captain_opponent: Node = null
var _duel_ship: PrizeShip
var checkpoint_keeper: CheckpointKeeper
## Prize whose display Captain is hidden for an active duel; restored if the duel aborts.
var prize_duel_prize = null
var prize_confrontation_open: bool = false
var prize_panel: PanelContainer
var prize_title: Label
var prize_body: Label
var _rng := RandomNumberGenerator.new()
var town_population: Node
var sea_traffic: Node
var wildlife_director: Node
var synty_dressing: Node
var placement_pass := preload("res://src/world/PlacementPass.gd").new()
var last_interaction_handler: StringName = &""
## Everyone who may take E in the order they are asked, and the place of the one who does. Worked out once a frame.
var _key_hosts: Array[Node] = []
var _key_taker := 0
var _key_frame := -1
## Where he stood when he began the open talk. INF when it began by itself, or none is open.
var _talk_spot := Vector3.INF
var guidance: GuidanceSystem
var _departure_saved: bool = false
var dialogue_covers_hud := false
var _sailing_onboarding_panel: PanelContainer
var _sailing_onboarding_timer: float = 0.0
var _sailing_hint: Label
var _disembark_check_in := 0.0
var _disembark_hint := ""
var _hidden_on_death: Array[Node] = []
var _death_panel: PanelContainer
var _death_title: Label
var _death_body: Label
var _death_continue_btn: Button
var _death_load_btn: Button
var _death_older_btn: Button
var _autosave_menu: AutosaveMenu
var _ship_lost: bool = false


func get_open_dialogue_directors() -> Array[String]:
	var open_directors: Array[String] = []
	for node_name in [
		"StoryDirector", "CampaignDirector", "MentorDirector", "MemoryQuestDirector",
		"KingsSealDirector", "LedgerLostDirector", "FactionQuestDirector",
		"FactionWorkDirector", "SideStoryDirector", "LongVisionDirector", "FactionChainDirector", "FactionTerritoryDirector",
		"FactionLeaderDirector", "CrewRecruitmentDirector", "ResidentQuestDirector",
		"ColdwaterCurseDirector", "FinalStoryDirector", "TortugaHubDirector",
		"CrewDutySystem", "SafehouseDirector", "AppearanceShopDirector", "MinorSiteDirector", "SeaEncounterDirector",
		"DeckDiceDirector", "FortCaptureDirector", "EarnedMarksDirector", "WantedPosterDirector", "PirateHunterDirector",
		"PirateHavenDirector", "MythDirector", "SandboxToysDirector", "JusticeDirector",
		"LandEncounterDirector", "CoastalQuestDirector",
	]:
		var director := get_node_or_null(node_name)
		if director and bool(director.get("dialogue_open")):
			var mode = director.get("dialogue_mode")
			open_directors.append("%s:%s" % [node_name, mode if mode != null else "open"])
	return open_directors


func _init() -> void:
	voyage_chart = VoyageChart.new()
	add_child(voyage_chart)


func _ready() -> void:
	_rng.seed = 1337
	preload("res://src/combat/ShotEffects.gd").prepare(self)
	_spawn_weather()
	_setup_atmosphere()
	_spawn_ocean()
	_spawn_islands()
	_setup_horizon_sky()
	_setup_minor_sites()
	_setup_island_discovery()
	_setup_kraken_sight()
	_setup_sea_encounters()
	_spawn_ambient_fish_school()
	_spawn_underwater_habitat()
	_spawn_player()
	_spawn_fishing_activities()
	_spawn_synty_dressing()
	_spawn_town_population()
	_spawn_wildlife()
	_spawn_offshore_shark()
	_spawn_ship()
	_spawn_sea_traffic()
	_spawn_legendary_prize_ships()
	_build_prize_confrontation_ui()
	_spawn_starter_enemy()
	_setup_guidance()
	if story_director and story_director.has_method("setup"):
		story_director.setup(self)
	if campaign_director and campaign_director.has_method("setup"):
		campaign_director.setup(self)
	if mentor_director and mentor_director.has_method("setup"):
		mentor_director.setup(self)
	if treasure_director and treasure_director.has_method("setup"):
		treasure_director.setup(self)
	if memory_quest_director and memory_quest_director.has_method("setup"):
		memory_quest_director.setup(self)
	if kings_seal_director and kings_seal_director.has_method("setup"):
		kings_seal_director.setup(self)
	if ledger_lost_director and ledger_lost_director.has_method("setup"):
		ledger_lost_director.setup(self)
	if faction_quest_director and faction_quest_director.has_method("setup"):
		faction_quest_director.setup(self)
	if faction_work_director and faction_work_director.has_method("setup"):
		faction_work_director.setup(self)
	if side_story_director and side_story_director.has_method("setup"):
		side_story_director.setup(self)
	if long_vision_director and long_vision_director.has_method("setup"):
		long_vision_director.setup(self)
	if armoury_director and armoury_director.has_method("setup"):
		armoury_director.setup(self)
	if faction_territory_director and faction_territory_director.has_method("setup"):
		faction_territory_director.setup(self)
	if tortuga_hub_director and tortuga_hub_director.has_method("setup"):
		tortuga_hub_director.setup(self)
	if coldwater_curse_director and coldwater_curse_director.has_method("setup"):
		coldwater_curse_director.setup(self)
	if final_story_director and final_story_director.has_method("setup"):
		final_story_director.setup(self)
	if faction_leader_director and faction_leader_director.has_method("setup"):
		faction_leader_director.setup(self)
	if faction_chain_director and faction_chain_director.has_method("setup"):
		faction_chain_director.setup(self)
	if crew_recruitment_director and crew_recruitment_director.has_method("setup"):
		crew_recruitment_director.setup(self)
	if resident_quest_director and resident_quest_director.has_method("setup"):
		resident_quest_director.setup(self)
	if crew_duty_system and crew_duty_system.has_method("setup"):
		crew_duty_system.setup(self)
	_setup_deck_banter()
	_setup_landmark_callouts()
	_setup_deck_dice()
	_setup_fort_capture()
	_setup_faction_war()
	_setup_legend_consequence()
	_setup_haven_myth_toys()
	_setup_land_encounters()
	_setup_turf()
	if livelihood_system and livelihood_system.has_method("setup"):
		livelihood_system.setup(self)
	if sandbox_reaction_system and sandbox_reaction_system.has_method("setup"):
		sandbox_reaction_system.setup(self)
	if shanty_director and shanty_director.has_method("setup"):
		shanty_director.setup(self)
	_setup_ambient_music()
	_setup_safehouse_and_pause()
	_setup_appearance_shops()
	call_deferred("_apply_pending_node_save_data")
	placement_pass.run(self)
	coastal_director = preload("res://src/world/CoastalQuestDirector.gd").new()
	coastal_director.name = "CoastalQuestDirector"
	add_child(coastal_director)
	coastal_director.setup(self)


func _apply_pending_node_save_data() -> void:
	var data := GameState.pending_node_save_data
	if data:
		_restore_unregistered_prizes(data)
	var manager := SaveManager.new()
	_loaded_from_save = manager.apply_pending_node_save_data()
	manager.free()
	if _loaded_from_save:
		_restore_other_ships(data.other_ships)
		_restore_story_ships(data.story_ships)
		dinghy_director.restore(data.dinghy)
		harbor_craft_director.restore(data.harbor_launch)
		pirate_haven_director.step_out_of_workshop()
		checkpoint_keeper.at_sea = data.at_sea
		_restore_mooring(data.ship_port, data.player_aboard)
	if _loaded_from_save and data.player_aboard:
		_board_ship()
		# Loading a save at sea again and again must not fill the list with copies of it.
		_departure_saved = true
	elif not _loaded_from_save:
		# Without it an early death would load the last voyage's checkpoint.
		Events.checkpoint_requested.emit("New game")


## Every ship under the captain starts out moored. Older saves do not say whether she was, so there the place decides.
func _restore_mooring(port: String, aboard: bool) -> void:
	if port == SaveData.PORT_UNKNOWN:
		var at_berth := player_ship.global_position.distance_to(_berth(0).origin) < BERTH_CLEARANCE
		port = "skull_cove_haven" if haven_launch_dock() else (FLEET_ANCHORAGE if at_berth or can_land_at_port_royal() else "")
		# 1.0 moored her with her bow to the empty sea.
		if at_berth and not aboard:
			player_ship.global_rotation = _berth(0).basis.get_euler()
	if port.is_empty():
		player_ship.undock()
	else:
		player_ship.dock(port)


## Prizes taken at sea but not yet registered at the yard when the game was saved.
func _restore_unregistered_prizes(data: SaveData) -> void:
	for prize in legendary_prize_ships:
		var prize_id := String(prize.prize_id)
		if prize_id != data.commandeered_prize_id and not data.left_prizes.has(prize_id):
			continue
		prize.is_disabled = true
		prize.commandeer_by_player()
		prize.global_position = data.left_prizes.get(prize_id, prize.global_position)
		if prize_id == data.commandeered_prize_id:
			player_ship = prize
			GameState.ship_ref = prize
			commandeered_prize = prize


## His own ships he is not aboard and the prizes still to be taken, by id.
func get_other_ships() -> Dictionary:
	var ships := {&"starter_sloop": fleet_ship_nodes.get(&"starter_sloop")}
	for prize in legendary_prize_ships:
		ships[prize.prize_id] = prize
	for id: StringName in ships.keys():
		if not is_instance_valid(ships[id]) or ships[id] == player_ship:
			ships.erase(id)
	return ships


func _restore_other_ships(conditions: Dictionary) -> void:
	var ships := get_other_ships()
	for id: StringName in ships:
		if conditions.has(String(id)):
			ships[id].restore_condition(conditions[String(id)])


## Errand ships at sea, which a load must not send back to where they began.
func get_story_ships() -> Dictionary:
	if faction_leader_director == null or faction_chain_director == null:
		return {}
	return {"convoy": faction_leader_director.get_convoy_state(), "powder_ship": faction_chain_director.get_powder_ship_state()}


func _restore_story_ships(ships: Dictionary) -> void:
	if ships.is_empty():
		return
	faction_leader_director.restore_convoy(ships.convoy)
	faction_chain_director.restore_powder_ship(ships.powder_ship)


func _spawn_town_population() -> void:
	town_population = TOWN_POPULATION_SCRIPT.new()
	town_population.name = "TownPopulation"
	add_child(town_population)
	town_population.setup(self)


func _spawn_synty_dressing() -> void:
	synty_dressing = SYNTY_DRESSING_SCRIPT.new()
	synty_dressing.name = "SyntySandboxDressing"
	add_child(synty_dressing)
	synty_dressing.setup(self)


func _spawn_sea_traffic() -> void:
	sea_traffic = SEA_TRAFFIC_SCRIPT.new()
	sea_traffic.name = "SeaTraffic"
	add_child(sea_traffic)
	sea_traffic.setup(self)


func _spawn_wildlife() -> void:
	wildlife_director = WILDLIFE_DIRECTOR_SCRIPT.new()
	wildlife_director.name = "WildlifeDirector"
	add_child(wildlife_director)
	wildlife_director.setup(self)

func _setup_ambient_music() -> void:
	var ambient := get_node_or_null("AmbientMusicDirector")
	if ambient == null:
		var AmbientScript := load("res://src/audio/AmbientMusicDirector.gd")
		ambient = AmbientScript.new()
		ambient.name = "AmbientMusicDirector"
		add_child(ambient)
	if ambient.has_method("setup"):
		ambient.setup(self)


func _setup_safehouse_and_pause() -> void:
	if safehouse_director == null:
		var SafehouseScript := load("res://src/story/SafehouseDirector.gd")
		safehouse_director = SafehouseScript.new()
		safehouse_director.name = "SafehouseDirector"
		add_child(safehouse_director)
	if safehouse_director.has_method("setup"):
		safehouse_director.setup(self)
	var PauseScript := load("res://src/ui/PauseMenu.gd")
	pause_menu = PauseScript.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	checkpoint_keeper = CheckpointKeeper.new()
	checkpoint_keeper.name = "CheckpointKeeper"
	add_child(checkpoint_keeper)
	checkpoint_keeper.setup(self)
	var captain_progress := CaptainProgress.new()
	captain_progress.name = "CaptainProgress"
	add_child(captain_progress)


func _setup_appearance_shops() -> void:
	if appearance_shop_director == null:
		var ShopScript := load("res://src/story/AppearanceShopDirector.gd")
		appearance_shop_director = ShopScript.new()
		appearance_shop_director.name = "AppearanceShopDirector"
		add_child(appearance_shop_director)
	if appearance_shop_director.has_method("setup"):
		appearance_shop_director.setup(self)


func _setup_minor_sites() -> void:
	if minor_site_director == null:
		var MinorScript := load("res://src/world/MinorSiteDirector.gd")
		minor_site_director = MinorScript.new()
		minor_site_director.name = "MinorSiteDirector"
		add_child(minor_site_director)
	if minor_site_director.has_method("setup"):
		minor_site_director.setup(self)


func _setup_island_discovery() -> void:
	if island_discovery_director == null:
		island_discovery_director = ISLAND_DISCOVERY_SCRIPT.new()
		island_discovery_director.name = "IslandDiscoveryDirector"
		add_child(island_discovery_director)
	if island_discovery_director.has_method("setup"):
		island_discovery_director.setup(self)


func _setup_kraken_sight() -> void:
	if kraken_sight_director == null:
		var KrakenScript := load("res://src/world/KrakenSightDirector.gd")
		kraken_sight_director = KrakenScript.new()
		kraken_sight_director.name = "KrakenSightDirector"
		add_child(kraken_sight_director)
	if kraken_sight_director.has_method("setup"):
		kraken_sight_director.setup(self)


func _setup_sea_encounters() -> void:
	if sea_encounter_director == null:
		var EncounterScript := load("res://src/world/SeaEncounterDirector.gd")
		sea_encounter_director = EncounterScript.new()
		sea_encounter_director.name = "SeaEncounterDirector"
		add_child(sea_encounter_director)
	if sea_encounter_director.has_method("setup"):
		sea_encounter_director.setup(self)


func _setup_deck_banter() -> void:
	if deck_banter_director == null:
		var BanterScript := load("res://src/crew/DeckBanterDirector.gd")
		deck_banter_director = BanterScript.new()
		deck_banter_director.name = "DeckBanterDirector"
		add_child(deck_banter_director)
	if deck_banter_director.has_method("setup"):
		deck_banter_director.setup(self)


func _setup_landmark_callouts() -> void:
	if landmark_callout_director == null:
		var CalloutScript := load("res://src/crew/LandmarkCalloutDirector.gd")
		landmark_callout_director = CalloutScript.new()
		landmark_callout_director.name = "LandmarkCalloutDirector"
		add_child(landmark_callout_director)
	if landmark_callout_director.has_method("setup"):
		landmark_callout_director.setup(self)


func _setup_deck_dice() -> void:
	if deck_dice_director == null:
		var DiceScript := load("res://src/crew/DeckDiceDirector.gd")
		deck_dice_director = DiceScript.new()
		deck_dice_director.name = "DeckDiceDirector"
		add_child(deck_dice_director)
	if deck_dice_director.has_method("setup"):
		deck_dice_director.setup(self)


func _setup_fort_capture() -> void:
	if fort_capture_director == null:
		var FortScript := load("res://src/story/FortCaptureDirector.gd")
		fort_capture_director = FortScript.new()
		fort_capture_director.name = "FortCaptureDirector"
		add_child(fort_capture_director)
	if fort_capture_director.has_method("setup"):
		fort_capture_director.setup(self)


func _setup_faction_war() -> void:
	var war := get_node_or_null("FactionWarDirector")
	if war == null:
		var WarScript := load("res://src/story/FactionWarDirector.gd")
		war = WarScript.new()
		war.name = "FactionWarDirector"
		add_child(war)
	if war.has_method("setup"):
		war.setup(self)


func _setup_legend_consequence() -> void:
	if earned_marks_director == null:
		var MarksScript := load("res://src/player/EarnedMarksDirector.gd")
		earned_marks_director = MarksScript.new()
		earned_marks_director.name = "EarnedMarksDirector"
		add_child(earned_marks_director)
	if earned_marks_director.has_method("setup"):
		earned_marks_director.setup(self)
	if wanted_poster_director == null:
		var PosterScript := load("res://src/sandbox/WantedPosterDirector.gd")
		wanted_poster_director = PosterScript.new()
		wanted_poster_director.name = "WantedPosterDirector"
		add_child(wanted_poster_director)
	if wanted_poster_director.has_method("setup"):
		wanted_poster_director.setup(self)
	if town_crier_director == null:
		var CrierScript := load("res://src/sandbox/TownCrierDirector.gd")
		town_crier_director = CrierScript.new()
		town_crier_director.name = "TownCrierDirector"
		add_child(town_crier_director)
	if town_crier_director.has_method("setup"):
		town_crier_director.setup(self)
	if pirate_hunter_director == null:
		var HunterScript := load("res://src/sandbox/PirateHunterDirector.gd")
		pirate_hunter_director = HunterScript.new()
		pirate_hunter_director.name = "PirateHunterDirector"
		add_child(pirate_hunter_director)
	if pirate_hunter_director.has_method("setup"):
		pirate_hunter_director.setup(self)


func _setup_land_encounters() -> void:
	if land_encounter_director == null:
		var LandScript := load("res://src/world/LandEncounterDirector.gd")
		land_encounter_director = LandScript.new()
		land_encounter_director.name = "LandEncounterDirector"
		add_child(land_encounter_director)
	land_encounter_director.setup(self)


func _setup_turf() -> void:
	turf_director = load("res://src/turf/TurfDirector.gd").new()
	turf_director.name = "TurfDirector"
	add_child(turf_director)
	turf_director.setup(self)
	var shore_party: Node = load("res://src/crew/ShoreParty.gd").new()
	shore_party.name = "ShoreParty"
	add_child(shore_party)
	shore_party.setup(self)


func _setup_haven_myth_toys() -> void:
	if pirate_haven_director == null:
		var HavenScript := load("res://src/campaign/PirateHavenDirector.gd")
		pirate_haven_director = HavenScript.new()
		pirate_haven_director.name = "PirateHavenDirector"
		add_child(pirate_haven_director)
	if pirate_haven_director.has_method("setup"):
		pirate_haven_director.setup(self)
	if myth_director == null:
		var MythScript := load("res://src/story/MythDirector.gd")
		myth_director = MythScript.new()
		myth_director.name = "MythDirector"
		add_child(myth_director)
	if myth_director.has_method("setup"):
		myth_director.setup(self)
	if sandbox_toys_director == null:
		var ToysScript := load("res://src/sandbox/SandboxToysDirector.gd")
		sandbox_toys_director = ToysScript.new()
		sandbox_toys_director.name = "SandboxToysDirector"
		add_child(sandbox_toys_director)
	if sandbox_toys_director.has_method("setup"):
		sandbox_toys_director.setup(self)
	if perdita_skeleton_director == null:
		var SkelScript := load("res://src/world/PerditaSkeletonDirector.gd")
		perdita_skeleton_director = SkelScript.new()
		perdita_skeleton_director.name = "PerditaSkeletonDirector"
		add_child(perdita_skeleton_director)
	if perdita_skeleton_director.has_method("setup"):
		perdita_skeleton_director.setup(self)
	if justice_director == null:
		var JusticeScript := load("res://src/sandbox/JusticeDirector.gd")
		justice_director = JusticeScript.new()
		justice_director.name = "JusticeDirector"
		add_child(justice_director)
	if justice_director.has_method("setup"):
		justice_director.setup(self)
	if dinghy_director == null:
		var DinghyScript := load("res://src/ship/DinghyDirector.gd")
		dinghy_director = DinghyScript.new()
		dinghy_director.name = "DinghyDirector"
		add_child(dinghy_director)
	if dinghy_director.has_method("setup"):
		dinghy_director.setup(self)
	if market_stall_director == null:
		var MarketScript := load("res://src/economy/MarketStallDirector.gd")
		market_stall_director = MarketScript.new()
		market_stall_director.name = "MarketStallDirector"
		add_child(market_stall_director)
	if market_stall_director.has_method("setup"):
		market_stall_director.setup(self)
	if interior_director == null:
		var InteriorScript := load("res://src/world/InteriorDirector.gd")
		interior_director = InteriorScript.new()
		interior_director.name = "InteriorDirector"
		add_child(interior_director)
	if interior_director.has_method("setup"):
		interior_director.setup(self)
	if harbor_craft_director == null:
		var HarborScript := load("res://src/ship/HarborCraftDirector.gd")
		harbor_craft_director = HarborScript.new()
		harbor_craft_director.name = "HarborCraftDirector"
		add_child(harbor_craft_director)
	if harbor_craft_director.has_method("setup"):
		harbor_craft_director.setup(self)
	if hidden_cove_director == null:
		var CoveScript := load("res://src/world/HiddenCoveDirector.gd")
		hidden_cove_director = CoveScript.new()
		hidden_cove_director.name = "HiddenCoveDirector"
		add_child(hidden_cove_director)
	if hidden_cove_director.has_method("setup"):
		hidden_cove_director.setup(self)
	if minor_landing_director == null:
		var LandingScript := load("res://src/world/MinorLandingDirector.gd")
		minor_landing_director = LandingScript.new()
		minor_landing_director.name = "MinorLandingDirector"
		add_child(minor_landing_director)
	if minor_landing_director.has_method("setup"):
		minor_landing_director.setup(self)
	if get_node_or_null("ShipsDogDirector") == null:
		var DogScript := load("res://src/world/ShipsDogDirector.gd")
		var dogs = DogScript.new()
		dogs.name = "ShipsDogDirector"
		add_child(dogs)
		if dogs.has_method("setup"):
			dogs.setup(self)


func _setup_horizon_sky() -> void:
	if get_node_or_null("HorizonSkyDirector") != null:
		return
	var HorizonScript := load("res://src/world/HorizonSkyDirector.gd")
	var horizon = HorizonScript.new()
	horizon.name = "HorizonSkyDirector"
	add_child(horizon)
	if horizon.has_method("setup"):
		horizon.setup(self)


func _setup_atmosphere() -> void:
	if get_node_or_null("AtmosphereDirector") != null:
		return
	var AtmosphereScript := load("res://src/world/AtmosphereDirector.gd")
	var atmosphere = AtmosphereScript.new()
	atmosphere.name = "AtmosphereDirector"
	add_child(atmosphere)
	if atmosphere.has_method("setup"):
		atmosphere.setup(self)


func _spawn_weather() -> void:
	if get_node_or_null("Weather") != null:
		return
	var weather := Weather.new()
	weather.name = "Weather"
	weather.wind_direction = Vector3(0.85, 0.0, 0.35).normalized()
	weather.wind_strength = 1.0
	add_child(weather)


func _spawn_ocean() -> void:
	if ocean_scene:
		ocean = ocean_scene.instantiate() as Ocean
		add_child(ocean)

func _spawn_islands() -> void:
	if not island_data: return
	# Named islands hold the outer ring; minor islands are interleaved inboard.
	# Splitting them keeps the named ring's angle step at seven regardless of how
	# many small islands are authored. Placement maths lives in IslandLayout so
	# the shore-to-shore spacing guarantee can be tested without a world.
	var named: Array[IslandDefinition] = []
	var minor: Array[IslandDefinition] = []
	for def in island_data.island_definitions:
		if def.is_minor:
			minor.append(def)
		else:
			named.append(def)

	for idx in named.size():
		_add_island(named[idx], IslandLayout.named_position(idx, named.size(), _rng))

	# A private stream: drawing minor placements from _rng would shift every
	# later consumer of it (fishing spots, hidden coves) for no reason.
	var minor_rng := RandomNumberGenerator.new()
	minor_rng.seed = IslandLayout.MINOR_RING_SEED
	for idx in minor.size():
		_add_island(minor[idx], IslandLayout.minor_position(idx, named.size(), minor_rng))
	_index_water_depth()


## The islands stay in place while the ships move. Build one index per world.
func _index_water_depth() -> void:
	sailing_depth = null
	if not ClassDB.class_exists(&"SailingDepth"):
		return
	var index: RefCounted = ClassDB.instantiate(&"SailingDepth")
	for island: Island in islands.values():
		var terrain: TerrainGenerator = island.builder.terrain_generator
		if terrain == null or terrain.surface_grid == null:
			return
		index.add_island(island.global_position, island.definition.island_size, terrain.surface_grid)
	sailing_depth = index


func _add_island(def: IslandDefinition, island_position: Vector3) -> void:
	var island := Island.new()
	island.definition = def
	island.position = island_position
	add_child(island)
	# After Content is built, re-snap props to the triangle mesh so trees,
	# rocks and buildings do not hover above continuous noise peaks.
	if island.has_method("ground_content"):
		island.ground_content()
	islands[def.island_id] = island


func _spawn_ambient_fish_school() -> void:
	var start_island := islands.get(starting_island) as Island
	if not start_island or not fish_school_scene:
		return
	ambient_fish_school = fish_school_scene.instantiate() as AmbientFishSchool
	ambient_fish_school.name = "StarterFishSchool"
	var shore_x := start_island.definition.island_size * 0.42
	# Keep the deeper cohort beyond the sandy shelf while the three surface fish
	# can still wander back into the clear turquoise water near the dock.
	ambient_fish_school.position = start_island.position + Vector3(shore_x + 43.0, 0.0, 5.0)
	add_child(ambient_fish_school)


func _spawn_underwater_habitat() -> void:
	if not underwater_habitat_scene:
		return
	# Initiative 10: reef gardens at every island with region-tuned density.
	var index := 0
	for island_id in islands.keys():
		var island := islands[island_id] as Island
		if island == null or island.definition == null:
			continue
		# Minor islands are landmarks, not dive sites. Thirteen reef gardens is
		# draw cost the small rocks do not earn.
		if island.definition.is_minor:
			continue
		var shore_x := island.definition.island_size * 0.42
		var habitat := underwater_habitat_scene.instantiate() as Node3D
		habitat.name = "%sReef" % String(island_id).to_pascal_case()
		# Outer shelf offset — discoverable by swim from each pier.
		var lateral := 8.0 * float(index % 3 - 1)
		habitat.position = island.position + Vector3(shore_x + 48.0, 0.0, 5.0 + lateral)
		# Secondary islands get slightly smaller gardens for draw cost.
		if String(island_id) != starting_island:
			if "reef_cluster_count" in habitat:
				habitat.reef_cluster_count = 3
			if "anemone_count" in habitat:
				habitat.anemone_count = 5
			if "seahorse_count" in habitat:
				habitat.seahorse_count = 3
			if "random_seed" in habitat:
				habitat.random_seed = 1742 + index * 97
		add_child(habitat)
		if habitat.has_method("configure_seabed") and island.builder:
			habitat.configure_seabed(island.builder.terrain_generator, island.global_position)
		if String(island_id) == starting_island:
			underwater_habitat = habitat
		index += 1

func _spawn_player() -> void:
	var start_island := islands.get(starting_island) as Island
	if not start_island or not player_scene:
		push_error("Cannot spawn player: starting island or player scene is missing")
		return
	player = player_scene.instantiate() as Player
	player.name = "Player"
	var shore_x := start_island.definition.island_size * 0.42
	_spawn_starter_dock(start_island.position + Vector3(shore_x, PIER_DECK_WORLD_Y, -3.5))
	# Washed ashore on dry sand (height well above water), not underwater shelf.
	var wash_local := _find_wash_ashore_local(start_island, shore_x)
	player.position = start_island.position + wash_local
	add_child(player)
	GameState.player_ref = player
	player.died.connect(_respawn_player)
	# Physics ground may not match the height sample exactly — snap feet to a
	# real layer-1 collider so the castaway never starts sunk into the beach.
	call_deferred("_snap_player_to_physics_ground")
	if is_instance_valid(underwater_habitat) and underwater_habitat.has_method("set_swimmer_threat"):
		underwater_habitat.set_swimmer_threat(player)


func _find_wash_ashore_local(start_island: Island, shore_x: float) -> Vector3:
	## Prefer wet-sand near the pier that is still clearly above the waterline.
	var terrain: TerrainGenerator = null
	if start_island.builder:
		terrain = start_island.builder.terrain_generator
	var candidates := _wash_ashore_candidates(shore_x)
	var best := Vector3(shore_x + 2.0, 1.0, 4.0)
	var best_height := -999.0
	for candidate in candidates:
		var height := 0.5
		if terrain:
			height = Grounding.mesh_height(terrain, candidate.x, candidate.z)
		# Dry / wet sand only — never the submerged shelf.
		if height < 0.55:
			continue
		if height > best_height:
			best_height = height
			best = Vector3(candidate.x, height + 0.12, candidate.z)
	if best_height < 0.55:
		# Last resort: stand on the pier deck plane.
		best = Vector3(shore_x, PIER_DECK_WORLD_Y + 0.1, -1.0)
	return best


func _snap_player_to_physics_ground() -> void:
	if not is_instance_valid(player):
		return
	Grounding.snap_to_physics_ground(player, 0.12)
	_relocate_player_off_structures()
	get_tree().create_timer(0.05).timeout.connect(_snap_player_to_physics_ground_once, CONNECT_ONE_SHOT)


func _snap_player_to_physics_ground_once() -> void:
	# Only for the castaway of a new game: a loaded captain already has a place.
	if not is_instance_valid(player) or _loaded_from_save:
		return
	Grounding.snap_to_physics_ground(player, 0.12)
	_relocate_player_off_structures()


func _wash_ashore_candidates(shore_x: float) -> Array[Vector3]:
	return [
		Vector3(shore_x + 4.0, 0.0, 3.5),
		Vector3(shore_x + 2.0, 0.0, 5.0),
		Vector3(shore_x + 6.0, 0.0, 2.0),
		Vector3(shore_x + 1.0, 0.0, 7.0),
		Vector3(shore_x - 1.0, 0.0, 4.0),
		Vector3(shore_x + 3.0, 0.0, 8.0),
		Vector3(shore_x * 0.85, 0.0, 2.0),
	]


func _relocate_player_off_structures() -> void:
	# Harbor dressing spawns after the player and can raise the layer-1 physics
	# ground above the beach at the wash-ashore spot; if the snap parked the
	# castaway on a wall, slide along the shore candidates until feet meet sand.
	var start_island := islands.get(starting_island) as Island
	if not is_instance_valid(player) or start_island == null or start_island.builder == null:
		return
	var terrain := start_island.builder.terrain_generator
	if terrain == null:
		return
	var local := player.global_position - start_island.position
	var sand := Grounding.mesh_height(terrain, local.x, local.z)
	if player.global_position.y - (start_island.position.y + sand) <= 1.5:
		return
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return
	var shore_x := start_island.definition.island_size * 0.42
	for candidate in _wash_ashore_candidates(shore_x):
		var height := Grounding.mesh_height(terrain, candidate.x, candidate.z)
		if height < 0.55:
			continue
		var probe := start_island.position + Vector3(candidate.x, height + 4.0, candidate.z)
		var query := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * 12.0, 1)
		query.exclude = [player.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var physics_y := (hit.position as Vector3).y
		if absf(physics_y - (start_island.position.y + height)) <= 0.75:
			player.global_position = Vector3(probe.x, physics_y + 0.12, probe.z)
			player.velocity = Vector3.ZERO
			return


func _snap_node_to_ground(instance_id: int) -> void:
	# A load can retire a raider before deferred placement runs.
	var node := instance_from_id(instance_id) as Node3D
	if node != null and not node.is_queued_for_deletion():
		Grounding.snap_to_physics_ground(node, 0.12)


func _spawn_fishing_activities() -> void:
	if not fishing_activity_scene or not fish_school_scene or not is_instance_valid(player):
		return
	var spot_index := 0
	for island_value in islands.values():
		var island := island_value as Island
		if island == null or island.definition == null:
			continue
		# A fishing spot builds an authored Dock_01 pier. Minor islands have no
		# settlement to hang one off, so they stay bare rock.
		if island.definition.is_minor:
			continue
		var is_start := island.definition.island_id == starting_island
		var angle := 0.0 if is_start else _rng.randf_range(-PI, PI)
		var seaward := Vector3(cos(angle), 0.0, sin(angle)).normalized()
		var shore_radius := island.definition.island_size * 0.42
		var activity := fishing_activity_scene.instantiate() as FishingActivity
		activity.name = "PortRoyalFishing" if is_start else "%sFishingDock" % island.definition.island_id.to_pascal_case()
		# Activity origin is the walk surface; Dock_01/02 children offset down so
		# their authored deck local Y aligns with this node.
		activity.position = island.position + seaward * (shore_radius + 4.5) + Vector3.UP * PIER_DECK_WORLD_Y
		if is_start:
			# Keep the peaceful fishing pier outside Mara's interaction radius so
			# E at the rod cannot accidentally start the opening story.
			activity.position.z += 9.0
		activity.rotation.y = atan2(-seaward.z, seaward.x)
		var profile_id := _get_fishing_profile_id(island.definition.island_id)
		activity.configure_spot(
			profile_id,
			"%s %s" % [island.definition.display_name, String(profile_id).capitalize()],
			FISHING_PROFILES.get(profile_id, FISHING_PROFILES[&"harbor"])
		)
		activity.set_meta("island_id", island.definition.island_id)
		activity.add_to_group("climb_surface")
		add_child(activity)

		var local_school := fish_school_scene.instantiate() as AmbientFishSchool
		local_school.name = "%sFishPocket" % island.definition.island_id.to_pascal_case()
		local_school.fish_count = 5
		local_school.patrol_radius = 5.5
		local_school.minimum_depth = 0.28
		local_school.maximum_depth = 1.8
		local_school.near_surface_maximum_depth = 0.62
		local_school.near_surface_fraction = 0.6
		local_school.random_seed = 9100 + spot_index * 97
		local_school.position = activity.position + seaward * 7.0
		local_school.position.y = 0.08
		add_child(local_school)
		activity.setup(player, local_school)
		fishing_activities.append(activity)
		fishing_fish_schools.append(local_school)
		if is_start:
			fishing_activity = activity
		spot_index += 1


func _get_fishing_profile_id(island_id: String) -> StringName:
	match island_id:
		"mansion_isle": return &"reef"
		"tortuga", "isla_perdita": return &"deepwater"
		"skull_cove", "cannibal_cay": return &"dangerous"
	return &"harbor"


func _spawn_offshore_shark() -> void:
	var start_island := islands.get(starting_island) as Island
	if not start_island or not shark_encounter_scene or not is_instance_valid(player):
		return
	var shore_x := start_island.definition.island_size * 0.42
	offshore_shark = shark_encounter_scene.instantiate() as Node3D
	offshore_shark.name = "OffshoreShark"
	offshore_shark.hunted_flag = &"hunted_offshore_shark"
	# Patrol beyond the sandy shelf. Swimmers remain safe around the beach and
	# dock, but entering open water makes this shark a real encounter.
	offshore_shark.position = start_island.position + Vector3(shore_x + 68.0, -1.25, 5.0)
	add_child(offshore_shark)
	offshore_shark.setup(player, start_island.global_position, shore_x + 32.0)
	if is_instance_valid(underwater_habitat) and underwater_habitat.has_method("set_predator_threat"):
		underwater_habitat.set_predator_threat(offshore_shark)


func _spawn_ship() -> void:
	var start_island := islands.get(starting_island) as Island
	if not start_island or not ship_scene:
		push_error("Cannot spawn starter ship: starting island or ship scene is missing")
		return
	player_ship = ship_scene.instantiate() as Ship
	player_ship.name = "PlayerShip"
	player_ship.transform = _berth(0)
	player_ship.is_player_controlled = false
	add_child(player_ship)
	player_ship.dock(FLEET_ANCHORAGE)
	GameState.ship_ref = player_ship
	_restore_fleet_ship_record(&"starter_sloop", player_ship)
	fleet_ship_nodes[&"starter_sloop"] = player_ship
	_dress_ship_berth(player_ship)


func _spawn_legendary_prize_ships() -> void:
	var roster := LegendaryCatalog.get_ship_ids()
	for roster_index in range(roster.size()):
		var prize_id := roster[roster_index]
		var definition := LegendaryCatalog.get_ship(prize_id)
		var prize = PrizeShipScene.instantiate()
		prize.name = "Prize%s" % String(prize_id).to_pascal_case()
		prize.prize_id = prize_id
		var route: Array[Vector3] = []
		for island_id in definition.get("patrol_islands", []):
			var island := islands.get(String(island_id)) as Island
			if island == null:
				continue
			var seaward := Vector3(island.global_position.x, 0.0, island.global_position.z).normalized()
			if seaward.is_zero_approx():
				seaward = Vector3.RIGHT
			var tangent := Vector3(-seaward.z, 0.0, seaward.x)
			var prize_lane_clearance := maxf(island.definition.island_size * 0.62 + 60.0, 140.0)
			route.append(island.global_position + seaward * prize_lane_clearance + tangent * (18.0 * (roster_index - 1)) + Vector3.DOWN * SHIP_WATERLINE_DEPTH)
		if route.is_empty():
			route.append(Vector3(120.0 + roster_index * 45.0, -SHIP_WATERLINE_DEPTH, 120.0))
		prize.position = route[0]
		prize.rotation.y = float(roster_index) * TAU / maxf(float(roster.size()), 1.0)
		add_child(prize)
		prize.set_patrol_points(route)
		legendary_prize_ships.append(prize)
		if GameState.campaign_state.owns_prize_ship(prize_id):
			prize.restore_as_owned()
			_restore_fleet_ship_record(prize_id, prize)
			fleet_ship_nodes[prize_id] = prize
			if GameState.campaign_state.active_prize_ship == prize_id:
				player_ship = prize
				GameState.ship_ref = prize
				_store_ship_at_berth(prize, 0)


func _spawn_starter_enemy() -> void:
	var start_island := islands.get(starting_island) as Island
	if not start_island or not enemy_scene:
		return
	starter_enemy = enemy_scene.instantiate()
	starter_enemy.name = "StarterRaider"
	var shore_x := start_island.definition.island_size * 0.42
	# Scavengers loiter down the beach by the wreck until Mara's choice arms them.
	var enemy_x := shore_x + 10.0
	var enemy_z := 9.0
	var enemy_y := 0.4
	if start_island.builder and start_island.builder.terrain_generator:
		enemy_y = Grounding.mesh_height(start_island.builder.terrain_generator, enemy_x, enemy_z) + 0.06
	# Prefer dry sand so raiders do not spawn half-sunk / underwater.
	if start_island.builder and start_island.builder.terrain_generator:
		var height := Grounding.mesh_height(start_island.builder.terrain_generator, enemy_x, enemy_z)
		if height < 0.55:
			enemy_x = shore_x + 4.0
			enemy_z = 6.0
			enemy_y = Grounding.mesh_height(start_island.builder.terrain_generator, enemy_x, enemy_z) + 0.12
		else:
			enemy_y = height + 0.12
	starter_enemy.position = start_island.position + Vector3(enemy_x, enemy_y, enemy_z)
	starter_enemy.combat_enabled = false
	add_child(starter_enemy)
	StoryCharacterFactory.dress_combat_body(starter_enemy, "Character_Pirate_Seaman_01")
	_snap_node_to_ground.call_deferred(starter_enemy.get_instance_id())
	if starter_enemy.has_signal("defeated"):
		starter_enemy.defeated.connect(_on_starter_enemy_defeated)


func _on_starter_enemy_defeated(_enemy: Node) -> void:
	if is_instance_valid(starter_melee_enemy) or not melee_enemy_scene:
		return
	var start_island := islands.get(starting_island) as Island
	if not start_island:
		return
	starter_melee_enemy = melee_enemy_scene.instantiate()
	starter_melee_enemy.name = "StarterCutlassRaider"
	var shore_x := start_island.definition.island_size * 0.42
	var melee_x := shore_x + 12.0
	var melee_z := 11.0
	var melee_y := 0.4
	if start_island.builder and start_island.builder.terrain_generator:
		melee_y = Grounding.mesh_height(start_island.builder.terrain_generator, melee_x, melee_z) + 0.06
	if start_island.builder and start_island.builder.terrain_generator:
		var height := Grounding.mesh_height(start_island.builder.terrain_generator, melee_x, melee_z)
		if height < 0.55:
			melee_x = shore_x + 5.0
			melee_z = 7.0
			melee_y = Grounding.mesh_height(start_island.builder.terrain_generator, melee_x, melee_z) + 0.12
		else:
			melee_y = height + 0.12
	starter_melee_enemy.position = start_island.position + Vector3(melee_x, melee_y, melee_z)
	starter_melee_enemy.combat_enabled = false
	add_child(starter_melee_enemy)
	StoryCharacterFactory.dress_combat_body(starter_melee_enemy, "Character_Pirate_First_Mate_01")
	_snap_node_to_ground.call_deferred(starter_melee_enemy.get_instance_id())


func _spawn_starter_dock(dock_position: Vector3) -> void:
	# Real pier: parent origin is the walkable plank plane. Modules are offset so
	# authored plank Y aligns with that origin; mesh colliders stay enabled so
	# characters do not fall through the boards.
	starter_dock = StaticBody3D.new()
	starter_dock.name = "StarterDock"
	starter_dock.collision_layer = 1
	starter_dock.collision_mask = 0
	starter_dock.position = Vector3(dock_position.x, PIER_DECK_WORLD_Y, dock_position.z)
	var module_y := -DOCK_MODULE_DECK_LOCAL_Y
	var stairs := STARTER_DOCK_STAIRS.instantiate() as Node3D
	stairs.name = "ShoreStairs"
	# Stairs face landward; top of steps aligns with the pier deck.
	stairs.position = Vector3(-3.2, -DOCK_STAIRS_TOP_LOCAL_Y, 0.0)
	stairs.rotation.y = PI
	_configure_walkable_collisions(stairs)
	starter_dock.add_child(stairs)
	var pier_segments: Array[Dictionary] = [
		{"scene": STARTER_DOCK_PLATFORM, "x": 0.0, "name": "PierSegmentA"},
		{"scene": STARTER_DOCK_PLATFORM, "x": DOCK_MODULE_SPACING, "name": "PierSegmentB"},
		{"scene": STARTER_DOCK_END, "x": DOCK_MODULE_SPACING * 2.0, "name": "PierHead"},
	]
	for segment in pier_segments:
		var dock_visual := (segment.scene as PackedScene).instantiate() as Node3D
		dock_visual.name = String(segment.name)
		# Modules run seaward (+X); mesh length is local Z, so yaw 90°.
		dock_visual.position = Vector3(float(segment.x), module_y, 0.0)
		dock_visual.rotation.y = PI * 0.5
		_configure_walkable_collisions(dock_visual)
		starter_dock.add_child(dock_visual)
	# Continuous floor plate under the whole pier (top face at plank plane Y=0).
	var collision_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	var pier_length := DOCK_MODULE_SPACING * 3.0 + 1.2
	box_shape.size = Vector3(pier_length, 0.4, 5.4)
	collision_shape.shape = box_shape
	collision_shape.position = Vector3(DOCK_MODULE_SPACING, -0.2, 0.0)
	starter_dock.add_child(collision_shape)
	starter_dock.add_to_group("climb_surface")
	starter_dock.set_meta("climb_deck_y", PIER_DECK_WORLD_Y)
	starter_dock_board_prompt = Label3D.new()
	starter_dock_board_prompt.name = "BoardingLaunchPrompt"
	starter_dock_board_prompt.position = Vector3(DOCK_MODULE_SPACING * 2.0, 2.0, 0.0)
	starter_dock_board_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	starter_dock_board_prompt.font_size = 34
	starter_dock_board_prompt.outline_size = 9
	starter_dock_board_prompt.text = "E  TAKE THE HARBOR LAUNCH"
	starter_dock_board_prompt.visible = false
	starter_dock.add_child(starter_dock_board_prompt)
	add_child(starter_dock)
	_dress_opening_shore(dock_position)


## Keep authored mesh colliders on world layer so the player can walk them.
func _configure_walkable_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		body.collision_layer = 1
		body.collision_mask = 0
	for child in node.get_children():
		_configure_walkable_collisions(child)


func _disable_visual_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_visual_collisions(child)


## The captain cannot act until the death choice has been resolved.
func captain_down() -> bool:
	return (is_instance_valid(player) and player.stats.current_hp <= 0) or (is_instance_valid(_death_panel) and _death_panel.visible)


func _update_board_prompt() -> void:
	if captain_down():
		if is_instance_valid(starter_dock_board_prompt):
			starter_dock_board_prompt.visible = false
		return
	# The ship's own "E BOARD SHIP" prompt is owned by GuidanceSystem; this
	# function only drives the harbor-launch prompt at the starter pier.
	if not is_instance_valid(player_ship) or not is_instance_valid(player):
		return
	if player_aboard:
		if is_instance_valid(starter_dock_board_prompt):
			starter_dock_board_prompt.visible = can_land_at_port_royal()
			if starter_dock_board_prompt.visible:
				starter_dock_board_prompt.text = "E  MOOR AND TAKE LAUNCH TO PIER"
		return
	if is_instance_valid(starter_dock_board_prompt):
		starter_dock_board_prompt.text = "E  TAKE THE HARBOR LAUNCH"
		starter_dock_board_prompt.visible = _near_port_royal_launch() and get_boat_taking_interact().is_empty()


func can_land_at_port_royal() -> bool:
	if not is_instance_valid(starter_dock) or not is_instance_valid(player_ship) or player_ship.is_anchored:
		return false
	var relative := starter_dock.to_local(player_ship.global_position)
	# Keel clearance cuts thrust before a deep hull can reach the planks.
	# The same launch ferries the captain back from the outer berth.
	return relative.x >= 0.0 and absf(relative.z) <= 18.0 and relative.distance_to(Vector3.RIGHT * DOCK_MODULE_SPACING * 2.0) <= LAUNCH_REACH


func _is_near_boarding_dock() -> bool:
	return _near_port_royal_launch() or can_board_at_haven()


func _near_port_royal_launch() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(player_ship) or not is_instance_valid(starter_dock):
		return false
	if not player_ship.is_docked:
		return false
	var pier_head := starter_dock.global_position + starter_dock.global_basis * Vector3(DOCK_MODULE_SPACING * 2.0, 0.0, 0.0)
	# Port Royal's starter ship is moored far offshore. Keep that launch,
	# but never let it fetch a ship berthed at Skull Cove.
	return player.global_position.distance_to(pier_head) <= 11.0 and not haven_launch_dock()


## Only the haven's own decks send a launch across the shoal. Use the
## nearest head when both berths are built, including after a reload.
func haven_launch_dock() -> HavenDock:
	if not is_inside_tree() or not is_instance_valid(player_ship) or player_ship.is_anchored:
		return null
	if player_ship.get_hull_class() not in [&"medium", &"large", &"warship"]:
		return null
	var best: HavenDock
	var at := player_ship.global_position
	for dock: HavenDock in get_tree().get_nodes_in_group("haven_dock"):
		if not dock.serves(at, LAUNCH_REACH):
			continue
		if not best or at.distance_squared_to(dock.launch_head()) < at.distance_squared_to(best.launch_head()):
			best = dock
	return best


func can_board_at_haven() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(player_ship) or not player_ship.is_docked:
		return false
	var dock := haven_launch_dock()
	return dock != null and dock.on_planks(player.global_position)


func _dress_ship_berth(ship: Ship) -> void:
	# Fenders and mooring props so the anchorage reads as intentional, not a
	# hull parked in empty water.
	if not is_instance_valid(ship):
		return
	var berth := Node3D.new()
	berth.name = "BerthDressing"
	add_child(berth)
	var ship_pos := ship.global_position
	var side := ship.global_transform.basis.x.normalized()
	var bow := ship.get_forward_direction()
	for index in range(3):
		var fender := FENDER_SCENE.instantiate() as Node3D
		# Must be in tree before global_transform / global_position writes.
		berth.add_child(fender)
		fender.global_position = ship_pos - side * 2.4 + bow * (index * 2.2 - 2.0)
		fender.global_position.y = -0.2
	for index in range(2):
		var line := MeshInstance3D.new()
		var rope := BoxMesh.new()
		rope.size = Vector3(0.06, 0.06, 3.4)
		line.mesh = rope
		var rope_mat := StandardMaterial3D.new()
		rope_mat.albedo_color = Color(0.35, 0.3, 0.22)
		line.material_override = rope_mat
		var pier_end := ship_pos - side * 3.2 + bow * (index * 3.5 - 1.5)
		var hull_cleat := ship_pos - side * 1.1 + bow * (index * 3.5 - 1.5) + Vector3.UP * 1.5
		berth.add_child(line)
		line.global_position = (pier_end + hull_cleat) * 0.5
		line.look_at(hull_cleat, Vector3.UP)


func _dress_opening_shore(dock_position: Vector3) -> void:
	# Opening beat props: wreck debris so the castaway arrival reads at a glance.
	var wreck_scene := load("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_01.tscn") as PackedScene
	var debris_scene := load("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Debris_01.tscn") as PackedScene
	var crate_scene := load("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_02.tscn") as PackedScene
	var dressing := Node3D.new()
	dressing.name = "OpeningShoreDressing"
	add_child(dressing)
	if wreck_scene:
		var wreck := wreck_scene.instantiate() as Node3D
		wreck.name = "OpeningWreck"
		# The original full-size wreck sat inland and swallowed both opening
		# cameras. Keep a compact, partly submerged silhouette beyond the pier.
		wreck.position = dock_position + Vector3(18.0, -1.2, 10.0)
		wreck.rotation.y = -0.7
		wreck.scale = Vector3.ONE * 0.32
		_disable_visual_collisions(wreck)
		dressing.add_child(wreck)
	if debris_scene:
		for index in range(3):
			var debris := debris_scene.instantiate() as Node3D
			debris.position = Grounding.ground_world(islands.get(starting_island), dock_position + Vector3(-1.8 + index * 0.9, 0.05, 5.5 + index * 2.2))
			debris.rotation.y = index * 0.9
			_disable_visual_collisions(debris)
			dressing.add_child(debris)
	if crate_scene:
		var crate := crate_scene.instantiate() as Node3D
		crate.position = dock_position + Vector3(0.8, 0.02, 1.5)
		_disable_visual_collisions(crate)
		dressing.add_child(crate)


func _process(_delta: float) -> void:
	if prize_confrontation_open and (not is_instance_valid(player) or not is_instance_valid(pending_prize) or player.global_position.distance_to(pending_prize.global_position) > pending_prize.capture_distance + 4.0):
		_close_prize_confrontation()
	_update_board_prompt()
	_check_ship_lost()
	_watch_for_walking_off()
	if is_instance_valid(captain_opponent) and is_instance_valid(_duel_ship) \
			and (has_left_the_duel(player, _duel_ship) or has_left_the_duel(captain_opponent, _duel_ship)):
		_clear_prize_captain_duel(true)
	if player_aboard and is_instance_valid(player) and is_instance_valid(player_ship):
		_place_player_at_helm()
		if not _departure_saved and player_ship.current_sail > 0.2:
			_departure_saved = true
			Events.checkpoint_requested.emit(CheckpointKeeper.SET_SAIL)
	dialogue_covers_hud = is_inside_tree() and DialoguePanel.is_any_open(get_tree())
	_tick_sailing_onboarding()


func _note_talk_spot() -> void:
	_talk_spot = player.global_position if WorldMapUI.someone_talks(player) else Vector3.INF


func _watch_for_walking_off() -> void:
	if not _talk_spot.is_finite() or not is_instance_valid(player):
		return
	if not WorldMapUI.someone_talks(player):
		_talk_spot = Vector3.INF
	elif not player_aboard and player.global_position.distance_to(_talk_spot) > TALK_REACH:
		_leave_talk()


## Esc leaves any talk he began, except Mara's. The pause menu must not hear it.
func _leave_talk() -> void:
	if not _talk_spot.is_finite():
		return
	_talk_spot = Vector3.INF
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	for talker in get_children():
		# A page inside the yard goes back to the yard first.
		for page in 3:
			if talker.get("dialogue_open") == true:
				talker._unhandled_input(escape)


## A captain at the wheel goes down with the ship. A ship left alone just stays afloat.
func _check_ship_lost() -> void:
	if _ship_lost or not is_instance_valid(player_ship) or not player_ship.stats.is_sinking():
		return
	if not player_aboard or not is_instance_valid(player) or player.stats.current_hp <= 0:
		player_ship.patch_up()
		return
	_ship_lost = true
	player_ship.is_player_controlled = false
	player_ship.current_sail = 0.0
	player.take_damage(player.stats.current_hp, null)


## The death screen's keys come before those of a conversation still open under it.
func _input(event: InputEvent) -> void:
	if prize_confrontation_open and (event.is_action_pressed("toggle_pause") or event.is_action_pressed("ui_cancel")):
		_close_prize_confrontation()
		get_viewport().set_input_as_handled()
		return
	if not _is_dead_key(event) or (_autosave_menu and _autosave_menu.is_open()):
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key not in [KEY_1, KEY_2, KEY_3]:
		return
	get_viewport().set_input_as_handled()
	var shown := _shown_death_buttons()
	if key - KEY_1 < shown.size():
		shown[key - KEY_1].pressed.emit()


func _is_dead_key(event: InputEvent) -> bool:
	return _death_panel != null and _death_panel.visible and event is InputEventKey and event.is_pressed() and not event.is_echo()


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead_key(event):
		get_viewport().set_input_as_handled()
		return
	if prize_confrontation_open and event is InputEventKey and event.is_pressed() and not event.is_echo():
		var choice: int = (event.keycode if event.keycode != 0 else event.physical_keycode) - KEY_1
		if choice >= 0 and choice < PRIZE_ANSWERS.size():
			_answer_prize(PRIZE_ANSWERS[choice][1])
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(player) and player.is_reading():
		return
	if InputBindings.pressed_once(event, &"sell_catch"):
		if WorldMapUI.someone_talks(player):
			return
		var selling_spot := get_nearby_fishing_activity()
		if selling_spot and selling_spot.try_sell_catches():
			get_viewport().set_input_as_handled()
		elif deck_dice_director and deck_dice_director.has_method("try_interact") and deck_dice_director.try_interact():
			last_interaction_handler = &"deck_dice"
			get_viewport().set_input_as_handled()
		return
	if not InputBindings.pressed_once(event, &"interact"):
		return
	# One talk at a time. A talk with Mara ends here when the captain has walked off.
	if WorldMapUI.someone_talks(player) and not (story_director and story_director.dialogue_open and not story_director.try_interact()):
		return
	_note_talk_spot.call_deferred()
	# A line in the water, a catch or an offer on show has the key before anyone near the pier.
	var rod := get_nearby_fishing_activity()
	if rod and rod.is_active() and rod.try_interact():
		last_interaction_handler = &"fishing"
		get_viewport().set_input_as_handled()
		return
	if player_aboard and sandbox_toys_director and not DialoguePanel.is_any_open(get_tree()) \
			and not can_land_at_port_royal() and not haven_launch_dock():
		var course = sandbox_toys_director.course
		if course and not player_ship.is_anchored and course.next == 0 and (course.near_start() or not course.mode.is_empty()):
			if course.mode.is_empty():
				sandbox_toys_director._open_race()
			else:
				course.cancel()
			last_interaction_handler = &"buoy_course"
			get_viewport().set_input_as_handled()
			return
	if player_aboard and is_instance_valid(commandeered_prize) and _try_register_commandeered_prize():
		last_interaction_handler = &"commandeered_prize"
		get_viewport().set_input_as_handled()
		return
	if fort_capture_director and fort_capture_director.has_method("try_interact") and fort_capture_director.try_interact():
		last_interaction_handler = &"fort_capture"
		get_viewport().set_input_as_handled()
		return
	if wanted_poster_director and wanted_poster_director.has_method("try_interact") and wanted_poster_director.try_interact():
		last_interaction_handler = &"wanted_poster"
		get_viewport().set_input_as_handled()
		return
	if pirate_hunter_director and pirate_hunter_director.has_method("try_interact") and pirate_hunter_director.try_interact():
		last_interaction_handler = &"pirate_hunter"
		get_viewport().set_input_as_handled()
		return
	if pirate_haven_director and pirate_haven_director.has_method("try_interact") and pirate_haven_director.try_interact():
		last_interaction_handler = &"pirate_haven"
		get_viewport().set_input_as_handled()
		return
	if myth_director and myth_director.has_method("try_interact") and myth_director.try_interact():
		last_interaction_handler = &"myth"
		get_viewport().set_input_as_handled()
		return
	if sandbox_toys_director and sandbox_toys_director.has_method("try_interact") and sandbox_toys_director.try_interact():
		last_interaction_handler = &"sandbox_toys"
		get_viewport().set_input_as_handled()
		return
	if justice_director and justice_director.has_method("try_interact") and justice_director.try_interact():
		last_interaction_handler = &"justice"
		get_viewport().set_input_as_handled()
		return
	if coastal_director and coastal_director.try_interact():
		last_interaction_handler = &"coastal"
		get_viewport().set_input_as_handled()
		return
	if sea_encounter_director and sea_encounter_director.recovery and sea_encounter_director.try_interact():
		last_interaction_handler = &"sea_encounter"
		get_viewport().set_input_as_handled()
		return
	if dinghy_director and dinghy_director.has_method("try_interact") and dinghy_director.try_interact():
		last_interaction_handler = &"dinghy"
		get_viewport().set_input_as_handled()
		return
	if harbor_craft_director and harbor_craft_director.has_method("try_interact") and harbor_craft_director.try_interact():
		last_interaction_handler = &"harbor_craft"
		get_viewport().set_input_as_handled()
		return
	if hidden_cove_director and hidden_cove_director.has_method("try_interact") and hidden_cove_director.try_interact():
		last_interaction_handler = &"hidden_cove"
		get_viewport().set_input_as_handled()
		return
	if minor_landing_director and minor_landing_director.has_method("try_interact") and minor_landing_director.try_interact():
		last_interaction_handler = &"minor_landing"
		get_viewport().set_input_as_handled()
		return
	var ships_dog = get_node_or_null("ShipsDogDirector")
	if ships_dog and ships_dog.has_method("try_interact") and ships_dog.try_interact():
		last_interaction_handler = &"ships_dog"
		get_viewport().set_input_as_handled()
		return
	if perdita_skeleton_director and perdita_skeleton_director.has_method("try_interact") and perdita_skeleton_director.try_interact():
		last_interaction_handler = &"skeleton_vault"
		get_viewport().set_input_as_handled()
		return
	if story_director and story_director.has_method("try_interact") and story_director.try_interact():
		last_interaction_handler = &"opening_story"
		get_viewport().set_input_as_handled()
		return
	# The yard's 8 m service radius overlaps Mara's beach. A pending hand-in
	# at Mara takes priority over opening Rooke's shop.
	if kings_seal_director and kings_seal_director.can_show_mara() and kings_seal_director.try_interact():
		last_interaction_handler = &"kings_seal"
		get_viewport().set_input_as_handled()
		return
	if side_story_director and side_story_director.deliver_letter():
		last_interaction_handler = &"side_story"
		get_viewport().set_input_as_handled()
		return
	if campaign_director and campaign_director.has_method("try_interact") and campaign_director.try_interact():
		last_interaction_handler = &"campaign"
		get_viewport().set_input_as_handled()
		return
	if memory_quest_director and memory_quest_director.has_method("try_interact") and memory_quest_director.try_interact():
		last_interaction_handler = &"memory_quest"
		get_viewport().set_input_as_handled()
		return
	if kings_seal_director and kings_seal_director.has_method("try_interact") and kings_seal_director.try_interact():
		last_interaction_handler = &"kings_seal"
		get_viewport().set_input_as_handled()
		return
	if ledger_lost_director and ledger_lost_director.has_method("try_interact") and ledger_lost_director.try_interact():
		last_interaction_handler = &"ledger_lost"
		get_viewport().set_input_as_handled()
		return
	# Active deliveries and restitution use the same named NPCs as repeatable
	# work. Resolve those carried objectives before offering another contract.
	if coldwater_curse_director and coldwater_curse_director.has_method("try_interact") and coldwater_curse_director.try_interact():
		last_interaction_handler = &"coldwater"
		get_viewport().set_input_as_handled()
		return
	if faction_quest_director and faction_quest_director.has_method("try_interact") and faction_quest_director.try_interact():
		last_interaction_handler = &"faction_quest"
		get_viewport().set_input_as_handled()
		return
	if faction_work_director and faction_work_director.has_method("try_interact") and faction_work_director.try_interact():
		last_interaction_handler = &"faction_work"
		get_viewport().set_input_as_handled()
		return
	if side_story_director and side_story_director.has_method("try_interact") and side_story_director.try_interact():
		last_interaction_handler = &"side_story"
		get_viewport().set_input_as_handled()
		return
	if long_vision_director and long_vision_director.has_method("try_interact") and long_vision_director.try_interact():
		last_interaction_handler = &"long_vision"
		get_viewport().set_input_as_handled()
		return
	if coastal_director and coastal_director.try_interact(true):
		last_interaction_handler = &"coastal"
		get_viewport().set_input_as_handled()
		return
	if armoury_director and armoury_director.has_method("try_interact") and armoury_director.try_interact():
		last_interaction_handler = &"armoury"
		get_viewport().set_input_as_handled()
		return
	# Follow-up contracts share the physical leaders, so they must get first
	# refusal after a leader's introductory mission is complete.
	if faction_chain_director and faction_chain_director.has_method("try_interact") and faction_chain_director.try_interact():
		last_interaction_handler = &"faction_chain"
		get_viewport().set_input_as_handled()
		return
	if faction_territory_director and faction_territory_director.has_method("try_interact") and faction_territory_director.try_interact():
		last_interaction_handler = &"faction_territory"
		get_viewport().set_input_as_handled()
		return
	if faction_leader_director and faction_leader_director.has_method("try_interact") and faction_leader_director.try_interact():
		last_interaction_handler = &"faction_leader"
		get_viewport().set_input_as_handled()
		return
	if crew_recruitment_director and crew_recruitment_director.has_method("try_interact") and crew_recruitment_director.try_interact():
		last_interaction_handler = &"crew_recruitment"
		get_viewport().set_input_as_handled()
		return
	if resident_quest_director and resident_quest_director.has_method("try_interact") and resident_quest_director.try_interact():
		last_interaction_handler = &"resident_quest"
		get_viewport().set_input_as_handled()
		return
	if final_story_director and final_story_director.has_method("try_interact") and final_story_director.try_interact():
		last_interaction_handler = &"final_story"
		get_viewport().set_input_as_handled()
		return
	if tortuga_hub_director and tortuga_hub_director.has_method("try_interact") and tortuga_hub_director.try_interact():
		last_interaction_handler = &"tortuga_hub"
		get_viewport().set_input_as_handled()
		return
	if mentor_director and mentor_director.has_method("should_prioritize_nearby_mentor") \
			and mentor_director.should_prioritize_nearby_mentor() and mentor_director.try_interact():
		last_interaction_handler = &"mentor_priority"
		get_viewport().set_input_as_handled()
		return
	if treasure_director and treasure_director.has_method("try_interact") and treasure_director.try_interact():
		last_interaction_handler = &"treasure"
		get_viewport().set_input_as_handled()
		return
	if livelihood_system and livelihood_system.has_method("try_interact") and livelihood_system.try_interact():
		last_interaction_handler = &"livelihood"
		get_viewport().set_input_as_handled()
		return
	if sandbox_reaction_system and sandbox_reaction_system.has_method("try_interact") and sandbox_reaction_system.try_interact():
		last_interaction_handler = &"sandbox_reaction"
		get_viewport().set_input_as_handled()
		return
	if safehouse_director and safehouse_director.has_method("try_interact") and safehouse_director.try_interact():
		last_interaction_handler = &"safehouse"
		get_viewport().set_input_as_handled()
		return
	if market_stall_director and market_stall_director.try_interact():
		last_interaction_handler = &"market_stall"
		get_viewport().set_input_as_handled()
		return
	if appearance_shop_director and appearance_shop_director.has_method("try_interact") and appearance_shop_director.try_interact():
		last_interaction_handler = &"appearance_shop"
		get_viewport().set_input_as_handled()
		return
	if minor_site_director and minor_site_director.has_method("try_interact") and minor_site_director.try_interact():
		last_interaction_handler = &"minor_site"
		get_viewport().set_input_as_handled()
		return
	if sea_encounter_director and sea_encounter_director.has_method("try_interact") and sea_encounter_director.try_interact():
		last_interaction_handler = &"sea_encounter"
		get_viewport().set_input_as_handled()
		return
	if not player_aboard:
		var claimable_prize = get_nearby_claimable_prize()
		if claimable_prize and begin_prize_confrontation(claimable_prize):
			get_viewport().set_input_as_handled()
			return
	var nearby_fishing := get_nearby_fishing_activity()
	if nearby_fishing and nearby_fishing.try_interact():
		last_interaction_handler = &"fishing"
		get_viewport().set_input_as_handled()
		return
	if mentor_director and mentor_director.has_method("try_interact") and mentor_director.try_interact():
		last_interaction_handler = &"mentor"
		get_viewport().set_input_as_handled()
		return
	if interior_director and interior_director.has_method("try_interact") and interior_director.try_interact():
		last_interaction_handler = &"interior"
		get_viewport().set_input_as_handled()
		return
	if land_encounter_director and land_encounter_director.try_interact():
		last_interaction_handler = &"land_encounter"
		get_viewport().set_input_as_handled()
		return
	if turf_director and turf_director.try_interact():
		last_interaction_handler = &"turf"
		get_viewport().set_input_as_handled()
		return
	# Ambient residents are intentionally last in the interaction priority.
	# They must never steal E from story, mentors, treasure, fishing or prizes.
	if town_population and town_population.has_method("try_interact") and town_population.try_interact():
		last_interaction_handler = &"ambient_resident"
		get_viewport().set_input_as_handled()
		return
	if not player or not player_ship:
		return
	var left_prize = get_nearby_left_prize()
	if player_aboard:
		last_interaction_handler = &"disembark"
		_disembark()
	elif left_prize:
		last_interaction_handler = &"board_prize"
		_take_prize_helm(left_prize)
	elif player.global_position.distance_to(player_ship.global_position) <= boarding_distance or _is_near_boarding_dock():
		last_interaction_handler = &"board_ship"
		_board_ship()


func _board_ship() -> void:
	player_aboard = true
	_departure_saved = false
	# Stay visible at the helm so the ship feels occupied, not empty.
	player.visible = true
	player.is_swimming = false
	player.set_physics_process(false)
	player.collision_layer = 0
	player.collision_mask = 0
	# CameraPivot is top-level and aims from the player's current transform.
	# Place the avatar now so a same-frame boarding reveal cannot aim from shore.
	_place_player_at_helm()
	if player.camera_pivot and player.camera_pivot.has_method("set_sailing_mode"):
		player.camera_pivot.set_sailing_mode(true, player_ship)
	player_ship.is_player_controlled = true
	player_ship.undock()
	_show_sailing_onboarding()
	Events.player_board_changed.emit(true, &"ship")


func _place_player_at_helm() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player_ship):
		return
	# Helm station: stand on the quarterdeck facing the bow.
	var helm: Vector3 = player_ship.get_helm_position()
	player.global_position = player_ship.to_global(helm)
	# Yaw the Model, not the root: the root never turns (Player.get_facing), and
	# nothing undoes this on disembark, so a yawed root corrupted walking facing
	# and melee aim for the rest of the session. Both the hull's bow and the
	# model's nose are +Z, so the ship yaw carries over with no flip.
	player.rotation.y = 0.0
	var helm_model := player.get_node_or_null("Model") as Node3D
	if helm_model:
		helm_model.rotation.y = player_ship.global_rotation.y


func is_captain_fighting() -> bool:
	return checkpoint_keeper != null and checkpoint_keeper.is_fighting()


## From the helm the ship itself has to be close: the captain stands high and far aft.
func is_at_helm_beside(target: Node3D) -> bool:
	return player_aboard and is_instance_valid(player_ship) \
		and player_ship.global_position.distance_to(target.global_position) <= boarding_distance


func _claim_prize_ship(prize) -> bool:
	return _commandeer_prize_ship(prize)


func _commandeer_prize_ship(prize) -> bool:
	if not is_instance_valid(prize) or not prize.commandeer_by_player():
		return false
	_clear_prize_captain_duel(true)
	pending_prize = null
	_take_prize_helm(prize)
	# Sailing off with her is part of the same event.
	_departure_saved = true
	Events.checkpoint_requested.emit("Took a prize")
	return true


func _take_prize_helm(prize) -> void:
	var previous_ship := player_ship
	if is_instance_valid(previous_ship):
		previous_ship.is_player_controlled = false
		previous_ship.current_sail = 0.0
		# Left behind with open leaks she would go on flooding.
		previous_ship.patch_up()
		_record_hull(previous_ship)
	player_ship = prize
	GameState.ship_ref = prize
	commandeered_prize = prize
	_board_ship()


func begin_prize_confrontation(prize) -> bool:
	if prize_confrontation_open or not is_instance_valid(prize) or not prize.can_be_captured(player.global_position):
		return false
	# Nyx Marrow's fate is told in her own story, never in the captain's menu.
	if prize.prize_id == &"mourning_star":
		if not _commandeer_prize_ship(prize):
			return false
		Events.toast_requested.emit("THE MOURNING STAR", "Her hands know Nyx Marrow and strike the colours. The ship is yours." if GameState.story_state.get_flag(&"crew_nyx_marrow", false) else "Nyx Marrow leaves the deck without a fight. The ship is yours.")
		return true
	pending_prize = prize
	prize_confrontation_open = true
	prize_title.text = "%s — %s" % [prize.ship_name.to_upper(), prize.captain_name.to_upper()]
	prize_body.text = prize.history
	prize_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if InputBindings.using_pad:
		DialoguePanel.walk_list(prize_panel)
	return true


func _answer_prize(outcome_id: StringName) -> void:
	if outcome_id == &"duel":
		_start_prize_captain_duel()
	else:
		_resolve_prize_outcome(outcome_id)


func _resolve_prize_bargain() -> bool:
	return _resolve_prize_outcome(&"quarter")


func _resolve_prize_outcome(outcome_id: StringName) -> bool:
	if not prize_confrontation_open or not is_instance_valid(pending_prize):
		return false
	var prize = pending_prize
	_close_prize_confrontation()
	_apply_prize_captain_outcome(prize, outcome_id)
	return _commandeer_prize_ship(prize)


func _start_prize_captain_duel() -> bool:
	if not prize_confrontation_open or not is_instance_valid(pending_prize) or melee_enemy_scene == null:
		return false
	var prize = pending_prize
	_close_prize_confrontation(false)
	# Abort any prior duel first — re-opening DRAW CUTLASS used to orphan pirates
	# and leave the display captain permanently hidden.
	_clear_prize_captain_duel(true)
	var display_captain := prize.get_node_or_null("Captain") as Node3D
	if display_captain:
		display_captain.visible = false
	prize_duel_prize = prize
	# Bring the player onto the prize deck so both fighters share one solid floor.
	# Horizontal chase off a remote deck walked the captain into the seabed.
	_place_for_prize_duel(prize)
	captain_opponent = melee_enemy_scene.instantiate()
	captain_opponent.name = "CaptainDuel%s" % String(prize.prize_id).to_pascal_case()
	captain_opponent.max_hp = 165
	captain_opponent.attack_damage = 18
	var definition := LegendaryCatalog.get_ship(prize.prize_id)
	StoryCharacterFactory.dress_combat_body(captain_opponent, String(definition.get("captain_character", "")))
	add_child(captain_opponent)
	captain_opponent.add_to_group("bosses")
	captain_opponent.collision_mask = 1 | PrizeShip.DUEL_DECK_LAYER
	var deck_y: float = _prize_deck_local_y(prize)
	var beam: Vector3 = prize.global_transform.basis.x.normalized()
	if beam.length_squared() < 0.01:
		beam = Vector3.RIGHT
	captain_opponent.global_position = prize.global_position + Vector3(0.0, deck_y, 0.0) - beam * 1.1
	captain_opponent.defeated.connect(_on_prize_captain_defeated.bind(prize))
	return true


func _prize_deck_local_y(prize: Node) -> float:
	return (prize as Ship).get_deck_y_offset() if prize is Ship else 2.5


## Overboard, walked away, or back ashore after dying.
func has_left_the_duel(fighter: Node3D, prize: PrizeShip) -> bool:
	return not is_instance_valid(fighter) \
		or fighter.global_position.y < prize.global_position.y + _prize_deck_local_y(prize) - 1.0 \
		or fighter.global_position.distance_to(prize.global_position) > prize.capture_distance


func _place_for_prize_duel(prize: Node3D) -> void:
	if not is_instance_valid(player) or not is_instance_valid(prize):
		return
	if player_aboard:
		player_aboard = false
		if player.camera_pivot and player.camera_pivot.has_method("set_sailing_mode"):
			player.camera_pivot.set_sailing_mode(false)
		if is_instance_valid(player_ship):
			player_ship.is_player_controlled = false
			player_ship.current_sail = 0.0
	player.visible = true
	player.set_physics_process(true)
	player.collision_layer = 2
	player.collision_mask = 1 | PrizeShip.DUEL_DECK_LAYER
	player.is_swimming = false
	player.velocity = Vector3.ZERO
	_close_duel_deck()
	_duel_ship = prize as PrizeShip
	if _duel_ship:
		_duel_ship.open_duel_deck()
	var deck_y: float = _prize_deck_local_y(prize)
	var beam: Vector3 = prize.global_transform.basis.x.normalized()
	if beam.length_squared() < 0.01:
		beam = Vector3.RIGHT
	# Opposite side of the captain so melee closes without spawning inside each other.
	player.global_position = prize.global_position + Vector3(0.0, deck_y, 0.0) + beam * 1.1
	# Yaw the Model, never the root (see _place_player_at_helm), towards the captain.
	player.rotation.y = 0.0
	var duel_model := player.get_node_or_null("Model") as Node3D
	if duel_model:
		duel_model.rotation.y = atan2(-beam.x, -beam.z)


func _close_duel_deck() -> void:
	if is_instance_valid(_duel_ship):
		_duel_ship.close_duel_deck()
	_duel_ship = null


func _clear_prize_captain_duel(restore_display_captain: bool) -> void:
	if is_instance_valid(captain_opponent):
		if captain_opponent.defeated.is_connected(_on_prize_captain_defeated):
			# Bound connections vary; free first so a half-connected node cannot fire.
			pass
		captain_opponent.queue_free()
	captain_opponent = null
	_close_duel_deck()
	if is_instance_valid(player):
		player.collision_mask &= ~PrizeShip.DUEL_DECK_LAYER
	if restore_display_captain and is_instance_valid(prize_duel_prize):
		var display_captain := prize_duel_prize.get_node_or_null("Captain") as Node3D
		if display_captain:
			display_captain.visible = not prize_duel_prize.is_captured
	if restore_display_captain:
		prize_duel_prize = null


func _on_prize_captain_defeated(_enemy: Node, prize) -> void:
	captain_opponent = null
	# Victory: keep the display captain hidden — ship is commandeered.
	prize_duel_prize = null
	if not is_instance_valid(prize):
		return
	_apply_prize_captain_outcome(prize, &"duel")
	_commandeer_prize_ship(prize)


func _apply_prize_captain_outcome(prize, outcome_id: StringName) -> void:
	var outcomes := load("res://src/ship/PrizeCaptainOutcomes.gd")
	var delta: Dictionary = outcomes.get_outcome(outcome_id)
	if delta.is_empty():
		return
	var reason := "%s — %s" % [String(delta.label), prize.captain_name]
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, reason)
	_apply_prize_faction_consequence(prize.faction, int(delta.get("faction", 0)))
	var gold := int(delta.get("gold", 0))
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)
	var heat := int(delta.get("heat", 0))
	if outcome_id == &"plank":
		# Witnessed crime rules: reduce heat if no traffic witnesses nearby.
		var witnessed := true
		if sea_traffic and sea_traffic.has_method("get_witness_snapshots") and is_instance_valid(prize):
			witnessed = SeaTrafficShip.is_attack_witnessed(&"outlaw", sea_traffic.get_witness_snapshots(prize))
		var Toys = load("res://src/sandbox/SandboxToysCatalog.gd")
		if Toys:
			heat = Toys.plank_heat(witnessed)
		elif not witnessed:
			heat = int(delta.get("heat_unwitnessed", heat))
		var Heat = load("res://src/sandbox/HeatLedger.gd")
		if Heat and heat > 0:
			Heat.add_heat_with_crime(heat, &"plank", "Walked a captain off the plank" + (" (witnessed)" if witnessed else ""))
			heat = 0 # already applied
		GameState.story_state.set_flag(&"plank_walks", int(GameState.story_state.get_flag(&"plank_walks", 0)) + 1)
		# # FEEL-PASS: sharks may attend the splash.
	if heat > 0:
		GameState.campaign_state.add_navy_heat(heat)
	GameState.story_state.set_flag(outcomes.fate_flag(prize.prize_id), delta.get("captain_fate", &""))
	# Personal rivals only for spared/ransomed captains; spawn sets rival_flag later.
	if outcome_id == &"press":
		var crew_id := "pressed_%s" % String(prize.prize_id)
		GameState.story_state.set_flag(StringName("pressed_captain_%s" % String(prize.prize_id)), true)
		GameState.story_state.set_flag(StringName("pressed_captain_%s_name" % String(prize.prize_id)), prize.captain_name)
		GameState.story_state.set_flag(StringName("crew_%s" % crew_id), true)
		GameState.story_state.set_flag(StringName("crew_%s_role" % crew_id), &"pressed_officer")
		GameState.story_state.set_flag(StringName("crew_%s_wage" % crew_id), 25)
		GameState.story_state.set_flag(StringName("crew_%s_loyalty" % crew_id), 40)
		GameState.story_state.set_flag(StringName("crew_%s_duty" % crew_id), &"sailing_master")
	GameState.sync_campaign_views()


func _apply_prize_faction_consequence(faction_id: StringName, amount: int) -> void:
	if amount == 0:
		return
	var new_value := GameState.campaign_state.modify_reputation(faction_id, amount)
	GameState.sync_campaign_views()
	Events.reputation_changed.emit(String(faction_id), new_value)


func _close_prize_confrontation(clear_pending: bool = true) -> void:
	prize_confrontation_open = false
	prize_panel.visible = false
	if clear_pending:
		pending_prize = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _try_register_commandeered_prize() -> bool:
	if not is_instance_valid(commandeered_prize) or not is_instance_valid(campaign_director) or not is_instance_valid(campaign_director.shipyard):
		return false
	if commandeered_prize.global_position.distance_to(campaign_director.shipyard.global_position) > PRIZE_DELIVERY_RANGE:
		return false
	var prize = commandeered_prize
	if not prize.register_at_yard() or not GameState.campaign_state.claim_prize_ship(prize.prize_id):
		return false
	GameState.campaign_state.set_active_prize_ship(prize.prize_id)
	fleet_ship_nodes[prize.prize_id] = prize
	GameState.campaign_state.set_fleet_ship_condition(prize.prize_id, prize.stats.current_hp)
	commandeered_prize = null
	GameState.sync_campaign_views()
	Events.ship_upgraded.emit("registered_%s" % prize.prize_id)
	CaptainProgress.add_xp(CaptainProgress.PRIZE_XP)
	Events.checkpoint_requested.emit("Prize registered")
	return true


func get_prize_delivery_status() -> String:
	if not is_instance_valid(commandeered_prize) or not is_instance_valid(campaign_director) or not is_instance_valid(campaign_director.shipyard):
		return ""
	var distance: float = commandeered_prize.global_position.distance_to(campaign_director.shipyard.global_position)
	return "E REGISTER PRIZE" if distance <= PRIZE_DELIVERY_RANGE else "ROOKE'S YARD %.0f m" % distance


func _build_prize_confrontation_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PrizeConfrontationUI"
	layer.layer = 14
	add_child(layer)
	prize_panel = PanelContainer.new()
	prize_panel.visible = false
	prize_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prize_panel.position = Vector2(-520.0, -330.0)
	prize_panel.size = Vector2(1040.0, 310.0)
	prize_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prize_panel.add_to_group(DialoguePanel.LIST_GROUP)
	PirateTheme.apply(prize_panel)
	layer.add_child(prize_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	prize_panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	prize_title = Label.new()
	prize_title.add_theme_font_size_override("font_size", 24)
	prize_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	box.add_child(prize_title)
	prize_body = Label.new()
	prize_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prize_body.add_theme_font_size_override("font_size", 18)
	box.add_child(prize_body)
	for answer: Array in PRIZE_ANSWERS:
		_add_prize_button(box, answer[0], _answer_prize.bind(answer[1]))
	_add_prize_button(box, "LEAVE HER  [Esc]", _close_prize_confrontation)


func _add_prize_button(box: VBoxContainer, text: String, act: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(act)
	box.add_child(button)


func switch_active_fleet_ship(ship_id: StringName) -> bool:
	if player_aboard or (pirate_haven_director and pirate_haven_director.is_ship_away(ship_id)):
		return false
	_cull_freed_fleet_ship_nodes()
	var next_ship = fleet_ship_nodes.get(ship_id)
	if not is_instance_valid(next_ship):
		return false
	if not GameState.campaign_state.set_active_fleet_ship(ship_id):
		return false
	if is_instance_valid(player_ship) and player_ship != next_ship:
		_store_ship_at_berth(player_ship, 1)
		commandeered_prize = null
	player_ship = next_ship
	GameState.ship_ref = next_ship
	_store_ship_at_berth(next_ship, 0)
	return true


func get_active_fleet_ship_id() -> StringName:
	_cull_freed_fleet_ship_nodes()
	for ship_id in fleet_ship_nodes.keys():
		if fleet_ship_nodes[ship_id] == player_ship:
			return StringName(ship_id)
	return &"starter_sloop"


func _get_ship_near(spot: Vector3, except: Node):
	for ship in [fleet_ship_nodes.get(&"starter_sloop")] + legendary_prize_ships:
		if is_instance_valid(ship) and ship != except and (not "is_captured" in ship or ship.is_captured) \
				and ship.global_position.distance_to(spot) < BERTH_CLEARANCE:
			return ship
	return null


## The Synty hull's bow is local +Z. The other berths lie abeam and a little astern, clear of the course out.
func _berth(index: int) -> Transform3D:
	var start_island := islands[starting_island] as Island
	var first := start_island.position + Vector3(start_island.definition.island_size * 0.42 + 420.0, -SHIP_WATERLINE_DEPTH, -7.0)
	var course := (islands[FIRST_LANDFALL] as Island).position - first
	var facing := Basis(Vector3.UP, atan2(course.x, course.z))
	return Transform3D(facing, first + facing * Vector3(-18.0, 0.0, -9.5) * index)


## Berth 0 belongs to the active ship: whoever lies there makes way. Any other ship takes the first free berth from berth_index on.
func _store_ship_at_berth(ship_node, berth_index: int) -> void:
	var berth := _berth(berth_index)
	var occupant = _get_ship_near(berth.origin, ship_node)
	if occupant and berth_index > 0:
		_store_ship_at_berth(ship_node, berth_index + 1)
		return
	if occupant:
		_store_ship_at_berth(occupant, 1)
	# Moored with open leaks she would go on flooding.
	ship_node.patch_up()
	_record_hull(ship_node)
	ship_node.is_player_controlled = false
	ship_node.current_sail = 0.0
	ship_node.linear_velocity = Vector3.ZERO
	ship_node.angular_velocity = Vector3.ZERO
	ship_node.global_position = berth.origin
	ship_node.global_rotation = berth.basis.get_euler()
	ship_node.dock(FLEET_ANCHORAGE)


## Shots already in flight can hit after the captain changes ships.
func fleet_hull(ship_id: StringName, fallback: int) -> int:
	var ship = fleet_ship_nodes.get(ship_id)
	if is_instance_valid(ship) and is_instance_valid(ship.stats):
		return ship.stats.current_hp
	return fallback


func _record_hull(ship_node: Node) -> void:
	var ship_id := _fleet_id_for_node(ship_node)
	if ship_id != &"":
		GameState.campaign_state.set_fleet_ship_condition(ship_id, ship_node.stats.current_hp)


func _fleet_id_for_node(ship_node: Node) -> StringName:
	_cull_freed_fleet_ship_nodes()
	for ship_id in fleet_ship_nodes.keys():
		if fleet_ship_nodes[ship_id] == ship_node:
			return StringName(ship_id)
	return &""


func _cull_freed_fleet_ship_nodes() -> void:
	for ship_id in fleet_ship_nodes.keys():
		if not is_instance_valid(fleet_ship_nodes.get(ship_id)):
			fleet_ship_nodes.erase(ship_id)


func _restore_fleet_ship_record(ship_id: StringName, ship_node: Ship) -> void:
	var record := GameState.campaign_state.get_fleet_ship_record(ship_id)
	var modules := GameState.campaign_state.get_fleet_ship_modules(ship_id)
	if ship_id == &"starter_sloop" and modules.is_empty():
		modules = GameState.campaign_state.installed_ship_modules.duplicate()
	ship_node.restore_modules(modules)
	var saved_hp := int(record.get("current_hp", -1))
	if saved_hp >= 0:
		ship_node.stats.current_hp = clampi(saved_hp, 1, ship_node.stats.max_hp)


func _disembark() -> void:
	player_aboard = false
	if player.camera_pivot and player.camera_pivot.has_method("set_sailing_mode"):
		player.camera_pivot.set_sailing_mode(false)
	player.visible = true
	player.set_physics_process(true)
	player.collision_layer = 2
	player.collision_mask = 1
	player_ship.is_player_controlled = false
	player_ship.current_sail = 0.0
	var mode := _resolve_disembark_mode()
	match mode:
		&"pier":
			_disembark_to_pier()
		&"beach":
			_disembark_to_beach()
		_:
			_disembark_to_swim()
	last_interaction_handler = &"disembark_%s" % String(mode)
	Events.player_board_changed.emit(false, mode)


func _resolve_disembark_mode() -> StringName:
	if not is_instance_valid(player_ship):
		return &"swim"
	if can_land_at_port_royal() or haven_launch_dock():
		return &"pier"
	# Pier / climb surface within berth range.
	for node in get_tree().get_nodes_in_group("climb_surface"):
		if not (node is Node3D):
			continue
		var surface := node as Node3D
		var point := surface.global_position
		if surface.has_method("get_climb_point"):
			point = surface.get_climb_point(player_ship.global_position)
		if player_ship.global_position.distance_to(point) <= 22.0 and point.y > 0.35:
			return &"pier"
	# Shallow beach: dry ground within a short sideways step.
	if _find_beach_landing() != Vector3.ZERO:
		return &"beach"
	return &"swim"


func _disembark_to_pier() -> void:
	var haven := haven_launch_dock()
	if can_land_at_port_royal() or haven:
		player_ship.linear_velocity = Vector3.ZERO
		player_ship.angular_velocity = Vector3.ZERO
		player_ship.dock("skull_cove_haven" if haven else FLEET_ANCHORAGE)
		var head := haven.launch_head() if haven else starter_dock.to_global(Vector3.RIGHT * DOCK_MODULE_SPACING * 2.0)
		player.global_position = head + Vector3.UP * 0.12
		player.velocity = Vector3.ZERO
		player.is_swimming = false
		return
	var best := Vector3.ZERO
	var best_dist := 22.0
	for node in get_tree().get_nodes_in_group("climb_surface"):
		if not (node is Node3D):
			continue
		var surface := node as Node3D
		var point := surface.global_position
		if surface.has_method("get_climb_point"):
			point = surface.get_climb_point(player_ship.global_position)
		var dist := player_ship.global_position.distance_to(point)
		if dist < best_dist and point.y > 0.35:
			best_dist = dist
			best = point
	player.global_position = best + Vector3.UP * 0.12
	player.is_swimming = false
	player.velocity = Vector3.ZERO


func _disembark_to_beach() -> void:
	var landing := _find_beach_landing()
	if landing == Vector3.ZERO:
		_disembark_to_swim()
		return
	player.global_position = landing + Vector3.UP * 0.1
	player.is_swimming = false
	player.velocity = Vector3.ZERO


func _disembark_to_swim() -> void:
	var side := player_ship.global_transform.basis.x
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	player.global_position = player_ship.global_position + side.normalized() * 6.0
	player.global_position.y = -0.55
	player.is_swimming = true
	player.velocity = side.normalized() * 1.5


func _find_beach_landing() -> Vector3:
	if not is_instance_valid(player_ship) or player_ship.get_world_3d() == null:
		return Vector3.ZERO
	var space := player_ship.get_world_3d().direct_space_state
	var side: Vector3 = player_ship.global_transform.basis.x.normalized()
	var side_signs: Array[float] = [-1.0, 1.0]
	var reaches: Array[float] = [5.0, 8.0, 12.0]
	for sign_dir in side_signs:
		for reach in reaches:
			var sample: Vector3 = player_ship.global_position + side * sign_dir * reach
			var ray_start := Vector3(sample.x, 4.0, sample.z)
			var ray_end := Vector3(sample.x, -2.0, sample.z)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1))
			if hit.is_empty():
				continue
			var landing: Vector3 = hit.position
			# Dry-ish beach: above water, not a tall cliff.
			if landing.y > 0.15 and landing.y < 2.8:
				return landing
	return Vector3.ZERO


func _setup_guidance() -> void:
	guidance = GuidanceSystem.new()
	guidance.name = "GuidanceSystem"
	add_child(guidance)
	guidance.setup(self)


## Returns whether it was written.
func _checkpoint(reason: String) -> bool:
	var manager := SaveManager.new()
	var saved := manager.autosave(reason)
	manager.free()
	return saved



func get_guidance_waypoint() -> Vector3:
	if guidance and guidance.has_method("get_waypoint_world"):
		return guidance.get_waypoint_world()
	return Vector3.ZERO


func _show_sailing_onboarding() -> void:
	if not GameState.story_state.get_flag(&"sailing_onboarding_seen", false):
		GameState.story_state.set_flag(&"sailing_onboarding_seen", true)
		_sailing_onboarding_timer = 8.0
	_disembark_check_in = 0.0
	if is_instance_valid(_sailing_onboarding_panel):
		return
	var layer := CanvasLayer.new()
	layer.name = "SailingOnboardingUI"
	# Over the ship's readings, under the chart and every other screen.
	layer.layer = 8
	add_child(layer)
	_sailing_onboarding_panel = PanelContainer.new()
	_sailing_onboarding_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sailing_onboarding_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	PirateTheme.apply(_sailing_onboarding_panel)
	layer.add_child(_sailing_onboarding_panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	_sailing_onboarding_panel.add_child(margin)
	var label := Label.new()
	_sailing_hint = label
	_sailing_onboarding_panel.hide()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 18)
	margin.add_child(label)
	if is_inside_tree():
		get_viewport().size_changed.connect(_fit_sailing_hint.bind(margin, label))
		_fit_sailing_hint(margin, label)


func _fit_sailing_hint(margin: MarginContainer, label: Label) -> void:
	var width := get_viewport().get_visible_rect().size.x
	var compact := width < 1080
	var hint_width := clampf(width - (360 if compact else 500), 260, 550)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 1 if compact else 6)
	label.add_theme_font_size_override("font_size", 14 if compact else 16)
	_sailing_onboarding_panel.offset_left = -floorf(hint_width / 2)
	_sailing_onboarding_panel.offset_right = floorf(hint_width / 2)
	_sailing_onboarding_panel.offset_bottom = -16
	_sailing_onboarding_panel.offset_top = -16


func _tick_sailing_onboarding() -> void:
	if not is_instance_valid(_sailing_onboarding_panel):
		return
	if not player_aboard or not is_instance_valid(player_ship) or (_death_panel and _death_panel.visible):
		_sailing_onboarding_panel.hide()
		return
	var leaks := player_ship.breach_count
	var wet := player_ship.flood_level > 0 or player_ship.get_fire_intensity() > 0
	if (leaks == 0 and not wet and _sailing_onboarding_timer <= 0.0) or dialogue_covers_hud or player.is_reading():
		_sailing_onboarding_panel.hide()
		return
	_sailing_onboarding_panel.show()
	var message: String
	if leaks > 0 or wet:
		var steps: PackedStringArray = []
		if not player_ship.is_anchored:
			steps.append("X anchor")
		if leaks > 0:
			steps.append("R plank")
		if wet:
			steps.append("C bail")
		var damage := "Fire on deck" if player_ship.get_fire_intensity() > 0 else ("1 leak" if leaks == 1 else "%d leaks" % leaks)
		message = "%s  •  Flood %d%%\n%s" % [damage.to_upper(), ceili(player_ship.flood_level), "  ›  ".join(steps)]
	else:
		_sailing_onboarding_timer -= get_process_delta_time()
		if player_ship.is_anchored:
			message = "X weigh anchor\nE launch dinghy"
		else:
			# The landing check can raycast, so sample it only during the tutorial.
			_disembark_check_in -= get_process_delta_time()
			if _disembark_check_in <= 0.0:
				_disembark_check_in = 0.35
				match _resolve_disembark_mode():
					&"pier": _disembark_hint = "E land at pier"
					&"beach": _disembark_hint = "E step ashore"
					_: _disembark_hint = "E swim"
			message = "A/D helm  •  %s\nW fill  •  S furl\nX anchor for dinghy" % _disembark_hint
	if message != _sailing_hint.text:
		_sailing_hint.text = message


func _respawn_player() -> void:
	if not is_instance_valid(player):
		return
	if prize_confrontation_open:
		_close_prize_confrontation()
	_show_death_screen()


func _show_death_screen() -> void:
	# Restore only layers that were visible before this death. A conversation
	# can already own the screen when the captain falls.
	for id in ["AlphaHUD", "NavigationHUD"]:
		var hud := get_node_or_null(id) as CanvasLayer
		if hud and hud.visible:
			_hidden_on_death.append(hud)
			hud.hide()
	if is_instance_valid(_sailing_onboarding_panel):
		_sailing_onboarding_panel.hide()
		_sailing_onboarding_timer = 0.0
	# A wager goes down with the ship and costs nothing.
	if deck_dice_director and deck_dice_director.dialogue_open:
		deck_dice_director._close()
	_leave_talk()
	_show_open_talks(false)
	# Both the first death (panel built below) and every later one must freeze the
	# player — otherwise the reuse path leaves them walking behind the panel.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(player):
		player.set_physics_process(false)
	if _death_panel and is_instance_valid(_death_panel):
		_write_death_screen()
		return
	var layer := CanvasLayer.new()
	layer.name = "DeathUI"
	layer.layer = 30
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.033, 0.055, 0.79)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	_death_panel = PanelContainer.new()
	_death_panel.visibility_changed.connect(func(): shade.visible = _death_panel.visible)
	_death_panel.set_anchors_preset(Control.PRESET_CENTER)
	_death_panel.position = Vector2(-265, -140)
	_death_panel.size = Vector2(530, 280)
	_death_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	PirateTheme.apply(_death_panel)
	var backing := PirateTheme.panel_style()
	backing.bg_color = Color("0c1c28")
	_death_panel.add_theme_stylebox_override("panel", backing)
	layer.add_child(_death_panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	_death_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	_death_title = Label.new()
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_title.add_theme_font_size_override("font_size", 28)
	_death_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.3))
	box.add_child(_death_title)
	_death_body = Label.new()
	_death_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_death_body)
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	_death_continue_btn = Button.new()
	_death_continue_btn.pressed.connect(_continue_after_death)
	row.add_child(_death_continue_btn)
	_death_load_btn = Button.new()
	_death_load_btn.pressed.connect(_load_checkpoint_after_death)
	row.add_child(_death_load_btn)
	_death_older_btn = Button.new()
	_death_older_btn.pressed.connect(_open_autosaves_after_death)
	row.add_child(_death_older_btn)
	_death_panel.add_to_group(DialoguePanel.LIST_GROUP)
	if pause_menu:
		pause_menu.visibility_changed.connect(_clear_death_screen_for_menus)
		pause_menu.closed.connect(_focus_death_buttons)
	_write_death_screen()


func _write_death_screen() -> void:
	_death_title.text = "YOUR SHIP WENT DOWN" if _ship_lost else "YOU FELL"
	var manager := SaveManager.new()
	var has_checkpoint := manager.newest_slot_of_this_voyage() != -1
	manager.free()
	if not has_checkpoint:
		_death_body.text = "This voyage has no checkpoint yet.\nStand again on Port Royal sand."
	elif _ship_lost:
		_death_body.text = "She took her captain with her.\nStart again from your last checkpoint."
	else:
		_death_body.text = "The sea does not mourn. Stand again on Port Royal sand,\nor load your last checkpoint."
	_death_continue_btn.visible = not _ship_lost or not has_checkpoint
	_death_continue_btn.text = "STAND AGAIN"
	_death_load_btn.visible = has_checkpoint
	_death_load_btn.text = "LOAD CHECKPOINT"
	_death_older_btn.text = "OLDER CHECKPOINTS"
	var shown := _shown_death_buttons()
	for i in shown.size():
		shown[i].text = "[%d] %s" % [i + 1, shown[i].text]
		shown[i].focus_neighbor_left = shown[i].get_path_to(shown[maxi(i - 1, 0)])
		shown[i].focus_neighbor_right = shown[i].get_path_to(shown[mini(i + 1, shown.size() - 1)])
	_death_body.text += "\n[Enter] to confirm"
	_death_panel.visible = true
	get_tree().create_timer(DEATH_FOCUS_DELAY).timeout.connect(_focus_death_buttons)


## In the order of their number keys.
func _shown_death_buttons() -> Array[Button]:
	var shown: Array[Button] = []
	for button: Button in [_death_continue_btn, _death_load_btn, _death_older_btn]:
		if button.visible:
			shown.append(button)
	return shown


func _focus_death_buttons() -> void:
	if not _death_panel.is_visible_in_tree():
		return
	DialoguePanel.walk_list(_death_panel, DialoguePanel.get_chosen(_death_panel))


## A menu opened from the death screen stands alone.
func _clear_death_screen_for_menus() -> void:
	(_death_panel.get_parent() as CanvasLayer).visible = not (pause_menu and pause_menu.is_open()) \
			and not (_autosave_menu and _autosave_menu.is_open())


## A talk he fell in waits out of sight behind the death screen.
func _show_open_talks(shown: bool) -> void:
	for talker in get_open_dialogue_directors():
		for part in ["dialogue_panel", "dialogue_layer", "dialog", "panel"]:
			var panel = get_node(talker).get(part)
			if panel:
				panel.visible = shown


func _restore_gameplay_layers() -> void:
	for layer in _hidden_on_death:
		if is_instance_valid(layer):
			layer.show()
	_hidden_on_death.clear()


func _continue_after_death() -> void:
	if _death_panel:
		_death_panel.visible = false
	_restore_gameplay_layers()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var start_island := islands.get(starting_island) as Island
	if not start_island or not is_instance_valid(player):
		return
	# An offer made before he fell is back on the screen, with buttons to click.
	if WorldMapUI.someone_talks(player):
		_show_open_talks(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var shore_x := start_island.definition.island_size * 0.40
	var y := 1.2
	if start_island.builder and start_island.builder.terrain_generator:
		y = Grounding.mesh_height(start_island.builder.terrain_generator, shore_x, 1.5) + 0.08
	player.revive()
	player.global_position = start_island.position + Vector3(shore_x, y, 1.5)
	player.velocity = Vector3.ZERO
	player.is_swimming = false
	player.visible = true
	player.collision_layer = 2
	player.collision_mask = 1
	player.set_physics_process(true)
	player_aboard = false
	if player.camera_pivot and player.camera_pivot.has_method("set_sailing_mode"):
		player.camera_pivot.set_sailing_mode(false)
	if is_instance_valid(player_ship):
		player_ship.is_player_controlled = false
		player_ship.current_sail = 0.0
	if is_instance_valid(player_ship):
		# No checkpoint to go back to: she lies repaired at the anchorage.
		if _ship_lost:
			player_ship.full_repair()
		if player_ship.is_anchored:
			player_ship.toggle_anchor()
		_store_ship_at_berth(player_ship, 0)
	_ship_lost = false
	Events.player_respawned.emit()


func _load_checkpoint_after_death() -> void:
	if _death_panel:
		_death_panel.visible = false
	_restore_gameplay_layers()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var manager := SaveManager.new()
	if manager.load_game(manager.newest_slot_of_this_voyage()):
		# Reload scene so world state matches the checkpoint cleanly.
		GameState.pending_node_save_data = manager.get_save_info(0)
		get_tree().reload_current_scene()
	else:
		_continue_after_death()
	manager.free()


func _open_autosaves_after_death() -> void:
	if _autosave_menu == null:
		_autosave_menu = AutosaveMenu.new()
		_autosave_menu.name = "AutosaveMenu"
		add_child(_autosave_menu)
		_autosave_menu.visibility_changed.connect(_clear_death_screen_for_menus)
		_autosave_menu.closed.connect(_focus_death_buttons)
	_autosave_menu.open_menu()


func get_island(id: String) -> Island:
	return islands.get(id) as Island

func get_island_at_position(pos: Vector3) -> Island:
	var closest: Island
	var closest_dist := INF
	for island in islands.values():
		var d := (island as Island).global_position.distance_squared_to(pos)
		if d < closest_dist:
			closest_dist = d
			closest = island as Island
	return closest


## A quest can replace an actor while the surface is streamed out. Keep the
## latest story state for resurfacing without showing the cast underwater.
func set_surface_actor_visible(actor: Node3D, shown: bool) -> void:
	if actor.has_meta(&"SurfaceActorHidden"):
		actor.set_meta(&"SurfaceActorHidden", not shown)
	else:
		actor.visible = shown


func set_surface_detail_visible(enabled: bool) -> void:
	# Underwater fog cannot usefully show settlement dressing, foliage, distant
	# horizon props, or land wildlife. Stream those render trees out while diving
	# but retain each island terrain mesh/collider and all maritime silhouettes.
	for island_value in islands.values():
		var island := island_value as Island
		if not is_instance_valid(island):
			continue
		var content := island.get_node_or_null("Content")
		if content == null:
			continue
		for child in content.get_children():
			if child is MeshInstance3D or String(child.name) == "TerrainCollision":
				continue
			if child is Node3D:
				var surface_detail := child as Node3D
				if enabled:
					if not child.has_meta("SurfaceDetailHidden"):
						continue
					surface_detail.visible = not bool(child.get_meta("SurfaceDetailHidden", false))
					child.remove_meta("SurfaceDetailHidden")
				else:
					if not child.has_meta("SurfaceDetailHidden"):
						child.set_meta("SurfaceDetailHidden", not surface_detail.visible)
					surface_detail.visible = false
	for node_name in ["TownPopulation", "SyntySandboxDressing", "WildlifeDirector", "ShipsDogDirector", "HorizonSkyDirector"]:
		var detail := get_node_or_null(node_name)
		if not is_instance_valid(detail):
			continue
		var streamed_details: Array[Node3D] = []
		if detail is Node3D:
			streamed_details.append(detail as Node3D)
		else:
			for child in detail.get_children():
				if child is Node3D:
					streamed_details.append(child as Node3D)
		for surface_detail in streamed_details:
			if enabled:
				if not surface_detail.has_meta("SurfaceDetailHidden"):
					continue
				surface_detail.visible = not bool(surface_detail.get_meta("SurfaceDetailHidden", false))
				surface_detail.remove_meta("SurfaceDetailHidden")
			else:
				if not surface_detail.has_meta("SurfaceDetailHidden"):
					surface_detail.set_meta("SurfaceDetailHidden", not surface_detail.visible)
				surface_detail.visible = false
	if enabled:
		for actor in _submerged_actors:
			if is_instance_valid(actor) and actor.has_meta("SurfaceActorHidden"):
				actor.visible = not bool(actor.get_meta("SurfaceActorHidden"))
				actor.remove_meta("SurfaceActorHidden")
		_submerged_actors.clear()
		return

	# Directors also spawn actors outside the streamed island content.
	for actor_type in ["StoryNPC", "CombatPirate", "BossEnemy"]:
		for actor in find_children("*", actor_type, true, false):
			if actor == player or not actor is Node3D:
				continue
			var surface_actor := actor as Node3D
			if not surface_actor.has_meta("SurfaceActorHidden"):
				surface_actor.set_meta("SurfaceActorHidden", not surface_actor.visible)
				_submerged_actors.append(surface_actor)
			surface_actor.visible = false


func get_nearby_fishing_activity() -> FishingActivity:
	if not is_instance_valid(player):
		return null
	var closest: FishingActivity
	var closest_distance := INF
	for activity in fishing_activities:
		if not is_instance_valid(activity):
			continue
		var distance := player.global_position.distance_to(activity.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = activity
	return closest if closest and closest_distance <= closest.interaction_range else null


func get_active_fishing_activity() -> FishingActivity:
	for activity in fishing_activities:
		if is_instance_valid(activity) and activity.is_active():
			return activity
	return null


func get_fishing_activity_for_island(island_id: String) -> FishingActivity:
	for activity in fishing_activities:
		if is_instance_valid(activity) and String(activity.get_meta("island_id", "")) == island_id:
			return activity
	return null


## Counters, stalls and passers-by up to this rank (GuidanceSystem) stay silent: E is answered before it reaches them.
func get_silent_prompt_rank() -> int:
	var at_the_yard: bool = campaign_director and is_instance_valid(campaign_director.shipyard) and campaign_director.shipyard.can_interact()
	if at_the_yard or is_key_taken_before(market_stall_director):
		return 88
	if appearance_shop_director and appearance_shop_director.takes_interact():
		return 87
	if mentor_director and mentor_director.takes_interact():
		return 86
	return 0


## True where someone _unhandled_input() asks earlier than the asker takes E: the asker's own label then stays hidden.
func is_key_taken_before(asker: Node) -> bool:
	if _key_frame != Engine.get_process_frames():
		_key_frame = Engine.get_process_frames()
		_find_key_taker()
	var place := _key_hosts.find(asker)
	return _key_taker < (_key_hosts.size() if place < 0 else place)


func _find_key_taker() -> void:
	var lesson_first: bool = mentor_director != null and mentor_director.should_prioritize_nearby_mentor()
	var rod := get_nearby_fishing_activity()
	_key_hosts = [rod if rod and rod.is_active() else null, sandbox_toys_director, dinghy_director, harbor_craft_director, get_node_or_null("ShipsDogDirector"), coldwater_curse_director, faction_quest_director,
			faction_work_director, side_story_director, long_vision_director, armoury_director, faction_leader_director,
			crew_recruitment_director, resident_quest_director, tortuga_hub_director, mentor_director if lesson_first else null,
			livelihood_system, sandbox_reaction_system, safehouse_director, market_stall_director, appearance_shop_director, rod, mentor_director]
	# A host may ask is_key_taken_before() itself: nobody ahead of it took the key, or this would have stopped.
	_key_taker = _key_hosts.size()
	for place in _key_hosts.size():
		if _key_hosts[place] and _key_hosts[place].takes_interact():
			_key_taker = place
			return


## E goes to a small boat first, so nothing beside one may name the key. Empty when no boat takes it.
func get_boat_taking_interact() -> String:
	if dinghy_director and dinghy_director.takes_interact():
		return "DINGHY"
	if harbor_craft_director and harbor_craft_director.takes_interact():
		return "LAUNCH"
	return ""


func get_nearby_claimable_prize():
	if not is_instance_valid(player):
		return null
	for prize in legendary_prize_ships:
		if is_instance_valid(prize) and prize.can_be_captured(player.global_position):
			return prize
	return null


## A seized prize the player left behind, by dying or by switching ships.
func get_nearby_left_prize():
	if player_aboard or not is_instance_valid(player):
		return null
	var ship_distance := player.global_position.distance_to(player_ship.global_position) if is_instance_valid(player_ship) else INF
	for prize in legendary_prize_ships:
		if not is_instance_valid(prize) or prize == player_ship or not prize.is_captured or prize.is_registered:
			continue
		var distance: float = player.global_position.distance_to(prize.global_position)
		if distance <= prize.capture_distance and distance < ship_distance:
			return prize
	return null


func get_nearest_legendary_prize(maximum_distance: float = INF):
	if not is_instance_valid(player):
		return null
	var closest = null
	var closest_distance := maximum_distance
	for prize in legendary_prize_ships:
		if not is_instance_valid(prize) or prize.is_captured:
			continue
		var distance := player.global_position.distance_to(prize.global_position)
		if distance < closest_distance:
			closest = prize
			closest_distance = distance
	return closest
