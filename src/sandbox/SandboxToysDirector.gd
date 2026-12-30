class_name SandboxToysDirector
extends Node

## Drinking contest, parrot, ship races, crow's-nest dive. Plank is on World prize UI.

const Catalog := preload("res://src/sandbox/SandboxToysCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const PARROT_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Parrot_01.tscn")

const DIVE_HEIGHT := 4.2
const INTERACT_RANGE := 4.0
const DRINK_CALLS: Array[String] = ["SLAM", "SWIG", "TOAST"]
const DRINK_CHOICES: Array[String] = ["1  SLAM", "2  SWIG", "3  TOAST"]
const TESS_BEATEN_DAY := &"tess_beaten_day"
const DRINK_STAKE := 10

const TAVERN_HOST_CHARACTER := "Character_Female_Wench_01"
var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var tavern_host: StoryNPC
var race_host: StoryNPC
var parrot_node: Node3D
var _drunk_timer: float = 0.0
var _drinks: int = 0
var _hits: int = 0
var _call := 0
var _round_time_left := 0.0
var _rng := RandomNumberGenerator.new()
const Course := preload("res://src/ship/BuoyCourse.gd")
var course: Course
var _parrot_squawk_timer: float = 20.0
var _has_dived := false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	course = Course.new()
	add_child(course)
	course.setup(world)
	_build_dialogue()
	_spawn_hosts()
	_restore_parrot()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _near(race_host) or (_near(tavern_host) and not world.is_captain_fighting())


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _near(tavern_host) and not world.is_captain_fighting():
		_open_drinking()
		return true
	if _near(race_host):
		_open_race()
		return true
	return false


func is_active() -> bool:
	return dialogue_open or _drunk_timer > 0.0


