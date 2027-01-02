class_name ResidentQuestDirector
extends Node

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const PROPS := "res://Assets/models/props/"
const INTERACT_RANGE := 4.0

const RESIDENT_QUESTS: Dictionary = {
	&"port_royal": {"resident": "Dockhand Sallie Vurn", "quest_id": &"sallies_dock_remembers", "target": &"sallie_medicine", "scene": PROPS + "medicine_parcel.tscn", "offset": Vector3(13, 0, 7)},
	&"tortuga": {"resident": "Retired Privateer Hobb", "quest_id": &"hobbs_last_pardon", "target": &"hobb_pardon", "scene": PROPS + "sealed_papers.tscn", "offset": Vector3(-12, 0, 9)},
	&"skull_cove": {"resident": "Quince Crooked-Chart", "quest_id": &"quinces_straight_favor", "target": &"quince_rigging", "scene": PROPS + "rigging_crate.tscn", "offset": Vector3(20, 0, -6)},
	&"fortaleza": {"resident": "Prisoner Tom Coates", "quest_id": &"the_open_cage", "target": &"coates_cell_key", "scene": PROPS + "cell_key.tscn", "offset": Vector3(-9, 0, -9)},
	&"isla_perdita": {"resident": "Sister Perpetua", "quest_id": &"the_lost_reliquary", "target": &"perpetua_reliquary", "scene": PROPS + "perpetua_reliquary.tscn", "offset": Vector3(-12, 0, 2.5)},
	&"mansion_isle": {"resident": "Julian Kane", "quest_id": &"a_bad_loan", "target": &"julian_accounts", "scene": PROPS + "ledger_desk.tscn", "offset": Vector3(10, 0, -9)},
	&"cannibal_cay": {"resident": "Storykeeper Tem", "quest_id": &"the_name_they_gave_us", "target": &"tem_colonial_chart", "scene": PROPS + "sea_chart.tscn", "offset": Vector3(-12, 0, 10.5)},
}

## Second personal quests unlocked after the island's first resident quest completes.
const GRADUATION_QUESTS: Dictionary = {
	&"port_royal": {"resident": "Dockhand Sallie Vurn", "quest_id": &"sallies_second_watch", "target": &"sallie_shift_lantern", "scene": PROPS + "shift_lantern.tscn", "offset": Vector3(18, 0, 11), "prefix": "sallie_watch", "required": &"sallies_dock_remembers"},
	&"tortuga": {"resident": "Retired Privateer Hobb", "quest_id": &"hobbs_old_colors", "target": &"hobb_privateer_colors", "scene": PROPS + "privateer_colors.tscn", "offset": Vector3(-16.5, 0, 13), "prefix": "hobb_colors", "required": &"hobbs_last_pardon"},
	&"skull_cove": {"resident": "Quince Crooked-Chart", "quest_id": &"quinces_honest_chart", "target": &"quince_true_soundings", "scene": PROPS + "sea_chart.tscn", "offset": Vector3(16, 0, -12), "prefix": "quince_chart", "required": &"quinces_straight_favor"},
	&"fortaleza": {"resident": "Prisoner Tom Coates", "quest_id": &"coates_second_chance", "target": &"coates_work_ticket", "scene": PROPS + "sealed_papers.tscn", "offset": Vector3(-12, 0, -12), "prefix": "coates_chance", "required": &"the_open_cage"},
	&"isla_perdita": {"resident": "Sister Perpetua", "quest_id": &"perpetuas_vigil", "target": &"perpetua_votive_oil", "scene": PROPS + "votive_oil.tscn", "offset": Vector3(-15, 0, 7), "prefix": "perpetua_vigil", "required": &"the_lost_reliquary"},
	&"mansion_isle": {"resident": "Julian Kane", "quest_id": &"julians_second_note", "target": &"julian_hidden_note", "scene": PROPS + "sealed_papers.tscn", "offset": Vector3(13, 0, -12), "prefix": "julian_note", "required": &"a_bad_loan"},
	&"cannibal_cay": {"resident": "Storykeeper Tem", "quest_id": &"tems_true_name", "target": &"tem_shell_token", "scene": PROPS + "shell_token.tscn", "offset": Vector3(-14, 0, 11), "prefix": "tem_name", "required": &"the_name_they_gave_us"},
}

