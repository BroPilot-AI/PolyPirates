class_name MinorSiteDirector
extends Node

## Spawns authored minor ocean sites, handles discovery, chart exposure, and
## small content hooks (cache, wreck dive, hermit, bottle message).

const Catalog := preload("res://src/world/MinorSiteCatalog.gd")
## Beside the hull: the widest wreck reaches 7.6 m out.
const SALVAGE_OFFSET := Vector3(9, -3, 6)
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const ROCK_SCENES: Array[String] = [
	"res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Large_01.tscn",
	"res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Huge_01.tscn",
	"res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Arch_01.tscn",
	"res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rocks_01.tscn",
]
const WRECK_SCENES: Array[String] = [
	"res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_01.tscn",
	"res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_02.tscn",
	"res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_03.tscn",
]
const PALM_SCENE := "res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_PalmTree_01.tscn"
const SAND_SCENE := "res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Beach_01.tscn"
const SHACK_SCENE := "res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Tent_01.tscn"
const SAND_TOP := 1.2
const HERMIT_OFFSET := Vector3(1.0, SAND_TOP + 0.05, 2.0)
const SHACK_OFFSET := Vector3(2.5, SAND_TOP, -2.5)
const CHEST_SCENE := "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn"

var world: WorldGame
var sites: Dictionary = {} ## site_id -> Node3D root
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _active_site: StringName = &""
var _bottle: MeshInstance3D


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_all_sites()


func get_site_count() -> int:
	return sites.size()


func get_discovered_ids() -> Array[StringName]:
	var raw: Array = GameState.story_state.get_flag(&"discovered_minor_sites", []) as Array
	var result: Array[StringName] = []
	for entry in raw:
		result.append(StringName(entry))
	return result


func is_discovered(site_id: StringName) -> bool:
	return site_id in get_discovered_ids()


func get_site_position(site_id: StringName) -> Vector3:
	var node: Node3D = sites.get(site_id) as Node3D
	if is_instance_valid(node):
		return node.global_position
	var entry := Catalog.get_site(site_id)
	return entry.get("position", Vector3.ZERO) as Vector3


func interaction() -> Dictionary:
	if dialogue_open or world.player_aboard:
		return {}
	var id := _nearest_interactable_site()
	if id == &"":
		return {}
	if Catalog.get_site(id).hook == &"wreck_dive":
		var salvage := get_site_position(id) + SALVAGE_OFFSET
		var close := _can_salvage(id)
		return {"priority": 55, "text": "E  FREE THE STRONGBOX" if close else "C  DIVE BELOW THE ORANGE FLOAT",
			"position": salvage + Vector3.UP * (0.9 if close else 5.1)}
	var labels := {&"bottle_message": "READ BOTTLE", &"wreck_dive": "SALVAGE WRECK",
		&"hermit": "SPEAK TO HERMIT", &"buried_cache": "DIG UP CACHE"}
	return {"priority": 55, "text": "E  " + labels[Catalog.get_site(id).hook],
		"position": get_site_position(id) + Vector3.UP * 2.2}


func try_interact() -> bool:
	if dialogue_open:
		return true
	var nearest := _nearest_interactable_site()
	if nearest == &"":
		return false
	if Catalog.get_site(nearest).hook == &"wreck_dive" and not _can_salvage(nearest):
		return false
	_interact_site(nearest)
	return true


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var tracker: Node3D = world.player
	if world.player_aboard and is_instance_valid(world.player_ship):
		tracker = world.player_ship
	if not is_instance_valid(tracker):
		return
	if is_instance_valid(_bottle) and _bottle.visible and tracker.global_position.distance_to(_bottle.global_position) < 70.0:
		_bottle.global_position.y = 0.18 + Ocean.surface_at(_bottle, _bottle.global_position)
	var discovered := get_discovered_ids()
	for site_id in sites.keys():
		if StringName(site_id) in discovered:
			continue
		var entry: Dictionary = Catalog.get_site(StringName(site_id))
		var root: Node3D = sites[site_id] as Node3D
		if not is_instance_valid(root):
			continue
		var radius: float = float(entry.get("discovery_radius", 36.0))
		if tracker.global_position.distance_to(root.global_position) <= radius:
			_discover(StringName(site_id), true)


