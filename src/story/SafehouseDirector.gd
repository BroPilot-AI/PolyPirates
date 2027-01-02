class_name SafehouseDirector
extends Node

## Owned lofts: Port Royal after Shipwright's Debt; Tortuga after Smuggler's Toll.

const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const ChestLid := preload("res://src/campaign/ChestLid.gd")
const LOFT_LID := preload("res://src/campaign/loft_lid.tres")
const CHEST_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn")
const BED_SCENE := preload("res://Assets/models/props/loft_bed.tscn")
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const SIGN_SCENE := preload("res://Assets/models/props/notice_board.tscn")
## Buries the post feet so a board never floats on a slope.
const BOARD_SINK := 0.09
const INTERACT_RANGE := 3.8
## The only board with a clerk who takes cargo.
const CARGO_TOWN := "PORT ROYAL"

var world: WorldGame
var loft: Node3D
var rest_marker: Node3D
var chest: Node3D
var notice_board: Node3D
var tortuga_notice: Node3D
var caretaker: StoryNPC
var tortuga_loft: Node3D
var tortuga_rest: Node3D
var tortuga_chest: Node3D
var tortuga_keeper: StoryNPC
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _lids: Dictionary[StringName, AnimationPlayer] = {}
var _active_stash_key: StringName = &"safehouse_stash_gold"
## The purse as the open chest shows it.
var _shown_purse := 0
## The postings on the open board. The day may turn while he reads.
var _posted: Array[StringName] = []


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_loft()
	_spawn_tortuga_loft()
	_restore()


func is_unlocked() -> bool:
	return GameState.campaign_state.is_quest_complete(&"shipwrights_debt") \
		or bool(GameState.story_state.get_flag(&"safehouse_port_royal", false))


func is_tortuga_unlocked() -> bool:
	return GameState.campaign_state.is_quest_complete(&"the_smugglers_toll") \
		or bool(GameState.story_state.get_flag(&"safehouse_tortuga", false))


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _get_nearest_place() != null


## The one place that shows its key and answers it.
func _get_nearest_place() -> Node3D:
	var places: Array[Node3D] = [notice_board, tortuga_notice]
	if is_tortuga_unlocked():
		places.append_array([tortuga_rest, tortuga_chest, tortuga_keeper])
	if is_unlocked():
		places.append_array([rest_marker, chest, caretaker])
	var nearest: Node3D = null
	for place in places:
		if _near(place) and (nearest == null or _get_distance(place) < _get_distance(nearest)):
			nearest = place
	return nearest


func _get_distance(place: Node3D) -> float:
	return world.player.global_position.distance_to(place.global_position)


func try_interact() -> bool:
	if dialogue_open:
		return true
	match _get_nearest_place():
		null: return false
		notice_board: _open_notice_board(CARGO_TOWN)
		tortuga_notice: _open_notice_board("TORTUGA")
		tortuga_rest: _rest_at(&"tortuga")
		tortuga_chest: _open_chest(&"safehouse_tortuga_stash")
		tortuga_keeper: _talk_tortuga_keeper()
		rest_marker: _rest_at(&"port_royal")
		chest: _open_chest(&"safehouse_stash_gold")
		caretaker: _talk_caretaker()
	return true


func is_active() -> bool:
	return dialogue_open


func get_objective_text() -> String:
	if is_unlocked() or is_tortuga_unlocked():
		return "OWNED LOFTS — REST OR STOW COIN"
	return ""


func get_status_text() -> String:
	var bits: Array[String] = []
	if is_unlocked():
		bits.append("Port Royal loft • stash %dG" % int(GameState.story_state.get_flag(&"safehouse_stash_gold", 0)))
	if is_tortuga_unlocked():
		bits.append("Tortuga loft • stash %dG" % int(GameState.story_state.get_flag(&"safehouse_tortuga_stash", 0)))
	if bits.is_empty():
		return "Settle Rooke's debt for a Port Royal loft; finish the Ledger's first run for a Tortuga room."
	return "  •  ".join(bits)


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	# Wages at midnight change the purse while the chest stands open.
	if dialogue_open and dialogue_mode == &"chest" and _shown_purse != GameState.gold:
		_open_chest(_active_stash_key)
	var unlocked := is_unlocked()
	var nearest: Node3D = null if world.is_key_taken_before(self) else _get_nearest_place()
	if is_instance_valid(loft):
		loft.visible = unlocked
	if is_instance_valid(caretaker):
		caretaker.visible = unlocked
		caretaker.set_interaction_available(caretaker == nearest and not dialogue_open)
	for place: Node3D in [rest_marker, chest, notice_board, tortuga_notice, tortuga_rest, tortuga_chest]:
		_set_prompt(place, place == nearest)
	var t_unlocked := is_tortuga_unlocked()
	if is_instance_valid(tortuga_loft):
		tortuga_loft.visible = t_unlocked
	if is_instance_valid(tortuga_keeper):
		tortuga_keeper.visible = t_unlocked
		tortuga_keeper.set_interaction_available(tortuga_keeper == nearest and not dialogue_open)


