class_name MemoryQuestDirector
extends Node

const QUEST_ID: StringName = &"ashes_of_the_brig"
const QUEST_DATA := preload("res://src/quests/data/ashes_of_the_brig.tres")
const WRECK_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_02.tscn")
const PAGE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Map_02.tscn")
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

const MARA_RANGE := 4.0
const WRECK_INTERACT_RANGE := 3.5
const WRECK_REVEAL_RANGE := 22.0

var world: WorldGame
var quest_manager: QuestManager
var dialogue_layer: CanvasLayer
var dialogue_panel: DialoguePanel
var dialogue_open: bool = false
var dialogue_mode: StringName = &""
var wreck_site: Node3D
var wreck_prompt: Label3D


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	quest_manager = world.get_node("QuestManager") as QuestManager
	quest_manager.register_quest(QUEST_DATA)
	_build_dialogue()
	_spawn_reef_wreck()


func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	var mara_available := (_can_offer_quest() or stage in [&"mara_return", &"oath_choice"]) and _is_near_mara()
	if is_instance_valid(world.story_director.mara):
		world.story_director.mara.set_interaction_available(mara_available and not dialogue_open)
	if is_instance_valid(wreck_site):
		wreck_site.visible = GameState.campaign_state.is_quest_active(QUEST_ID) or GameState.campaign_state.is_quest_complete(QUEST_ID)
	if is_instance_valid(wreck_prompt):
		var wreck_distance := world.player.global_position.distance_to(wreck_site.global_position)
		wreck_prompt.visible = stage == &"wreck_log" and wreck_distance <= WRECK_REVEAL_RANGE
		wreck_prompt.text = "WATERLOGGED OATH PAGE\n[E] RECOVER" if wreck_distance <= WRECK_INTERACT_RANGE else "SCORCHED BRIG WRECK"


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_dialogue()
	elif dialogue_mode == &"intro" and key in [KEY_ENTER, KEY_SPACE]:
		_accept_ashes_quest()
	elif dialogue_mode == &"oath_choice" and key in [KEY_1, KEY_2]:
		_resolve_oath_choice(key == KEY_1)


func try_interact() -> bool:
	if dialogue_open:
		return true
	if _can_offer_quest() and _is_near_mara():
		_open_intro()
		return true
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	if stage == &"wreck_log" and world.player.global_position.distance_to(wreck_site.global_position) <= WRECK_INTERACT_RANGE:
		GameState.add_item("crew_oath_page", 1)
		quest_manager.progress_objective(String(QUEST_ID), "interact", "wreck_log")
		return true
	if stage in [&"mara_return", &"oath_choice"] and _is_near_mara():
		if stage == &"mara_return":
			quest_manager.progress_objective(String(QUEST_ID), "talk", "mara_return")
		_open_oath_choice()
		return true
	return false


func is_memory_quest_active() -> bool:
	return dialogue_open or GameState.campaign_state.is_quest_active(QUEST_ID)


func get_offer_objective() -> String:
	return "ASHES OF THE BRIG — SEE MARA VANE ON PORT ROYAL" if _can_offer_quest() else ""


func get_guidance_target() -> Vector3:
	if world != null and GameState.campaign_state.get_quest_stage(QUEST_ID) == &"wreck_log" and is_instance_valid(wreck_site):
		return get_wreck_interaction_position()
	if not (_can_offer_quest() or GameState.campaign_state.is_quest_active(QUEST_ID)) or world == null or not is_instance_valid(world.story_director.mara):
		return Vector3.ZERO
	return world.story_director.mara.global_position + Vector3.UP * 1.6


func get_objective_text() -> String:
	if not GameState.campaign_state.is_quest_active(QUEST_ID):
		return get_offer_objective()
	match GameState.campaign_state.get_quest_stage(QUEST_ID):
		&"wreck_log": return "ASHES OF THE BRIG — DIVE TO THE REEF WRECK"
		&"mara_return": return "ASHES OF THE BRIG — RETURN THE OATH PAGE TO MARA"
		&"oath_choice": return "ASHES OF THE BRIG — SPEAK WITH MARA"
	return "ASHES OF THE BRIG — ASK MARA ABOUT THE BLACK-SAIL WRECK"


