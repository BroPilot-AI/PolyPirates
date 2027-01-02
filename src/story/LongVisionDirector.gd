class_name LongVisionDirector
extends Node
## Finishes remaining partial/queued long-vision side content: informant,
## counterfeit scrip, treasure maps 8–9, fish spoil run, Rooke supply, dye run,
## appraiser escort, Ashcroft loyalty, Clan rite, Ledger identity, crew mediation.

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const HARDWOOD_SCENE := preload("res://Assets/models/props/hardwood_stack.tscn")
const DYE_SCENE := preload("res://Assets/models/props/dye_crate.tscn")
const CATCH_SCENE := preload("res://Assets/models/props/catch_crate.tscn")
const CLUE_SCENE := preload("res://Assets/models/props/sealed_papers.tscn")
const INTERACT_RANGE := 5.2
## The next step for each side job stage, shown after the job's name.
const STAGE_HINTS := {
	&"informant_brief": "SPEAK TO THE LEDGER IN TORTUGA", &"informant_contact": "FIND THE TONGUE ON TORTUGA", &"informant_choice": "DECIDE THE TONGUE'S FATE ON TORTUGA",
	&"counterfeit_brief": "SPEAK TO FACTOR KANE ON MANSION ISLE", &"counterfeit_clues": "FIND THE FORGED MARKS ON PORT ROYAL", &"counterfeit_choice": "TAKE THE PROOF TO KANE ON MANSION ISLE",
	&"fish_run_accept": "SPEAK TO THE FISHMONGER ON PORT ROYAL", &"fish_run_deliver": "DELIVER THE CATCH TO THE TORTUGA STALL",
	&"rooke_supply_accept": "SPEAK TO ROOKE AT THE PORT ROYAL YARD", &"rooke_supply_crate": "FETCH THE HARDWOOD NEAR PORT ROYAL'S FOUNTAIN", &"rooke_supply_return": "TAKE THE HARDWOOD TO ROOKE ON PORT ROYAL",
	&"dye_brief": "SPEAK TO THE LEDGER IN TORTUGA", &"dye_crate": "COLLECT THE DYE CRATE AT THE TORTUGA DOCK", &"dye_choice": "DECIDE ON THE DYE CRATE IN TORTUGA",
	&"appraiser_brief": "SPEAK TO FACTOR KANE ON MANSION ISLE", &"appraiser_vale": "MEET KANE'S APPRAISER ON SKULL COVE", &"appraiser_choice": "SETTLE THE TRADE TERMS ON SKULL COVE",
	&"ashcroft_brief": "SPEAK TO COMMODORE ASHCROFT ON FORTALEZA", &"ashcroft_choice": "GIVE ASHCROFT YOUR ANSWER ON FORTALEZA",
	&"clan_rite_invite": "SPEAK TO MATRIARCH ILO ON TIDEWATCH ISLE", &"clan_rite_witness": "WITNESS THE RITE WITH ILO ON TIDEWATCH ISLE",
	&"ledger_identity_reveal": "MEET THE LEDGER IN TORTUGA",
	&"crew_mediation_start": "HEAR NELL AND COOP BESIDE YOUR SHIP", &"crew_mediation_choice": "SETTLE NELL AND COOP BESIDE YOUR SHIP",
	&"kane_debt_briefing": "SPEAK TO FACTOR KANE ON MANSION ISLE", &"port_royal_debtor": "FIND MARA ELLERY BY PORT ROYAL'S WESTERN HOUSES", &"debt_verdict": "DECIDE MARA ELLERY'S DEBT ON PORT ROYAL",
}

const QUEST_IDS: Array[StringName] = [
	&"rival_informant",
	&"counterfeit_scrip",
	&"fish_spoil_run",
	&"rooke_supply_run",
	&"ledger_dye_run",
	&"appraiser_escort",
	&"ashcroft_loyalty",
	&"clan_rite",
	&"ledger_real_identity",
	&"crew_loyalty_mediation",
	&"kanes_debt_enforcement",
]

var world: WorldGame
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _pending_choice: StringName = &""
## Side jobs share their NPC with main missions, so a declined one steps aside.
const DECLINE_COOLDOWN_MSEC := 30000
var _declined_at: Dictionary = {}

var informant: StoryNPC
var ashcroft: StoryNPC
var appraiser: StoryNPC
var fish_merchant: StoryNPC
var dye_buyer: StoryNPC
var port_debtor: StoryNPC
var counterfeit_clues: Array[Node3D] = []
var supply_crate: Node3D
var dye_crate: Node3D
var fish_crate: Node3D
var clues_found := 0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	_build_dialogue()
	_spawn_actors()
	_restore()
	_try_grant_treasure_maps()


func is_active() -> bool:
	for id in QUEST_IDS:
		if GameState.campaign_state.is_quest_active(id):
			return true
	return dialogue_open


