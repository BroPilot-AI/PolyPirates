class_name FactionChainDirector
extends Node

const VOSS_ID: StringName = &"clean_hands_dirty_books"
const VALE_ID: StringName = &"powder_for_freedom"
const KANE_ID: StringName = &"the_drowned_manifest"
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const VOSS_DATA := preload("res://src/quests/data/clean_hands_dirty_books.tres")
const VALE_DATA := preload("res://src/quests/data/powder_for_freedom.tres")
const KANE_DATA := preload("res://src/quests/data/the_drowned_manifest.tres")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TRAFFIC_SHIP_SCENE := preload("res://src/ship/SeaTrafficShip.tscn")
const TrafficCatalog := preload("res://src/ship/SeaTrafficCatalog.gd")
const INTERACT_RANGE := 5.0
const SHIP_INTERACT_RANGE := 8.0

const CHOICE_DELTAS: Dictionary = {
	&"customs_expose": {"morality": 10, "navy": 10, "merchants": 5, "smugglers": 0, "pirates": 0, "heat": -10, "gold": 150},
	&"customs_bury": {"morality": -10, "navy": 20, "merchants": -5, "smugglers": 5, "pirates": 0, "heat": 0, "gold": 350},
	&"powder_capture": {"morality": 0, "navy": -15, "merchants": 0, "smugglers": 0, "pirates": 15, "heat": 10, "gold": 250},
	&"powder_destroy": {"morality": -5, "navy": -25, "merchants": 0, "smugglers": 0, "pirates": 20, "heat": 20, "gold": 100},
	&"powder_release": {"morality": 10, "navy": -10, "merchants": 5, "smugglers": 0, "pirates": 10, "heat": 5, "gold": 150},
	&"manifest_publish": {"morality": 10, "navy": 0, "merchants": 15, "smugglers": -5, "pirates": 0, "heat": 0, "gold": 200},
	&"manifest_sell": {"morality": -5, "navy": 0, "merchants": -10, "smugglers": 15, "pirates": 0, "heat": 0, "gold": 450},
}

const OUTCOME_FLAGS: Dictionary = {
	&"customs_expose": &"honest_customs",
	&"customs_bury": &"voss_compromised",
	&"powder_capture": &"free_captain_powder_support",
	&"powder_destroy": &"navy_powder_destroyed",
	&"powder_release": &"powder_crew_spared",
	&"manifest_publish": &"merchant_insurance_access",
	&"manifest_sell": &"smuggler_manifest_market",
}

var world: WorldGame
var quest_manager: QuestManager
var leader_director: Node
var customs_records: Array[Node3D] = []
var powder_ship: SeaTrafficShip
var drowned_manifest: Node3D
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
	leader_director = world.get_node("FactionLeaderDirector")
	for quest: QuestData in [VOSS_DATA, VALE_DATA, KANE_DATA]:
		quest_manager.register_quest(quest)
	_build_dialogue()
	_spawn_customs_records()
	_spawn_powder_ship()
	_spawn_drowned_manifest()
	_restore_runtime_state()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode in [&"voss_offer", &"vale_offer", &"kane_offer"] and key in [KEY_ENTER, KEY_SPACE]:
		_accept_offer()
	elif dialogue_mode == &"customs_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"customs_expose" if key == KEY_1 else &"customs_bury")
	elif dialogue_mode == &"powder_fate" and key in [KEY_1, KEY_2, KEY_3]:
		var choice: StringName = &"powder_capture" if key == KEY_1 else (&"powder_destroy" if key == KEY_2 else &"powder_release")
		_resolve_choice(choice)
	elif dialogue_mode == &"manifest_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"manifest_publish" if key == KEY_1 else &"manifest_sell")
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE]:
		_close_dialogue()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _near(leader_director.voss) and _leader_has_chain_content(VOSS_DATA, VOSS_ID, &"customs_verdict"):
		_interact_with_voss()
		return true
	if _near(leader_director.vale) and _leader_has_chain_content(VALE_DATA, VALE_ID, &"powder_ship_fate"):
		_interact_with_vale()
		return true
	if _near(leader_director.kane) and _leader_has_chain_content(KANE_DATA, KANE_ID, &"manifest_verdict"):
		_interact_with_kane()
		return true
	if _try_collect(customs_records, VOSS_ID, &"corrupt_customs_records"):
		return true
	if GameState.campaign_state.get_quest_stage(VALE_ID) == &"powder_ship_fate" and _near_ship(powder_ship):
		_open_powder_fate()
		return true
	if GameState.campaign_state.get_quest_stage(KANE_ID) == &"drowned_manifest" and _near(drowned_manifest):
		quest_manager.take_item(&"drowned_manifest", [drowned_manifest], drowned_manifest)
		quest_manager.progress_objective(String(KANE_ID), "interact", "drowned_manifest")
		return true
	return false


