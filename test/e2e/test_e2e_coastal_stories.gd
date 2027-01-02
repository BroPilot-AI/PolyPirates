extends SceneTree
## Stage long crossings, then exercise the real prompts, player input, boat,
## quest manager and disk save. Use a disposable user-data directory.

const Driver := preload("res://test/e2e/E2EDriver.gd")
var driver: Driver
var world
var coast
var state
var saves


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	driver = Driver.new(self)
	state = root.get_node("GameState")
	state.campaign_state = load("res://src/campaign/CampaignState.gd").new()
	state.story_state = load("res://src/story/StoryState.gd").new()
	state.story_state.set_flag(&"opening_complete", true)
	saves = load("res://src/saves/SaveManager.gd").new()
	if saves.slot_exists(0):
		printerr("E2E_COASTAL_STORIES requires empty save data. Run through test/e2e/run_all.gd.")
		saves.free()
		preload("res://src/audio/GameExit.gd").request(self, 1)
		return
	change_scene_to_file("res://src/main.tscn")
	await _bind()
	await _case_first()
	if is_instance_valid(coast.jocelyn):
		await _deliver()
	await _nursery()
	await _rescue()
	saves.free()
	await driver.finish("E2E_COASTAL_STORIES", world)
	preload("res://src/audio/GameExit.gd").request(self, 0 if driver.failures.is_empty() else 1)


func _bind() -> void:
	await scene_changed
	for frame in 45:
		await physics_frame
	world = current_scene
	coast = world.coastal_director


func _stage(at: Vector3) -> void:
	world.player.global_position = at
	world.player.velocity = Vector3.ZERO
	for frame in 5:
		await physics_frame
	await process_frame


func _press(text: String) -> void:
	var prompt: Dictionary = world.guidance.get_best_interact()
	driver.expect(String(prompt.get("text", "")).contains(text), "expected %s, got %s at %s" % [text, prompt, world.player.global_position])
	await driver.tap_key(KEY_E)
	driver.expect(world.last_interaction_handler == &"coastal", "coastal interaction owns E for " + text)


func _case_first() -> void:
	var here: Vector3 = coast.chest.global_position
	var cloth: Vector3 = coast.chest.get_node("../BlueSleeve").global_position
	driver.expect(cloth.y > 1.0 and cloth.y < 3.0 and cloth.distance_to(here) < 7, "sleeve stays on the third timber")
	await _stage(Vector3(cloth.x, 0, cloth.z))  # where the quest says to dive
	await driver.tap_key(KEY_E)
	driver.expect(coast.chest.visible, "surface interaction cannot take the case")
	await driver.hold_action(&"swim_down", 35)
	await driver.hold_action(&"jump", 65)
	driver.expect(coast.chest.visible, "leaving for air keeps the case")
	Input.action_press(&"swim_down")
	await driver.wait_until(func(): return world.player.global_position.y < -2.9, 200, "reached the third rib")
	Input.action_release(&"swim_down")
	await _press("BRASS CASE")
	driver.expect(not coast.chest.visible, "found the case before either bottle")
	await driver.hold_action(&"jump", 110)
	driver.expect(coast._stage(coast.RIB) == &"return_receipts", "surfacing reveals the list")
	state.story_state.set_flag(&"encounter_bottle_chart", true)
	coast.sync_leads()
	driver.expect(coast._stage(coast.RIB) == &"return_receipts", "second lead does not reset progress")
	driver.milestone("dove twice, recovered the case first and read the list")


func _deliver() -> void:
	saves.save_game(0)
	await _stage(coast.jocelyn.global_position + Vector3.RIGHT)
	await _press("JOCELYN")
	await driver.tap_key(KEY_1)
	driver.expect(coast._done(coast.RIB) and coast._guard != null and not coast._guard.living().is_empty(), "posting brings a patrol")
	driver.expect(not is_instance_valid(coast.collector), "collector leaves the street")
	driver.expect(saves.load_into_new_scene(0, self), "load the saved return")
	await _bind()
	driver.expect(coast._stage(coast.RIB) == &"return_receipts" and not coast.chest.visible, "saved case survives a scene change")
	if not is_instance_valid(coast.jocelyn):
		return
	load("res://src/turf/TurfLedger.gd").set_holder(coast.QUAYS, &"player")
	await driver.wait_until(func(): return coast._owner == &"player", 150, "lookout summons Jocelyn")
	await _stage(coast.jocelyn.global_position + Vector3.RIGHT)
	await _press("JOCELYN")
	await driver.tap_key(KEY_ESCAPE)
	driver.expect(not coast._done(coast.RIB), "closing the offer keeps the evidence")
	await _press("JOCELYN")
	await driver.tap_key(KEY_2)
	driver.expect(coast._done(coast.RIB) and is_instance_valid(coast.pilot), "quiet return unlocks pilot")
	if is_instance_valid(coast.pilot):
		await _press("PILOT TO GLASS")
		await driver.tap_key(KEY_1)
		driver.expect(coast._near(coast.pilot, 4), "reached the sandbar")
		await _press("PILOT TO KING")
		await driver.tap_key(KEY_1)
		driver.expect(coast._near(coast.jocelyn, 4), "free passage back")
	driver.milestone("both deliveries, ownership change, saved return and pilot round trip")