func _rest_at(site: StringName) -> void:
	if is_instance_valid(world.player):
		world.player.heal(999)
		world.player.current_breath = world.player.max_breath
		if world.player.stats and world.player.stats.has_method("restore_stamina_full"):
			world.player.stats.restore_stamina_full()
	GameState.story_state.set_flag(&"safehouse_last_rest_cycle", world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0)
	var drop := WantedHourCatalog.apply_rest(&"tortuga_loft" if site == &"tortuga" else &"port_royal_loft")
	if site == &"tortuga":
		_show(VoyageDialogue.line(&"safehouse_rest_at"), "Health, breath, and stamina restored.  Heat -%d." % drop)
	else:
		_show(VoyageDialogue.line(&"safehouse_rest_at_2"), "Health, breath, and stamina restored.  Heat -%d." % drop)


func _open_chest(stash_key: StringName) -> void:
	if dialogue_mode != &"chest" or _active_stash_key != stash_key:
		if dialogue_mode == &"chest":
			ChestLid.move(_lids.get(_active_stash_key), false, 2.0)
		ChestLid.move(_lids.get(stash_key), true, 2.0)
	_active_stash_key = stash_key
	_shown_purse = GameState.gold
	var stash := int(GameState.story_state.get_flag(stash_key, 0))
	dialogue_open = true
	dialogue_mode = &"chest"
	dialogue_panel.present(VoyageDialogue.render(&"safehouse_chest", {"choices": ["1  DEPOSIT 50G" if GameState.gold >= 50 else "1  50G NEEDED TO DEPOSIT", "2  WITHDRAW ALL" if stash > 0 else "2  NOTHING TO WITHDRAW", "3  LEAVE"]}), "Stash %dG  •  purse %dG" % [stash, GameState.gold])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_notice_board(town: String) -> void:
	var title := "%s NOTICE BOARD" % town
	var hub = world.get_node_or_null("TortugaHubDirector")
	var contracts = hub.rotating_contracts if hub and hub.get("rotating_contracts") != null else null
	if contracts == null:
		_show(VoyageDialogue.render(&"safehouse_notice_board", {"speaker": title}), "Come back when the ink is dry.")
		return
	if contracts.get_active_id() != &"":
		_open_active_posting(contracts, title, town == CARGO_TOWN and contracts.can_turn_in_shipping())
		return
	var rotation: Array = contracts.get_rotation()
	var choices: Array[String] = []
	var body_lines: Array[String] = []
	_posted.clear()
	for index in mini(3, rotation.size()):
		var entry: Dictionary = rotation[index]
		choices.append("%d  %s (%dG)" % [index + 1, String(entry.title), int(entry.reward)])
		body_lines.append("%s — %s" % [String(entry.title), String(entry.summary)])
		_posted.append(StringName(entry.id))
	dialogue_mode = &"notices"
	dialogue_open = true
	dialogue_panel.present(VoyageDialogue.live(title, "\n".join(body_lines) if not body_lines.is_empty() else "No postings.", choices), contracts.get_status_text())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_active_posting(contracts: RotatingContractSystem, title: String, can_deliver: bool) -> void:
	var choices: Array[String] = ["ABANDON THIS POSTING", "KEEP IT"]
	if can_deliver:
		var entry := contracts.get_active_entry()
		choices.push_front("HAND OVER %d %s" % [int(entry.amount), ItemDatabase.get_item_name(String(entry.target)).to_upper()])
	for index in choices.size():
		choices[index] = "%d  %s" % [index + 1, choices[index]]
	dialogue_mode = &"delivery" if can_deliver else &"posting"
	dialogue_open = true
	dialogue_panel.present(VoyageDialogue.live(title, contracts.get_active_text(), choices), "Abandoning it forfeits the pay.")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A board that takes his cargo has the hand-over first, before abandon and keep.
