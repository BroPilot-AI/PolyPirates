extends SceneTree
## Exercise the live controls at desktop and handheld sizes. No renderer required.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("READOUT_REGRESSION ", message)


func _rect(node: Control) -> Array:
	var area := node.get_global_rect()
	return [area.position.x, area.position.y, area.size.x, area.size.y]


func _sample(hud, mode: String) -> void:
	var cue = hud.get("blade")
	var response := ""
	if cue and cue.visible:
		response = cue._caption.text
		_check(root.get_visible_rect().encloses(cue.get_global_rect()), "blade clipped")
		_check(not cue.get_global_rect().intersects(hud.get_node("Vitals").get_global_rect()), "blade crosses vitals")
		_check(not cue.get_global_rect().intersects(hud.panel.get_global_rect()), "blade crosses objective")
	for label in [hud._hp_caption, hud._stamina_caption]:
		_check(root.get_visible_rect().encloses(label.get_global_rect()), label.text + " outside viewport")
		_check(label.size.x <= hud.get_node("Vitals").size.x, label.text + " overflows frame")
	var map := current_scene.get_node("Minimap") as Control
	_check(map.position.x >= root.size.x - 166, "compass moved off the right edge")
	_check(not hud.panel.get_global_rect().intersects(map.get_global_rect()), "objective across compass")
	var bounds := {"panel": _rect(hud.panel), "map": _rect(map),
		"chart": _rect(map.get_node("OpenChart")), "vitals": _rect(hud.get_node("Vitals")),
		"objective": hud.objective.tr(hud.objective.text), "status": hud.status.tr(hud.status.text),
		"health": hud.hp_bar.ratio, "gauge": hud.stamina_bar.ratio,
		"tint": hud.stamina_bar.get_theme_stylebox("fill").bg_color.to_html(false)}
	var nav = current_scene.get_node("NavigationHUD")
	var compact = nav._compact_line
	if compact and compact.is_visible_in_tree():
		bounds.navigation = compact.tr(compact.text)
		_check(hud.panel.get_global_rect().encloses(compact.get_global_rect()), "navigation outside panel " + mode)
	elif nav._strip.is_visible_in_tree():
		if mode in ["Windup", "Dive", "Low air"]:
			_check(not nav.wind_label.visible, "unrelated legend during " + mode)
		for label in [nav.location_label, nav.wind_label, nav.breath_label]:
			if label.is_visible_in_tree():
				var rect: Rect2 = label.get_global_rect()
				_check(root.get_visible_rect().encloses(rect) and not rect.intersects(map.get_global_rect()) \
						and not rect.intersects(hud.panel.get_global_rect()), "navigation overlap " + label.text)
				_check(label.get_visible_line_count() == label.get_line_count(), "navigation cropped " + label.text)
				bounds["Nav" + str(label.get_index())] = [label.tr(label.text), _rect(label)]
	for label in [hud.gold_label, hud.heat_label, hud.ammo_label, hud.toast_label]:
		if label.is_visible_in_tree():
			bounds[label.name] = [label.tr(label.text), _rect(label)]
	if cue and cue.visible:
		bounds.blade = _rect(cue)
		bounds.bearing = cue._bearing if cue._pointing else null
		bounds.tint_blade = cue._tint.to_html(false)
		bounds.progress = cue._progress
		_check(not cue.get_global_rect().intersects(map.get_global_rect()), "blade crosses compass")
		_check(not hud.toast_label.visible or not cue.get_global_rect().intersects(hud.toast_label.get_global_rect()), "blade crosses notice")
		_check(cue._caption.get_minimum_size().x <= cue.size.x - 12, "binding overflows blade")
	print("READOUT ", JSON.stringify([root.size.x, mode, hud._hp_caption.text, hud._stamina_caption.text,
		response, bounds]))