func is_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(VOSS_ID) \
		or GameState.campaign_state.is_quest_active(VALE_ID) \
		or GameState.campaign_state.is_quest_active(KANE_ID)


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(VOSS_ID):
		&"voss_customs_briefing": return "CLEAN HANDS, DIRTY BOOKS — SPEAK WITH VOSS"
		&"corrupt_customs_records": return "CLEAN HANDS, DIRTY BOOKS — FIND THREE CUSTOMS RECORDS"
		&"customs_verdict": return "CLEAN HANDS, DIRTY BOOKS — DELIVER YOUR VERDICT"
	match GameState.campaign_state.get_quest_stage(VALE_ID):
		&"vale_supply_briefing": return "POWDER FOR FREEDOM — SPEAK WITH VALE"
		&"navy_powder_ship": return "POWDER FOR FREEDOM — DISABLE THE RESOLUTE EMBER"
		&"powder_ship_fate": return "POWDER FOR FREEDOM — BOARD AND DECIDE HER FATE"
	match GameState.campaign_state.get_quest_stage(KANE_ID):
		&"kane_manifest_briefing": return "THE DROWNED MANIFEST — SPEAK WITH KANE"
		&"drowned_manifest": return "THE DROWNED MANIFEST — DIVE OFF MANSION ISLE"
		&"manifest_verdict": return "THE DROWNED MANIFEST — RETURN TO KANE"
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(VOSS_ID):
		return "Customs evidence: %d/3" % _collected_count(customs_records)
	if GameState.campaign_state.is_quest_active(VALE_ID):
		return "Resolute Ember: %s" % ("disabled — close and board" if is_instance_valid(powder_ship) and powder_ship.is_mission_disabled() else "moving on the Fortaleza–Port Royal lane")
	if GameState.campaign_state.is_quest_active(KANE_ID):
		return "Manifest depth: %.1f m" % maxf(-drowned_manifest.global_position.y, 0.0)
	return "Second contracts unlocked by each leader's first test."


func all_physical_objectives_are_staged() -> bool:
	return customs_records.size() == 3 and is_instance_valid(powder_ship) and is_instance_valid(drowned_manifest) and drowned_manifest.global_position.y <= -2.0


func _interact_with_voss() -> void:
	var stage := GameState.campaign_state.get_quest_stage(VOSS_ID)
	if _can_offer(VOSS_DATA):
		dialogue_mode = &"voss_offer"
		_show("GOVERNOR-GENERAL ADAIR VOSS", "Someone inside Fortaleza customs is selling exemptions, seizing honest cargo and signing my seal beneath both. Bring me the altered books. Then decide whether clean government requires a public stain.", "[Enter] Accept CLEAN HANDS, DIRTY BOOKS")
	elif stage == &"customs_verdict":
		dialogue_mode = &"customs_verdict"
		_show("GOVERNOR-GENERAL ADAIR VOSS", "The collector is guilty. Publish the accounts and the Crown admits its rot, or let me remove him quietly and preserve authority. There is no clean page left.", "This choice changes morality, heat and faction standing.", ["1  EXPOSE THE COLLECTOR", "2  BURY THE SCANDAL"])