const OUTCOMES: Dictionary = {
	&"sallie_return": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 10, "islanders": 0, "gold": 80},
	&"sallie_sell": {"morality": -5, "pirates": 0, "navy": 0, "merchants": -5, "islanders": 0, "gold": 180},
	&"hobb_return": {"morality": 0, "pirates": 10, "navy": 0, "merchants": 0, "islanders": 0, "gold": 100},
	&"hobb_post": {"morality": 5, "pirates": 0, "navy": 5, "merchants": 0, "islanders": 0, "gold": 50},
	&"quince_repair": {"morality": 0, "pirates": 5, "navy": 0, "merchants": 0, "islanders": 0, "gold": 75},
	&"quince_cosmetic": {"morality": 0, "pirates": 5, "navy": 0, "merchants": 0, "islanders": 0, "gold": 0},
	&"coates_free": {"morality": -5, "pirates": 15, "navy": -10, "merchants": 0, "islanders": 0, "gold": 0},
	&"coates_leave": {"morality": 0, "pirates": 0, "navy": 5, "merchants": 0, "islanders": 0, "gold": 100},
	&"reliquary_return": {"morality": 10, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 0, "gold": 150},
	&"reliquary_fence": {"morality": -10, "pirates": 0, "navy": 0, "merchants": 0, "islanders": -5, "gold": 350},
	&"julian_lend": {"morality": -5, "pirates": 0, "navy": 0, "merchants": -5, "islanders": 0, "gold": -100},
	&"julian_refuse": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 5, "islanders": 0, "gold": 0},
	&"tem_restore": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 15, "gold": 0},
	&"tem_archive": {"morality": 0, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 5, "gold": 125},
	&"sallie_watch_cover": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 5, "islanders": 0, "gold": 60},
	&"sallie_watch_sell": {"morality": -5, "pirates": 0, "navy": 0, "merchants": -5, "islanders": 0, "gold": 140},
	&"hobb_colors_keep": {"morality": 0, "pirates": 10, "navy": 0, "merchants": 0, "islanders": 0, "gold": 80},
	&"hobb_colors_sell": {"morality": -5, "pirates": 0, "navy": 5, "merchants": 5, "islanders": 0, "gold": 160},
	&"quince_chart_share": {"morality": 5, "pirates": 10, "navy": 0, "merchants": 0, "islanders": 0, "gold": 70},
	&"quince_chart_hide": {"morality": -5, "pirates": 5, "navy": 0, "merchants": 0, "islanders": 0, "gold": 150},
	&"coates_honest": {"morality": 10, "pirates": 5, "navy": 0, "merchants": 0, "islanders": 0, "gold": 50},
	&"coates_forge": {"morality": -10, "pirates": 10, "navy": -5, "merchants": 0, "islanders": 0, "gold": 120},
	&"vigil_light": {"morality": 8, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 5, "gold": 40},
	&"vigil_keep": {"morality": -5, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 0, "gold": 110},
	&"julian_burn": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 5, "islanders": 0, "gold": 0},
	&"julian_sell": {"morality": -10, "pirates": 0, "navy": 0, "merchants": -10, "islanders": 0, "gold": 200},
	&"tem_teach": {"morality": 5, "pirates": 0, "navy": 0, "merchants": 0, "islanders": 15, "gold": 0},
	&"tem_trade": {"morality": 0, "pirates": 0, "navy": 0, "merchants": 5, "islanders": 5, "gold": 100},
}

const AFTERMATH: Dictionary = {
	&"sallie_return": {"port_supply_discount": 0.15},
	&"hobb_return": {"heat_reduction": 10},
	&"quince_repair": {"ship_repair_discount": 0.25},
	&"quince_cosmetic": {"ship_cosmetic": &"crooked_chart_pennant"},
	&"coates_free": {"tom_relocated": true},
	&"reliquary_return": {"perpetua_blessing": true},
	&"julian_lend": {"delayed_gold": 200},
	&"tem_restore": {"restored_chart_name": &"tidewatch"},
}

var world: WorldGame
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_open := false
var active_choice_island: StringName = &""
var active_choice_is_graduation := false
var residents: Dictionary = {}
var targets: Dictionary = {}
var graduation_targets: Dictionary = {}


