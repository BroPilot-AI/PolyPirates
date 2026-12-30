class_name FactionQuestDirector
extends Node

const KIN_ID: StringName = &"kin_beneath_the_waves"
const TOLL_ID: StringName = &"the_smugglers_toll"
const KIN_DATA := preload("res://src/quests/data/kin_beneath_the_waves.tres")
const TOLL_DATA := preload("res://src/quests/data/the_smugglers_toll.tres")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TAVERN_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shanty_Preset_Bar_01.tscn")
## The one spot near the old one that is level, dry, clear of every building and
## off the gangs' meeting grounds.
const TAVERN_SPOT := Vector3(48.0, 0.0, -4.0)
const CANNONBALL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Cannonballs_01.tscn")
const CRATE_SCENE := preload("res://Assets/models/props/ring_crate.tscn")
const REEF_MARKER_SCENE := preload("res://Assets/models/props/reef_marker.tscn")
const INTERACT_RANGE := 4.0
const POACHER_BRIBE := 20

var world: WorldGame
var quest_manager: QuestManager
var ilo: StoryNPC
var reef_smuggler: StoryNPC
var ledger: StoryNPC
var tavern: Node3D
var reef_marker: Node3D
var cannonball_cache: Node3D
var ring_crate: Node3D
var dialogue_panel: DialoguePanel
var dialogue_open: bool = false
var dialogue_mode: StringName = &""
var _reef_cycle_started: int = -1


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(KIN_DATA)
	quest_manager.register_quest(TOLL_DATA)
	_build_dialogue()
	_spawn_tidewatch_cast()
	_spawn_tortuga_hub()
	_spawn_trial_props()


func _process(_delta: float) -> void:
	if not world or not is_instance_valid(world.player):
		return
	var kin_stage := GameState.campaign_state.get_quest_stage(KIN_ID)
	if kin_stage == &"reef_watch_cycle" and _reef_cycle_started < 0:
		_reef_cycle_started = world.day_night.completed_cycles
	if kin_stage == &"reef_watch_cycle" and world.day_night.completed_cycles > _reef_cycle_started:
		quest_manager.progress_objective(String(KIN_ID), "wait", "reef_watch_cycle")
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode in [&"ilo_offer", &"ledger_offer"] and key in [KEY_ENTER, KEY_SPACE]:
		_accept_current_offer()
	elif dialogue_mode == &"bribe" and key in [KEY_1, KEY_2]:
		_resolve_bribe(key == KEY_1)
	elif dialogue_mode == &"inspect" and key in [KEY_1, KEY_2]:
		_choose_inspection(key == KEY_2)
	elif dialogue_mode == &"delivery_choice" and key in [KEY_1, KEY_2]:
		_choose_delivery(key == KEY_2)


func takes_interact() -> bool:
	return _target() != null


## The same target owns the key, the quest label and the interaction.
func _target() -> Node3D:
	var stage := GameState.campaign_state.get_quest_stage(TOLL_ID)
	if _delivery_is_undecided():
		if _near(ring_crate):
			return ring_crate
		if _at_ledger():
			return ledger
		if _near(ilo):
			return ilo
	if stage == &"resolve_crate":
		var destination := String(GameState.story_state.get_flag(&"smuggler_crate_destination", "ledger"))
		if destination == "ilo" and _near(ilo):
			return ilo
		if destination == "ledger" and _at_ledger():
			return ledger
	if _near(ilo) and _can_offer_kin():
		return ilo
	match GameState.campaign_state.get_quest_stage(KIN_ID):
		&"reef_watch_start":
			if _near(reef_marker):
				return reef_marker
		&"navy_cannonball":
			if _near(cannonball_cache):
				return cannonball_cache
		&"smuggler_bribe":
			if _near(reef_smuggler):
				return reef_smuggler
	if _at_ledger() and _can_offer_toll():
		return ledger
	if stage in [&"ring_crate", &"inspect_crate"] and _near(ring_crate):
		return ring_crate
	return null


## He stands among the tavern's tables: whichever the player is closer to gets the key.
func _at_ledger() -> bool:
	return _near(ledger) and world.tortuga_hub_director.yields_to(ledger)


