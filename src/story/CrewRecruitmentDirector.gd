class_name CrewRecruitmentDirector
extends Node

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const WRIT_SCENE := preload("res://Assets/models/props/sealed_papers.tscn")
const TOKEN_SCENE := preload("res://Assets/models/props/oath_token.tscn")
const NELL_DATA := preload("res://src/quests/data/nells_debt.tres")
const COOP_DATA := preload("res://src/quests/data/a_cooks_share.tres")
const NYX_DATA := preload("res://src/quests/data/nyxs_captains_oath.tres")
const INTERACT_RANGE := 4.25

const RECRUIT_MISSIONS: Dictionary = {
	&"nell_finch": {"quest_id": &"nells_debt", "name": "Nell Finch", "role": &"master_gunner", "wage": 35, "loyalty": 55, "character": "Character_Female_Pirate_01", "look": &"nell"},
	&"coop_barrett": {"quest_id": &"a_cooks_share", "name": "Coop Barrett", "role": &"cook", "wage": 20, "loyalty": 65},
	&"nyx_marrow": {"quest_id": &"nyxs_captains_oath", "name": "Nyx Marrow", "role": &"first_captain", "wage": 50, "loyalty": 70, "character": "Character_Female_Wench_01", "look": &"nyx"},
}

var world: WorldGame
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _joining_recruit: StringName = &""
var recruits: Dictionary = {}
var mission_props: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	for data in [NELL_DATA, COOP_DATA, NYX_DATA]:
		quest_manager.register_quest(data)
	_build_dialogue()
	_spawn_recruits()
	_spawn_mission_props()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()
		get_viewport().set_input_as_handled()


func request_recruitment(recruit_id: StringName) -> String:
	if not RECRUIT_MISSIONS.has(recruit_id):
		return "That notice is no longer on the board."
	var entry: Dictionary = RECRUIT_MISSIONS[recruit_id]
	if bool(GameState.story_state.get_flag(StringName("crew_%s" % recruit_id), false)):
		return "%s is already in your company." % entry.name
	if recruit_id == &"nell_finch" and GameState.story_state.get_morality_tier() == &"dreaded":
		return "Nell will not bind her family to a captain the ports call Dreaded."
	if recruit_id == &"nyx_marrow" and PrizeCaptainOutcomes.is_nyx_lost():
		return "Nyx Marrow's notice is torn down. You settled her fate aboard the Mourning Star."
	if recruit_id == &"nyx_marrow" and not _nyx_is_eligible():
		return "Nyx's private notice appears only after you tell her the wreck's truth and offer redemption."
	var quest_id := StringName(entry.quest_id)
	if GameState.campaign_state.is_quest_active(quest_id):
		return "%s's personal mission is already in your log." % entry.name
	var data := _quest_data(recruit_id)
	if not quest_manager.accept_quest(data):
		return "%s is not ready to sign beneath your flag." % entry.name
	quest_manager.progress_objective(String(quest_id), "interact", "%s_notice" % recruit_id.trim_suffix("_finch").trim_suffix("_barrett").trim_suffix("_marrow"))
	return _mission_start_text(recruit_id)


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _get_nearest_recruit() != &""


## The one recruit who shows the key and answers it.
func _get_nearest_recruit() -> StringName:
	var nearest := &""
	var best := INF
	for recruit_id: StringName in recruits:
		if not _near_recruit(recruit_id):
			continue
		var distance: float = world.player.global_position.distance_to((recruits[recruit_id] as Node3D).global_position)
		if distance < best:
			best = distance
			nearest = recruit_id
	return nearest


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _try_mission_prop(&"nell_debt_writ", &"nells_debt"):
		_show("CANCELLED INDENTURE", "The debt roll bears Nell's wages, her mother's cottage, and a blank space for interest. You take the original before another number can be added.", "Return it to Nell in Tortuga.")
		return true
	if _try_mission_prop(&"nyx_oath_token", &"nyxs_captains_oath"):
		_show("THE OLD CAPTAIN'S TOKEN", "Salt has blackened the token, but both names remain: yours and Nyx's, struck at equal depth.", "Bring it to Nyx in Tortuga.")
		return true
	match _get_nearest_recruit():
		&"nell_finch": return _interact_nell()
		&"coop_barrett": return _interact_coop()
		&"nyx_marrow": return _interact_nyx()
	return false


func is_active() -> bool:
	for entry_value in RECRUIT_MISSIONS.values():
		var quest_id := StringName((entry_value as Dictionary).quest_id)
		if GameState.campaign_state.is_quest_active(quest_id):
			return true
	return false


