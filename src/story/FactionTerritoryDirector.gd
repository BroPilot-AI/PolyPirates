class_name FactionTerritoryDirector
extends Node

const VOSS_ID: StringName = &"the_crowns_horizon"
const VALE_ID: StringName = &"articles_of_freedom"
const KANE_ID: StringName = &"the_open_ledger"
const VOSS_DATA := preload("res://src/quests/data/the_crowns_horizon.tres")
const VALE_DATA := preload("res://src/quests/data/articles_of_freedom.tres")
const KANE_DATA := preload("res://src/quests/data/the_open_ledger.tres")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const LANTERN_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Lantern_02.tscn")
const SIGNAL_POST_SCENE := preload("res://Assets/models/props/signal_post.tscn")
const TABLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_01.tscn")
const MAP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Map_01.tscn")
const INTERACT_RANGE := 5.0

const CHOICE_DELTAS: Dictionary = {
	&"corridor_protect": {"morality": 10, "navy": 15, "pirates": -5, "merchants": 10, "smugglers": 0, "heat": -15, "gold": 250},
	&"corridor_militarize": {"morality": -5, "navy": 25, "pirates": -10, "merchants": -5, "smugglers": 0, "heat": -5, "gold": 400},
	&"accord_open": {"morality": 10, "navy": -10, "pirates": 15, "merchants": 5, "smugglers": 0, "heat": 5, "gold": 250},
	&"accord_raiders": {"morality": -10, "navy": -15, "pirates": 25, "merchants": -15, "smugglers": 5, "heat": 15, "gold": 500},
	&"charter_open": {"morality": 8, "navy": 0, "pirates": 0, "merchants": 20, "smugglers": -5, "heat": 0, "gold": 300},
	&"charter_monopoly": {"morality": -8, "navy": 0, "pirates": 0, "merchants": 25, "smugglers": 10, "heat": 0, "gold": 600},
}
const OUTCOME_FLAGS: Dictionary = {
	&"corridor_protect": &"crown_protected_corridor",
	&"corridor_militarize": &"crown_martial_corridor",
	&"accord_open": &"free_captain_open_accord",
	&"accord_raiders": &"free_captain_raider_accord",
	&"charter_open": &"merchant_open_charter",
	&"charter_monopoly": &"merchant_monopoly",
}

var world: WorldGame
var quest_manager: QuestManager
var leaders: Node
var voss_beacons: Array[Node3D] = []
var vale_articles: Array[Node3D] = []
var kane_seals: Array[Node3D] = []
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""


static func get_choice_delta(choice: StringName) -> Dictionary:
	return (CHOICE_DELTAS.get(choice, {}) as Dictionary).duplicate(true)


static func get_outcome_flag(choice: StringName) -> StringName:
	return StringName(OUTCOME_FLAGS.get(choice, &""))


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	leaders = world.get_node("FactionLeaderDirector")
	for quest: QuestData in [VOSS_DATA, VALE_DATA, KANE_DATA]:
		quest_manager.register_quest(quest)
	_build_dialogue()
	_spawn_territory_objectives()
	_restore_visibility()


func _process(_delta: float) -> void:
	if is_instance_valid(world) and is_instance_valid(world.player):
		_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode in [&"voss_offer", &"vale_offer", &"kane_offer"] and key in [KEY_ENTER, KEY_SPACE]:
		_accept_offer()
	elif dialogue_mode == &"sailing_master_gift" and key in [KEY_ENTER, KEY_SPACE]:
		_accept_offer()
	elif dialogue_mode == &"corridor_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"corridor_protect" if key == KEY_1 else &"corridor_militarize")
	elif dialogue_mode == &"articles_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"accord_open" if key == KEY_1 else &"accord_raiders")
	elif dialogue_mode == &"charter_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"charter_open" if key == KEY_1 else &"charter_monopoly")
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _near(leaders.voss) and _leader_has_content(VOSS_DATA, VOSS_ID, &"corridor_verdict"):
		_interact_voss()
		return true
	if _near(leaders.vale):
		if _leader_has_content(VALE_DATA, VALE_ID, &"articles_verdict"):
			_interact_vale()
			return true
		if _try_gift_sailing_master():
			return true
	if _near(leaders.kane) and _leader_has_content(KANE_DATA, KANE_ID, &"charter_verdict"):
		_interact_kane()
		return true
	if _try_collect(voss_beacons, VOSS_ID, &"crown_signal_beacons"):
		return true
	if _try_collect(vale_articles, VALE_ID, &"captains_articles"):
		return true
	if _try_collect(kane_seals, KANE_ID, &"port_charter_seals"):
		return true
	return false


