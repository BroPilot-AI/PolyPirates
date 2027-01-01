class_name SandboxReactionSystem
extends Node

const Reactions := preload("res://src/sandbox/SandboxReactions.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TABLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_02.tscn")
const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const OFFICER_CHARACTER := "Character_English_Captain_01"

const CRATE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Covered_01.tscn")

var world: Node3D
var customs_post: Node3D
var customs_prompt: Label3D
var dialogue: DialoguePanel
var _menu: StringName = &""
## The heat or the arrears the open panel was written from.
var _sum_shown: int = 0
var dialogue_open: bool = false
var _last_cycle: int = 0
var _storm_crate: Node3D
var _storm_timer: float = 55.0


func setup(target_world: Node3D) -> void:
	world = target_world
	_last_cycle = world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0
	_build_dialogue()
	_spawn_customs_post()


func _process(delta: float) -> void:
	_update_lawful_time()
	_advance_storm_salvage(delta)
	# A new day changes the sums while he reads.
	if dialogue_open and _menu == &"customs" and _sum_shown != GameState.campaign_state.navy_heat:
		_open_customs()
	elif dialogue_open and _menu == &"mutiny" and not GameState.story_state.get_flag(&"crew_mutiny_pending", false):
		_close_dialogue()
	elif dialogue_open and _menu == &"mutiny" and _sum_shown != int(GameState.story_state.get_flag(&"crew_wage_arrears", 0)):
		_open_mutiny()
	if customs_prompt:
		customs_prompt.visible = _near_customs() and not DialoguePanel.is_any_open(get_tree()) \
				and not _coastal_interaction() and not world.is_key_taken_before(self)
		if customs_prompt.visible:
			customs_prompt.text = _customs_prompt_text()


func _coastal_interaction() -> bool:
	var coast = world.get("coastal_director")
	return coast != null and not coast.interaction().is_empty()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _near_customs() or _near_storm_salvage() or _nearby_distressed_ship() != null \
			or (bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)) and _near_player_ship())


func try_interact() -> bool:
	if dialogue and dialogue.visible:
		return true
	var distressed := _nearby_distressed_ship()
	if distressed:
		var result: Dictionary = distressed.offer_assistance()
		var storm := bool(result.get("storm_bonus", false))
		var title := "SQUALL RESCUE" if storm else "CREW RESCUED"
		var body := "You haul them clear through the black water. Storm work pays double, and more." if storm else "You tow survivors clear and share repair stores. The harbor will hear of it."
		_show_result(title, body, "+%dG  •  reputation and morality changed" % int(result.get("gold", 0)))
		return true
	if _near_storm_salvage():
		var salvage: Dictionary = Reactions.resolve_storm_salvage()
		if is_instance_valid(_storm_crate):
			_storm_crate.queue_free()
			_storm_crate = null
		_show_result("STORM SALVAGE", "You gaff a broken crate from the chop. Wet timber and coin for the risk.", "+%dG  •  timber recovered" % int(salvage.get("gold", 0)))
		return true
	if bool(GameState.story_state.get_flag(&"crew_mutiny_pending", false)) and _near_player_ship():
		_open_mutiny()
		return true
	if _near_customs():
		_open_customs()
		return true
	return false


func _open_customs() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = &"customs"
	_sum_shown = GameState.campaign_state.navy_heat
	var illegal := Reactions.get_illegal_cargo_count(GameState.get_inventory())
	var inspection := Reactions.should_inspect(GameState.campaign_state, GameState.get_inventory())
	var body := "Customs has ordered a search. %d illegal goods found." % illegal if inspection else "Your papers are in order. You may still settle any Crown bounty."
	dialogue.show_message(
		"PORT ROYAL CUSTOMS OFFICE",
		body,
		"Heat %d/100  •  bounty %dG  •  treasury %dG" % [GameState.campaign_state.navy_heat, Reactions.get_bounty_cost(GameState.campaign_state.navy_heat), GameState.gold],
		["1  SURRENDER CARGO", "2  PAY BOUNTY", "3  BRIBE THE OFFICER %dG" % Reactions.get_bribe_cost(_sum_shown), "4  LEAVE"]
	)