static func get_outcome(choice_id: StringName) -> Dictionary:
	return (OUTCOMES.get(choice_id, {}) as Dictionary).duplicate(true)


static func get_aftermath(choice_id: StringName) -> Dictionary:
	return (AFTERMATH.get(choice_id, {}) as Dictionary).duplicate(true)


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	for island_id in RESIDENT_QUESTS:
		var entry: Dictionary = RESIDENT_QUESTS[island_id]
		var data := quest_manager.get_quest_data(entry.quest_id)
		quest_manager.register_quest(data)
		residents[island_id] = world.town_population.get_person_by_display_name(String(entry.resident))
		if residents[island_id]:
			residents[island_id].set_meta(&"has_own_key", true)
		var target := _spawn_target(island_id, entry, false)
		targets[island_id] = target
	for island_id in GRADUATION_QUESTS:
		var gentry: Dictionary = GRADUATION_QUESTS[island_id]
		var gdata := quest_manager.get_quest_data(gentry.quest_id)
		quest_manager.register_quest(gdata)
		var gtarget := _spawn_target(island_id, gentry, true)
		graduation_targets[island_id] = gtarget
	_build_dialogue()
	_apply_loaded_aftermath()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if not active_choice_island.is_empty() and key in [KEY_1, KEY_2]:
		_resolve_choice(0 if key == KEY_1 else 1)
		get_viewport().set_input_as_handled()
	elif active_choice_island.is_empty() and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close_dialogue()
		get_viewport().set_input_as_handled()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return residents.values().any(func(npc: Node3D) -> bool: return is_instance_valid(npc) and _near(npc)) \
			or RESIDENT_QUESTS.keys().any(func(id: Variant) -> bool: return _can_recover(targets.get(id) as Node3D, RESIDENT_QUESTS[id])) \
			or GRADUATION_QUESTS.keys().any(func(id: Variant) -> bool: return _can_recover(graduation_targets.get(id) as Node3D, GRADUATION_QUESTS[id]))


func _can_recover(target: Node3D, entry: Dictionary) -> bool:
	return is_instance_valid(target) and target.visible and _near(target) and GameState.campaign_state.get_quest_stage(StringName(entry.quest_id)) == entry.target


func try_interact() -> bool:
	if dialogue_open:
		return true
	for island_id in RESIDENT_QUESTS:
		var entry: Dictionary = RESIDENT_QUESTS[island_id]
		var quest_id := StringName(entry.quest_id)
		var target := targets.get(island_id) as Node3D
		if is_instance_valid(target) and target.visible and _near(target) and GameState.campaign_state.get_quest_stage(quest_id) == entry.target:
			quest_manager.progress_objective(String(quest_id), "interact", String(entry.target))
			target.visible = false
			_show(VoyageDialogue.render(&"resident_quest_try_interact", {"body": VoyageDialogue.line("resident_target_%s" % island_id).text}), "Return to %s." % entry.resident)
			return true
		var gentry: Dictionary = GRADUATION_QUESTS.get(island_id, {})
		if not gentry.is_empty():
			var gquest_id := StringName(gentry.quest_id)
			var gtarget := graduation_targets.get(island_id) as Node3D
			if is_instance_valid(gtarget) and gtarget.visible and _near(gtarget) and GameState.campaign_state.get_quest_stage(gquest_id) == gentry.target:
				quest_manager.progress_objective(String(gquest_id), "interact", String(gentry.target))
				gtarget.visible = false
				_show(VoyageDialogue.render(&"resident_quest_try_interact_2", {"body": VoyageDialogue.line("graduation_target_%s" % island_id).text}), "Return to %s." % gentry.resident)
				return true
		var resident := residents.get(island_id) as Node3D
		if is_instance_valid(resident) and _near(resident):
			_interact_resident(island_id, entry)
			return true
	return false


func is_active() -> bool:
	for entry_value in RESIDENT_QUESTS.values():
		if GameState.campaign_state.is_quest_active(StringName((entry_value as Dictionary).quest_id)):
			return true
	for gentry_value in GRADUATION_QUESTS.values():
		if GameState.campaign_state.is_quest_active(StringName((gentry_value as Dictionary).quest_id)):
			return true
	return false


