class_name JusticeDirector
extends Node

## Public hanging at 3+ heat stars, fort cages after capture, dread cage at max infamy.

const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const Heat := preload("res://src/sandbox/HeatLedger.gd")
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const GALLOWS_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Gallows_02.tscn")
const CAGE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Cage_01.tscn")

const CONDEMNED: Array[Dictionary] = [
	{"id": &"tom_reeds", "name": "Tom Reeds", "crime": "dock theft"},
	{"id": &"mira_vane", "name": "Mira Vane", "crime": "smuggling salt"},
	{"id": &"cobb_finch", "name": "Cobb Finch", "crime": "striking an officer"},
]

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var gallows: Node3D
var condemned_npc: StoryNPC
var harbor_dread_cage: Node3D
var fort_cages: Array[Node3D] = []
var _event_timer: float = 40.0
var _active_condemned: Dictionary = {}
var _bounty: int = 0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_find_or_spawn_gallows()
	_spawn_fort_cages()
	_refresh_dread_cage()
	if _event_active():
		_active_condemned = CONDEMNED[posmod(int(GameState.story_state.get_flag(&"hanging_index", 1)) - 1, CONDEMNED.size())]
		_spawn_condemned()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _event_active() and is_instance_valid(condemned_npc) and _near(condemned_npc):
		_open_hanging_choices()
		return true
	for cage in fort_cages:
		if is_instance_valid(cage) and cage.visible and _near(cage):
			_rescue_prisoner(cage)
			return true
	return false


func is_active() -> bool:
	return dialogue_open or _event_active()


func get_objective_text() -> String:
	if _event_active():
		return "PORT ROYAL — PUBLIC HANGING AT THE GALLOWS"
	return ""


