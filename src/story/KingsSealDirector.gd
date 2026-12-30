class_name KingsSealDirector
extends Node

## Thin presentation/world director for Quest 5. QuestManager owns sequential
## progress and rewards; this node owns the branch giver, dialogue and choices.

const QUEST_ID: StringName = &"the_kings_seal"
const QUEST_DATA := preload("res://src/quests/data/the_kings_seal.tres")
const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const BRASK_CHARACTER := "Character_Pirate_First_Mate_01"
const BRASK_MESH_PATH := "res://Assets/PolygonPirates/Models/Characters/extracted/Character_Pirate_First_Mate_01.mesh"
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

const INTERACT_RANGE := 4.0

var world: WorldGame
var quest_manager: QuestManager
var brask: StoryNPC
var dialogue_layer: CanvasLayer
var dialogue_panel: DialoguePanel
var dialogue_open: bool = false
var dialogue_mode: StringName = &""


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(QUEST_DATA)
	_build_dialogue()
	_spawn_brask()


func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	var giver_relevant := _can_offer_quest() or stage in [&"commission_offer", &"commission_choice"]
	var giver := get_branch_giver()
	if giver_relevant and is_instance_valid(giver):
		giver.set_interaction_available(_is_near(giver) and not dialogue_open)
	if is_instance_valid(brask):
		if not giver_relevant or giver != brask:
			brask.set_interaction_available(false)
	if stage == &"mara_review" and is_instance_valid(world.story_director.mara) and _is_near(world.story_director.mara) and not dialogue_open:
		world.story_director.mara.set_interaction_available(true)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode == &"offer" and key in [KEY_ENTER, KEY_SPACE]:
		_accept_quest()
	elif dialogue_mode == &"choice" and key in [KEY_1, KEY_2, KEY_3]:
		_resolve_commission_choice(int(key - KEY_1))
	elif dialogue_mode == &"mara_review" and key in [KEY_ENTER, KEY_SPACE]:
		_complete_mara_review()


func can_show_mara() -> bool:
	return GameState.campaign_state.get_quest_stage(QUEST_ID) == &"mara_review" \
		and _is_near(world.story_director.mara)


func try_interact() -> bool:
	if dialogue_open:
		return true
	var giver := get_branch_giver()
	if _can_offer_quest() and _is_near(giver):
		_open_offer()
		return true
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	if stage == &"commission_choice" and _is_near(giver):
		_open_choice()
		return true
	if can_show_mara():
		_open_mara_review()
		return true
	return false


func is_kings_seal_active() -> bool:
	return dialogue_open or GameState.campaign_state.is_quest_active(QUEST_ID)


func get_offer_objective() -> String:
	if not _can_offer_quest():
		return ""
	var giver := "SGT. IRONSIDES VANE ON PORT ROYAL" if get_branch_giver_id() == &"ironsides" else "QUARTERMASTER BRASK ON SKULL COVE"
	return "THE KING'S SEAL — SEE %s" % giver


func get_guidance_target() -> Vector3:
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	var who: Node3D = world.story_director.mara if stage == &"mara_review" else get_branch_giver()
	if not (_can_offer_quest() or GameState.campaign_state.is_quest_active(QUEST_ID)) or not is_instance_valid(who):
		return Vector3.ZERO
	return who.global_position + Vector3.UP * 1.6


func get_objective_text() -> String:
	if not GameState.campaign_state.is_quest_active(QUEST_ID):
		return get_offer_objective()
	match GameState.campaign_state.get_quest_stage(QUEST_ID):
		&"commission_choice": return "THE KING'S SEAL — DECIDE THE COMMISSION'S FATE"
		&"mara_review": return "THE KING'S SEAL — SHOW THE COMMISSION TO MARA"
	return "THE KING'S SEAL — MEET %s" % ("IRONSIDES VANE" if get_branch_giver_id() == &"ironsides" else "QUARTERMASTER BRASK")


func get_status_text() -> String:
	match GameState.campaign_state.get_quest_stage(QUEST_ID):
		&"commission_choice": return "The same life now carries a Navy seal and a black-sail crew oath."
		&"mara_review": return "Mara is waiting at the Port Royal dock."
	return "Training ground, Port Royal" if get_branch_giver_id() == &"ironsides" else "Skull Cove high ground"


## Read each time: the patron is chosen long after the world is built.
func get_branch_giver_id() -> StringName:
	return &"ironsides" if String(GameState.story_state.get_flag(&"patron_faction", "pirates")) == "navy" else &"brask"


func get_branch_giver() -> StoryNPC:
	if get_branch_giver_id() == &"ironsides" and world and world.mentor_director:
		return world.mentor_director.mentors.get(&"combat") as StoryNPC
	return brask


func brask_uses_first_mate_mesh() -> bool:
	if not is_instance_valid(brask):
		return false
	var mesh := _find_visible_character_mesh(brask)
	return mesh != null and mesh.mesh != null and mesh.mesh.resource_path.to_lower() == BRASK_MESH_PATH.to_lower()


func _can_offer_quest() -> bool:
	return (
		GameState.campaign_state.is_quest_complete(&"ashes_of_the_brig")
		and not GameState.campaign_state.is_quest_active(QUEST_ID)
		and not GameState.campaign_state.is_quest_complete(QUEST_ID)
	)


