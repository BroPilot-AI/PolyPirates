class_name TreasureDirector
extends Node

const Catalog := preload("res://src/treasure/TreasureCatalog.gd")
const MAP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Map_03.tscn")
const CHEST_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_03.tscn")
const PILE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_TreasurePile_02.tscn")

const DIG_RANGE := 3.5
const HEAP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Beach_Pile_03.tscn")
const HEAP_SCALE := 0.6
const REVEAL_RANGE := 24.0
## Where the shovel bites in the digging clip: this far from his feet, this far round to his left.
const DIG_REACH := 1.07
const DIG_SIDE := deg_to_rad(34.0)
const DIG_SPEED := 1.4
## Seconds until the sand is thrown clear and the chest shows.
const DIG_SECONDS := 2.7
const DIG_SOUNDS: Array[float] = [0.35, 0.95, 2.4]
const STEP_SPEED := 1.6
## He digs from where he is when something keeps him from the best spot this long.
const STEP_SECONDS := 2.0
const CARTOGRAPHER_MAP_SEQUENCE: Array[StringName] = [&"perdita_cache", &"skull_cove_relic"]

var world: WorldGame
var target_site: Node3D
var prompt: Label3D
var target_position := Vector3.ZERO
var active_map_id: StringName = &""
var last_reward_gold: int = 0
var _digging := false
var _heap: Node3D
var _dig_time := 0.0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	if GameState.campaign_state.active_treasure_map != &"":
		_activate_map(GameState.campaign_state.active_treasure_map)


func _process(_delta: float) -> void:
	if prompt == null or not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var distance := world.player.global_position.distance_to(target_position)
	prompt.visible = distance <= REVEAL_RANGE and not _digging
	prompt.text = "BURIED TREASURE\n[E] DIG" if distance <= DIG_RANGE else "X  SEARCH THE SAND"


func _physics_process(delta: float) -> void:
	if _digging:
		_work_dig(delta)


func start_first_map() -> bool:
	return start_map(&"perdita_cache")


func get_cartographer_offer_map_id() -> StringName:
	# Celeste owns only the authored two-map teaching chain. The sapphire is
	# deliberately withheld for the Tortuga tavern rumor in Side Quest 7.
	if GameState.campaign_state.active_treasure_map != &"":
		return &""
	for map_id in CARTOGRAPHER_MAP_SEQUENCE:
		if not GameState.campaign_state.is_treasure_complete(map_id):
			return map_id
	return &""


func start_cartographer_offer() -> StringName:
	var map_id := get_cartographer_offer_map_id()
	if map_id == &"" or not start_map(map_id):
		return &""
	return map_id


func get_cartographer_offer_pages(map_id: StringName) -> Array:
	return Catalog.get_cartographer_pages(map_id)


func get_map_display_name(map_id: StringName) -> String:
	return String(Catalog.get_map(map_id).get("name", "your current chart"))


func start_map(map_id: StringName) -> bool:
	if not GameState.campaign_state.start_treasure_map(map_id):
		return false
	_activate_map(map_id)
	var map_data := Catalog.get_map(map_id)
	Events.treasure_map_started.emit(map_id, String(map_data.get("island_id", "")))
	return true


func try_interact() -> bool:
	if active_map_id == &"" or not is_instance_valid(world.player):
		return false
	if world.player.global_position.distance_to(target_position) > DIG_RANGE:
		return false
	if not _digging:
		_set_digging(true)
		_dig_time = 0.0
		world.player.animation_controller.play_activity("walk", _dig_spot())
	return true


func is_active() -> bool:
	return active_map_id != &""


func get_target_position() -> Vector3:
	return target_position


func get_target_island_id() -> String:
	return String(Catalog.get_map(active_map_id).get("island_id", ""))


func get_objective_text() -> String:
	var data := Catalog.get_map(active_map_id)
	return "TREASURE MAP — %s" % String(data.get("name", "UNKNOWN CACHE")).to_upper()


func get_status_text() -> String:
	var data := Catalog.get_map(active_map_id)
	var island := world.islands.get(String(data.get("island_id", ""))) as Island
	var distance := world.player.global_position.distance_to(target_position) if is_instance_valid(world.player) else 0.0
	return "%s  •  %s  •  %.0f m  •  M chart" % [String(data.get("riddle", "")), island.definition.display_name if island else "Unknown waters", distance]


