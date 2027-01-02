extends SceneTree
## A floating cargo encounter can coexist with a dive at Bottle Reef.

const Driver := preload("res://test/e2e/E2EDriver.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var driver := Driver.new(self)
	var state = root.get_node("GameState")
	state.campaign_state = load("res://src/campaign/CampaignState.gd").new()
	state.story_state = load("res://src/story/StoryState.gd").new()
	state.story_state.set_flag(&"opening_complete", true)
	state.story_state.set_flag(&"encounter_bottle_chart", true)
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	for frame in 35:
		await physics_frame
	var world = current_scene
	var coast = world.coastal_director
	var sea = world.sea_encounter_director
	var captain = world.player
	var wreck: Vector3 = coast.chest.global_position
	var chart = world.get_node("WorldMap")
	driver.expect(chart.hint().contains("turquoise ring = sea lead"), "the chart explains the bottle's sea lead")
	var legend := ThemeDB.fallback_font.get_multiline_string_size(chart.hint(), HORIZONTAL_ALIGNMENT_CENTER, 640 - 48, chart.HINT_SIZE)
	driver.expect(legend.y + 12.0 < chart.MAP_MARGIN.y, "the full sea-lead key fits a 640 by 360 window")
	var book = world.get_node("PirateLogbook")
	book.open()
	book.select_page(&"standing")
	driver.expect(book.tab_buttons.standing.button_pressed and not book.tab_buttons.cargo.button_pressed
		and book.tab_buttons.standing.has_focus(), "standing owns the active tab and focus")
	book.close()
	driver.expect(coast.has_method("chart_course") and coast.chart_course(wreck + Vector3.RIGHT * 100.0, wreck).contains("100 m @ 270°"),
		"the bottle gives a measured westward course independent of the active mission")
	driver.expect(world.player_ship.get_wind_status_text().contains("° to wind"), "wind angle is relative to the ship")
	var cargo := Vector3(wreck.x + 65.0, 0.0, wreck.z)
	sea._active_id = &"cargo_field"
	sea._make_recovery(cargo, -1)
	captain.global_position = wreck + Vector3.RIGHT
	captain.is_swimming = true
	var bundle: Dictionary = world.guidance.get_objective_bundle()
	driver.expect(bundle.position == wreck and world.get_guidance_waypoint() == wreck, "case and compass agree")
	driver.expect(world.voyage_chart.mode == &"Dive", "dive owns the wreck interaction")
	driver.expect("FREE THE BRASS CASE" in bundle.status, "only offer the case in reach")
	captain.global_position.y = -0.55
	bundle = world.guidance.get_objective_bundle()
	driver.expect("C dive" in bundle.status and "Space rise" in bundle.status and "E take" not in bundle.status, "swim at the sleeve")
	captain.is_swimming = false
	# The active cargo overlay owns the helm until it expires.
	sea._active_id = &""
	world.player_aboard = true
	var ship = world.player_ship
	var berth_before: Vector3 = ship.global_position
	ship.global_position = wreck + Vector3.RIGHT * 30
	var anchored: bool = ship.is_anchored
	for at_anchor in [false, true]:
		ship.is_anchored = at_anchor
		bundle = world.guidance.get_objective_bundle()
		driver.expect(world.voyage_chart.mode == (&"Anchor" if at_anchor else &"Helm"), "chart follows the helm")
		print("REEF helm ", bundle.status)
		driver.expect(("X weigh anchor" in bundle.status) == at_anchor, "sail away after stowing")
		var action := "E launch dinghy" if at_anchor else "E leave ship"
		driver.expect(action in bundle.status and "C dive" not in bundle.status and "take case" not in bundle.status, "one helm action")
	ship.is_anchored = anchored
	ship.global_position = berth_before
	world.player_aboard = false
	world.dinghy_director.aboard_dinghy = true
	bundle = world.guidance.get_objective_bundle()
	driver.expect("E step out" in bundle.status and "C dive" not in bundle.status, "leave dinghy before diving")
	world.dinghy_director.aboard_dinghy = false
	sea._active_id = &"cargo_field"
	captain.is_swimming = true
	captain.global_position = wreck + Vector3.RIGHT
	coast._advance(coast.RIB, &"recover_case")
	bundle = world.guidance.get_objective_bundle()
	var nav = world.get_node("NavigationHUD")
	nav._update_location()
	driver.expect(bundle.position == world.get_guidance_waypoint() and bundle.position.y == 0.0,
		"compass follows ascent above the case")
	driver.expect(not nav.location_label.text.contains("@"), "no compass bearing for a vertical ascent")
	print("REEF ascent ", nav.location_label.text)
	captain.global_position.y = -0.6
	coast._process(0.0)
	# Check the actor overlap at the receipt handoff before taking the boat.
	var customs = world.sandbox_reaction_system
	var officer = customs.customs_post.get_node("CustomsOfficerMercer")
	driver.expect(coast.jocelyn.global_position.distance_to(officer.global_position) > 2.0 and
		coast.jocelyn.global_position.x > customs.customs_post.global_position.x + 2.0,
		"the courier stands apart from Mercer on the open pier side of the desk")
	driver.expect(officer.has_relaxed_idle_pose() and officer.animation_player.is_playing(),
		"Mercer is animated with arms down on arrival")
	var desk = customs.customs_post.get_node("SyntyCustomsDesk")
	var crossing: Vector3 = desk.get_node("MeshCollider/CollisionShape3D").global_position
	var ray := PhysicsRayQueryParameters3D.create(crossing + Vector3.BACK * 1.4, crossing + Vector3.FORWARD * 1.4, 1)
	var hit: Dictionary = desk.get_world_3d().direct_space_state.intersect_ray(ray)
	driver.expect(hit.get("collider") == desk.get_node("MeshCollider"), "a patrol cannot cross the customs tabletop")
	captain.is_swimming = false
	captain.global_position = coast.jocelyn.global_position.lerp(customs.customs_post.global_position, 0.48)
	customs._process(0.0)
	driver.expect(customs._near_customs() and coast.interaction().get("action") == &"receipts",
		"both conversations are in range")
	driver.expect(not customs.customs_prompt.visible, "customs yields to receipt delivery")
	driver.expect(coast.try_interact() and coast.dialogue_mode == &"receipts", "Jocelyn takes the list")
	driver.expect(coast.interaction().is_empty() and world.voyage_chart.mode == &"Dialogue", "handoff owns input")
	var hud = world.get_node("AlphaHUD")
	# Freeze unrelated cargo timeouts while the viewport settles.
	paused = true
	var nearby = chart.nearby_island(captain)
	driver.expect(nearby != null, "the courier is on the island")
	for size in [Vector2i(640, 360), Vector2i(800, 450), Vector2i(1280, 720)]:
		root.size = size
		for tick in 5:
			await process_frame
		driver.expect(chart.nearby_island(captain) == nearby, "same nearby island on resize")
		var box: Rect2 = coast.panel.panel.get_global_rect()
		print("JOCELYN ", size, " ", box)
		driver.expect(root.get_visible_rect().encloses(box), "the whole conversation fits")
		for option in coast.panel.choices.get_children():
			driver.expect(box.encloses(option.get_global_rect()), "both replies fit")
		driver.expect(coast.panel.body.get_visible_line_count() == coast.panel.body.get_line_count(), "full message fits")
	paused = false
	var pending: int = hud._reward_queue.size()
	hud._on_quest_accepted("letters_of_marque")
	driver.expect(hud.toast_label.text.contains("QUEST ACCEPTED") and not hud.reward_label.text.begins_with("QUEST:")
		and hud._reward_queue.size() == pending, "quests get one toast without a duplicate reward")
	hud._process(0.0)
	driver.expect(not hud.panel.visible, "delivery hides the objective while Jocelyn has the floor")
	customs._process(0.0)
	driver.expect(not customs.customs_prompt.visible, "no customs prompt over Jocelyn's dialogue")
	coast._choose(1)
	hud._process(0.0)
	driver.expect(hud.panel.visible, "the objective returns after the receipt decision")
	driver.expect(not coast.dialogue_open, "receipt discussion ends")
	captain.global_position = customs.customs_post.global_position + coast.jocelyn.global_position.direction_to(customs.customs_post.global_position) * 2.0
	customs._process(0.0)
	driver.expect(customs.customs_prompt.visible, "customs prompt returns when Mercer owns E")
	var berth := cargo - Vector3.RIGHT * 47.0
	world.player_ship.global_position = berth
	world.dinghy_director._build_dinghy(berth)
	world.dinghy_director._board_dinghy()
	driver.expect(not world.dinghy_director._prompt.visible, "the floating name clears the seated rower")
	bundle = world.guidance.get_objective_bundle()
	print("REEF alongside ", bundle.status)
	driver.expect("100/100" not in bundle.status and "Oar" in bundle.status, "oars first at full hull")
	world.dinghy_director.dinghy_hp = 70
	driver.expect("70/100" in world.dinghy_director.get_status_text(), "show damaged hull")
	world.dinghy_director.dinghy_hp = 100
	driver.expect(bundle.status.contains("E stow") and not bundle.status.contains("INSPECT"),
		"47 m away E stows the dinghy")
	driver.expect(not sea.try_interact(), "cargo cannot be inspected remotely")
	sea.recovery.update_marker(captain, false, false)
	driver.expect(not sea.recovery.marker.text.contains("INSPECT"), "distant marker gives approach directions")
	captain.global_position = cargo + Vector3.RIGHT * 2.0
	bundle = world.guidance.get_objective_bundle()
	print("REEF close ", bundle.status)
	driver.expect(bundle.status.contains("INSPECT CARGO") and sea.try_interact() and sea.dialogue_open,
		"within reach the advertised inspection works")
	sea._abandon()
	world.dinghy_director._leave()
	driver.expect(world.dinghy_director._prompt.visible, "the name returns when the captain leaves")
	# Let the deferred boat and dialogue work finish before tearing down World.
	for frame in 4:
		await process_frame
	await driver.finish("REEF_GUIDANCE", world)
	preload("res://src/audio/GameExit.gd").request(self, 0 if driver.failures.is_empty() else 1)
