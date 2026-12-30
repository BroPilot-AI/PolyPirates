class_name CampaignDirector
extends Node

const ShipyardScript := preload("res://src/campaign/PortRoyalShipyard.gd")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const SIDE_ENEMY_SCENE := preload("res://src/enemies/CutlassPirate.tscn")
const MAIN_QUEST: StringName = &"letters_of_marque"
const SIDE_QUEST: StringName = &"shipwrights_debt"
const SHIP_NAMES: Array[String] = [
	"Salt Widow", "Grey Heron", "Lucky Penny", "Black Marlin", "Storm Petrel",
	"Last Laugh", "Silver Tern", "Wandering Star", "Morning Tide", "Stubborn Mule",
]

var world: Node
var shipyard: Node3D
var side_quest_enemy: Node
var dialogue_open := false
var dialogue_mode: StringName = &""
var dialogue_layer: CanvasLayer
var panel: PanelContainer
var speaker: Label
var body: Label
var hint: Label
var choices: HFlowContainer
var name_input: LineEdit


func setup(owner_world: Node) -> void:
	world = owner_world
	_build_dialogue()
	if not Events.story_mission_changed.is_connected(_on_story_mission_changed):
		Events.story_mission_changed.connect(_on_story_mission_changed)
	Events.gold_changed.connect(_on_gold_changed)
	_register_early_quest_resources()
	shipyard = ShipyardScript.new() as Node3D
	shipyard.name = "PortRoyalShipyard"
	world.add_child.call_deferred(shipyard)
	shipyard.call_deferred("setup", world, self)
	if GameState.campaign_state.get_quest_stage(SIDE_QUEST) == &"defeat_raider":
		_spawn_side_quest_enemy.call_deferred()


func _register_early_quest_resources() -> void:
	## Quests 1–3 still use director stage machines, but their authored QuestData
	## resources are registered so the logbook, gates and requirements share one ledger.
	var quest_manager := world.get_node_or_null("QuestManager") as QuestManager
	if quest_manager == null:
		return
	for path in [
		"res://src/quests/data/wreckage_and_whispers.tres",
		"res://src/quests/data/letters_of_marque.tres",
		"res://src/quests/data/shipwrights_debt.tres",
	]:
		var data := load(path) as QuestData
		if data:
			quest_manager.register_quest(data)


func _process(_delta: float) -> void:
	if world == null:
		return
	_start_follow_up_if_ready()
	if dialogue_open and dialogue_mode == &"fleet":
		var fleet: String = shipyard.get_fleet_text()
		if body.text != fleet:
			body.text = fleet
	if is_instance_valid(world.story_director.mara):
		var patron_choice_available: bool = GameState.campaign_state.get_quest_stage(MAIN_QUEST) == &"choose_patron" \
			and is_instance_valid(world.player) \
			and world.player.global_position.distance_to(world.story_director.mara.global_position) <= 4.0
		if patron_choice_available and not dialogue_open:
			world.story_director.mara.set_interaction_available(true)


func _on_story_mission_changed(mission_id: StringName, stage: StringName) -> void:
	if mission_id == &"wreckage_and_whispers" and stage == &"complete":
		_start_follow_up_if_ready()


func _start_follow_up_if_ready() -> void:
	if GameState.story_state.get_flag(&"opening_complete", false) and not GameState.campaign_state.is_quest_active(MAIN_QUEST) and not GameState.campaign_state.is_quest_complete(MAIN_QUEST):
		GameState.campaign_state.start_quest(MAIN_QUEST, &"choose_patron")
		GameState.sync_campaign_views()
		Events.quest_accepted.emit(String(MAIN_QUEST))


func is_campaign_active() -> bool:
	return GameState.campaign_state.is_quest_active(MAIN_QUEST) or GameState.campaign_state.is_quest_active(SIDE_QUEST)


func get_objective_text() -> String:
	if GameState.campaign_state.is_quest_active(MAIN_QUEST):
		return "LETTERS OF MARQUE — SPEAK TO MARA VANE"
	match GameState.campaign_state.get_quest_stage(SIDE_QUEST):
		&"speak_to_shipwright":
			return "SHIPWRIGHT'S DEBT — MEET ELIZA ROOKE AT THE YARD"
		&"defeat_raider":
			return "SHIPWRIGHT'S DEBT — RECOVER THE STOLEN HARDWOOD"
		&"return_to_shipwright":
			return "SHIPWRIGHT'S DEBT — RETURN TO ELIZA ROOKE"
	return "VISIT ROOKE'S SHIPYARD"


