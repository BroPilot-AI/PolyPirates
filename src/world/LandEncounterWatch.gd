class_name LandEncounterWatch
extends RefCounted
## Reads the world for street encounters: where the captain is, who holds the
## ground, what they are known for, and whether the moment is quiet enough.

const FACTION_NAMES: Dictionary = {
	&"navy": "the Crown Navy", &"french": "the French Colonial", &"pirates": "the Free Captains",
	&"merchants": "the Merchant Compact", &"islanders": "the Islander Clans", &"player": "your own crew",
}
const ISLAND_FORTS: Dictionary = {&"fortaleza": &"fortaleza_citadel", &"skull_cove": &"skull_cove_battery"}
const TAM_PORTS: Array[StringName] = [&"port_royal", &"tortuga"]
const FEARED_STARS := 3
const FEARED_PIRATE_REP := 30
const FEARED_MORALITY := -40
const NIGHT_FALLS := 0.72
const DAY_BREAKS := 0.22
const CALM_SECONDS := 6.0
const HOSTILE_RANGE := 25.0
const PATROL_RANGE := 55.0
const JUSTICE_RANGE := 25.0

var world: WorldGame
var _director: Node
var _since_hurt := CALM_SECONDS


func _init(owner_world: WorldGame, director: Node) -> void:
	world = owner_world
	_director = director


func tick(delta: float) -> void:
	_since_hurt += delta


func note_hurt() -> void:
	_since_hurt = 0.0


func current_island() -> Island:
	return LandEncounterGround.island_under(world, world.player.global_position)


func day_number() -> int:
	return floori(world.day_night.completed_cycles + world.day_night.time_of_day - DAY_BREAKS)


func holder_of(island_id: StringName) -> StringName:
	var fort: StringName = ISLAND_FORTS.get(island_id, &"")
	if fort != &"" and FortCaptureCatalog.is_player_held(fort):
		return &"player"
	return GameState.campaign_state.get_island_owner(island_id)


## Everything an encounter's conditions and text can refer to.
func context(island: Island) -> Dictionary:
	var state = GameState.campaign_state
	var story = GameState.story_state
	var id := StringName(island.definition.island_id)
	var holder := holder_of(id)
	var turf := holder != &"neutral"
	var hostile := turf and holder != &"player" and GarrisonLoadout.patrol_is_hostile_to_player(holder)
	var owner_rep: int = state.get_reputation(holder) if holder in state.FACTION_IDS else 0
	var stars: int = HeatLedger.heat_stars(state.navy_heat)
	var time: float = world.day_night.time_of_day
	return {
		"island_id": id, "island_name": island.definition.display_name,
		"holder": holder, "faction": FACTION_NAMES.get(holder, ""),
		"turf": turf, "owner_hostile": hostile, "owner_rep": owner_rep,
		"patrol_waiting": hostile and _patrol_near(world.player.global_position),
		"navy_or_minor": holder == &"navy" or island.definition.is_minor,
		"night": time >= NIGHT_FALLS or time < DAY_BREAKS, "hour": world.day_night.get_time_hour(),
		"stars": stars, "gold": GameState.gold,
		"feared": stars >= FEARED_STARS or state.get_reputation(&"pirates") >= FEARED_PIRATE_REP \
				or story.morality <= FEARED_MORALITY,
		"has_cloth": GameState.has_item("cloth"), "has_food": GameState.has_item("food"),
		"tam_here": id in TAM_PORTS or holder == &"neutral",
		"tam_kindness": int(story.get_flag(&"tam_kindness", 0)),
		"tam_kicked": bool(story.get_flag(&"tam_kicked", false)), "tam_paid": bool(story.get_flag(&"tam_paid", false)),
		"letter": "", "yours": false,
	}


func is_ui_open() -> bool:
	return world.get_node("PirateLogbook").is_open or world.get_node("WorldMap").is_open


## A captain on their feet, on land, with nothing else going on.
func is_quiet() -> bool:
	var player := world.player
	if not is_instance_valid(player) or player._is_dead or world.player_aboard or not player.is_on_land():
		return false
	return GameState.story_state.get_flag(&"opening_complete", false) and _since_hurt >= CALM_SECONDS \
			and not is_ui_open() and not _world_is_busy() and not _hostile_near(player.global_position)


func _world_is_busy() -> bool:
	if world.turf_director and world.turf_director.is_in_uproar():
		return true
	for child in world.get_children():
		if child != _director and child.get("dialogue_open") == true:
			return true
	for craft in [world.dinghy_director, world.harbor_craft_director]:
		if craft and craft.is_active():
			return true
	var customs = world.sandbox_reaction_system
	if world.prize_confrontation_open or is_instance_valid(world.captain_opponent) \
			or (customs and customs.dialogue and customs.dialogue.visible) \
			or (world.interior_director and world.interior_director.get_service_interior()):
		return true
	if _fort_assault_here():
		return true
	var condemned = world.justice_director.condemned_npc if world.justice_director else null
	return is_instance_valid(condemned) \
			and condemned.global_position.distance_to(world.player.global_position) < JUSTICE_RANGE


## An assault someone gave up on stays open, so only the fort on this island counts.
func _fort_assault_here() -> bool:
	var island := current_island()
	var fort: StringName = ISLAND_FORTS.get(StringName(island.definition.island_id), &"") if island else &""
	return fort != &"" and not String(GameState.story_state.get_flag(FortCaptureCatalog.stage_flag_key(fort), "idle")) in ["idle", "held"]


func _hostile_near(at: Vector3) -> bool:
	for enemy in world.get_tree().get_nodes_in_group("enemies"):
		if enemy.get("combat_enabled") == true and enemy.get("is_defeated") != true \
				and enemy.global_position.distance_to(at) <= HOSTILE_RANGE \
				and (not enemy.has_method("_wants_player_fight") or enemy._wants_player_fight()):
			return true
	return false


func _patrol_near(at: Vector3) -> bool:
	for enemy in world.get_tree().get_nodes_in_group("enemies"):
		if enemy.has_meta("war_patrol") and enemy.get("is_defeated") != true \
				and enemy.global_position.distance_to(at) <= PATROL_RANGE:
			return true
	return false
