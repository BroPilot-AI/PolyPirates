class_name HiddenCoveDirector
extends Node

## Cannibal Cay hidden river-cove anchorage — discoverable, chart-fogged until found,
## heat-free berth for wanted players (Initiative 9 slice 5).

const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

var world: WorldGame
var cove_root: Node3D
var smuggler: StoryNPC
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var discovered: bool = false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	discovered = bool(GameState.story_state.get_flag(&"hidden_cove_discovered", false))
	_spawn_cove()


func get_cove_position() -> Vector3:
	if is_instance_valid(cove_root):
		return cove_root.global_position
	return Vector3.ZERO


func is_discovered() -> bool:
	return discovered


func try_interact() -> bool:
	if dialogue_open:
		return true
	if is_instance_valid(smuggler) and _near(smuggler):
		_talk_smuggler()
		return true
	return false


func _process(_delta: float) -> void:
	if discovered or not is_instance_valid(cove_root) or not is_instance_valid(world.player):
		return
	var tracker: Node3D = world.player_ship if world.player_aboard else world.player
	if tracker.global_position.distance_to(cove_root.global_position) <= 36.0:
		_discover()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		dialogue_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		dialogue_mode = &""
		if dialogue_panel:
			dialogue_panel.close_panel()
		get_viewport().set_input_as_handled()


func _spawn_cove() -> void:
	var island = world.islands.get("cannibal_cay") as Island
	if island == null:
		return
	cove_root = Node3D.new()
	cove_root.name = "HiddenRiverCove"
	world.add_child(cove_root)
	cove_root.global_position = Grounding.ground_island_offset(island, Vector3(-30.0, 0.0, -20.0), 0.2)
	smuggler = CharacterFactory.spawn(
		world,
		"CoveSmuggler",
		"Smuggler_Runner",
		Grounding.ground_island_offset(island, Vector3(-31.0, 0.0, -22.0), 0.2),
		"RIVER SMUGGLER\n[E] TALK",
	)
	if is_instance_valid(smuggler):
		smuggler.visible = discovered


func _discover() -> void:
	discovered = true
	GameState.story_state.set_flag(&"hidden_cove_discovered", true)
	if is_instance_valid(smuggler):
		smuggler.visible = true
	Events.toast_requested.emit("HIDDEN COVE", "A stilt anchorage no chart names.")
	# Heat-free berth marker for wanted captains.
	GameState.story_state.set_flag(&"hidden_cove_heat_free_berth", true)


func _talk_smuggler() -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"message"
	var heat: int = 0
	if GameState.campaign_state:
		heat = int(GameState.campaign_state.navy_heat)
	var heat_line := "Quiet water. Bring fish or silence."
	var hint := "[Enter] Leave"
	if heat >= 25:
		var drop: int = WantedHourCatalog.apply_rest(&"cove")
		heat_line = "Crown glass can't see this inlet. Heat falls while you sit the creek."
		hint = "Heat -%d  •  [Enter] leave" % drop
	dialogue_panel.show_message(
		"RIVER SMUGGLER",
		"Ilo's people leave this creek alone if you leave the nursery alone.\n\n%s" % heat_line,
		hint,
	)


func _near(node: Node3D) -> bool:
	if not is_instance_valid(node) or not is_instance_valid(world.player):
		return false
	return world.player.global_position.distance_to(node.global_position) <= 4.0


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "HiddenCoveDialogue"
	world.add_child(dialogue_panel)
