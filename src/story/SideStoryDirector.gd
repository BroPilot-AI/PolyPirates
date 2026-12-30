class_name SideStoryDirector
extends Node
## Delivers long-vision side content that was still queued: Ironsides' letter,
## Ledger medicine echo, and Ilo's nursery-net bounty (restraint, not kill).

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const LETTER_DATA := preload("res://src/quests/data/ironsides_letter.tres")
const MEDICINE_DATA := preload("res://src/quests/data/ledger_medicine_echo.tres")
const NETS_DATA := preload("res://src/quests/data/nursery_reef_nets.tres")
const MEDICINE_SCENE := preload("res://Assets/models/props/medicine_parcel.tscn")
const NET_SCENE := preload("res://Assets/models/props/staked_net.tscn")
const INTERACT_RANGE := 5.0

const LETTER_ID: StringName = &"ironsides_letter"
const MEDICINE_ID: StringName = &"ledger_medicine_echo"
const NETS_ID: StringName = &"nursery_reef_nets"

var world: WorldGame
var quest_manager: QuestManager
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var medicine_crate: Node3D
var dockworkers_spot: Node3D
var nursery_nets: Array[Node3D] = []
var nets_destroyed := 0
const SHORE_NET_MASK := &"nursery_shore_net_mask"

## Side jobs share their NPC with main missions, so a declined one steps aside.
const DECLINE_COOLDOWN_MSEC := 30000
var _declined_at: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(LETTER_DATA)
	quest_manager.register_quest(MEDICINE_DATA)
	quest_manager.register_quest(NETS_DATA)
	_build_dialogue()
	_spawn_medicine_props()
	_spawn_nursery_nets()
	_restore_state()


func is_active() -> bool:
	return dialogue_open \
		or GameState.campaign_state.is_quest_active(LETTER_ID) \
		or GameState.campaign_state.is_quest_active(MEDICINE_ID) \
		or GameState.campaign_state.is_quest_active(NETS_ID)


func get_objective_text() -> String:
	match GameState.campaign_state.get_quest_stage(LETTER_ID):
		&"ironsides_letter_accept":
			return "A LETTER WITHOUT A NAME — SPEAK WITH IRONSIDES"
		&"mara_letter_delivery":
			return "A LETTER WITHOUT A NAME — DELIVER TO MARA"
		&"letter_reveal_choice":
			return "A LETTER WITHOUT A NAME — DECIDE WHETHER TO NAME THE SENDER"
	match GameState.campaign_state.get_quest_stage(MEDICINE_ID):
		&"ledger_medicine_brief":
			return "SAME CHEST — SPEAK WITH THE LEDGER"
		&"medicine_echo_crate":
			return "SAME CHEST — COLLECT THE MEDICINE CRATE"
		&"medicine_echo_choice":
			return "SAME CHEST — DOCKWORKERS OR PROFIT AT PORT ROYAL"
	match GameState.campaign_state.get_quest_stage(NETS_ID):
		&"ilo_nets_brief":
			return "LEAVE THE SMALL ONES — SPEAK WITH ILO"
		&"nursery_nets":
			return "LEAVE THE SMALL ONES — DESTROY NETS (%d/3)" % nets_destroyed
		&"ilo_nets_return":
			return "LEAVE THE SMALL ONES — RETURN TO ILO"
	return ""


func get_status_text() -> String:
	if GameState.campaign_state.is_quest_active(LETTER_ID):
		return "Ironsides will not put his name on the seal. Mara will know the hand."
	if GameState.campaign_state.is_quest_active(MEDICINE_ID):
		var prior := String(GameState.story_state.get_flag(&"medicine_choice", ""))
		if prior == "dockworkers":
			return "You once returned wreck medicine. The Ledger is asking again."
		if prior == "profit":
			return "You once claimed wreck medicine. The Ledger offers a second price."
		return "Fever medicine: mercy or market."
	if GameState.campaign_state.is_quest_active(NETS_ID):
		return "Destroy nets. Do not make a corpse of the poacher."
	return "The factions have no work for you yet. See your mentors' lessons through and finish what you have started."


func has_letter_for_mara() -> bool:
	return (GameState.campaign_state.get_quest_stage(LETTER_ID) in [&"mara_letter_delivery", &"letter_reveal_choice"]
		and _near(world.story_director.mara))


