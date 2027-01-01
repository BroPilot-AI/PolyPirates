class_name StoryDirector
extends Node

const MARA_SCENE := preload("res://src/story/StoryNPC.tscn")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const STAGE_WASH: StringName = &"wash_ashore"
const STAGE_MEET: StringName = &"meet_mara"
const STAGE_DEFEAT: StringName = &"defeat_scavengers"
const STAGE_RETURN: StringName = &"return_to_mara"
const STAGE_COMPLETE: StringName = &"complete"
## Degrees the waking view turns past Mara, so his own back does not hide her.
const WAKING_VIEW_ANGLE := 14.0
const TALK_RANGE := 4.0

@onready var dialog: Control = $DialogueLayer/Dialog
@onready var speaker_name: Label = $DialogueLayer/Dialog/Panel/Margin/VBox/Speaker
@onready var dialogue_body: Label = $DialogueLayer/Dialog/Panel/Margin/VBox/Body
@onready var choice_hint: Label = $DialogueLayer/Dialog/Panel/Margin/VBox/ChoiceHint
@onready var choices: HBoxContainer = $DialogueLayer/Dialog/Panel/Margin/VBox/Choices
@onready var good_choice: Button = $DialogueLayer/Dialog/Panel/Margin/VBox/Choices/GoodChoice
@onready var evil_choice: Button = $DialogueLayer/Dialog/Panel/Margin/VBox/Choices/EvilChoice
@onready var continue_button: Button = $DialogueLayer/Dialog/Panel/Margin/VBox/Continue

var world: WorldGame
var mara: Node3D
var mission_stage: StringName = STAGE_WASH
var dialogue_open: bool = false
var last_npc_reaction: String = ""
var wash_intro_shown: bool = false
var _talk_began_at := Vector3.INF
var _wreck_call := Vector3.INF
var _restore_hud := false
var attack_warning_left := 0.0


func _ready() -> void:
	# Mara's prompt goes out here first, then whoever has business with her lights it.
	process_priority = -1
	dialog.visible = false
	PirateTheme.apply(dialog)
	dialog.resized.connect(_fit_dialogue)
	_fit_dialogue()
	choices.add_to_group(DialoguePanel.LIST_GROUP)
	good_choice.pressed.connect(func() -> void: choose_medicine_path(true))
	evil_choice.pressed.connect(func() -> void: choose_medicine_path(false))
	continue_button.pressed.connect(_on_continue_pressed)


func _fit_dialogue() -> void:
	var panel := dialog.get_node("Panel") as PanelContainer
	var small := dialog.size.y < 440.0
	var inset := clampf((dialog.size.x - 612.0) * 0.5, 10.0, 110.0)
	panel.offset_left = inset
	panel.offset_right = -inset
	panel.offset_bottom = -10.0 if small else -35.0
	var margin = panel.get_node("Margin")
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 10 if small else 18)
	margin.get_node("VBox").add_theme_constant_override("separation", 5 if small else 9)


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_spawn_mara()
	# The weapon key has always drawn it, so it is his and no armoury sells it to him.
	if not GameState.has_item("pistol_01"):
		GameState.add_item("pistol_01", 1)
	if GameState.story_state.get_flag(&"opening_complete", false):
		mission_stage = STAGE_COMPLETE
		if is_instance_valid(world.starter_enemy):
			world.starter_enemy.queue_free()
		return
	if GameState.story_state.get_flag(&"opening_scavengers_beaten", false):
		mission_stage = STAGE_RETURN
		if is_instance_valid(world.starter_enemy):
			world.starter_enemy.queue_free()
		_emit_stage_changed()
		return
	mission_stage = STAGE_WASH
	if GameState.story_state.get_flag(&"opening_gunner_beaten", false):
		_leave_out_the_beaten()
	elif is_instance_valid(world.starter_enemy):
		world.starter_enemy.combat_enabled = false
		world.starter_enemy.defeated.connect(_on_gunner_defeated)
	# Connect the raider's defeat up front too: waiting until the gunner died
	# soft-locked the opening when the raider fell first (or in the same beat).
	call_deferred("_connect_cutlass_raider")
	if GameState.story_state.get_flag(&"medicine_choice", "") == "":
		# Setup runs before World restores the saved position and helm.
		var checkpoint := GameState.pending_node_save_data
		if checkpoint != null:
			mission_stage = STAGE_MEET
			wash_intro_shown = true
			# A save on the starting beach skips the greeting, but the default
			# view looks into the pier. Keep the reveal only at the spawn point.
			var offset := checkpoint.player_position - world.player.global_position
			if not checkpoint.player_aboard and Vector2(offset.x, offset.z).length() < 1.0:
				_wreck_call = checkpoint.player_position
				call_deferred("_turn_to_mara")
		else:
			call_deferred("_open_wash_intro")
	else:
		# Saved after the choice: it must not be offered, and paid, twice.
		call_deferred("_start_scavenger_fight")
	_emit_stage_changed()


