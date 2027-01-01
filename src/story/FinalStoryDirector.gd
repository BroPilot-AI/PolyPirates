class_name FinalStoryDirector
extends Node

const MOURNING_DATA := preload("res://src/quests/data/the_mourning_star.tres")
const FINALE_DATA := preload("res://src/quests/data/captains_return.tres")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const LegendaryCatalog := preload("res://src/ship/LegendaryShipCatalog.gd")

const NYX_CHOICES: Array[StringName] = [&"truth", &"duel", &"silence"]
const IDENTITY_CHOICES: Array[StringName] = [&"rest", &"return"]
const INTERACT_RANGE := 6.0
# [E] moves the story on before the choice is made; the second stage of each pair
# lets a choice closed with Esc be opened again.
const NYX_STAGES: Array[StringName] = [&"confront_nyx", &"nyx_resolution"]
const FINALE_STAGES: Array[StringName] = [&"return_to_wreck", &"choose_identity"]
## Side quests the Mourning Star waits on, with where each one starts.
const SIDE_DEBTS := {
	&"kin_beneath_the_waves": "THE MOURNING STAR — FIRST SEE MATRIARCH ILO ON TIDEWATCH ISLE",
	&"the_smugglers_toll": "THE MOURNING STAR — FIRST SEE THE LEDGER IN TORTUGA",
}
## Mara's memory of the three big choices, in the order they were made.
const CHOICE_LINES := {
	&"oath_stance": {
		"justice": "You swore you'd find who broke that oath.",
		"guilt": "You feared you broke that oath yourself, and you kept looking.",
	},
	&"commission_resolution": {
		"commission_surrendered": "You handed the Crown back its commission.",
		"commission_burned": "You burned the King's commission.",
		"commission_shown_mara": "You put that commission in my hands when you could have hidden it.",
	},
	&"nyx_resolution": {
		"truth": "You told Nyx the truth, hard as it was.",
		"duel": "Nyx drew steel, and you answered her.",
		"silence": "You left Nyx with your silence. She won't forget it.",
	},
}
const PENNANT_NAME := "CalmWreckPennant"
const PENNANT_COLOR := Color(0.55, 0.82, 0.8)
## Below the prize banner, the bought colours and the rig's own flag.
const PENNANT_PLACE := 3

var world: WorldGame
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var mourning_star = null
var nyx_opponent: Node
var finale_mara: Node3D
var finale_wreck_position := Vector3.ZERO


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(MOURNING_DATA)
	quest_manager.register_quest(FINALE_DATA)
	_build_dialogue()
	_find_mourning_star()
	_build_finale_mara()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_find_mourning_star()
	_offer_late_quests()
	_show_pennant()
	var mourning_stage := GameState.campaign_state.get_quest_stage(&"the_mourning_star")
	if mourning_stage == &"disable_mourning_star" and is_instance_valid(mourning_star) and (mourning_star.is_disabled or mourning_star.is_captured):
		quest_manager.progress_objective("the_mourning_star", "ship_disabled", "disable_mourning_star")
	if mourning_stage in NYX_STAGES and is_instance_valid(mourning_star) and not mourning_star.is_disabled and not mourning_star.is_captured:
		mourning_star.restore_as_disabled()
	if is_instance_valid(nyx_opponent) and (world.has_left_the_duel(world.player, mourning_star) or world.has_left_the_duel(nyx_opponent, mourning_star)):
		nyx_opponent.queue_free()
		nyx_opponent = null
		world._clear_prize_captain_duel(true)
	if is_instance_valid(mourning_star):
		var captain := mourning_star.get_node_or_null("Captain") as Node3D
		if captain:
			world.set_surface_actor_visible(captain, not (is_instance_valid(nyx_opponent)
				or mourning_star.is_captured or world.prize_duel_prize == mourning_star))
	var finale_active := GameState.campaign_state.get_quest_stage(&"captains_return") in FINALE_STAGES
	if is_instance_valid(finale_mara):
		world.set_surface_actor_visible(finale_mara, finale_active)
		finale_mara.set_interaction_available(finale_active and _near(finale_mara) and not dialogue_open)
	if is_instance_valid(world.story_director.mara):
		# The finale uses a staged duplicate at the far end of the rescue dock.
		# Hide the everyday Mara so the same character never appears twice.
		world.set_surface_actor_visible(world.story_director.mara, not finale_active)