func deliver_letter() -> bool:
	if not has_letter_for_mara():
		return false
	if GameState.campaign_state.get_quest_stage(LETTER_ID) == &"mara_letter_delivery":
		_open_mara_delivery()
	else:
		_open_letter_reveal()
	return true


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return ironsides_answers() or _ledger_answers() or _at_medicine() or _at_dockworkers() or _nearest_net() >= 0


func _at_medicine() -> bool:
	return GameState.campaign_state.get_quest_stage(MEDICINE_ID) == &"medicine_echo_crate" and _near(medicine_crate)


func _at_dockworkers() -> bool:
	return GameState.campaign_state.get_quest_stage(MEDICINE_ID) == &"medicine_echo_choice" and _near(dockworkers_spot)


func _nearest_net() -> int:
	if GameState.campaign_state.get_quest_stage(NETS_ID) != &"nursery_nets":
		return -1
	var closest := -1
	var distance := INTERACT_RANGE
	for index in nursery_nets.size():
		var net := nursery_nets[index]
		if is_instance_valid(net) and net.visible:
			var gap := world.player.global_position.distance_to(net.global_position)
			if gap <= distance:
				closest = index
				distance = gap
	return closest


func ironsides_answers() -> bool:
	var ironsides := _mentor("combat")
	return is_instance_valid(ironsides) and _near(ironsides) \
			and (_can_offer_letter() or GameState.campaign_state.get_quest_stage(LETTER_ID) == &"ironsides_letter_accept")


func _ledger_answers() -> bool:
	var ledger := _faction_npc("ledger")
	return is_instance_valid(ledger) and _near(ledger) and world.tortuga_hub_director.yields_to(ledger) \
			and (not _recently_declined(&"medicine_offer") and _can_offer_medicine() or GameState.campaign_state.get_quest_stage(MEDICINE_ID) == &"ledger_medicine_brief")


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return false
	# Ironsides (combat mentor).
	if ironsides_answers():
		_open_letter_offer()
		return true
	if deliver_letter():
		return true
	# Ledger medicine.
	if _ledger_answers():
		_open_medicine_offer()
		return true
	if _at_medicine():
		medicine_crate.visible = false
		quest_manager.progress_objective(String(MEDICINE_ID), "interact", "medicine_echo_crate")
		return true
	if _at_dockworkers():
		_open_medicine_choice()
		return true
	# Ilo's shore stakes are a separate job from the offshore dive.
	var ilo := _faction_npc("ilo")
	if is_instance_valid(ilo) and _near(ilo):
		if not _recently_declined(&"nets_offer") and _can_offer_nets() or GameState.campaign_state.get_quest_stage(NETS_ID) == &"ilo_nets_brief":
			_open_nets_offer()
			return true
		if GameState.campaign_state.get_quest_stage(NETS_ID) == &"ilo_nets_return":
			_complete_nets()
			return true
	if GameState.campaign_state.get_quest_stage(NETS_ID) == &"nursery_nets":
		var closest := _nearest_net()
		if closest >= 0:
			nursery_nets[closest].hide()
			nets_destroyed += 1
			var mask := int(GameState.story_state.get_flag(SHORE_NET_MASK, 0))
			GameState.story_state.set_flag(SHORE_NET_MASK, mask | (1 << closest))
			GameState.story_state.set_flag(&"nursery_nets_destroyed", nets_destroyed)
			if nets_destroyed >= 3:
				quest_manager.progress_objective(String(NETS_ID), "interact", "nursery_nets")
			return true
	return false


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not (event is InputEventKey):
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		if dialogue_mode.ends_with("_offer"):
			_declined_at[dialogue_mode] = Time.get_ticks_msec()
		_close_dialogue()
		return
	match dialogue_mode:
		&"letter_offer", &"medicine_offer", &"nets_offer", &"message":
			if key in [KEY_ENTER, KEY_SPACE]:
				_accept_or_close()
		&"letter_reveal":
			if key == KEY_1:
				_resolve_letter_reveal(true)
			elif key == KEY_2:
				_resolve_letter_reveal(false)
		&"medicine_choice":
			if key == KEY_1:
				_resolve_medicine(true)
			elif key == KEY_2:
				_resolve_medicine(false)
		&"mara_delivery":
			if key in [KEY_ENTER, KEY_SPACE]:
				quest_manager.progress_objective(String(LETTER_ID), "talk", "mara_letter_delivery")
				_close_dialogue()