func try_interact() -> bool:
	if dialogue_open:
		return true
	var target := _target()
	if target == null:
		return false
	var toll_stage := GameState.campaign_state.get_quest_stage(TOLL_ID)
	if _delivery_is_undecided() and target in [ring_crate, ledger, ilo]:
		_open_delivery_choice()
	elif target == ilo:
		if toll_stage == &"resolve_crate" and GameState.story_state.get_flag(&"smuggler_crate_destination", "") == "ilo":
			_resolve_crate(true)
		else:
			_open_ilo_offer()
	elif target == ledger:
		if toll_stage == &"resolve_crate":
			_resolve_crate(false)
		else:
			_open_ledger_offer()
	elif target == reef_marker:
		_reef_cycle_started = world.day_night.completed_cycles
		quest_manager.progress_objective(String(KIN_ID), "interact", "reef_watch_start")
	elif target == cannonball_cache:
		GameState.add_item("navy_signal_cannonball", 1)
		quest_manager.progress_objective(String(KIN_ID), "interact", "navy_cannonball")
	elif target == reef_smuggler:
		_open_bribe()
	elif target == ring_crate:
		if toll_stage == &"ring_crate":
			GameState.add_item("smuggler_manifest_crate", 1)
			quest_manager.progress_objective(String(TOLL_ID), "interact", "ring_crate")
		_open_inspection()
	return true


func is_faction_story_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(KIN_ID) \
		or GameState.campaign_state.is_quest_active(TOLL_ID)


func get_objective_text() -> String:
	var kin_stage := GameState.campaign_state.get_quest_stage(KIN_ID)
	if kin_stage != &"":
		match kin_stage:
			&"reef_watch_start": return "KIN BENEATH THE WAVES — FIND THE NURSERY REEF"
			&"reef_watch_cycle": return "KIN BENEATH THE WAVES — LEAVE THE REEF UNTOUCHED"
			&"navy_cannonball": return "KIN BENEATH THE WAVES — RECOVER THE NAVY SIGNAL SHOT"
			&"smuggler_bribe": return "KIN BENEATH THE WAVES — ANSWER THE POACHER'S BRIBE"
		return "KIN BENEATH THE WAVES — SPEAK WITH ILO TANOA"
	var toll_stage := GameState.campaign_state.get_quest_stage(TOLL_ID)
	if toll_stage == &"":
		return ""
	match toll_stage:
		&"ring_crate": return "THE SMUGGLER'S TOLL — COLLECT THE SEALED CRATE"
		&"inspect_crate": return "THE SMUGGLER'S TOLL — DECIDE WHAT YOU NEED TO KNOW"
		&"resolve_crate": return "THE SMUGGLER'S TOLL — %s" % ("CHOOSE WHO GETS THE CRATE" if _delivery_is_undecided() else "DELIVER THE CEREMONIAL GOODS")
	return "THE SMUGGLER'S TOLL — MEET THE LEDGER IN TORTUGA"


func get_status_text() -> String:
	var kin_stage := GameState.campaign_state.get_quest_stage(KIN_ID)
	if kin_stage == &"reef_watch_cycle":
		return "Midnight must pass without anyone touching the marked reef."
	if kin_stage != &"":
		return "Tidewatch Isle • the Clan is judging restraint, not aim."
	if not GameState.campaign_state.is_quest_active(TOLL_ID):
		return ""
	return get_crate_task()


func get_crate_task() -> String:
	if _delivery_is_undecided():
		return "Choose who gets the crate: the Ledger in Tortuga or Matriarch Ilo Tanoa."
	var destination := String(GameState.story_state.get_flag(&"smuggler_crate_destination", "ledger"))
	return "Take the crate to %s." % ("Matriarch Ilo Tanoa" if destination == "ilo" else "the Ledger in Tortuga")


func ilo_uses_authentic_casting() -> bool:
	return CharacterFactory.uses_mesh(ilo, "Islander_Matriarch")


func ledger_uses_authentic_casting() -> bool:
	return CharacterFactory.uses_mesh(ledger, "Smuggler_Ledger")


func tavern_uses_synty_bar() -> bool:
	return is_instance_valid(tavern) and bool(tavern.get_meta("synty_tavern", false))


func _can_offer_kin() -> bool:
	return GameState.campaign_state.is_quest_complete(&"the_ledger_of_the_lost") and not GameState.campaign_state.is_quest_active(KIN_ID) and not GameState.campaign_state.is_quest_complete(KIN_ID)


func _can_offer_toll() -> bool:
	return GameState.campaign_state.is_quest_complete(&"the_ledger_of_the_lost") and not GameState.campaign_state.is_quest_active(TOLL_ID) and not GameState.campaign_state.is_quest_complete(TOLL_ID)


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _open_ilo_offer() -> void:
	dialogue_mode = &"ilo_offer"
	_show("MATRIARCH ILO TANOA", "Every flag that lands here comes to take. I am not asking whether you can apologize. I am asking whether you can be taught: leave a nursery reef whole, recover the Crown's old shot, and choose our waters over a poacher's coin.", "[Enter] Accept the three Tidewatch trials")


