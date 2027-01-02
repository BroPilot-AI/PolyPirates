class_name CrewDutySystem
extends Node

const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const QUINCE_FLAG_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn")
const QUINCE_STAFF_SCENE := preload("res://Assets/models/flags/flag_mast.glb")
const DutyActorScript := preload("res://src/crew/ShipboardDutyActor.gd")
const CANNONBALL_CRATE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Cannonballs_01.tscn")
const BUCKET_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Scrub_Bucket_01.tscn")
const PLANK_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_WoodPlank_01.tscn")
const POT_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Campfire_Pot_01.tscn")

const CREW: Dictionary = {
	&"nell_finch": {"name": "Nell Finch", "character": "Character_Female_Pirate_01", "look": &"nell", "role": "Master Gunner", "duty": &"master_gunner", "wage": 35, "station": Vector3(-0.82, 1.65, 2.72)},
	&"coop_barrett": {"name": "Coop Barrett", "character": "Character_Pirate_Seaman_01", "role": "Ship's Cook", "duty": &"cook", "wage": 20, "station": Vector3(0.72, 1.58, -2.42)},
	&"nyx_marrow": {"name": "Nyx Marrow", "character": "Character_Female_Wench_01", "look": &"nyx", "role": "First Captain", "duty": &"first_captain", "wage": 50, "station": Vector3(-0.9, 1.75, -3.6)},
	&"cutter_sails": {"name": "Cutter Sails", "character": "Character_Pirate_Captain_01", "role": "Sailing Master", "duty": &"sailing_master", "wage": 30, "station": Vector3(0.5, 1.7, -1.1)},
	&"pressed_crimson_albatross": {"name": "Pressed Red-Wake Officer", "character": "Character_Female_Pirate_01", "role": "Pressed Officer", "duty": &"sailing_master", "wage": 25, "station": Vector3(-0.4, 1.65, -1.6)},
	&"pressed_kings_ransom": {"name": "Pressed Crown Officer", "character": "Character_English_Captain_01", "role": "Pressed Officer", "duty": &"master_gunner", "wage": 25, "station": Vector3(0.9, 1.6, 3.2)},
	&"pressed_mourning_star": {"name": "Pressed Ghostlight Hand", "character": "Character_Pirate_blackbeard_01", "role": "Pressed Officer", "duty": &"first_captain", "wage": 25, "station": Vector3(0.9, 1.7, -3.6)},
	&"pressed_jade_corsair": {"name": "Pressed Greenwake Mate", "character": "Character_Pirate_First_Mate_01", "role": "Pressed Officer", "duty": &"sailing_master", "wage": 25, "station": Vector3(0.45, 1.6, -0.9)},
	&"pressed_iron_penance": {"name": "Pressed Penance Officer", "character": "Character_English_Captain_01", "role": "Pressed Officer", "duty": &"master_gunner", "wage": 25, "station": Vector3(-0.9, 1.55, 1.2)},
}
const DUTY_ORDER: Array[StringName] = [&"master_gunner", &"cook", &"first_captain", &"sailing_master"]
const DUTY_NAMES: Dictionary = {
	&"master_gunner": "Master Gunner",
	&"cook": "Ship's Cook",
	&"first_captain": "First Captain",
	&"sailing_master": "Sailing Master",
}
const LOYALTY_CHOICES: Dictionary = {
	&"back_nell": {"nell": 10, "nyx": -8, "pirates": 5, "navy": -5},
	&"back_nyx": {"nell": -8, "nyx": 10, "pirates": -5, "navy": 5},
	&"feed_castaways": {"coop": 10, "nyx": -4, "morality": 8, "islanders": 5, "pirates": 0},
	&"hold_stores": {"coop": -8, "nyx": 6, "morality": -5, "islanders": -3, "pirates": 4},
}
const VISIBLE_DUTIES: Dictionary = {
	&"gun_watch": {"station": Vector3(-1.25, 1.55, 0.15), "gesture": &"gunner", "label": "Standing gun watch"},
	&"gun_reload": {"station": Vector3(-1.25, 1.55, 0.15), "gesture": &"gunner", "label": "Loading the battery"},
	&"carpenter_repair": {"station": Vector3(0.9, 1.45, 0.55), "gesture": &"carpenter", "label": "Shoring a hull breach"},
	&"bailing": {"station": Vector3(0.9, 1.45, -0.35), "gesture": &"bailing", "label": "Bailing the bilge"},
	&"galley": {"station": Vector3(0.8, 1.45, -1.25), "gesture": &"galley", "label": "Working the galley"},
}
const RECURRING_AFTERMATH: Array[Dictionary] = [
	{"id": &"powder_ration", "title": "Powder on Account", "crew": [&"nell_finch", &"nyx_marrow"], "summary": "Nell wants fresh powder charged against tomorrow's wages; Nyx refuses debt aboard her command."},
	{"id": &"last_lime", "title": "The Last Lime", "crew": [&"coop_barrett", &"nyx_marrow"], "summary": "Coop saves the last citrus for an injured hand while Nyx argues the helm watch must remain strongest."},
	{"id": &"captured_sailor", "title": "A Place in the Boat", "crew": [&"nell_finch", &"coop_barrett"], "summary": "A captured gunner asks to sign the articles. Nell sees talent; Coop sees another mouth."},
	{"id": &"quiet_watch", "title": "The Quiet Watch", "crew": [&"nell_finch", &"nyx_marrow"], "summary": "Nell finds Nyx awake over the old wreck chart and asks whether memory is becoming command."},
	{"id": &"spoiled_cask", "title": "The Spoiled Cask", "crew": [&"coop_barrett", &"nell_finch"], "summary": "A water cask has turned. Coop blames poor stowage; Nell blames a hurried departure under fire."},
	{"id": &"shore_leave", "title": "One Night Ashore", "crew": [&"coop_barrett", &"nyx_marrow"], "summary": "The company asks for shore leave while Nyx warns that a recovery squadron is already hunting the flag."},
]