func get_objective_text() -> String:
	for id in QUEST_IDS:
		if not GameState.campaign_state.is_quest_active(id):
			continue
		var stage := GameState.campaign_state.get_quest_stage(id)
		return "%s — %s" % [quest_manager.get_quest_data(id).title.to_upper(), _stage_hint(id, stage)]
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(&"fish_spoil_run"):
		var deadline := int(GameState.story_state.get_flag(&"fish_spoil_deadline_cycle", 0))
		var left := deadline - world.day_night.completed_cycles
		if left < 0:
			return "The catch has spoiled. Return to the fishmonger."
		return "Deliver before midnight tomorrow." if left > 0 else "Deliver before midnight tonight."
	if GameState.campaign_state.is_quest_active(&"counterfeit_scrip"):
		return "Clues %d/3  •  forged Compact scrip" % clues_found
	return "The captain's logbook holds the details."


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _ledger_answers() or can_hear_crew() or _get_callers().any(func(caller: Array) -> bool:
		return is_instance_valid(caller[0]) and caller[1] and caller[0].visible and _near(caller[0]))


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return false
	_try_grant_treasure_maps()

	# Offers / stages by NPC proximity.
	if _at_ledger():
		if _is_offered(&"rival_informant", &"informant_brief"):
			_offer(&"rival_informant", &"informant_offer", VoyageDialogue.line(&"long_vision_try_interact"))
			return true
		if _is_offered(&"ledger_dye_run", &"dye_brief"):
			_offer(&"ledger_dye_run", &"dye_offer", VoyageDialogue.line(&"long_vision_try_interact_2"))
			return true
		if _can_offer(&"ledger_real_identity") or _stage(&"ledger_real_identity") == &"ledger_identity_reveal":
			_open_identity()
			return true
	if _near(informant) and _stage(&"rival_informant") in [&"informant_contact", &"informant_choice"]:
		_open_informant_choice()
		return true
	# What Kane waits for comes before his next offer; the manifest is FactionChainDirector's.
	if _stage(&"counterfeit_scrip") == &"counterfeit_choice" and _near(_faction("kane")):
		_open_counterfeit_choice()
		return true
	if _near(_faction("kane")) and _stage(&"the_drowned_manifest") != &"manifest_verdict":
		if _is_offered(&"counterfeit_scrip", &"counterfeit_brief"):
			_offer(&"counterfeit_scrip", &"counterfeit_offer", VoyageDialogue.line(&"long_vision_try_interact_3"))
			return true
		if _is_offered(&"appraiser_escort", &"appraiser_brief"):
			_offer(&"appraiser_escort", &"appraiser_offer", VoyageDialogue.line(&"long_vision_try_interact_4"))
			return true
		if _is_offered(&"kanes_debt_enforcement", &"kane_debt_briefing"):
			_offer(&"kanes_debt_enforcement", &"debt_offer", VoyageDialogue.line(&"long_vision_try_interact_5"))
			return true
	if is_instance_valid(port_debtor) and _near(port_debtor) and _stage(&"kanes_debt_enforcement") in [&"port_royal_debtor", &"debt_verdict"]:
		quest_manager.progress_objective("kanes_debt_enforcement", "talk", "port_royal_debtor")
		_open_debt_choice()
		return true
	var clue := _nearest_clue()
	if clue:
		quest_manager.take_item(&"counterfeit_clues", counterfeit_clues, clue)
		clues_found += 1
		GameState.story_state.set_flag(&"counterfeit_clues_found", clues_found)
		quest_manager.progress_objective("counterfeit_scrip", "interact", "counterfeit_clues")
		return true
	if (_near(_faction("vale")) or _near(appraiser)) and _stage(&"appraiser_escort") in [&"appraiser_vale", &"appraiser_choice"]:
		quest_manager.progress_objective("appraiser_escort", "talk", "appraiser_vale")
		_open_appraiser_choice()
		return true
	if _near(ashcroft):
		if _is_offered(&"ashcroft_loyalty", &"ashcroft_brief"):
			_offer(&"ashcroft_loyalty", &"ashcroft_offer", VoyageDialogue.line(&"long_vision_try_interact_6"))
			return true
		if _stage(&"ashcroft_loyalty") == &"ashcroft_choice":
			_open_ashcroft_choice()
			return true
	if _near(_faction("ilo")):
		if _is_offered(&"clan_rite", &"clan_rite_invite"):
			_offer(&"clan_rite", &"rite_offer", VoyageDialogue.line(&"long_vision_try_interact_7"))
			return true
		if _stage(&"clan_rite") == &"clan_rite_witness":
			quest_manager.progress_objective("clan_rite", "talk", "clan_rite_witness")
			GameState.story_state.set_flag(&"clan_rite_witnessed", true)
			_show_message(VoyageDialogue.line(&"long_vision_try_interact_8"))
			return true
	if _stage(&"fish_spoil_run") == &"fish_run_deliver" and is_instance_valid(fish_crate) and fish_crate.visible and _near(fish_crate):
		GameState.story_state.set_flag(&"fish_crate_carried", true)
		fish_crate.visible = false
		return true
	if _near(fish_merchant):
		if _is_offered(&"fish_spoil_run", &"fish_run_accept"):
			_offer(&"fish_spoil_run", &"fish_offer", VoyageDialogue.line(&"long_vision_try_interact_9"))
			return true
	if _stage(&"fish_spoil_run") == &"fish_run_deliver" and _near(dye_buyer):
		# Reuse dye_buyer as Tortuga delivery contact for fish when needed.
		return _try_fish_deliver()
	if _stage(&"fish_spoil_run") == &"fish_run_deliver" and _near(_tortuga_fish_drop()):
		return _try_fish_deliver()
	if try_rooke_interact():
		return true
	if _stage(&"rooke_supply_run") == &"rooke_supply_crate" and _near(supply_crate):
		supply_crate.visible = false
		quest_manager.progress_objective("rooke_supply_run", "interact", "rooke_supply_crate")
		return true
	if _stage(&"ledger_dye_run") in [&"dye_crate", &"dye_choice"] and _near(dye_crate):
		quest_manager.progress_objective("ledger_dye_run", "interact", "dye_crate")
		_open_dye_choice()
		return true
	if can_hear_crew():
		if _stage(&"crew_loyalty_mediation") == &"crew_mediation_choice":
			_open_crew_choice()
		else:
			_offer(&"crew_loyalty_mediation", &"crew_offer", VoyageDialogue.line(&"long_vision_try_interact_10"))
		return true
	return false


