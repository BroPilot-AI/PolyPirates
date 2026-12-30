class_name MentorDirector
extends Node

## Spawns the Part A teaching mentors, drives their code-built dialogue
## panel, detects lesson completion, and exposes HUD text. Mirrors
## CampaignDirector.gd's dialogue/page-routing pattern exactly.

const Catalog := preload("res://src/tutorial/LessonCatalog.gd")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DUMMY_SCRIPT := preload("res://src/tutorial/PracticeDummy.gd")

const ONBOARDING_LESSONS: Array[StringName] = [&"move", &"combat", &"fishing", &"swimming", &"sailing", &"upgrades"]
const PROXIMITY_RANGE := 4.0
const MOVE_SPEED_THRESHOLD := 1.5
const SHIP_SPEED_THRESHOLD := 1.5
const SWIM_DEPTH_THRESHOLD := -1.5
const LESSON_COMPLETE_DISPLAY_SECONDS := 3.0

var world: Node
var mentors: Dictionary = {}
var dummy: StaticBody3D
var dialogue_open := false
var dialogue_lesson_id: StringName = &""
var page_index: int = 0
var dialogue_layer: CanvasLayer
var panel: PanelContainer
var speaker: Label
var body: Label
var hint: Label
var dialogue_pages_override: Array = []

var _current_lesson_id: StringName:
	get: return GameState.story_state.get_flag(&"mentor_lesson", &"")
	set(lesson_id): GameState.story_state.set_flag(&"mentor_lesson", lesson_id)
var _lesson_complete_name: String = ""
var _lesson_complete_timer: float = 0.0
var _move_walked := false
var _move_jumped := false


func setup(owner_world: Node) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_mentors()
	_spawn_practice_dummy()
	if not Events.fish_caught.is_connected(_on_fish_caught):
		Events.fish_caught.connect(_on_fish_caught)
	if not Events.enemy_damaged.is_connected(_on_enemy_damaged):
		Events.enemy_damaged.connect(_on_enemy_damaged)
	if not Events.ship_upgraded.is_connected(_on_ship_upgraded):
		Events.ship_upgraded.connect(_on_ship_upgraded)
	if not Events.treasure_found.is_connected(_on_treasure_found):
		Events.treasure_found.connect(_on_treasure_found)


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	_update_prompts()
	_poll_move_completion()
	_poll_swimming_completion()
	_poll_sailing_completion()
	if _lesson_complete_timer > 0.0:
		_lesson_complete_timer = maxf(_lesson_complete_timer - delta, 0.0)


func is_tutorial_active() -> bool:
	if dialogue_open or _lesson_complete_timer > 0.0:
		return true
	return _current_lesson_id != &"" and not GameState.campaign_state.is_lesson_done(_current_lesson_id)


func get_objective_text() -> String:
	if _lesson_complete_timer > 0.0:
		return "LESSON COMPLETE — %s" % _lesson_complete_name.to_upper()
	var lesson := Catalog.get_lesson(_current_lesson_id)
	return "%s — LEARN TO %s" % [String(lesson.get("mentor_name", "MENTOR")).to_upper(), String(_current_lesson_id).to_upper()]


func get_status_text() -> String:
	if _lesson_complete_timer > 0.0:
		return "Reward granted  •  Press E to visit another mentor"
	if dialogue_open:
		var pages := _get_dialogue_pages()
		if page_index < pages.size():
			return String((pages[page_index] as Dictionary).get("hint", ""))
		return "Press E nearby to talk"
	return _objective_hint_for(_current_lesson_id)


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _find_interactable_mentor() != &""


func try_interact() -> bool:
	if dialogue_open:
		return true
	if world == null or not is_instance_valid(world.player):
		return false
	var nearest_id := _find_interactable_mentor()
	if nearest_id == &"":
		return false
	_open_lesson(nearest_id)
	return true


func has_nearby_mentor() -> bool:
	return _find_interactable_mentor() != &""


