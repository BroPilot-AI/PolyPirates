class_name MythDirector
extends Node

## Wires rumor trails to physical payoffs for Initiative 7 mysteries.

const Catalog := preload("res://src/story/MythCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const MinorCatalog := preload("res://src/world/MinorSiteCatalog.gd")

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _doubloon_timer: float = 45.0
var _siren_timer: float = 0.0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	# Seed one rumor if player has tavern progress / opening done.
	if bool(GameState.story_state.get_flag(&"opening_complete", false)):
		if Catalog.get_stage(&"hermit_memory") == &"":
			Catalog.start_from_rumor(&"hermit_memory")


func try_interact() -> bool:
	if dialogue_open:
		return true
	# Hermit cay multi-visit.
	if _near_site(&"hermit_cay") and Catalog.get_stage(&"hermit_memory") != &"" and not Catalog.is_solved(&"hermit_memory"):
		_hermit_visit()
		return true
	# Siren at glass sandbar at night.
	if _is_night() and _near_site(&"glass_sandbar") and Catalog.get_stage(&"siren_cove") in [&"rumor", &"heard_song"]:
		_open_siren()
		return true
	# Doubloon trace at bottle reef after carried.
	if _near_site(&"bottle_reef") and Catalog.get_stage(&"cursed_doubloon") == &"carried":
		_trace_doubloon()
		return true
	if _near_site(&"bottle_reef") and Catalog.get_stage(&"cursed_doubloon") == &"traced":
		_resolve_doubloon_menu()
		return true
	return false


func is_active() -> bool:
	return dialogue_open


func offer_rumor(mystery_id: StringName) -> bool:
	return Catalog.start_from_rumor(mystery_id)


func get_active_rumor_lines() -> Array[String]:
	var lines: Array[String] = []
	for mid in Catalog.get_mystery_ids():
		var stage := Catalog.get_stage(mid)
		if stage == &"" or Catalog.is_solved(mid):
			continue
		var entry := Catalog.get_mystery(mid)
		lines.append(String(entry.get("rumor", "")))
	return lines


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_doubloon_timer -= delta
	if _doubloon_timer <= 0.0:
		_doubloon_timer = 60.0
		if Catalog.tick_cursed_doubloon():
			Events.toast_requested.emit("CURSED COIN", "The doubloon is back in your cargo.")
	# Night song near glass sandbar starts siren trail.
	if Catalog.get_stage(&"siren_cove") == &"rumor" and _near_site(&"glass_sandbar", 55.0) and _is_night():
		Catalog.set_stage(&"siren_cove", &"heard_song")
		Events.toast_requested.emit("SIREN SONG", "Something sings across the sandbar.")
	# Ghost lantern echo after sable lantern sighting.
	if Catalog.get_stage(&"ghost_lantern_echo") == &"rumor" \
			and int(GameState.story_state.get_flag(&"ghost_ship_sightings", 0)) > 0:
		Catalog.set_stage(&"ghost_lantern_echo", &"sighted")
	if Catalog.get_stage(&"ghost_lantern_echo") == &"sighted" and _is_night() and world.player_aboard:
		_siren_timer += delta
		if _siren_timer > 20.0:
			Catalog.set_stage(&"ghost_lantern_echo", &"resolved")
			GameState.story_state.set_flag(&"myth_lantern_charm", true)
			GameState.gold += 55
			Events.gold_changed.emit(55)
			Events.toast_requested.emit("SECOND LANTERN", "A charm of cold light settles in your pocket.")


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"siren" and key in [KEY_1, KEY_2]:
		_resolve_siren(key == KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode == &"doubloon" and key in [KEY_1, KEY_2]:
		_banish_doubloon(key == KEY_1)
		get_viewport().set_input_as_handled()
	elif dialogue_mode in [&"message", &"hermit"] and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func seed_doubloon_if_needed() -> void:
	if Catalog.get_stage(&"cursed_doubloon") != &"":
		return
	Catalog.start_from_rumor(&"cursed_doubloon")
	Catalog.set_stage(&"cursed_doubloon", &"carried")
	if GameState.has_method("add_item"):
		GameState.add_item("cursed_doubloon", 1)


func _hermit_visit() -> void:
	var stage := Catalog.advance_hermit_visit()
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"hermit"
	var bodies := {
		&"visit_1": "The hermit does not ask your name. He already used one you do not remember.",
		&"visit_2": "‘You left a chart under the wreck-bunk. The sea kept the rest.’",
		&"visit_3": "‘When the storm took the brig, you ordered the boats away first. Remember that, if nothing else.’",
		&"resolved": "The memory settles, soft, and yours to keep. The hermit turns back to the tide.",
	}
	dialogue_panel.show_message("HERMIT CAY", String(bodies.get(stage, "…")), "[Enter] Leave")


func _open_siren() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"siren"
	dialogue_panel.show_message(
		"SIREN COVE",
		"The sandbar sings in a voice that knows every captain's empty berth. Approach, or hold the helm.",
		"Crew loyalty risks on approach.",
		["1  HOLD DISTANCE", "2  FOLLOW THE SONG"],
	)


func _resolve_siren(hold: bool) -> void:
	var result := Catalog.resolve_siren(hold)
	if bool(result.get("ok", false)):
		GameState.gold += int(result.get("gold", 0))
		Events.gold_changed.emit(int(result.get("gold", 0)))
		if int(result.get("loyalty", 0)) != 0 and world.crew_duty_system:
			for recruit_id: StringName in world.crew_duty_system._get_recruited_ids():
				world.crew_duty_system._adjust_loyalty(recruit_id, int(result.loyalty))
		GameState.story_state.set_flag(&"myth_siren_pearl", true)
	dialogue_mode = &"message"
	dialogue_panel.show_message("SIREN RESOLVED", "A pearl of cold light remains. The song stops." if hold else "You take the pearl. The crew whispers afterward.", "[Enter] Leave")


func _trace_doubloon() -> void:
	Catalog.set_stage(&"cursed_doubloon", &"traced")
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"BOTTLE REEF",
		"Glass catches a twin of your coin — etched with a name from the wreck. Return it to the reef, or banish it with powder and prayer.",
		"[Enter] Continue",
	)


func _resolve_doubloon_menu() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"doubloon"
	dialogue_panel.show_message(
		"CURSED DOUBLOON",
		"The coin will not leave unless you finish the rite.",
		"Choose.",
		["1  RETURN TO THE REEF", "2  BANISH WITH POWDER"],
	)


func _banish_doubloon(return_it: bool) -> void:
	var result := Catalog.banish_doubloon(return_it)
	Events.gold_changed.emit(0)
	dialogue_mode = &"message"
	dialogue_panel.show_message("DOUBLOON ENDED", "Returned. The purse stays empty of curses." if return_it else "Banished in smoke. A cheaper peace.", "[Enter] Leave")


func _near_site(site_id: StringName, radius: float = 36.0) -> bool:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return false
	if world.minor_site_director == null or not world.minor_site_director.has_method("get_site_position"):
		return false
	var pos: Vector3 = world.minor_site_director.get_site_position(site_id)
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	return tracker.global_position.distance_to(pos) <= radius


func _is_night() -> bool:
	if not is_instance_valid(world.day_night):
		return false
	var t: float = world.day_night.time_of_day
	return t >= 0.72 or t < 0.22


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "MythDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
