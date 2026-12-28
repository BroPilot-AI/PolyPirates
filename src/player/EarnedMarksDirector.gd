class_name EarnedMarksDirector
extends Node

## Offers permanent identity marks after near-death moments. Opt-out once.

const Catalog := preload("res://src/player/EarnedMarksCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

const NEAR_DEATH_FRACTION := 0.28

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _pending_mark: StringName = &""
var _last_ship_hp_frac: float = 1.0
var _pending_respawn_trigger: StringName = &""
var _after_talk_trigger: StringName = &""


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	if not Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.connect(_on_player_damaged)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)
	if not Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.connect(_on_player_respawned)


func try_interact() -> bool:
	if dialogue_open:
		return true
	return false


func is_active() -> bool:
	return dialogue_open


func _process(_delta: float) -> void:
	if dialogue_open:
		dialogue_panel.visible = not (_confrontation_open() or _death_screen_open())
	elif _after_talk_trigger != &"" and not WorldMapUI.someone_talks(self):
		var trigger := _after_talk_trigger
		_after_talk_trigger = &""
		_try_offer(trigger)
	if not is_instance_valid(world) or not is_instance_valid(world.player_ship):
		return
	var ship: Ship = world.player_ship
	if ship.stats == null:
		return
	var frac := float(ship.stats.current_hp) / float(maxi(ship.stats.max_hp, 1))
	# Surviving a near-sinking: flood high or hull critically low then recovered.
	if _last_ship_hp_frac <= NEAR_DEATH_FRACTION and frac > 0.45:
		_try_offer(&"sinking")
	elif ship.flood_level >= 55.0 and frac <= NEAR_DEATH_FRACTION:
		_try_offer(&"sinking")
	_last_ship_hp_frac = frac


func _unhandled_input(event: InputEvent) -> void:
	# These own [1]/[2] while they are up; never race them for keys.
	if _death_screen_open() or _confrontation_open():
		return
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"offer":
		if key == KEY_1:
			_accept()
			get_viewport().set_input_as_handled()
		elif key in [KEY_2, KEY_ESCAPE]:
			_decline()
			get_viewport().set_input_as_handled()
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _on_player_damaged(amount: int, attacker: Node) -> void:
	if amount <= 0 or not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var stats = world.player.stats
	if stats == null:
		return
	var frac := float(stats.current_hp) / float(maxi(stats.max_hp, 1))
	if frac > NEAR_DEATH_FRACTION:
		return
	var trigger := _classify_trigger(attacker)
	_try_offer(trigger)


func _on_player_died() -> void:
	# Death still qualifies as near-death for the next stand-again — but the
	# offer waits for the respawn so it never fights the death screen for keys.
	if is_instance_valid(world) and is_instance_valid(world.player) and world.player.is_swimming:
		_pending_respawn_trigger = &"drowning"
	else:
		_pending_respawn_trigger = &"near_death"


func _on_player_respawned() -> void:
	if _pending_respawn_trigger == &"":
		return
	var trigger := _pending_respawn_trigger
	_pending_respawn_trigger = &""
	_try_offer(trigger)


func _classify_trigger(attacker: Node) -> StringName:
	if attacker == null:
		if is_instance_valid(world) and is_instance_valid(world.player) and world.player.is_swimming:
			return &"drowning"
		return &"near_death"
	var path := String(attacker.get_script().resource_path) if attacker.get_script() else ""
	if attacker is SharkEncounter or path.ends_with("SharkEncounter.gd") or String(attacker.name).contains("Shark"):
		return &"shark"
	# Match on script path only. get_class() reports the *engine* type
	# (CharacterBody3D) for every scripted enemy, so a check against "Enemy" in
	# that string can never fire — it hid the fact that the boss was unlisted.
	if path.ends_with("CutlassPirate.gd") or path.ends_with("CombatPirate.gd") \
			or path.ends_with("BossEnemy.gd"):
		return &"duel"
	if path.ends_with("Ship.gd") or path.ends_with("SeaTrafficShip.gd") or path.ends_with("PrizeShip.gd"):
		return &"cannon"
	return &"near_death"


func _try_offer(trigger: StringName) -> void:
	if dialogue_open:
		return
	# Both would read [1] and [2].
	if WorldMapUI.someone_talks(self):
		_after_talk_trigger = trigger
		return
	var mark_id := Catalog.mark_for_trigger(trigger)
	if mark_id == &"":
		return
	if not Catalog.begin_offer(mark_id):
		return
	_pending_mark = mark_id
	var entry := Catalog.get_mark(mark_id)
	dialogue_mode = &"offer"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(
		"A MARK EARNED",
		"Near death leaves a story on the body.\n\n%s\n\n%s" % [
			String(entry.get("name", "Mark")),
			String(entry.get("desc", "")),
		],
		"Ink and scar tell your story. You may refuse.",
		["1  KEEP THE MARK", "2  REFUSE"],
	)


func _accept() -> void:
	var mark_id := _pending_mark
	if Catalog.accept_mark(mark_id):
		if is_instance_valid(world) and is_instance_valid(world.player):
			PlayerAppearance.apply_to_player(world.player)
		var entry := Catalog.get_mark(mark_id)
		dialogue_mode = &"message"
		dialogue_panel.show_message(
			"MARK KEPT",
			"%s is yours. Ports will notice." % String(entry.get("name", "The mark")),
			"[Enter] Continue",
		)
	else:
		_close()
	_pending_mark = &""


func _decline() -> void:
	if _pending_mark != &"":
		Catalog.decline_mark(_pending_mark)
	_pending_mark = &""
	_close()


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "EarnedMarksDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()


func _confrontation_open() -> bool:
	return is_instance_valid(world) and world.prize_confrontation_open


func _death_screen_open() -> bool:
	if not is_instance_valid(world):
		return false
	var panel := world.get("_death_panel") as Control
	return panel != null and is_instance_valid(panel) and panel.visible
