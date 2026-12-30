class_name FactionLeaderDirector
extends Node

const VOSS_ID: StringName = &"voss_convoy_duty"
const VALE_ID: StringName = &"vales_salvage_judgment"
const KANE_ID: StringName = &"kanes_price_of_order"
const VOSS_DATA := preload("res://src/quests/data/voss_convoy_duty.tres")
const VALE_DATA := preload("res://src/quests/data/vales_salvage_judgment.tres")
const KANE_DATA := preload("res://src/quests/data/kanes_price_of_order.tres")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TRAFFIC_SHIP_SCENE := preload("res://src/ship/SeaTrafficShip.tscn")
const TrafficCatalog := preload("res://src/ship/SeaTrafficCatalog.gd")
const GARRISON_SCENE := preload("res://src/enemies/CutlassPirate.tscn")
const MAST_SCENE := preload("res://Assets/models/flags/flag_mast.tscn")
const FRENCH_FLAG_SCENE := preload("res://Assets/models/flags/flag_french.tscn")
const INTERACT_RANGE := 4.5
const SHIP_INTERACT_RANGE := 8.0
const ESCORT_RANGE := 125.0
## Sea marks that take the levy ship round the shoals of Fortaleza, Skull Cove and Port Royal.
const CONVOY_MARKS: Array[Vector3] = [Vector3(0.0, 0.0, 700.0), Vector3(355.0, 0.0, 300.0), Vector3(800.0, 0.0, 140.0)]
const CONVOY_MARK_RANGE := 45.0

const HEADQUARTERS: Dictionary = {
	&"voss": {
		"island": &"fortaleza",
		"leader": "Governor-General Adair Voss",
		"character": "Character_English_Govenor_01",
		# The flat ground west of town: on the square itself the fort left no room
		# to walk between its walls and the shops.
		"local_position": Vector3(-44.0, 0.0, -16.0),
		"buildings": [
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Base_02.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Tower_Room_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_Tower_01.tscn",
		],
		"building_scale": 0.45,
		"flag": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
	},
	&"vale": {
		"island": &"skull_cove",
		"leader": "Captain Isolde ‘Red Wake’ Vale",
		"character": "Character_Female_Pirate_01",
		"local_position": Vector3.ZERO,
		"buildings": [
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_Dock_Platform_01.tscn",
			"res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_House_02.tscn",
		],
		"building_scale": 0.72,
		"flag": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn",
	},
	&"kane": {
		"island": &"mansion_isle",
		"leader": "Chief Factor Odalys Kane",
		"character": "Character_Governors_Daughter_01",
		"local_position": Vector3.ZERO,
		"buildings": [],
		"building_scale": 1.0,
		"flag": "res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn",
	},
}

const CHOICE_DELTAS: Dictionary = {
	&"salvage_fair": {"morality": 10, "pirates": 20, "merchants": 0, "smugglers": 0, "gold": 150},
	&"salvage_favor": {"morality": -5, "pirates": 25, "merchants": 0, "smugglers": 0, "gold": 250},
	&"pricing_expose": {"morality": 5, "pirates": 0, "merchants": 20, "smugglers": -10, "gold": 200},
	&"pricing_buy": {"morality": -10, "pirates": 0, "merchants": -5, "smugglers": 20, "gold": 400},
}

# Measured KaneHeadquarters-local extent of the assembled mansion modules.
const MANSION_EXTENT_MIN := Vector3(-9.60, 0.0, -4.50)
const MANSION_EXTENT_MAX := Vector3(11.52, 0.0, 9.60)

const DEFAULT_LEADER_LOCAL_OFFSET := Vector3(5.5, 0.0, 5.5)
## In front of the fort's gate, a step to the side of the way in.
const VOSS_LEADER_LOCAL_OFFSET := Vector3(11.5, 0.0, 6.5)
const KANE_LEADER_LOCAL_OFFSET := Vector3(-3.5, 0.0, 7.5)

## Beside the house on the platform, where the cloth clears its roof.
const VALE_FLAG_OFFSET := Vector3(3.0, 0.0, -3.0)
const FLAG_ON_MAST := 4.6

const VOSS_FORT_SCALE := 0.5
## Turns the gate, on the fort's +X side, towards the town.
const VOSS_FORT_YAW := -20.0
# Measured from the showcase scene, in the kit's own metres.
const FORT_HALF := 10.55
const FORT_WALL_BASE := 5.6
const FORT_WALKWAY := 16.6
const FORT_STAIR_INSET := 3.5
const FORT_TOWER_TOP := 18.9
const FORT_GATE_X := 15.6

const ESTATE_GUARD_SPECS: Array[Dictionary] = [
	{"name": "Estate Guard Laurent", "character": "Character_English_Soldier_01", "p": Vector3(-5, 0, 8)},
	{"name": "Estate Guard Moreau", "character": "Character_English_Soldier_01", "p": Vector3(5, 0, 12)},
	{"name": "Estate Guard Baptiste", "character": "Character_English_Soldier_01", "p": Vector3(-15, 0, 12)},
	{"name": "Captain Etienne Marchand", "character": "Character_English_Captain_01", "p": Vector3(8, 0, 12)},
]

var world: WorldGame
var quest_manager: QuestManager
var voss: StoryNPC
var vale: StoryNPC
var kane: StoryNPC
var headquarters: Dictionary = {}
var escort_convoy: SeaTrafficShip
var escort_destination: Vector3
var escort_raiders: Array[SeaTrafficShip] = []
var salvage_evidence: Array[Node3D] = []
var price_ledgers: Array[Node3D] = []
var mansion_estate: Node3D
var mansion_guards: Array[StoryNPC] = []
## Live French colonial blades — respect crown standing until aggro (Initiative 13).
var mansion_combat_guards: Array[Node] = []
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var voss_fort: Node3D