func _interact_with_vale() -> void:
	if _can_offer(VALE_DATA):
		dialogue_mode = &"vale_offer"
		_show("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "The Resolute Ember carries enough Crown powder to starve every free deck in these waters. Cripple her on the Fortaleza–Port Royal lane. Do not sink sailors for my convenience. What happens after she strikes is your law.", "[Enter] Accept POWDER FOR FREEDOM")


func _interact_with_kane() -> void:
	var stage := GameState.campaign_state.get_quest_stage(KANE_ID)
	if _can_offer(KANE_DATA):
		dialogue_mode = &"kane_offer"
		_show("CHIEF FACTOR ODALYS KANE", "An underwriter drowned west of this island with every legitimate loss claim for the season. Recover the sealed manifest. Publish it, and ruined crews are paid. Sell its routes, and the right buyers pay you first.", "[Enter] Accept THE DROWNED MANIFEST")
	elif stage == &"manifest_verdict":
		dialogue_mode = &"manifest_verdict"
		_show("CHIEF FACTOR ODALYS KANE", "The seals are intact. Sailors can recover their losses, or smugglers can inherit every route the wreck exposed. Which market do you wish to create?", "This choice changes morality, Merchant and Smuggler standing.", ["1  PUBLISH THE CLAIMS", "2  SELL THE ROUTES"])


func _accept_offer() -> void:
	var data: QuestData
	match dialogue_mode:
		&"voss_offer": data = VOSS_DATA
		&"vale_offer": data = VALE_DATA
		&"kane_offer": data = KANE_DATA
	if data != null and quest_manager.accept_quest(data):
		quest_manager.progress_objective(data.quest_id, "talk", data.objectives[0].target_id)
		if data == VALE_DATA:
			_activate_powder_ship()
	_close_dialogue()


func _on_powder_ship_disabled(_ship: SeaTrafficShip) -> void:
	if GameState.campaign_state.get_quest_stage(VALE_ID) == &"navy_powder_ship":
		quest_manager.progress_objective(String(VALE_ID), "disable", "navy_powder_ship")


func _open_powder_fate() -> void:
	dialogue_mode = &"powder_fate"
	_show("HMS RESOLUTE EMBER", "Her colors are down and her magazine remains dry. Vale promised that what follows would be your law, not hers.", "The crew survives every option; the cargo and consequences do not.", ["1  CAPTURE THE POWDER", "2  DESTROY THE POWDER", "3  TAKE MANIFESTS, RELEASE CREW"])


func _resolve_choice(choice: StringName) -> void:
	var delta := get_choice_delta(choice)
	if delta.is_empty():
		return
	_apply_delta(delta, String(choice))
	var flag := get_outcome_flag(choice)
	GameState.story_state.set_flag(flag, true)
	if String(choice).begins_with("customs_"):
		GameState.story_state.set_flag(&"voss_customs_verdict", String(choice).trim_prefix("customs_"))
		quest_manager.progress_objective(String(VOSS_ID), "choice", "customs_verdict")
	elif String(choice).begins_with("powder_"):
		GameState.story_state.set_flag(&"vale_powder_verdict", String(choice).trim_prefix("powder_"))
		quest_manager.progress_objective(String(VALE_ID), "choice", "powder_ship_fate")
		_resolve_powder_ship_visual(choice)
	else:
		GameState.story_state.set_flag(&"kane_manifest_verdict", String(choice).trim_prefix("manifest_"))
		quest_manager.progress_objective(String(KANE_ID), "choice", "manifest_verdict")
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
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)


func _spawn_customs_records() -> void:
	var island := world.islands.get("fortaleza") as Island
	var headquarters := leader_director.headquarters.get(&"voss") as Node3D
	if island == null or headquarters == null:
		return
	var entries: Array[Dictionary] = [
		{"name": "AlteredTariffLedger", "scene": "res://Assets/models/props/ledger_desk.tscn", "offset": Vector3(13.0, 0.0, -3.0), "prompt": "ALTERED TARIFF LEDGER\n[E] RECOVER"},
		{"name": "FalseSeizureWrit", "scene": "res://Assets/models/props/sealed_papers.tscn", "offset": Vector3(2.0, 0.0, 13.0), "prompt": "FALSE SEIZURE WRIT\n[E] RECOVER"},
		{"name": "CollectorsAccounts", "scene": "res://Assets/models/props/ledger_desk.tscn", "offset": Vector3(3.0, 0.0, -13.0), "prompt": "COLLECTOR'S ACCOUNTS\n[E] RECOVER"},
	]
	for entry in entries:
		var position := _ground_world_position(island, headquarters.global_position + entry["offset"] as Vector3)
		var prop := _spawn_prop(String(entry["scene"]), String(entry["name"]), position, String(entry["prompt"]))
		if prop:
			customs_records.append(prop)