func _process(delta: float) -> void:
	attack_warning_left = maxf(0.0, attack_warning_left - delta)
	if not is_instance_valid(mara) or not world or not is_instance_valid(world.player):
		return
	var can_talk := mission_stage in [STAGE_WASH, STAGE_MEET, STAGE_RETURN] \
		and _is_in_earshot()
	mara.set_interaction_available(can_talk and not dialogue_open)
	# Face the player when close so the rescuer beat reads correctly.
	if can_talk or dialogue_open:
		var to_player := world.player.global_position - mara.global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.01:
			mara.rotation.y = Basis.looking_at(to_player.normalized(), Vector3.UP).get_euler().y


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo():
		return
	var talk_pressed := InputBindings.pressed_once(event, &"interact")
	if talk_pressed and _mentor_wants_interact():
		return
	if mission_stage == STAGE_WASH and (talk_pressed or event is InputEventKey and event.keycode in [KEY_ENTER, KEY_SPACE]):
		_advance_wash_to_meet()
		get_viewport().set_input_as_handled()
	elif mission_stage == STAGE_MEET and event is InputEventKey:
		if event.keycode == KEY_1:
			choose_medicine_path(true)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2:
			choose_medicine_path(false)
			get_viewport().set_input_as_handled()
	elif mission_stage == STAGE_RETURN and event is InputEventKey and event.keycode in [KEY_ENTER, KEY_SPACE]:
		complete_opening()
		get_viewport().set_input_as_handled()


# Away from Mara, E belongs to the mentor beside the player, not to her monologue.
func _mentor_wants_interact() -> bool:
	if _is_in_earshot():
		return false
	return world.mentor_director != null and world.mentor_director.has_nearby_mentor()


## He wakes further from Mara than she can be spoken to, and still hears her out.
func _is_in_earshot() -> bool:
	var at := world.player.global_position
	# Only a captain who resumed the first checkpoint can answer Mara
	# from the wreck. Her call ends when he leaves or answers it.
	if _wreck_call.is_finite():
		if at.distance_to(_wreck_call) <= TALK_RANGE and at.distance_to(mara.global_position) <= 8.5:
			return true
		_wreck_call = Vector3.INF
	return at.distance_to(mara.global_position) <= TALK_RANGE or (dialogue_open and at.distance_to(_talk_began_at) <= TALK_RANGE)


func try_interact() -> bool:
	if not world or not is_instance_valid(world.player) or not is_instance_valid(mara):
		return dialogue_open
	var near_mara := _is_in_earshot()
	if dialogue_open:
		if near_mara:
			return true
		# The player walked off mid-beat. Stop the monologue instead of eating
		# E presses from across the island (this blocked mentor lessons).
		_close_dialogue()
		return false
	if not near_mara:
		return false
	if mission_stage == STAGE_WASH:
		_open_wash_intro()
		return true
	if mission_stage == STAGE_MEET:
		_open_opening_dialogue()
		return true
	if mission_stage == STAGE_RETURN:
		_open_return_dialogue()
		return true
	return false


func choose_medicine_path(is_good: bool) -> void:
	if mission_stage != STAGE_MEET:
		return
	if is_good:
		GameState.story_state.adjust_morality(25, "promised_the_medicine_to_the_dockworkers")
		GameState.story_state.set_flag(&"medicine_choice", "dockworkers")
	else:
		GameState.story_state.adjust_morality(-25, "claimed_wreck_medicine")
		GameState.story_state.set_flag(&"medicine_choice", "profit")
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "wreck_medicine")
	_start_scavenger_fight()
	_checkpoint("Medicine choice")