func _accept_or_close() -> void:
	if dialogue_mode == &"letter_offer" and (GameState.campaign_state.get_quest_stage(LETTER_ID) == &"ironsides_letter_accept" or quest_manager.accept_quest(LETTER_DATA)):
		quest_manager.progress_objective(String(LETTER_ID), "talk", "ironsides_letter_accept")
		GameState.story_state.set_flag(&"ironsides_letter_carrying", true)
	elif dialogue_mode == &"medicine_offer" and (GameState.campaign_state.get_quest_stage(MEDICINE_ID) == &"ledger_medicine_brief" or quest_manager.accept_quest(MEDICINE_DATA)):
		quest_manager.progress_objective(String(MEDICINE_ID), "talk", "ledger_medicine_brief")
		if is_instance_valid(medicine_crate):
			medicine_crate.visible = true
	elif dialogue_mode == &"nets_offer" and (GameState.campaign_state.get_quest_stage(NETS_ID) == &"ilo_nets_brief" or quest_manager.accept_quest(NETS_DATA)):
		quest_manager.progress_objective(String(NETS_ID), "talk", "ilo_nets_brief")
		for net in nursery_nets:
			if is_instance_valid(net):
				net.visible = true
	_close_dialogue()


func _open_letter_offer() -> void:
	dialogue_mode = &"letter_offer"
	_show(
		"SGT. \"IRONSIDES\" VANE",
		"This is not for the Crown. Seal it yourself if you must. My sister and I have not shared a table in years. Leave this in Mara's hands. Do not put my name on it unless she forces the truth out of you.",
		"[Enter] Accept A LETTER WITHOUT A NAME"
	)


func _open_mara_delivery() -> void:
	dialogue_mode = &"mara_delivery"
	_show(
		"MARA VANE",
		"A sealed letter with no mark. That is either a threat or a coward. Give it here.\n\n…Ink I know. Hand I know. He still writes like a man who expects orders to be obeyed.",
		"[Enter] Let her finish reading"
	)


func _open_letter_reveal() -> void:
	dialogue_mode = &"letter_reveal"
	_show(
		"MARA VANE",
		"Did he send you, or am I meant to pretend the sea delivered this?",
		"He asked you to keep his name out of it.",
		["1  NAME IRONSIDES AS THE SENDER", "2  KEEP HIS SECRET"]
	)


func _resolve_letter_reveal(name_sender: bool) -> void:
	if GameState.campaign_state.get_quest_stage(LETTER_ID) != &"letter_reveal_choice":
		return
	if name_sender:
		GameState.story_state.set_flag(&"ironsides_letter_revealed", true)
		GameState.story_state.adjust_morality(5, "named_ironsides_to_mara")
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "named_ironsides_to_mara")
	else:
		GameState.story_state.set_flag(&"ironsides_letter_secret_kept", true)
		GameState.story_state.adjust_morality(5, "kept_ironsides_secret")
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "kept_ironsides_secret")
	GameState.story_state.set_flag(&"ironsides_letter_carrying", false)
	quest_manager.progress_objective(String(LETTER_ID), "choice", "letter_reveal_choice")
	_show_message(
		"LETTER DELIVERED",
		"Mara folds the paper twice. \"Tell him—no. He already knows I know.\"" if name_sender else "Mara folds the paper twice. \"You will not say. Then you did one decent thing for someone who is not you.\""
	)


func _open_medicine_offer() -> void:
	dialogue_mode = &"medicine_offer"
	_show(
		"THE LEDGER",
		"Fever is walking Port Royal's docks. This crate will cool it—or buy three times its weight in private coin. Same medicine you once chose over at a wreck. I am curious whether the sea taught you anything.",
		"[Enter] Accept SAME CHEST, HIGHER STAKES"
	)


func _open_medicine_choice() -> void:
	dialogue_mode = &"medicine_choice"
	_show(
		"PORT ROYAL — DOCKWORKERS' FEVER WARD",
		"Dockworkers wait with rags and empty cups. A quiet buyer waits two doors down with a heavy purse.",
		"You chose who got the medicine once before, at the wreck.",
		["1  GIVE THE MEDICINE TO THE DOCKWORKERS", "2  SELL IT FOR PROFIT"]
	)