func _open_mutiny() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = &"mutiny"
	var arrears := int(GameState.story_state.get_flag(&"crew_wage_arrears", 0))
	_sum_shown = arrears
	dialogue.show_message(
		"MUTINY ON DECK",
		"The unpaid watch blocks the gangway. This is no longer a warning: settle the debt, stake your honor on a parley, or make an example of a ringleader.",
		"Arrears %dG  •  treasury %dG  •  morality %d" % [arrears, GameState.gold, GameState.story_state.morality],
		["1  PAY ARREARS", "2  PARLEY", "3  MAROON RINGLEADER"]
	)


func _resolve_choice(index: int) -> void:
	if _menu == &"customs":
		_resolve_customs(index)
	elif _menu == &"mutiny":
		_resolve_mutiny(index)


func _resolve_customs(index: int) -> void:
	if index == 3:
		_close_dialogue()
	elif _sum_shown != GameState.campaign_state.navy_heat:
		# A new day cooled the heat while he read: show the new sums before he pays.
		_open_customs()
	elif index == 0:
		var result := Reactions.surrender_contraband()
		_show_result("CUSTOMS SEARCH COMPLETE", "Confiscated %d illegal goods." % int(result.get("confiscated", 0)), "Crown heat now %d" % GameState.campaign_state.navy_heat)
	elif index == 1 and _sum_shown == 0:
		_show_result("BOUNTY OFFICE", "There is no bounty on your head.", "Treasury %dG  •  heat 0" % GameState.gold)
	elif index == 1:
		var paid := Reactions.pay_bounty()
		_show_result("BOUNTY OFFICE", "Your bounty is cleared." if paid else "You cannot settle that bounty.", "Treasury %dG  •  heat %d" % [GameState.gold, GameState.campaign_state.navy_heat])
	else:
		var bribed := Reactions.bribe_customs()
		_show_result("CUSTOMS WINDOW", "The officer pockets the coins and misfiles one page." if bribed else "No arrangement is made. You leave the window.", "Treasury %dG  •  heat %d" % [GameState.gold, GameState.campaign_state.navy_heat])


func _resolve_mutiny(index: int) -> void:
	if not dialogue_open or _menu != &"mutiny":
		return
	if not GameState.story_state.get_flag(&"crew_mutiny_pending", false):
		_close_dialogue()
		return
	var choices: Array[StringName] = [&"pay", &"parley", &"maroon"]
	if index >= choices.size():
		return
	if _sum_shown != int(GameState.story_state.get_flag(&"crew_wage_arrears", 0)):
		_open_mutiny()
		return
	var result := Reactions.resolve_mutiny(choices[index])
	var body := "The confrontation ends: %s." % String(result.get("resolution", result.get("reason", "unresolved"))).replace("_", " ")
	_show_result("SHIP'S COMPANY", body, "Treasury %dG  •  morality %d" % [GameState.gold, GameState.story_state.morality])


func _show_result(title: String, body: String, hint: String) -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = &"result"
	dialogue.show_message(title, body, hint)


func _close_dialogue() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_menu = &""
	dialogue.close_panel()


func _build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SandboxReactionLayer"
	layer.layer = 16
	add_child(layer)
	dialogue = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue)
	dialogue.choice_selected.connect(_resolve_choice)
	dialogue.continued.connect(_close_dialogue)