func _start_scavenger_fight() -> void:
	mission_stage = STAGE_DEFEAT
	_close_dialogue()
	_ensure_castaway_blade()
	# Brief grace so the player can raise the cutlass before the first shot.
	if is_instance_valid(world.player) and world.player.stats:
		world.player.stats.current_hp = mini(world.player.stats.current_hp + 15, world.player.stats.max_hp)
		if world.player.stats.has_method("restore_stamina_full"):
			world.player.stats.restore_stamina_full()
	# The scavengers who had been circling the wreck rush the beach now.
	if is_instance_valid(world.starter_enemy):
		world.starter_enemy.set_meta("contract_target", &"outlaw")
		world.starter_enemy.combat_enabled = true
		if world.starter_enemy.has_method("mark_as_opening_attacker"):
			world.starter_enemy.mark_as_opening_attacker()
	if is_instance_valid(world.starter_melee_enemy):
		world.starter_melee_enemy.set_meta("contract_target", &"outlaw")
	var attacker := world.starter_enemy
	if not is_instance_valid(attacker) or attacker.is_defeated:
		attacker = world.starter_melee_enemy
	if is_instance_valid(attacker) and not attacker.is_defeated:
		world.player.camera_pivot.snap_to_target(attacker.global_position)
		attack_warning_left = 3.2
		Events.toast_requested.emit("SCAVENGERS!", "Gunner ahead  •  Take cover!" if attacker == world.starter_enemy else "Watch the blade ahead!")
	_emit_stage_changed()
	# The player may have beaten one or both before talking to Mara.
	_connect_cutlass_raider()
	_check_scavengers_beaten()


func complete_opening() -> void:
	if mission_stage != STAGE_RETURN:
		return
	GameState.story_state.set_flag(&"opening_complete", true)
	if GameState.story_state.unlock_memory(&"storm_brig"):
		Events.memory_unlocked.emit(&"storm_brig")
	if not GameState.campaign_state.is_quest_complete(&"wreckage_and_whispers"):
		GameState.campaign_state.start_quest(&"wreckage_and_whispers", &"complete")
		if GameState.campaign_state.complete_quest(&"wreckage_and_whispers"):
			GameState.gold += 50
			GameState.sync_campaign_views()
			Events.quest_completed.emit("wreckage_and_whispers")
			Events.gold_changed.emit(50)
	mission_stage = STAGE_COMPLETE
	_close_dialogue()
	_emit_stage_changed()


func is_story_active() -> bool:
	return mission_stage != STAGE_COMPLETE


func get_objective_text() -> String:
	match mission_stage:
		STAGE_WASH:
			return "WASHED ASHORE — SPEAK TO YOUR RESCUER"
		STAGE_MEET:
			return "WRECKAGE AND WHISPERS — HEAR MARA OUT"
		STAGE_DEFEAT:
			if is_instance_valid(world.starter_enemy) and not world.starter_enemy.is_defeated:
				return "PROTECT THE BEACH — DEFEAT THE GUNNER"
			return "PROTECT THE BEACH — DEFEAT THE CUTLASS RAIDER"
		STAGE_RETURN:
			return "RETURN TO MARA VANE"
		_:
			return "REACH YOUR SHIP"


func get_status_text() -> String:
	var morality_text := get_morality_status()
	match mission_stage:
		STAGE_WASH:
			return "Surf still in your lungs. Approach Mara and press E  •  " + morality_text
		STAGE_MEET:
			if not dialogue_open:
				return "Return to Mara on the beach and press E to discuss the medicine  •  " + morality_text
			return "She pulled you from the wreck. Choose what becomes of the medicine  •  " + morality_text
		STAGE_DEFEAT:
			return "Scavengers attack!  •  HP %d  •  Q weapons  •  LMB fire/block  •  RMB cutlass/whip  •  R reload  •  %s" % [
				world.player.stats.current_hp if is_instance_valid(world.player) else 0,
				morality_text,
			]
		STAGE_RETURN:
			return "Mara saw what you chose. Return and press E  •  " + morality_text
		_:
			return morality_text


func get_morality_status() -> String:
	var value: int = GameState.story_state.morality
	return "Morality %+d [%s]" % [value, String(GameState.story_state.get_morality_tier()).to_upper()]


func get_guidance_target() -> Vector3:
	match mission_stage:
		STAGE_WASH, STAGE_MEET, STAGE_RETURN:
			if is_instance_valid(mara):
				return mara.global_position + Vector3.UP * 1.6
		STAGE_DEFEAT:
			if is_instance_valid(world.starter_enemy) and not world.starter_enemy.is_defeated:
				return world.starter_enemy.global_position + Vector3.UP * 1.6
			if is_instance_valid(world.starter_melee_enemy) and not world.starter_melee_enemy.is_defeated:
				return world.starter_melee_enemy.global_position + Vector3.UP * 1.6
			if is_instance_valid(mara):
				return mara.global_position + Vector3.UP * 1.6
	return Vector3.ZERO


