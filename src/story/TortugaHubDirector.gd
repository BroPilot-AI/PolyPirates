class_name TortugaHubDirector
extends Node

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TABLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_01.tscn")
const SIGN_SCENE := preload("res://Assets/models/props/notice_board.tscn")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const BOUNTY_TARGET_SCENE := preload("res://src/enemies/CutlassPirate.tscn")
static var BOUNTY_DATA := QuestManager.authored(&"black_gull_bounty")
const RotatingContractSystemScript := preload("res://src/sandbox/RotatingContractSystem.gd")

const RUMOR_HOOKS: Dictionary = {
	&"coldwater_cove": &"rumor_coldwater_cove",
	&"mansion_sapphire": &"rumor_mansion_sapphire",
}
const RECRUIT_ROSTER: Dictionary = {
	&"nell_finch": {"name": "Nell Finch", "requirement": "Cancel the Navy debt binding her wages and family home."},
	&"coop_barrett": {"name": "Coop Barrett", "requirement": "Find the starving cook on Isla Perdita and share provisions."},
	&"nyx_marrow": {"name": "Nyx Marrow", "requirement": "Tell Nyx the truth, offer redemption, then settle the old captain's oath."},
}
const CONTRACT_ROSTER: Dictionary = {
	&"black_gull": {"name": "Black Gull, Black Mark", "reward": 225, "location": "Fortaleza outer ward"},
}
const INTERACT_RANGE := 4.0
const DICE_STAKE := 20
const DICE_WIN_PAY := 40
const DICE_EXACT_PAY := 60
const DICE_PER_HAND := 5
## The house never claims fewer than this, and mostly names its weakest face: a
## captain who trusts the plain odds must not be able to farm the table.
const DICE_BID_FLOOR := 3
const DICE_STRONG_BID_CHANCE := 0.2
const PELL_CUT := 80
## What nobody stands at while blades are out: the stations, and the talks they open.
const TABLES: Array[StringName] = [&"rumors", &"cards", &"crew", &"dice", &"contracts", &"contracts_rotating", &"contract_active"]

var world: Node3D
var rumor_board: Node3D
var card_table: Node3D
var crew_board: Node3D
var dice_table: Node3D
var contract_board: Node3D
var bard: StoryNPC
var bounty_target: CutlassPirate
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_mode: StringName = &""
var dialogue_open := false
var rotating_contracts: RotatingContractSystem
var _rng := RandomNumberGenerator.new()
var _current_player_dice: Array[int] = []
var _current_house_dice: Array[int] = []
var _current_bid_quantity := 0
var _current_bid_face := 0
## The postings on the open board. The day may turn while he reads.
var _posted: Array[StringName] = []