func _spawn_powder_ship() -> void:
	# This is a dedicated outer supply lane, separated from both ambient Crown
	# patrols and Ashcroft's legendary route so authored ships never stack.
	var route := _sea_route(&"fortaleza", &"port_royal", 76.0)
	if route.size() < 2:
		return
	var profile := TrafficCatalog.get_profile(&"royal_patrol")
	profile["display_name"] = "HMS Resolute Ember"
	profile["role"] = &"navy"
	profile["faction"] = &"navy"
	profile["cannon_count"] = 6
	powder_ship = TRAFFIC_SHIP_SCENE.instantiate() as SeaTrafficShip
	powder_ship.name = "ValePowderShip"
	world.add_child(powder_ship)
	powder_ship.configure(&"vale_powder_ship", profile, route)
	powder_ship.place_frozen_at_route_waterline(route[0])
	powder_ship.route_index = 1
	powder_ship.suppress_standard_consequences = true
	powder_ship.disable_instead_of_sink = true
	powder_ship.mission_damage_enabled = false
	powder_ship.freeze = true
	powder_ship.set_physics_process(false)
	powder_ship.mission_disabled.connect(_on_powder_ship_disabled)
	powder_ship.visibility_changed.connect(_match_collision_to_visibility.bind(powder_ship.collision_layer, powder_ship.collision_mask))
	_add_prompt(powder_ship, "HMS RESOLUTE EMBER\nDISABLE — DO NOT SINK", Vector3.UP * 5.5)


## A hidden ship must not stop shots or hulls.
func _match_collision_to_visibility(layer: int, mask: int) -> void:
	var shown := powder_ship.visible
	powder_ship.collision_layer = layer if shown else 0
	powder_ship.collision_mask = mask if shown else 0
	(powder_ship.get_node("HitBody") as CollisionObject3D).collision_layer = Ship.CANNON_HIT_LAYER if shown else 0


func _activate_powder_ship() -> void:
	if not is_instance_valid(powder_ship) or powder_ship.is_mission_disabled():
		return
	powder_ship.freeze = false
	powder_ship.mission_damage_enabled = true
	powder_ship.set_physics_process(true)


func _spawn_drowned_manifest() -> void:
	var island := world.islands.get("mansion_isle") as Island
	if island == null:
		return
	var outward := Vector3(island.global_position.x, 0.0, island.global_position.z).normalized()
	if outward.is_zero_approx():
		outward = Vector3.RIGHT
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	var position := island.global_position + outward * (island.definition.island_size * 0.58 + 20.0) + tangent * 11.0
	position.y = -5.5
	drowned_manifest = _spawn_prop("res://Assets/models/props/drowned_manifest.tscn", "DrownedInsuranceManifest", position, "DROWNED MANIFEST\n[E] RECOVER")
	drowned_manifest.scale = Vector3.ONE * 0.78


func _restore_runtime_state() -> void:
	if GameState.campaign_state.get_quest_stage(VALE_ID) == &"navy_powder_ship":
		_activate_powder_ship()
	if GameState.campaign_state.get_quest_stage(VALE_ID) == &"powder_ship_fate" and is_instance_valid(powder_ship):
		powder_ship.restore_as_disabled()
	if GameState.campaign_state.is_quest_complete(VALE_ID) and is_instance_valid(powder_ship):
		powder_ship.restore_as_disabled()
		_resolve_powder_ship_visual(StringName("powder_%s" % GameState.story_state.get_flag(&"vale_powder_verdict", "")))
	quest_manager.restore_taken_items(VOSS_ID, &"corrupt_customs_records", customs_records)
	quest_manager.restore_taken_items(KANE_ID, &"drowned_manifest", [drowned_manifest])


func get_powder_ship_state() -> Dictionary:
	return powder_ship.get_condition() if is_instance_valid(powder_ship) else {}


func restore_powder_ship(saved: Dictionary) -> void:
	if not saved.is_empty() and is_instance_valid(powder_ship):
		powder_ship.restore_condition(saved)


func _resolve_powder_ship_visual(choice: StringName) -> void:
	if not is_instance_valid(powder_ship):
		return
	if choice == &"powder_capture":
		powder_ship.display_name = "Captured Resolute Ember"
		powder_ship.faction_id = &"pirates"
		powder_ship.traffic_role = &"privateer"
		powder_ship.set_meta("captured_for_free_captains", true)
		powder_ship.identification_label.text = SeaTrafficShip.format_identification(powder_ship.display_name, powder_ship.faction_id, powder_ship.traffic_role)
		powder_ship.identification_label.visible = true
	else:
		powder_ship.visible = false
	powder_ship.set_physics_process(false)