## Rooke stands in the yard, so her supply job is heard before the shop opens.
func try_rooke_interact() -> bool:
	if dialogue_open:
		return true
	var rooke := _rooke()
	if not is_instance_valid(rooke) or not _near(rooke):
		return false
	if _is_offered(&"rooke_supply_run", &"rooke_supply_accept"):
		_offer(&"rooke_supply_run", &"rooke_offer", VoyageDialogue.line(&"long_vision_try_rooke_interact"))
		return true
	if _stage(&"rooke_supply_run") == &"rooke_supply_return":
		quest_manager.progress_objective("rooke_supply_run", "talk", "rooke_supply_return")
		GameState.story_state.set_flag(&"rooke_supply_discount", true)
		_show_message(VoyageDialogue.line(&"long_vision_try_rooke_interact_2"))
		return true
	return false


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	if dialogue_mode in [&"crew_offer", &"crew_choice"] or _stage(&"crew_loyalty_mediation") != &"":
		_check_crew()
	_fail_spoiled_fish_if_needed()
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not (event is InputEventKey):
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		if dialogue_mode.ends_with("_offer"):
			_declined_at[_pending_choice] = Time.get_ticks_msec()
		elif dialogue_mode == &"crew_choice":
			_declined_at[&"crew_loyalty_mediation"] = Time.get_ticks_msec()
		_close()
		return
	if dialogue_mode.ends_with("_offer") or dialogue_mode == &"message":
		if key in [KEY_ENTER, KEY_SPACE]:
			_accept_current_offer()
		return
	if dialogue_mode == &"informant_choice" and key in [KEY_1, KEY_2]:
		_resolve_informant(key == KEY_1)
	elif dialogue_mode == &"counterfeit_choice" and key in [KEY_1, KEY_2]:
		_resolve_counterfeit(key == KEY_1)
	elif dialogue_mode == &"appraiser_choice" and key in [KEY_1, KEY_2]:
		_resolve_appraiser(key == KEY_1)
	elif dialogue_mode == &"ashcroft_choice" and key in [KEY_1, KEY_2]:
		_resolve_ashcroft(key == KEY_1)
	elif dialogue_mode == &"dye_choice" and key in [KEY_1, KEY_2]:
		_resolve_dye(key == KEY_1)
	elif dialogue_mode == &"crew_choice" and key in [KEY_1, KEY_2]:
		_resolve_crew(key == KEY_1)
	elif dialogue_mode == &"debt_choice" and key in [KEY_1, KEY_2, KEY_3]:
		if key == KEY_1:
			_resolve_debt(&"enforce")
		elif key == KEY_2:
			_resolve_debt(&"forgive")
		else:
			_resolve_debt(&"pay")