func _process(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = 55.0
		_try_start_hanging()
	_refresh_dread_cage()
	_refresh_fort_cages()
	if is_instance_valid(condemned_npc):
		condemned_npc.set_interaction_available(_event_active() and not dialogue_open and _near(condemned_npc))


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"hanging":
		if key == KEY_1:
			_resolve_hanging(&"watch")
			get_viewport().set_input_as_handled()
		elif key == KEY_2:
			_resolve_hanging(&"pay")
			get_viewport().set_input_as_handled()
		elif key == KEY_3:
			_resolve_hanging(&"cut")
			get_viewport().set_input_as_handled()
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _try_start_hanging() -> void:
	if _event_active():
		return
	if Heat.heat_stars(GameState.campaign_state.navy_heat) < 3:
		return
	var today: int = world.day_night.completed_cycles
	if int(GameState.story_state.get_flag(&"hanging_last_day", -1)) == today:
		return
	var idx := int(GameState.story_state.get_flag(&"hanging_index", 0)) % CONDEMNED.size()
	_active_condemned = CONDEMNED[idx]
	GameState.story_state.set_flag(&"hanging_index", idx + 1)
	GameState.story_state.set_flag(&"hanging_event_active", true)
	GameState.story_state.set_flag(&"hanging_last_day", today)
	_spawn_condemned()
	Events.toast_requested.emit("HEAR YE", "A hanging at Port Royal gallows!")
	if world.town_crier_director:
		GameState.story_state.set_flag(&"crier_last_line", "Hear ye — %s hangs for %s!" % [
			String(_active_condemned.get("name", "a prisoner")),
			String(_active_condemned.get("crime", "crime")),
		])


func _spawn_condemned() -> void:
	if not is_instance_valid(gallows):
		return
	if is_instance_valid(condemned_npc):
		condemned_npc.queue_free()
	condemned_npc = CharacterFactory.spawn(
		world,
		"CondemnedPrisoner",
		"Character_Pirate_Seaman_01",
		gallows.global_position + Vector3(1.2, 0.0, 0.5),
		"%s\nCONDEMNED\n[E] INTERVENE" % String(_active_condemned.get("name", "Prisoner")).to_upper(),
	)


func _open_hanging_choices() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"hanging"
	var name := String(_active_condemned.get("name", "the condemned"))
	var crime := String(_active_condemned.get("crime", "piracy"))
	_bounty = maxi(40, GameState.campaign_state.navy_heat)
	dialogue_panel.show_message(
		"PUBLIC HANGING",
		"%s stands for %s. The rope is ready. Pay the bounty (%dG), cut them free by force, or watch." % [name, crime, _bounty],
		"The crowd is waiting for your answer.",
		["1  WATCH", "2  PAY BOUNTY %dG" % _bounty, "3  CUT THEM DOWN"],
	)


func _resolve_hanging(choice: StringName) -> void:
	var name := String(_active_condemned.get("name", "Prisoner"))
	match choice:
		&"watch":
			GameState.story_state.set_flag(&"hanging_last_outcome", "watched")
			GameState.story_state.adjust_morality(-2, "Watched a hanging")
			dialogue_mode = &"message"
			dialogue_panel.show_message("HANGING", "The crowd is quiet. %s swings." % name, "[Enter] Leave")
		&"pay":
			if GameState.gold < _bounty:
				dialogue_mode = &"message"
				dialogue_panel.show_message("NO COIN", "The Crown wants gold, not promises.", "[Enter] Leave")
				return
			GameState.gold -= _bounty
			Events.gold_changed.emit(-_bounty)
			GameState.campaign_state.reduce_navy_heat(8)
			GameState.story_state.adjust_morality(6, "Paid a condemned man's bounty")
			GameState.story_state.set_flag(&"hanging_last_outcome", "paid")
			GameState.story_state.set_flag(&"hanging_recruit_lead", String(_active_condemned.get("id", "")))
			dialogue_mode = &"message"
			dialogue_panel.show_message("PARDON BOUGHT", "%s walks free and loses no time about it." % name, "[Enter] Leave")
		&"cut":
			Heat.add_heat_with_crime(25, &"rescue", "Cut down a condemned prisoner at a Crown hanging")
			GameState.story_state.adjust_morality(4, "Cut down the condemned by force")
			GameState.story_state.set_flag(&"hanging_last_outcome", "cut_free")
			GameState.story_state.set_flag(&"hanging_recruit_lead", String(_active_condemned.get("id", "")))
			dialogue_mode = &"message"
			dialogue_panel.show_message("RESCUE", "Steel and chaos. %s flees into the alleys. Crown heat rises hard." % name, "[Enter] Leave")
	GameState.story_state.set_flag(&"hanging_event_active", false)
	if is_instance_valid(condemned_npc):
		condemned_npc.queue_free()
		condemned_npc = null
	_active_condemned = {}


func _spawn_fort_cages() -> void:
	var island = world.islands.get("fortaleza") as Island
	if island == null or not CAGE_SCENE:
		return
	var center: Vector3 = island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
	for i in 2:
		var cage := CAGE_SCENE.instantiate() as Node3D
		if cage == null:
			continue
		cage.name = "FortPrisonerCage_%d" % i
		world.add_child(cage)
		cage.global_position = Grounding.ground_island_offset(
			island,
			Vector3(10.0 + float(i) * 3.0, 0.0, 8.0),
			1.3
		)
		cage.visible = false
		SolidWhenVisible.apply(cage)
		var prompt := Label3D.new()
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.font_size = 14
		prompt.outline_size = 4
		prompt.text = "CAGE\n[E] FREE PRISONER"
		prompt.position = Vector3(0, 1.8, 0)
		cage.add_child(prompt)
		fort_cages.append(cage)


func _refresh_fort_cages() -> void:
	var held := String(GameState.story_state.get_flag(&"fort_owner_fortaleza_citadel", "")) == "player"
	for cage in fort_cages:
		if is_instance_valid(cage):
			cage.visible = held and not GameState.story_state.get_flag(_freed_flag(cage))


func _freed_flag(cage: Node3D) -> StringName:
	return StringName("freed_%s" % cage.name)


func _rescue_prisoner(cage: Node3D) -> void:
	GameState.story_state.set_flag(_freed_flag(cage))
	cage.visible = false
	GameState.story_state.adjust_morality(5, "Freed a fort cage prisoner")
	GameState.campaign_state.modify_reputation(&"pirates", 4)
	GameState.story_state.set_flag(
		&"fort_prisoners_freed",
		int(GameState.story_state.get_flag(&"fort_prisoners_freed", 0)) + 1
	)
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"message"
	dialogue_panel.show_message("CAGE OPENED", "A half-starved sailor stumbles free. Word will travel of your mercy — or your mutiny.", "[Enter] Leave")


func _refresh_dread_cage() -> void:
	var infamy_max: bool = GameState.story_state.morality <= -60 and GameState.campaign_state.navy_heat >= 75
	if infamy_max and not is_instance_valid(harbor_dread_cage):
		var island = world.islands.get("port_royal") as Island
		if island == null or not CAGE_SCENE:
			return
		harbor_dread_cage = CAGE_SCENE.instantiate() as Node3D
		if harbor_dread_cage == null:
			return
		harbor_dread_cage.name = "DreadWarningCage"
		world.add_child(harbor_dread_cage)
		var center: Vector3 = island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
		harbor_dread_cage.global_position = center + island.global_basis * Vector3(28.0, 2.5, 0.0)
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 14
		label.outline_size = 4
		label.text = "A WARNING"
		label.position = Vector3(0, 1.5, 0)
		harbor_dread_cage.add_child(label)
	elif not infamy_max and is_instance_valid(harbor_dread_cage):
		harbor_dread_cage.queue_free()
		harbor_dread_cage = null


func _event_active() -> bool:
	return bool(GameState.story_state.get_flag(&"hanging_event_active", false))


func _find_or_spawn_gallows() -> void:
	# Prefer existing dressing; otherwise place one.
	var island = world.islands.get("port_royal") as Island
	if island == null:
		return
	var center: Vector3 = island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
	gallows = Node3D.new()
	gallows.name = "JusticeGallows"
	world.add_child(gallows)
	gallows.global_position = Grounding.ground_island_offset(island, Vector3(22.0, 0.0, 6.0))
	if GALLOWS_SCENE:
		var prop := GALLOWS_SCENE.instantiate() as Node3D
		if prop:
			gallows.add_child(prop)
			# Keep the prisoner's spawn anchor fixed while clearing the shanty.
			prop.global_position = Grounding.ground_island_offset(island, Vector3(23.0, 0.0, 6.0))


func _near(node: Node3D) -> bool:
	if not is_instance_valid(node) or not is_instance_valid(world.player):
		return false
	return world.player.global_position.distance_to(node.global_position) <= 4.5


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "JusticeDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