func _process(delta: float) -> void:
	for host: Node3D in [tavern_host, race_host]:
		if is_instance_valid(host):
			host.set_interaction_available(_near(host) and not dialogue_open and not (host == tavern_host and world.is_captain_fighting()))
	if dialogue_mode in [&"drink_offer", &"drink_round"] and world.is_captain_fighting():
		_break_up_drinking()
	if dialogue_mode == &"drink_round":
		_round_time_left -= delta
		if _round_time_left <= 0.0:
			_answer_drink_call(-1)
	if _drunk_timer > 0.0:
		_drunk_timer -= delta
		_apply_drunk_wobble()
		if _drunk_timer <= 0.0:
			_clear_drunk_wobble()
	_parrot_squawk_timer -= delta
	if _parrot_squawk_timer <= 0.0 and bool(GameState.story_state.get_flag(&"has_parrot", false)):
		_parrot_squawk_timer = 28.0 + float(absi(Time.get_ticks_msec()) % 20)
		_squawk_rumor()
	_follow_parrot()
	_check_crows_dive(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	match dialogue_mode:
		&"drink_offer":
			if key in [KEY_ENTER, KEY_SPACE]:
				_start_drinking()
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				_close()
				get_viewport().set_input_as_handled()
		&"drink_round":
			if key in [KEY_1, KEY_2, KEY_3]:
				_answer_drink_call(key - KEY_1)
				get_viewport().set_input_as_handled()
		&"race_offer":
			if key in [KEY_1, KEY_2]:
				_close()
				course.enter("race" if key == KEY_1 else "solo")
				get_viewport().set_input_as_handled()
			elif key == KEY_3 and not world.player_aboard and not bool(GameState.story_state.get_flag(&"has_parrot", false)):
				_buy_parrot()
				get_viewport().set_input_as_handled()
			elif key in [KEY_2, KEY_3, KEY_ESCAPE]:
				_close()
				get_viewport().set_input_as_handled()
		&"message":
			if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
				_close()
				get_viewport().set_input_as_handled()
	if key == KEY_ESCAPE and dialogue_open:
		_close()
		get_viewport().set_input_as_handled()


func _spawn_hosts() -> void:
	var tortuga = world.islands.get("tortuga") as Island
	if tortuga == null:
		return
	var center: Vector3 = tortuga.get_settlement_center_world() if tortuga.has_method("get_settlement_center_world") else tortuga.global_position
	tavern_host = CharacterFactory.spawn(
		world, "DrinkingHost", TAVERN_HOST_CHARACTER,
		center + tortuga.global_basis * Vector3(6.0, 0.0, -4.0),
		"TANKARD TESS\n[E] DRINKING CONTEST",
	)
	race_host = CharacterFactory.spawn(
		world, "RaceHost", "Character_Female_Pirate_01",
		center + tortuga.global_basis * Vector3(-8.0, 0.0, 10.0),
		"BUOY RINA\n[E] SHIP RACE",
	)
	# Parrot vendor uses race host secondary if no parrot.
	if race_host and not bool(GameState.story_state.get_flag(&"has_parrot", false)):
		pass


func _open_drinking() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if int(GameState.story_state.get_flag(TESS_BEATEN_DAY, -1)) == world.day_night.completed_cycles:
		dialogue_mode = &"message"
		dialogue_panel.show_message("TANKARD TESS", "‘You drank me off my own stool. Let a girl sleep it off and try me tomorrow.’", "[Enter] Leave")
		return
	dialogue_mode = &"drink_offer"
	dialogue_panel.show_message(
		"TANKARD TESS",
		"Four rounds. I shout SLAM, SWIG or TOAST and you answer before the cup lands. Three right of four takes 45 gold. Ten to sit down, and they stay down if you leave early.",
		"[Enter] Drink  •  [Esc] Walk away",
	)


func _start_drinking() -> void:
	if GameState.gold < DRINK_STAKE:
		dialogue_mode = &"message"
		dialogue_panel.show_message("NO STAKE", "Ten gold buys the first cup.", "[Enter] Leave")
		return
	GameState.gold -= DRINK_STAKE
	Events.gold_changed.emit(-DRINK_STAKE)
	_drinks = 0
	_hits = 0
	_show_drink_round()


## Blades are out: the contest ends unplayed, and a stake already down comes back.
func _break_up_drinking() -> void:
	if dialogue_mode == &"drink_round":
		GameState.gold += DRINK_STAKE
		Events.gold_changed.emit(DRINK_STAKE)
		Events.toast_requested.emit("TANKARD TESS", "The fight breaks up the contest. Your stake comes back.")
	_close()


func _show_drink_round() -> void:
	dialogue_mode = &"drink_round"
	_call = _rng.randi_range(0, DRINK_CALLS.size() - 1)
	_round_time_left = Catalog.drink_time_limit(_drinks)
	dialogue_panel.show_message(
		"ROUND %d" % (_drinks + 1),
		"The room tilts. The table yells %s!" % DRINK_CALLS[_call],
		"Quick now. Every cup leaves you less time.",
		DRINK_CHOICES,
	)


func _answer_drink_call(answer: int) -> void:
	if answer == _call:
		_hits += 1
	_drinks += 1
	if _drinks >= Catalog.DRINK_ROUNDS:
		_finish_drinking()
	else:
		_show_drink_round()


func _finish_drinking() -> void:
	var won: bool = Catalog.drinking_won(_hits, Catalog.DRINK_HITS_TO_WIN - 1)
	if won:
		GameState.story_state.set_flag(TESS_BEATEN_DAY, world.day_night.completed_cycles)
	var pay: int = Catalog.drinking_payout(won)
	if pay > 0:
		GameState.gold += pay
		Events.gold_changed.emit(pay)
	_drunk_timer = 60.0
	GameState.story_state.set_flag(&"drinking_contests", int(GameState.story_state.get_flag(&"drinking_contests", 0)) + 1)
	GameState.story_state.set_flag(&"last_drinking_won", won)
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"DRINKING CONTEST",
		("You win! +%dG. The table cheers your name." % pay) if won else "You lose the stake and the horizon. Legs disagree with the deck.",
		"[Enter] Stagger out",
	)


func _apply_drunk_wobble() -> void:
	if not is_instance_valid(world.player):
		return
	var pivot := world.player.get_node_or_null("CameraPivot") as Node3D
	if pivot == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	pivot.rotation.z = sin(t * 3.1) * 0.035


func _clear_drunk_wobble() -> void:
	if not is_instance_valid(world.player):
		return
	var pivot := world.player.get_node_or_null("CameraPivot") as Node3D
	if pivot != null:
		pivot.rotation.z = 0.0


func _open_race() -> void:
	var best := float(GameState.story_state.get_flag(&"buoy_best", 0.0))
	var pitch := "The Narrows. Sail east through gold, then three blue gates within 100 seconds. Beat Redwake for a gold pennant. X retires a run. Reloading resets the clock and gates."
	if best > 0:
		pitch += "\nPersonal best %.2f s." % best
	var choices: Array[String] = ["1  RACE REDWAKE", "2  TIME TRIAL"]
	if not world.player_aboard and not GameState.story_state.get_flag(&"has_parrot", false):
		choices.append("3  BUY PARROT 80G")
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"race_offer"
	dialogue_panel.show_message("BUOY RINA", pitch, "Free entry  •  Esc close", choices)

