extends SceneTree

## Desks, offers and keys that answered at the wrong moment, tried with real keys in one world.

var failures: Array[String] = []
var world: Node
var state: Node
var toasts: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("OFFERS_AND_DESKS_SMOKE: %s" % message)


func _tap(key: Key) -> void:
	await load("res://test/e2e/E2EDriver.gd").new(self).tap_key(key)


func _visit(target: Node3D) -> void:
	world.player.global_position = target.global_position + Vector3(1.0, 0.24, 0.0)
	for frame in 4:
		await physics_frame
	await _tap(KEY_E)


func _run() -> void:
	state = root.get_node("GameState")
	state.begin_new_game()
	state.gold = 600
	state.story_state.set_flag(&"opening_complete", true)
	state.campaign_state.completed_quests.assign([&"letters_of_marque", &"shipwrights_debt", &"ashes_of_the_brig", &"the_kings_seal", &"the_ledger_of_the_lost"])
	root.get_node("Events").toast_requested.connect(func(title: String, text: String) -> void: toasts.append(title + ": " + text))
	world = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for frame in 30:
		await physics_frame
	await _check_crate_before_kin()
	await _check_kane_takes_before_he_offers()
	await _check_dock_during_a_talk()
	await _check_boards_in_a_fight()
	await _check_dice_opponent_left()
	await _check_logbook_after_payday()
	await _check_quarrel_at_anchor()
	await _check_mourning_star()
	world.queue_free()
	await process_frame
	print("OFFERS_AND_DESKS_SMOKE: PASS" if failures.is_empty() else "OFFERS_AND_DESKS_SMOKE: FAIL")
	preload("res://src/audio/GameExit.gd").request(self, 0 if failures.is_empty() else 1)


## Ilo has work of his own to offer, but the crate he waits for comes first.
func _check_crate_before_kin() -> void:
	var story: Node = world.faction_quest_director
	await _visit(story.ledger)
	await _tap(KEY_ENTER)
	await _visit(story.ring_crate)
	await _tap(KEY_2)
	await _tap(KEY_ESCAPE)
	_expect(story._can_offer_kin() and story._delivery_is_undecided(), "the crate is open, undecided, and Ilo's own offer still stands")
	await _visit(story.ilo)
	_expect(story.dialogue_panel.choices.visible and story.dialogue_mode != &"ilo_offer", "Ilo asks about the open crate first (mode %s)" % story.dialogue_mode)
	await _tap(KEY_ESCAPE)
	await _visit(story.ring_crate)
	await _tap(KEY_2)
	_expect(String(state.story_state.get_flag(&"smuggler_crate_destination", "")) == "ilo", "the crate is meant for Ilo")
	await _visit(story.ilo)
	_expect(state.campaign_state.is_quest_complete(story.TOLL_ID), "Ilo takes the promised crate before he offers work (%s)" % story.dialogue_mode)
	await _tap(KEY_ENTER)
	_expect(not paused, "nothing paused the game")
	await _visit(story.ilo)
	_expect(story.dialogue_open and story._can_offer_kin(), "his own offer follows")
	await _tap(KEY_ESCAPE)


func _check_kane_takes_before_he_offers() -> void:
	var campaign: Resource = state.campaign_state
	var jobs: Node = world.long_vision_director
	var chain: Node = world.faction_chain_director
	var before: Array = campaign.completed_quests.duplicate()
	campaign.completed_quests.append_array([&"kanes_price_of_order", &"vales_salvage_judgment"])
	campaign.start_quest(&"counterfeit_scrip", &"counterfeit_choice")
	await _visit(world.faction_leader_director.kane)
	_expect(jobs.dialogue_mode == &"counterfeit_choice", "Kane takes the forger's marks first (%s)" % jobs.dialogue_mode)
	await _tap(KEY_ESCAPE)
	campaign.quest_stages.erase(&"counterfeit_scrip")
	campaign.start_quest(&"the_drowned_manifest", &"manifest_verdict")
	await _visit(world.faction_leader_director.kane)
	_expect(chain.dialogue_mode == &"manifest_verdict" and not jobs.dialogue_open, "Kane takes the manifest first (%s, %s)" % [chain.dialogue_mode, jobs.dialogue_mode])
	await _tap(KEY_ESCAPE)
	campaign.quest_stages.erase(&"the_drowned_manifest")
	campaign.completed_quests.assign(before)


func _check_dock_during_a_talk() -> void:
	var dock: Node3D = world.get_fishing_activity_for_island("tortuga")
	var hub: Node = world.tortuga_hub_director
	state.add_item("blue_tang", 1)
	world.player.global_position = dock.global_position + Vector3.UP * 0.3
	for frame in 4:
		await physics_frame
	hub._show(root.get_node("VoyageDialogue").line(&"tortuga_hub_resolve_pell_yes"), "[Enter] Leave")
	await _tap(KEY_F)
	_expect(state.has_item("blue_tang"), "F sells nothing while somebody talks")
	hub._close_dialogue()
	await _tap(KEY_F)
	_expect(not state.has_item("blue_tang"), "F sells the catch once the talk is over")