static func get_choice_delta(choice: StringName) -> Dictionary:
	return (CHOICE_DELTAS.get(choice, {}) as Dictionary).duplicate(true)


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(VOSS_DATA)
	quest_manager.register_quest(VALE_DATA)
	quest_manager.register_quest(KANE_DATA)
	_build_dialogue()
	_spawn_headquarters_and_leaders()
	_spawn_convoy()
	_spawn_salvage_evidence()
	_spawn_price_ledgers()
	quest_manager.restore_taken_items(VALE_ID, &"salvage_evidence", salvage_evidence)
	quest_manager.restore_taken_items(KANE_ID, &"ring_price_ledgers", price_ledgers)


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_update_prompts()
	_update_escort()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode in [&"voss_offer", &"vale_offer", &"kane_offer"] and key in [KEY_ENTER, KEY_SPACE]:
		_accept_offer()
	elif dialogue_mode == &"salvage_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"salvage_fair" if key == KEY_1 else &"salvage_favor")
	elif dialogue_mode == &"pricing_verdict" and key in [KEY_1, KEY_2]:
		_resolve_choice(&"pricing_expose" if key == KEY_1 else &"pricing_buy")
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE]:
		_close_dialogue()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _near(voss) or _near(vale) or _near(kane)


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _near(voss):
		_interact_with_voss()
		return true
	if _near(vale):
		_interact_with_vale()
		return true
	if _near(kane):
		_interact_with_kane()
		return true
	if GameState.campaign_state.get_quest_stage(VOSS_ID) == &"convoy_muster" and _near_ship(escort_convoy):
		_start_escort()
		return true
	if _try_collect(salvage_evidence, VALE_ID, &"salvage_evidence"):
		return true
	if _try_collect(price_ledgers, KANE_ID, &"ring_price_ledgers"):
		return true
	return false


func is_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(VOSS_ID) \
		or GameState.campaign_state.is_quest_active(VALE_ID) \
		or GameState.campaign_state.is_quest_active(KANE_ID)


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(VOSS_ID):
		&"voss_briefing": return "THE CROWN'S DUE — SPEAK WITH VOSS"
		&"convoy_muster": return "THE CROWN'S DUE — MUSTER WITH THE LEVY SHIP"
		&"convoy_arrival":
			if is_instance_valid(escort_convoy) and escort_convoy.freeze:
				return "THE CROWN'S DUE — REJOIN THE LEVY SHIP OFF FORTALEZA"
			return "THE CROWN'S DUE — ESCORT THE CONVOY TO PORT ROYAL"
	match GameState.campaign_state.get_quest_stage(VALE_ID):
		&"vale_briefing": return "LAW OF THE WRECK — SPEAK WITH VALE"
		&"salvage_evidence": return "LAW OF THE WRECK — INSPECT THREE WRECK CLUES"
		&"salvage_verdict": return "LAW OF THE WRECK — GIVE VALE YOUR JUDGMENT"
	match GameState.campaign_state.get_quest_stage(KANE_ID):
		&"kane_briefing": return "THE PRICE OF ORDER — SPEAK WITH KANE"
		&"ring_price_ledgers": return "THE PRICE OF ORDER — RECOVER THREE PRICE LEDGERS"
		&"pricing_verdict": return "THE PRICE OF ORDER — DECIDE WHO PROFITS"
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(VOSS_ID):
		if not _convoy_is_afloat():
			return "Crown levy ship: lost"
		return "Crown levy ship: %s" % ("waiting off Fortaleza" if escort_convoy.freeze else "afloat")
	if GameState.campaign_state.is_quest_active(VALE_ID):
		return "Wreck evidence: %d/3" % _collected_count(salvage_evidence)
	if GameState.campaign_state.is_quest_active(KANE_ID):
		return "Ring price ledgers: %d/3" % _collected_count(price_ledgers)
	return "Three leaders now hold court at physical island headquarters."


func headquarters_are_physical() -> bool:
	for leader_id in HEADQUARTERS:
		var headquarters_node := headquarters.get(leader_id) as Node3D
		if not is_instance_valid(headquarters_node) or not bool(headquarters_node.get_meta("physical_headquarters", false)):
			return false
	return headquarters.size() == HEADQUARTERS.size()


func leaders_use_authentic_casting() -> bool:
	return CharacterFactory.uses_mesh(voss, "Character_English_Govenor_01") \
		and CharacterFactory.uses_mesh(vale, "Character_Female_Pirate_01") \
		and CharacterFactory.uses_mesh(kane, "Character_Governors_Daughter_01")


func all_land_content_is_dry() -> bool:
	var land_nodes: Array[Node3D] = [voss, vale, kane]
	for root_value in headquarters.values():
		land_nodes.append(root_value as Node3D)
	land_nodes.append_array(salvage_evidence)
	land_nodes.append_array(price_ledgers)
	for node in land_nodes:
		if not is_instance_valid(node) or node.global_position.y < 0.74:
			return false
	return not land_nodes.is_empty()


func headquarters_have_clear_approaches() -> bool:
	for leader_id in HEADQUARTERS:
		var definition := HEADQUARTERS[leader_id] as Dictionary
		var island := world.islands.get(String(definition["island"])) as Island
		var headquarters_node := headquarters.get(leader_id) as Node3D
		if island == null or not is_instance_valid(headquarters_node):
			return false
		for candidate in island.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := candidate as MeshInstance3D
			if not mesh_node.visible or mesh_node.mesh == null or not mesh_node.mesh.resource_path.contains("SM_Env_"):
				continue
			if Vector2(mesh_node.global_position.x, mesh_node.global_position.z).distance_to(Vector2(headquarters_node.global_position.x, headquarters_node.global_position.z)) < 8.0:
				return false
	return true