func _accept_current_offer() -> void:
	match dialogue_mode:
		&"informant_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"rival_informant")):
				quest_manager.progress_objective("rival_informant", "talk", "informant_brief")
				if is_instance_valid(informant):
					informant.visible = true
		&"counterfeit_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"counterfeit_scrip")):
				quest_manager.progress_objective("counterfeit_scrip", "talk", "counterfeit_brief")
				for clue in counterfeit_clues:
					if is_instance_valid(clue):
						clue.visible = true
		&"dye_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"ledger_dye_run")):
				quest_manager.progress_objective("ledger_dye_run", "talk", "dye_brief")
				if is_instance_valid(dye_crate):
					dye_crate.visible = true
		&"appraiser_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"appraiser_escort")):
				quest_manager.progress_objective("appraiser_escort", "talk", "appraiser_brief")
				if is_instance_valid(appraiser):
					appraiser.visible = true
		&"ashcroft_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"ashcroft_loyalty")):
				quest_manager.progress_objective("ashcroft_loyalty", "talk", "ashcroft_brief")
				_close()
				_open_ashcroft_choice()
				return
		&"rite_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"clan_rite")):
				quest_manager.progress_objective("clan_rite", "talk", "clan_rite_invite")
		&"fish_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"fish_spoil_run")):
				quest_manager.progress_objective("fish_spoil_run", "talk", "fish_run_accept")
				GameState.story_state.set_flag(&"fish_spoil_deadline_cycle", world.day_night.completed_cycles + 1)
				if is_instance_valid(fish_crate):
					fish_crate.visible = true
		&"rooke_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"rooke_supply_run")):
				quest_manager.progress_objective("rooke_supply_run", "talk", "rooke_supply_accept")
				if is_instance_valid(supply_crate):
					supply_crate.visible = true
		&"crew_offer":
			if not _check_crew():
				return
			if _stage(&"crew_loyalty_mediation") == &"crew_mediation_start" or quest_manager.accept_quest(quest_manager.get_quest_data(&"crew_loyalty_mediation")):
				quest_manager.progress_objective("crew_loyalty_mediation", "talk", "crew_mediation_start")
				_close()
				_open_crew_choice()
				return
		&"debt_offer":
			if quest_manager.accept_quest(quest_manager.get_quest_data(&"kanes_debt_enforcement")):
				quest_manager.progress_objective("kanes_debt_enforcement", "talk", "kane_debt_briefing")
				if is_instance_valid(port_debtor):
					port_debtor.visible = true
		&"message":
			pass
	_close()


func _offer(quest_id: StringName, mode: StringName, entry: DialogueLine) -> void:
	_pending_choice = quest_id
	dialogue_mode = mode
	_show(entry, "[Enter] Accept    [Esc] Not now")


func _open_informant_choice() -> void:
	quest_manager.progress_objective("rival_informant", "talk", "informant_contact")
	dialogue_mode = &"informant_choice"
	_show(VoyageDialogue.line(&"long_vision_informant_choice"), "")


func _resolve_informant(expose: bool) -> void:
	if expose:
		_rep(&"navy", 20)
		_rep(&"smugglers", -10)
		_morality(5, "exposed_informant")
		GameState.gold += 120
		Events.gold_changed.emit(120)
		GameState.story_state.set_flag(&"informant_outcome", "exposed")
	else:
		_rep(&"smugglers", 10)
		_rep(&"navy", -5)
		GameState.story_state.set_flag(&"informant_favor_owed", true)
		GameState.story_state.set_flag(&"informant_outcome", "warned")
		GameState.gold += 40
		Events.gold_changed.emit(40)
	quest_manager.progress_objective("rival_informant", "choice", "informant_choice")
	if is_instance_valid(informant):
		informant.visible = false
	_show_message(VoyageDialogue.line(&"long_vision_resolve_informant"))


func _open_counterfeit_choice() -> void:
	dialogue_mode = &"counterfeit_choice"
	_show(VoyageDialogue.line(&"long_vision_counterfeit_choice"), "")


func _resolve_counterfeit(expose: bool) -> void:
	if expose:
		_morality(10, "exposed_forger")
		_rep(&"merchants", 15)
		GameState.gold += 200
		Events.gold_changed.emit(200)
	else:
		_morality(-10, "bought_forger_silence")
		_rep(&"merchants", 5)
		_rep(&"smugglers", 10)
		GameState.gold += 400
		Events.gold_changed.emit(400)
	quest_manager.progress_objective("counterfeit_scrip", "choice", "counterfeit_choice")
	_show_message(VoyageDialogue.line(&"long_vision_resolve_counterfeit"))


func _open_appraiser_choice() -> void:
	dialogue_mode = &"appraiser_choice"
	_show(VoyageDialogue.line(&"long_vision_appraiser_choice"), "")


func _resolve_appraiser(back_vale: bool) -> void:
	if back_vale:
		_rep(&"pirates", 10)
		_rep(&"merchants", 5)
	else:
		_rep(&"merchants", 10)
		_rep(&"pirates", 5)
	_morality(5, "brokered_frosty_trade")
	quest_manager.progress_objective("appraiser_escort", "choice", "appraiser_choice")
	if is_instance_valid(appraiser):
		appraiser.visible = false
	_show_message(VoyageDialogue.line(&"long_vision_resolve_appraiser"))


func _open_ashcroft_choice() -> void:
	dialogue_mode = &"ashcroft_choice"
	_show(VoyageDialogue.line(&"long_vision_ashcroft_choice"), "")


func _resolve_ashcroft(obey: bool) -> void:
	if obey:
		_morality(-20, "ashcroft_hanging_order")
		_rep(&"navy", 25)
		_rep(&"pirates", -20)
		GameState.campaign_state.add_navy_heat(-10)
		GameState.story_state.set_flag(&"ashcroft_dreaded_path", true)
	else:
		_morality(15, "refused_ashcroft")
		_rep(&"navy", -10)
		_rep(&"pirates", 10)
		GameState.story_state.set_flag(&"ashcroft_refused", true)
	quest_manager.progress_objective("ashcroft_loyalty", "choice", "ashcroft_choice")
	_show_message(VoyageDialogue.line(&"long_vision_resolve_ashcroft"))


