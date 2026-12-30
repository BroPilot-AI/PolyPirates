class_name LivelihoodSystem
extends Node3D

const CAMPFIRE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Campfire_Pot_01.tscn")
const HERB_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Plants_03.tscn")
const COCONUT_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_PalmBush_03.tscn")
const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const MABEL_CHARACTER := "Character_Female_Wench_01"
const HarvestScript := preload("res://src/livelihoods/HarvestNode.gd")
const Catalog := preload("res://src/livelihoods/LivelihoodCatalog.gd")

const COOKING_LESSON_FLAG: StringName = &"mabel_livelihood_lesson"
const RECIPE_ORDER: Array[StringName] = [&"spiced_fish", &"shark_stew", &"crew_rations"]

var world: Node3D
var player: Node3D
var cooking_station: Node3D
var cooking_prompt: Label3D
var mentor: Node3D
var harvest_nodes: Array[HarvestNode] = []
var last_message: String = ""


func setup(target_world: Node3D) -> void:
	world = target_world
	player = target_world.player
	_spawn_port_royal_livelihoods()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _is_near_cooking_station() or _get_nearest_harvest() != null


## The one plant that shows the key and gets picked.
func _get_nearest_harvest() -> HarvestNode:
	var nearest: HarvestNode = null
	for node in harvest_nodes:
		if node.can_interact() and (nearest == null or player.global_position.distance_to(node.global_position) < player.global_position.distance_to(nearest.global_position)):
			nearest = node
	return nearest


func try_interact() -> bool:
	var harvest_node := _get_nearest_harvest()
	if harvest_node:
		if ShipStats.player_room_for(harvest_node.item_id) <= 0:
			last_message = ShipStats.HOLD_FULL
			Events.toast_requested.emit("HOLD", ShipStats.HOLD_FULL)
			return true
		if harvest_node.try_interact():
			last_message = "Gathered %s — Gathering level %d" % [
				ItemDatabase.get_item_name(harvest_node.item_id),
				GameState.campaign_state.get_livelihood_level(&"gathering"),
			]
			return true
	if not _is_near_cooking_station():
		return false
	if not bool(GameState.story_state.get_flag(COOKING_LESSON_FLAG, false)):
		GameState.story_state.set_flag(COOKING_LESSON_FLAG, true)
		GameState.add_item("island_herbs", 1)
		last_message = "Mabel: Harvest bright herbs, catch fish, then return to this fire. I gave you your first bundle."
		_update_prompt()
		return true
	for recipe_id in RECIPE_ORDER:
		if not Catalog.can_cook(recipe_id, GameState.get_inventory()):
			continue
		var result := Catalog.cook(recipe_id, GameState.get_inventory())
		GameState.campaign_state.record_livelihood_yield(&"cooking", String(result.result), int(result.xp))
		last_message = "Cooked %s x%d — Cooking level %d" % [
			ItemDatabase.get_item_name(String(result.result)), int(result.quantity),
			GameState.campaign_state.get_livelihood_level(&"cooking"),
		]
		_update_prompt()
		return true
	last_message = "Mabel: Bring one fish and island herbs, shark meat and herbs, or game meat and a wild coconut."
	_update_prompt()
	return true


func get_status_text() -> String:
	return last_message


func get_cooking_station() -> Node3D:
	return cooking_station


func _process(_delta: float) -> void:
	var nearest := _get_nearest_harvest()
	var silent: bool = world.is_key_taken_before(self)
	for node in harvest_nodes:
		node.prompt.visible = node == nearest and not silent
	if cooking_prompt:
		cooking_prompt.visible = _is_near_cooking_station() and nearest == null and not silent
		if cooking_prompt.visible:
			_update_prompt()