func _interact_with_voss() -> void:
	if _can_offer(VOSS_DATA):
		dialogue_mode = &"voss_offer"
		_show("GOVERNOR-GENERAL ADAIR VOSS", "Piracy calls every tax theft. Administration calls it grain, powder and wages. Protect the Resolute Ledger from Fortaleza to Port Royal. Keep her crew alive, and I will know whether your oath survives beyond a signature.", "[Enter] Accept THE CROWN'S DUE")
	else:
		_show_message("GOVERNOR-GENERAL ADAIR VOSS", "Order is not kindness. It is the promise that tomorrow's rules will resemble today's.")


func _interact_with_vale() -> void:
	var stage := GameState.campaign_state.get_quest_stage(VALE_ID)
	if _can_offer(VALE_DATA):
		dialogue_mode = &"vale_offer"
		_show("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "Harker and Sable found one wreck and two versions of the truth. Inspect the bell, cargo marks and papers. Bring me a judgment before pride turns salvage into a funeral.", "[Enter] Accept LAW OF THE WRECK")
	elif stage == &"salvage_verdict":
		dialogue_mode = &"salvage_verdict"
		_show("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "The bell names Sable's find. The cargo marks support Harker's labor. The papers are false. How does a Free Captain divide one truth between two crews?", "Judgment changes morality and Free Captain standing.", ["1  SPLIT THE SALVAGE BY LABOR", "2  FAVOR THE FIRST CLAIMANT"])
	else:
		_show_message("CAPTAIN ISOLDE ‘RED WAKE’ VALE", "Freedom without judgment is only the strongest voice winning twice.")


func _interact_with_kane() -> void:
	var stage := GameState.campaign_state.get_quest_stage(KANE_ID)
	if _can_offer(KANE_DATA):
		dialogue_mode = &"kane_offer"
		_show("CHIEF FACTOR ODALYS KANE", "The Ring fixed medicine and sailcloth prices in three ports. I require their matching ledgers, not outrage. Bring proof and choose whether the market learns the truth—or whether you purchase a seat at their table.", "[Enter] Accept THE PRICE OF ORDER")
	elif stage == &"pricing_verdict":
		dialogue_mode = &"pricing_verdict"
		_show("CHIEF FACTOR ODALYS KANE", "Three ledgers. One hand. We can publish them and break the price ring, or buy their position cheaply and become what we proved. Legal is not the same word as good.", "This choice changes morality, Merchant and Smuggler standing.", ["1  EXPOSE THE PRICE RING", "2  BUY INTO THE SCHEME"])
	else:
		_show_message("CHIEF FACTOR ODALYS KANE", "Rooke speaks well of you. Rooke does not speak well of many.")


func _accept_offer() -> void:
	var data: QuestData
	match dialogue_mode:
		&"voss_offer": data = VOSS_DATA
		&"vale_offer": data = VALE_DATA
		&"kane_offer": data = KANE_DATA
	if data != null and quest_manager.accept_quest(data):
		quest_manager.progress_objective(data.quest_id, "talk", data.objectives[0].target_id)
	_close_dialogue()


func _start_escort() -> void:
	if not quest_manager.progress_objective(String(VOSS_ID), "interact", "convoy_muster"):
		return
	_set_convoy_sailing()


func _set_convoy_sailing() -> void:
	escort_convoy.freeze = false
	escort_convoy.set_physics_process(true)
	_spawn_escort_raiders()
	GameState.story_state.set_flag(&"voss_convoy_underway", true)


func _update_escort() -> void:
	if GameState.campaign_state.get_quest_stage(VOSS_ID) != &"convoy_arrival":
		return
	if not _convoy_is_afloat():
		quest_manager.fail_quest(String(VOSS_ID))
		GameState.story_state.set_flag(&"voss_convoy_failed", true)
		# The convoy is on its way down, so a second try needs a new one.
		for raider in escort_raiders:
			if is_instance_valid(raider):
				raider.queue_free()
		escort_raiders.clear()
		_spawn_convoy()
		return
	var next_mark := escort_convoy.route_index
	if next_mark <= CONVOY_MARKS.size() and escort_convoy.global_position.distance_to(escort_convoy.route_points[next_mark]) < CONVOY_MARK_RANGE:
		escort_convoy.route_index += 1
	var escort_position := world.player.global_position
	if is_instance_valid(world.player_ship) and world.player_aboard:
		escort_position = world.player_ship.global_position
	if escort_position.distance_to(escort_convoy.global_position) > ESCORT_RANGE:
		return
	# Saves up to 1.1 did not say how far she had come: there she waits at the muster for him.
	if escort_convoy.freeze:
		_set_convoy_sailing()
	if escort_convoy.global_position.distance_to(escort_destination) <= 36.0:
		quest_manager.progress_objective(String(VOSS_ID), "escort", "convoy_arrival")
		GameState.story_state.set_flag(&"voss_convoy_protected", true)
		escort_convoy.freeze = true
		escort_convoy.set_physics_process(false)
		for raider in escort_raiders:
			if is_instance_valid(raider):
				raider.queue_free()


## How far the levy ship has come and the raiders still after her, for a save.
func get_convoy_state() -> Dictionary:
	if not _convoy_is_afloat():
		return {}
	var raiders: Array[Dictionary] = []
	for raider in escort_raiders:
		if is_instance_valid(raider) and raider.stats.current_hp > 0:
			raiders.append(raider.get_condition().merged({"route": raider.route_points}))
	return {"ship": escort_convoy.get_condition(), "raiders": raiders}


func restore_convoy(state: Dictionary) -> void:
	if state.is_empty() or not is_instance_valid(escort_convoy):
		return
	escort_convoy.restore_condition(state.ship)
	for saved: Dictionary in state.raiders:
		_spawn_raider(saved.route).restore_condition(saved)


func _resolve_choice(choice: StringName) -> void:
	var delta := get_choice_delta(choice)
	if delta.is_empty():
		return
	_apply_delta(delta, String(choice))
	if String(choice).begins_with("salvage_"):
		GameState.story_state.set_flag(&"vale_salvage_verdict", String(choice).trim_prefix("salvage_"))
		quest_manager.progress_objective(String(VALE_ID), "choice", "salvage_verdict")
	else:
		GameState.story_state.set_flag(&"kane_pricing_verdict", String(choice).trim_prefix("pricing_"))
		quest_manager.progress_objective(String(KANE_ID), "choice", "pricing_verdict")
	_close_dialogue()


func _apply_delta(delta: Dictionary, reason: String) -> void:
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, reason)
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)
	for faction_id in [&"pirates", &"merchants", &"smugglers"]:
		var amount := int(delta.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var gold := int(delta.get("gold", 0))
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)