func _open_ledger_offer() -> void:
	dialogue_mode = &"ledger_offer"
	_show("THE LEDGER", "Selling fish like an honest soul. I deal in what the Compact taxes and the Navy confiscates. No blood unless someone else brings it first. Collect one sealed crate from the dock and decide how curious you can afford to be.", "[Enter] Accept the Ring's first run")


func _accept_current_offer() -> void:
	if dialogue_mode == &"ilo_offer" and quest_manager.accept_quest(KIN_DATA):
		quest_manager.progress_objective(String(KIN_ID), "talk", "ilo_intro")
	elif dialogue_mode == &"ledger_offer" and quest_manager.accept_quest(TOLL_DATA):
		quest_manager.progress_objective(String(TOLL_ID), "talk", "ledger_intro")
	_close_dialogue()


func _open_bribe() -> void:
	dialogue_mode = &"bribe"
	_show("REEF POACHER", "Look away while my nets work this nursery and twenty clean coins become yours. Ilo need never know which fish vanished.", "This choice changes both morality and faction standing.", ["1  REFUSE THE BRIBE", "2  TAKE THE BRIBE"])


func _resolve_bribe(refuse: bool) -> void:
	if refuse:
		_change_reputation(&"islanders", 20)
		_change_morality(10, "protected_tidewatch_nursery")
	else:
		_change_reputation(&"smugglers", 20)
		_change_reputation(&"islanders", -15)
		_change_morality(-10, "accepted_reef_poaching_bribe")
		GameState.gold += POACHER_BRIBE
		Events.gold_changed.emit(POACHER_BRIBE)
	GameState.remove_item("navy_signal_cannonball", 1)
	GameState.story_state.set_flag(&"ilo_anchor_stone_mission_unlocked", true)
	quest_manager.progress_objective(String(KIN_ID), "choice", "smuggler_bribe")
	_close_dialogue()


func _open_inspection() -> void:
	dialogue_mode = &"inspect"
	_show("SEALED RING CRATE", "The manifest says only ‘salvage rights.’ The lid is loose enough to open without leaving an obvious mark.", "Knowing what is inside makes the next choice deliberate.", ["1  DO NOT LOOK", "2  OPEN THE CRATE"])


func _choose_inspection(inspect: bool) -> void:
	GameState.story_state.set_flag(&"smuggler_crate_inspected", inspect)
	quest_manager.progress_objective(String(TOLL_ID), "choice", "inspect_crate")
	if inspect:
		_open_delivery_choice()
	else:
		GameState.story_state.set_flag(&"smuggler_crate_destination", "ledger")
		_close_dialogue()


## Opened, but the captain walked away before saying where the goods go.
func _delivery_is_undecided() -> bool:
	return GameState.campaign_state.get_quest_stage(TOLL_ID) == &"resolve_crate" \
		and bool(GameState.story_state.get_flag(&"smuggler_crate_inspected", false)) \
		and String(GameState.story_state.get_flag(&"smuggler_crate_destination", "")) == ""


func _open_delivery_choice() -> void:
	dialogue_mode = &"delivery_choice"
	_show("TIDEWATCH CEREMONIAL GOODS", "The crate holds Clan offerings taken without consent. Delivering now is no longer innocent ignorance.", "Choose who gets the crate.", ["1  DELIVER TO THE LEDGER", "2  REDIRECT TO ILO"])


func _choose_delivery(redirect_to_ilo: bool) -> void:
	GameState.story_state.set_flag(&"smuggler_crate_destination", "ilo" if redirect_to_ilo else "ledger")
	_close_dialogue()


func _resolve_crate(redirected: bool) -> void:
	var inspected := bool(GameState.story_state.get_flag(&"smuggler_crate_inspected", false))
	if redirected:
		_change_morality(20, "returned_tidewatch_ceremonial_goods")
		_change_reputation(&"islanders", 25)
		_change_reputation(&"smugglers", -10)
	else:
		_change_reputation(&"smugglers", 20)
		if inspected:
			_change_morality(-20, "delivered_known_stolen_ceremonial_goods")
			_change_reputation(&"islanders", -15)
		GameState.gold += 350
		Events.gold_changed.emit(350)
	GameState.remove_item("smuggler_manifest_crate", 1)
	GameState.story_state.set_flag(&"ledger_second_mission_unlocked", true)
	quest_manager.progress_objective(String(TOLL_ID), "choice", "resolve_crate")