func _spawn_mara() -> void:
	var start_island := world.islands.get(world.starting_island) as Island
	if not start_island:
		return
	mara = MARA_SCENE.instantiate() as Node3D
	mara.name = "MaraVane"
	# Stand on dry sand near the castaway, never on the submerged shelf.
	var shore_x := start_island.definition.island_size * 0.40
	# Centre her stance on the yard board. The old spot put the heel in
	# the seam between two planks at different heights.
	var local_x := shore_x - 1.6
	var local_z := 3.0
	var height := 1.0
	if start_island.builder and start_island.builder.terrain_generator:
		height = Grounding.mesh_height(start_island.builder.terrain_generator, local_x, local_z)
		if height < 0.55:
			local_x = shore_x * 0.85
			local_z = 2.5
			height = Grounding.mesh_height(start_island.builder.terrain_generator, local_x, local_z)
	var beach := start_island.position + Vector3(local_x, maxf(height, 0.7) + 0.1, local_z)
	mara.position = beach
	mara.rotation.y = PI * 0.5
	world.add_child(mara)
	# Align to real colliders after the scene tree is live.
	call_deferred("_snap_mara_to_ground")


func _snap_mara_to_ground() -> void:
	if is_instance_valid(mara):
		Grounding.snap_to_physics_ground(mara, 0.08)


func _open_wash_intro() -> void:
	if mission_stage != STAGE_WASH or dialogue_open:
		return
	if not wash_intro_shown:
		_turn_to_mara()
	wash_intro_shown = true
	_ensure_castaway_blade()
	speaker_name.text = "MARA VANE — PIRATE SURGEON & SALVAGER"
	dialogue_body.text = "Breathe. You washed up half-drowned after the wreck. I dragged you past the surf before the tide took the rest of you.\n\nNo name. No crew. Only a broken compass and hands that still know a blade. Stay with me a moment."
	choice_hint.hide()
	choices.visible = false
	continue_button.visible = true
	continue_button.text = "I'm listening  [Enter]"
	if is_instance_valid(mara) and mara.has_method("play_dialogue_gesture"):
		mara.play_dialogue_gesture(&"Greeting")
	_open_dialogue()