func should_prioritize_nearby_mentor() -> bool:
	var nearest_id := _find_interactable_mentor()
	return nearest_id != &"" and not _has_started(nearest_id)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	if event.keycode == KEY_ESCAPE:
		_close_dialogue()
	elif event.keycode in [KEY_ENTER, KEY_SPACE]:
		page_index += 1
		_show_page()


func _find_interactable_mentor() -> StringName:
	var nearest := &""
	var best := PROXIMITY_RANGE
	for lesson_id in mentors.keys():
		var mentor: Node3D = mentors[lesson_id]
		var distance: float = world.player.global_position.distance_to(mentor.global_position) if is_instance_valid(mentor) else INF
		if distance <= best:
			best = distance
			nearest = lesson_id
	return nearest


func _open_lesson(lesson_id: StringName) -> void:
	var first_meeting := not _has_started(lesson_id)
	dialogue_lesson_id = lesson_id
	page_index = 0
	GameState.story_state.set_flag(_started_flag(lesson_id))
	_current_lesson_id = lesson_id
	_lesson_complete_timer = 0.0
	dialogue_open = true
	dialogue_pages_override.clear()
	if lesson_id == &"treasure" and world.treasure_director:
		var offer_id: StringName = world.treasure_director.get_cartographer_offer_map_id()
		if offer_id == &"skull_cove_relic":
			dialogue_pages_override = world.treasure_director.get_cartographer_offer_pages(offer_id)
		elif offer_id == &"":
			dialogue_pages_override = _cartographer_waiting_pages()
		world.treasure_director.start_cartographer_offer()
	var mentor: Node3D = mentors.get(lesson_id)
	if is_instance_valid(mentor) and mentor.has_method("play_dialogue_gesture"):
		mentor.play_dialogue_gesture(&"Wave" if first_meeting else &"Talk")
	panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_page()


func _show_page() -> void:
	var pages := _get_dialogue_pages()
	if page_index >= pages.size():
		_close_dialogue()
		return
	var page: Dictionary = pages[page_index]
	speaker.text = String(page.get("speaker", ""))
	body.text = String(page.get("body", ""))
	hint.text = String(page.get("hint", ""))


func _get_dialogue_pages() -> Array:
	if not dialogue_pages_override.is_empty():
		return dialogue_pages_override
	return Catalog.get_lesson(dialogue_lesson_id).get("pages", []) as Array


func _cartographer_waiting_pages() -> Array:
	var active_map: StringName = GameState.campaign_state.active_treasure_map
	if active_map != &"":
		var active_name: String = world.treasure_director.get_map_display_name(active_map)
		return [{
			"speaker": "CARTOGRAPHER CELESTE MARROW",
			"body": "One chart at a time, captain. The ink on %s will not find its own way home." % active_name,
			"hint": "[Enter] Return to the active treasure hunt",
		}]
	return [{
		"speaker": "CARTOGRAPHER CELESTE MARROW",
		"body": "You have solved every chart I am ready to trust you with. Listen in Tortuga if you want another lead; sailors lose secrets as quickly as coin.",
		"hint": "[Enter] The next treasure hook belongs to the tavern rumor board",
	}]


func _close_dialogue() -> void:
	dialogue_open = false
	panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _objective_hint_for(lesson_id: StringName) -> String:
	match lesson_id:
		&"move": return "WASD move  •  Shift sprint  •  Space jump"
		&"combat": return "Q cycle weapons  •  LMB fire/hold to block  •  RMB melee/whip  •  R reload  •  hit the dummy"
		&"fishing": return "E cast  •  E hook the bite  •  F sell"
		&"swimming": return "Swim out past the shallows, then C to dive below the surface"
		&"sailing": return "E take the harbor launch at the pier head  •  W raise sail"
		&"upgrades": return "E talk to Rooke  •  1-5 buy a module"
		&"treasure": return "M read the chart  •  sail to Isla Perdita  •  E dig at the X"
		_: return ""