func get_status_text() -> String:
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	if stage == &"wreck_log" and is_instance_valid(wreck_site):
		return "Port Royal outer reef  •  %.0f m  •  dive with C" % world.player.global_position.distance_to(wreck_site.global_position)
	if stage == &"mara_return":
		return "The page repeats one line in three hands: We swore."
	return "Mara has been withholding a lead about your former crew."


func get_wreck_interaction_position() -> Vector3:
	return wreck_site.global_position + Vector3.UP * 0.6


func is_wreck_fully_submerged(surface_limit: float = -0.55) -> bool:
	return is_instance_valid(wreck_site) and _highest_visible_mesh_y(wreck_site) <= surface_limit


func _can_offer_quest() -> bool:
	return (
		GameState.campaign_state.is_quest_complete(&"shipwrights_debt")
		and not GameState.campaign_state.is_quest_active(QUEST_ID)
		and not GameState.campaign_state.is_quest_complete(QUEST_ID)
	)


## True when Mara, within reach, has a quest to give or finish.
func mara_has_business() -> bool:
	var stage := GameState.campaign_state.get_quest_stage(QUEST_ID)
	return (_can_offer_quest() or stage in [&"mara_return", &"oath_choice"]) and _is_near_mara()


func _is_near_mara() -> bool:
	return is_instance_valid(world.story_director.mara) and world.player.global_position.distance_to(world.story_director.mara.global_position) <= MARA_RANGE