func is_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(VOSS_ID) \
		or GameState.campaign_state.is_quest_active(VALE_ID) \
		or GameState.campaign_state.is_quest_active(KANE_ID)


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(VOSS_ID):
		&"voss_corridor_briefing": return "THE CROWN'S HORIZON — SPEAK WITH VOSS"
		&"crown_signal_beacons": return "THE CROWN'S HORIZON — INSPECT THREE SIGNAL POSTS"
		&"corridor_verdict": return "THE CROWN'S HORIZON — DECLARE THE CORRIDOR"
	match GameState.campaign_state.get_quest_stage(VALE_ID):
		&"vale_articles_briefing": return "ARTICLES OF FREEDOM — SPEAK WITH VALE"
		&"captains_articles": return "ARTICLES OF FREEDOM — GATHER THREE CAPTAINS' ARTICLES"
		&"articles_verdict": return "ARTICLES OF FREEDOM — SET THE ACCORD"
	match GameState.campaign_state.get_quest_stage(KANE_ID):
		&"kane_charter_briefing": return "THE OPEN LEDGER — SPEAK WITH KANE"
		&"port_charter_seals": return "THE OPEN LEDGER — RECOVER THREE PORT SEALS"
		&"charter_verdict": return "THE OPEN LEDGER — SET THE TRADE CHARTER"
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(VOSS_ID):
		return "Signal posts: %d/3" % _collected_count(voss_beacons)
	if GameState.campaign_state.is_quest_active(VALE_ID):
		return "Captain's articles: %d/3" % _collected_count(vale_articles)
	if GameState.campaign_state.is_quest_active(KANE_ID):
		return "Port charter seals: %d/3" % _collected_count(kane_seals)
	return "Third contracts change patrol, raider and merchant traffic."


func all_territory_objectives_are_staged() -> bool:
	return voss_beacons.size() == 3 and vale_articles.size() == 3 and kane_seals.size() == 3


func _interact_voss() -> void:
	if _can_offer(VOSS_DATA):
		dialogue_mode = &"voss_offer"
		_show("GOVERNOR-GENERAL ADAIR VOSS", "Three signal posts mark the Crown's shipping lane, on Fortaleza, Port Royal and Mansion Isle. Inspect them, then decide whether their lanterns promise civilian protection—or announce that every horizon belongs to Crown guns.", "[Enter] Accept THE CROWN'S HORIZON")
	elif GameState.campaign_state.get_quest_stage(VOSS_ID) == &"corridor_verdict":
		dialogue_mode = &"corridor_verdict"
		_show("GOVERNOR-GENERAL ADAIR VOSS", "The posts can mark protected passage for any peaceful flag, or become a martial cordon with another patrol cutter. Which authority should the horizon remember?", "This changes Navy traffic, heat, morality and trade.", ["1  PROTECT CIVILIAN PASSAGE", "2  MILITARIZE THE CORRIDOR"])