func _button(index: JoyButton, down := true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	return event


func _pad_duel(world, hud, swapped: bool, degrees := 0) -> void:
	var block := JOY_BUTTON_RIGHT_SHOULDER if swapped else JOY_BUTTON_LEFT_SHOULDER
	var strike := JOY_BUTTON_Y if swapped else JOY_BUTTON_B
	var settings := root.get_node("SettingsService")
	if swapped:
		_check(settings.rebind_action(&"block", _button(block)), "rebind guard")
		_check(settings.rebind_action(&"melee_attack", _button(strike)), "rebind counter")
	var captain = world.player
	captain.animation_controller.set_sword_equipped(true, false)
	var enemy = load("res://src/enemies/CutlassPirate.tscn").instantiate()
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.add_child(enemy)
	enemy.global_position = captain.global_position + captain.get_facing() * 1.55
	enemy.force_hostile()
	if degrees:
		enemy.set_physics_process(false)
		enemy.global_position = captain.global_position + captain.get_facing().rotated(Vector3.UP, deg_to_rad(degrees)) * 1.86
		captain.camera_pivot.snap_to_target(captain.camera_pivot.global_position - captain.get_facing())
		enemy._start_attack(captain)
	var hp: int = enemy.health.current_hp
	var damage: Array[int] = []
	var on_hit := func(actor, amount):
		if actor == enemy:
			damage.append(amount)
	captain.weapon_hit.connect(on_hit)
	root.get_node("InputBindings").using_pad = true
	var cue = hud.blade
	var incoming := -1.0
	var late := -1.0
	for frame in 85:
		await process_frame
		if cue.visible and cue._caption.text == "INCOMING" and incoming < 0 and cue._progress > 0.1:
			incoming = cue._progress
			if not swapped and not degrees:
				_sample(hud, "Incoming")
		if cue.visible and "PARRY" in cue._caption.text:
			break
	var opening: float = cue._progress
	var threshold: float = 1.0 - captain.PARRY_WINDOW / enemy.attack_hit_delay
	_check(incoming > 0.0 and incoming < threshold and opening >= threshold and opening <= threshold + 0.06, "parry cue timing")
	if not swapped and not degrees:
		_sample(hud, "Parry")
	_check(cue.visible and cue._caption.text == ("RB   PARRY" if swapped else "LB   PARRY"), "live pad parry")
	print("PAD_GUARD ", cue._caption.text, " delay=", enemy.attack_hit_delay)
	Input.parse_input_event(_button(block))
	for frame in 22:
		await process_frame
		if enemy.is_stunned():
			break
		if cue.visible and cue._caption.text == "GUARD UP" and cue._progress >= 0.85 and late < 0:
			late = cue._progress
			if not swapped and not degrees:
				_sample(hud, "Contact")
	_check(late > opening and late < 1.0, "guard fill approaching impact")
	print("BLADE_FILL ", incoming, " ", opening, " ", late)
	var impact := "deck/recover_center" if degrees == 0 else ("deck/recover_left" if degrees > 0 else "deck/recover_right")
	_check(captain.animation_controller.current_animation == "deck/parry", "missing sword deflection")
	_check(enemy.animation_player.current_animation == impact, "expected " + impact)
	print("PARRY_MOTION ", captain.animation_controller.current_animation, " ", enemy.animation_player.current_animation)
	if degrees:
		for tick in 12:
			await physics_frame
	Input.parse_input_event(_button(block, false))
	await process_frame
	_check(enemy.is_stunned() and captain.stats.current_hp == captain.stats.max_hp, "live pad parry failed")
	_check(cue.visible and cue._caption.text == ("Y   COUNTER" if swapped else "B   COUNTER"), "live pad counter")
	print("PAD_COUNTER ", cue._caption.text, " angle=", degrees)
	Input.parse_input_event(_button(strike))
	await physics_frame
	Input.parse_input_event(_button(strike, false))
	await create_timer(0.62).timeout
	captain.weapon_hit.disconnect(on_hit)
	print("PAD_DAMAGE ", damage, " health=", enemy.health.current_hp)
	_check(damage.size() == 1 and enemy.health.current_hp == hp - damage[0], "pad counter did not resolve once")
	enemy.queue_free()
	await create_timer(0.5).timeout
	if swapped:
		settings.reset_bindings_to_defaults()


func _busy_dive(world, hud) -> void:
	root.size = Vector2i(640, 360)
	var settings := root.get_node("SettingsService")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_BRACKETRIGHT
	_check(settings.rebind_action(&"jump", key), "long rise binding")
	root.get_node("InputBindings").using_pad = false
	var game := root.get_node("GameState")
	game.gold = 876543
	game.campaign_state.navy_heat = 100
	var captain = world.player
	captain.set_physics_process(false)
	captain.animation_controller.set_dual_pistol_equipped(true, 2, false)
	captain.is_swimming = true
	captain.global_position.y = -12.0
	captain.current_breath = 4.0
	hud._on_toast("CREW REPORT", "The starboard guns are loaded.")
	for frame in 10:
		await process_frame
	_sample(hud, "Pursuit")
	_check("] RISE NOW" in hud._stamina_caption.text, "rise gauge missing bracket")
	var vitals: Rect2 = hud.get_node("Vitals").get_global_rect()
	for label in [hud.heat_label, hud.gold_label, hud.ammo_label, hud._hp_caption, hud._stamina_caption]:
		_check(label.visible and vitals.encloses(label.get_global_rect()), "crowded vitals " + label.text)
	_check(not hud.toast_label.visible and is_equal_approx(hud._toast_timer, 3.2), "low air used up the notice")
	var nav = world.get_node("NavigationHUD")
	_check("] rise" in nav.get_breath_text(), "air warning ignored rise binding")
	captain.global_position.y = -0.5
	for frame in 5:
		await process_frame
	_sample(hud, "Resurfaced")
	_check(hud.toast_label.visible and "CREW REPORT" in hud.toast_label.text and hud._toast_timer > 3.0, "lost deferred report")
	_check(not hud.panel.get_global_rect().intersects(hud.toast_label.get_global_rect()), "notice over objective")
	_check(not vitals.intersects(hud.toast_label.get_global_rect()), "notice over vitals")
	settings.reset_bindings_to_defaults()


func _run() -> void:
	var state := root.get_node("GameState")
	state.begin_new_game()
	state.story_state.set_flag(&"opening_complete", true)
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	var world = current_scene
	var captain = world.player
	var hud = world.get_node("AlphaHUD")
	var ship = world.player_ship
	# Keep random shore patrols out of this timing fixture. Live mixed encounters
	# run separately in the full world routes.
	world.process_mode = Node.PROCESS_MODE_DISABLED
	captain.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.get_node("Minimap").process_mode = Node.PROCESS_MODE_PAUSABLE
	world.get_node("NavigationHUD").process_mode = Node.PROCESS_MODE_PAUSABLE
	var deck := StaticBody3D.new()
	deck.process_mode = Node.PROCESS_MODE_PAUSABLE
	var planks := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16, 1, 16)
	planks.shape = box
	deck.add_child(planks)
	world.add_child(deck)
	captain.global_position = Vector3(0, 140, 0)
	deck.position = captain.global_position - Vector3.UP * 0.5
	captain.velocity = Vector3.ZERO
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	var cue = hud.get("blade")
	for viewport in [Vector2i(640, 360), Vector2i(800, 450), Vector2i(1280, 720)]:
		root.size = viewport
		for tick in 6:
			await process_frame
		root.get_node("InputBindings").using_pad = viewport.x == 800
		var origin: Vector3 = captain.global_position
		captain.animation_controller.set_sword_equipped(true, false)
		var enemy = load("res://src/enemies/CutlassPirate.tscn").instantiate()
		enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
		world.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.global_position = origin + captain.get_facing() * 1.3
		enemy.attack_hit_delay = 0.17
		if not baseline:
			enemy.combat_enabled = false
			hud._on_toast("NEW LEAD", "Speak to the pilot at the quays.")
		enemy._start_attack(captain)
		hud._process(0.016)
		_sample(hud, "Windup")
		if not baseline:
			_check(not hud.toast_label.visible, "routine toast obscures blade")
			_check(cue.visible and "PARRY" in cue._caption.text, "no guard hint")
			if viewport.x == 800:
				_check("LB" in cue._caption.text, "controller block button missing")
			_check(enemy.animation_player.current_animation.begins_with("sword_slash"), "no swing during warning")
			var hp: int = enemy.health.current_hp
			Input.action_press("block")
			for tick in 15:
				await physics_frame
			Input.action_release("block")
			_sample(hud, "Counter")
			if viewport.x == 800:
				_check(cue._caption.text.begins_with("B "), "no readable counter button")
			_check(enemy.is_stunned() and "COUNTER" in cue._caption.text, "counter missed")
			captain.animation_controller.play_sword_attack()
			for tick in 45:
				await physics_frame
				if enemy.health.current_hp < hp:
					break
			await process_frame
			await process_frame
			print("STRIKE ", hp, " to ", enemy.health.current_hp, " ", captain.animation_controller.current_animation, " ", cue._response)
			_sample(hud, "Hit")
			_check(enemy.health.current_hp < hp and "HIT" in cue._caption.text, "counter did not land")
			await create_timer(0.9).timeout
			_check(not cue.visible, "strike feedback did not expire")
			_check(captain.stats.current_hp == captain.stats.max_hp, "damage through parry")
			_check(hud.toast_label.visible, "queued notice was lost")
			_sample(hud, "Recovered")
		enemy.apply_stun(1.0)
		enemy.queue_free()
		if not baseline:
			var rear = load("res://src/enemies/CutlassPirate.tscn").instantiate()
			rear.process_mode = Node.PROCESS_MODE_PAUSABLE
			world.add_child(rear)
			rear.set_physics_process(false)
			rear.global_position = captain.global_position - captain.get_facing() * 1.4
			rear._start_attack(captain)
			hud._process(0.016)
			_sample(hud, "Rear")
			_check(cue.visible and "TURN" in cue._caption.text and cos(cue._bearing) < -0.8, "wrong rear warning")
			_check(cue.position.y > root.size.y * 0.5 + 42, "rear pointer crosses plate")
			rear.apply_stun(1.0)
			rear.queue_free()
		captain.set_physics_process(false)
		var old_anchor: bool = ship.is_anchored
		var old_dock: bool = ship.is_docked
		world.player_aboard = true
		ship.is_anchored = false
		ship.is_docked = false
		ship.current_sail = 0.63
		ship.helm_input = 1.0
		hud._process(0.016)
		for frame in 5:
			await process_frame
		_sample(hud, "Helm")
		if not baseline:
			_check("HULL" in hud._hp_caption.text and "TURN LEFT" in hud._stamina_caption.text and hud.stamina_bar.value == 63, "helm")
			if viewport.x < 1080:
				var orders: String = hud.status.tr(hud.status.text)
				for extra in ["Hull ", "Sails ", "Breaches 0", "Flood 0%"]:
					_check(extra not in orders, "duplicate helm " + extra)
				for detail in ["leave", "anchor", "to wind", "m/s", "READY"]:
					_check(detail in orders, "missing helm " + detail)
				if viewport.x == 640:
					_check(hud.panel.size.y < 155, "compact helm did not shrink")
			if viewport.x >= 1080:
				var nav = world.get_node("NavigationHUD")
				nav._check_in = 0.5
				nav._watch_hint = "Skull Cove Haven • Stay alongside • 35G"
				nav.location_label.text = nav.waypoint_text("Skull Cove Haven  •  1320 m", "Signal", 4815.0, Vector3(-1, 0, -1))
				for frame in 5:
					await process_frame
				_sample(hud, "Escort")
				_check("alongside" in nav.wind_label.text and "Signal\u00a04815\u00a0m\u00a0@\u00a0315°" in nav.location_label.text, "escort fixture")
				nav._last_location = ""
				nav._check_in = 0.0
			ship.helm_input = -1.0
			hud._process(0.016)
			_check("TURN RIGHT" in hud._stamina_caption.text, "opposite helm")
			ship.is_anchored = true
			hud._process(0.016)
			_check("ANCHORED" in hud._stamina_caption.text, "anchor overrides helm")
		ship.is_anchored = old_anchor
		ship.is_docked = old_dock
		ship.helm_input = 0.0
		ship.current_sail = 0.0
		world.player_aboard = false
		captain.is_swimming = true
		captain.global_position.y = -8
		captain.current_breath = 12
		hud._process(0.016)
		for frame in 5:
			await process_frame
		_sample(hud, "Dive")
		captain.current_breath = 4
		hud._process(0.016)
		for frame in 5:
			await process_frame
		_sample(hud, "Low air")
		if not baseline:
			if viewport.x == 800:
				_check("Space" not in hud.status.tr(hud.status.text), "wrong swim device")
			_check("RISE NOW" in hud._stamina_caption.text and not cue.visible, "air warning")
		captain.global_position = origin
		captain.is_swimming = false
		captain.set_physics_process(true)
		captain.current_breath = captain.max_breath
		hud._process(0.016)
		for frame in 5:
			await process_frame
		_sample(hud, "Ashore")
		_check("STAMINA" in hud._stamina_caption.text and "HEALTH" in hud._hp_caption.text, "restore vitals")
	if not baseline:
		root.size = Vector2i(800, 450)
		await _pad_duel(world, hud, false)
		await _pad_duel(world, hud, true)
		await _pad_duel(world, hud, false, -69)
		await _pad_duel(world, hud, true, 69)
		for gun in [ship.cannons[0], ship.cannons[1]]:
			var seat: Vector3 = gun._carriage.position
			var muzzle: Transform3D = gun.muzzle.global_transform
			gun._recoil(0.20)
			_check(absf(gun._carriage.position.x) < absf(seat.x) - 0.16, "gun must kick inboard")
			_check(muzzle.is_equal_approx(gun.muzzle.global_transform), "ballistics moved")
			gun._recoil(0.55)
			_check(seat.distance_to(gun._carriage.position) < 0.001, "gun did not return")
		var coast = world.coastal_director
		var light = coast.chest.get_node("CaseLantern")
		_check(light.distance_fade_enabled and not light.shadow_enabled and light.omni_range < 3.0, "case light budget")
		coast.process_mode = Node.PROCESS_MODE_PAUSABLE
		var net = coast.nets[0]
		var mesh = net.get_node("WeightedNet")
		var start: float = mesh.global_position.y
		coast.Scenery.release_net(net)
		coast._clear_net(0)
		await create_timer(0.42, false, true).timeout
		_check(not net.visible and mesh.is_visible_in_tree() and mesh.global_position.y < start - 0.1, "released net")
		await create_timer(0.72, false, true).timeout
		_check(not is_instance_valid(mesh), "spent net remains")
		await _busy_dive(world, hud)
		state.begin_new_game()
		change_scene_to_file("res://src/main.tscn")
		await scene_changed
		for frame in 12:
			await process_frame
		var opening = current_scene.get_node("AlphaHUD")
		_sample(opening, "Opening")
		var lesson = current_scene.story_director
		lesson._start_scavenger_fight()
		_check(current_scene.player.equip_weapon("pistol_01"), "draw pistol for gunner")
		current_scene.starter_enemy.take_damage(999, current_scene.player)
		await process_frame
		_check(is_instance_valid(current_scene.starter_melee_enemy), "gunner defeat must bring out the raider")
		for pad in [false, true]:
			root.get_node("InputBindings").using_pad = pad
			for frame in 12:
				await process_frame
			var prompt: String = opening.status.tr(opening.status.text)
			_check(("Press Y until" if pad else "Press Q until") in prompt and "on PARRY" not in prompt, "misleading gun hint " + prompt)
			_sample(opening, "DrawPad" if pad else "DrawKeys")
		for press in 5:
			if current_scene.player.has_guard_weapon():
				break
			Input.parse_input_event(_button(JOY_BUTTON_Y))
			await process_frame
			Input.parse_input_event(_button(JOY_BUTTON_Y, false))
			await process_frame
		_check(current_scene.player.has_guard_weapon(), "pad did not cycle to the blade")
		for pad in [false, true]:
			root.get_node("InputBindings").using_pad = pad
			for frame in 14:
				await process_frame
			var guide: String = opening.status.tr(opening.status.text)
			_check(("Hold LB on PARRY" if pad else "Hold LMB on PARRY") in guide and ("Strike B on COUNTER" if pad else "Strike RMB on COUNTER") in guide, "first parry instruction " + guide)
			_sample(opening, "LessonPad" if pad else "LessonKeys")
	print("COMBAT_READOUT ", "PASS" if not failures else "FAIL", " failures=", failures)
	load("res://src/audio/GameExit.gd").request(self, int(failures > 0))
