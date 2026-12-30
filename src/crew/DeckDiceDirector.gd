class_name DeckDiceDirector
extends Node

## Joinable Liar's Dice on deck while anchored. Reuses Tortuga pure dice math;
## small stakes nudge flavor lines only (no loyalty stat writes).

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TortugaHub := preload("res://src/story/TortugaHubDirector.gd")
const BARREL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Barrel_01.tscn")
## Across and along the deck, on the level part of the hatch.
const PROP_SPOT := Vector2(0.35, -2.2)
const CUP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Cup_01.tscn")
const INTERACT_RANGE := 3.2
const STAKE := 10

const CREW_OPPONENTS: Array[Dictionary] = [
	{"id": &"nell_finch", "name": "Nell Finch", "win_line": "Nell: Keep your powder dry and your dice wet.", "lose_line": "Nell: I'll take that gold. Guns need oil."},
	{"id": &"coop_barrett", "name": "Coop Barrett", "win_line": "Coop: Fair cups. Bad stew later if you sulk.", "lose_line": "Coop: Into the pot fund. Someone has to eat."},
	{"id": &"nyx_marrow", "name": "Nyx Marrow", "win_line": "Nyx: Luck is a wind. Don't name it home.", "lose_line": "Nyx: The ship keeps what you can't hold."},
	{"id": &"cutter_sails", "name": "Cutter Sails", "win_line": "Cutter: Wind lied; dice didn't. Play again.", "lose_line": "Cutter: Chart your losses. Then reef them."},
]

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var dice_prop: Node3D
var _round := 0
var _player_dice: Array[int] = []
var _crew_dice: Array[int] = []
var _bid_quantity := 3
var _bid_face := 3
var _opponent: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _prompt: Label3D


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_prop()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not _can_play():
		return false
	if not _near_prop():
		return false
	_open_round()
	return true


func is_active() -> bool:
	return dialogue_open


