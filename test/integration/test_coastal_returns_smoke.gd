extends SceneTree
## Alternate outcomes and returning to a changed world. This smoke stages the
## objectives that the coastal E2E covers through movement and interaction.

const Driver := preload("res://test/e2e/E2EDriver.gd")
var driver: Driver
var world
var coast
var state


func _initialize() -> void:
	call_deferred("_run")


func _open() -> void:
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	for frame in 35:
		await physics_frame
	world = current_scene
	coast = world.coastal_director


func _run() -> void:
	# The headless 64 by 64 viewport is smaller than the chart margins.
	root.size = Vector2i(1152, 648)
	driver = Driver.new(self)
	state = root.get_node("GameState")
	state.campaign_state = load("res://src/campaign/CampaignState.gd").new()
	state.story_state = load("res://src/story/StoryState.gd").new()
	for key in [&"opening_complete", &"crew_nyx_marrow", &"encounter_bottle_chart", &"encounter_survivor_saved"]:
		state.story_state.set_flag(key, true)
	await _open()
	driver.expect(coast.targets().size() == 2, "both sea leads restored on the chart")
	await driver.tap_key(KEY_M)
	driver.expect(world.get_node("WorldMap").is_open, "open chart with both markers")
	driver.expect(world.get_node("WorldMap")._map_rect.has_area(), "both markers have a drawable chart")
	await driver.tap_key(KEY_M)
	var journal: String = world.get_node("PirateLogbook")._journal_text()
	driver.expect(journal.contains("Under the Third Rib") and journal.contains("A Light at Leeward Grave"), "journal names both routes")
	coast._advance(coast.RIB, &"recover_case")
	await _tow_by_launch()
	driver.expect(is_instance_valid(coast.witness), "Finn joins Edda after both rescues")
	await driver.wait_until(func(): return is_instance_valid(coast.jocelyn), 120, "courier's list opened")
	await _talk(coast.sailor)
	driver.expect(coast.panel.body.text.contains("Finn"), "Edda disputes Finn's account")
	await driver.tap_key(KEY_ENTER)
	await _talk(coast.jocelyn)
	await driver.tap_key(KEY_1)
	driver.expect(coast._done(coast.RIB), "public delivery")
	coast._accept(coast.REEF)
	world.player.global_position = coast.nets[1].global_position
	await driver.wait_until(func(): return coast.marker.visible, 120, "a crewmate marks a cork")
	driver.expect(absf(coast.marker.position.x - coast.nets[1].position.x) < 0.01, "marks the closest net")
	for i in 3:
		state.story_state.set_flag(coast.CUT, (1 << (i + 1)) - 1)
		coast._advance(coast.REEF, &"cut_nets")
	await _talk(coast.netter)
	await driver.tap_key(KEY_2)
	await _talk(world.faction_quest_director.ilo)
	driver.expect(coast.panel.body.text.contains("gear") and coast._done(coast.REEF), "Ilo responds to seized gear")
	await driver.tap_key(KEY_ENTER)
	var gold := int(state.gold)
	await _open()
	journal = world.get_node("PirateLogbook")._journal_text()
	driver.expect("Navy now patrols" in journal and "seized the nets" in journal, "coastal decisions survive reopening")
	driver.expect(not is_instance_valid(coast.collector) and coast._guard != null and not coast._guard.living().is_empty(), "patrol persists in place of collector")
	driver.expect(not coast.chest.visible and not is_instance_valid(coast.pilot), "case stays gone and public choice keeps shortcut locked")
	driver.expect(is_instance_valid(coast.witness) and not is_instance_valid(coast.rescue), "rescue stays complete")
	driver.expect(coast.nets.all(func(net): return not net.visible), "no nets regrow")
	driver.expect(coast.get_children().filter(func(node): return node.get_script() == load("res://src/world/AmbientFishSchool.gd")).size() == 3, "fish return to all three clearings")
	driver.expect(coast.targets().is_empty(), "finished routes clear from chart")
	await _talk(coast.sailor)
	await driver.tap_key(KEY_ENTER)
	driver.expect(int(state.gold) == gold, "revisiting Edda pays nothing")
	await driver.finish("COASTAL_RETURNS", world)
	preload("res://src/audio/GameExit.gd").request(self, 0 if driver.failures.is_empty() else 1)


func _tow_by_launch() -> void:
	var boat: CharacterBody3D = world.harbor_craft_director.boats[0]
	boat.global_position = coast.rescue.start - Vector3.RIGHT * 6
	boat.global_rotation.y = -PI / 2
	world.player.global_position = boat.global_position + Vector3.BACK * 2
	await driver.tap_key(KEY_E)
	driver.expect(world.harbor_craft_director.aboard == boat, "board launch by the wreck")
	Input.action_press(&"move_forward")
	await driver.wait_until(func(): return is_instance_valid(coast.sailor), 900, "towed by harbor launch")
	Input.action_release(&"move_forward")
	await driver.tap_key(KEY_E)


func _talk(actor: Node3D) -> void:
	if not driver.expect(is_instance_valid(actor), "the contact exists"):
		return
	world.player.global_position = actor.global_position + Vector3.RIGHT
	world.player.velocity = Vector3.ZERO
	for frame in 5:
		await physics_frame
	await driver.tap_key(KEY_E)
	driver.expect(coast.dialogue_open, "talk to %s" % actor.name)