func _resolve_medicine(to_workers: bool) -> void:
	if to_workers:
		GameState.story_state.adjust_morality(20, "medicine_echo_dockworkers")
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "medicine_echo_dockworkers")
		var rep := GameState.campaign_state.modify_reputation(&"merchants", 10)
		Events.reputation_changed.emit("merchants", rep)
		GameState.story_state.set_flag(&"medicine_echo_outcome", "dockworkers")
		GameState.gold += 40
		Events.gold_changed.emit(40)
	else:
		GameState.story_state.adjust_morality(-20, "medicine_echo_profit")
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "medicine_echo_profit")
		var smuggler_rep := GameState.campaign_state.modify_reputation(&"smugglers", 15)
		Events.reputation_changed.emit("smugglers", smuggler_rep)
		GameState.story_state.set_flag(&"medicine_echo_outcome", "profit")
		GameState.gold += 280
		Events.gold_changed.emit(280)
	quest_manager.progress_objective(String(MEDICINE_ID), "choice", "medicine_echo_choice")
	_show_message("THE CHEST IS GONE", "The Ledger will hear which way the chest went. Some cargo never leaves a mark on the ledger—only on the captain.")


func _open_nets_offer() -> void:
	dialogue_mode = &"nets_offer"
	_show(
		"MATRIARCH ILO TANOA",
		"Three nets are staked on the shore southeast of here. Cut them on foot. Leave the poacher breathing. The young fish need a clear path from the beach to the outer reef.",
		"[Enter] Accept LEAVE THE SMALL ONES"
	)


func _complete_nets() -> void:
	# QuestManager pays the gold and standing defined in the quest resource.
	if not quest_manager.progress_objective(String(NETS_ID), "talk", "ilo_nets_return"):
		return
	GameState.story_state.adjust_morality(10, "nursery_nets_spared_poacher")
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "nursery_nets_spared_poacher")
	_show_message("NURSERY CLEARED", "Ilo nods once. \"The small fish will fill the larger nets later. You understood the order of things.\"")


func _can_offer_letter() -> bool:
	if GameState.campaign_state.is_quest_active(LETTER_ID) or GameState.campaign_state.is_quest_complete(LETTER_ID):
		return false
	return GameState.campaign_state.is_lesson_done(&"combat")


func _can_offer_medicine() -> bool:
	if GameState.campaign_state.is_quest_active(MEDICINE_ID) or GameState.campaign_state.is_quest_complete(MEDICINE_ID):
		return false
	return GameState.campaign_state.is_quest_complete(&"the_smugglers_toll")


func _can_offer_nets() -> bool:
	if GameState.campaign_state.is_quest_active(NETS_ID) or GameState.campaign_state.is_quest_complete(NETS_ID):
		return false
	return GameState.campaign_state.is_quest_complete(&"kin_beneath_the_waves")


func _mentor(lesson_id: StringName) -> Node3D:
	var mentors = world.get_node_or_null("MentorDirector")
	if mentors == null:
		return null
	var map: Dictionary = mentors.get("mentors") if mentors.get("mentors") != null else {}
	return map.get(lesson_id) as Node3D


func _faction_npc(key: String) -> Node3D:
	var faction = world.get_node_or_null("FactionQuestDirector")
	if faction == null:
		return null
	return faction.get(key) as Node3D


func _recently_declined(id: StringName) -> bool:
	return _declined_at.has(id) and Time.get_ticks_msec() - int(_declined_at[id]) < DECLINE_COOLDOWN_MSEC


func _spawn_medicine_props() -> void:
	medicine_crate = MEDICINE_SCENE.instantiate() as Node3D
	medicine_crate.name = "MedicineEchoCrate"
	world.add_child(medicine_crate)
	var fishing: Node3D = world.get_fishing_activity_for_island("tortuga") if world.has_method("get_fishing_activity_for_island") else null
	if is_instance_valid(fishing):
		medicine_crate.global_position = fishing.global_position + Vector3(2.2, 0.01, -1.2)
	else:
		medicine_crate.global_position = _ground("tortuga", Vector3(50.0, 0.0, 4.0))
	medicine_crate.visible = false
	_add_prompt(medicine_crate, "FEVER MEDICINE\n[E] COLLECT", Vector3.UP * 1.7)
	dockworkers_spot = CharacterFactory.spawn(
		world,
		"FeverDockworkers",
		"Character_Pirate_First_Mate_01",
		_ground("port_royal", Vector3(18.0, 0.0, 6.0)),
		"FEVER WARD\n[E] DECIDE"
	)
	if is_instance_valid(dockworkers_spot):
		dockworkers_spot.set_interaction_available(false)