func get_objective_text() -> String:
	for island_id in RESIDENT_QUESTS:
		var entry: Dictionary = RESIDENT_QUESTS[island_id]
		var quest_id := StringName(entry.quest_id)
		if GameState.campaign_state.is_quest_active(quest_id):
			var data := quest_manager.get_quest_data(quest_id)
			var objective := quest_manager.get_current_objective(quest_id)
			return "%s — %s" % [data.title.to_upper(), objective.description.to_upper() if objective and not objective.description.is_empty() else String(GameState.campaign_state.get_quest_stage(quest_id)).replace("_", " ").to_upper()]
	for island_id in GRADUATION_QUESTS:
		var gentry: Dictionary = GRADUATION_QUESTS[island_id]
		var gquest_id := StringName(gentry.quest_id)
		if GameState.campaign_state.is_quest_active(gquest_id):
			var gdata := quest_manager.get_quest_data(gquest_id)
			var gobjective := quest_manager.get_current_objective(gquest_id)
			return "%s — %s" % [gdata.title.to_upper(), gobjective.description.to_upper() if gobjective and not gobjective.description.is_empty() else String(GameState.campaign_state.get_quest_stage(gquest_id)).replace("_", " ").to_upper()]
	return "ISLAND STORIES — SPEAK WITH NAMED RESIDENTS"


func get_status_text() -> String:
	return "%d islanders have work for you. %d of them ask for more once the first job is settled." % [RESIDENT_QUESTS.size(), GRADUATION_QUESTS.size()]


func _interact_resident(island_id: StringName, entry: Dictionary) -> void:
	var quest_id := StringName(entry.quest_id)
	if GameState.campaign_state.is_quest_complete(quest_id):
		if _try_start_or_progress_graduation(island_id):
			return
		_show(VoyageDialogue.live(String(entry.resident).to_upper(), _post_quest_text(island_id)), "This island remembers your decision.")
		return
	if not GameState.campaign_state.is_quest_active(quest_id):
		var data := quest_manager.get_quest_data(entry.quest_id)
		if quest_manager.accept_quest(data):
			var intro_target := String(data.objectives[0].target_id)
			quest_manager.progress_objective(String(quest_id), "talk", intro_target)
			_show(VoyageDialogue.line("resident_intro_%s" % island_id), "A local side quest has been added to the Captain's Log.")
		return
	var stage := GameState.campaign_state.get_quest_stage(quest_id)
	if stage == StringName("%s_choice" % _choice_prefix(island_id)):
		active_choice_island = island_id
		active_choice_is_graduation = false
		dialogue_open = true
		dialogue_panel.present(VoyageDialogue.line("resident_choice_%s" % island_id), "The town will remember which way you went.")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_show(VoyageDialogue.line("resident_intro_%s" % island_id), "Recover the marked evidence first.")


func _try_start_or_progress_graduation(island_id: StringName) -> bool:
	if not GRADUATION_QUESTS.has(island_id):
		return false
	var gentry: Dictionary = GRADUATION_QUESTS[island_id]
	var gquest_id := StringName(gentry.quest_id)
	if GameState.campaign_state.is_quest_complete(gquest_id):
		return false
	if not GameState.campaign_state.is_quest_complete(StringName(gentry.required)):
		return false
	if not GameState.campaign_state.is_quest_active(gquest_id):
		var gdata := quest_manager.get_quest_data(gentry.quest_id)
		if quest_manager.accept_quest(gdata):
			quest_manager.progress_objective(String(gquest_id), "talk", String(gdata.objectives[0].target_id))
			_show(VoyageDialogue.line("graduation_intro_%s" % island_id), "Added to the Captain's Log.")
			return true
		return false
	var stage := GameState.campaign_state.get_quest_stage(gquest_id)
	var choice_stage := StringName("%s_choice" % String(gentry.prefix))
	if stage == choice_stage:
		active_choice_island = island_id
		active_choice_is_graduation = true
		dialogue_open = true
		dialogue_panel.present(VoyageDialogue.line("graduation_choice_%s" % island_id), "Choose with care. There is no taking it back.")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	_show(VoyageDialogue.line("graduation_intro_%s" % island_id), "Your Captain's Log says where to look.")
	return true


