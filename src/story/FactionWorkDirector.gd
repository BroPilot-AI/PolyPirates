class_name FactionWorkDirector
extends Node

const REEF_ID: StringName = &"reef_rights_mediation"
const REEF_DATA := preload("res://src/quests/data/reef_rights_mediation.tres")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const CRATE_SCENE := preload("res://Assets/models/props/smuggler_cargo.tscn")
const STONE_SCENE := preload("res://Assets/models/props/clan_anchor_stone.tscn")
const LANTERN_SCENE := preload("res://Assets/models/props/dark_lantern.tscn")
const INTERACT_RANGE := 5.0
const SMUGGLING_HEAT := 5
const SMUGGLING_REPUTATION := 4

const REEF_CHOICES: Dictionary = {
	&"reef_protect": {"delta": {"morality": 15, "islanders": 20, "merchants": -5, "smugglers": 0, "gold": 150}, "flag": &"tidewatch_clan_rite_access"},
	&"reef_channel": {"delta": {"morality": 0, "islanders": 8, "merchants": 15, "smugglers": 5, "gold": 300}, "flag": &"tidewatch_trade_channel"},
}

const SMUGGLING_ROUTES: Array[Dictionary] = [
	{"destination": &"port_royal", "contact": "Mira Fen", "character": "Smuggler_Fixer", "cargo": "Untaxed sailcloth", "offset": Vector3(7.0, 0.0, 5.0)},
	{"destination": &"mansion_isle", "contact": "Factor Pellin", "character": "Character_Gentleman_01", "cargo": "Unstamped spice", "offset": Vector3(-7.0, 0.0, 5.0)},
	{"destination": &"skull_cove", "contact": "Powder Rasp", "character": "Smuggler_Powderhand", "cargo": "Confiscated medicine", "offset": Vector3(3.2, 0.0, -5.0)},
]

var world: WorldGame
var quest_manager: QuestManager
var faction_story: Node
var anchor_stone: Node3D
var smuggling_crate: Node3D
var route_contacts: Array[StoryNPC] = []
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var anchor_seabed_y: float = 0.0

## Side jobs share their NPC with main missions, so a declined one steps aside.
const DECLINE_COOLDOWN_MSEC := 30000
var _declined_at: Dictionary = {}


static func get_reef_choice_delta(choice: StringName) -> Dictionary:
	var definition := REEF_CHOICES.get(choice, {}) as Dictionary
	return (definition.get("delta", {}) as Dictionary).duplicate(true)


static func get_reef_choice_flag(choice: StringName) -> StringName:
	var definition := REEF_CHOICES.get(choice, {}) as Dictionary
	return StringName(definition.get("flag", &""))


static func get_smuggling_routes() -> Array[Dictionary]:
	return SMUGGLING_ROUTES.duplicate(true)


static func calculate_smuggling_reward(completed_runs: int) -> int:
	return 150 + mini(maxi(completed_runs, 0), 4) * 25


static func is_smuggling_cooldown_ready(current_cycle: int, next_cycle: int) -> bool:
	return current_cycle >= next_cycle


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	faction_story = world.get_node("FactionQuestDirector")
	quest_manager.register_quest(REEF_DATA)
	_build_dialogue()
	_spawn_anchor_stone()
	_spawn_smuggling_work()
	_restore_visibility()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		if dialogue_mode.ends_with("_offer"):
			_declined_at[dialogue_mode] = Time.get_ticks_msec()
		_close_dialogue()
	elif dialogue_mode in [&"reef_offer", &"smuggling_offer"] and key in [KEY_ENTER, KEY_SPACE]:
		_accept_offer()
	elif dialogue_mode == &"reef_verdict" and key in [KEY_1, KEY_2]:
		_resolve_reef_choice(&"reef_protect" if key == KEY_1 else &"reef_channel")
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE]:
		_close_dialogue()


## True where the Ledger answers E here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	var ledger: StoryNPC = faction_story.ledger
	return _near(ledger) and world.tortuga_hub_director.yields_to(ledger) and not _recently_declined(&"smuggling_offer") and _can_offer_smuggling()