func _buy_parrot() -> void:
	if GameState.gold < 80:
		dialogue_mode = &"message"
		dialogue_panel.show_message("TOO POOR", "Eighty gold. The bird knows its price.", "[Enter] Leave")
		return
	GameState.gold -= 80
	Events.gold_changed.emit(-80)
	GameState.story_state.set_flag(&"has_parrot", true)
	_spawn_parrot()
	dialogue_mode = &"message"
	dialogue_panel.show_message("PARROT", "It perches. It judges. It will squawk rumors unprompted.", "[Enter] Leave")


func _spawn_parrot() -> void:
	if is_instance_valid(parrot_node):
		return
	if not PARROT_SCENE:
		GameState.story_state.set_flag(&"parrot_asset_gap", true)
		return
	parrot_node = PARROT_SCENE.instantiate() as Node3D
	if parrot_node == null:
		return
	parrot_node.name = "ShoulderParrot"
	world.add_child(parrot_node)
	parrot_node.scale = Vector3.ONE * 0.55


func _restore_parrot() -> void:
	if bool(GameState.story_state.get_flag(&"has_parrot", false)):
		_spawn_parrot()


func _follow_parrot() -> void:
	if not is_instance_valid(parrot_node) or not is_instance_valid(world.player):
		return
	var host: Node3D = world.player
	if world.player_aboard and is_instance_valid(world.player_ship):
		host = world.player_ship
	var t := Time.get_ticks_msec() / 1000.0
	# Perch / short fly loop.
	var fly := sin(t * 1.7) * 0.35
	parrot_node.global_position = host.global_position + host.global_transform.basis * Vector3(0.35, 1.75 + fly, 0.1)


func _squawk_rumor() -> void:
	var lines: Array[String] = [
		"Squawk! Black sails west of Perdita!",
		"Squawk! Dicehand Miri cheats left-handed!",
		"Squawk! Coldwater lanterns after midnight!",
		"Squawk! Crown heat smells like rope!",
	]
	if world.myth_director and world.myth_director.has_method("get_active_rumor_lines"):
		for line in world.myth_director.get_active_rumor_lines():
			lines.append("Squawk! %s" % line)
	var idx := int(Time.get_ticks_msec() / 1000) % lines.size()
	GameState.story_state.set_flag(&"parrot_last_squawk", lines[idx])
	Events.toast_requested.emit("PARROT", lines[idx])


func _check_crows_dive(_delta: float) -> void:
	if not is_instance_valid(world.player) or not is_instance_valid(world.player_ship):
		return
	if world.player_aboard:
		return
	# Dive: player leaves ship from high Y into deep water.
	if world.player.global_position.y < -0.2 and world.player.is_swimming:
		var mast_top := world.player_ship.global_position.y + DIVE_HEIGHT
		var from_height := float(GameState.story_state.get_flag(&"crows_last_height", 0.0))
		if from_height >= mast_top - 0.5:
			_resolve_dive(true)
			GameState.story_state.set_flag(&"crows_last_height", 0.0)
	elif world.player_aboard == false and world.player.global_position.y > world.player_ship.global_position.y + 3.5:
		# Track height when near mast
		if world.player.global_position.distance_to(world.player_ship.global_position) < 8.0:
			GameState.story_state.set_flag(&"crows_last_height", world.player.global_position.y)


func try_crows_nest_climb_mark() -> void:
	if world.player_aboard and is_instance_valid(world.player_ship):
		GameState.story_state.set_flag(&"crows_last_height", world.player_ship.global_position.y + DIVE_HEIGHT)


func _resolve_dive(from_mast: bool) -> void:
	if _has_dived:
		return
	# Shallow if near island
	var shallow := false
	for island_value in world.islands.values():
		var island := island_value as Island
		if world.player.global_position.distance_to(island.global_position) < 45.0:
			shallow = true
			break
	var result: Dictionary = Catalog.dive_shallow_penalty() if shallow else Catalog.dive_clean_bonus()
	if int(result.damage) > 0 and world.player.has_method("take_damage"):
		world.player.take_damage(int(result.damage), null)
	else:
		GameState.story_state.set_flag(&"crows_dive_clean", int(GameState.story_state.get_flag(&"crows_dive_clean", 0)) + 1)
		Events.toast_requested.emit("HIGH DIVE", String(result.log))
	GameState.story_state.set_flag(&"crows_dive_log", String(result.log))
	_has_dived = true


func _near(node: Node3D) -> bool:
	if not is_instance_valid(node) or not is_instance_valid(world.player):
		return false
	return world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "SandboxToysDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
