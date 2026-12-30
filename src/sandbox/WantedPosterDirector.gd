class_name WantedPosterDirector
extends Node

## Spawns wanted posters in ports when heat stars >= 2. Tear-down is a minor
## crime if Navy-facing witnesses are present (heat gain).

const Heat := preload("res://src/sandbox/HeatLedger.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const POSTER_SCENE := preload("res://Assets/models/props/wanted_post.tscn")

const INTERACT_RANGE := 4.5
const PORT_PLACEMENTS: Array[Dictionary] = [
	{"island": &"port_royal", "offset": Vector3(31.0, 0.0, 18.0), "yaw": 200.0},
	{"island": &"port_royal", "offset": Vector3(-12.0, 0.0, 17.0), "yaw": 130.0},
	{"island": &"tortuga", "offset": Vector3(25.0, 0.0, -7.0), "yaw": 90.0},
	{"island": &"tortuga", "offset": Vector3(-3.0, 0.0, 5.0), "yaw": 120.0},
	{"island": &"fortaleza", "offset": Vector3(22.0, 0.0, 6.0), "yaw": 55.0},
]

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var posters: Array[Node3D] = []
var _active: bool = false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_poster_props()
	_refresh_visibility()


func try_interact() -> bool:
	if dialogue_open:
		return true
	var nearest := _nearest_visible_poster()
	if nearest == null:
		return false
	_open_poster(nearest)
	return true


func is_active() -> bool:
	return dialogue_open


func get_visible_poster_count() -> int:
	var count := 0
	for poster in posters:
		if is_instance_valid(poster) and poster.visible:
			count += 1
	return count


func _process(_delta: float) -> void:
	_refresh_visibility()
	_update_prompts()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"poster":
		if key == KEY_1:
			_tear_poster()
			get_viewport().set_input_as_handled()
		elif key in [KEY_2, KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_close()
			get_viewport().set_input_as_handled()
	elif dialogue_mode == &"message" and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _spawn_poster_props() -> void:
	for index in PORT_PLACEMENTS.size():
		var placement: Dictionary = PORT_PLACEMENTS[index]
		var island_id := StringName(placement.island)
		var island = world.islands.get(String(island_id)) as Island
		if island == null:
			continue
		var root := Node3D.new()
		root.name = "WantedPoster_%02d" % index
		root.set_meta("island_id", island_id)
		world.add_child(root)
		root.global_position = Grounding.ground_island_offset(island, placement.offset as Vector3, 1.4)
		var prop := POSTER_SCENE.instantiate() as Node3D
		if prop:
			prop.rotation_degrees = Vector3(0.0, placement.yaw, 0.0)
			root.add_child(prop)
			# The 1.4 floor guard lifts the root on low beaches; the post still starts in the sand.
			prop.global_position = Grounding.ground_world(island, root.global_position, -0.1)
		var label := Label3D.new()
		label.name = "PosterText"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 14
		label.outline_size = 5
		label.no_depth_test = true
		label.modulate = Color(0.95, 0.85, 0.55)
		label.position = Vector3(0.0, 2.3, 0.0)
		label.text = "WANTED"
		root.add_child(label)
		var prompt := Label3D.new()
		prompt.name = "Prompt"
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.font_size = 16
		prompt.outline_size = 5
		prompt.no_depth_test = true
		prompt.position = Vector3(0.0, 2.6, 0.0)
		prompt.visible = false
		prompt.text = "[E] READ / TEAR"
		root.add_child(prompt)
		root.visible = false
		posters.append(root)


func _refresh_visibility() -> void:
	var should := Heat.posters_active(GameState.campaign_state.navy_heat)
	_active = should
	var body := Heat.poster_body()
	for poster in posters:
		if not is_instance_valid(poster):
			continue
		# Torn posters stay down until heat drops below threshold then rises again.
		if not should:
			GameState.story_state.story_flags.erase(_torn_flag(poster))
		poster.visible = should and not GameState.story_state.get_flag(_torn_flag(poster))
		var label := poster.get_node_or_null("PosterText") as Label3D
		if label:
			label.text = body


func _torn_flag(poster: Node3D) -> StringName:
	return StringName("torn_%s" % poster.name)


func _nearest_visible_poster() -> Node3D:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return null
	var best: Node3D = null
	var best_dist := INTERACT_RANGE
	for poster in posters:
		if not is_instance_valid(poster) or not poster.visible:
			continue
		var dist := world.player.global_position.distance_to(poster.global_position)
		if dist < best_dist:
			best_dist = dist
			best = poster
	return best


func _update_prompts() -> void:
	var nearest := _nearest_visible_poster()
	for poster in posters:
		if not is_instance_valid(poster):
			continue
		var prompt := poster.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = poster.visible and poster == nearest and not dialogue_open


func _open_poster(poster: Node3D) -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"poster"
	poster.set_meta("reading", true)
	_active_poster = poster
	dialogue_panel.show_message(
		"WANTED POSTER",
		Heat.poster_body(4),
		"Tear it down if you dare — witnesses may report it.",
		["1  TEAR IT DOWN", "2  LEAVE IT"],
	)


var _active_poster: Node3D


func _tear_poster() -> void:
	if is_instance_valid(_active_poster):
		GameState.story_state.set_flag(_torn_flag(_active_poster))
		_active_poster.visible = false
	GameState.story_state.set_flag(
		&"posters_torn",
		int(GameState.story_state.get_flag(&"posters_torn", 0)) + 1
	)
	# Minor crime if heat is already high enough for posters (ports are watched).
	var witnessed: bool = GameState.campaign_state.navy_heat >= 25
	if witnessed:
		Heat.add_heat_with_crime(5, &"poster_tear", "Tore down a Crown wanted poster")
		dialogue_mode = &"message"
		dialogue_panel.show_message(
			"POSTER TORN",
			"The paper rips clean. A guard's eyes mark the act.\n\n+5 Crown heat.",
			"[Enter] Leave",
		)
	else:
		dialogue_mode = &"message"
		dialogue_panel.show_message("POSTER TORN", "No one important was watching.", "[Enter] Leave")
	_active_poster = null


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "WantedPosterDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	_active_poster = null
	if dialogue_panel:
		dialogue_panel.close_panel()
