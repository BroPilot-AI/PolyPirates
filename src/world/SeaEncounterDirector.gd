class_name SeaEncounterDirector
extends Node

## RDR2-style paced open-water encounters. Uses SeaEncounterCatalog for rules,
## DialoguePanel for forks, and light physical props near the player ship.

const Catalog := preload("res://src/world/SeaEncounterCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CRATE_SCENE := "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Covered_01.tscn"
const COMBAT := [&"navy_pirate_skirmish", &"pirate_hunter_probe"]
var navy: SeaTrafficShip
var privateer: SeaTrafficShip
var pursuer: SeaTrafficShip

## Seconds between eligible rolls while sailing open water (Port Royal→Tortuga scale).
const COOLDOWN_BASE := 95.0
const ROLL_INTERVAL := 18.0
const Recovery := preload("res://src/world/SeaRecovery.gd")
const RECOVERY_KEY := &"sea_recovery"
const LEAVE_DISTANCE := 155.0
var recovery: Recovery

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _cooldown: float = 40.0
var _roll_timer: float = 12.0
var _active_id: StringName = &""
var _prop_root: Node3D
var _rng := RandomNumberGenerator.new()


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_rng.seed = 4242
	_build_dialogue()
	Events.player_died.connect(_abandon)
	Events.ship_sank.connect(_on_sunk)
	Events.ship_damaged.connect(_on_damage)
	var saved = GameState.story_state.get_flag(RECOVERY_KEY, {})
	if saved is Dictionary and saved.get("id") in Recovery.KINDS and saved.get("at") is Vector3:
		var step := int(saved.get("step", -1))
		if step == -1 or (step == 0 and saved.id == &"cargo_field") or (saved.id == &"burning_merchant" and step in [0, 1]):
			_active_id = saved.id
			_make_recovery(saved.at, step)


func _on_sunk(ship: Node) -> void:
	if ship == world.player_ship or ship == navy or ship == privateer or ship == pursuer:
		_abandon()


func _abandon() -> void:
	if _active_id != &"":
		_finish_without_choice()


func _make_recovery(at: Vector3, step: int) -> void:
	recovery = Recovery.new()
	_prop_root = recovery
	world.add_child(recovery)
	recovery.setup(_active_id, at, step)
	_save_recovery()


func _save_recovery() -> void:
	GameState.story_state.set_flag(RECOVERY_KEY, {"id": _active_id, "at": recovery.global_position, "step": recovery.choice})


func target() -> Vector3:
	if is_instance_valid(pursuer):
		return pursuer.global_position
	if is_instance_valid(navy):
		return navy.global_position
	if is_instance_valid(recovery) and is_instance_valid(recovery.contact):
		return recovery.contact.global_position
	return _prop_root.global_position if is_instance_valid(_prop_root) else Vector3.ZERO


func guidance() -> Dictionary:
	if _active_id in COMBAT:
		var help := "Land a hit on either ship to aid its opponent. Sail away to stay neutral."
		if is_instance_valid(pursuer):
			help = "Return fire or open a 155 m gap. Range %d m." % roundi(pursuer.global_position.distance_to(world.player_ship.global_position))
		return {"objective": Catalog.get_encounter(_active_id).title, "status": help, "tier": &"sailing", "position": target()}
	if not is_instance_valid(recovery) or not is_instance_valid(recovery.contact):
		return {}
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	if not is_instance_valid(tracker):
		return {}
	var gap := tracker.global_position.distance_to(target())
	var title := String(Catalog.get_encounter(_active_id).title)
	var action := recovery.hint(world.player_aboard, world.player.is_swimming, tracker.global_position)
	if world.player_aboard:
		action = "E launch dinghy" if world.player_ship.is_anchored else "E swim or X anchor to row"
	elif world.dinghy_director and world.dinghy_director.aboard_dinghy and not _near_prop():
		action = world.dinghy_director.get_status_text()
		return {"objective": "%s  •  %.0f m" % [title, gap], "status": action, "tier": &"side", "position": target()}
	return {"objective": "%s  •  %.0f m" % [title, gap], "status": action + "  •  Leave the area to pass", "tier": &"side", "position": target()}


func get_active_encounter_id() -> StringName:
	return _active_id


func get_cooldown() -> float:
	return _cooldown


func takes_interact() -> bool:
	return _active_id != &"" and _near_prop()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _active_id == &"":
		return false
	if not _near_prop() or DialoguePanel.is_any_open(get_tree()):
		return false
	if recovery and recovery.choice != Recovery.START:
		_finish_choice(recovery.choice)
		return true
	_open_active_dialogue()
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _active_id in COMBAT:
		_track_combat()
		return
	if _active_id != &"":
		var tracker: Node3D = world.player_ship if world.player_aboard else world.player
		if not is_instance_valid(tracker) or not is_instance_valid(_prop_root) or tracker.global_position.distance_to(_prop_root.global_position) > LEAVE_DISTANCE:
			_abandon()
		elif recovery:
			if not is_instance_valid(recovery.contact):
				_abandon()
			else:
				recovery.update_marker(tracker, world.player_aboard, world.player.is_swimming)
		_label_prop()
		return
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return
	_roll_timer -= delta
	if _roll_timer > 0.0:
		return
	_roll_timer = ROLL_INTERVAL
	_try_roll_encounter()


func force_roll_for_tests(seed_value: int) -> StringName:
	## Deterministic entry for unit/integration tests.
	var dist := _distance_from_nearest_port()
	var night := _is_night()
	var storm := _is_storm()
	var infamy := _has_infamy()
	var last := StringName(GameState.story_state.get_flag(&"sea_encounter_last", ""))
	if not Catalog.can_roll(true, dist, night, false, false, 0.0):
		return &""
	var chosen := Catalog.choose_encounter(seed_value, last, dist, night, storm, infamy)
	if chosen != &"":
		_begin_encounter(chosen)
	return chosen


func _try_roll_encounter() -> void:
	if world.sandbox_toys_director and world.sandbox_toys_director.course and not world.sandbox_toys_director.course.mode.is_empty():
		return
	var dist := _distance_from_nearest_port()
	var night := _is_night()
	var story_blocking := _story_blocking()
	var combat := _naval_combat_active()
	if combat and Catalog.can_roll(world.player_aboard, dist, night, story_blocking, false, _cooldown):
		_begin_encounter(&"navy_pirate_skirmish")
		return
	if not Catalog.can_roll(world.player_aboard, dist, night, story_blocking, combat, _cooldown):
		return
	var storm := _is_storm()
	var infamy := _has_infamy()
	var last := StringName(GameState.story_state.get_flag(&"sea_encounter_last", ""))
	var seed_value := int(GameState.story_state.get_flag(&"sea_encounter_count", 0)) * 97 \
		+ int(world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0) * 13 \
		+ int(dist)
	var chosen := Catalog.choose_encounter(seed_value, last, dist, night, storm, infamy)
	if chosen == &"":
		return
	if chosen == &"drifting_survivor" and (GameState.story_state.get_flag(&"encounter_survivor_saved", false) or GameState.campaign_state.is_quest_complete(&"a_light_at_leeward_grave")):
		return
	if chosen == &"message_bottle" and GameState.campaign_state.is_quest_complete(&"under_the_third_rib"):
		return
	_begin_encounter(chosen)


func _begin_encounter(encounter_id: StringName) -> void:
	if _active_id != &"" or Catalog.get_encounter(encounter_id).is_empty():
		return
	if encounter_id in COMBAT and not _find_combatants(encounter_id):
		return
	_clear_prop()
	_active_id = encounter_id
	_cooldown = COOLDOWN_BASE
	if encounter_id not in COMBAT:
		_spawn_prop_for(encounter_id)
		if not is_instance_valid(_prop_root):
			_clear_active()
			return
	var entry := Catalog.get_encounter(encounter_id)
	Events.toast_requested.emit("HORIZON EVENT", String(entry.get("title", encounter_id)))


func _spawn_prop_for(encounter_id: StringName) -> void:
	if not is_instance_valid(world.player_ship):
		return
	var ship: Ship = world.player_ship
	var forward := ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var at := ship.find_open_water(forward * 42.0 + lateral * 12.0)
	if not at.is_finite():
		return
	if encounter_id in Recovery.KINDS:
		at.y = 0.16
		_make_recovery(at, Recovery.START)
		return
	_prop_root = Node3D.new()
	_prop_root.name = "SeaEncounterProp"
	world.add_child(_prop_root)
	_prop_root.global_position = at
	_prop_root.global_position.y = -0.4
	var scene_path := CRATE_SCENE
	match encounter_id:
		&"becalmed_rival":
			scene_path = "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Rowing_01_Hull_Pirate.tscn"
		&"shark_frenzy":
			scene_path = CRATE_SCENE
	if ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed:
			var node := packed.instantiate() as Node3D
			if node:
				_prop_root.add_child(node)
				world._disable_visual_collisions(node)
	var label := Label3D.new()
	label.name = "Prompt"
	label.add_to_group(&"far_label")
	label.position = Vector3(0, 3.5, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.outline_size = 8
	label.no_depth_test = true
	_prop_root.add_child(label)
	_label_prop()


## The key is named only where it works.
func _label_prop() -> void:
	if not is_instance_valid(_prop_root) or not _prop_root.has_node("Prompt"):
		return
	var hint := ""
	if _near_prop():
		hint = "\n[E] APPROACH"
		var boat := world.get_boat_taking_interact()
		if recovery == null and boat:
			hint = "\nRAISE ANCHOR TO APPROACH" if world.player_aboard else "\nLEAVE THE %s BEHIND TO APPROACH" % boat
	(_prop_root.get_node("Prompt") as Label3D).text = "SEA ENCOUNTER" + hint


func _find_combatants(id: StringName) -> bool:
	if not world.sea_traffic:
		return false
	for ship: SeaTrafficShip in world.sea_traffic.ships:
		if not is_instance_valid(ship) or ship.is_mission_disabled() or ship.stats.current_hp <= 0:
			continue
		if ship.global_position.distance_to(world.player_ship.global_position) > 130:
			continue
		if id == &"pirate_hunter_probe" and ship.traffic_role == &"navy" and not ship.has_live_combat_target():
			pursuer = ship
			ship.set_combat_target(world.player_ship, &"horizon_pursuit")
			return true
		if id == &"navy_pirate_skirmish" and ship.has_live_combat_target() and ship.combat_target is SeaTrafficShip:
			var other := ship.combat_target as SeaTrafficShip
			if ship.faction_id == &"navy" and other.faction_id == &"pirates" and ship.global_position.distance_to(other.global_position) <= 95:
				navy = ship
				privateer = other
				return true
	return false


func _on_damage(amount: int, attacker: Node, victim: Node) -> void:
	if amount <= 0 or not is_instance_valid(world.player_ship) or attacker != world.player_ship:
		return
	if _active_id == &"navy_pirate_skirmish" and is_instance_valid(navy) and is_instance_valid(privateer):
		if victim == privateer or victim == navy:
			_finish_choice(0 if victim == privateer else 1)
	elif _active_id == &"pirate_hunter_probe" and victim == pursuer:
		_finish_choice(0)


func _track_combat() -> void:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		_abandon()
		return
	if _active_id == &"pirate_hunter_probe":
		if not is_instance_valid(pursuer) or pursuer.conflict_origin != &"horizon_pursuit":
			_abandon()
		elif pursuer.global_position.distance_to(world.player_ship.global_position) > LEAVE_DISTANCE:
			_finish_choice(1)
	elif not is_instance_valid(navy) or not is_instance_valid(privateer) or navy.combat_target != privateer or navy.global_position.distance_to(world.player_ship.global_position) > LEAVE_DISTANCE:
		_abandon()

func _open_active_dialogue() -> void:
	if _active_id == &"" or dialogue_open:
		return
	var entry := Catalog.get_encounter(_active_id)
	if entry.is_empty():
		return
	var choices: Array = entry.get("choices", [])
	var labels: Array[String] = []
	for index in choices.size():
		var c: Dictionary = choices[index]
		labels.append("%d  %s" % [index + 1, String(c.get("label", "CHOICE"))])
	dialogue_open = true
	dialogue_panel.show_message(
		String(entry.get("title", "Encounter")).to_upper(),
		"%s\n\n%s" % [String(entry.get("summary", "")), String(entry.get("story_line", ""))],
		"Choose carefully — ports will hear of this.",
		labels
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		# Fleeing costs nothing but closes the event without reward.
		_finish_without_choice()
		get_viewport().set_input_as_handled()
		return
	if key >= KEY_1 and key <= KEY_3:
		_resolve_choice(key - KEY_1)
		get_viewport().set_input_as_handled()


func _resolve_choice(index: int) -> void:
	if not dialogue_open or _active_id == &"" or index < 0 or index >= Catalog.get_encounter(_active_id).choices.size():
		return
	if _active_id == &"becalmed_rival" and index == 0:
		_finish_without_choice()
		world.sandbox_toys_director.course.enter("race")
		return
	if recovery and (_active_id == &"burning_merchant" or (_active_id == &"cargo_field" and index == 0)):
		dialogue_open = false
		dialogue_panel.close_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		recovery.advance(index)
		_save_recovery()
		Events.toast_requested.emit("FOLLOW THE SIGNAL", recovery.hint(false, world.player.is_swimming, world.player.global_position))
		return
	_finish_choice(index)


func _finish_choice(index: int) -> void:
	var id := _active_id
	if id == &"cargo_field" and index == 0 and ShipStats.player_capacity() - ShipStats.count_cargo() < 2:
		recovery.advance(Recovery.START)
		_save_recovery()
		Events.toast_requested.emit("HOLD FULL", "Free two spaces or mark the first crate for the harbor.")
		return
	_clear_active()
	var result := Catalog.apply_choice(id, index)
	if dialogue_open:
		dialogue_open = false
		dialogue_panel.close_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if bool(result.get("success", false)):
		if world.coastal_director:
			world.coastal_director.sync_leads()
		var line := String(result.get("story_line", ""))
		if id == &"drifting_survivor" and index == 0:
			line = "Finn points at a blinking lantern. ‘Edda's signal. Take a launch to Leeward Grave!’"
		elif id == &"message_bottle" and index == 0:
			line = "East of Glass Sandbar. A blue sleeve marks the third rib."
		if not line.is_empty():
			Events.toast_requested.emit("ENCOUNTER RESOLVED", line)


func _finish_without_choice() -> void:
	GameState.story_state.set_flag(&"sea_encounter_last", String(_active_id))
	_clear_active()
	if not dialogue_open:
		return
	dialogue_open = false
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _clear_active() -> void:
	if is_instance_valid(pursuer) and pursuer.conflict_origin == &"horizon_pursuit":
		pursuer.clear_combat_target()
	pursuer = null
	navy = null
	privateer = null
	GameState.story_state.story_flags.erase(RECOVERY_KEY)
	recovery = null
	_active_id = &""
	_clear_prop()
	_cooldown = COOLDOWN_BASE


func _clear_prop() -> void:
	if is_instance_valid(_prop_root):
		_prop_root.queue_free()
	_prop_root = null


func _near_prop() -> bool:
	if _active_id in COMBAT:
		return false
	if not is_instance_valid(_prop_root) or not is_instance_valid(world.player_ship):
		return false
	if recovery:
		return recovery.can_reach(world.player_aboard, world.player.is_swimming, world.player.global_position)
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	if not is_instance_valid(tracker):
		return false
	return tracker.global_position.distance_to(_prop_root.global_position) <= 28.0


func _distance_from_nearest_port() -> float:
	if not is_instance_valid(world.player_ship):
		return 0.0
	var best := INF
	for island_value in world.islands.values():
		var island := island_value as Island
		if island == null or island.definition == null:
			continue
		if not island.definition.has_port and island.definition.island_id != world.starting_island:
			# Still use any island as a soft gate so encounters stay offshore.
			pass
		var d := world.player_ship.global_position.distance_to(island.global_position)
		if d < best:
			best = d
	return best if best < INF else 0.0


func _is_night() -> bool:
	if not is_instance_valid(world.day_night):
		return false
	var t: float = world.day_night.time_of_day
	return t >= 0.72 or t < 0.22


func _is_storm() -> bool:
	var weather := world.get_node_or_null("Weather")
	if weather == null:
		return false
	return int(weather.get("current_weather")) == 3 or float(weather.get("wind_strength")) >= 1.3


func _has_infamy() -> bool:
	return GameState.story_state.morality <= -20 or GameState.campaign_state.navy_heat >= 35


func _story_blocking() -> bool:
	if not bool(GameState.story_state.get_flag(&"opening_complete", false)):
		return true
	if is_instance_valid(world.story_director) and world.story_director.has_method("is_story_active"):
		if world.story_director.is_story_active():
			return true
	return false


func _naval_combat_active() -> bool:
	if is_instance_valid(world.player_ship) and world.player_ship.has_method("has_live_combat_target"):
		if world.player_ship.has_live_combat_target():
			return true
	if world.sea_traffic:
		for ship in world.sea_traffic.ships:
			if is_instance_valid(ship) and ship.has_live_combat_target() and ship.global_position.distance_to(world.player_ship.global_position) < 115:
				return true
	return false


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.choice_selected.connect(_resolve_choice)
	dialogue_panel.continued.connect(func() -> void:
		if dialogue_open and _active_id != &"":
			# Enter without a choice does not steal the event; wait for 1–3.
			pass
		elif dialogue_open:
			_finish_without_choice()
	)