func _poll_move_completion() -> void:
	if not _is_awaiting(&"move"):
		return
	if not _move_walked and Vector2(world.player.velocity.x, world.player.velocity.z).length() > MOVE_SPEED_THRESHOLD:
		_move_walked = true
	if not _move_jumped and Input.is_action_just_pressed("jump"):
		_move_jumped = true
	if _move_walked and _move_jumped:
		_complete_lesson(&"move")


func _poll_swimming_completion() -> void:
	if not _is_awaiting(&"swimming"):
		return
	if world.player.has_method("is_in_water") and world.player.is_in_water() and world.player.global_position.y < SWIM_DEPTH_THRESHOLD:
		_complete_lesson(&"swimming")


func _poll_sailing_completion() -> void:
	if not _is_awaiting(&"sailing"):
		return
	if world.player_aboard and is_instance_valid(world.player_ship) and world.player_ship.linear_velocity.length() > SHIP_SPEED_THRESHOLD:
		_complete_lesson(&"sailing")


func _on_fish_caught(_item_id: String, _display_name: String) -> void:
	if _is_awaiting(&"fishing"):
		_complete_lesson(&"fishing")


func _on_enemy_damaged(enemy: Node, _amount: int) -> void:
	if enemy == dummy and _is_awaiting(&"combat"):
		_complete_lesson(&"combat")


func _on_ship_upgraded(_upgrade_id: String) -> void:
	_complete_lesson(&"upgrades")


func _on_treasure_found(_map_id: StringName, _value: int) -> void:
	if _is_awaiting(&"treasure"):
		_complete_lesson(&"treasure")


func _started_flag(lesson_id: StringName) -> StringName:
	return StringName("mentor_started_%s" % lesson_id)


func _has_started(lesson_id: StringName) -> bool:
	return GameState.story_state.get_flag(_started_flag(lesson_id))


func _is_awaiting(lesson_id: StringName) -> bool:
	return _has_started(lesson_id) and not GameState.campaign_state.is_lesson_done(lesson_id)


func _complete_lesson(lesson_id: StringName) -> void:
	if not GameState.campaign_state.mark_lesson(lesson_id):
		return
	var lesson := Catalog.get_lesson(lesson_id)
	var reward: int = int(lesson.get("reward_gold", 0))
	if reward > 0:
		GameState.gold += reward
		Events.gold_changed.emit(reward)
	var mentor: Node3D = mentors.get(lesson_id)
	if is_instance_valid(mentor) and mentor.has_method("play_dialogue_gesture"):
		mentor.play_dialogue_gesture(&"Wave")
	_current_lesson_id = lesson_id
	_lesson_complete_name = String(lesson.get("mentor_name", ""))
	_lesson_complete_timer = LESSON_COMPLETE_DISPLAY_SECONDS
	if _all_lessons_done():
		GameState.campaign_state.mark_onboarding_complete()
	Events.checkpoint_requested.emit("Lesson done")


func _all_lessons_done() -> bool:
	# Onboarding is the Part A tutorial set; later mentors (e.g. the Part B
	# cartographer) are tracked as lessons but do not gate onboarding_complete.
	for lesson_id in ONBOARDING_LESSONS:
		if not GameState.campaign_state.is_lesson_done(lesson_id):
			return false
	return true


func _update_prompts() -> void:
	var nearest := &"" if dialogue_open or world.is_key_taken_before(self) else _find_interactable_mentor()
	if not dialogue_open and world.side_story_director and world.side_story_director.ironsides_answers() and not world.is_key_taken_before(world.side_story_director):
		nearest = &"combat"
	for lesson_id in mentors.keys():
		var mentor: Node3D = mentors[lesson_id]
		if not is_instance_valid(mentor):
			continue
		mentor.set_interaction_available(lesson_id == nearest)