func get_status_text() -> String:
	var patron := String(GameState.story_state.get_flag(&"patron_faction", "unaffiliated")).capitalize()
	return "Patron: %s  •  Navy %+d  •  Free Captains %+d  •  Merchants %+d  •  Gold %d" % [
		patron,
		GameState.campaign_state.get_reputation(&"navy"),
		GameState.campaign_state.get_reputation(&"pirates"),
		GameState.campaign_state.get_reputation(&"merchants"),
		GameState.gold,
	]


func get_guidance_target() -> Vector3:
	if GameState.campaign_state.get_quest_stage(MAIN_QUEST) == &"choose_patron":
		if world and world.story_director and is_instance_valid(world.story_director.mara):
			return world.story_director.mara.global_position + Vector3.UP * 1.6
	match GameState.campaign_state.get_quest_stage(SIDE_QUEST):
		&"speak_to_shipwright", &"return_to_shipwright":
			if is_instance_valid(shipyard) and shipyard.is_inside_tree():
				return shipyard.global_position + Vector3.UP * 1.8
		&"defeat_raider":
			if is_instance_valid(side_quest_enemy):
				return side_quest_enemy.global_position + Vector3.UP * 1.6
	if is_instance_valid(shipyard) and shipyard.is_inside_tree() and GameState.campaign_state.shipyard_unlocked:
		return shipyard.global_position + Vector3.UP * 1.8
	return Vector3.ZERO


func _checkpoint(reason: String) -> void:
	Events.checkpoint_requested.emit(reason)



func try_interact() -> bool:
	if dialogue_open:
		return true
	if world == null or not is_instance_valid(world.player):
		return false
	if GameState.campaign_state.get_quest_stage(MAIN_QUEST) == &"choose_patron" and is_instance_valid(world.story_director.mara):
		if world.player.global_position.distance_to(world.story_director.mara.global_position) <= 4.0:
			_open_patron_choice()
			return true
	var side_jobs = world.get("long_vision_director")
	var memories = world.get("memory_quest_director")
	if is_instance_valid(memories) and memories.mara_has_business() and not rooke_is_nearer_than_mara():
		return false
	if is_instance_valid(side_jobs) and side_jobs.try_rooke_interact():
		return true
	if is_instance_valid(shipyard):
		return shipyard.try_interact()
	return false


## They stand under 4 m apart. When Mara only has a memory to talk about, the nearer one answers.
func rooke_is_nearer_than_mara() -> bool:
	var rooke := shipyard.get_node_or_null("YardVisuals/MasterShipwrightElizaRooke") as Node3D
	var at: Vector3 = world.player.global_position
	return is_instance_valid(rooke) and at.distance_to(rooke.global_position) <= at.distance_to(world.story_director.mara.global_position)


func interact_with_shipwright() -> bool:
	match GameState.campaign_state.get_quest_stage(SIDE_QUEST):
		&"speak_to_shipwright":
			_open_shipwright_intro()
		&"return_to_shipwright":
			_open_shipwright_resolution()
		_:
			if GameState.campaign_state.shipyard_unlocked:
				_open_shop()
			elif not GameState.campaign_state.is_quest_active(SIDE_QUEST):
				_open_message("MASTER SHIPWRIGHT ELIZA ROOKE", "I build for captains with a patron. Speak to Mara Vane first.")
			else:
				_open_message("MASTER SHIPWRIGHT ELIZA ROOKE", "No favors, no berth. Settle my stolen-hardwood problem first.")
	return true


func choose_patron(faction_id: StringName) -> void:
	if GameState.campaign_state.get_quest_stage(MAIN_QUEST) != &"choose_patron":
		return
	if faction_id == &"pirates":
		_change_reputation(&"pirates", 20)
		_change_reputation(&"navy", -10)
	else:
		faction_id = &"navy"
		_change_reputation(&"navy", 20)
		_change_reputation(&"pirates", -10)
	GameState.story_state.set_flag(&"patron_faction", String(faction_id))
	GameState.campaign_state.complete_quest(MAIN_QUEST)
	GameState.campaign_state.start_quest(SIDE_QUEST, &"speak_to_shipwright")
	GameState.sync_campaign_views()
	Events.quest_completed.emit(String(MAIN_QUEST))
	Events.quest_accepted.emit(String(SIDE_QUEST))
	_checkpoint("Patron chosen")
	_close_dialogue()