func _try_collect(nodes: Array[Node3D], quest_id: StringName, target_id: StringName) -> bool:
	if GameState.campaign_state.get_quest_stage(quest_id) != target_id:
		return false
	for prop in nodes:
		if not bool(prop.get_meta("collected", false)) and _near(prop):
			quest_manager.take_item(target_id, nodes, prop)
			quest_manager.progress_objective(String(quest_id), "interact", String(target_id))
			return true
	return false


func _spawn_headquarters_and_leaders() -> void:
	for leader_id in HEADQUARTERS:
		var definition := HEADQUARTERS[leader_id] as Dictionary
		var island := world.islands.get(String(definition["island"])) as Island
		var base_position := _headquarters_site(island, definition["local_position"] as Vector3)
		var clearing_radius := 14.0
		if leader_id == &"vale":
			clearing_radius = 34.0
		elif leader_id == &"kane":
			# Formal estate grounds need an open guarded approach and garden sightline;
			# keep the jungle as a perimeter rather than through the courtyard.
			clearing_radius = 44.0
		_clear_environment_near(island, base_position, clearing_radius)
		var root := Node3D.new()
		root.name = "%sHeadquarters" % String(leader_id).to_pascal_case()
		root.set_meta("physical_headquarters", true)
		root.set_meta("faction_leader", leader_id)
		world.add_child(root)
		root.global_position = base_position
		if leader_id == &"kane":
			_build_kane_estate(root, island)
		elif leader_id == &"voss":
			_build_voss_fort(root)
		else:
			for building_path in definition["buildings"] as Array:
				_add_scene(root, String(building_path), Vector3.ZERO, float(definition.get("building_scale", 0.82)))
		# The pack has British, Spanish and pirate flags but no French standard.
		# Kane's French-coded estate is more coherent without a knowingly wrong
		# British flag; the blue-coated colonial guard supplies the visual identity.
		if leader_id != &"kane":
			var mast_foot := _ground_world_position(island, base_position + VALE_FLAG_OFFSET) - base_position
			if leader_id == &"voss":
				# On the floor of the tower beside the gate.
				mast_foot = voss_fort.transform * Vector3(FORT_HALF, FORT_TOWER_TOP, FORT_HALF)
			_raise_flag(root, String(definition["flag"]), mast_foot)
		headquarters[leader_id] = root
		var leader_offset := DEFAULT_LEADER_LOCAL_OFFSET
		if leader_id == &"kane":
			leader_offset = KANE_LEADER_LOCAL_OFFSET
		elif leader_id == &"voss":
			leader_offset = VOSS_LEADER_LOCAL_OFFSET
		var leader_position := _ground_world_position(island, base_position + leader_offset)
		var npc := CharacterFactory.spawn(world, "%sLeader" % String(leader_id).to_pascal_case(), String(definition["character"]), leader_position, "%s\n[E] TALK" % String(definition["leader"]).to_upper())
		match leader_id:
			&"voss": voss = npc
			&"vale": vale = npc
			&"kane": kane = npc


func _raise_flag(headquarters_root: Node3D, flag_path: String, foot: Vector3) -> void:
	var mast := MAST_SCENE.instantiate() as Node3D
	mast.position = foot
	headquarters_root.add_child(mast)
	_add_scene(headquarters_root, flag_path, foot + Vector3.UP * FLAG_ON_MAST, 0.8)


func _build_voss_fort(headquarters_root: Node3D) -> void:
	# The walled yard of the official Synty fort showcase: a tower on each corner,
	# one wall between each pair, stairs from the walkway up to the towers and
	# turrets on the two outer faces of every tower.
	voss_fort = Node3D.new()
	voss_fort.name = "VossModularFortaleza"
	voss_fort.scale = Vector3.ONE * VOSS_FORT_SCALE
	voss_fort.rotation_degrees.y = VOSS_FORT_YAW
	voss_fort.set_meta("full_modular_fort", true)
	headquarters_root.add_child(voss_fort)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var yaw := side * 90.0
		_add_fort_module("Tower_01", turn * Vector3(FORT_HALF, 0.0, FORT_HALF), yaw)
		_add_fort_module("Tower_Room_01", turn * Vector3(FORT_HALF, FORT_TOWER_TOP, FORT_HALF), yaw)
		_add_fort_module("Tower_Room_01", turn * Vector3(FORT_HALF, FORT_TOWER_TOP, FORT_HALF), yaw + 90.0)
		_add_fort_module("Wall_01", turn * Vector3(0.0, FORT_WALL_BASE, FORT_HALF), yaw)
		_add_fort_module("Stairs_01", turn * Vector3(FORT_HALF - FORT_STAIR_INSET, FORT_WALKWAY, FORT_HALF), yaw + 180.0)
	_add_fort_module("Door_01", Vector3(FORT_GATE_X, 0.0, 0.0), 90.0)