func try_interact() -> bool:
	if dialogue_open:
		return true
	var ilo: StoryNPC = faction_story.ilo
	var ledger: StoryNPC = faction_story.ledger
	var reef_stage := GameState.campaign_state.get_quest_stage(REEF_ID)
	if _near(ilo) and (not _recently_declined(&"reef_offer") and _can_offer_reef() or reef_stage == &"reef_rights_verdict"):
		_interact_ilo()
		return true
	if reef_stage == &"anchor_stone" and _near(anchor_stone):
		quest_manager.take_item(&"anchor_stone", [anchor_stone], anchor_stone)
		quest_manager.progress_objective(String(REEF_ID), "interact", "anchor_stone")
		return true
	if takes_interact():
		_open_smuggling_offer()
		return true
	var stage := _smuggling_stage()
	if stage == &"pickup" and _near(smuggling_crate):
		_set_smuggling_stage(&"delivery")
		smuggling_crate.visible = false
		return true
	if stage == &"delivery":
		var contact := _active_route_contact()
		if is_instance_valid(contact) and _near(contact):
			_complete_smuggling_run()
			return true
	return false


func is_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(REEF_ID) \
		or _smuggling_stage() != &""


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(REEF_ID):
		&"ilo_reef_briefing": return "THE WATER REMEMBERS — SPEAK WITH ILO"
		&"anchor_stone": return "THE WATER REMEMBERS — RECOVER THE SUBMERGED ANCHOR STONE"
		&"reef_rights_verdict": return "THE WATER REMEMBERS — MEDIATE THE REEF BOUNDARY"
	match _smuggling_stage():
		&"pickup": return "LEDGER RUN — COLLECT THE CRATE AT TORTUGA DOCK"
		&"delivery": return "LEDGER RUN — DELIVER TO %s" % String(_active_route().contact).to_upper()
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(REEF_ID):
		return "Anchor stone depth %.1f m • Tidewatch reef rights" % maxf(-anchor_stone.global_position.y, 0.0)
	if _smuggling_stage() != &"":
		var route := _active_route()
		return "%s → %s • %s • Heat +%d" % [String(route.cargo), String(route.destination).capitalize(), String(route.contact), SMUGGLING_HEAT]
	var next_cycle := int(GameState.story_state.get_flag(&"ledger_next_run_cycle", 0))
	if not is_smuggling_cooldown_ready(world.day_night.completed_cycles, next_cycle):
		return "The Ledger will have another route after midnight."
	return "Repeatable work pays more across the first five successful runs."


func physical_work_is_staged() -> bool:
	return is_instance_valid(anchor_stone) and anchor_stone.global_position.y <= -2.0 and is_instance_valid(smuggling_crate) and route_contacts.size() == SMUGGLING_ROUTES.size()


func anchor_stone_is_grounded() -> bool:
	return is_instance_valid(anchor_stone) and absf(anchor_stone.global_position.y - anchor_seabed_y) <= 0.2


func _interact_ilo() -> void:
	if _can_offer_reef():
		dialogue_mode = &"reef_offer"
		_show("MATRIARCH ILO TANOA", "The old anchor stone lies beyond our northern shelf. Its carving proves the nursery water was Tidewatch's before any Crown chart. Bring it back. Then help me decide whether proof should close the reef—or mark one channel both sides must honor.", "[Enter] Accept THE WATER REMEMBERS")
	elif GameState.campaign_state.get_quest_stage(REEF_ID) == &"reef_rights_verdict":
		dialogue_mode = &"reef_verdict"
		_show("MATRIARCH ILO TANOA", "The stone remembers our boundary. We may close every nursery current, or mark one safe channel under Tidewatch law. One protects what was. One makes outsiders answer to what survives.", "This changes morality, Islander trust and archipelago access.", ["1  PROTECT THE ENTIRE REEF", "2  NEGOTIATE ONE TRADE CHANNEL"])


func _open_smuggling_offer() -> void:
	var route_index := _next_route_index()
	var route := SMUGGLING_ROUTES[route_index]
	dialogue_mode = &"smuggling_offer"
	var body := "%s. No seal, no questions, no blood. Take it from my dock crate to %s at %s. The route changes every run; reliability raises the fee." % [String(route.cargo), String(route.contact), String(route.destination).capitalize()]
	_show("THE LEDGER", body, "[Enter] Accept repeatable Ledger run")


func _accept_offer() -> void:
	if dialogue_mode == &"reef_offer" and quest_manager.accept_quest(REEF_DATA):
		quest_manager.progress_objective(String(REEF_ID), "talk", "ilo_reef_briefing")
	elif dialogue_mode == &"smuggling_offer" and _can_offer_smuggling():
		GameState.story_state.set_flag(&"ledger_run_route", _next_route_index())
		_set_smuggling_stage(&"pickup")
		smuggling_crate.visible = true
	_close_dialogue()