func _spawn_mentors() -> void:
	var start_island: Node3D = world.islands.get(world.starting_island) as Node3D
	if start_island == null:
		return
	var shore_x: float = start_island.definition.island_size * 0.42
	for lesson_id in Catalog.get_lesson_ids():
		var lesson := Catalog.get_lesson(lesson_id)
		var mesh_path := String(lesson.get("mesh", ""))
		if mesh_path.is_empty():
			continue
		var npc := STORY_NPC_SCENE.instantiate() as Node3D
		npc.name = "Mentor%s" % String(lesson_id).capitalize()
		var character_name := mesh_path.get_file().get_basename()
		var character_scene_path := String(lesson.get("scene", ""))
		var old_model := npc.get_node_or_null("Model")
		if old_model:
			npc.remove_child(old_model)
			old_model.free()
		# Prefer Mixamo libraries (male deckhand / Mara female) so mentors idle,
		# talk, and wave instead of T-pose / procedural holds.
		var animated_model: Node3D = CharacterFactory.build_model_for_character(character_name)
		if animated_model:
			animated_model.name = "Model"
			npc.add_child(animated_model)
			if npc is StoryNPC:
				(npc as StoryNPC).character_source = StringName(character_name)
			CharacterFactory.apply_look(npc, lesson.get("look", &""))
		elif not character_scene_path.is_empty():
			var character_scene := load(character_scene_path) as PackedScene
			if character_scene:
				var character_model := character_scene.instantiate() as Node3D
				character_model.name = "Model"
				_select_character_mesh(character_model, character_name)
				_disable_character_collision(character_model)
				npc.add_child(character_model)
		var dock_island := String(lesson.get("dock_island", ""))
		var target_dock: Node3D = world.get_fishing_activity_for_island(dock_island) if not dock_island.is_empty() else null
		if is_instance_valid(target_dock):
			# Stand on the fishing pier deck (origin is walk surface). Keep
			# mentors inside the collision footprint so they are not over water.
			npc.position = target_dock.global_transform * Vector3(-1.0, 0.0, 0.9)
			npc.rotation.y = target_dock.rotation.y - PI * 0.5
		elif StringName(lesson.get("placement", &"")) == &"starter_dock" and is_instance_valid(world.starter_dock):
			# Pier runs seaward (+X); place mentors on the near deck, not out on
			# the end piles. Swimming mentor stays closer to the water edge.
			var dock_offset := Vector3(1.4, 0.0, -1.2 if lesson_id == &"swimming" else 1.4)
			npc.position = world.starter_dock.global_transform * dock_offset
			npc.rotation.y = PI * 0.5
		else:
			var offset: Vector3 = lesson.get("position_offset", Vector3.ZERO)
			var local_x: float = shore_x + offset.x
			var terrain: TerrainGenerator = start_island.builder.terrain_generator if start_island.builder else null
			var ground_y: float = offset.y
			if terrain:
				ground_y = Grounding.mesh_height(terrain, local_x, offset.z) + 0.02
			npc.position = start_island.position + Vector3(local_x, ground_y, offset.z)
			npc.rotation.y = PI
		var prompt := npc.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.text = "%s\n[E] Talk" % String(lesson.get("mentor_name", "")).to_upper()
		world.add_child(npc)
		mentors[lesson_id] = npc


func mentor_uses_catalog_character(lesson_id: StringName) -> bool:
	var mentor: Node3D = mentors.get(lesson_id)
	if not is_instance_valid(mentor):
		return false
	var expected_path := String(Catalog.get_lesson(lesson_id).get("mesh", ""))
	if expected_path.is_empty():
		return false
	var expected_name := expected_path.get_file().get_basename()
	if mentor is StoryNPC and String((mentor as StoryNPC).character_source) == expected_name:
		return true
	var character_mesh := _find_visible_character_mesh(mentor)
	if character_mesh != null and character_mesh.mesh != null:
		if character_mesh.mesh.resource_path == expected_path:
			return true
		if String(character_mesh.name) == expected_name:
			return true
	# Animated Mixamo body is intentional for male/female pirate mentors.
	return CharacterFactory.uses_animated_library(expected_name)