func _spawn_nursery_nets() -> void:
	var offsets: Array[Vector3] = [
		Vector3(28.0, 0.0, 20.0),
		Vector3(32.0, 0.0, 16.0),
		Vector3(28.0, 0.0, 14.0),
	]
	for index in offsets.size():
		var net := NET_SCENE.instantiate() as Node3D
		net.name = "NurseryNet%02d" % (index + 1)
		world.add_child(net)
		net.global_position = _ground("cannibal_cay", offsets[index])
		net.scale = Vector3.ONE * 0.85
		net.visible = false
		_add_prompt(net, "ILLEGAL NET\n[E] CUT", Vector3.UP * 2.2)
		nursery_nets.append(net)


func _restore_state() -> void:
	nets_destroyed = int(GameState.story_state.get_flag(&"nursery_nets_destroyed", 0))
	if GameState.campaign_state.get_quest_stage(MEDICINE_ID) == &"medicine_echo_crate" and is_instance_valid(medicine_crate):
		medicine_crate.visible = true
	if GameState.campaign_state.get_quest_stage(NETS_ID) == &"nursery_nets":
		# Older saves only recorded a count and hid the first N stakes.
		var legacy := (1 << clampi(nets_destroyed, 0, nursery_nets.size())) - 1
		var mask := int(GameState.story_state.get_flag(SHORE_NET_MASK, legacy))
		GameState.story_state.set_flag(SHORE_NET_MASK, mask)
		for index in nursery_nets.size():
			if is_instance_valid(nursery_nets[index]):
				nursery_nets[index].visible = (mask & (1 << index)) == 0


func _update_prompts() -> void:
	# MentorDirector owns the shared Ironsides label, including his letter.
	var available: bool = not dialogue_open and not world.is_key_taken_before(self)
	var mara := world.get_node_or_null("MaraVane") as Node3D
	if is_instance_valid(mara) and mara.has_method("set_interaction_available"):
		var letter_stage := GameState.campaign_state.get_quest_stage(LETTER_ID)
		if letter_stage in [&"mara_letter_delivery", &"letter_reveal_choice"] and _near(mara) and not dialogue_open:
			mara.set_interaction_available(true)
	var ledger := _faction_npc("ledger")
	if is_instance_valid(ledger) and ledger.has_method("set_interaction_available"):
		if _ledger_answers():
			ledger.set_interaction_available(not dialogue_open)
	_set_prompt(medicine_crate, available and _at_medicine())
	if is_instance_valid(dockworkers_spot) and dockworkers_spot.has_method("set_interaction_available"):
		dockworkers_spot.set_interaction_available(available and _at_dockworkers())
	var ilo := _faction_npc("ilo")
	if is_instance_valid(ilo) and ilo.has_method("set_interaction_available"):
		if not _recently_declined(&"nets_offer") and _can_offer_nets() or GameState.campaign_state.get_quest_stage(NETS_ID) in [&"ilo_nets_brief", &"ilo_nets_return"]:
			ilo.set_interaction_available(_near(ilo) and not dialogue_open)
	var nearest := _nearest_net() if available else -1
	for index in nursery_nets.size():
		_set_prompt(nursery_nets[index], index == nearest)


func _set_prompt(node: Node3D, available: bool) -> void:
	if not is_instance_valid(node):
		return
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and _near(node) and not dialogue_open


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground(island_id: String, local: Vector3) -> Vector3:
	var island := world.islands.get(island_id) as Island
	if island == null or island.builder == null or island.builder.terrain_generator == null:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.02, local.z)


func _add_prompt(parent: Node3D, text: String, local_position: Vector3) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = local_position
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 32
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "SideStoryDialogue"
	add_child(dialogue_panel)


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
	if dialogue_panel:
		dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