func _spawn_port_royal_livelihoods() -> void:
	var island: Island = world.islands.get("port_royal") as Island
	if island == null or island.definition == null or island.builder == null:
		return
	var shore_x := island.definition.island_size * 0.42
	var camp_local := Vector3(shore_x - 17.0, 0.0, 12.0)
	camp_local.y = Grounding.mesh_height(island.builder.terrain_generator, camp_local.x, camp_local.z)
	cooking_station = Node3D.new()
	cooking_station.name = "MabelCookingCamp"
	cooking_station.position = island.position + camp_local
	add_child(cooking_station)
	var fire := CAMPFIRE_SCENE.instantiate() as Node3D
	fire.name = "SyntyCookingFire"
	cooking_station.add_child(fire)
	_disable_visual_collisions(fire)
	mentor = STORY_NPC_SCENE.instantiate() as Node3D
	mentor.name = "MabelQuillMentor"
	var old_model := mentor.get_node_or_null("Model")
	if old_model:
		old_model.free()
	var mentor_model := StoryCharacterFactory.build_model_for_character(MABEL_CHARACTER)
	if mentor_model == null:
		return
	mentor_model.name = "Model"
	mentor.add_child(mentor_model)
	if mentor is StoryNPC:
		(mentor as StoryNPC).character_source = StringName(MABEL_CHARACTER)
	mentor.position = Vector3(-1.8, 0.0, 0.5)
	mentor.rotation.y = -PI * 0.35
	cooking_station.add_child(mentor)
	mentor.set_interaction_available(false)
	_disable_visual_collisions(mentor)
	cooking_prompt = Label3D.new()
	cooking_prompt.name = "CookingPrompt"
	cooking_prompt.position = Vector3(0.0, 2.35, 0.0)
	cooking_prompt.font_size = 28
	cooking_prompt.outline_size = 8
	cooking_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cooking_prompt.no_depth_test = true
	cooking_station.add_child(cooking_prompt)
	_update_prompt()

	# On the open ground behind the camp, clear of the houses either side.
	_spawn_harvest_patch(island, camp_local + Vector3(-8.0, 0.0, 9.0), "island_herbs", HERB_SCENE, 3)
	_spawn_harvest_patch(island, camp_local + Vector3(-14.0, 0.0, 7.0), "wild_coconut", COCONUT_SCENE, 2)


func _spawn_harvest_patch(island: Island, local_position: Vector3, item_id: String, visual_scene: PackedScene, count: int) -> void:
	for index in count:
		var patch := HarvestScript.new() as HarvestNode
		patch.name = "%sPatch%d" % [item_id.to_pascal_case(), index + 1]
		var offset := Vector3(float(index) * 1.8, 0.0, sin(float(index) * 1.7) * 1.4)
		var sample := local_position + offset
		sample.y = Grounding.mesh_height(island.builder.terrain_generator, sample.x, sample.z)
		patch.position = island.position + sample
		patch.item_id = item_id
		patch.yield_count = 2
		patch.setup(player)
		add_child(patch)
		var visual := visual_scene.instantiate() as Node3D
		visual.name = "SyntyHarvestVisual"
		visual.scale = Vector3.ONE * (0.72 if item_id == "island_herbs" else 0.9)
		patch.add_child(visual)
		_disable_visual_collisions(visual)
		harvest_nodes.append(patch)


func _is_near_cooking_station() -> bool:
	return is_instance_valid(player) and is_instance_valid(cooking_station) \
		and player.global_position.distance_to(cooking_station.global_position) <= 4.0


func _update_prompt() -> void:
	if cooking_prompt == null:
		return
	if not bool(GameState.story_state.get_flag(COOKING_LESSON_FLAG, false)):
		cooking_prompt.text = "MABEL QUILL — ISLAND COOK\nE  LEARN GATHERING & COOKING"
		return
	var fishing_level := GameState.campaign_state.get_livelihood_level(&"fishing")
	var cooking_level := GameState.campaign_state.get_livelihood_level(&"cooking")
	cooking_prompt.text = "MABEL'S COOKFIRE  •  FISHING %d  •  COOKING %d\nE  COOK BEST AVAILABLE RECIPE" % [fishing_level, cooking_level]


func _disable_visual_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_visual_collisions(child)