func setup(owner_world: Node3D) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(BOUNTY_DATA)
	rotating_contracts = RotatingContractSystemScript.new() as RotatingContractSystem
	rotating_contracts.name = "RotatingContracts"
	add_child(rotating_contracts)
	rotating_contracts.setup(world)
	_build_dialogue()
	_spawn_hub_stations()
	if GameState.campaign_state.get_quest_stage(&"black_gull_bounty") == &"black_gull":
		_spawn_bounty_target.call_deferred()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var fighting: bool = world.is_captain_fighting()
	if dialogue_mode in TABLES and fighting:
		_break_up_table()
	if dialogue_mode == &"crew":
		# Wages fall due while he reads.
		dialogue_panel.body.text = _crew_status()
	var nearest: Node3D = null if dialogue_open or world.is_key_taken_before(self) else _stations().get(_nearest_station())
	for table: Node3D in [rumor_board, card_table, crew_board, dice_table, contract_board]:
		_set_prompt(table, not fighting and table == nearest)
	if is_instance_valid(bard):
		bard.set_interaction_available(bard == nearest)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"rumors" and key in [KEY_1, KEY_2]:
		_choose_rumor(0 if key == KEY_1 else 1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"crew" and key in [KEY_1, KEY_2, KEY_3]:
		_choose_recruit(key - KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"crew" and key in [KEY_P, KEY_4]:
		_settle_crew_arrears()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"cards" and key in [KEY_ENTER, KEY_1]:
		_play_card_round()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"cards" and key == KEY_2:
		_close_dialogue()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"dice" and key in [KEY_1, KEY_2, KEY_3]:
		_resolve_dice_round([&"call", &"raise", &"exact"][key - KEY_1])
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"pell_choice" and key in [KEY_1, KEY_2]:
		_resolve_pell(key == KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"contracts" and key == KEY_1:
		_accept_black_gull_bounty()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"contract_active" and key in [KEY_1, KEY_2, KEY_ENTER, KEY_SPACE]:
		_answer_active_posting(key == KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"contracts_rotating" and key in [KEY_1, KEY_2, KEY_3]:
		_accept_rotating_contract(key - KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"bard_choice" and key in [KEY_1, KEY_2]:
		_resolve_bard_choice(key == KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()
		get_viewport().set_input_as_handled()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _nearest_station() != &""


func try_interact() -> bool:
	if dialogue_open:
		return true
	var station := _nearest_station()
	if station == &"rumors":
		_open_rumor_myth_hook()
		dialogue_mode = &"rumors"
		_show(VoyageDialogue.line(&"tortuga_hub_rumors"), "Quince swears both are true. Pick one.")
		return true
	if station == &"cards":
		dialogue_mode = &"cards"
		_show(VoyageDialogue.line(&"tortuga_hub_cards"), "[Enter] Deal a hand")
		return true
	if station == &"crew":
		dialogue_mode = &"crew"
		_show(VoyageDialogue.render(&"tortuga_hub_crew", {"body": _crew_status()}), "Choose a recruit, or press P to settle all wage arrears.")
		return true
	if station == &"dice":
		_open_dice_round()
		return true
	if station == &"contracts":
		_open_contract_board()
		return true
	if station == &"bard":
		_open_bard()
		return true
	return false


func nearest_station_distance() -> float:
	var station := _nearest_station()
	if station == &"":
		return INF
	return world.player.global_position.distance_to(_stations()[station].global_position)


## True where someone standing among the tables gets the key: no counter, dog or closer table takes it.
func yields_to(npc: Node3D) -> bool:
	return not _at_counter() and not world.get_node("ShipsDogDirector").takes_interact() \
			and world.player.global_position.distance_to(npc.global_position) <= nearest_station_distance()


func _stations() -> Dictionary:
	return {
		&"rumors": rumor_board,
		&"cards": card_table,
		&"crew": crew_board,
		&"dice": dice_table,
		&"contracts": contract_board,
		&"bard": bard,
	}


## The stations stand outside: through the bar's wall they leave E to the keeper.
func _at_counter() -> bool:
	return world.interior_director != null and not world.interior_director.get_service_interior().is_empty()


func _nearest_station() -> StringName:
	var closest_id: StringName = &""
	if _at_counter():
		return closest_id
	var closest_distance := INF
	var stations := _stations()
	for station_id in stations:
		var node := stations[station_id] as Node3D
		if not is_instance_valid(node) or (station_id in TABLES and _near(node) and world.is_captain_fighting()):
			continue
		var distance: float = world.player.global_position.distance_to(node.global_position)
		if distance <= INTERACT_RANGE and distance < closest_distance:
			closest_id = station_id
			closest_distance = distance
	return closest_id


func is_active() -> bool:
	return dialogue_open or GameState.campaign_state.is_quest_active(&"black_gull_bounty")


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(&"black_gull_bounty"):
		&"black_gull": return "BLACK GULL, BLACK MARK — FIND MARLOW AT FORTALEZA"
		&"claim_bounty": return "BLACK GULL, BLACK MARK — CLAIM THE TORTUGA POSTING"
	return ""


func get_status_text() -> String:
	match GameState.campaign_state.get_quest_stage(&"black_gull_bounty"):
		&"black_gull":
			return "Fortaleza outer ward  •  225G"
		&"claim_bounty":
			return "Return to the Tortuga board to collect"
	return rotating_contracts.get_status_text() if is_instance_valid(rotating_contracts) else ""


static func get_card_result(player_card: int, house_card: int) -> String:
	if player_card > house_card:
		return "WIN — your card takes the hand."
	if player_card == house_card:
		return "DRAW — the stake returns."
	return "LOSS — the house takes the stake."


static func get_liars_dice_result(player_dice: Array[int], house_dice: Array[int], bid_quantity: int, bid_face: int, response: StringName) -> String:
	var matching := 0
	for die in player_dice + house_dice:
		if die == bid_face or (die == 1 and bid_face != 1):
			matching += 1
	var threshold := bid_quantity + 1 if response == &"raise" else bid_quantity
	var won := matching == threshold if response == &"exact" else (matching < threshold if response == &"call" else matching >= threshold)
	return ("WIN" if won else "LOSS") + " — %d matching dice under the cups." % matching


static func get_dealer_greeting(morality_tier: StringName) -> String:
	if morality_tier == &"dreaded":
		return VoyageDialogue.line(&"dealer_greeting").text
	if morality_tier == &"virtuous":
		return VoyageDialogue.line(&"dealer_greeting_2").text
	return VoyageDialogue.line(&"dealer_greeting_3").text


static func deal_liars_dice(rng: RandomNumberGenerator) -> Dictionary:
	var player: Array[int] = []
	var house: Array[int] = []
	for die in DICE_PER_HAND:
		player.append(rng.randi_range(1, 6))
		house.append(rng.randi_range(1, 6))
	var strong := rng.randf() < DICE_STRONG_BID_CHANCE
	var face := 2
	var held := -1
	for candidate in range(2, 7):
		var count := house.filter(func(die: int) -> bool: return die == candidate or die == 1).size()
		if held < 0 or (count > held if strong else count < held):
			face = candidate
			held = count
	return {"player": player, "house": house, "face": face, "quantity": maxi(held, DICE_BID_FLOOR)}


func _open_dice_round() -> void:
	if GameState.gold < DICE_STAKE:
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_dice_round"), "[Enter] Leave")
		return
	GameState.gold -= DICE_STAKE
	var deal := deal_liars_dice(_rng)
	_current_player_dice = deal.player
	_current_house_dice = deal.house
	_current_bid_quantity = deal.quantity
	_current_bid_face = deal.face
	dialogue_mode = &"dice"
	_show(VoyageDialogue.render(&"tortuga_hub_dice", {"values": [get_dealer_greeting(GameState.story_state.get_morality_tier()), _current_player_dice, _current_bid_quantity, _current_bid_face]}), "Call the claim, raise it by one, or name the exact count. An exact count pays %dG, the rest %dG. Your %dG are down: leaving forfeits them." % [DICE_EXACT_PAY, DICE_WIN_PAY, DICE_STAKE])


## Blades are out: the talk at a table ends, and a stake already down comes back.
func _break_up_table() -> void:
	if dialogue_mode == &"dice":
		GameState.gold += DICE_STAKE
		Events.gold_changed.emit(DICE_STAKE)
		Events.toast_requested.emit("LIAR'S DICE", "The fight breaks up the game. Your stake comes back.")
	_close_dialogue()


func _resolve_dice_round(response: StringName) -> void:
	var result := get_liars_dice_result(_current_player_dice, _current_house_dice, _current_bid_quantity, _current_bid_face, response)
	if result.begins_with("WIN"):
		var pay := DICE_EXACT_PAY if response == &"exact" else DICE_WIN_PAY
		GameState.gold += pay
		Events.gold_changed.emit(pay)
		if not bool(GameState.story_state.get_flag(&"pell_grudge_resolved", false)):
			dialogue_mode = &"pell_choice"
			_show(VoyageDialogue.render(&"tortuga_hub_pell_choice", {"values": result}), "Choose what Tortuga remembers.")
			return
	dialogue_mode = &""
	_show(VoyageDialogue.render(&"tortuga_hub_resolve_dice_round", {"values": [result, _current_house_dice]}), "[Enter] Leave the table")


func _resolve_pell(expose: bool) -> void:
	GameState.story_state.set_flag(&"pell_grudge_resolved", true)
	GameState.story_state.set_flag(&"pell_outcome", "exposed" if expose else "paid")
	var morality := 5 if expose else -5
	GameState.story_state.adjust_morality(morality, "exposed_tavern_cheat" if expose else "took_pells_cut")
	if expose:
		GameState.campaign_state.modify_reputation(&"pirates", 5)
	else:
		GameState.gold += PELL_CUT
		Events.gold_changed.emit(PELL_CUT)
	dialogue_mode = &""
	_show(VoyageDialogue.line(&"tortuga_hub_resolve_pell_yes" if expose else &"tortuga_hub_resolve_pell_no"), "[Enter] Leave")


func _open_rumor_myth_hook() -> void:
	## Seeds Initiative 7 rumors from the tavern board when present.
	var Myth = load("res://src/story/MythCatalog.gd")
	if Myth == null:
		return
	if Myth.get_stage(&"siren_cove") == &"":
		Myth.start_from_rumor(&"siren_cove")
	if Myth.get_stage(&"cursed_doubloon") == &"":
		Myth.start_from_rumor(&"cursed_doubloon")
		Myth.set_stage(&"cursed_doubloon", &"carried")
		GameState.add_item("cursed_doubloon", 1)
	if Myth.get_stage(&"ghost_lantern_echo") == &"":
		Myth.start_from_rumor(&"ghost_lantern_echo")


func _open_contract_board() -> void:
	var stage := GameState.campaign_state.get_quest_stage(&"black_gull_bounty")
	if stage == &"claim_bounty":
		quest_manager.progress_objective("black_gull_bounty", "interact", "claim_bounty")
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_contract_board"), "[Enter] Leave")
		return
	if GameState.campaign_state.is_quest_active(&"black_gull_bounty"):
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_contract_board_2"), "[Enter] Leave")
		return
	if GameState.campaign_state.is_quest_complete(&"black_gull_bounty"):
		if rotating_contracts.get_active_id() != &"":
			_open_active_posting()
			return
		var rotation := rotating_contracts.get_rotation()
		var choices: Array[String] = []
		var body_lines: Array[String] = ["Three jobs on the board, new ones after midnight:"]
		_posted.clear()
		for index in rotation.size():
			var entry: Dictionary = rotation[index]
			choices.append("%d  %s — %dG" % [index + 1, String(entry.title).to_upper(), int(entry.reward)])
			body_lines.append("• %s" % String(entry.summary))
			_posted.append(StringName(entry.id))
		dialogue_mode = &"contracts_rotating"
		_show(VoyageDialogue.render(&"tortuga_hub_contracts_rotating", {"body": "\n".join(body_lines), "choices": choices}), "Take one. Pay when the work is done.")
		return
	dialogue_mode = &"contracts"
	_show(VoyageDialogue.line(&"tortuga_hub_contracts"), "One name is inked in red.")


func _open_active_posting() -> void:
	dialogue_mode = &"contract_active"
	_show(VoyageDialogue.render(&"tortuga_hub_contract_active", {"body": rotating_contracts.get_active_text()}), "Abandoning it forfeits the pay.")


func _answer_active_posting(abandon: bool) -> void:
	if not abandon:
		_close_dialogue()
		return
	rotating_contracts.abandon()
	dialogue_mode = &""
	_show(VoyageDialogue.line(&"tortuga_hub_answer_active_posting"), "[Enter] Leave")


func _accept_black_gull_bounty() -> void:
	if quest_manager.accept_quest(BOUNTY_DATA):
		quest_manager.progress_objective("black_gull_bounty", "interact", "bounty_board")
		_spawn_bounty_target()
	_close_dialogue()


func _accept_rotating_contract(index: int) -> void:
	if index >= 0 and index < _posted.size():
		rotating_contracts.accept(_posted[index])
	_close_dialogue()


func _spawn_bounty_target() -> void:
	if is_instance_valid(bounty_target):
		return
	var island := world.islands.get("fortaleza") as Island
	var target_position := island.get_settlement_center_world() + Vector3(23.0, 0.0, 19.0)
	var local := target_position - island.global_position
	target_position.y = island.global_position.y + Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z) + 0.1
	bounty_target = BOUNTY_TARGET_SCENE.instantiate() as CutlassPirate
	bounty_target.name = "BlackGullMarlow"
	bounty_target.max_hp = 120
	StoryCharacterFactory.dress_combat_body(bounty_target, "Character_Pirate_blackbeard_01")
	world.add_child(bounty_target)
	bounty_target.global_position = target_position
	bounty_target.defeated.connect(_on_bounty_defeated)


func _on_bounty_defeated(_enemy: CutlassPirate) -> void:
	quest_manager.progress_objective("black_gull_bounty", "defeat", "black_gull")


func _open_bard() -> void:
	if not GameState.campaign_state.is_quest_complete(&"the_mourning_star"):
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_bard"), "[Enter] Leave")
		return
	var version := String(GameState.story_state.get_flag(&"tortuga_shanty_version", ""))
	if not version.is_empty():
		dialogue_mode = &""
		_show(VoyageDialogue.render(&"tortuga_hub_bard_2", {"values": version}), "[Enter] Leave")
		return
	dialogue_mode = &"bard_choice"
	_show(VoyageDialogue.line(&"tortuga_hub_bard_choice"), "Choose the story Tortuga keeps.")


func _resolve_bard_choice(tell_truth: bool) -> void:
	GameState.story_state.set_flag(&"tortuga_shanty_version", "truth" if tell_truth else "myth")
	dialogue_mode = &""
	_show(VoyageDialogue.line(&"tortuga_hub_resolve_bard_choice_yes" if tell_truth else &"tortuga_hub_resolve_bard_choice_no"), "[Enter] Leave")


func _choose_rumor(index: int) -> void:
	if index == 0:
		GameState.story_state.set_flag(&"coldwater_rumor_heard", true)
		var coldwater := world.get_node_or_null("ColdwaterCurseDirector")
		if coldwater and coldwater.has_method("begin_from_rumor"):
			coldwater.begin_from_rumor()
		_show(VoyageDialogue.render(&"tortuga_hub_choose_rumor", {"body": VoyageDialogue.line(RUMOR_HOOKS[&"coldwater_cove"]).text}), "Coldwater Cove is now marked beyond Isla Perdita.")
	else:
		var ready := GameState.campaign_state.is_treasure_complete(&"perdita_cache") and GameState.campaign_state.is_treasure_complete(&"skull_cove_relic")
		if ready and GameState.campaign_state.active_treasure_map == &"":
			var started: bool = world.treasure_director.start_map(&"mansion_sapphire")
			var note := "A new treasure map has been added to the Captain's Log." if started else ""
			_show(VoyageDialogue.render(&"tortuga_hub_choose_rumor_2", {"body": VoyageDialogue.line(RUMOR_HOOKS[&"mansion_sapphire"]).text}), note)
		else:
			_show(VoyageDialogue.render(&"tortuga_hub_choose_rumor_3", {"body": VoyageDialogue.line(RUMOR_HOOKS[&"mansion_sapphire"]).text}), "Solve Celeste's Perdita and Skull Cove charts first.")


func _play_card_round() -> void:
	if GameState.gold < 10:
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_play_card_round"), "[Enter] Leave the table")
		return
	GameState.gold -= 10
	# Saved with the voyage: a load must not deal the same winning hand again.
	var hand := int(GameState.story_state.get_flag(&"high_card_hands", 0))
	GameState.story_state.set_flag(&"high_card_hands", hand + 1)
	var player_card := 2 + ((hand * 5 + 9) % 12)
	var house_card := 2 + ((hand * 7 + 4) % 12)
	var result := get_card_result(player_card, house_card)
	if result.begins_with("WIN"):
		GameState.gold += 20
	elif result.begins_with("DRAW"):
		GameState.gold += 10
	Events.gold_changed.emit(0)
	_show(VoyageDialogue.render(&"tortuga_hub_play_card_round_2", {"values": [player_card, house_card, result]}), "[Enter] Deal another hand")


func _choose_recruit(index: int) -> void:
	var ids: Array[StringName] = [&"nell_finch", &"coop_barrett", &"nyx_marrow"]
	var recruit_id := ids[index]
	var recruitment := world.get_node_or_null("CrewRecruitmentDirector")
	if recruitment == null or not recruitment.has_method("request_recruitment"):
		_show(VoyageDialogue.line(&"tortuga_hub_choose_recruit"), "Return later.")
		return
	var response := String(recruitment.request_recruitment(recruit_id))
	dialogue_mode = &""
	_show(VoyageDialogue.live("PERSONAL MISSION — %s" % String(RECRUIT_ROSTER[recruit_id].name).to_upper(), response), "Track the mission in the Captain's Log.")


func _crew_status() -> String:
	var duty_system := world.get_node_or_null("CrewDutySystem")
	var payroll := ""
	if duty_system and duty_system.has_method("get_payroll_status_text"):
		payroll = "\n\n%s" % duty_system.get_payroll_status_text()
	return "A name on this board starts a personal mission; nobody joins for one click. Nell is a gunner, Coop a cook, and Nyx a captain whose notice appears only after the truth is settled.%s" % payroll


func _settle_crew_arrears() -> void:
	var duty_system := world.get_node_or_null("CrewDutySystem")
	if duty_system and duty_system.has_method("pay_arrears") and duty_system.pay_arrears():
		dialogue_mode = &""
		_show(VoyageDialogue.line(&"tortuga_hub_settle_crew_arrears"), "Loyalty rises across the named crew.")
	else:
		_show(VoyageDialogue.line(&"tortuga_hub_settle_crew_arrears_2"), "Earn gold and return to this board.")


func _spawn_hub_stations() -> void:
	var anchor := Vector3.ZERO
	var faction_director := world.get_node_or_null("FactionQuestDirector")
	if faction_director and is_instance_valid(faction_director.get("tavern")):
		anchor = (faction_director.get("tavern") as Node3D).global_position
	else:
		anchor = _ground_point("tortuga", Vector3(43.0, 0.0, -10.0))
	rumor_board = _spawn_board("TortugaRumorBoard", anchor + Vector3(-4.0, 0.0, 3.4), "RUMOR BOARD\n[E] READ")
	# Keep activity stations outside the Ledger's interaction radius. Sharing E
	# must select the prop the player is standing at, not a nearby quest giver.
	# The anchor is 8 cm above the ground; the tables stand on it.
	card_table = _spawn_station("TortugaHighCardTable", TABLE_SCENE, anchor + Vector3(0.0, -0.08, 7.0), "HIGH CARD\n[E] PLAY")
	crew_board = _spawn_board("TortugaCrewBoard", anchor + Vector3(9.0, 0.0, 2.0), "CREW BOARD\n[E] BROWSE")
	dice_table = _spawn_station("TortugaLiarsDiceTable", TABLE_SCENE, anchor + Vector3(5.5, -0.08, 5.5), "LIAR'S DICE\n[E] STAKE %dG" % DICE_STAKE)
	contract_board = _spawn_board("TortugaContractBoard", anchor + Vector3(-12.3, 0.0, 6.3), "CONTRACTS\n[E] BROWSE")
	bard = CharacterFactory.spawn(world, "TortugaBard", "Character_Gentleman_01", anchor + Vector3(-5.0, 0.1, 9.0), "TAVERN BARD\n[E] TALK")


## Boards stand on their own posts, so they follow the ground instead of the tavern floor.
func _spawn_board(node_name: String, position: Vector3, prompt_text: String) -> Node3D:
	var island := world.islands.get("tortuga") as Island
	if island != null and island.builder and island.builder.terrain_generator:
		position = Grounding.ground_world(island, position, -0.07)
	var board := _spawn_station(node_name, SIGN_SCENE, position, prompt_text)
	board.rotation.y = PI / 2.0  # papers toward the dock
	(board.get_node("Prompt") as Label3D).position.y = 2.7
	return board


func _spawn_station(node_name: String, scene: PackedScene, position: Vector3, prompt_text: String) -> Node3D:
	var station := scene.instantiate() as Node3D
	station.name = node_name
	world.add_child(station)
	station.global_position = position
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.8
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 30
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = prompt_text
	prompt.visible = false
	station.add_child(prompt)
	return station


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _set_prompt(node: Node3D, visible: bool) -> void:
	if is_instance_valid(node):
		(node.get_node_or_null("Prompt") as Label3D).visible = visible


func _show(entry: DialogueLine, hint: String) -> void:
	dialogue_open = true
	# A message without choices ends the question it answers.
	if entry.responses.is_empty():
		dialogue_mode = &""
	dialogue_panel.present(entry, hint)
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
	dialogue_panel.continued.connect(_close_dialogue)
	dialogue_panel.choice_selected.connect(_on_choice_selected)


func _on_choice_selected(index: int) -> void:
	if dialogue_mode == &"rumors":
		_choose_rumor(index)
	elif dialogue_mode == &"crew":
		if index == 3:
			_settle_crew_arrears()
		else:
			_choose_recruit(index)
	elif dialogue_mode == &"cards":
		if index == 0:
			_play_card_round()
		else:
			_close_dialogue()
	elif dialogue_mode == &"dice":
		_resolve_dice_round([&"call", &"raise", &"exact"][index])
	elif dialogue_mode == &"pell_choice":
		_resolve_pell(index == 0)
	elif dialogue_mode == &"contracts":
		_accept_black_gull_bounty()
	elif dialogue_mode == &"contracts_rotating":
		_accept_rotating_contract(index)
	elif dialogue_mode == &"contract_active":
		_answer_active_posting(index == 0)
	elif dialogue_mode == &"bard_choice":
		_resolve_bard_choice(index == 0)


func _ground_point(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or not island.builder or not island.builder.terrain_generator:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)
