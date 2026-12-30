class_name ColdwaterCurseDirector
extends Node

const SHIP_DISPLAY_OFFSET := Vector3(14.0, 0.25, 6.0)
const SHRINE_HOARD_OFFSET := Vector3(-2.4, 0.3, -4.2)

const QUEST_DATA := preload("res://src/quests/data/coldwaters_curse.tres")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const REQUIEM_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_01.tscn")
const LOG_SCENE := preload("res://Assets/models/props/salt_log.tscn")
const CHEST_SCENE := preload("res://Assets/models/props/shrine_hoard.tscn")
const LANTERN_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_BottleTorch_01.tscn")
const INTERACT_RANGE := 4.5

var world: Node3D
var quest_manager: QuestManager
var requiem: Node3D
var captains_log: Node3D
var shrine_hoard: Node3D
var day_crew: Array[Node3D] = []
var night_crew: Array[Node3D] = []
var kade_night: Node3D
var wick_night: Node3D
var cove_light: OmniLight3D
var hoard_fight_active := false
var hoard_enemies: Array[Node] = []
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""


func setup(owner_world: Node3D) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(QUEST_DATA)
	_build_dialogue()
	_spawn_coldwater_cove()


func _process(_delta: float) -> void:
	var night := _is_night()
	var stage := GameState.campaign_state.get_quest_stage(&"coldwaters_curse")
	var release_cycle := int(GameState.story_state.get_flag(&"coldwater_release_cycle", -1))
	var release_visible: bool = String(GameState.story_state.get_flag(&"coldwater_ending", "")) == "restitution" and not night and world.day_night.completed_cycles <= release_cycle
	for actor in day_crew:
		actor.visible = release_visible
	for actor in night_crew:
		actor.visible = night and stage in [&"wick_parley", &"shrine_hoard_choice"] and not hoard_fight_active
	if is_instance_valid(cove_light):
		cove_light.visible = night
	_update_prompts(night)


func begin_from_rumor() -> bool:
	if GameState.campaign_state.is_quest_active(&"coldwaters_curse") or GameState.campaign_state.is_quest_complete(&"coldwaters_curse"):
		return false
	if not quest_manager.accept_quest(QUEST_DATA):
		return false
	quest_manager.progress_objective("coldwaters_curse", "talk", "coldwater_rumor")
	return true


## True where the Ledger answers E here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	var ledger := _get_ledger()
	return bool(GameState.story_state.get_flag(&"coldwater_fence_pending", false)) and GameState.campaign_state.get_quest_stage(&"coldwaters_curse") == &"shrine_hoard_choice" \
			and _near(ledger) and world.tortuga_hub_director.yields_to(ledger)


func try_interact() -> bool:
	if dialogue_open:
		return true
	var stage := GameState.campaign_state.get_quest_stage(&"coldwaters_curse")
	if stage == &"kades_log" and _near(captains_log):
		GameState.add_item("kades_saltwarped_log", 1)
		quest_manager.progress_objective("coldwaters_curse", "interact", "kades_log")
		_show("CAPTAIN ABSALOM KADE'S LOG", "The entries repeat across two hundred years: Kade stole a Tidewatch shrine-hoard; young Wick begged him to return it; Grimsby killed the boy to silence him. Every sunset the crime begins again.", "Return to the Sable Requiem after nightfall.")
		return true
	if stage == &"wick_parley" and _is_night() and _near(wick_night):
		dialogue_mode = &"parley"
		_show("WICK", "We do not need another blade. We need a witness who can still choose differently. Kade will surrender the hoard. Hear him before the night makes murderers of us again.", "[Enter] Hear Captain Kade")
		return true
	var returning := bool(GameState.story_state.get_flag(&"coldwater_return_to_ilo", false))
	var fencing := bool(GameState.story_state.get_flag(&"coldwater_fence_pending", false))
	if stage == &"shrine_hoard_choice" and returning:
		var ilo := _get_ilo()
		if _near(ilo):
			_resolve_ending(&"restitution")
			return true
	if takes_interact():
		_resolve_ending(&"ledger_fence")
		return true
	if stage == &"shrine_hoard_choice" and not hoard_fight_active and not returning and not fencing and _near(shrine_hoard):
		dialogue_mode = &"ending_choice"
		_show(
			"THE SHRINE-HOARD",
			"Kade lays down his cutlass. ‘Take it to the reef it came from, and perhaps we stop reliving this. Or take it for yourself, knowing exactly what you choose. There is a third road—the Ledger in Tortuga will buy anything cursed if the price is high enough.’",
			"This choice permanently changes morality and faction standing.",
			["1  RETURN IT THROUGH ILO", "2  KEEP THE CURSED HOARD", "3  FENCE IT THROUGH THE LEDGER"]
		)
		return true
	return false


