class_name LedgerLostDirector
extends Node

const QUEST_ID: StringName = &"the_ledger_of_the_lost"
const QUEST_DATA := preload("res://src/quests/data/the_ledger_of_the_lost.tres")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const INTERACT_RANGE := 4.0
const TOKEN_ITEMS: Array[String] = ["relic", "gem_sapphire"]
const TOKEN_MAPS: Array[StringName] = [&"perdita_cache", &"skull_cove_relic", &"mansion_sapphire"]
const NEXT_STEPS := {
	&"celeste": "TAKE YOUR FIND TO CELESTE ON PORT ROYAL",
	&"ask_perdita": "ASK CELESTE ON PORT ROYAL FOR THE PERDITA CHART",
	&"ask_skull": "ASK CELESTE ON PORT ROYAL FOR THE SKULL COVE CHART",
	&"perdita_cache": "DIG AT THE X ON ISLA PERDITA",
	&"skull_cove_relic": "DIG UP THE RELIC ON SKULL COVE",
	&"mansion_sapphire": "DIG UP THE SAPPHIRE ON MANSION ISLE",
	&"rumor": "HEAR THE SAPPHIRE RUMOR AT THE TORTUGA BOARD",
	&"vault": "SEARCH THE ISLA PERDITA VAULT AFTER DARK",
}

var world: WorldGame
var quest_manager: QuestManager
var dialogue_layer: CanvasLayer
var dialogue_panel: DialoguePanel
var dialogue_open: bool = false
var dialogue_mode: StringName = &""

func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(QUEST_DATA)
	dialogue_layer = CanvasLayer.new()
	dialogue_layer.layer = 11
	add_child(dialogue_layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_accept_quest)
	dialogue_panel.choice_selected.connect(_resolve_stance)

func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
	elif dialogue_mode == &"offer" and key in [KEY_ENTER, KEY_SPACE]:
		_accept_quest()
	elif dialogue_mode == &"choice" and key in [KEY_1, KEY_2, KEY_3]:
		_resolve_stance(int(key - KEY_1))

func try_interact() -> bool:
	if dialogue_open:
		return true
	if not _is_near_celeste():
		return false
	if _can_offer():
		_open_offer()
		return true
	if GameState.campaign_state.get_quest_stage(QUEST_ID) == &"nyx_stance":
		_open_choice()
		return true
	return false

func is_ledger_lost_active() -> bool:
	return dialogue_open or GameState.campaign_state.is_quest_active(QUEST_ID)

func get_offer_objective() -> String:
	return "THE LEDGER OF THE LOST — %s" % NEXT_STEPS[_next_step()] if _is_next() else ""

func get_guidance_target() -> Vector3:
	var accepted: bool = GameState.campaign_state.is_quest_active(QUEST_ID)
	if not (_is_next() or accepted) or world == null:
		return Vector3.ZERO
	var step := &"celeste" if accepted else _next_step()
	if step == &"rumor":
		return _position_of(world.tortuga_hub_director.get("rumor_board") if world.tortuga_hub_director else null)
	if step == &"vault":
		return _position_of(world.perdita_skeleton_director.get("vault_chest") if world.perdita_skeleton_director else null)
	if step in TOKEN_MAPS:
		return world.treasure_director.get_target_position() if world.treasure_director and world.treasure_director.is_active() else Vector3.ZERO
	return _position_of(world.mentor_director.mentors.get(&"treasure") if world.mentor_director else null)

func get_objective_text() -> String:
	if not GameState.campaign_state.is_quest_active(QUEST_ID):
		return get_offer_objective()
	return "THE LEDGER OF THE LOST — CHOOSE YOUR COURSE TO NYX" if GameState.campaign_state.get_quest_stage(QUEST_ID) == &"nyx_stance" else "THE LEDGER OF THE LOST — BRING THE RELIC TO CELESTE"

func get_status_text() -> String:
	if _is_next() and not _has_token() and not _tokens_spent():
		return "Celeste needs the Skull Cove relic or the Mansion sapphire before she will talk."
	return "Celeste has named the Mourning Star and the sister who commands her." if GameState.campaign_state.get_quest_stage(QUEST_ID) == &"nyx_stance" else "Cartographer Celeste Marrow, Port Royal"