func _open_intro() -> void:
	dialogue_mode = &"intro"
	dialogue_open = true
	dialogue_panel.show_message(
		"MARA VANE",
		"That black-sail memory's been sitting wrong with me. A hull matching it washed up broken on our own reef three nights before you did. I never went looking—didn't want to know. You do.",
		"[Enter] Follow Mara's lead to the outer reef"
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _accept_ashes_quest() -> void:
	if quest_manager.accept_quest(QUEST_DATA):
		quest_manager.progress_objective(String(QUEST_ID), "talk", "mara_ashes_intro")
	_close_dialogue()


func _open_oath_choice() -> void:
	dialogue_mode = &"oath_choice"
	dialogue_open = true
	var labels: Array[String] = ["1  FIND WHO BROKE IT", "2  MAYBE I BROKE IT"]
	dialogue_panel.show_message(
		"MARA VANE — MEMORY FRAGMENT II",
		"This is a crew-oath page. No cargo before crew. No captain who lies to their own. The fog lifts: hands stacked on a blade, your voice among them—steady, certain—and the final face cut from the memory.",
		"Your answer changes who the castaway chooses to become.",
		labels
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resolve_oath_choice(seek_justice: bool) -> void:
	if GameState.campaign_state.get_quest_stage(QUEST_ID) != &"oath_choice":
		return
	if seek_justice:
		GameState.story_state.adjust_morality(10, "vowed_to_find_oathbreaker")
		GameState.story_state.set_flag(&"oath_stance", "justice")
	else:
		GameState.story_state.adjust_morality(-10, "suspects_own_betrayal")
		GameState.story_state.set_flag(&"oath_stance", "guilt")
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "crew_oath")
	if GameState.story_state.unlock_memory(&"crew_oath"):
		Events.memory_unlocked.emit(&"crew_oath")
	GameState.remove_item("crew_oath_page", 1)
	quest_manager.progress_objective(String(QUEST_ID), "choice", "oath_choice")
	_close_dialogue()


func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_mode = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dialogue() -> void:
	dialogue_layer = CanvasLayer.new()
	dialogue_layer.name = "DialogueLayer"
	dialogue_layer.layer = 11
	add_child(dialogue_layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "DialoguePanel"
	dialogue_layer.add_child(dialogue_panel)
	dialogue_panel.continued.connect(_accept_ashes_quest)
	dialogue_panel.choice_selected.connect(func(index: int) -> void: _resolve_oath_choice(index == 0))


func _spawn_reef_wreck() -> void:
	wreck_site = Node3D.new()
	wreck_site.name = "ScorchedBrigWreck"
	world.add_child(wreck_site)
	var reef_anchor := world.underwater_habitat.global_position + Vector3(8.0, -3.0, 0.0)
	if world.underwater_habitat.get("reef_clusters") is Array and not world.underwater_habitat.reef_clusters.is_empty():
		reef_anchor = world.underwater_habitat.reef_clusters[0].global_position + Vector3.UP * 0.18
	wreck_site.global_position = reef_anchor
	wreck_site.rotation.y = -0.65
	var wreck := WRECK_SCENE.instantiate() as Node3D
	wreck.name = "SyntyShipwreck"
	wreck_site.add_child(wreck)
	_fit_wreck_to_water_column(wreck, reef_anchor.y)
	var page := PAGE_SCENE.instantiate() as Node3D
	page.name = "OathPage"
	page.position = Vector3(0.4, 0.55, 0.2)
	page.rotation = Vector3(-PI * 0.5, 0.0, 0.2)
	page.scale = Vector3.ONE * 0.45
	wreck_site.add_child(page)
	wreck_prompt = Label3D.new()
	wreck_prompt.name = "Prompt"
	wreck_prompt.position = Vector3.UP * 1.7
	wreck_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	wreck_prompt.font_size = 34
	wreck_prompt.outline_size = 10
	wreck_prompt.no_depth_test = true
	wreck_prompt.modulate = Color(1.0, 0.76, 0.25)
	wreck_site.add_child(wreck_prompt)
	SolidWhenVisible.apply(wreck_site)
	wreck_site.visible = false


func _fit_wreck_to_water_column(wreck: Node3D, seabed_y: float) -> void:
	var bounds := _calculate_model_bounds(wreck)
	var horizontal_extent := maxf(bounds.size.x, bounds.size.z)
	var available_height := maxf(-0.78 - seabed_y, 1.0)
	var horizontal_scale := 8.5 / maxf(horizontal_extent, 0.001)
	var vertical_scale := available_height / maxf(bounds.size.y, 0.001)
	var scale_factor := minf(horizontal_scale, vertical_scale) * 0.9
	wreck.scale = Vector3.ONE * scale_factor
	# Center the hull laterally and put its lowest authored mesh point on the
	# procedural reef shelf. This avoids both surface-breaking ribs and a wreck
	# that appears to float in the deep-water fog.
	wreck.position = Vector3(
		-bounds.get_center().x * scale_factor,
		-bounds.position.y * scale_factor + 0.04,
		-bounds.get_center().z * scale_factor
	)


func _highest_visible_mesh_y(root_node: Node) -> float:
	var highest := -INF
	for mesh_node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		if mesh.mesh == null or not mesh.visible:
			continue
		var bounds := mesh.get_aabb()
		for x in [0.0, 1.0]:
			for y in [0.0, 1.0]:
				for z in [0.0, 1.0]:
					var corner := bounds.position + bounds.size * Vector3(x, y, z)
					highest = maxf(highest, (mesh.global_transform * corner).y)
	return highest


func _calculate_model_bounds(model: Node3D) -> AABB:
	var points: Array[Vector3] = []
	_collect_mesh_bounds(model, model, points)
	if points.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds


func _collect_mesh_bounds(root_model: Node3D, node: Node, points: Array[Vector3]) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var relative := root_model.global_transform.affine_inverse() * mesh.global_transform
		var bounds := mesh.get_aabb()
		for x in [0.0, 1.0]:
			for y in [0.0, 1.0]:
				for z in [0.0, 1.0]:
					points.append(relative * (bounds.position + bounds.size * Vector3(x, y, z)))
	for child in node.get_children():
		_collect_mesh_bounds(root_model, child, points)