func is_active() -> bool:
	return GameState.campaign_state.is_quest_active(&"coldwaters_curse")


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(&"coldwaters_curse"):
		&"kades_log": return "COLDWATER'S CURSE — READ KADE'S LOG BY DAY"
		&"wick_parley": return "COLDWATER'S CURSE — RETURN AFTER NIGHTFALL"
		&"shrine_hoard_choice":
			if bool(GameState.story_state.get_flag(&"coldwater_return_to_ilo", false)):
				return "COLDWATER'S CURSE — CARRY THE HOARD TO ILO"
			if bool(GameState.story_state.get_flag(&"coldwater_fence_pending", false)):
				return "COLDWATER'S CURSE — FENCE THE HOARD TO THE LEDGER"
			return "COLDWATER'S CURSE — DECIDE THE SHRINE-HOARD'S FATE"
	return "COLDWATER'S CURSE — FOLLOW THE PERDITA RUMOR"


func get_status_text() -> String:
	if bool(GameState.story_state.get_flag(&"coldwater_return_to_ilo", false)):
		return "Carry the stolen hoard to Matriarch Ilo Tanoa on Tidewatch Isle."
	if bool(GameState.story_state.get_flag(&"coldwater_fence_pending", false)):
		return "Carry the cursed shrine-hoard to the Ledger in Tortuga's tavern."
	return "Coldwater Cove lies on Isla Perdita's far shore. Its crew changes at night."


func get_cove_position() -> Vector3:
	return requiem.global_position if is_instance_valid(requiem) else Vector3.ZERO


static func get_ending_delta(ending: StringName) -> Dictionary:
	if ending == &"restitution":
		return {"morality": 30, "islanders": 30, "smugglers": 0, "gold": 300}
	if ending == &"ledger_fence":
		return {"morality": -15, "islanders": -15, "smugglers": 20, "gold": 700}
	# hoard
	return {"morality": -30, "islanders": -25, "smugglers": 0, "gold": 1000}


static func get_story_area_clearance() -> float:
	return Vector2(SHIP_DISPLAY_OFFSET.x, SHIP_DISPLAY_OFFSET.z).distance_to(Vector2(SHRINE_HOARD_OFFSET.x, SHRINE_HOARD_OFFSET.z))


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"parley" and key == KEY_ENTER:
		_hear_kade()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"ending_choice" and key in [KEY_1, KEY_2, KEY_3]:
		if key == KEY_1:
			_choose_restitution()
		elif key == KEY_2:
			_start_hoard_fight()
		else:
			_choose_ledger_fence()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()
		get_viewport().set_input_as_handled()


func _choose_restitution() -> void:
	GameState.add_item("tidewatch_shrine_hoard", 1)
	GameState.story_state.set_flag(&"coldwater_return_to_ilo", true)
	GameState.story_state.set_flag(&"coldwater_fence_pending", false)
	if GameState.campaign_state.is_quest_complete(&"kin_beneath_the_waves"):
		_show("RETURN WHAT WAS STOLEN", "Ilo can perform the rite at Tidewatch's shrine. Carry the hoard to her.", "She waits on Tidewatch Isle.")
	else:
		_show("FIND MATRIARCH ILO TANOA", "The reef has kept this story for generations. Carry the hoard to her, and she will know it.", "She waits on Tidewatch Isle.")
	dialogue_mode = &""


func _choose_ledger_fence() -> void:
	GameState.add_item("tidewatch_shrine_hoard", 1)
	GameState.story_state.set_flag(&"coldwater_fence_pending", true)
	GameState.story_state.set_flag(&"coldwater_return_to_ilo", false)
	_show("FENCE THE HOARD", "The Ledger in Tortuga will buy a curse if the gold is heavy enough. Carry the shrine-hoard to their back room.", "Tortuga tavern — the Ledger.")
	dialogue_mode = &""