var world: WorldGame
var active_ship: Ship
var stations_root: Node3D
var station_nodes: Dictionary = {}
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _crew_signature := ""
var management_panel: PanelContainer
var _company_title: Label
var management_layer: CanvasLayer
var management_list: VBoxContainer
var _management_scroll: ScrollContainer
var _management_pay: Button
var _management_quarrel: Button
var _announced_quarrel: StringName = &""
var _shown_quarrel: StringName = &""
var management_footer: Label
var _management_close: Button
var duty_actors: Dictionary = {}
var _duty_plan_signature := ""


static func get_ship_bonuses(recruit_ids: Array[StringName]) -> Dictionary:
	var assignments: Dictionary = {}
	for recruit_id in recruit_ids:
		assignments[recruit_id] = (CREW.get(recruit_id, {}) as Dictionary).get("duty", &"")
	return calculate_assignment_bonuses(assignments)


static func calculate_assignment_bonuses(assignments: Dictionary, injured_ids: Array[StringName] = []) -> Dictionary:
	var result := {"reload": 1.0, "sail": 1.0, "turn": 1.0, "flood": 1.0}
	for raw_id in assignments:
		var recruit_id := StringName(raw_id)
		if recruit_id in injured_ids:
			continue
		var duty := StringName(assignments[raw_id])
		match duty:
			&"master_gunner":
				result.reload = 0.75 if recruit_id == &"nell_finch" else 0.88
			&"cook":
				result.flood = 0.8 if recruit_id == &"coop_barrett" else 0.9
			&"first_captain":
				result.sail = 1.08 if recruit_id == &"nyx_marrow" else 1.04
				result.turn = 1.12 if recruit_id == &"nyx_marrow" else 1.06
			&"sailing_master":
				result.sail = maxf(float(result.sail), 1.12 if recruit_id == &"cutter_sails" else 1.06)
				result.turn = maxf(float(result.turn), 1.1 if recruit_id == &"cutter_sails" else 1.05)
	return result


static func get_loyalty_condition(loyalty: int, injured: bool, arrears: int) -> StringName:
	if injured:
		return &"injured"
	if loyalty <= 10 and arrears > 0:
		return &"mutiny_risk"
	if loyalty <= 20:
		return &"desertion_risk"
	return &"steady"


static func calculate_payroll(gold: int, existing_arrears: int, recruit_ids: Array[StringName]) -> Dictionary:
	var wages := 0
	for recruit_id in recruit_ids:
		wages += int((CREW.get(recruit_id, {}) as Dictionary).get("wage", 0))
	var paid := wages > 0 and gold >= wages
	return {
		"wages": wages,
		"gold_delta": -wages if paid else 0,
		"arrears": existing_arrears if paid else existing_arrears + wages,
		"loyalty_delta": 1 if paid else (-5 if wages > 0 else 0),
		"paid": paid,
	}


static func get_loyalty_choice(choice_id: StringName) -> Dictionary:
	return (LOYALTY_CHOICES.get(choice_id, {}) as Dictionary).duplicate(true)


static func get_visible_duty_plan(breach_count: int, flood_level: float, broadside_reloading: bool, _has_cook: bool) -> Array[StringName]:
	var result: Array[StringName] = []
	result.append(&"gun_reload" if broadside_reloading else &"gun_watch")
	if breach_count > 0:
		result.append(&"carpenter_repair")
	if flood_level > 0.5:
		result.append(&"bailing")
	result.append(&"galley")
	return result


static func choose_recurring_aftermath(recruit_ids: Array[StringName], cycle: int, seen: Array[StringName]) -> StringName:
	var eligible: Array[StringName] = []
	for event: Dictionary in RECURRING_AFTERMATH:
		var required := event.crew as Array
		var available := true
		for recruit_id in required:
			if StringName(recruit_id) not in recruit_ids:
				available = false
				break
		if available:
			eligible.append(StringName(event.id))
	if eligible.is_empty():
		return &""
	for offset in range(eligible.size()):
		var candidate := eligible[posmod(cycle + offset, eligible.size())]
		if candidate not in seen:
			return candidate
	return eligible[posmod(cycle, eligible.size())]