func _resolve_choice(index: int) -> void:
	if active_choice_island.is_empty():
		return
	var key := "graduation_choice_%s" if active_choice_is_graduation else "resident_choice_%s"
	var choice_id := VoyageDialogue.action(key % active_choice_island, index)
	if not OUTCOMES.has(choice_id):
		return
	if choice_id == &"julian_lend" and GameState.gold < 100:
		active_choice_island = &""
		active_choice_is_graduation = false
		_show(VoyageDialogue.line(&"resident_quest_resolve_choice"), "Ask him again when you have the gold, or refuse him then.")
		return
	_apply_outcome(choice_id)
	if active_choice_is_graduation:
		var gentry: Dictionary = GRADUATION_QUESTS[active_choice_island]
		quest_manager.progress_objective(String(gentry.quest_id), "choice", "%s_choice" % String(gentry.prefix))
		GameState.story_state.set_flag(StringName("resident_grad_outcome_%s" % active_choice_island), choice_id)
	else:
		var entry: Dictionary = RESIDENT_QUESTS[active_choice_island]
		quest_manager.progress_objective(String(entry.quest_id), "choice", "%s_choice" % _choice_prefix(active_choice_island))
		GameState.story_state.set_flag(StringName("resident_outcome_%s" % active_choice_island), choice_id)
		_apply_unlock(choice_id)
	var decision := String(choice_id).replace("_", " ")
	active_choice_island = &""
	active_choice_is_graduation = false
	_show(VoyageDialogue.render(&"resident_quest_resolve_choice_2", {"values": decision}), "The island will remember it.")


func _apply_outcome(choice_id: StringName) -> void:
	var outcome := get_outcome(choice_id)
	var morality := int(outcome.morality)
	if morality != 0:
		GameState.story_state.adjust_morality(morality, String(choice_id))
	for faction_id in [&"pirates", &"navy", &"merchants", &"islanders"]:
		var amount := int(outcome.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var gold := int(outcome.gold)
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)
	GameState.sync_campaign_views()


func _apply_unlock(choice_id: StringName) -> void:
	if choice_id == &"sallie_return": GameState.story_state.set_flag(&"sallie_supply_discount", true)
	if choice_id == &"hobb_return" and not bool(GameState.story_state.get_flag(&"hobb_heat_relief_used", false)):
		GameState.campaign_state.reduce_navy_heat(int(AFTERMATH[choice_id].heat_reduction))
		GameState.story_state.set_flag(&"hobb_heat_relief_used", true)
	if choice_id == &"quince_repair": GameState.story_state.set_flag(&"quince_repair_discount", true)
	if choice_id == &"quince_cosmetic": GameState.story_state.set_flag(&"ship_cosmetic_quince", true)
	if choice_id == &"coates_free": _relocate_tom_to_tortuga()
	if choice_id == &"reliquary_return":
		GameState.story_state.set_flag(&"perpetua_blessing", true)
		if is_instance_valid(world.player):
			world.player.max_breath += 15.0
			world.player.current_breath = world.player.max_breath
	if choice_id == &"tem_restore": GameState.story_state.set_flag(&"tidewatch_name_restored", true)
	if choice_id == &"julian_lend":
		GameState.story_state.set_flag(&"julian_owes_favor", true)
		GameState.story_state.set_flag(&"julian_loan_cycle", world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0)


