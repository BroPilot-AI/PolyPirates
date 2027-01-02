extends SceneTree

## Conversations share the screen, the pad and the helm with everything else: Mara keeps the
## Talk button, no answer is given by accident, and nobody sails off or drowns in a wager.

const E2EDriver := preload("res://test/e2e/E2EDriver.gd")

var failures: Array[String] = []
var world: Node
var driver: RefCounted
var state: Node


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("TALKS_SMOKE: %s" % message)


func _run() -> void:
	driver = E2EDriver.new(self)
	state = root.get_node("GameState")
	state.begin_new_game()
	change_scene_to_file("res://src/main.tscn")
	await _wait(30)
	world = current_scene
	await _wake_beside_mara()
	await _return_to_mara()
	await _roll_dice_on_deck()
	await _sink_during_a_wager()
	await _walk_out_of_a_shop()
	await _fall_in_a_shop()
	await _load_a_save_from_1_0()
	print("TALKS_SMOKE: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	preload("res://src/audio/GameExit.gd").request(self, 0 if failures.is_empty() else 1)


func _wake_beside_mara() -> void:
	var story: Node = world.story_director
	var rooke: Label3D = world.campaign_director.shipyard.prompt
	_expect(story.dialogue_open and story.mission_stage == &"wash_ashore", "Mara speaks first")
	_expect(not rooke.visible, "Rooke's prompt stays away while Mara speaks")
	await _pause_over_mara()
	await _pad(JOY_BUTTON_X)
	_expect(story.dialogue_open and story.mission_stage == &"meet_mara", "the Talk button goes on with Mara")
	await _pad(JOY_BUTTON_X)
	_expect(story.dialogue_open and not world.campaign_director.dialogue_open, "her question stays open")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(story.mission_stage == &"meet_mara", "looking at an answer does not give it")
	_expect(_focus_text().begins_with("2"), "the second answer is chosen, not %s" % _focus_text())
	await _pause_over_mara()
	_expect(_focus_text().begins_with("2"), "and still after a pause, not %s" % _focus_text())
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_A)
	_expect(state.story_state.get_flag(&"medicine_choice", "") == "dockworkers", "A gives the chosen answer")


func _pause_over_mara() -> void:
	var dialog: Control = world.story_director.dialog
	await _pad(JOY_BUTTON_START)
	_expect(paused and not dialog.is_visible_in_tree(), "the pause menu hides what Mara says")
	await _pad(JOY_BUTTON_START)
	_expect(not paused and dialog.is_visible_in_tree(), "and it is back afterwards")


func _return_to_mara() -> void:
	var story: Node = world.story_director
	var rooke: Label3D = world.campaign_director.shipyard.prompt
	await _wait(10)
	for scavenger: String in ["starter_enemy", "starter_melee_enemy"]:
		await driver.wait_until(func() -> bool: return is_instance_valid(world.get(scavenger)), 200, scavenger)
		world.get(scavenger).take_damage(10000, world.player)
		await _wait(10)
	world.player.global_position = story.mara.global_position + Vector3(0.5, 0.1, 0.0)
	await _wait(8)
	_expect(story.mission_stage == &"return_to_mara", "both scavengers are down")
	_expect(story.mara.prompt.visible, "Mara offers to talk")
	_expect(not rooke.visible, "Rooke does not offer what E will not do")
	await driver.tap_key(KEY_E)
	await driver.tap_key(KEY_ENTER)
	await _wait(8)
	_expect(state.campaign_state.get_quest_stage(&"letters_of_marque") == &"choose_patron", "she has the letters of marque")
	_expect(story.mara.prompt.visible and not rooke.visible, "and still offers to talk")


func _roll_dice_on_deck() -> void:
	state.story_state.set_flag(&"crew_nell_finch", true)
	state.gold = 70
	var dock: Node3D = world.starter_dock
	world.player.global_position = dock.to_global(Vector3(world.DOCK_MODULE_SPACING * 2.0, 0.15, 0.0))
	await _wait(8)
	await driver.tap_key(KEY_E)
	_expect(world.player_aboard, "aboard")
	var ship: Node3D = world.player_ship
	var dice: Node = world.deck_dice_director
	await driver.tap_key(KEY_X)
	await driver.tap_key(KEY_F)
	_expect(dice.dialogue_open and ship.is_anchored, "the cups are out at anchor")
	var side: int = ship.active_broadside
	await driver.tap_key(KEY_X)
	await driver.tap_key(KEY_Q)
	await driver.tap_key(KEY_W, 40)
	_expect(ship.is_anchored and is_zero_approx(ship.current_sail) and ship.active_broadside == side, "the helm rests while he answers")

	# The purse can empty while the cups wait: wages are paid at any time.
	state.gold = 3
	var cups: Array = dice._player_dice.duplicate()
	await driver.tap_key(KEY_1)
	_expect(state.gold == 3, "he cannot stake what he does not have, purse %d" % state.gold)
	_expect(dice._player_dice == cups, "the cups wait")
	await driver.tap_key(KEY_ESCAPE)
	state.gold = 70