func _open_dye_choice() -> void:
	dialogue_mode = &"dye_choice"
	_show(VoyageDialogue.line(&"long_vision_dye_choice"), "")


func _resolve_dye(deliver_blind: bool) -> void:
	dye_crate.visible = false
	if deliver_blind:
		_rep(&"smugglers", 25)
		_morality(-5, "dye_run_blind")
		GameState.gold += 180
		Events.gold_changed.emit(180)
		GameState.campaign_state.add_navy_heat(8)
	else:
		_morality(10, "dye_run_refused")
		_rep(&"smugglers", -5)
		GameState.gold += 40
		Events.gold_changed.emit(40)
	quest_manager.progress_objective("ledger_dye_run", "choice", "dye_choice")
	_show_message(VoyageDialogue.line(&"long_vision_resolve_dye"))


func _both_officers() -> bool:
	return bool(GameState.story_state.get_flag(&"crew_nell_finch", false)) and bool(GameState.story_state.get_flag(&"crew_coop_barrett", false))


func _check_crew() -> bool:
	if _both_officers():
		return true
	if dialogue_mode in [&"crew_offer", &"crew_choice"]:
		_close()
	quest_manager.fail_quest("crew_loyalty_mediation")
	return false


func can_hear_crew() -> bool:
	if world.player_aboard or not _near(_crew_station()) or not _both_officers() or _recently_declined(&"crew_loyalty_mediation"):
		return false
	return _can_offer(&"crew_loyalty_mediation") or _stage(&"crew_loyalty_mediation") in [&"crew_mediation_start", &"crew_mediation_choice"]


func _open_crew_choice() -> void:
	dialogue_mode = &"crew_choice"
	_show(VoyageDialogue.line(&"long_vision_crew_choice"), "")


func _resolve_crew(back_nell: bool) -> void:
	if not _check_crew() or dialogue_mode != &"crew_choice" or _stage(&"crew_loyalty_mediation") != &"crew_mediation_choice":
		return
	if back_nell:
		world.crew_duty_system._adjust_loyalty(&"nell_finch", 12)
		world.crew_duty_system._adjust_loyalty(&"coop_barrett", -8)
		_rep(&"navy", 5)
	else:
		world.crew_duty_system._adjust_loyalty(&"coop_barrett", 12)
		world.crew_duty_system._adjust_loyalty(&"nell_finch", -8)
		_morality(8, "crew_mercy")
	quest_manager.progress_objective("crew_loyalty_mediation", "choice", "crew_mediation_choice")
	_show_message(VoyageDialogue.line(&"long_vision_resolve_crew"))


func _open_debt_choice() -> void:
	dialogue_mode = &"debt_choice"
	_show(VoyageDialogue.line(&"long_vision_debt_choice"), "Legal and good are not the same flag.")


func _resolve_debt(choice: StringName) -> void:
	match choice:
		&"enforce":
			_morality(-15, "kane_debt_enforced")
			_rep(&"merchants", 20)
			GameState.gold += 180
			Events.gold_changed.emit(180)
			GameState.story_state.set_flag(&"kane_debt_outcome", "enforced")
		&"forgive":
			_morality(15, "kane_debt_forgiven")
			_rep(&"merchants", -15)
			_rep(&"islanders", 5)
			GameState.story_state.set_flag(&"kane_debt_outcome", "forgiven")
		&"pay":
			if GameState.gold < 100:
				_show_message(VoyageDialogue.line(&"long_vision_resolve_debt"))
				return
			GameState.gold -= 100
			Events.gold_changed.emit(-100)
			_morality(10, "kane_debt_paid")
			_rep(&"merchants", 5)
			GameState.story_state.set_flag(&"kane_debt_outcome", "paid")
	quest_manager.progress_objective("kanes_debt_enforcement", "choice", "debt_verdict")
	if is_instance_valid(port_debtor):
		port_debtor.visible = false
	var closer := {
		&"enforce": "Mara's berth is sealed. Kane's books balance. Your name is harder in the ports that remember kindness.",
		&"forgive": "Kane will not thank you. Mara will. The Compact marks the debt as your political cost.",
		&"pay": "You buy both ledgers quiet for a hundred gold. Kane accepts the coin without comment.",
	}
	_show_message(VoyageDialogue.render(&"long_vision_resolve_debt_2", {"body": String(closer.get(choice, "The debt is closed."))}))


func _open_identity() -> void:
	if not GameState.campaign_state.is_quest_complete(&"ledger_real_identity"):
		quest_manager.accept_quest(quest_manager.get_quest_data(&"ledger_real_identity"))
	quest_manager.progress_objective("ledger_real_identity", "talk", "ledger_identity_reveal")
	GameState.story_state.set_flag(&"ledger_true_name", "Mira Halden")
	_show_message(VoyageDialogue.line(&"long_vision_identity"))


