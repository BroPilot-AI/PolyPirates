class_name PirateHunterDirector
extends Node

## Escalating hunter arc: probe (sea encounter) → ambush hull → boardable showdown.

const Catalog := preload("res://src/sandbox/PirateHunterCatalog.gd")
const Heat := preload("res://src/sandbox/HeatLedger.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TrafficCatalog := preload("res://src/ship/SeaTrafficCatalog.gd")
const TRAFFIC_SHIP_SCENE := preload("res://src/ship/SeaTrafficShip.tscn")

const AMBUSH_CHECK_INTERVAL := 40.0
const AMBUSH_RANGE := 160.0

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var hunter_ship: SeaTrafficShip
var _ambush_timer: float = 18.0
var _showdown_ready: bool = false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_sync_from_probe_flags()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _can_board_showdown():
		_open_showdown()
		return true
	return false


func is_active() -> bool:
	return dialogue_open or Catalog.get_stage() in [&"ambush", &"showdown", &"setback"]


func get_objective_text() -> String:
	match Catalog.get_stage():
		&"probe_seen":
			return "HUNTER — A PROBE HAS YOUR MEASURE"
		&"ambush":
			return "HUNTER — %s HUNTS YOUR WAKE" % Catalog.SHIP_NAME.to_upper()
		&"showdown":
			if not is_instance_valid(hunter_ship):
				return "HUNTER — VANE WILL RETURN"
			return "HUNTER — BOARD %s AND FACE VANE" % Catalog.SHIP_NAME.to_upper()
		&"setback":
			return "HUNTER — VANE WILL RETURN"
	return ""


func get_status_text() -> String:
	var stage := Catalog.get_stage()
	if stage == &"":
		return ""
	return "Silas Vane: %s" % String(stage).replace("_", " ")


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_sync_from_probe_flags()
	_ambush_timer -= delta
	if _ambush_timer <= 0.0:
		_ambush_timer = AMBUSH_CHECK_INTERVAL
		_try_spawn_ambush()
	_tick_showdown_gate()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"showdown":
		if key == KEY_1:
			_resolve(&"spare")
			get_viewport().set_input_as_handled()
		elif key == KEY_2:
			_resolve(&"kill")
			get_viewport().set_input_as_handled()
		elif key == KEY_3:
			_resolve(&"turn")
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE:
			_close()
			get_viewport().set_input_as_handled()
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _sync_from_probe_flags() -> void:
	if Catalog.is_resolved():
		return
	var piracy := int(GameState.story_state.get_flag(&"piracy_count", 0))
	if not Catalog.meets_infamy(GameState.story_state.morality, GameState.campaign_state.navy_heat, piracy):
		return
	if bool(GameState.story_state.get_flag(&"hunter_probe_defied", false)):
		Catalog.advance_from_probe(true)
	elif bool(GameState.story_state.get_flag(&"hunter_probe_evaded", false)):
		Catalog.advance_from_probe(false)
	elif Catalog.get_stage() == &"dormant" and Catalog.meets_infamy(
		GameState.story_state.morality, GameState.campaign_state.navy_heat, piracy
	):
		# Infamy high enough that probe may roll via sea encounters; mark awareness.
		pass


func _try_spawn_ambush() -> void:
	if Catalog.is_resolved():
		return
	var stage := Catalog.get_stage()
	if stage not in [&"ambush", &"showdown", &"setback", &"probe_seen"]:
		# Auto-promote to ambush when infamy is extreme without needing probe.
		var piracy := int(GameState.story_state.get_flag(&"piracy_count", 0))
		if Catalog.meets_infamy(GameState.story_state.morality, GameState.campaign_state.navy_heat, piracy) \
				and GameState.campaign_state.navy_heat >= 45:
			Catalog.set_stage(&"ambush")
			stage = &"ambush"
		else:
			return
	if is_instance_valid(hunter_ship):
		return
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return
	if not world.get_open_dialogue_directors().is_empty():
		return
	_spawn_hunter_ship(stage == &"setback")
	if stage == &"showdown" and is_instance_valid(hunter_ship):
		hunter_ship.stats.current_hp = ceili(hunter_ship.stats.max_hp * hunter_ship.disabled_threshold_ratio)
		hunter_ship.restore_as_disabled()
		hunter_ship.freeze = true
		hunter_ship.set_physics_process(false)
		hunter_ship.place_frozen_at_route_waterline(hunter_ship.global_position)


func _spawn_hunter_ship(scarred: bool) -> void:
	var profile := TrafficCatalog.get_profile(Catalog.PROFILE_ID)
	if profile.is_empty():
		profile = {
			"role": &"navy",
			"faction": &"navy",
			"display_name": Catalog.SHIP_NAME,
		}
	profile = profile.duplicate(true)
	profile["display_name"] = "%s — %s%s" % [Catalog.SHIP_NAME, Catalog.HUNTER_NAME, " (Scarred)" if scarred else ""]
	profile["role"] = &"navy"
	profile["faction"] = &"navy"
	var player_ship: Ship = world.player_ship
	var forward := player_ship.get_forward_direction() if player_ship.has_method("get_forward_direction") else -player_ship.global_transform.basis.z
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var origin := player_ship.find_open_water(lateral * 40.0 - forward * 110.0)
	if not origin.is_finite():
		return
	var route: Array[Vector3] = [
		origin,
		player_ship.global_position + forward * 40.0,
		player_ship.global_position - forward * 80.0,
	]
	hunter_ship = TRAFFIC_SHIP_SCENE.instantiate() as SeaTrafficShip
	if hunter_ship == null:
		return
	world.add_child(hunter_ship)
	hunter_ship.configure(Catalog.PROFILE_ID, profile, route)
	hunter_ship.global_position = origin
	hunter_ship.rotation.y = atan2(route[1].x - origin.x, route[1].z - origin.z)
	hunter_ship.hostile_by_default = true
	hunter_ship.disable_instead_of_sink = true
	hunter_ship.disabled_threshold_ratio = 0.2
	hunter_ship.set_meta("pirate_hunter", true)
	hunter_ship.set_meta("hunter_scarred", scarred)
	if hunter_ship.has_method("set_combat_target"):
		hunter_ship.set_combat_target(player_ship, &"pirate_hunter")
	if scarred and hunter_ship.stats:
		hunter_ship.stats.current_hp = maxi(int(hunter_ship.stats.max_hp * 0.65), 80)
	# Bomb fuse attachment (Initiative 9) — Blackbeard-style dressing only.
	var bomb_path := "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bomb_Attachment_01.tscn"
	if ResourceLoader.exists(bomb_path):
		var bomb_scene := load(bomb_path) as PackedScene
		if bomb_scene:
			var fuse := bomb_scene.instantiate() as Node3D
			if fuse:
				hunter_ship.add_child(fuse)
				fuse.position = Vector3(0.0, 3.2, 1.5)
				fuse.scale = Vector3.ONE * 0.8
	Catalog.set_stage(&"ambush")
	Heat.push_score_event(&"hunter", "%s of %s is on the hunt" % [Catalog.HUNTER_NAME, Catalog.SHIP_NAME])
	Events.toast_requested.emit("PIRATE HUNTER", "%s cuts your wake" % Catalog.SHIP_NAME)


func _tick_showdown_gate() -> void:
	if not is_instance_valid(hunter_ship):
		return
	# Soften then board: low HP enables showdown.
	if hunter_ship.stats and hunter_ship.stats.current_hp <= maxi(int(hunter_ship.stats.max_hp * 0.2), 40):
		Catalog.advance_to_showdown()
		_showdown_ready = true
		if hunter_ship.has_method("mark_mission_disabled"):
			hunter_ship.mark_mission_disabled()
		elif "is_disabled" in hunter_ship:
			hunter_ship.is_disabled = true
	# If hunter sinks without showdown, treat as setback.
	if not is_instance_valid(hunter_ship) or (hunter_ship.stats and hunter_ship.stats.current_hp <= 0):
		if not Catalog.is_resolved() and Catalog.get_stage() != &"showdown":
			Catalog.apply_setback()
			hunter_ship = null


func _can_board_showdown() -> bool:
	if Catalog.get_stage() != &"showdown" and not _showdown_ready:
		return false
	if not is_instance_valid(hunter_ship) or not is_instance_valid(world.player):
		return false
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	return tracker.global_position.distance_to(hunter_ship.global_position) <= 22.0


func _open_showdown() -> void:
	Catalog.advance_to_showdown()
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"showdown"
	var setbacks := int(GameState.story_state.get_flag(&"pirate_hunter_setbacks", 0))
	dialogue_panel.show_message(
		Catalog.HUNTER_NAME.to_upper(),
		Catalog.showdown_intro(setbacks),
		"Spare him, end him, or turn him to the Crown.",
		["1  SPARE", "2  KILL", "3  TURN TO CROWN"],
	)


func _resolve(outcome: StringName) -> void:
	var delta := Catalog.resolve_showdown(outcome)
	if delta.is_empty():
		_close()
		return
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, "hunter_%s" % String(outcome))
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "hunter")
	for faction_id: StringName in [&"navy", &"pirates"]:
		var amount := int(delta.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var heat := int(delta.get("heat", 0))
	if heat > 0:
		Heat.add_heat_with_crime(heat, &"hunter", "Killed pirate hunter Silas Vane")
	elif heat < 0:
		GameState.campaign_state.reduce_navy_heat(-heat)
	var gold := int(delta.get("gold", 0))
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)
	Catalog.set_stage(StringName(delta.get("stage", &"resolved_spare")))
	GameState.story_state.set_flag(&"pirate_hunter_outcome", String(outcome))
	Heat.push_score_event(&"hunter", "Silas Vane: %s" % String(outcome))
	Events.checkpoint_requested.emit("Hunter faced")
	if is_instance_valid(hunter_ship):
		hunter_ship.queue_free()
		hunter_ship = null
	_showdown_ready = false
	dialogue_mode = &"message"
	var lines := {
		&"spare": "Vane lives. He will not thank you — but the ports will whisper mercy.",
		&"kill": "Vane falls. The Reckoning is a prize of silence and blood gold.",
		&"turn": "Vane is chained for the Crown. Heat falls; Free Captains spit.",
	}
	dialogue_panel.show_message("HUNTER ARC", String(lines.get(outcome, "Done.")), "[Enter] Continue")


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "PirateHunterDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