func try_interact() -> bool:
	if dialogue_open:
		return true
	var mourning_stage := GameState.campaign_state.get_quest_stage(&"the_mourning_star")
	# Aboard her as your own ship, [E] opens the choice once; after that it leaves the wheel as usual.
	var steering_her: bool = world.player_aboard and world.player_ship == mourning_star
	if mourning_stage in NYX_STAGES and is_instance_valid(mourning_star) and not (steering_her and mourning_stage == &"nyx_resolution") \
			and (_near(mourning_star) or mourning_star.can_be_captured(world.player.global_position) or world.is_at_helm_beside(mourning_star)):
		if not is_instance_valid(nyx_opponent):
			quest_manager.progress_objective("the_mourning_star", "interact", "confront_nyx")
			_open_nyx_confrontation()
		return true
	if GameState.campaign_state.get_quest_stage(&"captains_return") in FINALE_STAGES and _near(finale_mara):
		quest_manager.progress_objective("captains_return", "interact", "return_to_wreck")
		_open_identity_choice()
		return true
	return false


func is_active() -> bool:
	return GameState.campaign_state.is_quest_active(&"the_mourning_star") or GameState.campaign_state.is_quest_active(&"captains_return")


func get_objective_text() -> String:
	var mourning_stage := GameState.campaign_state.get_quest_stage(&"the_mourning_star")
	match mourning_stage:
		&"disable_mourning_star": return "THE MOURNING STAR — DISABLE NYX'S RUNNER"
		&"confront_nyx": return "THE MOURNING STAR — BOARD AND CONFRONT NYX"
		&"nyx_resolution": return "THE MOURNING STAR — SETTLE THE TRUE WRECK"
	match GameState.campaign_state.get_quest_stage(&"captains_return"):
		&"return_to_wreck": return "CAPTAIN'S RETURN — RETURN TO THE FIRST WRECK"
		&"choose_identity": return "CAPTAIN'S RETURN — CHOOSE WHO SURVIVED"
	return get_offer_objective()


func get_offer_objective() -> String:
	return SIDE_DEBTS.get(_next_side_debt(), "")


func get_guidance_target() -> Vector3:
	if is_active():
		var goal: Node3D = mourning_star if GameState.campaign_state.is_quest_active(&"the_mourning_star") else finale_mara
		return goal.global_position + Vector3.UP * 1.6 if is_instance_valid(goal) else Vector3.ZERO
	var debt := _next_side_debt()
	if debt == &"" or world == null or world.faction_quest_director == null:
		return Vector3.ZERO
	var giver: Variant = world.faction_quest_director.get("ilo" if debt == &"kin_beneath_the_waves" else "ledger")
	return (giver as Node3D).global_position + Vector3.UP * 1.6 if is_instance_valid(giver) else Vector3.ZERO


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(&"captains_return"):
		return "Mara waits where the memory story began."
	if not get_offer_objective().is_empty():
		return "Nyx's trail stays cold until this work is done."
	return "Hostile route marked • disable the hull without sinking the prize."


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"nyx_choice" and key in [KEY_1, KEY_2, KEY_3]:
		if key == KEY_1:
			_resolve_nyx(&"truth")
		elif key == KEY_2:
			_start_nyx_duel()
		elif String(GameState.story_state.get_flag(&"nyx_stance", "")) == "avoid":
			_resolve_nyx(&"silence")
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"identity" and key in [KEY_1, KEY_2]:
		_resolve_identity(&"rest" if key == KEY_1 else &"return")
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()
		get_viewport().set_input_as_handled()


func _offer_late_quests() -> void:
	if not GameState.campaign_state.is_quest_active(&"the_mourning_star") and not GameState.campaign_state.is_quest_complete(&"the_mourning_star"):
		quest_manager.accept_quest(MOURNING_DATA)
	if GameState.campaign_state.is_quest_complete(&"the_mourning_star") and not GameState.campaign_state.is_quest_active(&"captains_return") and not GameState.campaign_state.is_quest_complete(&"captains_return"):
		quest_manager.accept_quest(FINALE_DATA)