static func get_aftermath_entry(event_id: StringName) -> Dictionary:
	for event: Dictionary in RECURRING_AFTERMATH:
		if event.id == event_id:
			return event.duplicate(true)
	return {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	Events.merchant_escorted.connect(_remember_trade.bind(true))
	Events.relief_delivered.connect(_remember_trade.bind(false))
	Events.gold_changed.connect(_on_gold_changed)
	_build_dialogue()
	_build_management_ui()
	if not GameState.story_state.story_flags.has(&"crew_last_payroll_cycle"):
		GameState.story_state.set_flag(&"crew_last_payroll_cycle", world.day_night.completed_cycles)
	if not Events.cannon_fired.is_connected(_on_cannon_fired):
		Events.cannon_fired.connect(_on_cannon_fired)
	_refresh_active_ship()


func _process(_delta: float) -> void:
	if WorldMapUI.someone_talks(self):
		close_management()
	if not is_instance_valid(world):
		return
	if is_management_open():
		var alert := GuidanceSystem.reading_warning(world)
		_company_title.text = alert if alert else "SHIP'S COMPANY"
		_company_title.modulate = Color("ff9271") if alert else Color.WHITE
	var signature := _build_crew_signature()
	if world.player_ship != active_ship or signature != _crew_signature:
		_refresh_active_ship()
	_update_visible_duties()
	_announce_quarrel()
	var last_cycle := int(GameState.story_state.get_flag(&"crew_last_payroll_cycle", world.day_night.completed_cycles))
	while world.day_night.completed_cycles > last_cycle:
		process_payroll_cycle()
		last_cycle += 1
		GameState.story_state.set_flag(&"crew_last_payroll_cycle", last_cycle)


## Says once that a quarrel waits. E stays free for the boat and the shore.
func _announce_quarrel() -> void:
	var event_id := get_pending_loyalty_event_id()
	if dialogue_open and dialogue_panel.choices.visible and event_id != _shown_quarrel:
		# One of the two left while the captain was reading.
		_close_dialogue()
	if event_id == _announced_quarrel:
		return
	_announced_quarrel = event_id
	if event_id != &"":
		Events.toast_requested.emit("CREW QUARREL", "Two of your officers want your word. Press K to open the crew screen.")


func hear_quarrel() -> void:
	var event_id := get_pending_loyalty_event_id()
	if event_id == &"":
		return
	close_management()
	_shown_quarrel = event_id
	dialogue_open = true
	if event_id == &"guns_or_command":
		dialogue_panel.show_message(
			"GUNS OR COMMAND",
			"Nell wants to answer a Crown patrol's warning shot. Nyx orders discipline: save powder, protect the fleet, and let the insult pass. Both insist this is about what kind of crew you are building.",
			"The decision changes personal loyalty and faction standing.",
			["1  BACK NELL — ANSWER THE SHOT", "2  BACK NYX — HOLD FORMATION"]
		)
	elif event_id == &"stores_or_mercy":
		dialogue_panel.show_message(
			"STORES OR MERCY",
			"Coop wants to feed castaways found on a broken launch. Nyx warns that the next crossing is long and every ration belongs first to this crew.",
			"Choose what your stores—and your flag—are for.",
			["1  FEED THE CASTAWAYS", "2  HOLD THE STORES"]
		)
	else:
		var entry := get_aftermath_entry(event_id)
		var involved := entry.crew as Array
		dialogue_panel.show_message(
			String(entry.title).to_upper(),
			String(entry.summary),
			"The one you back grows more loyal, the other less.",
			["1  BACK %s" % _crew_name(StringName(involved[0])).to_upper(), "2  BACK %s" % _crew_name(StringName(involved[1])).to_upper()]
		)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Handle cancel before the pause menu. Keep the D-pad free to navigate rows.
func _input(event: InputEvent) -> void:
	if not is_management_open():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause") \
			or (event is InputEventKey and event.is_action_pressed("toggle_crew") and not InputBindings.is_panel_control(event)):
		close_management()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_management_open():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion or not event.is_action_pressed("toggle_map"):
			get_viewport().set_input_as_handled()
		return
	if not dialogue_open:
		if InputBindings.pressed_once(event, &"toggle_crew") and not WorldMapUI.someone_talks(self):
			open_management()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key in [KEY_1, KEY_2] and dialogue_panel.choices.visible:
		resolve_loyalty_event(0 if key == KEY_1 else 1)
		get_viewport().set_input_as_handled()
	elif key in [KEY_ENTER, KEY_SPACE] and not dialogue_panel.choices.visible:
		_close_dialogue()
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE:
		_close_dialogue()
		get_viewport().set_input_as_handled()


func process_payroll_cycle() -> Dictionary:
	var recruited := _get_recruited_ids()
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	var result := calculate_payroll(GameState.gold, arrears, recruited)
	GameState.gold += int(result.gold_delta)
	GameState.story_state.set_flag(&"crew_wage_arrears", int(result.arrears))
	GameState.story_state.set_flag(&"crew_last_payroll_paid", bool(result.paid))
	for recruit_id in recruited:
		_adjust_loyalty(recruit_id, int(result.loyalty_delta))
	if int(result.gold_delta) != 0:
		Events.gold_changed.emit(int(result.gold_delta))
	_process_galley_cycle(recruited)
	_queue_recurring_aftermath(recruited, world.day_night.completed_cycles)
	evaluate_loyalty_consequences()
	if is_management_open():
		_refresh_management_ui()
	return result


func pay_arrears() -> bool:
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	if arrears <= 0 or GameState.gold < arrears:
		return false
	GameState.gold -= arrears
	Events.gold_changed.emit(-arrears)
	GameState.story_state.set_flag(&"crew_wage_arrears", 0)
	GameState.story_state.set_flag(&"crew_mutiny_pending", false)
	for recruit_id in _get_recruited_ids():
		_adjust_loyalty(recruit_id, 3)
	return true


func has_pending_loyalty_event() -> bool:
	return get_pending_loyalty_event_id() != &""


func get_pending_loyalty_event_id() -> StringName:
	if _is_recruited(&"nell_finch") and _is_recruited(&"nyx_marrow") and not bool(GameState.story_state.get_flag(&"loyalty_event_guns_or_command", false)):
		return &"guns_or_command"
	if _is_recruited(&"coop_barrett") and _is_recruited(&"nyx_marrow") \
			and bool(GameState.story_state.get_flag(&"loyalty_event_guns_or_command", false)) \
			and not bool(GameState.story_state.get_flag(&"loyalty_event_stores_or_mercy", false)):
		return &"stores_or_mercy"
	return _get_pending_aftermath()


## A quarrel ends when one of its two officers has left.
func _get_pending_aftermath() -> StringName:
	var entry := get_aftermath_entry(StringName(GameState.story_state.get_flag(&"crew_recurring_aftermath_pending", "")))
	if entry.is_empty() or not (entry.crew as Array).all(_is_recruited):
		return &""
	return entry.id


func resolve_loyalty_event(index: int) -> void:
	var event_id := get_pending_loyalty_event_id()
	if event_id == &"" or (dialogue_open and event_id != _shown_quarrel):
		_close_dialogue()
		return
	if event_id not in [&"guns_or_command", &"stores_or_mercy"]:
		var entry := get_aftermath_entry(event_id)
		var involved := entry.crew as Array
		var favored := StringName(involved[clampi(index, 0, 1)])
		if resolve_recurring_aftermath(index):
			dialogue_open = true
			dialogue_panel.show_message(
				"THE WATCH SETTLES",
				"You back %s. The matter ends, but the other watch remembers it." % _crew_name(favored),
				"Another quarrel may come after a later payday."
			)
			_refresh_management_ui()
		return
	var choice_id := (&"back_nell" if index == 0 else &"back_nyx") if event_id == &"guns_or_command" else (&"feed_castaways" if index == 0 else &"hold_stores")
	var delta := get_loyalty_choice(choice_id)
	if event_id == &"guns_or_command":
		_adjust_loyalty(&"nell_finch", int(delta.nell))
		_adjust_loyalty(&"nyx_marrow", int(delta.nyx))
		for faction_id in [&"pirates", &"navy"]:
			var value := GameState.campaign_state.modify_reputation(faction_id, int(delta[String(faction_id)]))
			Events.reputation_changed.emit(String(faction_id), value)
		GameState.story_state.set_flag(&"loyalty_event_guns_or_command", true)
		GameState.story_state.set_flag(&"loyalty_event_guns_or_command_choice", choice_id)
	else:
		_adjust_loyalty(&"coop_barrett", int(delta.coop))
		_adjust_loyalty(&"nyx_marrow", int(delta.nyx))
		GameState.story_state.adjust_morality(int(delta.morality), String(choice_id))
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), String(choice_id))
		for faction_id in [&"islanders", &"pirates"]:
			var value := GameState.campaign_state.modify_reputation(faction_id, int(delta[String(faction_id)]))
			Events.reputation_changed.emit(String(faction_id), value)
		GameState.story_state.set_flag(&"loyalty_event_stores_or_mercy", true)
		GameState.story_state.set_flag(&"loyalty_event_stores_or_mercy_choice", choice_id)
	GameState.sync_campaign_views()
	dialogue_open = true
	dialogue_panel.show_message(
		"CREW MEDIATED" if event_id == &"guns_or_command" else "THE STORES ARE COUNTED",
		("Nell grins and Nyx goes cold." if choice_id == &"back_nell" else "Nyx nods once. Nell spends the next watch cleaning an already-clean gun.") if event_id == &"guns_or_command" else ("Coop serves three careful bowls. Nyx records every spoonful." if choice_id == &"feed_castaways" else "The launch falls astern. Coop does not speak through the next watch."),
		"Both officers will remember it."
	)
	_refresh_management_ui()