func accept_shipwright_quest() -> void:
	if GameState.campaign_state.get_quest_stage(SIDE_QUEST) != &"speak_to_shipwright":
		return
	GameState.campaign_state.set_quest_stage(SIDE_QUEST, &"defeat_raider")
	_spawn_side_quest_enemy()
	GameState.sync_campaign_views()
	Events.quest_updated.emit(String(SIDE_QUEST))
	_close_dialogue()


func resolve_shipwright_quest(return_supplies: bool) -> void:
	if GameState.campaign_state.get_quest_stage(SIDE_QUEST) != &"return_to_shipwright":
		return
	if return_supplies:
		_change_reputation(&"merchants", 45)
		GameState.gold += 400
	else:
		_change_reputation(&"pirates", 20)
		_change_reputation(&"merchants", -15)
		GameState.story_state.adjust_morality(-10, "fenced_rookes_stolen_hardwood")
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "shipwrights_debt")
		GameState.gold += 600
	GameState.campaign_state.unlock_shipyard()
	GameState.campaign_state.complete_quest(SIDE_QUEST)
	GameState.sync_campaign_views()
	Events.gold_changed.emit(400 if return_supplies else 600)
	Events.quest_completed.emit(String(SIDE_QUEST))
	_close_dialogue()


func _spawn_side_quest_enemy() -> void:
	if is_instance_valid(side_quest_enemy):
		return
	side_quest_enemy = SIDE_ENEMY_SCENE.instantiate()
	side_quest_enemy.name = "HardwoodRaider"
	var start_island: Node3D = world.islands.get(world.starting_island) as Node3D
	var shore_x: float = start_island.definition.island_size * 0.42
	side_quest_enemy.position = start_island.position + Vector3(shore_x - 4.0, 1.35, 10.0)
	world.add_child(side_quest_enemy)
	LandEncounterCast.dress_by_owner(side_quest_enemy, &"pirates", 0)
	side_quest_enemy.defeated.connect(_on_side_enemy_defeated)


func _on_side_enemy_defeated(_enemy: Node) -> void:
	if GameState.campaign_state.get_quest_stage(SIDE_QUEST) != &"defeat_raider":
		return
	GameState.campaign_state.set_quest_stage(SIDE_QUEST, &"return_to_shipwright")
	GameState.sync_campaign_views()
	Events.quest_updated.emit(String(SIDE_QUEST))


func _change_reputation(faction_id: StringName, amount: int) -> void:
	var value := GameState.campaign_state.modify_reputation(faction_id, amount)
	Events.reputation_changed.emit(String(faction_id), value)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	match dialogue_mode:
		&"patron":
			if event.keycode == KEY_1:
				choose_patron(&"navy")
			elif event.keycode == KEY_2:
				choose_patron(&"pirates")
		&"shipwright_intro":
			if event.keycode in [KEY_ENTER, KEY_SPACE]:
				accept_shipwright_quest()
		&"shipwright_resolution":
			if event.keycode == KEY_1:
				resolve_shipwright_quest(true)
			elif event.keycode == KEY_2:
				resolve_shipwright_quest(false)
		&"shop":
			if event.keycode >= KEY_1 and event.keycode <= KEY_5:
				_purchase_shop_slot(event.keycode - KEY_1)
			elif event.keycode in [KEY_LEFT, KEY_PAGEUP]:
				shipyard.change_shop_page(-1)
				body.text = shipyard.get_shop_text()
				_refresh_choices()
			elif event.keycode in [KEY_RIGHT, KEY_PAGEDOWN]:
				shipyard.change_shop_page(1)
				body.text = shipyard.get_shop_text()
				_refresh_choices()
			elif event.keycode == KEY_F:
				_open_fleet_anchorage()
			elif event.keycode == KEY_ESCAPE:
				_close_dialogue()
		&"fleet":
			if event.keycode >= KEY_1 and event.keycode <= KEY_9:
				shipyard.select_fleet_slot(event.keycode - KEY_1)
				body.text = shipyard.get_fleet_text()
				hint.text = "Selected ships are moved to Rooke's active berth. Board outside when ready."
			elif event.keycode == KEY_B:
				_open_shop()
			elif event.keycode == KEY_R and shipyard.is_active_ship_registered() and not body.text.contains(shipyard.get_repair_line()):
				# A fire aboard burns on while he reads.
				body.text = shipyard.get_fleet_text()
				hint.text = "Her hull has changed. See the new price."
			elif event.keycode == KEY_R:
				var repair_cost: int = shipyard.repair_active_ship()
				body.text = shipyard.get_fleet_text()
				hint.text = "Hull fully restored for %dg." % repair_cost if repair_cost >= 0 else _yard_refusal("Not enough gold for the repair.")
			elif event.keycode == KEY_N:
				_begin_fleet_rename()
			elif event.keycode == KEY_ESCAPE:
				_close_dialogue()
		&"fleet_rename":
			if event.keycode == KEY_ESCAPE:
				name_input.visible = false
				_open_fleet_anchorage()
		_:
			if event.keycode in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
				_close_dialogue()