func _nursery() -> void:
	await _stage(world.faction_quest_director.ilo.global_position + Vector3.RIGHT)
	await _press("FLOATS")
	await driver.tap_key(KEY_2)
	driver.expect(coast._stage(coast.REEF) == &"", "declining leaves the offer available")
	await _press("FLOATS")
	await driver.tap_key(KEY_1)
	for i in [2, 0, 1]:
		var at: Vector3 = coast.nets[i].global_position
		await _stage(Vector3(at.x, 0, at.z))
		await driver.tap_key(KEY_E)
		driver.expect(not coast._cut(i), "a surface interaction cannot cut a net")
		await _stage(at)
		await _press("CUT NET")
		await driver.tap_key(KEY_E)
		driver.expect(coast._cut(i) and not coast.nets[i].visible, "net removed")
		if i == 2:
			saves.save_game(0)
			driver.expect(saves.load_into_new_scene(0, self), "load partial nursery")
			await _bind()
			driver.expect(coast._cut(2) and not coast._cut(0) and not coast._cut(1), "individual nets restored")
			driver.expect(is_instance_valid(coast.pilot), "pilot survives a reload")
			driver.expect(state.campaign_state.get_quest_objective_progress(coast.REEF, 0) == 1, "no double count")
	await _stage(coast.netter.global_position + Vector3.RIGHT * 1.8)
	await _press("NETTER")
	await driver.tap_key(KEY_1)
	await _stage(world.faction_quest_director.ilo.global_position + Vector3.RIGHT)
	await _press("TELL ILO")
	driver.expect(coast._done(coast.REEF) and coast.panel.body.text.contains("factor"), "Ilo acknowledges restraint")
	await driver.tap_key(KEY_ENTER)
	var journal: String = world.get_node("PirateLogbook")._journal_text()
	driver.expect("free passage" in journal and "let the netter go" in journal, "journal remembers both choices")
	driver.milestone("declined, returned, cut three nets across a reload and reported to Ilo")


func _rescue() -> void:
	var origin: Vector3 = coast.rescue.start
	var dinghy = world.dinghy_director
	await dinghy.restore({"position": origin - Vector3.RIGHT * 2, "heading": -PI / 2, "rowing": true})
	await driver.wait_until(func(): return coast.rescue.remaining > 0, 120, "signal starts tow")
	saves.save_game(0)
	if not driver.expect(saves.load_into_new_scene(0, self), "load interrupted tow"):
		return
	await _bind()
	dinghy = world.dinghy_director
	driver.expect(dinghy.aboard_dinghy and coast._stage(coast.LIGHT) == &"tow_sailor", "reload restores rower without rescue credit")
	await driver.wait_until(func(): return coast.rescue.remaining > 0, 120, "rope catches again at the lamp")
	dinghy.dinghy_body.global_position.z += 7
	await driver.wait_until(func(): return coast.rescue.remaining == 0, 60, "line slips")
	driver.expect(coast._stage(coast.LIGHT) == &"tow_sailor", "missed channel is recoverable")
	dinghy.dinghy_body.global_position = origin - Vector3.RIGHT * 6
	for frame in 4:
		await process_frame
	Input.action_press(&"move_forward")
	await driver.wait_until(func(): return coast._stage(coast.LIGHT) == &"hear_sailors", 950, "rowed the raft clear")
	Input.action_release(&"move_forward")
	await driver.tap_key(KEY_E)
	if is_instance_valid(coast.sailor):
		coast.sailor.queue_free()
		await process_frame
		await driver.wait_until(func(): return is_instance_valid(coast.sailor) and not coast.sailor.is_queued_for_deletion(), 150, "Edda returns if removed before hand-in")
		await _stage(coast.sailor.global_position + Vector3.RIGHT)
		await _press("TALK TO EDDA")
		await driver.tap_key(KEY_ENTER)
		driver.expect(coast._done(coast.LIGHT), "met the rescued sailor on land")
		driver.milestone("missed the channel, rowed a second tow and found Edda in Tortuga")