func _crew_name(recruit_id: StringName) -> String:
	return String((CREW.get(recruit_id, {}) as Dictionary).get("name", String(recruit_id).capitalize()))


func get_active_station_count() -> int:
	var count := 0
	for station in station_nodes.values():
		if is_instance_valid(station):
			count += 1
	return count


func get_payroll_status_text() -> String:
	var recruited := _get_recruited_ids()
	var wages := int(calculate_payroll(999999, 0, recruited).wages)
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	return "Crew %d • Wages %dg/day%s" % [recruited.size(), wages, " • ARREARS %dg" % arrears if arrears > 0 else ""]


func _remember_trade(port: StringName, item: String, escort: bool) -> void:
	var line := "%s %s to %s" % ["Escorted" if escort else "Brought emergency", item, String(port).capitalize()]
	preload("res://src/ship/VoyageJournal.gd").record(line)
	for id in _get_recruited_ids():
		if is_injured(id):
			continue
		GameState.story_state.set_flag(StringName("crew_memory_%s" % id), line)
		_adjust_loyalty(id, 1)


func get_roster_text() -> String:
	var lines: Array[String] = ["NAMED CREW"]
	var recruited := _get_recruited_ids()
	if recruited.is_empty():
		lines.append("No named officers recruited.")
	for recruit_id in recruited:
		var entry: Dictionary = CREW[recruit_id]
		var loyalty := int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % recruit_id), 50))
		var duty_name := String(DUTY_NAMES.get(get_assignment(recruit_id), "Unassigned"))
		var condition := String(get_loyalty_condition(loyalty, is_injured(recruit_id), int(GameState.story_state.get_flag(&"crew_wage_arrears", 0)))).capitalize()
		lines.append("• %s — %s" % [entry.name, duty_name])
		lines.append("  Loyalty %d/100 • Wage %dg/day • %s" % [loyalty, int(entry.wage), condition])
		var memory := String(GameState.story_state.get_flag(StringName("crew_memory_%s" % recruit_id), ""))
		if memory != "":
			lines.append("  Remembers • " + memory)
	lines.append("Payroll arrears: %dg" % int(GameState.story_state.get_flag(&"crew_wage_arrears", 0)))
	return "\n".join(lines)