func mentor_character_is_bound_to_skeleton(lesson_id: StringName) -> bool:
	var mentor: Node3D = mentors.get(lesson_id)
	if not is_instance_valid(mentor):
		return false
	var character_mesh := _find_visible_character_mesh(mentor)
	if character_mesh != null and not character_mesh.skeleton.is_empty() and character_mesh.get_node_or_null(character_mesh.skeleton) is Skeleton3D:
		return true
	# Mixamo GLB meshes are often parented under Skeleton3D without a skeleton path.
	return _find_skeleton(mentor) != null and _find_mesh(mentor) != null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func all_mentors_have_physical_support() -> bool:
	return not mentors.is_empty() and get_unsupported_mentor_ids().is_empty()


func all_mentor_roots_are_visibly_above_water() -> bool:
	if mentors.is_empty():
		return false
	for mentor in mentors.values():
		if not is_instance_valid(mentor) or (mentor as Node3D).global_position.y < 0.55:
			return false
	return true


func get_unsupported_mentor_ids() -> Array[StringName]:
	var unsupported: Array[StringName] = []
	if world == null:
		return [&"world_missing"]
	var space_state: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for lesson_id in mentors.keys():
		var mentor = mentors[lesson_id]
		if not is_instance_valid(mentor):
			unsupported.append(StringName(lesson_id))
			continue
		var start: Vector3 = mentor.global_position + Vector3.UP * 0.2
		var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 2.2, 1)
		if space_state.intersect_ray(query).is_empty():
			unsupported.append(StringName(lesson_id))
	return unsupported


func _spawn_practice_dummy() -> void:
	var start_island: Node3D = world.islands.get(world.starting_island) as Node3D
	if start_island == null:
		return
	var lesson := Catalog.get_lesson(&"combat")
	var offset: Vector3 = lesson.get("dummy_offset", Vector3.ZERO)
	var shore_x: float = start_island.definition.island_size * 0.42
	dummy = DUMMY_SCRIPT.new()
	dummy.name = "PracticeDummy"
	var local_x: float = shore_x + offset.x
	var terrain: TerrainGenerator = start_island.builder.terrain_generator if start_island.builder else null
	var ground_y: float = Grounding.mesh_height(terrain, local_x, offset.z) + 0.02 if terrain else offset.y
	dummy.position = start_island.position + Vector3(local_x, ground_y, offset.z)
	world.add_child(dummy)


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found:
			return found
	return null


func _find_character_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and String(node.name).begins_with("Character_"):
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_character_mesh(child)
		if found:
			return found
	return null


func _find_visible_character_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.visible and String(node.name).begins_with("Character_"):
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_visible_character_mesh(child)
		if found:
			return found
	return null


func _disable_character_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_character_collision(child)


func _select_character_mesh(node: Node, selected_name: String) -> void:
	if node is MeshInstance3D and String(node.name).begins_with("Character_"):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.visible = String(node.name) == selected_name
		if mesh_instance.visible and mesh_instance.get_parent() is Skeleton3D:
			mesh_instance.skeleton = NodePath("..")
	for child in node.get_children():
		_select_character_mesh(child, selected_name)


func _build_dialogue() -> void:
	dialogue_layer = CanvasLayer.new()
	dialogue_layer.layer = 11
	add_child(dialogue_layer)
	panel = PanelContainer.new()
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.position = Vector2(-540.0, -270.0)
	panel.size = Vector2(1080.0, 225.0)
	PirateTheme.apply(panel)
	dialogue_layer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	speaker = Label.new()
	speaker.add_theme_font_size_override("font_size", 24)
	speaker.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	box.add_child(speaker)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
	box.add_child(hint)