func _check_boards_in_a_fight() -> void:
	var hub: Node = world.tortuga_hub_director
	var label := hub.dice_table.get_node("Prompt") as Label3D
	_expect(label.text.contains("20G"), "the dice table names its stake before E takes it (%s)" % label.text)
	var foe := Node3D.new()
	world.add_child(foe)
	for board: Node3D in [hub.crew_board, hub.rumor_board, hub.contract_board]:
		world.checkpoint_keeper.fight_watch._foes.clear()
		await _visit(board)
		_expect(hub.dialogue_open, "%s opens in peace" % board.name)
		root.get_node("Events").player_damaged.emit(0, foe)
		for frame in 3:
			await process_frame
		_expect(not hub.dialogue_open, "%s closes when a fight starts" % board.name)
		_expect(hub._nearest_station() == &"" and not (board.get_node("Prompt") as Label3D).visible, "%s offers nothing in a fight" % board.name)
	world.checkpoint_keeper.fight_watch._foes.clear()
	await _visit(hub.dice_table)
	_expect(hub.dialogue_mode == &"dice" and hub.dialogue_panel.hint.text.contains("forfeit"), "the table says that leaving costs the stake")
	await _tap(KEY_ESCAPE)
	foe.queue_free()


func _check_dice_opponent_left() -> void:
	var dice: Node = world.deck_dice_director
	state.story_state.set_flag(&"crew_nell_finch", true)
	dice._open_round()
	_expect(dice.dialogue_panel.speaker.text.contains("NELL"), "Nell rattles the cup")
	state.story_state.set_flag(&"crew_nell_finch", false)
	state.story_state.set_flag(&"crew_nell_finch_departed", true)
	state.story_state.set_flag(&"crew_coop_barrett", true)
	var gold: int = state.gold
	dice._resolve(&"call")
	_expect(state.gold == gold, "a hand against somebody who left costs nothing")
	dice._close()
	dice._player_dice.assign([1, 2, 3, 4, 5])
	dice._open_round()
	_expect(dice.dialogue_panel.speaker.text.contains("COOP"), "the next hand is dealt with somebody aboard (%s)" % dice.dialogue_panel.speaker.text)
	dice._close()


func _check_logbook_after_payday() -> void:
	var book: Node = world.get_node("PirateLogbook")
	state.add_item("blue_tang", 2)
	book.open()
	var held: Button = book.cargo_buttons["blue_tang"]
	held.grab_focus()
	state.gold = 321
	state.remove_item("blue_tang", 1)
	for frame in 4:
		await process_frame
	_expect(book.get_page_text().contains("321"), "the open cargo page shows the gold that is left")
	_expect((book.cargo_buttons["blue_tang"] as Button).text.contains("x1"), "and the food that is left")
	_expect(root.gui_get_focus_owner() == book.cargo_buttons["blue_tang"], "and stays on the same item")
	state.remove_item("blue_tang", 1)
	for frame in 4:
		await process_frame
	_expect(not book.cargo_buttons.has("blue_tang") and root.gui_get_focus_owner() == book.tab_buttons[&"cargo"], "and goes back to the tab when the item is gone")
	book.close()


func _check_quarrel_at_anchor() -> void:
	var duties: Node = world.crew_duty_system
	state.story_state.set_flag(&"crew_nell_finch", true)
	state.story_state.set_flag(&"crew_nell_finch_departed", false)
	state.story_state.set_flag(&"crew_nyx_marrow", true)
	toasts.clear()
	for frame in 4:
		await process_frame
	_expect(toasts.filter(func(text: String) -> bool: return text.contains("QUARREL")).size() == 1, "a new quarrel is announced once (%s)" % [toasts])
	world._board_ship()
	world.player_ship.is_anchored = true
	for frame in 4:
		await physics_frame
	await _tap(KEY_E)
	_expect(not duties.dialogue_open, "E at anchor belongs to the boat (%s)" % world.last_interaction_handler)
	duties.open_management()
	_expect(duties._management_quarrel.is_visible_in_tree(), "the crew screen offers to hear the quarrel")
	duties._management_quarrel.pressed.emit()
	_expect(duties.dialogue_open and not duties.is_management_open(), "and opens it")
	await _tap(KEY_1)
	_expect(bool(state.story_state.get_flag(&"loyalty_event_guns_or_command", false)), "the captain settles it")
	duties._close_dialogue()
	state.story_state.set_flag(&"loyalty_event_stores_or_mercy", true)
	duties.open_management()
	_expect(not duties._management_quarrel.visible, "a settled quarrel leaves no button behind")
	duties.close_management()


## Nyx's fate is told in her own story. Boarding her ship never asks for it.
func _check_mourning_star() -> void:
	var star: Node3D = null
	for prize: Node3D in world.legendary_prize_ships:
		if prize.prize_id == &"mourning_star":
			star = prize
	if not world.player_aboard:
		world._board_ship()
	var ship: Node3D = world.player_ship
	ship.freeze = true
	star.freeze = true
	ship.global_position = star.global_position + star.global_basis.x.normalized() * (ship.get_hull_half_width() + star.get_hull_half_width() + 1.0)
	ship.global_rotation = star.global_rotation
	world._place_player_at_helm()
	star.take_damage(99999, world.player)
	_expect(star.can_be_captured(world.player.global_position), "the Mourning Star can be boarded")
	world.begin_prize_confrontation(star)
	_expect(not world.prize_confrontation_open and world.player_ship == star, "she is taken without the captain's menu")
	_expect(String(state.story_state.get_flag(&"prize_captain_fate_mourning_star", "")) == "", "and Nyx's fate stays open")