func _answer_active_posting(index: int) -> void:
	var answer := index if dialogue_mode == &"delivery" else index + 1
	var hub = world.get_node_or_null("TortugaHubDirector")
	if answer > 1 or hub == null or hub.get("rotating_contracts") == null:
		_close()
		return
	if answer == 0:
		if hub.rotating_contracts.try_turn_in_shipping():
			_show(VoyageDialogue.line(&"safehouse_answer_active_posting"), "[Enter] Leave")
		else:
			_show(VoyageDialogue.line(&"safehouse_answer_active_posting_2"), "[Enter] Leave")
		return
	hub.rotating_contracts.abandon()
	dialogue_mode = &""
	_show(VoyageDialogue.line(&"safehouse_answer_active_posting_3"), "[Enter] Leave")


func _accept_notice(index: int) -> void:
	var hub = world.get_node_or_null("TortugaHubDirector")
	var contracts = hub.rotating_contracts if hub and hub.get("rotating_contracts") != null else null
	if contracts == null:
		_close()
		return
	if index < 0 or index >= _posted.size():
		_close()
		return
	if contracts.accept(_posted[index]):
		_show(VoyageDialogue.render(&"safehouse_accept_notice", {"body": String(contracts.get_active_entry().summary)}), "Tracked in the Captain's Log.")
	else:
		_show(VoyageDialogue.line(&"safehouse_accept_notice_2"), contracts.get_status_text())