func _sink_during_a_wager() -> void:
	var dice: Node = world.deck_dice_director
	world._checkpoint("test")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(dice.dialogue_open, "a new wager")
	world.player_ship.take_damage(100000, null)
	await _wait(50)
	var death: Control = world._death_panel
	_expect(death != null and death.is_visible_in_tree(), "the death screen is up")
	_expect(not dice.dialogue_open and state.gold == 70, "the wager is off and costs nothing")
	_expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless", "the mouse is free")
	await _pad(JOY_BUTTON_START)
	_expect(world.pause_menu.is_open() and not death.is_visible_in_tree(), "Pause stands alone")
	await _pad(JOY_BUTTON_START)
	_expect(death.is_visible_in_tree(), "and the death screen comes back")
	await _wait(30)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_expect(world._autosave_menu != null and world._autosave_menu.is_open() and not death.is_visible_in_tree(), "the checkpoints stand alone")
	await _pad(JOY_BUTTON_B)
	_expect(death.is_visible_in_tree(), "and lead back")
	world._continue_after_death()
	await _wait(10)


## Nobody sells to a captain who has left the counter.
func _walk_out_of_a_shop() -> void:
	var armoury: Node = world.armoury_director
	await _open_armoury()
	world.player.global_position += Vector3(0.6, 0.0, 0.0)
	await _wait(8)
	_expect(armoury.dialogue_open, "a step along the counter keeps the shop open")
	world.player.global_position += Vector3(30.0, 1.0, 0.0)
	await _wait(8)
	_expect(not armoury.dialogue_open and not armoury.shop_layer.visible, "the shop closes when he walks off")
	await driver.tap_key(KEY_1)
	_expect(state.gold == 2000, "and sells nothing, purse %d" % state.gold)
	var safehouse: Node = world.safehouse_director
	world.player.global_position = armoury.legal_vendor.global_position + Vector3(1.3, 0.2, 0.0)
	safehouse._open_chest(&"safehouse_stash_gold")
	await _wait(8)
	_expect(safehouse.dialogue_open, "a talk that opened by itself stays")
	safehouse._close()


func _fall_in_a_shop() -> void:
	var armoury: Node = world.armoury_director
	await _open_armoury()
	world.player.take_damage(9999, null)
	await _wait(50)
	_expect(world._death_panel.is_visible_in_tree() and not armoury.dialogue_open, "the death screen stands alone")
	world._continue_after_death()
	await _wait(10)
	_expect(not armoury.shop_layer.visible, "the shop does not come back on the beach")
	await driver.tap_key(KEY_1)
	_expect(state.gold == 2000, "and sells nothing there, purse %d" % state.gold)


func _open_armoury() -> void:
	state.gold = 2000
	world.player.global_position = world.armoury_director.legal_vendor.global_position + Vector3(1.3, 0.2, 0.0)
	await _wait(8)
	await driver.tap_key(KEY_E)
	_expect(world.armoury_director.dialogue_open, "the armoury opens")


## 1.0 moored the sloop with her bow to the empty sea, and did not say that she was moored.
func _load_a_save_from_1_0() -> void:
	var manager: Node = load("res://src/saves/SaveManager.gd").new()
	manager.autosave("1.0")
	var data: Resource = manager.get_save_info(0)
	data.ship_heading = PI * 0.5
	data.ship_port = data.PORT_UNKNOWN
	ResourceSaver.save(data, manager.SAVE_DIR + "slot_0" + manager.SAVE_EXT)
	manager.load_into_new_scene(0, self)
	manager.free()
	await _wait(60)
	world = current_scene
	var berth: float = world._berth(0).basis.get_euler().y
	_expect(absf(angle_difference(world.player_ship.rotation.y, berth)) < 0.05, "she lies as in a new game, not at %.2f" % world.player_ship.rotation.y)
	_expect(world.player_ship.is_docked, "and is moored")


func _focus_text() -> String:
	var button := root.gui_get_focus_owner() as Button
	return button.text if button else "nothing"


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(3)


func _wait(frames: int) -> void:
	for frame in range(frames):
		await physics_frame