func get_objective_text() -> String:
	for recruit_id in RECRUIT_MISSIONS:
		var quest_id := StringName(RECRUIT_MISSIONS[recruit_id].quest_id)
		if not GameState.campaign_state.is_quest_active(quest_id):
			continue
		match GameState.campaign_state.get_quest_stage(quest_id):
			&"nell_debt_writ": return "NELL'S DEBT — RECOVER THE WRIT AT FORTALEZA"
			&"nell_return": return "NELL'S DEBT — RETURN TO NELL IN TORTUGA"
			&"find_coop": return "A COOK'S SHARE — FIND COOP ON ISLA PERDITA"
			&"coop_rations": return "A COOK'S SHARE — SHARE FOOD OR A FRESH CATCH"
			&"nyx_oath_token": return "A CAPTAIN'S OATH — SEARCH THE ORIGINAL WRECK"
			&"nyx_return": return "A CAPTAIN'S OATH — RETURN TO NYX IN TORTUGA"
	return "CREW — PERSONAL MISSIONS"


func get_status_text() -> String:
	return "Finish this and there is a new hand aboard."


func _interact_nell() -> bool:
	var stage := GameState.campaign_state.get_quest_stage(&"nells_debt")
	if stage == &"nell_return":
		quest_manager.progress_objective("nells_debt", "talk", "nell_return")
		_recruit(&"nell_finch")
		_show("NELL FINCH — MASTER GUNNER", "Nell burns the writ without reading the total. ‘My aim is yours when the guns run out. My family remains mine.’", "Nell joins with 55 loyalty and a 35g wage.")
		return true
	_show("NELL FINCH", "The Crown owns every coin I have not earned yet. Bring me the original indenture and I can choose which flag receives my guns.", "Read Nell's notice on the Tortuga crew board.")
	return true


func _interact_coop() -> bool:
	var stage := GameState.campaign_state.get_quest_stage(&"a_cooks_share")
	if stage == &"find_coop":
		quest_manager.progress_objective("a_cooks_share", "talk", "find_coop")
		_show("COOP BARRETT", "‘Three captains promised wages. None left food. Share one ration—or one fish you caught—and I will believe your galley has room for people.’", "Bring Coop food or a fresh catch.")
		return true
	if stage == &"coop_rations":
		var ration := _take_ration()
		if ration.is_empty():
			_show("COOP BARRETT", "‘Gold does not simmer. Bring food from a port or catch something from the sea.’", "Any food ration or edible fish will do.")
			return true
		quest_manager.progress_objective("a_cooks_share", "give", "coop_rations")
		_recruit(&"coop_barrett")
		_show("COOP BARRETT — SHIP'S COOK", "Coop divides the meal in half before taking a bite. ‘A captain who shares before bargaining gets my best pot.’", "Coop joins with 65 loyalty and a 20g wage.")
		return true
	_show("COOP BARRETT", "‘If you found my name on a board, somebody still remembers I can turn hardtack into supper.’", "His personal mission begins at Tortuga's crew board.")
	return true


func _interact_nyx() -> bool:
	var stage := GameState.campaign_state.get_quest_stage(&"nyxs_captains_oath")
	if stage == &"nyx_return":
		quest_manager.progress_objective("nyxs_captains_oath", "talk", "nyx_return")
		_recruit(&"nyx_marrow")
		_show("NYX MARROW — FIRST CAPTAIN", "Nyx closes her hand over the old token. ‘Beside you, then. My ship, my judgment, your fleet—and no more useful lies.’", "Nyx joins with 70 loyalty and a 50g wage.")
		return true
	_show("NYX MARROW", "‘Truth made conversation possible. It did not make me anyone's subordinate. Find the token we struck before the wreck.’", "Search the first wreck for the token, then bring it to Nyx.")
	return true


func _recruit(recruit_id: StringName) -> void:
	_joining_recruit = recruit_id
	var entry: Dictionary = RECRUIT_MISSIONS[recruit_id]
	GameState.story_state.set_flag(StringName("crew_%s" % recruit_id), true)
	GameState.story_state.set_flag(StringName("crew_%s_role" % recruit_id), entry.role)
	GameState.story_state.set_flag(StringName("crew_%s_wage" % recruit_id), entry.wage)
	GameState.story_state.set_flag(StringName("crew_%s_loyalty" % recruit_id), entry.loyalty)


func _take_ration() -> String:
	if GameState.has_item("food"):
		GameState.remove_item("food", 1)
		return "food"
	for fish_id in ItemDatabase.get_items_by_type("fish"):
		if GameState.has_item(fish_id):
			GameState.remove_item(fish_id, 1)
			return fish_id
	return ""


func _try_mission_prop(target_id: StringName, quest_id: StringName) -> bool:
	var prop := mission_props.get(target_id) as Node3D
	if not is_instance_valid(prop) or not prop.visible or not _near(prop):
		return false
	if GameState.campaign_state.get_quest_stage(quest_id) != target_id:
		return false
	if quest_manager.progress_objective(String(quest_id), "interact", String(target_id)):
		prop.visible = false
		return true
	return false