func _talk_caretaker() -> void:
	GameState.story_state.set_flag(&"safehouse_port_royal", true)
	_show(VoyageDialogue.line(&"safehouse_talk_caretaker"), "The key is yours.")


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"notices" and key in [KEY_1, KEY_2, KEY_3]:
		_accept_notice(key - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if (dialogue_mode == &"posting" and key in [KEY_1, KEY_2]) or (dialogue_mode == &"delivery" and key in [KEY_1, KEY_2, KEY_3]):
		_answer_active_posting(key - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"chest":
		if key == KEY_1:
			_deposit(50)
		elif key == KEY_2:
			_withdraw_all()
		elif key in [KEY_3, KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_close()
		get_viewport().set_input_as_handled()
		return
	if key in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
		_close()
	get_viewport().set_input_as_handled()


func _deposit(amount: int) -> void:
	if GameState.gold < amount:
		_show(VoyageDialogue.line(&"safehouse_deposit"), "Need %dG." % amount)
		return
	GameState.gold -= amount
	var stash := int(GameState.story_state.get_flag(_active_stash_key, 0)) + amount
	GameState.story_state.set_flag(_active_stash_key, stash)
	Events.gold_changed.emit(-amount)
	_show(VoyageDialogue.render(&"safehouse_deposit_2", {"values": stash}), "It will be there when you return.")


func _withdraw_all() -> void:
	var stash := int(GameState.story_state.get_flag(_active_stash_key, 0))
	if stash <= 0:
		_show(VoyageDialogue.line(&"safehouse_withdraw_all"), "Deposit coin first.")
		return
	GameState.gold += stash
	GameState.story_state.set_flag(_active_stash_key, 0)
	Events.gold_changed.emit(stash)
	_show(VoyageDialogue.render(&"safehouse_withdraw_all_2", {"values": stash}), "The box is empty.")


func _spawn_loft() -> void:
	var island := world.islands.get("port_royal") as Island
	if island == null:
		return
	loft = Node3D.new()
	loft.name = "PortRoyalSafehouse"
	world.add_child(loft)
	loft.global_position = _ground(&"port_royal", Vector3(22.0, 0.0, -18.0))
	rest_marker = BED_SCENE.instantiate() as Node3D
	rest_marker.name = "LoftRest"
	loft.add_child(rest_marker)
	rest_marker.position = Vector3(0.0, 0.0, 0.0)
	_add_prompt(rest_marker, "LOFT BED\n[E] REST")
	_add_canopy(loft, preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Tent_01.tscn"))
	chest = CHEST_SCENE.instantiate() as Node3D
	chest.name = "LoftChest"
	loft.add_child(chest)
	chest.position = Vector3(2.2, 0.0, 0.8)
	chest.scale = Vector3.ONE * 0.85
	_lids[&"safehouse_stash_gold"] = ChestLid.attach(chest, LOFT_LID)
	_add_prompt(chest, "LOFT CHEST\n[E] STASH")
	caretaker = CharacterFactory.spawn(world, "MrsCrowley", "Character_Female_Wench_01", loft.global_position + Vector3(-2.0, 0.0, 1.5), "MRS. CROWLEY\n[E] TALK")
	notice_board = SIGN_SCENE.instantiate() as Node3D
	notice_board.name = "PortRoyalNoticeBoard"
	world.add_child(notice_board)
	notice_board.global_position = _ground(&"port_royal", Vector3(8.0, 0.0, 6.0)) + Vector3.DOWN * BOARD_SINK
	notice_board.rotation.y = PI / 2.0  # papers toward the dock
	_add_prompt(notice_board, "NOTICE BOARD\n[E] POSTINGS", 2.7)
	loft.visible = false
	SolidWhenVisible.apply(loft)
	if is_instance_valid(caretaker):
		caretaker.visible = false


func _spawn_tortuga_loft() -> void:
	if world.islands.get("tortuga") == null:
		return
	tortuga_loft = Node3D.new()
	tortuga_loft.name = "TortugaSafehouse"
	world.add_child(tortuga_loft)
	tortuga_loft.global_position = _ground(&"tortuga", Vector3(-6.0, 0.0, 12.0))
	tortuga_rest = BED_SCENE.instantiate() as Node3D
	tortuga_rest.name = "TortugaRest"
	tortuga_loft.add_child(tortuga_rest)
	_add_prompt(tortuga_rest, "TORTUGA BED\n[E] REST")
	_add_canopy(tortuga_loft, preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Tent_03.tscn"))
	tortuga_chest = CHEST_SCENE.instantiate() as Node3D
	tortuga_chest.name = "TortugaChest"
	tortuga_loft.add_child(tortuga_chest)
	tortuga_chest.position = Vector3(1.8, 0.0, 0.6)
	tortuga_chest.scale = Vector3.ONE * 0.8
	_lids[&"safehouse_tortuga_stash"] = ChestLid.attach(tortuga_chest, LOFT_LID)
	_add_prompt(tortuga_chest, "TORTUGA CHEST\n[E] STASH")
	tortuga_keeper = CharacterFactory.spawn(
		world, "DicehandLandlord", "Character_Pirate_Seaman_01",
		tortuga_loft.global_position + Vector3(-1.8, 0.0, 1.2),
		"LANDLORD GRIN\n[E] TALK"
	)
	tortuga_notice = SIGN_SCENE.instantiate() as Node3D
	tortuga_notice.name = "TortugaNoticeBoard"
	world.add_child(tortuga_notice)
	tortuga_notice.global_position = _ground(&"tortuga", Vector3(4.0, 0.0, 8.0)) + Vector3.DOWN * BOARD_SINK
	tortuga_notice.rotation.y = PI / 2.0
	_add_prompt(tortuga_notice, "NOTICE BOARD\n[E] POSTINGS", 2.7)
	tortuga_loft.visible = false
	SolidWhenVisible.apply(tortuga_loft)
	if is_instance_valid(tortuga_keeper):
		tortuga_keeper.visible = false


## Sailcloth on posts over the bed.
func _add_canopy(parent: Node3D, scene: PackedScene) -> void:
	var canopy := scene.instantiate() as Node3D
	canopy.name = "Canopy"
	parent.add_child(canopy)


func _talk_tortuga_keeper() -> void:
	GameState.story_state.set_flag(&"safehouse_tortuga", true)
	_show(VoyageDialogue.line(&"safehouse_talk_tortuga_keeper"), "The berth is yours.")


func _restore() -> void:
	if is_unlocked() and is_instance_valid(loft):
		loft.visible = true
		if is_instance_valid(caretaker):
			caretaker.visible = true
	if is_tortuga_unlocked() and is_instance_valid(tortuga_loft):
		tortuga_loft.visible = true
		if is_instance_valid(tortuga_keeper):
			tortuga_keeper.visible = true


func _ground(island_id: StringName, local: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	if island == null or island.builder == null:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.02, local.z)


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) \
		and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _add_prompt(parent: Node3D, text: String, height: float = 1.6) -> void:
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * height
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 26
	prompt.outline_size = 7
	prompt.no_depth_test = true
	prompt.text = text
	prompt.visible = false
	parent.add_child(prompt)


func _set_prompt(node: Node3D, available: bool) -> void:
	if not is_instance_valid(node):
		return
	var prompt := node.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = available and not dialogue_open


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close)
	dialogue_panel.choice_selected.connect(_on_choice_selected)


func _on_choice_selected(index: int) -> void:
	if dialogue_mode == &"notices":
		_accept_notice(index)
	elif dialogue_mode in [&"posting", &"delivery"]:
		_answer_active_posting(index)
	elif index == 0:
		_deposit(50)
	elif index == 1:
		_withdraw_all()
	else:
		_close()


func _show(entry: DialogueLine, hint: String) -> void:
	dialogue_open = true
	# A message without answers: 1 must not deposit again.
	dialogue_mode = &""
	dialogue_panel.present(entry, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	if dialogue_mode == &"chest":
		ChestLid.move(_lids.get(_active_stash_key), false, 2.0)
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