## He wakes facing the voice, and she stands beside him in the picture, not behind him.
func _turn_to_mara() -> void:
	if not is_instance_valid(mara) or not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var player: Player = world.player
	var to_mara := (mara.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	player._face_movement(to_mara, 1.0)
	player.camera_pivot.snap_to_target(player.global_position + to_mara.rotated(Vector3.UP, deg_to_rad(WAKING_VIEW_ANGLE)))


func _ensure_castaway_blade() -> void:
	# Opening scavenger fight is unwinnable without a weapon in hand.
	if not GameState.has_item("cutlass_01"):
		GameState.add_item("cutlass_01", 1)
	if is_instance_valid(world) and is_instance_valid(world.player) and world.player.has_method("equip_weapon"):
		if String(world.player.get_equipped_weapon_id()) == "":
			world.player.equip_weapon("cutlass_01")


func _advance_wash_to_meet() -> void:
	if mission_stage != STAGE_WASH:
		return
	mission_stage = STAGE_MEET
	_open_opening_dialogue()
	_emit_stage_changed()


func _on_continue_pressed() -> void:
	if mission_stage == STAGE_WASH:
		_advance_wash_to_meet()
	elif mission_stage == STAGE_RETURN:
		complete_opening()


func _open_opening_dialogue() -> void:
	choice_hint.show()
	speaker_name.text = "MARA VANE — PIRATE SURGEON & SALVAGER"
	dialogue_body.text = "Those scavengers on the beach were stripping the wreck when I found you. They have a medicine chest that belongs to the dockworkers — or to whoever is bold enough to keep it.\n\nWhen we take it back, what happens to the chest?"
	choice_hint.text = "Your choice shapes who you become. The scavengers will not leave quietly."
	choices.visible = true
	good_choice.text = "1  Return it to the dockworkers"
	evil_choice.text = "2  Keep it for profit"
	continue_button.visible = false
	if is_instance_valid(mara) and mara.has_method("play_dialogue_gesture"):
		mara.play_dialogue_gesture(&"Talk")
	_open_dialogue()


func _open_return_dialogue() -> void:
	choice_hint.show()
	var disposition := GameState.story_state.get_npc_disposition()
	if disposition in [&"warm", &"devoted"]:
		last_npc_reaction = "Maybe the sea spared the right soul after all. The dockworkers will live because of you."
	elif disposition in [&"wary", &"hostile"]:
		last_npc_reaction = "So the sea did not wash the devil out of you. I will remember where that medicine went."
	else:
		last_npc_reaction = "You made your choice. Around here, choices cling tighter than wet clothes."
	speaker_name.text = "MARA VANE"
	dialogue_body.text = last_npc_reaction + "\n\nA memory cuts through the fog: black sails folding in the storm, splintered timbers, and someone behind you shouting—‘Captain!’\n\nCome and see me about a letter of marque before you sail. After that, if honest coin sounds better than blood, my friend Old Salt Finn keeps the fishing dock on Tortuga. Tell him Mara sent you."
	choice_hint.text = "MEMORY RECOVERED: THE BLACK-SAIL BRIG"
	choices.visible = false
	continue_button.visible = true
	continue_button.text = "Continue  [Enter]"
	if is_instance_valid(mara):
		if mara.has_method("play_reaction"):
			if disposition in [&"warm", &"devoted"]:
				mara.play_reaction(&"approve")
			elif disposition in [&"wary", &"hostile"]:
				mara.play_reaction(&"refuse")
			else:
				mara.play_reaction(&"talk")
		elif mara.has_method("play_dialogue_gesture"):
			mara.play_dialogue_gesture(&"Talk")
	_open_dialogue()


func _open_dialogue() -> void:
	if not dialogue_open:
		_talk_began_at = world.player.global_position
		_wreck_call = Vector3.INF
		var hud := world.get_node_or_null("AlphaHUD") as CanvasLayer
		_restore_hud = hud != null and hud.visible
		if _restore_hud:
			hud.hide()
	dialogue_open = true
	dialog.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialogue() -> void:
	dialogue_open = false
	if _restore_hud:
		world.get_node("AlphaHUD").show()
		_restore_hud = false
	dialog.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(mara) and mara.has_method("set_walking"):
		mara.set_walking(false)


## Saved between the two fights: whoever fell must not come back and pay again.
func _leave_out_the_beaten() -> void:
	if is_instance_valid(world.starter_enemy):
		world.starter_enemy.queue_free()
		world.starter_enemy = null
	if not GameState.story_state.get_flag(&"opening_raider_beaten", false):
		world._on_starter_enemy_defeated(null)


func _on_gunner_defeated(_enemy: Node) -> void:
	GameState.story_state.set_flag(&"opening_gunner_beaten", true)
	call_deferred("_connect_cutlass_raider")
	# Synchronous: callers (and the tutorial smoke) rely on the stage advancing
	# within the same frame as the killing blow.
	_check_scavengers_beaten()


func _connect_cutlass_raider() -> void:
	if not world or not is_instance_valid(world.starter_melee_enemy):
		return
	world.starter_melee_enemy.combat_enabled = mission_stage == STAGE_DEFEAT
	if not world.starter_melee_enemy.defeated.is_connected(_on_cutlass_raider_defeated):
		world.starter_melee_enemy.defeated.connect(_on_cutlass_raider_defeated)


func _on_cutlass_raider_defeated(_enemy: Node) -> void:
	GameState.story_state.set_flag(&"opening_raider_beaten", true)
	_check_scavengers_beaten()


## Untyped: a beaten scavenger may be freed already, and a freed one is no Node.
func _is_starter_threat_down(threat) -> bool:
	if not is_instance_valid(threat):
		return true
	var health = threat.get("health")
	return health != null and health.current_hp <= 0


func _check_scavengers_beaten() -> void:
	# Order-independent: the opening advances when BOTH scavengers are down,
	# whichever fell first.
	if mission_stage != STAGE_DEFEAT or world == null:
		return
	if not _is_starter_threat_down(world.starter_enemy) or not _is_starter_threat_down(world.starter_melee_enemy):
		return
	GameState.story_state.set_flag(&"opening_scavengers_beaten", true)
	mission_stage = STAGE_RETURN
	_emit_stage_changed()


func _emit_stage_changed() -> void:
	Events.story_mission_changed.emit(&"wreckage_and_whispers", mission_stage)


func _checkpoint(reason: String) -> void:
	Events.checkpoint_requested.emit(reason)