func _resolve_reef_choice(choice: StringName) -> void:
	var delta := get_reef_choice_delta(choice)
	_apply_delta(delta, String(choice))
	GameState.story_state.set_flag(get_reef_choice_flag(choice), true)
	GameState.story_state.set_flag(&"ilo_reef_rights_verdict", String(choice).trim_prefix("reef_"))
	quest_manager.progress_objective(String(REEF_ID), "choice", "reef_rights_verdict")
	_close_dialogue()


func _complete_smuggling_run() -> void:
	var runs := int(GameState.story_state.get_flag(&"ledger_smuggling_runs", 0))
	var reward := calculate_smuggling_reward(runs)
	GameState.gold += reward
	Events.gold_changed.emit(reward)
	var reputation := GameState.campaign_state.modify_reputation(&"smugglers", SMUGGLING_REPUTATION)
	Events.reputation_changed.emit("smugglers", reputation)
	GameState.campaign_state.add_navy_heat(SMUGGLING_HEAT)
	GameState.story_state.set_flag(&"ledger_smuggling_runs", runs + 1)
	Events.checkpoint_requested.emit("Smuggling run done")
	GameState.story_state.set_flag(&"ledger_last_delivery", String(_active_route().destination))
	GameState.story_state.set_flag(&"ledger_next_run_cycle", world.day_night.completed_cycles + 1)
	_set_smuggling_stage(&"")
	_show_message("LEDGER ROUTE COMPLETE", "%s pays %d gold. The Ring will have another route after midnight." % [String(_active_route().contact), reward])


func _apply_delta(delta: Dictionary, reason: String) -> void:
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, reason)
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)
	for faction_id: StringName in [&"islanders", &"merchants", &"smugglers"]:
		var amount := int(delta.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var gold := int(delta.get("gold", 0))
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)


func _can_offer_reef() -> bool:
	return GameState.campaign_state.is_quest_complete(&"kin_beneath_the_waves") \
		and bool(GameState.story_state.get_flag(&"ilo_anchor_stone_mission_unlocked", true)) \
		and GameState.campaign_state.get_quest_stage(&"nursery_reef_nets") != &"ilo_nets_return" \
		and not GameState.campaign_state.is_quest_active(REEF_ID) \
		and not GameState.campaign_state.is_quest_complete(REEF_ID)


func _can_offer_smuggling() -> bool:
	if not GameState.campaign_state.is_quest_complete(&"the_smugglers_toll") or not bool(GameState.story_state.get_flag(&"ledger_second_mission_unlocked", true)):
		return false
	if _smuggling_stage() != &"":
		return false
	var next_cycle := int(GameState.story_state.get_flag(&"ledger_next_run_cycle", 0))
	return is_smuggling_cooldown_ready(world.day_night.completed_cycles, next_cycle)


func _smuggling_stage() -> StringName:
	return StringName(GameState.story_state.get_flag(&"ledger_run_stage", ""))


func _set_smuggling_stage(stage: StringName) -> void:
	GameState.story_state.set_flag(&"ledger_run_stage", String(stage))


func _recently_declined(id: StringName) -> bool:
	return _declined_at.has(id) and Time.get_ticks_msec() - int(_declined_at[id]) < DECLINE_COOLDOWN_MSEC


func _next_route_index() -> int:
	return int(GameState.story_state.get_flag(&"ledger_smuggling_runs", 0)) % SMUGGLING_ROUTES.size()


func _active_route_index() -> int:
	return clampi(int(GameState.story_state.get_flag(&"ledger_run_route", 0)), 0, SMUGGLING_ROUTES.size() - 1)


func _active_route() -> Dictionary:
	return SMUGGLING_ROUTES[_active_route_index()]


func _active_route_contact() -> StoryNPC:
	return route_contacts[_active_route_index()] if not route_contacts.is_empty() else null