func _resolve_ending(ending: StringName) -> void:
	var delta := get_ending_delta(ending)
	GameState.story_state.adjust_morality(int(delta.morality), "coldwater_%s" % ending)
	var standing := GameState.campaign_state.modify_reputation(&"islanders", int(delta.islanders))
	GameState.gold += int(delta.gold)
	Events.gold_changed.emit(int(delta.gold))
	Events.reputation_changed.emit("islanders", standing)
	var smuggler_delta := int(delta.get("smugglers", 0))
	if smuggler_delta != 0:
		var smuggler_standing := GameState.campaign_state.modify_reputation(&"smugglers", smuggler_delta)
		Events.reputation_changed.emit("smugglers", smuggler_standing)
	if ending == &"restitution":
		GameState.remove_item("tidewatch_shrine_hoard", 1)
		GameState.add_item("requiem_bell", 1)
	elif ending == &"ledger_fence":
		GameState.remove_item("tidewatch_shrine_hoard", 1)
		GameState.add_item("ledger_cursed_scrip", 1)
		GameState.story_state.set_flag(&"coldwater_fence_pending", false)
	else:
		GameState.add_item("kades_cursed_cutlass", 1)
	GameState.story_state.set_flag(&"coldwater_ending", String(ending))
	if ending == &"restitution":
		GameState.story_state.set_flag(&"coldwater_release_cycle", world.day_night.completed_cycles)
	quest_manager.progress_objective("coldwaters_curse", "choice", "shrine_hoard_choice")
	var closer := "At the next dawn, the Sable Requiem is silent. Wick's last voice is grateful."
	if ending == &"hoard":
		closer = "The hoard is yours. Behind you, the doomed crew begins the same terrible night again."
	elif ending == &"ledger_fence":
		closer = "The Ledger weighs the curse like any other cargo. Gold changes hands. The cove does not forgive."
	_show("THE CURSE IS ENDED", closer, "Coldwater's Curse complete.")
	dialogue_mode = &""


func _start_hoard_fight() -> void:
	if hoard_fight_active or world.melee_enemy_scene == null:
		return
	_close_dialogue()
	hoard_fight_active = true
	var enemy_specs: Array[Dictionary] = [
		{"name": "CursedCaptainKade", "mesh": "Character_Skeleton_01", "hp": 220, "damage": 21, "offset": Vector3(-1.5, 0.2, -5.0)},
		{"name": "CursedGrimsbyHale", "mesh": "Character_Skeleton_02", "hp": 145, "damage": 17, "offset": Vector3(0.6, 0.2, -4.5)},
		{"name": "CursedRequiemCrew", "mesh": "Character_Skeleton_03", "hp": 110, "damage": 14, "offset": Vector3(2.4, 0.2, -5.2)},
	]
	var cove_origin := requiem.global_position - Vector3(0.0, 0.25, 0.0)
	for spec in enemy_specs:
		var enemy: Node = world.melee_enemy_scene.instantiate()
		enemy.name = String(spec.name)
		enemy.max_hp = int(spec.hp)
		enemy.attack_damage = int(spec.damage)
		CharacterFactory.dress_combat_body(enemy, String(spec.mesh))
		world.add_child(enemy)
		enemy.global_position = cove_origin + (spec.offset as Vector3)
		enemy.defeated.connect(_on_hoard_enemy_defeated)
		hoard_enemies.append(enemy)
	GameState.story_state.set_flag(&"coldwater_boss_fight_started", true)


func _on_hoard_enemy_defeated(_enemy: Node) -> void:
	for enemy in hoard_enemies:
		if is_instance_valid(enemy) and not bool(enemy.get("is_defeated")):
			return
	hoard_fight_active = false
	_resolve_ending(&"hoard")