func _deck_y_offset(z: float) -> float:
	if is_instance_valid(active_ship):
		return active_ship.get_deck_y_offset(z)
	return Ship.DECK_PLANE_OFFSET


func _refresh_active_ship() -> void:
	if is_instance_valid(stations_root):
		stations_root.queue_free()
	station_nodes.clear()
	duty_actors.clear()
	_duty_plan_signature = ""
	active_ship = world.player_ship if is_instance_valid(world.player_ship) else null
	_crew_signature = _build_crew_signature()
	if not is_instance_valid(active_ship):
		return
	stations_root = Node3D.new()
	stations_root.name = "NamedCrewStations"
	# A replacement can share a frame with its queued predecessor, so its
	# generated node name is not a reliable way to find the live crew.
	stations_root.add_to_group(&"ship_deck_visual")
	active_ship.add_child(stations_root)
	for recruit_id in _get_recruited_ids():
		var entry: Dictionary = CREW[recruit_id]
		var actor := CharacterFactory.spawn(stations_root, String(recruit_id).to_pascal_case(), String(entry.character), active_ship.global_position, "")
		if actor:
			CharacterFactory.apply_look(actor, entry.get("look", &""))
			actor.position = entry.station
			actor.position.y = _deck_y_offset(actor.position.z)
			actor.rotation.y = PI
			actor.scale = Vector3.ONE * 0.96
			var prompt := actor.get_node_or_null("Prompt") as Label3D
			if prompt:
				prompt.visible = false
			station_nodes[recruit_id] = actor
	_spawn_visible_duty_actors()
	if bool(GameState.story_state.get_flag(&"ship_cosmetic_quince", false)):
		var pennant_staff := QUINCE_STAFF_SCENE.instantiate() as Node3D
		pennant_staff.name = "QuincePennantStaff"
		# Sink the shore footing below deck and put the finial above the flag.
		pennant_staff.scale = Vector3.ONE * 0.4
		var deck_y := _deck_y_offset(-1.75)
		pennant_staff.position = Vector3(-1.15, deck_y - 0.6, -1.75)
		stations_root.add_child(pennant_staff)
		var sail_mark := QUINCE_FLAG_SCENE.instantiate() as Node3D
		sail_mark.name = "QuinceCrookedChartPennant"
		sail_mark.position = Vector3(-1.15, deck_y + 1.3, -1.75)
		sail_mark.scale = Vector3.ONE * 0.32
		stations_root.add_child(sail_mark)
		active_ship._disable_module_collisions(sail_mark)
	var bonuses := calculate_assignment_bonuses(_get_assignments(), _get_injured_ids())
	active_ship.configure_crew_bonuses(float(bonuses.reload) / CaptainProgress.get_multiplier(&"seamanship"), float(bonuses.sail), float(bonuses.turn), float(bonuses.flood))
	_refresh_management_ui()


func _spawn_visible_duty_actors() -> void:
	var hands: Array[Dictionary] = [
		{"id": &"gun", "character": "Character_Pirate_First_Mate_01", "task": &"gunner", "station": Vector3(-0.98, 1.62, 0.92), "prop": CANNONBALL_CRATE_SCENE, "prop_position": Vector3(-1.02, 0.0, 0.14)},
		{"id": &"carpenter", "character": "Character_Pirate_Seaman_01", "task": &"carpenter", "station": Vector3(0.92, 1.56, 1.95), "prop": PLANK_SCENE, "prop_position": Vector3(0.94, 0.0, 1.08), "prop_scale": 0.28},
		{"id": &"bailing", "character": "Character_Pirate_Seaman_01", "task": &"bailing", "station": Vector3(0.92, 1.56, -0.38), "prop": BUCKET_SCENE, "prop_position": Vector3(0.94, 0.0, 0.14)},
		{"id": &"galley", "character": "Character_Pirate_First_Mate_01", "task": &"galley", "station": Vector3(-0.45, 1.56, -1.15), "prop": POT_SCENE, "prop_position": Vector3(-0.45, 0.0, -1.96)},
	]
	for hand: Dictionary in hands:
		var actor := CharacterFactory.spawn(stations_root, "Duty%s" % String(hand.id).to_pascal_case(), String(hand.character), active_ship.global_position, "")
		if actor == null:
			continue
		var station := hand.station as Vector3
		station.y = _deck_y_offset(station.z)
		actor.position = station
		actor.rotation.y = PI
		actor.scale = Vector3.ONE * 0.96
		actor.get_node("Prompt").visible = false
		var prop := (hand.prop as PackedScene).instantiate() as Node3D
		prop.name = "%sWorkProp" % String(hand.id).to_pascal_case()
		var prop_position := hand.prop_position as Vector3
		prop_position.y = _deck_y_offset(prop_position.z)
		prop.position = prop_position
		prop.scale = Vector3.ONE * float(hand.get("prop_scale", 0.55))
		stations_root.add_child(prop)
		active_ship._disable_module_collisions(prop)
		var animator := DutyActorScript.new() as ShipboardDutyActor
		animator.name = "DutyAnimator"
		actor.add_child(animator)
		animator.setup(actor, StringName(hand.task), prop)
		duty_actors[StringName(hand.id)] = animator