func _try_fish_deliver() -> bool:
	if not bool(GameState.story_state.get_flag(&"fish_crate_carried", false)):
		return false
	GameState.story_state.set_flag(&"fish_crate_carried", false)
	var deadline := int(GameState.story_state.get_flag(&"fish_spoil_deadline_cycle", 0))
	if world.day_night.completed_cycles > deadline:
		quest_manager.fail_quest("fish_spoil_run")
		_show_message(VoyageDialogue.line(&"long_vision_try_fish_deliver"))
		return true
	quest_manager.progress_objective("fish_spoil_run", "interact", "fish_run_deliver")
	if is_instance_valid(fish_crate):
		fish_crate.visible = false
	_show_message(VoyageDialogue.line(&"long_vision_try_fish_deliver_2"))
	return true


func _fail_spoiled_fish_if_needed() -> void:
	if not GameState.campaign_state.is_quest_active(&"fish_spoil_run"):
		return
	var deadline := int(GameState.story_state.get_flag(&"fish_spoil_deadline_cycle", 0))
	if world.day_night.completed_cycles > deadline:
		GameState.story_state.set_flag(&"fish_crate_carried", false)
		quest_manager.fail_quest("fish_spoil_run")
		if is_instance_valid(fish_crate):
			fish_crate.visible = false
		Events.toast_requested.emit("CATCH SPOILED", "The fishmonger pays nothing. Ask for another crate.")


func _try_grant_treasure_maps() -> void:
	var treasure = world.get_node_or_null("TreasureDirector")
	if treasure == null:
		return
	if GameState.campaign_state.is_quest_complete(&"clean_hands_dirty_books") \
			and not GameState.campaign_state.is_treasure_complete(&"fortaleza_ledger_stone") \
			and GameState.campaign_state.active_treasure_map == &"" \
			and not bool(GameState.story_state.get_flag(&"offered_ledger_stone_map", false)):
		if treasure.start_map(&"fortaleza_ledger_stone"):
			GameState.story_state.set_flag(&"offered_ledger_stone_map", true)
	if GameState.campaign_state.is_quest_complete(&"reef_rights_mediation") \
			and not GameState.campaign_state.is_treasure_complete(&"tidewatch_old_debt") \
			and GameState.campaign_state.active_treasure_map == &"" \
			and not bool(GameState.story_state.get_flag(&"offered_tidewatch_debt_map", false)):
		if treasure.start_map(&"tidewatch_old_debt"):
			GameState.story_state.set_flag(&"offered_tidewatch_debt_map", true)


func _recently_declined(quest_id: StringName) -> bool:
	return _declined_at.has(quest_id) and Time.get_ticks_msec() - int(_declined_at[quest_id]) < DECLINE_COOLDOWN_MSEC


func _is_offered(quest_id: StringName, brief: StringName) -> bool:
	return not _recently_declined(quest_id) and (_can_offer(quest_id) or _stage(quest_id) == brief)


## The Ledger stands among the tavern's tables: whichever the player is closer to gets the key.
func _at_ledger() -> bool:
	var ledger := _faction("ledger")
	return _near(ledger) and world.tortuga_hub_director.yields_to(ledger)


func _ledger_answers() -> bool:
	return _at_ledger() and (_is_offered(&"rival_informant", &"informant_brief") or _is_offered(&"ledger_dye_run", &"dye_brief") \
			or _can_offer(&"ledger_real_identity") or _stage(&"ledger_real_identity") == &"ledger_identity_reveal")


func _can_offer(quest_id: StringName) -> bool:
	if GameState.campaign_state.is_quest_active(quest_id) or GameState.campaign_state.is_quest_complete(quest_id):
		return false
	match quest_id:
		&"rival_informant", &"ledger_dye_run":
			return GameState.campaign_state.is_quest_complete(&"the_smugglers_toll")
		&"counterfeit_scrip":
			return GameState.campaign_state.is_quest_complete(&"kanes_price_of_order")
		&"appraiser_escort":
			return GameState.campaign_state.is_quest_complete(&"kanes_price_of_order") \
				and GameState.campaign_state.is_quest_complete(&"vales_salvage_judgment")
		&"ashcroft_loyalty":
			return GameState.campaign_state.is_quest_complete(&"clean_hands_dirty_books")
		&"clan_rite":
			return GameState.campaign_state.is_quest_complete(&"reef_rights_mediation") \
				and bool(GameState.story_state.get_flag(&"tidewatch_clan_rite_access", false))
		&"ledger_real_identity":
			return GameState.campaign_state.is_quest_complete(&"the_smugglers_toll") \
				and GameState.campaign_state.is_quest_complete(&"ledger_medicine_echo") \
				and String(GameState.story_state.get_flag(&"medicine_echo_outcome", "")) == "dockworkers"
		&"fish_spoil_run":
			return GameState.campaign_state.is_lesson_done(&"fishing") or GameState.campaign_state.is_quest_complete(&"shipwrights_debt")
		&"rooke_supply_run":
			return bool(GameState.campaign_state.shipyard_unlocked) or GameState.campaign_state.is_quest_complete(&"shipwrights_debt")
		&"crew_loyalty_mediation":
			return _both_officers()
		&"kanes_debt_enforcement":
			return GameState.campaign_state.is_quest_complete(&"the_drowned_manifest")
	return false


