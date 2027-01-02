extends SceneTree
## Run in a fresh profile. Check actual controls after layout and translation.
var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		print("HUD_REGRESSION ", root.size, " ", message)


func _settle() -> void:
	for tick in 8:
		await process_frame


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	print("CHART_CLICK ", control.name, " ", at, " hovered=", root.gui_get_hovered_control())
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.pressed = down
		root.push_input(click, true)
	await _settle()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var state := root.get_node("GameState")
	state.begin_new_game()
	state.story_state.set_flag(&"opening_complete", true)
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	var world = current_scene
	var hud = world.get_node("AlphaHUD")
	var map: Control = world.get_node("Minimap")
	var bindings := root.get_node("InputBindings")
	await _settle()
	_check(load("res://src/ui/CompassMath.gd").heading_text(Vector3(-0.001, 0, -1)) == "N 000°", "north wraps to zero")
	var chart = world.get_node("WorldMap")
	var button: Button = map.get_node("OpenChart")
	await _click(button)
	_check(chart.is_open and not map.visible, "chart button did not open map")
	await _click(chart.get_node("CloseChart"))
	_check(not chart.is_open and map.visible, "chart did not close")
	if chart.is_open:
		chart.close()
	# No camera or captain movement between a defeated raider and the next goal.
	for target: Vector3 in [Vector3.RIGHT * 20, Vector3.FORWARD * 4, world.story_director.mara.global_position, Vector3.ZERO]:
		map._force_redraw = false
		map._refresh_waypoint(target)
		_check(map._force_redraw and map._waypoint == target, "stationary switch redraws compass")
	await _settle()
	_check(map._waypoint.is_equal_approx(world.get_guidance_waypoint()), "current waypoint restored")
	var center := Vector2(120, 120)
	var bearing := Vector3(8, 1, 1)
	var marker: Vector2 = chart.nearby_goal(center, bearing, Rect2(0, 0, 240, 240))
	_check((marker - center).normalized().dot(Vector2(8, 1).normalized()) > 0.999, "nearby course changed direction")
	world._board_ship()
	var hint: Control = world._sailing_onboarding_panel
	for size in [Vector2i(1280, 720), Vector2i(640, 360), Vector2i(800, 450), Vector2i(960, 540), Vector2i(1600, 900)]:
		root.size = size
		bindings.using_pad = size.x < 900
		hud._on_toast("HULL BREACHED", "Anchor and plank — water is coming in.")
		await _settle()
		var toast: Rect2 = hud.toast_label.get_global_rect()
		var tip := hint.get_global_rect()
		_check(map.position.x >= size.x - 166 and map.position.y <= 14 and map.size.x <= 148, "compass placement")
		_check(not button.get_global_rect().intersects(hud.panel.get_global_rect()), "chart overlaps objective")
		_check(not toast.intersects(hud.panel.get_global_rect()), "toast overlaps objective")
		_check(root.get_visible_rect().encloses(toast), "toast clipped")
		_check(hint.visible and root.get_visible_rect().encloses(tip), "first sail missing")
		_check(not tip.intersects(map.get_global_rect()), "first sail overlaps chart")
		_check(not tip.intersects(hud.hp_bar.get_global_rect()), "first sail overlaps health")
		_check(not tip.intersects(toast), "first sail overlaps alert")
	root.size = Vector2i(640, 360)
	var ship = world.player_ship
	ship.current_sail = 0.25
	_check(ship.get_sail_status_text() == "Sails 25%", "partial sail")
	ship.current_sail = 1.0
	_check(ship.get_sail_status_text() == "Sails full", "full sail")
	world._sailing_onboarding_timer = 0
	await _settle()
	hud._on_toast("QUEST ACCEPTED", "Letters of Marque")
	await _click(button)
	_check(chart.is_open, "read chart at helm")
	ship.take_damage(121, null)
	await _settle()
	_check(chart.chart_title().contains("FLOOD") and chart.chart_title().contains("afloat"), "new breach behind chart")
	print("CHART ALERT ", chart.chart_title())
	chart.close()
	var book = world.get_node("PirateLogbook")
	book.open()
	await _settle()
	_check(book._footer.text.contains("FLOOD"), "logbook hid danger")
	book.close()
	await _settle()
	_check(hud.toast_label.text.begins_with("HULL BREACHED"), "damage takes priority over a quest")
	var caption: Label = world.landmark_callout_director._caption
	_check(not caption.is_visible_in_tree() or not caption.get_global_rect().intersects(hud.toast_label.get_global_rect()), "competing alerts")
	_check(hint.visible and world._sailing_hint.text.contains("R plank") and world._sailing_hint.text.contains("X anchor"), "damage instructions missing after tutorial")
	await _click(button)
	_check(chart.is_open and chart.has_method("chart_title") and chart.chart_title().contains("FLOOD"), "open chart hid live flooding")
	chart.close()
	await _settle()
	ship.toggle_anchor()
	await _settle()
	_check(not world._sailing_hint.text.contains("X anchor") and world._sailing_hint.text.contains("C bail"), "anchored repair")
	for leak in ship.breach_count:
		_check(ship.repair_one_breach(), "repair leak")
	_check(ship.bail_water(), "bail after patching")
	await _settle()
	_check(not hint.visible and not hud.status.text.contains("R plank") and not hud.status.text.contains("C bail"), "repair instructions linger after bailing")
	_check(hud.toast_label.text.begins_with("QUEST ACCEPTED"), "quest notice restored after repairs")
	_check(not caption.is_visible_in_tree() or not caption.text.contains("Breach"), "obsolete breach")
	print("HELM repaired and dry")
	world.player.take_damage(1000, null)
	await _settle()
	_check(world._death_panel.visible, "death panel missing")
	_check(not hud.visible and not map.visible and not caption.is_visible_in_tree(), "death obscured by active HUD")
	_check(not hint.is_visible_in_tree(), "sailing instructions during death")
	for action in world._shown_death_buttons():
		_check(root.get_visible_rect().encloses(action.get_global_rect()), "death action clipped")
	world._continue_after_death()
	await _settle()
	_check(not world._death_panel.visible and hud.visible and not world.player_aboard, "recovery")
	_check(world.player.is_physics_processing() and world.player.stats.current_hp > 0, "revived captain has control")
	var settings := root.get_node("SettingsService")
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.physical_keycode = KEY_ALT
	_check(settings.rebind_action(&"jump", alt), "claim Alt for gameplay")
	await _settle()
	_check(not map._alt_available and not button.tooltip_text.contains("Hold Alt"), "Alt is occupied")
	var bracket := InputEventKey.new()
	bracket.keycode = KEY_BRACKETRIGHT
	bracket.physical_keycode = KEY_BRACKETRIGHT
	_check(settings.rebind_action(&"toggle_map", bracket), "change chart shortcut")
	await _settle()
	_check("]" in button.text and "]" in button.tooltip_text, "chart shows printed bracket")
	bracket.keycode = KEY_BACKSPACE
	bracket.physical_keycode = KEY_BACKSPACE
	_check(settings.rebind_action(&"toggle_map", bracket), "long chart shortcut")
	await _settle()
	_check(button.text == "Chart" and "Backspace" in button.tooltip_text, "long shortcut hides chart action")
	settings.reset_bindings_to_defaults()
	await _settle()
	_check(map._alt_available, "Alt guidance returns after reset")
	for action: StringName in [&"toggle_inventory", &"switch_weapon"]:
		var primary := InputEventMouseButton.new()
		primary.button_index = MOUSE_BUTTON_LEFT
		_check(settings.rebind_action(action, primary), "rebind primary click")
		await _click(button)
		_check(chart.is_open and not book.is_open, "remapped click opens chart")
		if chart.is_open:
			await _click(chart.get_node("CloseChart"))
			_check(not chart.is_open and not book.is_open, "remapped click closes chart")
		if chart.is_open:
			chart.close()
		if book.is_open:
			book.close()
		settings.reset_bindings_to_defaults()
		await _settle()
	world.pause_menu.open_menu()
	world.pause_menu._open_settings()
	await _settle()
	var page = world.pause_menu._settings_menu
	page._select_tab(&"controls")
	page._scroll.scroll_vertical = 9999
	await _settle()
	_check(root.get_visible_rect().encloses(page._back.get_global_rect()), "settings back clipped")
	await _click(page._back)
	_check(not page.is_open() and world.pause_menu.is_open(), "settings back did not return to pause")
	world.pause_menu.close_menu()
	print("RECOVERY alive=", world.player.stats.current_hp > 0, " input=", world.player.is_physics_processing())
	print("VOYAGE_HUD ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	preload("res://src/audio/GameExit.gd").request(self, int(failures > 0))
