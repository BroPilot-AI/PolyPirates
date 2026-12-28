class_name SafehouseDirector
extends Node

## Owned lofts: Port Royal after Shipwright's Debt; Tortuga after Smuggler's Toll.

const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CHEST_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn")
const BED_SCENE := preload("res://Assets/models/props/loft_bed.tscn")
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const SIGN_SCENE := preload("res://Assets/models/props/notice_board.tscn")
## Buries the post feet so a board never floats on a slope.
const BOARD_SINK := 0.09
const INTERACT_RANGE := 3.8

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
var _active_stash_key: StringName = &"safehouse_stash_gold"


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


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _near(notice_board) or _near(tortuga_notice):
		_open_notice_board()
		return true
	if is_tortuga_unlocked():
		if _near(tortuga_rest):
			_rest_at(&"tortuga")
			return true
		if _near(tortuga_chest):
			_open_chest(&"safehouse_tortuga_stash")
			return true
		if _near(tortuga_keeper):
			_talk_tortuga_keeper()
			return true
	if not is_unlocked():
		return false
	if _near(rest_marker):
		_rest_at(&"port_royal")
		return true
	if _near(chest):
		_open_chest(&"safehouse_stash_gold")
		return true
	if _near(caretaker):
		_talk_caretaker()
		return true
	return false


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
	var unlocked := is_unlocked()
	if is_instance_valid(loft):
		loft.visible = unlocked
	if is_instance_valid(caretaker):
		caretaker.visible = unlocked
		caretaker.set_interaction_available(unlocked and _near(caretaker) and not dialogue_open)
	_set_prompt(rest_marker, unlocked and _near(rest_marker))
	_set_prompt(chest, unlocked and _near(chest))
	_set_prompt(notice_board, _near(notice_board) and not dialogue_open)
	_set_prompt(tortuga_notice, _near(tortuga_notice) and not dialogue_open)
	var t_unlocked := is_tortuga_unlocked()
	if is_instance_valid(tortuga_loft):
		tortuga_loft.visible = t_unlocked
	if is_instance_valid(tortuga_keeper):
		tortuga_keeper.visible = t_unlocked
		tortuga_keeper.set_interaction_available(t_unlocked and _near(tortuga_keeper) and not dialogue_open)
	_set_prompt(tortuga_rest, t_unlocked and _near(tortuga_rest))
	_set_prompt(tortuga_chest, t_unlocked and _near(tortuga_chest))


func _rest_at(site: StringName) -> void:
	if is_instance_valid(world.player):
		world.player.heal(999)
		world.player.current_breath = world.player.max_breath
		if world.player.stats and world.player.stats.has_method("restore_stamina_full"):
			world.player.stats.restore_stamina_full()
	GameState.story_state.set_flag(&"safehouse_last_rest_cycle", world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0)
	var drop := WantedHourCatalog.apply_rest(&"tortuga_loft" if site == &"tortuga" else &"port_royal_loft")
	if site == &"tortuga":
		_show("TORTUGA LOFT", "You sleep beside dice and salt. The posts creak like a ship that never sails.", "Health, breath, and stamina restored.  Heat -%d." % drop)
	else:
		_show("PORT ROYAL LOFT", "You sleep under dry sailcloth. Wounds close. Breath returns. The yard hammers below.", "Health, breath, and stamina restored.  Heat -%d." % drop)