func _spawn_customs_post() -> void:
	var island: Island = world.islands.get("port_royal") as Island
	if island == null or island.builder == null:
		return
	var shore_x := island.definition.island_size * 0.42
	var local_position := Vector3(shore_x - 8.0, 0.0, -11.0)
	local_position.y = Grounding.mesh_height(island.builder.terrain_generator, local_position.x, local_position.z)
	customs_post = Node3D.new()
	customs_post.name = "PortRoyalCustomsPost"
	customs_post.position = island.position + local_position
	world.add_child(customs_post)
	var table := TABLE_SCENE.instantiate() as Node3D
	table.name = "SyntyCustomsDesk"
	customs_post.add_child(table)
	var officer := STORY_NPC_SCENE.instantiate() as Node3D
	officer.name = "CustomsOfficerMercer"
	var old_model := officer.get_node_or_null("Model")
	if old_model:
		old_model.free()
	var officer_model := StoryCharacterFactory.build_model_for_character(OFFICER_CHARACTER)
	if officer_model == null:
		return
	officer_model.name = "Model"
	officer.add_child(officer_model)
	if officer is StoryNPC:
		(officer as StoryNPC).character_source = StringName(OFFICER_CHARACTER)
	officer.position = Vector3(0.0, 0.0, -1.25)
	officer.rotation.y = PI
	customs_post.add_child(officer)
	officer.set_interaction_available(false)
	# The officer is decorative. Patrols need the desk's original tabletop and legs.
	_disable_visual_collisions(officer)
	customs_prompt = Label3D.new()
	customs_prompt.name = "CustomsPrompt"
	customs_prompt.position = Vector3.UP * 2.5
	customs_prompt.font_size = 28
	customs_prompt.outline_size = 8
	customs_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	customs_prompt.no_depth_test = true
	customs_post.add_child(customs_prompt)


func _customs_prompt_text() -> String:
	var disposition := Reactions.get_public_disposition(&"navy")
	return "CUSTOMS OFFICER MERCER — %s\nE  SEARCH / PAY BOUNTY" % String(disposition).replace("_", " ").to_upper()


func _near_customs() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.player) and is_instance_valid(customs_post) \
		and world.player.global_position.distance_to(customs_post.global_position) <= 4.0


func _near_player_ship() -> bool:
	return is_instance_valid(world.player) and is_instance_valid(world.player_ship) \
		and world.player.global_position.distance_to(world.player_ship.global_position) <= world.boarding_distance


func _nearby_distressed_ship() -> SeaTrafficShip:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return null
	for ship in world.sea_traffic.ships:
		if is_instance_valid(ship) and ship.can_receive_assistance() \
				and world.player.global_position.distance_to(ship.global_position) <= 32.0:
			return ship as SeaTrafficShip
	return null


func _advance_storm_salvage(delta: float) -> void:
	_storm_timer -= delta
	if _storm_timer > 0.0:
		return
	_storm_timer = 70.0
	if not is_instance_valid(world) or not is_instance_valid(world.day_night) or not is_instance_valid(world.player_ship):
		return
	var time: float = world.day_night.time_of_day
	var stormy := time >= 0.7 or time < 0.25
	if not stormy:
		if is_instance_valid(_storm_crate):
			_storm_crate.queue_free()
			_storm_crate = null
		return
	if is_instance_valid(_storm_crate):
		return
	var ship: Ship = world.player_ship
	var forward := ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var at := ship.find_open_water(forward * 35.0 + lateral * 18.0)
	if not at.is_finite():
		return
	_storm_crate = CRATE_SCENE.instantiate() as Node3D
	_storm_crate.name = "StormSalvageCrate"
	world.add_child(_storm_crate)
	_storm_crate.global_position = at + Vector3(0.0, 0.4, 0.0)
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.6
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 28
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = "STORM WRECKAGE\n[E] SALVAGE"
	_storm_crate.add_child(prompt)


func _near_storm_salvage() -> bool:
	return is_instance_valid(_storm_crate) and is_instance_valid(world.player) \
		and (world.is_at_helm_beside(_storm_crate) \
			or world.player.global_position.distance_to(_storm_crate.global_position) <= 6.0)


func _update_lawful_time() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.day_night):
		return
	while _last_cycle < world.day_night.completed_cycles:
		_last_cycle += 1
		GameState.campaign_state.advance_lawful_cycle()


func _disable_visual_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_visual_collisions(child)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open:
		return
	var key_event := event as InputEventKey
	if key_event and key_event.pressed:
		match key_event.keycode:
			KEY_ESCAPE:
				_close_dialogue()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_resolve_choice(key_event.keycode - KEY_1)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if _menu == &"result":
					_close_dialogue()
					get_viewport().set_input_as_handled()