func _stage(quest_id: StringName) -> StringName:
	return GameState.campaign_state.get_quest_stage(quest_id)


func _stage_hint(quest_id: StringName, stage: StringName) -> String:
	return STAGE_HINTS.get(stage, "")


func _spawn_actors() -> void:
	informant = CharacterFactory.spawn(world, "RivalInformant", "Character_Pirate_Seaman_01", _ground("tortuga", Vector3(10.0, 0.0, -8.0)), "THE TONGUE\n[E] CONFRONT")
	if is_instance_valid(informant):
		informant.visible = false
	ashcroft = CharacterFactory.spawn(world, "CommodoreAshcroft", "Character_English_Captain_01", _ground("fortaleza", Vector3(6.0, 0.0, 8.0)), "COMMODORE ASHCROFT\n[E] TALK")
	appraiser = CharacterFactory.spawn(world, "CompactAppraiser", "Character_Gentleman_01", _ground("skull_cove", Vector3(4.0, 0.0, 4.0)), "COMPACT APPRAISER\n[E] NEGOTIATE")
	if is_instance_valid(appraiser):
		appraiser.visible = false
	fish_merchant = CharacterFactory.spawn(world, "PortFishmonger", "Character_Pirate_First_Mate_01", _ground("port_royal", Vector3(14.0, 0.0, 8.0)), "FISHMONGER\n[E] WORK")
	dye_buyer = CharacterFactory.spawn(world, "TortugaFishDrop", "Character_Female_Wench_01", _ground("tortuga", Vector3(6.0, 0.0, 6.0)), "TORTUGA STALL\n[E] DELIVER")
	port_debtor = CharacterFactory.spawn(world, "MaraElleryDebtor", "Character_Female_Wench_01", _ground("port_royal", Vector3(22.0, 0.0, -6.0)), "MARA ELLERY\n[E] DEBT")
	if is_instance_valid(port_debtor):
		port_debtor.visible = false
	for index in 3:
		var clue := CLUE_SCENE.instantiate() as Node3D
		clue.name = "CounterfeitClue%02d" % (index + 1)
		world.add_child(clue)
		clue.global_position = _ground("port_royal", Vector3(8.0 + index * 3.0, 0.0, -4.0 - index))
		clue.visible = false
		_prompt(clue, "FORGED MARK\n[E] COLLECT", Vector3.UP * 1.5)
		counterfeit_clues.append(clue)
	supply_crate = HARDWOOD_SCENE.instantiate() as Node3D
	supply_crate.name = "RookeSupplyCrate"
	world.add_child(supply_crate)
	supply_crate.global_position = _ground("port_royal", Vector3(40.0, 0.0, -2.0))
	supply_crate.visible = false
	_prompt(supply_crate, "HARDWOOD CRATE\n[E] TAKE", Vector3.UP * 1.6)
	dye_crate = DYE_SCENE.instantiate() as Node3D
	dye_crate.name = "LedgerDyeCrate"
	world.add_child(dye_crate)
	var fishing: Node3D = world.get_fishing_activity_for_island("tortuga") if world.has_method("get_fishing_activity_for_island") else null
	dye_crate.global_position = fishing.global_position + Vector3(-2.8, 0.01, 2.0) if is_instance_valid(fishing) else _ground("tortuga", Vector3(48.0, 0.0, 8.0))
	dye_crate.visible = false
	_prompt(dye_crate, "DYE CRATE\n[E] COLLECT", Vector3.UP * 1.6)
	fish_crate = CATCH_SCENE.instantiate() as Node3D
	fish_crate.name = "PerishableFishCrate"
	world.add_child(fish_crate)
	fish_crate.global_position = _ground("port_royal", Vector3(16.0, 0.0, 10.0))
	fish_crate.visible = false
	_prompt(fish_crate, "PERISHABLE CATCH\n[E] CARRY", Vector3.UP * 1.5)


func _restore() -> void:
	_check_crew()
	clues_found = int(GameState.story_state.get_flag(&"counterfeit_clues_found", 0))
	if _stage(&"rival_informant") in [&"informant_contact", &"informant_choice"] and is_instance_valid(informant):
		informant.visible = true
	if _stage(&"counterfeit_scrip") == &"counterfeit_clues":
		for clue in counterfeit_clues:
			if is_instance_valid(clue):
				clue.visible = true
		quest_manager.restore_taken_items(&"counterfeit_scrip", &"counterfeit_clues", counterfeit_clues)
	if _stage(&"rooke_supply_run") == &"rooke_supply_crate" and is_instance_valid(supply_crate):
		supply_crate.visible = true
	if _stage(&"ledger_dye_run") in [&"dye_crate", &"dye_choice"] and is_instance_valid(dye_crate):
		dye_crate.visible = true
	if _stage(&"fish_spoil_run") == &"fish_run_deliver" and is_instance_valid(fish_crate):
		fish_crate.visible = not bool(GameState.story_state.get_flag(&"fish_crate_carried", false))
	if _stage(&"appraiser_escort") in [&"appraiser_vale", &"appraiser_choice"] and is_instance_valid(appraiser):
		appraiser.visible = true
	if _stage(&"kanes_debt_enforcement") in [&"port_royal_debtor", &"debt_verdict"] and is_instance_valid(port_debtor):
		port_debtor.visible = true