func _spawn_coldwater_cove() -> void:
	var cove := _ground_point("isla_perdita", Vector3(-34.0, 0.0, 16.0))
	requiem = REQUIEM_SCENE.instantiate() as Node3D
	requiem.name = "SableRequiem"
	requiem.scale = Vector3.ONE * 0.37
	requiem.rotation = Vector3(0.04, -1.0, -0.08)
	world.add_child(requiem)
	requiem.global_position = cove + SHIP_DISPLAY_OFFSET
	captains_log = LOG_SCENE.instantiate() as Node3D
	captains_log.name = "KadesSaltWarpedLog"
	world.add_child(captains_log)
	captains_log.global_position = cove + Vector3(1.6, 0.0, -6.4)
	Grounding.snap_node_to_island(captains_log, world.islands["isla_perdita"])
	_add_prompt(captains_log, "KADE'S LOG\n[E] READ")
	shrine_hoard = CHEST_SCENE.instantiate() as Node3D
	shrine_hoard.name = "TidewatchShrineHoard"
	world.add_child(shrine_hoard)
	shrine_hoard.global_position = cove + SHRINE_HOARD_OFFSET
	Grounding.snap_node_to_island(shrine_hoard, world.islands["isla_perdita"])
	_add_prompt(shrine_hoard, "SHRINE-HOARD\n[E] CHOOSE")
	day_crew = [
		CharacterFactory.spawn(world, "AbsalomKadeDay", "Character_Pirate_blackbeard_01", cove + Vector3(-1.0, 0.2, -5.5), "CAPTAIN KADE"),
		CharacterFactory.spawn(world, "GrimsbyHaleDay", "Character_Pirate_Seaman_01", cove + Vector3(0.8, 0.2, -5.1), "GRIMSBY HALE"),
	]
	kade_night = CharacterFactory.spawn(world, "AbsalomKadeNight", "Character_Skeleton_01", cove + Vector3(-1.0, 0.2, -5.5), "CAPTAIN KADE")
	var grimsby_night := CharacterFactory.spawn(world, "GrimsbyHaleNight", "Character_Skeleton_02", cove + Vector3(0.8, 0.2, -5.1), "GRIMSBY HALE")
	wick_night = CharacterFactory.spawn(world, "WickNight", "Character_Skeleton_03", cove + Vector3(2.1, 0.2, -4.6), "WICK\n[E] PARLEY")
	night_crew = [kade_night, grimsby_night, wick_night]
	var lantern := LANTERN_SCENE.instantiate() as Node3D
	lantern.name = "ColdwaterGhostLantern"
	world.add_child(lantern)
	lantern.global_position = cove + Vector3(0.0, 0.0, -3.8)
	Grounding.snap_node_to_island(lantern, world.islands["isla_perdita"])
	cove_light = OmniLight3D.new()
	cove_light.name = "ColdwaterLanternLight"
	cove_light.light_color = Color(0.42, 0.82, 1.0)
	cove_light.light_energy = 5.0
	cove_light.omni_range = 18.0
	cove_light.shadow_enabled = true
	world.add_child(cove_light)
	cove_light.global_position = cove + Vector3(0.0, 3.2, -4.0)


func _update_prompts(night: bool) -> void:
	var stage := GameState.campaign_state.get_quest_stage(&"coldwaters_curse")
	var returning := bool(GameState.story_state.get_flag(&"coldwater_return_to_ilo", false))
	var fencing := bool(GameState.story_state.get_flag(&"coldwater_fence_pending", false))
	(captains_log.get_node("Prompt") as Label3D).visible = stage == &"kades_log" and _near(captains_log)
	(shrine_hoard.get_node("Prompt") as Label3D).visible = stage == &"shrine_hoard_choice" and not hoard_fight_active and not returning and not fencing and _near(shrine_hoard)
	wick_night.set_interaction_available(night and stage == &"wick_parley" and _near(wick_night))
	var ilo := _get_ilo()
	if is_instance_valid(ilo) and returning:
		ilo.set_interaction_available(_near(ilo))
	var ledger := _get_ledger()
	if is_instance_valid(ledger) and fencing:
		ledger.set_interaction_available(takes_interact())


func _is_night() -> bool:
	if not is_instance_valid(world.day_night):
		return false
	var time: float = world.day_night.time_of_day
	return time >= 0.75 or time < 0.22


func _get_ilo() -> Node3D:
	var faction_director := world.get_node_or_null("FactionQuestDirector")
	return faction_director.get("ilo") as Node3D if faction_director else null


func _get_ledger() -> Node3D:
	var faction_director := world.get_node_or_null("FactionQuestDirector")
	return faction_director.get("ledger") as Node3D if faction_director else null


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _add_prompt(parent: Node3D, text: String) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.4
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 30
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_on_dialogue_continued)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		if dialogue_mode == &"ending_choice":
			if index == 0:
				_choose_restitution()
			elif index == 1:
				_start_hoard_fight()
			else:
				_choose_ledger_fence()
	)


func _show(title: String, body: String, hint: String, choices: Array[String] = []) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint, choices)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _hear_kade() -> void:
	quest_manager.progress_objective("coldwaters_curse", "talk", "wick_parley")
	dialogue_mode = &""
	_show("CAPTAIN ABSALOM KADE", "You've read my hand, so you know the shape of it. A boy asked me to give back what wasn't ours and I answered him with a blade instead of an argument.", "The Shrine-Hoard waits beside the mast.")


func _on_dialogue_continued() -> void:
	if dialogue_mode == &"parley":
		_hear_kade()
	else:
		_close_dialogue()


func _ground_point(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or not island.builder or not island.builder.terrain_generator:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)