func _is_near(target: Node3D) -> bool:
	return is_instance_valid(target) and world.player.global_position.distance_to(target.global_position) <= INTERACT_RANGE


func _open_offer() -> void:
	dialogue_mode = &"offer"
	dialogue_open = true
	var navy := get_branch_giver_id() == &"ironsides"
	var title := "SGT. ‘IRONSIDES’ VANE" if navy else "QUARTERMASTER BRASK"
	var message := (
		"Command ran your description past the muster rolls. Found something. I don't like what it means for my sister, so I'm bringing it to you before I bring it to them."
		if navy
		else "Boys lifted this dispatch pouch off a cutter last week. Means nothing to them. Means something to you—your name's half-burned into the cover."
	)
	dialogue_panel.show_message(title, message, "[Enter] Examine the Crown Navy commission")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _accept_quest() -> void:
	if quest_manager.accept_quest(QUEST_DATA):
		quest_manager.progress_objective(String(QUEST_ID), "talk", "commission_offer")
	_open_choice()


func _open_choice() -> void:
	dialogue_mode = &"choice"
	dialogue_open = true
	dialogue_panel.show_message(
		"MEMORY FRAGMENT III — A NAVY CONTRADICTION",
		"HMS Providence. A Crown commission under Governor-General Adair Voss. The coat and quarterdeck surface in daylight—your own voice reciting orders before it ever swore the black-sail oath.",
		"Choose what survives of the commission.",
		["1  SURRENDER IT", "2  BURN IT", "3  SHOW MARA"]
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resolve_commission_choice(choice_index: int) -> void:
	if GameState.campaign_state.get_quest_stage(QUEST_ID) != &"commission_choice":
		return
	match choice_index:
		0:
			GameState.story_state.set_flag(&"commission_resolution", "commission_surrendered")
			_change_reputation(&"navy", 15)
			_change_morality(5, "surrendered_navy_commission")
		1:
			GameState.story_state.set_flag(&"commission_resolution", "commission_burned")
			_change_reputation(&"pirates", 10)
			_change_morality(-5, "burned_navy_commission")
		2:
			GameState.story_state.set_flag(&"commission_resolution", "commission_shown_mara")
			_change_morality(5, "trusted_mara_with_commission")
		_:
			return
	quest_manager.progress_objective(String(QUEST_ID), "choice", "commission_choice")
	if choice_index == 2:
		_close_dialogue()
	else:
		quest_manager.progress_objective(String(QUEST_ID), "talk", "mara_review")
		_finalize_memory()
		_close_dialogue()


func _open_mara_review() -> void:
	dialogue_mode = &"mara_review"
	dialogue_open = true
	dialogue_panel.show_message(
		"MARA VANE",
		"A Navy officer who fell in with pirates, or a pirate who once wore the King's coat and never told a soul. Either one explains why you move like you were trained to lead, not just survive.",
		"[Enter] Trust Mara with the commission"
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _complete_mara_review() -> void:
	if quest_manager.progress_objective(String(QUEST_ID), "talk", "mara_review"):
		_finalize_memory()
	_close_dialogue()


func _finalize_memory() -> void:
	if GameState.story_state.unlock_memory(&"navy_seal"):
		Events.memory_unlocked.emit(&"navy_seal")
	GameState.story_state.set_flag(&"voss_commission_dialogue_unlocked", true)


func _change_reputation(faction_id: StringName, amount: int) -> void:
	var value := GameState.campaign_state.modify_reputation(faction_id, amount)
	Events.reputation_changed.emit(String(faction_id), value)


func _change_morality(amount: int, reason: String) -> void:
	GameState.story_state.adjust_morality(amount, reason)
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dialogue() -> void:
	dialogue_layer = CanvasLayer.new()
	dialogue_layer.name = "DialogueLayer"
	dialogue_layer.layer = 11
	add_child(dialogue_layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "DialoguePanel"
	dialogue_layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_on_dialogue_continued)
	dialogue_panel.choice_selected.connect(_resolve_commission_choice)


func _on_dialogue_continued() -> void:
	match dialogue_mode:
		&"offer": _accept_quest()
		&"mara_review": _complete_mara_review()


func _spawn_brask() -> void:
	var island := world.islands.get("skull_cove") as Island
	if island == null:
		return
	brask = STORY_NPC_SCENE.instantiate() as StoryNPC
	brask.name = "QuartermasterBrask"
	var old_model := brask.get_node_or_null("Model")
	if old_model:
		brask.remove_child(old_model)
		old_model.free()
	var model := StoryCharacterFactory.build_model_for_character(BRASK_CHARACTER)
	if model == null:
		return
	model.name = "Model"
	brask.add_child(model)
	brask.character_source = StringName(BRASK_CHARACTER)
	var local_position := Vector3(6.0, 0.0, -5.0)
	var height := 1.0
	if island.builder and island.builder.terrain_generator:
		height = Grounding.mesh_height(island.builder.terrain_generator, local_position.x, local_position.z) + 0.08
	brask.position = island.global_position + Vector3(local_position.x, height, local_position.z)
	brask.rotation.y = PI * 0.75
	var prompt := brask.get_node("Prompt") as Label3D
	prompt.text = "QUARTERMASTER BRASK\n[E] TALK"
	world.add_child(brask)


func _find_visible_character_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.visible and String(node.name).begins_with("Character_"):
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_visible_character_mesh(child)
		if found:
			return found
	return null