func _nearest_clue() -> Node3D:
	if _stage(&"counterfeit_scrip") != &"counterfeit_clues":
		return null
	var nearest: Node3D
	var distance := INTERACT_RANGE
	for clue in counterfeit_clues:
		if is_instance_valid(clue) and clue.visible:
			var gap := world.player.global_position.distance_to(clue.global_position)
			if gap <= distance:
				nearest = clue
				distance = gap
	return nearest


## His own people and crates, each with whether it waits for E now.
func _get_callers() -> Array:
	var callers := [
		[informant, _stage(&"rival_informant") in [&"informant_contact", &"informant_choice"]],
		[ashcroft, _is_offered(&"ashcroft_loyalty", &"ashcroft_brief") or _stage(&"ashcroft_loyalty") == &"ashcroft_choice"],
		[appraiser, _stage(&"appraiser_escort") in [&"appraiser_vale", &"appraiser_choice"]],
		[fish_merchant, _is_offered(&"fish_spoil_run", &"fish_run_accept")],
		[dye_buyer, _stage(&"fish_spoil_run") == &"fish_run_deliver" and bool(GameState.story_state.get_flag(&"fish_crate_carried", false))],
		[port_debtor, _stage(&"kanes_debt_enforcement") in [&"port_royal_debtor", &"debt_verdict"]],
		[supply_crate, _stage(&"rooke_supply_run") == &"rooke_supply_crate"],
		[dye_crate, _stage(&"ledger_dye_run") in [&"dye_crate", &"dye_choice"]],
		[fish_crate, _stage(&"fish_spoil_run") == &"fish_run_deliver"]]
	var nearest := _nearest_clue()
	for clue in counterfeit_clues:
		callers.append([clue, clue == nearest])
	return callers


func _update_prompts() -> void:
	var available: bool = not world.is_key_taken_before(self)
	for caller: Array in _get_callers():
		_set_npc(caller[0], available and caller[1])
		_set_prompt(caller[0], available and caller[1])
	if _ledger_answers():
		_set_npc(_faction("ledger"), true)


func _set_npc(npc: Node3D, available: bool) -> void:
	if is_instance_valid(npc) and npc.has_method("set_interaction_available"):
		npc.set_interaction_available(available and _near(npc) and not dialogue_open and npc.visible)


func _set_prompt(node: Node3D, available: bool) -> void:
	if not is_instance_valid(node) or node.has_method("set_interaction_available"):
		return
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and _near(node) and not dialogue_open and node.visible


func _faction(key: String) -> Node3D:
	if key in ["kane", "vale", "voss"]:
		var leaders = world.get_node_or_null("FactionLeaderDirector")
		if leaders != null and leaders.get(key) != null:
			return leaders.get(key) as Node3D
	var faction = world.get_node_or_null("FactionQuestDirector")
	if faction != null and faction.get(key) != null:
		return faction.get(key) as Node3D
	return null


func _rooke() -> Node3D:
	var campaign = world.get_node_or_null("CampaignDirector")
	if campaign and campaign.get("shipyard") != null:
		var yard = campaign.shipyard
		return yard.get_node_or_null("YardVisuals/MasterShipwrightElizaRooke") as Node3D
	return world.get_node_or_null("ElizaRooke") as Node3D


func _crew_station() -> Node3D:
	return world.player_ship as Node3D if is_instance_valid(world.player_ship) else null


func _tortuga_fish_drop() -> Node3D:
	return dye_buyer


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or island.builder == null:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.02, local.z)


func _prompt(parent: Node3D, text: String, pos: Vector3) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = pos
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 30
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _morality(amount: int, reason: String) -> void:
	GameState.story_state.adjust_morality(amount, reason)
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), reason)


func _rep(faction: StringName, amount: int) -> void:
	var value := GameState.campaign_state.modify_reputation(faction, amount)
	Events.reputation_changed.emit(String(faction), value)


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "LongVisionDialogue"
	add_child(dialogue_panel)


func _show(entry: DialogueLine, hint: String) -> void:
	dialogue_open = true
	dialogue_panel.present(entry, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_message(entry: DialogueLine) -> void:
	dialogue_mode = &"message"
	_show(entry, "[Enter] Close")


func _close() -> void:
	dialogue_open = false
	dialogue_mode = &""
	_pending_choice = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