func _spawn_target(island_id: StringName, entry: Dictionary, is_graduation: bool) -> Node3D:
	var target := (load(entry.scene) as PackedScene).instantiate() as Node3D
	target.name = "%s%sQuestEvidence" % [String(island_id).to_pascal_case(), "Grad" if is_graduation else ""]
	world.add_child(target)
	target.global_position = _ground_point(island_id, entry.offset) + Vector3.DOWN * 0.08
	target.rotation.y = atan2(-entry.offset.x, -entry.offset.z)  # its front looks back at town
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.7
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 25
	prompt.outline_size = 7
	prompt.no_depth_test = true
	prompt.text = "%s\n[E] RECOVER" % String(entry.target).replace("_", " ").to_upper()
	target.add_child(prompt)
	return target


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	for island_id in RESIDENT_QUESTS:
		var entry: Dictionary = RESIDENT_QUESTS[island_id]
		var target := targets.get(island_id) as Node3D
		var prompt := target.get_node_or_null("Prompt") as Label3D if is_instance_valid(target) else null
		if prompt:
			prompt.visible = not dialogue_open and _can_recover(target, entry)
	for island_id in GRADUATION_QUESTS:
		var gentry: Dictionary = GRADUATION_QUESTS[island_id]
		var gtarget := graduation_targets.get(island_id) as Node3D
		var gprompt := gtarget.get_node_or_null("Prompt") as Label3D if is_instance_valid(gtarget) else null
		if gprompt:
			gprompt.visible = not dialogue_open and _can_recover(gtarget, gentry)
	for resident: Node3D in residents.values():
		if is_instance_valid(resident):
			resident.set_interaction_available(_near(resident) and not dialogue_open and not world.is_key_taken_before(self))
	if is_instance_valid(world.day_night):
		process_aftermath_cycle(world.day_night.completed_cycles)


func process_aftermath_cycle(current_cycle: int) -> void:
	if bool(GameState.story_state.get_flag(&"julian_owes_favor", false)) and not bool(GameState.story_state.get_flag(&"julian_favor_repaid", false)):
		var loan_cycle := int(GameState.story_state.get_flag(&"julian_loan_cycle", current_cycle - 1))
		if current_cycle > loan_cycle:
			var repayment := int(AFTERMATH[&"julian_lend"].delayed_gold)
			GameState.gold += repayment
			Events.gold_changed.emit(repayment)
			GameState.story_state.set_flag(&"julian_favor_repaid", true)
			GameState.story_state.set_flag(&"julian_owes_favor", false)


func _apply_loaded_aftermath() -> void:
	if String(GameState.story_state.get_flag(&"resident_outcome_fortaleza", "")) == "coates_free":
		_relocate_tom_to_tortuga()
	if bool(GameState.story_state.get_flag(&"perpetua_blessing", false)) and is_instance_valid(world.player):
		world.player.max_breath += 15.0
		world.player.current_breath = world.player.max_breath


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground_point(island_id: StringName, offset: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	var position := island.get_settlement_center_world() + offset
	var local := position - island.global_position
	position.y = island.global_position.y + Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z) + 0.08
	return position


func _choice_prefix(island_id: StringName) -> String:
	return {&"port_royal": "sallie", &"tortuga": "hobb", &"skull_cove": "quince", &"fortaleza": "coates", &"isla_perdita": "perpetua", &"mansion_isle": "julian", &"cannibal_cay": "tem"}[island_id]


func _post_quest_text(island_id: StringName) -> String:
	var outcome := String(GameState.story_state.get_flag(StringName("resident_outcome_%s" % island_id), "settled"))
	var aftermath_lines := {
		&"sallie_return": &"aftermath_sallie_return",
		&"hobb_return": &"aftermath_hobb_return",
		&"quince_repair": &"aftermath_quince_repair",
		&"quince_cosmetic": &"aftermath_quince_cosmetic",
		&"coates_free": &"aftermath_coates_free",
		&"reliquary_return": &"aftermath_reliquary_return",
		&"julian_lend": &"aftermath_julian_lend",
		&"julian_refuse": &"aftermath_julian_refuse",
		&"tem_restore": &"aftermath_tem_restore",
	}
	return VoyageDialogue.line(aftermath_lines.get(StringName(outcome), &"aftermath_default")).text


func _relocate_tom_to_tortuga() -> void:
	var tom := residents.get(&"fortaleza") as Node3D
	if not is_instance_valid(tom):
		return
	tom.global_position = _ground_point(&"tortuga", Vector3(7.0, 0.0, -6.0))
	tom.set_meta("display_name", "Tom Coates — Freed")
	tom.set_meta("island_id", &"tortuga")
	tom.set_meta("ambient_lines", [VoyageDialogue.line(&"tom_freed").text, VoyageDialogue.line(&"tom_freed_2").text])


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close_dialogue)
	dialogue_panel.choice_selected.connect(_resolve_choice)


func _show(entry: DialogueLine, hint: String) -> void:
	dialogue_open = true
	dialogue_panel.present(entry, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	active_choice_island = &""
	active_choice_is_graduation = false
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