func _change_reputation(faction_id: StringName, amount: int) -> void:
	var value := GameState.campaign_state.modify_reputation(faction_id, amount)
	Events.reputation_changed.emit(String(faction_id), value)


func _change_morality(amount: int, reason: String) -> void:
	GameState.story_state.adjust_morality(amount, reason)
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)


func _show(title: String, body: String, hint: String, choices: Array[String] = []) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint, choices)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
	dialogue_panel.continued.connect(_accept_current_offer)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		match dialogue_mode:
			&"bribe": _resolve_bribe(index == 0)
			&"inspect": _choose_inspection(index == 1)
			&"delivery_choice": _choose_delivery(index == 1)
	)


func _spawn_tidewatch_cast() -> void:
	ilo = CharacterFactory.spawn(world, "MatriarchIloTanoa", "Islander_Matriarch", _ground_point("cannibal_cay", Vector3(4.0, 0.0, -3.0)), "MATRIARCH ILO TANOA\n[E] TALK")
	ilo.rotation.y = -0.6
	reef_smuggler = CharacterFactory.spawn(world, "TidewatchReefPoacher", "Character_Pirate_Seaman_01", _ground_point("cannibal_cay", Vector3(30.0, 0.0, 18.0)), "REEF POACHER\n[E] ANSWER")


func _spawn_tortuga_hub() -> void:
	# The bar floor clears the sand under it.
	var tavern_position := _ground_point("tortuga", TAVERN_SPOT) + Vector3.UP * 0.06
	tavern = TAVERN_SCENE.instantiate() as Node3D
	tavern.name = "TortugaTavern"
	tavern.set_meta("synty_tavern", true)
	tavern.scale = Vector3.ONE
	world.add_child(tavern)
	tavern.global_position = tavern_position
	ledger = CharacterFactory.spawn(world, "TheLedger", "Smuggler_Ledger", tavern_position + Vector3(3.0, 0.1, 1.5), "THE LEDGER\n[E] TALK")
	ledger.rotation.y = 2.4


func _spawn_trial_props() -> void:
	reef_marker = REEF_MARKER_SCENE.instantiate() as Node3D
	reef_marker.name = "TidewatchNurseryReefMarker"
	world.add_child(reef_marker)
	reef_marker.global_position = _ground_point("cannibal_cay", Vector3(34.0, 0.0, 8.0))
	_add_prompt(reef_marker, "NURSERY REEF\n[E] BEGIN WATCH", 2.9)
	cannonball_cache = CANNONBALL_SCENE.instantiate() as Node3D
	cannonball_cache.name = "CoralEncrustedSignalShot"
	world.add_child(cannonball_cache)
	# Sunk a little, so the downhill end of the crate meets the sand.
	cannonball_cache.global_position = _ground_point("cannibal_cay", Vector3(24.5, 0.0, 30.0)) + Vector3.DOWN * 0.1
	_add_prompt(cannonball_cache, "NAVY SIGNAL SHOT\n[E] RECOVER")
	ring_crate = CRATE_SCENE.instantiate() as Node3D
	ring_crate.name = "SmugglersRingCrate"
	world.add_child(ring_crate)
	var fishing: Node3D = world.get_fishing_activity_for_island("tortuga")
	ring_crate.global_position = fishing.global_position + Vector3(2.0, 0.02, 0.85) if is_instance_valid(fishing) else _ground_point("tortuga", Vector3(52.0, 0.0, 4.0))
	_add_prompt(ring_crate, "SEALED RING CRATE\n[E] COLLECT")


func _add_prompt(parent: Node3D, text: String, height := 1.6) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * height
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 34
	prompt.outline_size = 9
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _update_prompts() -> void:
	var target := _target() if not dialogue_open and not world.is_key_taken_before(self) else null
	ilo.set_interaction_available(target == ilo)
	reef_smuggler.set_interaction_available(target == reef_smuggler)
	ledger.set_interaction_available(target == ledger)
	reef_marker.get_node("Prompt").visible = target == reef_marker
	cannonball_cache.get_node("Prompt").visible = target == cannonball_cache
	var crate_prompt := ring_crate.get_node("Prompt") as Label3D
	crate_prompt.text = "SEALED RING CRATE\n[E] COLLECT" if GameState.campaign_state.get_quest_stage(TOLL_ID) == &"ring_crate" else "RING CRATE\n[E] DECIDE"
	crate_prompt.visible = target == ring_crate


func _ground_point(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or not island.builder or not island.builder.terrain_generator:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.02, local.z)