func _spawn_all_sites() -> void:
	for site_id in Catalog.get_site_ids():
		var entry := Catalog.get_site(site_id)
		var root := Node3D.new()
		root.name = "MinorSite_%s" % String(site_id)
		world.add_child(root)
		root.global_position = entry.get("position", Vector3.ZERO) as Vector3
		# Sit rocks slightly above the waterline; wrecks partly submerged.
		var kind := StringName(entry.get("kind", &"rock"))
		root.global_position.y = -0.35 if kind == &"wreck_field" else 0.05
		_dress_site(root, site_id, entry)
		sites[site_id] = root
		if is_discovered(site_id):
			_mark_discovered_visual(root, true)


func _dress_site(root: Node3D, site_id: StringName, entry: Dictionary) -> void:
	var kind := StringName(entry.get("kind", &"rock"))
	var seed_value: int = absi(int(hash(String(site_id))))
	match kind:
		&"sandbar":
			_add_sand(root)
			_add_instance(root, ROCK_SCENES[seed_value % ROCK_SCENES.size()], Vector3(-4.5, 0.6, 2.5), 0.4)
			# Seaward of the largest rock, which reaches z -3 here.
			_add_instance(root, PALM_SCENE, Vector3(-1.5, SAND_TOP, -4.0), 0.85)
		&"wreck_field":
			_add_instance(root, WRECK_SCENES[seed_value % WRECK_SCENES.size()], Vector3(0, -0.8, 0), 1.0)
			_add_instance(root, ROCK_SCENES[0], Vector3(-10, -0.2, 3), 0.7)
		&"cave":
			# The coastal director builds a continuous, collidable passage.
			pass
		&"cliff":
			_add_instance(root, "res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Arch_01.tscn", Vector3.ZERO, 1.1)
			_add_instance(root, ROCK_SCENES[1], Vector3(5, 0, -2), 0.9)
		&"volcano":
			_add_instance(root, "res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Huge_01.tscn", Vector3.ZERO, 1.4)
			_add_instance(root, ROCK_SCENES[2], Vector3(3, 1.5, 0), 1.0)
		_:
			_add_instance(root, ROCK_SCENES[seed_value % ROCK_SCENES.size()], Vector3.ZERO, 1.0)
	var hook := StringName(entry.get("hook", &"none"))
	if hook == &"wreck_dive" and not GameState.story_state.get_flag(StringName("minor_hook_done_%s" % site_id), false):
		var art := preload("res://src/world/CoastalScenery.gd")
		var gear := art.group(root, "Salvage", root.global_position + SALVAGE_OFFSET)
		art.dressing(gear, preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn"), Vector3.ZERO, Vector3(1.4, 0.9, 0.95))
		art.plank(gear, Vector3(0, 1.85, 0), Vector3(0.05, 3.3, 0.05), art.ROPE)
		art.plank(gear, Vector3(0, 3.6, 0), Vector3(0.55, 0.55, 0.55), art.CORK, true)
	if hook == &"bottle_message" and not GameState.story_state.get_flag(&"minor_hook_done_bottle_reef", false):
		_bottle = preload("res://src/world/CoastalScenery.gd").dressing(root,
			preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bottle_01.tscn"),
			Vector3(0, 0.18, 5.0), Vector3(0.35, 0.9, 0.35))
		_bottle.rotation.z = 0.67
	if hook == &"buried_cache":
		_add_instance(root, CHEST_SCENE, Vector3(1.5, 0.2, -1.2), 0.9)
	if hook == &"hermit":
		var hermit := CharacterFactory.spawn(
			world,
			"HermitOfTheCay",
			"Character_Pirate_First_Mate_01",
			root.global_position + HERMIT_OFFSET,
			"THE HERMIT\n[E] SPEAK"
		)
		if hermit:
			hermit.set_meta("minor_site_id", String(site_id))
			root.set_meta("hermit", hermit)
		_add_instance(root, SHACK_SCENE, SHACK_OFFSET, 1.0)
	var label := Label3D.new()
	label.name = "DiscoveryLabel"
	label.add_to_group(&"far_label")
	label.position = Vector3(0, 4.5, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.outline_size = 8
	label.no_depth_test = true
	label.text = "?"
	label.modulate = Color(0.85, 0.85, 0.7, 0.55)
	root.add_child(label)
	root.set_meta("site_id", String(site_id))
	root.set_meta("hook", String(hook))


## A beach whose own collision stays on: people stand on it and boats ground on it.
func _add_sand(root: Node3D) -> void:
	var sand := (load(SAND_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(sand)


func _add_instance(parent: Node3D, scene_path: String, offset: Vector3, scale_mul: float) -> void:
	if not ResourceLoader.exists(scene_path):
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	var node := packed.instantiate() as Node3D
	if node == null:
		return
	parent.add_child(node)
	node.position = offset
	node.scale = Vector3.ONE * scale_mul
	_disable_heavy_collision(node)


func _disable_heavy_collision(node: Node) -> void:
	# Keep visuals; avoid blocking sea traffic with dense rock colliders.
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_heavy_collision(child)


func _discover(site_id: StringName, award: bool) -> void:
	if is_discovered(site_id):
		return
	var discovered := get_discovered_ids()
	discovered.append(site_id)
	var raw: Array = []
	for id in discovered:
		raw.append(String(id))
	GameState.story_state.set_flag(&"discovered_minor_sites", raw)
	var entry := Catalog.get_site(site_id)
	var root: Node3D = sites.get(site_id) as Node3D
	if is_instance_valid(root):
		_mark_discovered_visual(root, true)
	if award:
		var gold := int(entry.get("reward_gold", 10))
		GameState.gold += gold
		Events.gold_changed.emit(gold)
		Events.toast_requested.emit("DISCOVERED", "%s  •  +%dG" % [String(entry.get("display_name", site_id)), gold])
		Events.sandbox_action.emit(&"discovery", site_id, 1)
	if Events.has_signal("island_discovered"):
		# Reuse chart listeners that already react to discovery signals.
		Events.island_discovered.emit("minor:%s" % String(site_id))


func _mark_discovered_visual(root: Node3D, discovered: bool) -> void:
	var label := root.get_node_or_null("DiscoveryLabel") as Label3D
	if label == null:
		return
	if discovered:
		var site_id := StringName(root.get_meta("site_id", ""))
		var entry := Catalog.get_site(site_id)
		label.text = String(entry.get("display_name", site_id))
		label.modulate = Color(1.0, 0.86, 0.4, 0.95)
	else:
		label.text = "?"
		label.modulate = Color(0.85, 0.85, 0.7, 0.55)


func _nearest_interactable_site() -> StringName:
	if not is_instance_valid(world.player):
		return &""
	var best := &""
	var best_dist := 8.0
	for id in get_discovered_ids():
		if not sites.has(id):
			continue
		var entry := Catalog.get_site(id)
		var hook := StringName(entry.get("hook", &"none"))
		if hook == &"none":
			continue
		if bool(GameState.story_state.get_flag(StringName("minor_hook_done_%s" % String(id)), false)):
			continue
		var root: Node3D = sites[id]
		if not is_instance_valid(root):
			continue
		var dist := world.player.global_position.distance_to(root.global_position)
		if hook == &"wreck_dive":
			dist = world.player.global_position.distance_to(root.global_position + SALVAGE_OFFSET)
		if dist < best_dist:
			best_dist = dist
			best = id
	return best


func _interact_site(site_id: StringName) -> void:
	var entry := Catalog.get_site(site_id)
	var hook := StringName(entry.get("hook", &"none"))
	_active_site = site_id
	match hook:
		&"buried_cache":
			_resolve_cache(site_id, entry)
		&"wreck_dive":
			_resolve_wreck(site_id, entry)
		&"hermit":
			_resolve_hermit(site_id, entry)
		&"bottle_message":
			_resolve_bottle(site_id, entry)
		_:
			_show(String(entry.get("display_name", site_id)), String(entry.get("flavor", "")), "Nothing more to take.")


func _resolve_cache(site_id: StringName, entry: Dictionary) -> void:
	GameState.story_state.set_flag(StringName("minor_hook_done_%s" % String(site_id)), true)
	if site_id == &"salt_mirror" and world.coastal_director:
		world.coastal_director.sync_leads()
		GameState.gold += 55
		Events.gold_changed.emit(55)
		_show(String(entry.display_name), "Inside the tin lies a bellfounder's sketch. An amber lantern hangs at the north end of Fog Ladder.", "+55G  •  Chart lead recorded")
		return
	GameState.gold += 55
	Events.gold_changed.emit(55)
	_show(String(entry.display_name), "You dig under the lee of a rock. A tin box of coin and a dry plug of tobacco.", "+55G  •  cache claimed")


func _can_salvage(site_id: StringName) -> bool:
	return (not world.player_aboard and world.player.is_swimming and world.player.global_position.y < -1.5
		and world.player.global_position.distance_to(get_site_position(site_id) + SALVAGE_OFFSET) <= 2.1)


func _resolve_wreck(site_id: StringName, entry: Dictionary) -> void:
	if not _can_salvage(site_id) or GameState.story_state.get_flag(StringName("minor_hook_done_%s" % site_id), false):
		return
	if ShipStats.player_room_for("timber") < 2:
		Events.toast_requested.emit("HOLD FULL", "Free two spaces for the salvage.")
		return
	var gear: Node3D = sites[site_id].get_node_or_null("Salvage")
	if gear:
		gear.queue_free()
	GameState.story_state.set_flag(StringName("minor_hook_done_%s" % String(site_id)), true)
	GameState.gold += 70
	GameState.add_item("timber", 2)
	Events.gold_changed.emit(70)
	Events.item_collected.emit("timber", 2)
	var message := "You dive the wreck's ribs and cut free a strongbox and sound timber."
	if site_id == &"broken_keel_yard" and world.coastal_director:
		world.coastal_director.sync_leads()
		message += " A builder's mark points to the green lantern south of Widow's Cave."
	_show(String(entry.display_name), message, "+70G  •  timber x2")


func _resolve_hermit(site_id: StringName, entry: Dictionary) -> void:
	GameState.story_state.set_flag(StringName("minor_hook_done_%s" % String(site_id)), true)
	GameState.story_state.set_flag(&"hermit_cay_spoken", true)
	GameState.story_state.adjust_morality(2, "Shared water with the hermit of the cay")
	_show("THE HERMIT", "He will not take your name. He takes a cask of water and gives one true thing: 'The black-sail wreck was not the first time they left you for dead.'", "Morality +2")


func _resolve_bottle(site_id: StringName, entry: Dictionary) -> void:
	if is_instance_valid(_bottle):
		_bottle.hide()
	GameState.story_state.set_flag(StringName("minor_hook_done_%s" % String(site_id)), true)
	GameState.story_state.set_flag(&"bottle_reef_chart_lead", true)
	var lead := "chart lead recorded"
	if world.coastal_director:
		world.coastal_director.sync_leads()
		var wreck = world.coastal_director.chest
		if is_instance_valid(wreck):
			lead = "Wreck  " + world.coastal_director.chart_course(world.player.global_position, wreck.global_position)
	GameState.gold += 12
	Events.gold_changed.emit(12)
	_show(String(entry.display_name), "A sealed bottle holds a scrap chart and a single line: 'East of Glass Sandbar, under the third rib.'", "+12G  •  " + lead)


func _show(title: String, body: String, hint: String) -> void:
	dialogue_open = true
	dialogue_panel.show_message(title, body, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	dialogue_open = false
	_active_site = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.continued.connect(_close)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
			_close()
			get_viewport().set_input_as_handled()
