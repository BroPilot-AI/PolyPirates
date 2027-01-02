extends SceneTree
## Replay the actual offer and dismissal, including the pose under the dialogue.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _measure(model: Node3D, seat: Node3D, label: String) -> void:
	var sk := model.get_node("Root/Skeleton3D") as Skeleton3D
	var hip := sk.to_global(sk.get_bone_global_pose(0).origin)
	var cup := sk.get_node_or_null("Tankard")
	_check(cup != null, label + " missing cup")
	if not cup:
		return
	var rim: Vector3 = cup._cup.to_global(Vector3.UP * cup._cup.mesh.get_aabb().end.y)
	var mouth := sk.to_global(sk.get_bone_global_pose(sk.find_bone("head")).origin) + Vector3.UP * 0.035 + model.global_basis.z * 0.14
	print("SIP ", label, " hand=", cup._hand, " rim_gap=", rim.distance_to(mouth), " hip=", hip)
	_check(rim.distance_to(mouth) < 0.055, label + " rim out of reach")
	_check(cup._hand == (&"Hand_R" if seat else &"Hand_L"), label + " wrong hand")
	if seat:
		var box := Grounding._global_aabb(seat)
		_check((hip - box.get_center()).slide(Vector3.UP).length() < 0.08, label + " off stool")
		_check(hip.y - box.end.y > 0.06 and hip.y - box.end.y < 0.15, label + " hip height")


func _run() -> void:
	var state = root.get_node("GameState")
	state.begin_new_game()
	state.story_state.set_flag(&"opening_complete", true)
	change_scene_to_file("res://src/main.tscn")
	await scene_changed
	var world = current_scene
	for frame in 40:
		await physics_frame
	var interior = world.interior_director
	var captain = world.player
	var actor = captain.animation_controller
	var model := captain.get_node("Model") as Node3D
	var home := model.transform
	var tavern := {}
	var patrons := 0
	var stools := 0
	for entry in interior.interiors:
		if entry.role != &"tavern":
			continue
		var regular = entry.building.get_node_or_null("TavernRegular")
		if entry.island_id == &"port_royal":
			tavern = entry
		if entry.has("stool"):
			stools += 1
		if regular:
			patrons += 1
			_check(regular.global_position.distance_to(entry.stool.global_position) > 0.69, "shared seat")
			_check(regular.global_position.distance_to(entry.stand) > 0.68, "keeper clearance")
			_check(regular._animator.has_animation("deck/sit_drink"), "no patron clip")
			var distance: float = regular.global_position.distance_to(captain.global_position)
			var near: bool = distance < regular.ACTIVE_RANGE
			print("PATRON ", entry.island_id, " distance=", distance, " active=", regular._animator.active)
			_check(regular.visible == near and regular._animator.active == near, "patron activation range")
	print("TAVERN_SEATS free=", stools, " patrons=", patrons)
	_check(patrons >= 3 and stools == 4 and tavern.has("stool"), "tavern furniture")
	if tavern.has("stool"):
		captain.global_position = tavern.stand + (tavern.door - tavern.stand).slide(Vector3.UP).normalized() * 0.82 + Vector3.UP * 0.03
		captain.velocity = Vector3.ZERO
		actor.set_sword_equipped(true, false)
		for frame in 12:
			await physics_frame
		home = model.transform
		var start: Vector3 = captain.global_position
		var regular = tavern.building.get_node("TavernRegular")
		_check(regular.visible and regular._animator.active, "near patron asleep")
		state.gold = 0
		captain.stats.current_hp = 60
		await _key(KEY_E)
		print("ORDER ", world.last_interaction_handler, " ", interior.dialogue_open, " ", captain.global_position, " ", tavern.stand)
		_check(interior.dialogue_open and state.gold == 0 and captain.stats.current_hp == 60 and not actor.drinking(), "refused drink")
		await _key(KEY_ENTER)
		state.gold = 100
		await _key(KEY_E)
		await create_timer(1.32).timeout
		print("PAID ", actor.activity, " ", state.gold, " ", captain.stats.current_hp)
		_check(interior.dialogue_open and actor.activity == "deck/sit_drink", "order seated")
		_check(state.gold == 100 - interior.Catalog.tavern_drink_price() and captain.stats.current_hp == 75, "paid heal")
		_check(not actor.sword_model.visible and captain.is_reading(), "sword or movement during drink")
		_measure(model, tavern.stool, "captain")
		_check(captain.global_position.distance_to(start) < 0.1, "moved capsule")
		await _key(KEY_ENTER)
		_check(not interior.dialogue_open and not actor.drinking() and actor.sword_model.visible and not captain.is_reading(), "leave seated")
		_check(home.is_equal_approx(model.transform) and not model.has_node("Root/Skeleton3D/Tankard"), "exit transform or cup")
		var free = tavern.stool
		captain.stats.current_hp = 95
		tavern.erase("stool")
		await _key(KEY_E)
		await create_timer(1.55).timeout
		_check(actor.activity == "deck/drink", "order standing")
		_measure(model, null, "standing")
		_check(captain.stats.current_hp == 100 and "+5 health" in interior.dialogue_panel.hint.text and "−5G" in interior.dialogue_panel.hint.text, "capped healing receipt")
		captain.take_damage(1, null)
		await process_frame
		await process_frame
		_check(not actor.drinking() and not interior.dialogue_open and actor.sword_model.visible, "interrupt with damage")
		tavern.stool = free
		captain.stats.current_hp = 100
		await _key(KEY_E)
		_check("Already at full health" in interior.dialogue_panel.hint.text and "−5G" in interior.dialogue_panel.hint.text, "full health receipt")
		await create_timer(3.25).timeout
		_check(actor.current_animation == "deck/sit" and not actor._tankard, "sit after sip")
		await _key(KEY_ENTER)
		for frame in 370:
			if regular._animator.current_animation == "deck/sit_drink" and regular._animator.current_animation_position > 2.0:
				break
			await process_frame
		_measure(regular._model, tavern.building.get_node("InteriorDressing/SM_Prop_Stool_02"), "patron")
		await _key(KEY_E)
		captain.global_position = tavern.door
		await process_frame
		await process_frame
		_check(not interior.dialogue_open and not actor.drinking() and actor.sword_model.visible, "leave tavern")
	print("TAVERN_ACTIONS ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	load("res://src/audio/GameExit.gd").request(self, int(failures > 0))
