class_name LandmarkCalloutDirector
extends Node

## Lookout barks when islands, minor sites, legendary prizes, or storm fronts
## come into view; one-liners on anchor, breach, and prize capture.

const Catalog := preload("res://src/crew/LandmarkCalloutCatalog.gd")
const LegendaryCatalog := preload("res://src/ship/LegendaryShipCatalog.gd")
const MinorCatalog := preload("res://src/world/MinorSiteCatalog.gd")

const SCAN_INTERVAL := 2.4
const LINE_HOLD := 3.6
const ISLAND_RANGE := 165.0
const MINOR_RANGE := 95.0
const PRIZE_RANGE := 120.0
const CALLOUT_COOLDOWN := 90.0

var world: WorldGame
var _scan_timer: float = 1.0
var _caption: Label3D
var _line_timer: float = 0.0
var _last_breach: int = 0
var _was_anchored: bool = false
var _seen_prizes: Dictionary = {} ## prize_id -> true when callout fired this session
var _cooldown_until: Dictionary = {} ## key -> Time.get_ticks_msec()


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_caption = Label3D.new()
	_caption.name = "LandmarkCalloutCaption"
	_caption.add_to_group(&"far_label")
	_caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_caption.font_size = 24
	_caption.outline_size = 8
	_caption.no_depth_test = true
	_caption.modulate = Color(0.85, 0.95, 1.0)
	_caption.visible = false
	world.add_child(_caption)
	if is_instance_valid(world.player_ship):
		_last_breach = world.player_ship.breach_count
		_was_anchored = world.player_ship.is_anchored


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_advance_caption(delta)
	if not _can_callout():
		return
	_check_state_events()
	_scan_timer -= delta
	if _scan_timer > 0.0:
		return
	_scan_timer = SCAN_INTERVAL
	_scan_landmarks()


func _can_callout() -> bool:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return false
	var dialogue_open := not world.get_open_dialogue_directors().is_empty()
	var encounter_active := false
	if world.sea_encounter_director and world.sea_encounter_director.has_method("get_active_encounter_id"):
		encounter_active = world.sea_encounter_director.get_active_encounter_id() != &""
	return not Catalog.should_suppress(dialogue_open, encounter_active)


func _check_state_events() -> void:
	var ship: Ship = world.player_ship
	if ship.breach_count > _last_breach:
		_try_state(&"breach")
	_last_breach = ship.breach_count
	if ship.is_anchored != _was_anchored:
		_try_state(&"anchor_down" if ship.is_anchored else &"anchor_up")
	_was_anchored = ship.is_anchored
	# Newly disabled-or-captured legendary prizes within range.
	for prize in world.legendary_prize_ships:
		if not is_instance_valid(prize):
			continue
		var pid := StringName(prize.prize_id) if "prize_id" in prize else &""
		if pid == &"" or _seen_prizes.get(pid, false):
			continue
		if bool(prize.get("is_captured")) or bool(prize.get("is_disabled")):
			if Catalog.is_in_view_range(ship.global_position, prize.global_position, PRIZE_RANGE):
				_seen_prizes[pid] = true
				_show_line(Catalog.state_callout(&"prize"))
				return


func _scan_landmarks() -> void:
	var ship: Ship = world.player_ship
	var origin := ship.global_position
	# Storm first — rare and urgent.
	var weather = world.get_node_or_null("Weather")
	if weather and int(weather.current_weather) == 3: # Weather.WeatherType.STORM
		if _try_emit(&"storm", Catalog.state_callout(&"storm")):
			return
	# Named islands.
	for island_id in world.islands.keys():
		var island = world.islands[island_id]
		if not is_instance_valid(island):
			continue
		var target: Vector3 = island.global_position
		if island.has_method("get_settlement_center_world"):
			target = island.get_settlement_center_world()
		if not Catalog.is_in_view_range(origin, target, ISLAND_RANGE):
			continue
		var def = island.definition
		var display := String(def.display_name) if def else String(island_id)
		var key := "island_%s" % String(island_id)
		if _try_emit(key, Catalog.island_callout(StringName(island_id), display)):
			return
	# Minor sites (even undiscovered — silhouette callout uses kind/flavor).
	if world.minor_site_director and world.minor_site_director.has_method("get_site_position"):
		for site_id in MinorCatalog.get_site_ids():
			var pos: Vector3 = world.minor_site_director.get_site_position(site_id)
			if not Catalog.is_in_view_range(origin, pos, MINOR_RANGE):
				continue
			var entry := MinorCatalog.get_site(site_id)
			var line := Catalog.minor_site_callout(
				site_id,
				String(entry.get("display_name", "")),
				StringName(entry.get("kind", &"rock")),
			)
			if _try_emit("minor_%s" % String(site_id), line):
				return
	# Legendary hulls not yet called this session (sighting, not capture).
	for prize in world.legendary_prize_ships:
		if not is_instance_valid(prize):
			continue
		if bool(prize.get("is_captured")):
			continue
		var pid := StringName(prize.prize_id) if "prize_id" in prize else &""
		if pid == &"":
			continue
		if not Catalog.is_in_view_range(origin, prize.global_position, PRIZE_RANGE):
			continue
		var ship_name := String(prize.ship_name) if "ship_name" in prize else String(LegendaryCatalog.get_ship(pid).get("ship_name", ""))
		var key := "legend_%s" % String(pid)
		if _try_emit(key, Catalog.legendary_callout(ship_name)):
			return


func _try_state(state: StringName) -> void:
	var line := Catalog.state_callout(state)
	if line.is_empty():
		return
	_try_emit("state_%s" % String(state), line)


func _try_emit(key: String, line: String) -> bool:
	if line.is_empty():
		return false
	var now := Time.get_ticks_msec()
	var until := int(_cooldown_until.get(key, 0))
	if now < until:
		return false
	if _caption.visible:
		return false
	_cooldown_until[key] = now + int(CALLOUT_COOLDOWN * 1000.0)
	GameState.story_state.set_flag(&"landmark_callout_last", key)
	GameState.story_state.set_flag(
		&"landmark_callout_count",
		int(GameState.story_state.get_flag(&"landmark_callout_count", 0)) + 1
	)
	_show_line(line)
	return true


func _show_line(line: String) -> void:
	_caption.text = line
	_caption.visible = true
	_line_timer = LINE_HOLD
	_follow_ship()


func _advance_caption(delta: float) -> void:
	if not _caption.visible:
		return
	_line_timer -= delta
	_follow_ship()
	if _line_timer <= 0.0:
		_caption.visible = false


func _follow_ship() -> void:
	if is_instance_valid(world.player_ship):
		_caption.global_position = world.player_ship.global_position + Vector3(0.0, 7.2, 0.0)