func _activate_map(map_id: StringName) -> void:
	active_map_id = map_id
	var data := Catalog.get_map(map_id)
	var island := world.islands.get(String(data.get("island_id", ""))) as Island
	if island == null:
		push_error("Treasure map targets a missing island")
		return
	var offset: Vector3 = data.get("local_offset", Vector3.ZERO)
	var height := 1.0
	if island.builder and island.builder.terrain_generator:
		height = Grounding.mesh_height(island.builder.terrain_generator, offset.x, offset.z)
	target_position = island.global_position + Vector3(offset.x, height + 0.02, offset.z)
	_spawn_dig_site()


func _spawn_dig_site() -> void:
	if is_instance_valid(target_site):
		target_site.queue_free()
	target_site = Node3D.new()
	target_site.name = "ActiveTreasureDigSite"
	target_site.position = target_position
	world.add_child(target_site)
	var map_prop := MAP_SCENE.instantiate() as Node3D
	map_prop.scale = Vector3.ONE * 0.6
	map_prop.rotation = Vector3(-PI * 0.5, 0.3, 0.0)
	target_site.add_child(map_prop)
	prompt = Label3D.new()
	prompt.position = Vector3.UP * 1.5
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 32
	prompt.outline_size = 9
	prompt.no_depth_test = true
	prompt.modulate = Color(1.0, 0.72, 0.2)
	target_site.add_child(prompt)
	_heap = HEAP_SCENE.instantiate() as Node3D
	_heap.get_node("MeshCollider").free()
	_heap.visible = false
	target_site.add_child(_heap)


func _set_digging(digging: bool) -> void:
	_digging = digging
	for child: Node3D in target_site.get_children():
		child.visible = not digging
	_heap.visible = false


## Beside the X, on the side he comes from.
func _dig_spot() -> Vector3:
	var out: Vector3 = world.player.global_position - target_position
	out.y = 0.0
	if out.length() < 0.1:
		out = -world.player.get_facing()
	return target_position + out.normalized() * DIG_REACH


## He steps up to the X and shovels until the chest shows. Moving off or a fight ends it.
func _work_dig(delta: float) -> void:
	var player := world.player
	var motion := player.animation_controller
	if motion.activity.is_empty():
		_set_digging(false)
		return
	var before := _dig_time
	_dig_time += delta
	if motion.activity == "walk":
		var spot := _dig_spot()
		spot.y = player.global_position.y
		player.global_position = player.global_position.move_toward(spot, STEP_SPEED * delta)
		if player.global_position.is_equal_approx(spot) or _dig_time >= STEP_SECONDS:
			var ahead := (target_position - player.global_position).rotated(Vector3.UP, -DIG_SIDE)
			motion.play_activity("dig", player.global_position + ahead, DIG_SPEED)
			_dig_time = 0.0
		return
	_heap.visible = _dig_time >= DIG_SOUNDS[0]
	_heap.scale = Vector3.ONE * HEAP_SCALE * _dig_time / DIG_SECONDS
	for moment in DIG_SOUNDS:
		if before < moment and _dig_time >= moment:
			PolishAudio.play_effect(&"dig", target_position, -4.0, 0.85)
			Events.player_footstep.emit(target_position, &"sand", 1.0)
	if _dig_time >= DIG_SECONDS:
		motion.stop_activity()
		_set_digging(false)
		_dig_treasure()


func _dig_treasure() -> bool:
	var map_id := active_map_id
	var data := Catalog.get_map(map_id)
	if not GameState.campaign_state.complete_treasure_map(map_id):
		return false
	last_reward_gold = int(data.get("gold", 0))
	GameState.gold += last_reward_gold
	Events.gold_changed.emit(last_reward_gold)
	var loot_item := String(data.get("loot_item", ""))
	if not loot_item.is_empty():
		GameState.add_item(loot_item, 1)
		Events.item_collected.emit(loot_item, 1)
	Events.treasure_found.emit(map_id, last_reward_gold)
	_show_opened_chest()
	active_map_id = &""
	return true


func _show_opened_chest() -> void:
	if not is_instance_valid(target_site):
		return
	PolishAudio.play_effect(&"chest", target_position, -4.0)
	for child in target_site.get_children():
		if child != _heap:
			child.queue_free()
	_heap.visible = true
	_heap.scale = Vector3.ONE * HEAP_SCALE
	var chest := CHEST_SCENE.instantiate() as Node3D
	chest.scale = Vector3.ONE * 0.75
	target_site.add_child(chest)
	var pile := PILE_SCENE.instantiate() as Node3D
	pile.position = Vector3(0.7, 0.1, 0.0)
	pile.scale = Vector3.ONE * 0.6
	target_site.add_child(pile)