func _open_chest(stash_key: StringName) -> void:
	_active_stash_key = stash_key
	dialogue_open = true
	dialogue_mode = &"chest"
	dialogue_panel.show_message(
		"LOFT CHEST",
		"A locked oak box under the bed. Deposit 50G to grow the stash, or withdraw everything if you need the coin.",
		"Stash %dG  •  purse %dG" % [int(GameState.story_state.get_flag(stash_key, 0)), GameState.gold],
		["1  DEPOSIT 50G", "2  WITHDRAW ALL", "3  LEAVE"]
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_notice_board() -> void:
	var hub = world.get_node_or_null("TortugaHubDirector")
	var contracts = hub.rotating_contracts if hub and hub.get("rotating_contracts") != null else null
	if contracts == null:
		_show("PORT ROYAL NOTICE BOARD", "The clerk has not posted the day's work yet.", "Come back when the ink is dry.")
		return
	if contracts.get_active_id() != &"":
		_open_active_posting(contracts)
		return
	var rotation: Array = contracts.get_rotation()
	var choices: Array[String] = []
	var body_lines: Array[String] = []
	for index in mini(3, rotation.size()):
		var entry: Dictionary = rotation[index]
		choices.append("%d  %s (%dG)" % [index + 1, String(entry.title), int(entry.reward)])
		body_lines.append("%s — %s" % [String(entry.title), String(entry.summary)])
	dialogue_mode = &"notices"
	dialogue_open = true
	dialogue_panel.show_message(
		"PORT ROYAL NOTICE BOARD",
		"\n".join(body_lines) if not body_lines.is_empty() else "No postings.",
		contracts.get_status_text(),
		choices
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_active_posting(contracts: RotatingContractSystem) -> void:
	if contracts.try_turn_in_shipping():
		_show("CONTRACT PAID", "Cargo accepted and the posting is struck.", "[Enter] Leave")
		return
	dialogue_mode = &"posting"
	dialogue_open = true
	dialogue_panel.show_message("PORT ROYAL NOTICE BOARD", contracts.get_status_text(), "Abandoning it forfeits the pay.", ["1  ABANDON THIS POSTING", "2  KEEP IT"])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _answer_active_posting(abandon: bool) -> void:
	var hub = world.get_node_or_null("TortugaHubDirector")
	if not abandon or hub == null or hub.get("rotating_contracts") == null:
		_close()
		return
	hub.rotating_contracts.abandon()
	dialogue_mode = &""
	_show("POSTING ABANDONED", "You tear your name off the board. Nobody pays for half a job.", "[Enter] Leave")


func _accept_notice(index: int) -> void:
	var hub = world.get_node_or_null("TortugaHubDirector")
	var contracts = hub.rotating_contracts if hub and hub.get("rotating_contracts") != null else null
	if contracts == null:
		_close()
		return
	var rotation: Array = contracts.get_rotation()
	if index < 0 or index >= rotation.size():
		_close()
		return
	var entry: Dictionary = rotation[index]
	if contracts.accept(StringName(entry.id)):
		_show("POSTING ACCEPTED", String(entry.summary), "Tracked in the Captain's Log.")
	else:
		_show("POSTING BLOCKED", "Finish or abandon the active posting before taking another.", contracts.get_status_text())


func _talk_caretaker() -> void:
	GameState.story_state.set_flag(&"safehouse_port_royal", true)
	_show(
		"MRS. CROWLEY — LOFT KEEPER",
		"Rooke said a captain who settles debts keeps a key. This loft is yours until the Crown burns the street. Rest, stash coin, leave the door unlatched for your crew.",
		"The key is yours."
	)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"notices" and key in [KEY_1, KEY_2, KEY_3]:
		_accept_notice(key - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"posting" and key in [KEY_1, KEY_2]:
		_answer_active_posting(key == KEY_1)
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
		_show("LOFT CHEST", "The box does not take promises. Bring coin.", "Need %dG." % amount)
		return
	GameState.gold -= amount
	var stash := int(GameState.story_state.get_flag(_active_stash_key, 0)) + amount
	GameState.story_state.set_flag(_active_stash_key, stash)
	Events.gold_changed.emit(-amount)
	_show("DEPOSITED", "The lock turns. %dG rests under the loft floor." % stash, "It will be there when you return.")


func _withdraw_all() -> void:
	var stash := int(GameState.story_state.get_flag(_active_stash_key, 0))
	if stash <= 0:
		_show("LOFT CHEST", "Empty boards. Nothing to lift.", "Deposit coin first.")
		return
	GameState.gold += stash
	GameState.story_state.set_flag(_active_stash_key, 0)
	Events.gold_changed.emit(stash)
	_show("WITHDRAWN", "You take %dG back into the purse." % stash, "The box is empty.")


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
	_show(
		"LANDLORD GRIN",
		"The Ledger said a discreet captain earns a quiet berth. Dry canvas above, dry sheets below. Don't ask what the last tenant left under the bed.",
		"The berth is yours."
	)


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
	elif dialogue_mode == &"posting":
		_answer_active_posting(index == 0)
	elif index == 0:
		_deposit(50)
	elif index == 1:
		_withdraw_all()
	else:
		_close()


func _show(title: String, body: String, hint: String) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