func _add_fort_module(piece: String, local_position: Vector3, yaw: float) -> void:
	var node := _add_scene(voss_fort, "res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Fort_%s.tscn" % piece, local_position, 1.0)
	if node:
		node.name = "FortModule%02d_%s" % [voss_fort.get_child_count(), piece]
		node.rotation_degrees.y = yaw


func voss_fort_uses_full_modular_set() -> bool:
	if not is_instance_valid(voss_fort) or not bool(voss_fort.get_meta("full_modular_fort", false)):
		return false
	return voss_fort.get_children().filter(func(child: Node) -> bool: return String(child.name).begins_with("FortModule")).size() >= 14


func _build_kane_estate(headquarters_root: Node3D, island: Island) -> void:
	# The transforms are a compact adaptation of Synty's own mansion showcase:
	# two storeys, an L-wing, roof pieces and a tower assembled on one root.
	mansion_estate = Node3D.new()
	mansion_estate.name = "KaneModularMansionEstate"
	mansion_estate.scale = Vector3.ONE * 0.78
	mansion_estate.set_meta("full_modular_mansion", true)
	headquarters_root.add_child(mansion_estate)
	var modules: Array[Dictionary] = [
		{"path": "SM_Bld_Mansion_End_01", "p": Vector3(-6, 0, 0)},
		{"path": "SM_Bld_Mansion_End_02", "p": Vector3(-6, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Roof_End_01", "p": Vector3(-6, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Middle_01", "p": Vector3(-3, 0, 0)},
		{"path": "SM_Bld_Mansion_Middle_02", "p": Vector3(-3, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Roof_Middle_01", "p": Vector3(-3, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Middle_01", "p": Vector3(0, 0, 0)},
		{"path": "SM_Bld_Mansion_Middle_02", "p": Vector3(0, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Roof_Middle_01", "p": Vector3(0, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Corner_01", "p": Vector3(3, 0, 0)},
		{"path": "SM_Bld_Mansion_Corner_02", "p": Vector3(3, 2.75, 0)},
		{"path": "SM_Bld_Mansion_Roof_Corner_01", "p": Vector3(3, 2.75, 0)},
		# Inset the shared corner posts by just over a centimetre on both faces.
		{"path": "SM_Bld_Mansion_End_01", "p": Vector3(8.985, 0, 5.985), "yaw": 90.0},
		{"path": "SM_Bld_Mansion_End_02", "p": Vector3(8.985, 2.75, 5.985), "yaw": 90.0},
		{"path": "SM_Bld_Mansion_Roof_End_01", "p": Vector3(9, 2.75, 6), "yaw": 90.0},
		{"path": "SM_Bld_Mansion_Tower_01", "p": Vector3(8.9, 7.85, 0), "yaw": 15.0},
		{"path": "SM_Bld_Mansion_Stairs_01", "p": Vector3(-4.5, 0, 6.7)},
		{"path": "SM_Bld_Mansion_Stairs_01", "p": Vector3(7.5, 0, 10), "yaw": 90.0},
		{"path": "SM_Bld_Mansion_Door_01", "p": Vector3(-1.5, 0, 0.3)},
	]
	for index in modules.size():
		var entry := modules[index]
		var node := _add_scene(mansion_estate, "res://Assets/PolygonPirates/Prefabs/Buildings/%s.tscn" % entry.path, entry.p as Vector3, 1.0)
		if node:
			node.name = "EstateModule%02d_%s" % [index + 1, entry.path]
			node.rotation_degrees.y = float(entry.get("yaw", 0.0))
	# Courtyard details mirror the official guarded-house composition without
	# turning story targets into clutter or adding extra collision blockers.
	var details: Array[Dictionary] = [
		# Its origin is halfway up; the rest of the height is the slope it stands on.
		{"path": "SM_Prop_Fountain_01", "p": Vector3(-8, 0, 14), "lift": 1.1},
		{"path": "SM_Prop_Cannon_03", "p": Vector3(-14, 0, 18), "yaw": -25.0},
		{"path": "SM_Prop_Cannon_02", "p": Vector3(-19, 0, 14), "yaw": -40.0},
		{"path": "SM_Prop_CannonBalls_03", "p": Vector3(-13, 0, 15)},
		{"path": "SM_Prop_Bench_01", "p": Vector3(-12, 0, 10), "yaw": 30.0},
		{"path": "SM_Prop_Planter_01", "p": Vector3(-5, 0, 12)},
		{"path": "SM_Prop_Planter_02", "p": Vector3(-10, 0, 18)},
		{"path": "SM_Prop_Fence_01", "p": Vector3(-18, 0, 21)},
		{"path": "SM_Prop_Fence_02", "p": Vector3(-10, 0, 21)},
		{"path": "SM_Prop_Fence_03", "p": Vector3(-2, 0, 21)},
		{"path": "SM_Prop_Fence_04", "p": Vector3(6, 0, 21)},
	]
	for index in details.size():
		var entry := details[index]
		var position := _ground_world_position(island, headquarters_root.global_position + entry.p as Vector3)
		position.y += float(entry.get("lift", 0.0))
		var detail := _add_scene(headquarters_root, "res://Assets/PolygonPirates/Prefabs/Props/%s.tscn" % entry.path, position - headquarters_root.global_position, 0.9)
		if detail:
			detail.name = "EstateDetail%02d_%s" % [index + 1, entry.path]
			detail.rotation_degrees.y = float(entry.get("yaw", 0.0))
			_disable_collision(detail)
	# The official mansion composition is lush and inhabited, not a building on
	# an empty procedural disc. Keep this curated planting around the courtyard
	# while leaving the guarded approach and quest interaction routes open.
	var garden: Array[Dictionary] = [
		{"path": "SM_Env_Flowers_01", "p": Vector3(-15, 0, 7), "scale": 0.85},
		{"path": "SM_Env_Flowers_02", "p": Vector3(-12, 0, 8), "scale": 0.9},
		{"path": "SM_Env_Flowers_01", "p": Vector3(-8, 0, 8), "scale": 0.75},
		{"path": "SM_Env_Plants_01", "p": Vector3(-12, 0, 12), "scale": 0.9},
		{"path": "SM_Env_Plants_02", "p": Vector3(-5, 0, 16), "scale": 0.85},
		{"path": "SM_Env_Plants_03", "p": Vector3(2, 0, 12), "scale": 0.8},
		{"path": "SM_Env_Sunflower_01", "p": Vector3(-17, 0, 16), "scale": 0.8},
		{"path": "SM_Env_Sunflower_02", "p": Vector3(-3, 0, 19), "scale": 0.8},
		{"path": "SM_Env_SugarCane_01", "p": Vector3(4, 0, 18), "scale": 0.75},
		{"path": "SM_Env_SugarCane_02", "p": Vector3(8, 0, 18), "scale": 0.75},
		{"path": "SM_Env_Bush_01", "p": Vector3(10, 0, 12), "scale": 0.8},
		{"path": "SM_Env_Bush_02", "p": Vector3(-18, 0, 11), "scale": 0.8},
		{"path": "SM_Env_PalmTree_03", "p": Vector3(13, 0, 17), "scale": 0.75, "yaw": 20.0},
		{"path": "SM_Env_PalmTree_Tall_02", "p": Vector3(-20, 0, 5), "scale": 0.7, "yaw": -15.0},
		{"path": "SM_Env_GrassPatch_01", "p": Vector3(-10.8, 0, 13), "scale": 0.9},
		{"path": "SM_Env_GrassPatch_03", "p": Vector3(6, 0, 14), "scale": 0.9},
		{"path": "SM_Env_Flowers_02", "p": Vector3(-15, 0, -5), "scale": 0.8},
		{"path": "SM_Env_Flowers_01", "p": Vector3(-10, 0, -7), "scale": 0.75},
		{"path": "SM_Env_Plants_02", "p": Vector3(-4, 0, -8), "scale": 0.8},
		{"path": "SM_Env_Flowers_02", "p": Vector3(3, 0, -8), "scale": 0.75},
		{"path": "SM_Env_Plants_01", "p": Vector3(9, 0, -6), "scale": 0.85},
		{"path": "SM_Env_Bush_02", "p": Vector3(15, 0, -4), "scale": 0.8},
		{"path": "SM_Env_PalmTree_01", "p": Vector3(-20, 0, -7), "scale": 0.72, "yaw": 12.0},
		{"path": "SM_Env_PalmTree_04", "p": Vector3(19, 0, -3), "scale": 0.7, "yaw": -18.0},
	]
	for index in garden.size():
		var entry := garden[index]
		var position := _ground_world_position(island, headquarters_root.global_position + entry.p as Vector3)
		var plant := _add_scene(headquarters_root, "res://Assets/PolygonPirates/Prefabs/Environments/%s.tscn" % entry.path, position - headquarters_root.global_position, float(entry.get("scale", 0.8)))
		if plant:
			plant.name = "EstateGarden%02d_%s" % [index + 1, entry.path]
			plant.rotation_degrees.y = float(entry.get("yaw", float(index * 37 % 360)))
			plant.set_meta("estate_garden", true)
			_disable_collision(plant)
	for spec in ESTATE_GUARD_SPECS:
		var guard_position := _ground_world_position(island, headquarters_root.global_position + spec.p as Vector3)
		var guard := CharacterFactory.spawn(world, String(spec.name).to_pascal_case(), String(spec.character), guard_position, "%s\nESTATE GUARD" % String(spec.name).to_upper())
		guard.set_meta("estate_guard", true)
		guard.set_interaction_available(false)
		mansion_guards.append(guard)
	_spawn_french_colonial_pennant(island, headquarters_root)
	_spawn_mansion_combat_guards(island, headquarters_root)


func _spawn_french_colonial_pennant(island: Island, headquarters_root: Node3D) -> void:
	# The estate flies the French colonial flag, never a borrowed British one.
	var pole := MAST_SCENE.instantiate() as Node3D
	pole.name = "FrenchColonialPennant"
	headquarters_root.add_child(pole)
	# On the forecourt, clear of the mansion walls.
	pole.global_position = _ground_world_position(island, headquarters_root.global_position + Vector3(-1.0, 0.0, 9.0))
	var cloth := FRENCH_FLAG_SCENE.instantiate() as Node3D
	cloth.name = "FrenchPennantCloth"
	cloth.position = pole.position + Vector3.UP * 4.6
	cloth.rotation.y = PI * 0.5
	headquarters_root.add_child(cloth)
	pole.set_meta("french_colonial_pennant", true)
	cloth.set_meta("french_colonial_pennant", true)


func _spawn_mansion_combat_guards(island: Island, headquarters_root: Node3D) -> void:
	mansion_combat_guards.clear()
	var offsets: Array[Vector3] = [
		Vector3(-7.0, 0.0, 10.0),
		Vector3(6.0, 0.0, 14.0),
		Vector3(-12.0, 0.0, 6.0),
	]
	for i in offsets.size():
		var unit := GARRISON_SCENE.instantiate() as Node
		if unit == null:
			continue
		if unit.has_method("apply_loadout"):
			unit.apply_loadout(&"french", i)
		LandEncounterCast.dress_by_owner(unit, &"french", i)
		unit.set_meta("estate_combat_guard", true)
		unit.set_meta("garrison_island", &"mansion_isle")
		world.add_child(unit)
		if unit is Node3D:
			(unit as Node3D).global_position = _ground_world_position(
				island, headquarters_root.global_position + offsets[i]
			)
		mansion_combat_guards.append(unit)


func mansion_estate_uses_full_modular_set() -> bool:
	if not is_instance_valid(mansion_estate) or not bool(mansion_estate.get_meta("full_modular_mansion", false)):
		return false
	var modules := mansion_estate.get_children().filter(func(child: Node) -> bool: return String(child.name).begins_with("EstateModule"))
	return modules.size() >= 18


func mansion_estate_has_guard_detail() -> bool:
	var headquarters_root := headquarters.get(&"kane") as Node3D
	if not is_instance_valid(headquarters_root) or mansion_guards.size() < 4:
		return false
	var has_fountain := false
	var cannon_count := 0
	for child in headquarters_root.get_children():
		has_fountain = has_fountain or "Fountain" in String(child.name)
		if "Cannon_0" in String(child.name): cannon_count += 1
	return has_fountain and cannon_count >= 2 and mansion_guards.all(func(guard: StoryNPC) -> bool: return is_instance_valid(guard))


func mansion_estate_has_reference_garden() -> bool:
	var headquarters_root := headquarters.get(&"kane") as Node3D
	if not is_instance_valid(headquarters_root):
		return false
	var planted := headquarters_root.get_children().filter(func(child: Node) -> bool: return bool(child.get_meta("estate_garden", false)))
	return planted.size() >= 22


func _spawn_convoy() -> void:
	var route := _sea_route(&"fortaleza", &"port_royal", -12.0)
	if route.size() < 2:
		return
	var profile := TrafficCatalog.get_profile(&"merchant_brig")
	profile["display_name"] = "Resolute Ledger"
	profile["role"] = &"navy"
	profile["faction"] = &"navy"
	profile["crew"] = ["Character_English_Captain_01", "Character_English_Soldier_01", "Character_Gentleman_01"]
	escort_convoy = TRAFFIC_SHIP_SCENE.instantiate() as SeaTrafficShip
	escort_convoy.name = "VossLevyConvoy"
	world.add_child(escort_convoy)
	var course: Array[Vector3] = [route[0]]
	course.append_array(CONVOY_MARKS)
	course.append(route[1])
	escort_convoy.configure(&"voss_levy_convoy", profile, course)
	# She lies off the harbour until her captain is there to see her in.
	escort_convoy.port_wait_seconds = INF
	escort_convoy.place_frozen_at_route_waterline(route[0])
	escort_convoy.route_index = 1
	escort_convoy.freeze = true
	escort_convoy.set_physics_process(false)
	escort_destination = route[1]
	_add_prompt(escort_convoy, "RESOLUTE LEDGER\n[E] BEGIN ESCORT", Vector3.UP * 5.0)


func _spawn_escort_raiders() -> void:
	if not escort_raiders.is_empty():
		return
	var midpoint := escort_convoy.global_position.lerp(escort_destination, 0.5)
	for side: float in [-1.0, 1.0]:
		_spawn_raider([midpoint + Vector3(0.0, 0.0, side * 48.0), midpoint + Vector3(30.0, 0.0, side * 30.0)])


func _spawn_raider(route: Array[Vector3]) -> SeaTrafficShip:
	var raider := TRAFFIC_SHIP_SCENE.instantiate() as SeaTrafficShip
	raider.name = "ConvoyRaider%02d" % (escort_raiders.size() + 1)
	world.add_child(raider)
	raider.configure(&"convoy_raider", TrafficCatalog.get_profile(&"unaffiliated_raider"), route)
	raider.global_position = route[0]
	escort_raiders.append(raider)
	return raider


func _spawn_salvage_evidence() -> void:
	var entries: Array[Dictionary] = [
		{"scene": "res://Assets/models/props/wreck_bell.tscn", "offset": Vector3(4.0, 0.0, 14.0), "name": "WreckBellEvidence", "prompt": "WRECK BELL\n[E] INSPECT"},
		{"scene": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_04.tscn", "offset": Vector3(5.0, 0.0, -4.0), "name": "CargoMarkEvidence", "prompt": "CARGO MARKS\n[E] INSPECT"},
		{"scene": "res://Assets/models/props/sealed_papers.tscn", "offset": Vector3(3.0, 0.0, -14.0), "name": "FalsePapersEvidence", "prompt": "SALVAGE PAPERS\n[E] INSPECT"},
	]
	var island := world.islands.get("skull_cove") as Island
	var vale_headquarters := headquarters[&"vale"] as Node3D
	for entry in entries:
		var position := _ground_world_position(island, vale_headquarters.global_position + (entry["offset"] as Vector3))
		_clear_environment_near(island, position, 3.0)
		salvage_evidence.append(_spawn_prop_at(entry, position))


func _spawn_price_ledgers() -> void:
	var entries: Array[Dictionary] = [
		{"island": &"tortuga", "scene": "res://Assets/models/props/ledger_desk.tscn", "offset": Vector3(7.0, 0.0, 7.0), "name": "TortugaPriceLedger", "prompt": "RING PRICE LEDGER\n[E] RECOVER"},
		{"island": &"port_royal", "scene": "res://Assets/models/props/ledger_desk.tscn", "offset": Vector3(7.0, 0.0, -7.0), "name": "PortRoyalPriceLedger", "prompt": "DOCK PRICE LEDGER\n[E] RECOVER"},
		{"island": &"mansion_isle", "scene": "res://Assets/models/props/ledger_desk.tscn", "offset": Vector3(-8.0, 0.0, -7.0), "name": "CompactPriceLedger", "prompt": "COMPACT PRICE LEDGER\n[E] RECOVER"},
	]
	for entry in entries:
		var island := world.islands.get(String(entry["island"])) as Island
		var position := _ground_world_position(island, island.get_settlement_center_world() + (entry["offset"] as Vector3))
		price_ledgers.append(_spawn_prop_at(entry, position))


func _spawn_prop_at(entry: Dictionary, position: Vector3) -> Node3D:
	var scene := load(String(entry["scene"])) as PackedScene
	var prop := scene.instantiate() as Node3D
	prop.name = String(entry["name"])
	prop.set_meta("collected", false)
	world.add_child(prop)
	prop.global_position = position
	_add_prompt(prop, String(entry["prompt"]), Vector3.UP * 1.8)
	return prop


func _add_scene(parent: Node3D, path: String, local_position: Vector3, scale_value: float) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var visual := scene.instantiate() as Node3D
	visual.position = local_position
	visual.scale = Vector3.ONE * scale_value
	visual.set_meta("source_scene", path)
	parent.add_child(visual)
	return visual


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


func _update_prompts() -> void:
	_set_leader_prompt(voss, _can_offer(VOSS_DATA))
	_set_leader_prompt(vale, _can_offer(VALE_DATA) or GameState.campaign_state.get_quest_stage(VALE_ID) == &"salvage_verdict")
	_set_leader_prompt(kane, _can_offer(KANE_DATA) or GameState.campaign_state.get_quest_stage(KANE_ID) == &"pricing_verdict")
	_set_ship_prompt_visible(escort_convoy, GameState.campaign_state.get_quest_stage(VOSS_ID) == &"convoy_muster")
	_update_prop_prompts(salvage_evidence, GameState.campaign_state.get_quest_stage(VALE_ID) == &"salvage_evidence")
	_update_prop_prompts(price_ledgers, GameState.campaign_state.get_quest_stage(KANE_ID) == &"ring_price_ledgers")


func _set_leader_prompt(npc: StoryNPC, available: bool) -> void:
	if is_instance_valid(npc):
		npc.set_interaction_available(available and _near(npc) and not dialogue_open)


func _update_prop_prompts(nodes: Array[Node3D], active: bool) -> void:
	for prop in nodes:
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


func _convoy_is_afloat() -> bool:
	return is_instance_valid(escort_convoy) and is_instance_valid(escort_convoy.stats) and escort_convoy.stats.current_hp > 0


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


func _ground_point(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or not island.builder or not island.builder.terrain_generator:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)


func _headquarters_site(island: Island, offset: Vector3) -> Vector3:
	if island.definition.has_port:
		return _ground_world_position(island, island.get_settlement_center_world() + offset)
	var terrain := island.builder.terrain_generator
	var town_x := island.definition.island_size * 0.24
	var best_local := Vector3(town_x, Grounding.mesh_height(terrain, town_x, 0.0) + 0.02, 0.0)
	var best_score := INF
	# Non-port settlements need a genuinely dry, low-slope clearing. Sampling
	# avoids dropping authored buildings into a noise valley or cliff face.
	for x in range(roundi(town_x) - 24, roundi(town_x) + 25, 6):
		for z in range(-18, 19, 6):
			var center_height := Grounding.mesh_height(terrain, float(x), float(z))
			if center_height < 1.15 or center_height > 6.5:
				continue
			var low := center_height
			var high := center_height
			for sample in [Vector2(5.0, 0.0), Vector2(-5.0, 0.0), Vector2(0.0, 5.0), Vector2(0.0, -5.0)]:
				var sample_height := Grounding.mesh_height(terrain, float(x) + sample.x, float(z) + sample.y)
				low = minf(low, sample_height)
				high = maxf(high, sample_height)
			var slope := high - low
			var score := slope * 10.0 + Vector2(float(x) - town_x, float(z)).length() * 0.03
			if slope <= 1.25 and score < best_score:
				best_score = score
				best_local = Vector3(float(x), center_height + 0.02, float(z))
	return island.global_position + best_local


func _ground_world_position(island: Island, world_position: Vector3) -> Vector3:
	var local := world_position - island.global_position
	local.y = Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z) + 0.02
	return island.global_position + local


func _clear_environment_near(island: Island, world_position: Vector3, radius: float) -> void:
	for candidate in island.find_children("*", "Node3D", true, false):
		var node := candidate as Node3D
		var is_environment_prop := String(node.name).begins_with("SM_Env_")
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			is_environment_prop = is_environment_prop or (node as MeshInstance3D).mesh.resource_path.contains("SM_Env_")
		if not is_environment_prop:
			continue
		if Vector2(node.global_position.x, node.global_position.z).distance_to(Vector2(world_position.x, world_position.z)) > radius:
			continue
		node.visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED
		_disable_collision(node)


func _disable_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_collision(child)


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
		if dialogue_mode == &"salvage_verdict":
			_resolve_choice(&"salvage_fair" if index == 0 else &"salvage_favor")
		elif dialogue_mode == &"pricing_verdict":
			_resolve_choice(&"pricing_expose" if index == 0 else &"pricing_buy")
	)