func _can_offer() -> bool:
	return _is_next() and (_has_token() or _tokens_spent())

func _is_next() -> bool:
	return GameState.campaign_state.is_quest_complete(&"the_kings_seal") and not GameState.campaign_state.is_quest_active(QUEST_ID) and not GameState.campaign_state.is_quest_complete(QUEST_ID)

func _has_token() -> bool:
	return TOKEN_ITEMS.any(func(item: String) -> bool: return GameState.has_item(item))

## Both finds were dug up and lost, and the vault is empty: Celeste must not wait forever.
func _tokens_spent() -> bool:
	return GameState.campaign_state.is_treasure_complete(&"skull_cove_relic") \
		and GameState.campaign_state.is_treasure_complete(&"mansion_sapphire") \
		and bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false))

func _next_step() -> StringName:
	if _has_token() or _tokens_spent():
		return &"celeste"
	var campaign = GameState.campaign_state
	if campaign.active_treasure_map in TOKEN_MAPS:
		return campaign.active_treasure_map
	if not campaign.is_treasure_complete(&"skull_cove_relic"):
		return &"ask_skull" if campaign.is_treasure_complete(&"perdita_cache") else &"ask_perdita"
	return &"vault" if campaign.is_treasure_complete(&"mansion_sapphire") else &"rumor"

func _position_of(node: Variant) -> Vector3:
	return (node as Node3D).global_position + Vector3.UP * 1.6 if is_instance_valid(node) else Vector3.ZERO

func _is_near_celeste() -> bool:
	if not world or not world.mentor_director:
		return false
	var celeste: Node3D = world.mentor_director.mentors.get(&"treasure") as Node3D
	return is_instance_valid(celeste) and world.player.global_position.distance_to(celeste.global_position) <= INTERACT_RANGE

func _open_offer() -> void:
	dialogue_open = true
	dialogue_mode = &"offer"
	dialogue_panel.show_message("CARTOGRAPHER CELESTE MARROW", "I know this mark. The Mourning Star was declared lost with all hands—but she still sails. My sister Nyx commands her now, and some of your scattered crew believe you abandoned them.", "[Enter] Recover Memory Fragment IV")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _accept_quest() -> void:
	if dialogue_mode != &"offer":
		return
	if quest_manager.accept_quest(QUEST_DATA):
		quest_manager.progress_objective(String(QUEST_ID), "talk", "celeste_relic")
	_open_choice()

func _open_choice() -> void:
	dialogue_open = true
	dialogue_mode = &"choice"
	dialogue_panel.show_message("MEMORY FRAGMENT IV — THE FLAGSHIP AND CREW", "The storm returns with a face: someone shouting your old name, reaching for a line that snapped before either hand closed. Nyx and the Mourning Star are the surviving edge of that memory.", "What you choose changes how you meet her in the end.", ["1  BRING HER HOME", "2  BETWEEN US", "3  LEAVE THE GHOST LOST"])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resolve_stance(index: int) -> void:
	if GameState.campaign_state.get_quest_stage(QUEST_ID) != &"nyx_stance":
		return
	var stance := "neutral"
	var morality := 0
	match index:
		0:
			stance = "redeem"
			morality = 15
		1:
			stance = "neutral"
		2:
			stance = "avoid"
			morality = -15
		_:
			return
	GameState.story_state.set_flag(&"nyx_stance", stance)
	if morality != 0:
		GameState.story_state.adjust_morality(morality, "nyx_stance_%s" % stance)
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "nyx_stance")
	if GameState.has_item("relic"):
		GameState.remove_item("relic", 1)
	elif GameState.has_item("gem_sapphire"):
		GameState.remove_item("gem_sapphire", 1)
	GameState.story_state.set_flag(&"mourning_star_route_unlocked", true)
	if GameState.story_state.unlock_memory(&"flagship_and_crew"):
		Events.memory_unlocked.emit(&"flagship_and_crew")
	quest_manager.progress_objective(String(QUEST_ID), "choice", "nyx_stance")
	_close()

func _close() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