func _purchase_and_refresh(module_id: StringName) -> void:
	var paid: int = shipyard.purchase_module(module_id)
	hint.text = "Installed for %dg." % paid if paid >= 0 else _yard_refusal("Cannot purchase that module.")
	body.text = shipyard.get_shop_text()


func _yard_refusal(reason: String) -> String:
	if shipyard.is_active_ship_registered():
		return reason
	return "Rooke only works on registered ships: sail this prize to the yard and press E at the wheel. "


func _purchase_shop_slot(slot_index: int) -> void:
	var paid: int = shipyard.purchase_shop_slot(slot_index)
	hint.text = "Installed for %dg. " % paid if paid >= 0 else _yard_refusal("Cannot fit or afford that module. ")
	if not InputBindings.using_pad:
		hint.text += "Use Left/Right for more hardpoints, F for Fleet, or Esc to close."
	body.text = shipyard.get_shop_text()


func _open_patron_choice() -> void:
	_open_dialogue(&"patron", "MARA VANE", "Two powers want the survivor of the black-sail wreck. A Crown letter grants legal prey and Navy favor. The Free Captains offer no law but their own—and they remember your old flag.", "[1] Sign with the CROWN NAVY   •   [2] Join the FREE CAPTAINS")


func _open_shipwright_intro() -> void:
	_open_dialogue(&"shipwright_intro", "MASTER SHIPWRIGHT ELIZA ROOKE", "Raiders stole my seasoned hardwood before dawn. Bring it back and I will open this yard to your ship. Your patron does not matter here; your word does.", "[Enter] Accept SHIPWRIGHT'S DEBT")


func _open_shipwright_resolution() -> void:
	_open_dialogue(&"shipwright_resolution", "MASTER SHIPWRIGHT ELIZA ROOKE", "The hardwood is yours to return—or fence. I can work with either sort of captain, but the Merchant Compact keeps its ledgers.", "[1] Return it: +45 Merchants, 400g   •   [2] Fence it: -10 Morality, +20 Pirates, -15 Merchants, 600g")


func _open_shop() -> void:
	_open_dialogue(&"shop", "ROOKE'S MODULAR SHIPYARD", shipyard.get_shop_text(), "Purchase a module; it appears on your ship immediately.")


func _open_fleet_anchorage() -> void:
	_open_dialogue(&"fleet", "ROOKE'S FLEET ANCHORAGE", shipyard.get_fleet_text(), "Choose an owned vessel with its number. Your other ships remain stored here.")


func _open_message(title: String, message: String) -> void:
	_open_dialogue(&"message", title, message, "[Enter] Close")


## Wages fall due while he reads.
func _on_gold_changed(_amount: int) -> void:
	if dialogue_open and dialogue_mode == &"shop":
		body.text = shipyard.get_shop_text()