func _next_side_debt() -> StringName:
	var campaign = GameState.campaign_state
	if not campaign.is_quest_complete(&"the_ledger_of_the_lost") or campaign.is_quest_active(&"the_mourning_star") \
			or campaign.is_quest_complete(&"the_mourning_star"):
		return &""
	for quest_id: StringName in SIDE_DEBTS:
		if not campaign.is_quest_complete(quest_id) and not campaign.is_quest_active(quest_id):
			return quest_id
	return &""


func _past_choices_line() -> String:
	var lines: PackedStringArray = []
	for flag: StringName in CHOICE_LINES:
		var answers: Dictionary = CHOICE_LINES[flag]
		var answer := String(GameState.story_state.get_flag(flag, ""))
		if answers.has(answer):
			lines.append(String(answers[answer]))
	return " ".join(lines)


func _show_pennant() -> void:
	if String(GameState.story_state.get_flag(&"captain_flag_cosmetic", "")) != "calm_wreck_pennant":
		return
	var ship: Ship = world.player_ship if is_instance_valid(world.player_ship) else null
	if ship == null or ship.has_node(PENNANT_NAME):
		return
	var pennant := GarrisonLoadout.make_colored_flag(PENNANT_COLOR)
	pennant.name = PENNANT_NAME
	ship.add_child(pennant)
	ship.fly_flag(pennant, PENNANT_PLACE)


func _open_nyx_confrontation() -> void:
	var choices: Array[String] = ["1  TELL HER THE TRUTH", "2  LET HER DRAW STEEL"]
	if String(GameState.story_state.get_flag(&"nyx_stance", "")) == "avoid":
		choices.append("3  SAY NOTHING; CLAIM THE SHIP")
	dialogue_mode = &"nyx_choice"
	_show("NYX ‘GHOSTLIGHT’ MARROW", "Eight months I've told this crew you're dead, because dead was kinder than believing you cut the anchor line and left us under Navy cannon fire. Tell me I'm wrong. I am done filling your silence in myself.\n\nThe last memory returns: Voss's grapeshot broke the mooring. You went into the storm trying to reach it.", "Memory Fragment V restored. This decides Nyx's future.", choices)


func _resolve_nyx(choice: StringName) -> void:
	if choice == &"truth":
		GameState.story_state.adjust_morality(25, "told_nyx_the_true_wreck")
		GameState.story_state.set_flag(&"nyx_disposition", "devoted" if String(GameState.story_state.get_flag(&"nyx_stance", "")) == "redeem" else "wary")
	elif choice == &"silence":
		GameState.story_state.adjust_morality(-25, "left_nyx_the_truth_unsaid")
		GameState.story_state.set_flag(&"nyx_recurring_rival", true)
	GameState.story_state.set_flag(&"nyx_resolution", String(choice))
	GameState.story_state.unlock_memory(&"the_true_wreck")
	quest_manager.progress_objective("the_mourning_star", "choice", "nyx_resolution")
	_close_dialogue()
	if choice in [&"duel", &"silence"] and is_instance_valid(mourning_star):
		world._commandeer_prize_ship(mourning_star)


func _start_nyx_duel() -> void:
	if world.melee_enemy_scene == null or not is_instance_valid(mourning_star):
		return
	_close_dialogue()
	world._place_for_prize_duel(mourning_star)
	nyx_opponent = world.melee_enemy_scene.instantiate()
	nyx_opponent.name = "NyxMarrowStoryDuel"
	nyx_opponent.max_hp = 210
	nyx_opponent.attack_damage = 20
	var definition := LegendaryCatalog.get_ship(&"mourning_star")
	StoryCharacterFactory.dress_combat_body(nyx_opponent, String(definition.get("captain_character", "")))
	world.add_child(nyx_opponent)
	nyx_opponent.add_to_group("bosses")
	nyx_opponent.collision_mask = 1 | PrizeShip.DUEL_DECK_LAYER
	nyx_opponent.global_position = mourning_star.global_position - mourning_star.global_basis.x.normalized() * 1.1 \
		+ Vector3.UP * world._prize_deck_local_y(mourning_star)
	nyx_opponent.defeated.connect(_on_nyx_defeated)