func _spawn_recruits() -> void:
	recruits[&"nell_finch"] = CharacterFactory.spawn(world, "NellFinch", RECRUIT_MISSIONS[&"nell_finch"].character, _ground_point(&"tortuga", Vector3(8.0, 0.0, 8.0)), "NELL FINCH\n[E] TALK")
	recruits[&"coop_barrett"] = CharacterFactory.spawn(world, "CoopBarrett", "Character_Pirate_Seaman_01", _ground_point(&"isla_perdita", Vector3(5.0, 0.0, -5.0)), "COOP BARRETT\n[E] TALK")
	recruits[&"nyx_marrow"] = CharacterFactory.spawn(world, "NyxMarrowRecruit", RECRUIT_MISSIONS[&"nyx_marrow"].character, _ground_point(&"tortuga", Vector3(12.0, 0.0, 5.0)), "NYX MARROW\n[E] TALK")
	for recruit_id: StringName in [&"nell_finch", &"nyx_marrow"]:
		CharacterFactory.apply_look(recruits[recruit_id], RECRUIT_MISSIONS[recruit_id].look)


func _spawn_mission_props() -> void:
	mission_props[&"nell_debt_writ"] = _spawn_prop("NellDebtWrit", WRIT_SCENE, _ground_point(&"fortaleza", Vector3(8.0, 0.0, -5.0)), "NELL'S DEBT WRIT\n[E] TAKE")
	mission_props[&"nyx_oath_token"] = _spawn_prop("NyxOathToken", TOKEN_SCENE, _ground_point(&"port_royal", Vector3(36.5, 0.0, 14.0)), "OLD CAPTAIN'S TOKEN\n[E] RECOVER")


func _spawn_prop(node_name: String, scene: PackedScene, position: Vector3, prompt_text: String) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.name = node_name
	world.add_child(prop)
	prop.global_position = position
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.5
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 26
	prompt.outline_size = 7
	prompt.no_depth_test = true
	prompt.text = prompt_text
	prop.add_child(prompt)
	return prop


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var nearest := &"" if dialogue_open or world.is_key_taken_before(self) else _get_nearest_recruit()
	for recruit_id: StringName in recruits:
		var recruit := recruits[recruit_id] as StoryNPC
		if is_instance_valid(recruit):
			var gone := _has_left(recruit_id)
			world.set_surface_actor_visible(recruit, not gone or (dialogue_open and recruit_id == _joining_recruit))
			recruit.set_interaction_available(recruit_id == nearest)
	for target_id in mission_props:
		var prop := mission_props[target_id] as Node3D
		var prompt := prop.get_node_or_null("Prompt") as Label3D if is_instance_valid(prop) else null
		if prompt:
			var quest_id := &"nells_debt" if target_id == &"nell_debt_writ" else &"nyxs_captains_oath"
			prompt.visible = not dialogue_open and prop.visible and _near(prop) and GameState.campaign_state.get_quest_stage(quest_id) == target_id


func _nyx_is_eligible() -> bool:
	return String(GameState.story_state.get_flag(&"nyx_resolution", "")) == "truth" and String(GameState.story_state.get_flag(&"nyx_stance", "")) == "redeem"


func _near_recruit(recruit_id: StringName) -> bool:
	return not _has_left(recruit_id) and _near(recruits.get(recruit_id) as Node3D)


## Joined the crew, or left it again: no longer waits ashore.
func _has_left(recruit_id: StringName) -> bool:
	return bool(GameState.story_state.get_flag(StringName("crew_%s" % recruit_id), false)) \
			or bool(GameState.story_state.get_flag(StringName("crew_%s_departed" % recruit_id), false)) \
			or (recruit_id == &"nyx_marrow" and PrizeCaptainOutcomes.is_nyx_lost())


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _quest_data(recruit_id: StringName) -> QuestData:
	match recruit_id:
		&"nell_finch": return NELL_DATA
		&"coop_barrett": return COOP_DATA
		&"nyx_marrow": return NYX_DATA
	return null


func _mission_start_text(recruit_id: StringName) -> String:
	match recruit_id:
		&"nell_finch": return "Nell's notice names a Navy indenture office at Fortaleza. Recover the original debt writ."
		&"coop_barrett": return "A cook named Coop Barrett was left starving in Isla Perdita's ruins. Find him—and bring food, not a hiring purse."
		&"nyx_marrow": return "Nyx asks for the old captain's token still lying near the original wreck at Port Royal."
	return "Personal mission added to the Captain's Log."


func _ground_point(island_id: StringName, offset: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	if island == null:
		return Vector3.ZERO
	var base := island.get_settlement_center_world() + offset
	var local := base - island.global_position
	base.y = island.global_position.y + Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z) + 0.02
	return base


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close_dialogue)


func _show(title: String, body: String, hint: String) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	_joining_recruit = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