func _interact_vale() -> void:
	if _can_offer(VALE_DATA):
		dialogue_mode = &"vale_offer"
		_show("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "Three captains left their marked articles from Tortuga to Isla Perdita. Gather them. Then tell me whether freedom means mutual defense—or freedom to take whatever cannot outrun us.", "[Enter] Accept ARTICLES OF FREEDOM")
	elif GameState.campaign_state.get_quest_stage(VALE_ID) == &"articles_verdict":
		dialogue_mode = &"articles_verdict"
		_show("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "Every mark is genuine. Bind us to defend independent decks, or sanction a raider's accord that will put more wolves on the water.", "This changes pirate traffic, morality, heat and trade.", ["1  OPEN MUTUAL-DEFENSE ACCORD", "2  SANCTION THE RAIDER ACCORD"])


func _sailing_master_gift_available() -> bool:
	if not GameState.campaign_state.is_quest_complete(VALE_ID):
		return false
	if bool(GameState.story_state.get_flag(&"crew_cutter_sails", false)):
		return false
	if bool(GameState.story_state.get_flag(&"vale_sailing_master_offered", false)):
		return false
	return GameState.campaign_state.get_reputation(&"pirates") >= 35


func _try_gift_sailing_master() -> bool:
	if not _sailing_master_gift_available():
		return false
	dialogue_mode = &"sailing_master_gift"
	_show(
		"CAPTAIN ISOLDE ‘RED WAKE’ VALE",
		"The Free Captains mark you as one of their own. My sailing master, Cutter Sails, is restless under a flag that no longer needs two helms. Take her berth. She will teach your yards the wind.",
		"[Enter] Accept Cutter Sails as Sailing Master"
	)
	return true


func gift_sailing_master() -> bool:
	if bool(GameState.story_state.get_flag(&"crew_cutter_sails", false)):
		return false
	if not GameState.campaign_state.is_quest_complete(VALE_ID):
		return false
	if GameState.campaign_state.get_reputation(&"pirates") < 35:
		return false
	GameState.story_state.set_flag(&"vale_sailing_master_offered", true)
	GameState.story_state.set_flag(&"crew_cutter_sails", true)
	GameState.story_state.set_flag(&"crew_cutter_sails_role", &"sailing_master")
	GameState.story_state.set_flag(&"crew_cutter_sails_wage", 30)
	GameState.story_state.set_flag(&"crew_cutter_sails_loyalty", 70)
	GameState.story_state.set_flag(&"crew_cutter_sails_duty", &"sailing_master")
	return true


func _interact_kane() -> void:
	if _can_offer(KANE_DATA):
		dialogue_mode = &"kane_offer"
		_show("CHIEF FACTOR ODALYS KANE", "Recover the three port seals. With them we can lower tariffs for every captain—or grant the Compact a monopoly profitable enough to make kings nervous.", "[Enter] Accept THE OPEN LEDGER")
	elif GameState.campaign_state.get_quest_stage(KANE_ID) == &"charter_verdict":
		dialogue_mode = &"charter_verdict"
		_show("CHIEF FACTOR ODALYS KANE", "An open charter brings more merchant hulls and cheaper stores. A monopoly raises prices, but your privileged cargo sells dear. Choose the market.", "This changes merchant traffic and port prices.", ["1  OPEN THE CHARTER", "2  GRANT THE COMPACT MONOPOLY"])


func _accept_offer() -> void:
	if dialogue_mode == &"sailing_master_gift":
		if gift_sailing_master():
			dialogue_mode = &"message"
			_show("CUTTER SAILS — SAILING MASTER", "Cutter signs the Free Captains' articles under your flag. ‘I keep the wind honest. You keep the company fed.’", "Sailing Master berth filled — +sail and +turn when on duty.")
		else:
			_close_dialogue()
		return
	var data: QuestData
	match dialogue_mode:
		&"voss_offer": data = VOSS_DATA
		&"vale_offer": data = VALE_DATA
		&"kane_offer": data = KANE_DATA
	if data != null and quest_manager.accept_quest(data):
		quest_manager.progress_objective(data.quest_id, "talk", data.objectives[0].target_id)
	_close_dialogue()


func _resolve_choice(choice: StringName) -> void:
	var delta := get_choice_delta(choice)
	if delta.is_empty():
		return
	_apply_delta(delta, String(choice))
	GameState.story_state.set_flag(get_outcome_flag(choice), true)
	if String(choice).begins_with("corridor_"):
		GameState.story_state.set_flag(&"voss_corridor_verdict", String(choice).trim_prefix("corridor_"))
		quest_manager.progress_objective(String(VOSS_ID), "choice", "corridor_verdict")
	elif String(choice).begins_with("accord_"):
		GameState.story_state.set_flag(&"vale_articles_verdict", String(choice).trim_prefix("accord_"))
		quest_manager.progress_objective(String(VALE_ID), "choice", "articles_verdict")
	else:
		GameState.story_state.set_flag(&"kane_charter_verdict", String(choice).trim_prefix("charter_"))
		quest_manager.progress_objective(String(KANE_ID), "choice", "charter_verdict")
	if is_instance_valid(world.sea_traffic) and world.sea_traffic.has_method("refresh_campaign_outcomes"):
		world.sea_traffic.refresh_campaign_outcomes()
	_close_dialogue()


func _apply_delta(delta: Dictionary, reason: String) -> void:
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, reason)
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)
	for faction_id: StringName in [&"navy", &"pirates", &"merchants", &"smugglers"]:
		var amount := int(delta.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var heat := int(delta.get("heat", 0))
	if heat > 0:
		GameState.campaign_state.add_navy_heat(heat)
	elif heat < 0:
		GameState.campaign_state.reduce_navy_heat(-heat)
	var gold := int(delta.get("gold", 0))
	GameState.gold += gold
	Events.gold_changed.emit(gold)


func _spawn_territory_objectives() -> void:
	voss_beacons = _spawn_beacon_set([
		{"island": &"fortaleza", "offset": Vector3(22.0, 0.0, 21.0)},
		{"island": &"port_royal", "offset": Vector3(28.0, 0.0, 24.0)},
		{"island": &"mansion_isle", "offset": Vector3(-24.0, 0.0, 14.0)},
	])
	vale_articles = _spawn_articles_set([
		{"island": &"tortuga", "offset": Vector3(34.0, 0.0, 6.0)},
		{"island": &"skull_cove", "offset": Vector3(18.0, 0.0, -20.0)},
		{"island": &"isla_perdita", "offset": Vector3(-20.5, 0.0, 13.5)},
	])
	kane_seals = _spawn_set("CharterSeal", "res://Assets/models/props/charter_seal.tscn", [
		{"island": &"port_royal", "offset": Vector3(60.0, 0.0, 30.0)},
		{"island": &"mansion_isle", "offset": Vector3(20.0, 0.0, 18.0)},
		{"island": &"tortuga", "offset": Vector3(62.0, 0.0, -28.0)},
	], "PORT CHARTER SEAL\n[E] RECOVER", 0.0, Vector3.ONE)


func _spawn_beacon_set(placements: Array[Dictionary]) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for index in placements.size():
		var placement := placements[index]
		var post := Node3D.new()
		post.name = "CrownSignal%02d" % (index + 1)
		post.set_meta("collected", false)
		world.add_child(post)
		post.global_position = _ground_point(StringName(placement.island), placement.offset as Vector3)
		post.add_child(SIGNAL_POST_SCENE.instantiate())
		var lantern := LANTERN_SCENE.instantiate() as Node3D
		lantern.position = Vector3.UP * 2.6
		lantern.scale = Vector3.ONE * 1.15
		post.add_child(lantern)
		var light := OmniLight3D.new()
		light.position = Vector3.UP * 2.75
		light.light_color = Color(1.0, 0.62, 0.24)
		light.light_energy = 2.4
		light.omni_range = 5.0
		light.shadow_enabled = false
		post.add_child(light)
		_add_prompt(post, "CROWN SIGNAL POST\n[E] INSPECT", Vector3.UP * 3.5)
		result.append(post)
	return result


func _spawn_articles_set(placements: Array[Dictionary]) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for index in placements.size():
		var placement := placements[index]
		var station := Node3D.new()
		station.name = "CaptainArticles%02d" % (index + 1)
		station.set_meta("collected", false)
		world.add_child(station)
		station.global_position = _ground_point(StringName(placement.island), placement.offset as Vector3)
		var table := TABLE_SCENE.instantiate() as Node3D
		station.add_child(table)
		var map := MAP_SCENE.instantiate() as Node3D
		map.name = "MarkedArticles"
		map.position = Vector3(0.0, 0.95, 0.0)
		map.rotation_degrees = Vector3(0.0, 28.0 * index, 0.0)
		map.scale = Vector3.ONE * 1.55
		station.add_child(map)
		_add_objective_light(station, Vector3(0.0, 2.1, 0.35), Color(1.0, 0.64, 0.3), 3.0, 5.5)
		_add_prompt(station, "MARKED CAPTAIN'S ARTICLES\n[E] GATHER", Vector3.UP * 2.0)
		result.append(station)
	return result


func _spawn_set(prefix: String, scene_path: String, placements: Array[Dictionary], prompt_text: String, height: float, scale_value: Vector3) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return result
	for index in placements.size():
		var placement := placements[index]
		var prop := packed.instantiate() as Node3D
		prop.name = "%s%02d" % [prefix, index + 1]
		prop.scale = scale_value
		prop.set_meta("collected", false)
		world.add_child(prop)
		prop.global_position = _ground_point(StringName(placement.island), placement.offset as Vector3) + Vector3.UP * height
		_add_objective_light(prop, Vector3(0.0, 1.6, 0.4), Color(1.0, 0.68, 0.34), 2.6, 5.0)
		_add_prompt(prop, prompt_text, Vector3.UP * 1.4)
		result.append(prop)
	return result


func _add_objective_light(parent: Node3D, local_position: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = "ObjectiveLight"
	light.position = local_position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	parent.add_child(light)


func _try_collect(nodes: Array[Node3D], quest_id: StringName, target_id: StringName) -> bool:
	if GameState.campaign_state.get_quest_stage(quest_id) != target_id:
		return false
	for prop in nodes:
		if is_instance_valid(prop) and not bool(prop.get_meta("collected", false)) and _near(prop):
			quest_manager.take_item(target_id, nodes, prop)
			quest_manager.progress_objective(String(quest_id), "interact", String(target_id))
			return true
	return false


func _restore_visibility() -> void:
	quest_manager.restore_taken_items(VOSS_ID, &"crown_signal_beacons", voss_beacons)
	quest_manager.restore_taken_items(VALE_ID, &"captains_articles", vale_articles)
	quest_manager.restore_taken_items(KANE_ID, &"port_charter_seals", kane_seals)


func _update_prompts() -> void:
	_set_leader_available(leaders.voss, _leader_has_content(VOSS_DATA, VOSS_ID, &"corridor_verdict"))
	_set_leader_available(leaders.vale, _leader_has_content(VALE_DATA, VALE_ID, &"articles_verdict") or _sailing_master_gift_available())
	_set_leader_available(leaders.kane, _leader_has_content(KANE_DATA, KANE_ID, &"charter_verdict"))
	_update_prop_prompts(voss_beacons, GameState.campaign_state.get_quest_stage(VOSS_ID) == &"crown_signal_beacons")
	_update_prop_prompts(vale_articles, GameState.campaign_state.get_quest_stage(VALE_ID) == &"captains_articles")
	_update_prop_prompts(kane_seals, GameState.campaign_state.get_quest_stage(KANE_ID) == &"port_charter_seals")


func _update_prop_prompts(nodes: Array[Node3D], active: bool) -> void:
	for prop in nodes:
		var prompt := prop.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = active and not bool(prop.get_meta("collected", false)) and _near(prop) and not dialogue_open


func _set_leader_available(npc: StoryNPC, available: bool) -> void:
	if is_instance_valid(npc) and available and _near(npc) and not dialogue_open:
		npc.set_interaction_available(true)


func _leader_has_content(data: QuestData, quest_id: StringName, verdict: StringName) -> bool:
	return _can_offer(data) or GameState.campaign_state.get_quest_stage(quest_id) == verdict


func _can_offer(data: QuestData) -> bool:
	var quest_id := StringName(data.quest_id)
	if GameState.campaign_state.is_quest_active(quest_id) or GameState.campaign_state.is_quest_complete(quest_id):
		return false
	for requirement in data.required_quests:
		if not GameState.campaign_state.is_quest_complete(StringName(requirement)):
			return false
	return true


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _collected_count(nodes: Array[Node3D]) -> int:
	var count := 0
	for prop in nodes:
		if bool(prop.get_meta("collected", false)):
			count += 1
	return count


func _ground_point(island_id: StringName, local: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.02, local.z)


func _add_prompt(parent: Node3D, text: String, position: Vector3) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = position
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
		if dialogue_mode == &"corridor_verdict":
			_resolve_choice(&"corridor_protect" if index == 0 else &"corridor_militarize")
		elif dialogue_mode == &"articles_verdict":
			_resolve_choice(&"accord_open" if index == 0 else &"accord_raiders")
		elif dialogue_mode == &"charter_verdict":
			_resolve_choice(&"charter_open" if index == 0 else &"charter_monopoly")
	)