func _open_dialogue(mode: StringName, title: String, message: String, help: String) -> void:
	dialogue_mode = mode
	dialogue_open = true
	speaker.text = title
	body.text = message
	hint.text = help
	if name_input:
		name_input.visible = false
	var management_screen := mode in [&"shop", &"fleet", &"fleet_rename"]
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -560.0 if management_screen else -540.0
	panel.offset_right = 560.0 if management_screen else 540.0
	panel.offset_top = -520.0 if management_screen else -270.0
	panel.offset_bottom = -40.0 if management_screen else -45.0
	body.add_theme_font_size_override("font_size", 16 if management_screen else 18)
	panel.visible = true
	if choices:
		_refresh_choices()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dialogue() -> void:
	dialogue_layer = CanvasLayer.new()
	dialogue_layer.layer = 11
	add_child(dialogue_layer)
	panel = PanelContainer.new()
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.position = Vector2(-540.0, -270.0)
	panel.size = Vector2(1080.0, 225.0)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	PirateTheme.apply(panel)
	dialogue_layer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	speaker = Label.new()
	speaker.add_theme_font_size_override("font_size", 24)
	speaker.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	box.add_child(speaker)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	box.add_child(hint)
	name_input = LineEdit.new()
	name_input.visible = false
	name_input.max_length = 28
	name_input.placeholder_text = "Enter a ship name"
	name_input.text_submitted.connect(_commit_fleet_rename)
	name_input.gui_input.connect(_cancel_fleet_rename)
	box.add_child(name_input)
	choices = HFlowContainer.new()
	choices.alignment = FlowContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("h_separation", 10)
	choices.add_theme_constant_override("v_separation", 10)
	choices.add_to_group(DialoguePanel.LIST_GROUP)
	box.add_child(choices)


## One button per shortcut in _unhandled_input, for players who use the mouse.
func _get_choices() -> Array:
	match dialogue_mode:
		&"patron":
			return [["SIGN WITH THE NAVY", KEY_1], ["JOIN THE FREE CAPTAINS", KEY_2]]
		&"shipwright_intro":
			return [["ACCEPT", KEY_ENTER]]
		&"shipwright_resolution":
			return [["RETURN IT", KEY_1], ["FENCE IT", KEY_2]]
		&"shop":
			var buttons := []
			for index in shipyard.get_current_shop_stock().size():
				buttons.append(["BUY %d" % (index + 1), KEY_1 + index])
			# An arrow typed by a button would move a pad's choice to the next one.
			return buttons + [["< PAGE", KEY_PAGEUP], ["PAGE >", KEY_PAGEDOWN], ["FLEET", KEY_F], ["CLOSE", KEY_ESCAPE]]
		&"fleet":
			var buttons := []
			for index in mini(GameState.campaign_state.get_owned_fleet_ship_ids().size(), 9):
				buttons.append(["SHIP %d" % (index + 1), KEY_1 + index])
			return buttons + [["REPAIR", KEY_R], ["RENAME", KEY_N], ["UPGRADES", KEY_B], ["CLOSE", KEY_ESCAPE]]
		&"fleet_rename":
			# Enter typed by a chosen button would press that button again, for ever.
			return [["SAVE NAME", func() -> void: _commit_fleet_rename(name_input.text)], ["ANOTHER NAME", _suggest_ship_name], ["CANCEL", _open_fleet_anchorage]]
	return [["CLOSE", KEY_ENTER]]


func _refresh_choices() -> void:
	var chosen := DialoguePanel.get_chosen(choices)
	for old in choices.get_children():
		choices.remove_child(old)
		old.queue_free()
	for choice: Array in _get_choices():
		var button := Button.new()
		button.text = choice[0]
		button.custom_minimum_size = Vector2(100.0, 38.0)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(choice[1] if choice[1] is Callable else DialoguePanel.send_key.bind(choice[1]))
		choices.add_child(button)
	# Any other question opens with nothing chosen, so that no answer is given by accident.
	if InputBindings.using_pad and dialogue_mode in [&"shop", &"fleet"]:
		DialoguePanel.walk_list(choices, chosen)


func _begin_fleet_rename() -> void:
	dialogue_mode = &"fleet_rename"
	hint.text = "Type a name (28 characters maximum), then press Enter. Esc cancels."
	name_input.text = ""
	name_input.visible = true
	name_input.grab_focus()
	_refresh_choices()
	if InputBindings.using_pad:
		hint.text = "Take a name from Rooke's list."
		_suggest_ship_name()
		DialoguePanel.walk_list(choices, "ANOTHER NAME")


func _suggest_ship_name() -> void:
	name_input.text = SHIP_NAMES[(SHIP_NAMES.find(name_input.text) + 1) % SHIP_NAMES.size()]


## The box would keep the first Esc or B to itself.
func _cancel_fleet_rename(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		name_input.accept_event()
		_open_fleet_anchorage()


func _commit_fleet_rename(new_name: String) -> void:
	var renamed: bool = shipyard.rename_active_ship(new_name)
	name_input.visible = false
	_open_fleet_anchorage()
	hint.text = "Ship renamed." if renamed else _yard_refusal("A ship name cannot be empty.")