func _on_nyx_defeated(_enemy: Node) -> void:
	nyx_opponent = null
	world._clear_prize_captain_duel(true)
	_resolve_nyx(&"duel")


func _open_identity_choice() -> void:
	var forced_dreaded := String(GameState.story_state.get_flag(&"nyx_resolution", "")) == "silence"
	var tier := &"dreaded" if forced_dreaded else GameState.story_state.get_morality_tier()
	var reaction := "Then be the captain that oath deserved the first time. I'll hold you to it." if tier in [&"virtuous", &"honorable"] else "I pulled a stranger from that surf. I'm not sure I know what I pulled out anymore—but I did it, and that's mine to live with too."
	dialogue_mode = &"identity"
	var past := _past_choices_line()
	if not past.is_empty():
		reaction = "%s\n\n%s" % [past, reaction]
	_show("MARA VANE", "Every piece is back. The flag, the wreck, the name. None of it gets to choose for you.\n\n%s" % reaction, "Whichever name you keep, the purse is yours, and a calm-water pennant for your mast.", ["1  CAPTAIN'S REST — KEEP THE SEA-GIVEN NAME", "2  CAPTAIN'S RETURN — TAKE UP THE OLD NAME"])


func _resolve_identity(identity: StringName) -> void:
	GameState.story_state.set_flag(&"final_identity", String(identity))
	GameState.story_state.set_flag(&"captains_log_title", "The Castaway Captain" if identity == &"rest" else "Captain Returned")
	HeatLedger.apply_public_identity(identity)
	GameState.story_state.set_flag(&"captain_flag_cosmetic", "calm_wreck_pennant")
	GameState.story_state.set_flag(&"endgame_sandbox_unlocked", true)
	quest_manager.progress_objective("captains_return", "choice", "choose_identity")
	_show("CAPTAIN'S REST" if identity == &"rest" else "CAPTAIN'S RETURN", "A name's not a debt you have to collect on. The archipelago remains open: faction wars, legendary prizes, fishing, trade and hunting.", "Your story is told. The open sea is still yours.")
	dialogue_mode = &""


func _find_mourning_star() -> void:
	if is_instance_valid(mourning_star):
		return
	for prize in world.legendary_prize_ships:
		if is_instance_valid(prize) and prize.prize_id == &"mourning_star":
			mourning_star = prize
			return


func _build_finale_mara() -> void:
	# Mara found the castaway on this dock after the offshore wreck. The old
	# implementation reused the submerged reef coordinate and merely raised Y,
	# leaving Mara standing on the ocean above surface-breaking coral.
	if is_instance_valid(world.starter_dock):
		# Stage the wreck beat at the pier head (seaward) rather than the old
		# shore-side bridge end that no longer exists.
		finale_wreck_position = world.starter_dock.global_transform * Vector3(8.5, 0.0, 0.0)
	else:
		finale_wreck_position = world.story_director.mara.global_position + Vector3(0.0, 0.0, -4.0)
	if is_instance_valid(world.story_director.mara):
		finale_mara = world.story_director.mara.duplicate() as Node3D
		finale_mara.name = "MaraVaneFinale"
		world.add_child(finale_mara)
		finale_mara.global_position = finale_wreck_position
		finale_mara.visible = false


func _near(node) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close_dialogue)
	dialogue_panel.choice_selected.connect(_on_choice_selected)


func _on_choice_selected(index: int) -> void:
	if dialogue_mode == &"nyx_choice":
		if index == 0:
			_resolve_nyx(&"truth")
		elif index == 1:
			_start_nyx_duel()
		elif String(GameState.story_state.get_flag(&"nyx_stance", "")) == "avoid":
			_resolve_nyx(&"silence")
	elif dialogue_mode == &"identity":
		_resolve_identity(&"rest" if index == 0 else &"return")


func _show(title: String, body: String, hint: String, choices: Array[String] = []) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint, choices)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