func get_prompt_text() -> String:
	if not _can_play() or not _near_prop():
		return ""
	return "F  Deck dice with the company (%dg)" % STAKE


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(dice_prop):
		return
	if is_instance_valid(world.player_ship):
		dice_prop.global_position = world.player_ship.to_global(Vector3(PROP_SPOT.x, world.player_ship.get_deck_y_offset(PROP_SPOT.y), PROP_SPOT.y))
		dice_prop.global_rotation = world.player_ship.global_rotation
	# Leaving the table costs nothing.
	if dialogue_open and _is_in_danger():
		_close()
	if is_instance_valid(_prompt):
		_prompt.visible = _can_play() and _near_prop() and not dialogue_open
		if _prompt.visible:
			_prompt.text = "F  Deck dice"
			_prompt.global_position = dice_prop.global_position + Vector3(0.0, 1.4, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"dice" and key in [KEY_1, KEY_2, KEY_3]:
		_resolve([&"call", &"raise", &"exact"][key - KEY_1])
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"result" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _can_play() -> bool:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return false
	if not world.player_ship.is_anchored or _is_in_danger():
		return false
	if not world.get_open_dialogue_directors().is_empty():
		return false
	var crew = world.crew_duty_system
	if crew == null or not crew.has_method("get_recruited_ids"):
		return false
	return not _pick_opponent().is_empty()


## The company has better things to do than dice: a fight, a leak or a fire on board.
func _is_in_danger() -> bool:
	var ship := world.player_ship
	return world.checkpoint_keeper.is_fighting() or ship.breach_count > 0 or ship.get_fire_size() > 0.0


func _near_prop() -> bool:
	if not is_instance_valid(dice_prop) or not is_instance_valid(world.player):
		return false
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	return tracker.global_position.distance_to(dice_prop.global_position) <= INTERACT_RANGE + 4.0


func _spawn_prop() -> void:
	dice_prop = Node3D.new()
	dice_prop.name = "DeckDiceProp"
	world.add_child(dice_prop)
	var barrel := BARREL_SCENE.instantiate() as Node3D
	barrel.scale = Vector3(0.45, 0.45, 0.45)
	var cup := CUP_SCENE.instantiate() as Node3D
	cup.position.y = 0.48
	for prop in [barrel, cup]:
		# A solid barrel riding the ship shoves her hull under water.
		world._disable_visual_collisions(prop)
		dice_prop.add_child(prop)
	_prompt = Label3D.new()
	_prompt.name = "DeckDicePrompt"
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 18
	_prompt.outline_size = 6
	_prompt.no_depth_test = true
	_prompt.modulate = Color(1.0, 0.9, 0.65)
	_prompt.visible = false
	dice_prop.add_child(_prompt)


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "DeckDiceDialogue"
	world.add_child(dialogue_panel)


func _pick_opponent() -> Dictionary:
	var crew = world.crew_duty_system
	var recruited: Array = crew.get_recruited_ids() as Array
	var pool: Array[Dictionary] = []
	for entry in CREW_OPPONENTS:
		if entry.id in recruited or StringName(entry.id) in recruited:
			pool.append(entry)
	if pool.is_empty():
		return {}
	return pool[_round % pool.size()]


func _is_aboard(opponent: Dictionary) -> bool:
	return StringName(opponent.id) in world.crew_duty_system.get_recruited_ids()


func _deal() -> void:
	var deal := TortugaHub.deal_liars_dice(_rng)
	_player_dice = deal.player
	_crew_dice = deal.house
	_bid_quantity = deal.quantity
	_bid_face = deal.face


func _open_round() -> void:
	if GameState.gold < STAKE:
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refuse_thin_purse()
		return
	# Leaving the table costs nothing, so the same cups wait until they are answered.
	if _player_dice.is_empty() or not _is_aboard(_opponent):
		_opponent = _pick_opponent()
		_deal()
		_round += 1
	dialogue_mode = &"dice"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var body := "%s rattles five dice under a tar cup.\n\nYour dice: %s\n%s bids %d dice showing %d (ones are wild)." % [
		String(_opponent.name),
		str(_player_dice),
		String(_opponent.name),
		_bid_quantity,
		_bid_face,
	]
	dialogue_panel.show_message(
		"DECK DICE — %s" % String(_opponent.name).to_upper(),
		body,
		"Your answer stakes %d gold.  [Esc] Leave" % STAKE,
		["1  CALL LIAR", "2  RAISE", "3  EXACT"],
	)


func _refuse_thin_purse() -> void:
	dialogue_mode = &"result"
	dialogue_panel.show_message("DECK DICE", "Ten gold buys a cup. Your purse is thin as hardtack.", "[Enter] Leave")


func _resolve(response: StringName) -> void:
	# Wages can empty the purse while the cups are out.
	if GameState.gold < STAKE:
		_refuse_thin_purse()
		return
	# So can a payday empty the other stool.
	if not _is_aboard(_opponent):
		dialogue_mode = &"result"
		dialogue_panel.show_message("DECK DICE", "%s has left the company. The cups stay down, and your gold stays with you." % _opponent.name, "[Enter] Leave the cups")
		_player_dice = []
		return
	var result := TortugaHub.get_liars_dice_result(_player_dice, _crew_dice, _bid_quantity, _bid_face, response)
	var won := result.begins_with("WIN")
	var flavor := String(_opponent.win_line if won else _opponent.lose_line)
	var winnings := STAKE if won else -STAKE
	GameState.gold += winnings
	Events.gold_changed.emit(winnings)
	GameState.story_state.set_flag(&"deck_dice_last_result", "win" if won else "loss")
	GameState.story_state.set_flag(
		&"deck_dice_rounds",
		int(GameState.story_state.get_flag(&"deck_dice_rounds", 0)) + 1
	)
	# Flavor only — no loyalty stat mutation.
	dialogue_mode = &"result"
	dialogue_panel.show_message(
		"DECK DICE",
		"%s\nCrew dice: %s\n\n%s" % [result, str(_crew_dice), flavor],
		"[Enter] Leave the cups",
	)
	_player_dice = []


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