func _update_visible_duties() -> void:
	if not is_instance_valid(active_ship) or duty_actors.is_empty():
		return
	var ready := active_ship.get_ready_cannon_count(-1) + active_ship.get_ready_cannon_count(1)
	var reloading := ready < active_ship.get_cannon_count()
	var plan := get_visible_duty_plan(active_ship.breach_count, active_ship.flood_level, reloading, _is_recruited(&"coop_barrett"))
	var signature := ",".join(plan.map(func(id: StringName) -> String: return String(id)))
	if signature == _duty_plan_signature:
		return
	_duty_plan_signature = signature
	(duty_actors.get(&"gun") as ShipboardDutyActor).set_task(&"gunner")
	(duty_actors.get(&"gun") as ShipboardDutyActor).actor.visible = &"gun_watch" in plan or &"gun_reload" in plan
	(duty_actors.get(&"carpenter") as ShipboardDutyActor).actor.visible = &"carpenter_repair" in plan
	(duty_actors.get(&"bailing") as ShipboardDutyActor).actor.visible = &"bailing" in plan
	(duty_actors.get(&"galley") as ShipboardDutyActor).actor.visible = &"galley" in plan


func get_visible_task_count() -> int:
	var count := 0
	for animator: ShipboardDutyActor in duty_actors.values():
		if is_instance_valid(animator) and is_instance_valid(animator.actor) and animator.actor.visible:
			count += 1
	return count


func _on_cannon_fired(ship: Node, _cannon_index: int) -> void:
	if ship == active_ship and duty_actors.has(&"gun"):
		(duty_actors[&"gun"] as ShipboardDutyActor).trigger_action()


func _queue_recurring_aftermath(recruited: Array[StringName], cycle: int) -> void:
	if recruited.size() < 2 or _get_pending_aftermath() != &"":
		return
	var raw_seen := GameState.story_state.get_flag(&"crew_recurring_aftermath_seen", []) as Array
	var seen: Array[StringName] = []
	for event_id in raw_seen:
		seen.append(StringName(event_id))
	var event_id := choose_recurring_aftermath(recruited, cycle, seen)
	if event_id != &"":
		GameState.story_state.set_flag(&"crew_recurring_aftermath_pending", String(event_id))


func resolve_recurring_aftermath(index: int) -> bool:
	var event_id := _get_pending_aftermath()
	var entry := get_aftermath_entry(event_id)
	if entry.is_empty():
		return false
	var involved := entry.crew as Array
	var favored := StringName(involved[clampi(index, 0, 1)])
	var opposed := StringName(involved[1 - clampi(index, 0, 1)])
	_adjust_loyalty(favored, 5)
	_adjust_loyalty(opposed, -3)
	var seen := GameState.story_state.get_flag(&"crew_recurring_aftermath_seen", []) as Array
	if String(event_id) not in seen:
		seen.append(String(event_id))
	GameState.story_state.set_flag(&"crew_recurring_aftermath_seen", seen)
	GameState.story_state.set_flag(&"crew_recurring_aftermath_pending", "")
	GameState.story_state.set_flag(&"crew_recurring_aftermath_last_choice", String(favored))
	return true


func _process_galley_cycle(recruited: Array[StringName]) -> void:
	if &"coop_barrett" not in recruited:
		return
	if GameState.has_item("food"):
		GameState.remove_item("food", 1)
		GameState.story_state.set_flag(&"crew_last_meal", &"served")
		_adjust_loyalty(&"coop_barrett", 2)
		if is_instance_valid(world.player):
			world.player.heal(15)
	else:
		GameState.story_state.set_flag(&"crew_last_meal", &"missed")
		_adjust_loyalty(&"coop_barrett", -2)


func get_recruited_ids() -> Array[StringName]:
	return _get_recruited_ids()


func _get_recruited_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for recruit_id in CREW:
		if _is_recruited(recruit_id):
			result.append(recruit_id)
	return result


func _is_recruited(recruit_id: StringName) -> bool:
	return bool(GameState.story_state.get_flag(StringName("crew_%s" % recruit_id), false))


func _build_crew_signature() -> String:
	var ids := ",".join(_get_recruited_ids().map(func(id: StringName) -> String: return String(id)))
	var assignment_parts: Array[String] = []
	for recruit_id in _get_recruited_ids():
		assignment_parts.append("%s=%s@%s" % [recruit_id, get_assignment(recruit_id), int(GameState.story_state.get_flag(StringName("crew_%s_injured_until" % recruit_id), 0))])
	return "%s|%s|quince=%s|seamanship=%d" % [ids, ",".join(assignment_parts), str(bool(GameState.story_state.get_flag(&"ship_cosmetic_quince", false))), CaptainProgress.get_rank(&"seamanship")]


func _adjust_loyalty(recruit_id: StringName, amount: int) -> void:
	var key := StringName("crew_%s_loyalty" % recruit_id)
	var current := int(GameState.story_state.get_flag(key, 50))
	GameState.story_state.set_flag(key, clampi(current + amount, 0, 100))
	if bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)):
		_set_mutiny(_get_mutineers())