func _spawn_anchor_stone() -> void:
	var island := world.islands.get("cannibal_cay") as Island
	var outward := Vector3(island.global_position.x, 0.0, island.global_position.z).normalized()
	if outward.is_zero_approx():
		outward = Vector3.RIGHT
	var local_offset := outward * (island.definition.island_size * 0.58 + 18.0)
	anchor_seabed_y = island.global_position.y + Grounding.mesh_height(island.builder.terrain_generator, local_offset.x, local_offset.z)
	anchor_stone = STONE_SCENE.instantiate() as Node3D
	anchor_stone.name = "TidewatchAnchorStone"
	world.add_child(anchor_stone)
	anchor_stone.global_position = island.global_position + Vector3(local_offset.x, anchor_seabed_y - island.global_position.y, local_offset.z)
	anchor_stone.scale = Vector3.ONE * 0.82
	anchor_stone.rotation_degrees = Vector3(8.0, 32.0, -18.0)
	anchor_stone.set_meta("collected", false)
	_add_prompt(anchor_stone, "CARVED ANCHOR STONE\n[E] RECOVER", Vector3.UP * 1.7)


func _spawn_smuggling_work() -> void:
	smuggling_crate = CRATE_SCENE.instantiate() as Node3D
	smuggling_crate.name = "LedgerRepeatableCargo"
	world.add_child(smuggling_crate)
	var fishing: Node3D = world.get_fishing_activity_for_island("tortuga")
	smuggling_crate.global_position = fishing.global_position + Vector3(-2.0, 0.0, 1.5) if is_instance_valid(fishing) else _ground_point("tortuga", Vector3(48.0, 0.0, 5.0))
	var lantern := LANTERN_SCENE.instantiate() as Node3D
	lantern.name = "LedgerLantern"
	lantern.position = Vector3(0.0, 1.0, 0.0)
	smuggling_crate.add_child(lantern)
	var glow := OmniLight3D.new()
	glow.name = "LedgerGlow"
	glow.position = Vector3(0.0, 1.35, 0.35)
	glow.light_color = Color(1.0, 0.52, 0.16)
	glow.light_energy = 2.2
	glow.omni_range = 4.0
	glow.shadow_enabled = false
	smuggling_crate.add_child(glow)
	_add_prompt(smuggling_crate, "LEDGER CARGO\n[E] COLLECT", Vector3.UP * 2.0)
	for index in SMUGGLING_ROUTES.size():
		var route := SMUGGLING_ROUTES[index]
		var position := _ground_point(String(route.destination), route.offset as Vector3)
		var contact := CharacterFactory.spawn(world, "LedgerContact%02d" % (index + 1), String(route.character), position, "%s\n[E] DELIVER" % String(route.contact).to_upper())
		contact.set_meta("smuggling_route_index", index)
		route_contacts.append(contact)


func _restore_visibility() -> void:
	smuggling_crate.visible = _smuggling_stage() == &"pickup"
	quest_manager.restore_taken_items(REEF_ID, &"anchor_stone", [anchor_stone])


func _update_prompts() -> void:
	var ilo: StoryNPC = faction_story.ilo
	var ledger: StoryNPC = faction_story.ledger
	var reef_stage := GameState.campaign_state.get_quest_stage(REEF_ID)
	if not _recently_declined(&"reef_offer") and _can_offer_reef() or reef_stage == &"reef_rights_verdict":
		ilo.set_interaction_available(_near(ilo) and not dialogue_open)
	if takes_interact():
		ledger.set_interaction_available(not dialogue_open)
	_set_prompt_visible(anchor_stone, reef_stage == &"anchor_stone" and not bool(anchor_stone.get_meta("collected", false)))
	_set_prompt_visible(smuggling_crate, _smuggling_stage() == &"pickup")
	for index in route_contacts.size():
		var contact := route_contacts[index]
		contact.set_interaction_available(_smuggling_stage() == &"delivery" and index == _active_route_index() and _near(contact) and not dialogue_open)


func _set_prompt_visible(node: Node3D, available: bool) -> void:
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and _near(node) and not dialogue_open


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground_point(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or not island.builder or not island.builder.terrain_generator:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)


func _add_prompt(parent: Node3D, text: String, local_position: Vector3) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = local_position
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 34
	prompt.outline_size = 9
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _show(title: String, body: String, hint: String, choices: Array[String] = []) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint, choices)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_message(title: String, body: String) -> void:
	dialogue_mode = &"message"
	_show(title, body, "[Enter] Close")


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_accept_offer)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		if dialogue_mode == &"reef_verdict":
			_resolve_reef_choice(&"reef_protect" if index == 0 else &"reef_channel")
	)