func _try_collect(nodes: Array[Node3D], quest_id: StringName, target_id: StringName) -> bool:
	if GameState.campaign_state.get_quest_stage(quest_id) != target_id:
		return false
	for prop in nodes:
		if is_instance_valid(prop) and not bool(prop.get_meta("collected", false)) and _near(prop):
			quest_manager.take_item(target_id, nodes, prop)
			quest_manager.progress_objective(String(quest_id), "interact", String(target_id))
			return true
	return false


func _update_prompts() -> void:
	_set_leader_available(leader_director.voss, _leader_has_chain_content(VOSS_DATA, VOSS_ID, &"customs_verdict"))
	_set_leader_available(leader_director.vale, _leader_has_chain_content(VALE_DATA, VALE_ID, &"powder_ship_fate"))
	_set_leader_available(leader_director.kane, _leader_has_chain_content(KANE_DATA, KANE_ID, &"manifest_verdict"))
	_update_prop_prompts(customs_records, GameState.campaign_state.get_quest_stage(VOSS_ID) == &"corrupt_customs_records")
	_set_ship_prompt_visible(powder_ship, GameState.campaign_state.get_quest_stage(VALE_ID) in [&"navy_powder_ship", &"powder_ship_fate"])
	_set_prompt_visible(drowned_manifest, GameState.campaign_state.get_quest_stage(KANE_ID) == &"drowned_manifest" and not bool(drowned_manifest.get_meta("collected", false)))


func _leader_has_chain_content(data: QuestData, quest_id: StringName, verdict_stage: StringName) -> bool:
	return _can_offer(data) or GameState.campaign_state.get_quest_stage(quest_id) == verdict_stage


func _set_leader_available(npc: StoryNPC, available: bool) -> void:
	if is_instance_valid(npc) and available and _near(npc) and not dialogue_open:
		npc.set_interaction_available(true)


func _update_prop_prompts(nodes: Array[Node3D], active: bool) -> void:
	for prop in nodes:
		if is_instance_valid(prop):
			_set_prompt_visible(prop, active and not bool(prop.get_meta("collected", false)))


func _set_prompt_visible(node: Node3D, available: bool) -> void:
	if not is_instance_valid(node):
		return
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and _near(node) and not dialogue_open


func _set_ship_prompt_visible(node: Node3D, available: bool) -> void:
	if not is_instance_valid(node):
		return
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and _near_ship(node) and not dialogue_open


func _spawn_prop(scene_path: String, node_name: String, position: Vector3, prompt_text: String) -> Node3D:
	var scene := load(scene_path) as PackedScene
	if scene == null:
		push_error("Faction objective prop is missing: %s" % scene_path)
		return null
	var prop := scene.instantiate() as Node3D
	prop.name = node_name
	prop.set_meta("collected", false)
	world.add_child(prop)
	prop.global_position = position
	_add_prompt(prop, prompt_text, Vector3.UP * 1.8)
	SolidWhenVisible.apply(prop)
	return prop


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


func _near_ship(node: Node3D) -> bool:
	return is_instance_valid(node) and (world.is_at_helm_beside(node) \
		or world.player.global_position.distance_to(node.global_position) <= SHIP_INTERACT_RANGE)


func _collected_count(nodes: Array[Node3D]) -> int:
	var total := 0
	for prop in nodes:
		if bool(prop.get_meta("collected", false)):
			total += 1
	return total


func _sea_route(from_id: StringName, to_id: StringName, lane_offset: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for island_id in [from_id, to_id]:
		var island := world.islands.get(String(island_id)) as Island
		if island == null:
			continue
		var outward := Vector3(island.global_position.x, 0.0, island.global_position.z).normalized()
		if outward.is_zero_approx():
			outward = Vector3.RIGHT
		var tangent := Vector3(-outward.z, 0.0, outward.x)
		result.append(island.global_position + outward * (island.definition.island_size * 0.52 + 34.0) + tangent * lane_offset + Vector3.UP * 0.45)
	return result


func _ground_world_position(island: Island, world_position: Vector3) -> Vector3:
	var local := world_position - island.global_position
	local.y = Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z) + 0.02
	return island.global_position + local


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
		if dialogue_mode == &"customs_verdict":
			_resolve_choice(&"customs_expose" if index == 0 else &"customs_bury")
		elif dialogue_mode == &"powder_fate":
			_resolve_choice([&"powder_capture", &"powder_destroy", &"powder_release"][index])
		elif dialogue_mode == &"manifest_verdict":
			_resolve_choice(&"manifest_publish" if index == 0 else &"manifest_sell")
	)