func get_assignment(recruit_id: StringName) -> StringName:
	var entry := CREW.get(recruit_id, {}) as Dictionary
	return StringName(GameState.story_state.get_flag(StringName("crew_%s_duty" % recruit_id), entry.get("duty", &"")))


func assign_duty(recruit_id: StringName, duty_id: StringName) -> bool:
	if not _is_recruited(recruit_id) or duty_id not in DUTY_ORDER:
		return false
	var previous := get_assignment(recruit_id)
	if previous == duty_id:
		return true
	for other_id in _get_recruited_ids():
		if other_id != recruit_id and get_assignment(other_id) == duty_id:
			GameState.story_state.set_flag(StringName("crew_%s_duty" % other_id), previous)
			break
	GameState.story_state.set_flag(StringName("crew_%s_duty" % recruit_id), duty_id)
	_refresh_active_ship()
	return true


func is_injured(recruit_id: StringName) -> bool:
	if not is_instance_valid(world) or not is_instance_valid(world.day_night):
		return false
	var until_cycle := int(GameState.story_state.get_flag(StringName("crew_%s_injured_until" % recruit_id), 0))
	return world.day_night.completed_cycles < until_cycle


func injure_crew(recruit_id: StringName, recovery_cycles: int = 1) -> bool:
	if not _is_recruited(recruit_id) or not is_instance_valid(world.day_night):
		return false
	var until_cycle := world.day_night.completed_cycles + maxi(recovery_cycles, 1)
	GameState.story_state.set_flag(StringName("crew_%s_injured_until" % recruit_id), until_cycle)
	GameState.story_state.set_flag(StringName("crew_%s_last_injury" % recruit_id), "Shipboard accident")
	_adjust_loyalty(recruit_id, -2)
	_refresh_active_ship()
	return true


func treat_injury(recruit_id: StringName) -> bool:
	const TREATMENT_COST := 45
	if not is_injured(recruit_id) or GameState.gold < TREATMENT_COST:
		return false
	GameState.gold -= TREATMENT_COST
	Events.gold_changed.emit(-TREATMENT_COST)
	GameState.story_state.set_flag(StringName("crew_%s_injured_until" % recruit_id), world.day_night.completed_cycles)
	GameState.story_state.set_flag(StringName("crew_%s_last_injury" % recruit_id), "Treated")
	_adjust_loyalty(recruit_id, 2)
	_refresh_active_ship()
	return true


func _get_mutineers() -> Array[StringName]:
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	var critical: Array[StringName] = []
	for recruit_id in _get_recruited_ids():
		var loyalty := int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % recruit_id), 50))
		if get_loyalty_condition(loyalty, is_injured(recruit_id), arrears) == &"mutiny_risk":
			critical.append(recruit_id)
	return critical


## A mutiny takes two, and only who is still angry stands in it.
func _set_mutiny(critical: Array[StringName]) -> void:
	GameState.story_state.set_flag(&"crew_mutiny_pending", critical.size() >= 2)
	GameState.story_state.set_flag(&"crew_mutiny_officers", critical.map(func(id: StringName) -> String: return String(id)))


func evaluate_loyalty_consequences() -> Dictionary:
	var critical := _get_mutineers()
	_set_mutiny(critical)
	if critical.size() >= 2:
		_refresh_management_ui()
		return {"mutiny": true, "officers": critical}
	if critical.size() == 1:
		var deserter := critical[0]
		GameState.story_state.set_flag(StringName("crew_%s" % deserter), false)
		GameState.story_state.set_flag(StringName("crew_%s_departed" % deserter), true)
		Events.toast_requested.emit("CREW DESERTED", "%s left over unpaid wages." % _crew_name(deserter))
		_refresh_active_ship()
		return {"mutiny": false, "deserter": deserter}
	return {"mutiny": false}


func _get_assignments() -> Dictionary:
	var result: Dictionary = {}
	for recruit_id in _get_recruited_ids():
		result[recruit_id] = get_assignment(recruit_id)
	return result


func _get_injured_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for recruit_id in _get_recruited_ids():
		if is_injured(recruit_id):
			result.append(recruit_id)
	return result


func _cycle_assignment(recruit_id: StringName) -> void:
	var current_index := DUTY_ORDER.find(get_assignment(recruit_id))
	assign_duty(recruit_id, DUTY_ORDER[(current_index + 1) % DUTY_ORDER.size()])


func is_management_open() -> bool:
	return is_instance_valid(management_panel) and management_panel.visible


func open_management() -> void:
	if not is_instance_valid(management_panel):
		return
	var book := get_node_or_null("../PirateLogbook") as PirateLogbook
	if book and book.is_open:
		book.close()
	var chart := get_node_or_null("../WorldMap") as WorldMapUI
	if chart and chart.is_open:
		chart.close()
	management_layer.visible = true
	management_panel.visible = true
	_refresh_management_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_management() -> void:
	if not is_management_open():
		return
	management_panel.visible = false
	if is_instance_valid(management_layer):
		management_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if WorldMapUI.someone_talks(self) else Input.MOUSE_MODE_CAPTURED


## Midnight also brings what the turf pays and takes what the garrisons cost.
func _on_gold_changed(_amount: int) -> void:
	if is_management_open():
		_refresh_management_ui()


func _build_management_ui() -> void:
	management_layer = CanvasLayer.new()
	management_layer.name = "CrewManagementLayer"
	management_layer.layer = 15
	management_layer.visible = false
	add_child(management_layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.008, 0.02, 0.03, 0.89)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	management_layer.add_child(backdrop)
	var center := Control.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	management_layer.add_child(center)
	management_panel = PanelContainer.new()
	management_panel.visible = false
	PirateTheme.apply(management_panel)
	center.add_child(management_panel)
	PirateTheme.fit_dialog(center, management_panel, Vector2(820, 570))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 8)
	management_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	_company_title = title
	title.text = "SHIP'S COMPANY"
	title.add_theme_color_override("font_color", PirateTheme.GOLD)
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Assign duties by aptitude, treat injuries, and keep faith with wages."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	var fit := func() -> void:
		hint.visible = center.size.y >= 500
		title.add_theme_font_size_override("font_size", 22 if center.size.y < 500 else 28)
		column.add_theme_constant_override("separation", 5 if center.size.y < 500 else 10)
	center.resized.connect(fit)
	fit.call()
	_management_quarrel = Button.new()
	_management_quarrel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_management_quarrel.pressed.connect(hear_quarrel)
	column.add_child(_management_quarrel)
	_management_scroll = ScrollContainer.new()
	_management_scroll.follow_focus = true
	_management_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_management_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_management_scroll)
	management_list = VBoxContainer.new()
	management_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	management_list.add_theme_constant_override("separation", 8)
	_management_scroll.add_child(management_list)
	management_footer = Label.new()
	management_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(management_footer)
	_management_pay = Button.new()
	_management_pay.pressed.connect(func() -> void:
		pay_arrears()
		_refresh_management_ui()
	)
	column.add_child(_management_pay)
	_management_close = Button.new()
	_management_close.text = "RETURN TO DECK  [B / Esc]"
	_management_close.pressed.connect(close_management)
	column.add_child(_management_close)
	_refresh_management_ui()


func _refresh_management_ui() -> void:
	if not is_instance_valid(management_list) or not is_instance_valid(management_footer):
		return
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var kept: String = held.get_meta(&"officer_button", "") if held else ""
	for child in management_list.get_children():
		child.hide()
		child.queue_free()
	var recruited := _get_recruited_ids()
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	_management_pay.visible = arrears > 0
	_management_pay.text = "PAY ALL ARREARS — %dG" % arrears
	_management_pay.disabled = GameState.gold < arrears
	var quarrel := get_pending_loyalty_event_id()
	_management_quarrel.visible = quarrel != &""
	_management_quarrel.text = "HEAR THE QUARREL — %s" % String(get_aftermath_entry(quarrel).get("title", String(quarrel).replace("_", " "))).to_upper()
	var focus: Button = held if held == _management_close or (held == _management_quarrel and quarrel != &"") or (held == _management_pay and arrears > 0 and not _management_pay.disabled) else null
	if recruited.is_empty():
		var empty := Label.new()
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.text = "No named officers recruited. Tortuga's crew board carries personal notices."
		management_list.add_child(empty)
	for recruit_id in recruited:
		var entry := CREW[recruit_id] as Dictionary
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		management_list.add_child(row)
		var loyalty := int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % recruit_id), 50))
		var condition := get_loyalty_condition(loyalty, is_injured(recruit_id), arrears)
		var info := Label.new()
		info.custom_minimum_size = Vector2(0.0, 64.0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.text = "%s — %s\nLoyalty %d/100 • Wage %dG • %s" % [String(entry.name), String(DUTY_NAMES.get(get_assignment(recruit_id), "Unassigned")), loyalty, int(entry.wage), String(condition).replace("_", " ").capitalize()]
		row.add_child(info)
		var assign := Button.new()
		assign.custom_minimum_size = Vector2(155.0, 48.0)
		assign.text = "CHANGE DUTY"
		assign.pressed.connect(_cycle_assignment.bind(recruit_id))
		assign.set_meta(&"officer_button", "duty %s" % recruit_id)
		row.add_child(assign)
		if focus == null or kept.get_slice(" ", 1) == recruit_id:
			focus = assign
		var treat := Button.new()
		treat.custom_minimum_size = Vector2(115.0, 48.0)
		treat.text = "TREAT 45G"
		treat.disabled = not is_injured(recruit_id) or GameState.gold < 45
		treat.pressed.connect(treat_injury.bind(recruit_id))
		treat.set_meta(&"officer_button", "treat %s" % recruit_id)
		row.add_child(treat)
		if kept == treat.get_meta(&"officer_button") and not treat.disabled:
			focus = treat
	var wages := int(calculate_payroll(999999, 0, recruited).wages)
	management_footer.text = "Treasury %dG • Daily wages %dG • Arrears %dG%s" % [GameState.gold, wages, arrears, " • MUTINY WARNING" if bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)) else ""]
	if not management_panel.visible:
		return
	if focus == null:
		focus = _management_close if arrears <= 0 or _management_pay.disabled else _management_pay
	focus.grab_focus()
	# The new rows have no place yet.
	await get_tree().process_frame
	if is_instance_valid(focus) and management_list.is_ancestor_of(focus):
		_management_scroll.ensure_control_visible(focus)


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 13
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close_dialogue)
	dialogue_panel.choice_selected.connect(resolve_loyalty_event)


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
