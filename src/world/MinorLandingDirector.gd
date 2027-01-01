class_name MinorLandingDirector
extends Node

## Chests, wreck ribs, and hide camps on the six inner-ring islands.

const Catalog := preload("res://src/world/MinorLandingCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TIN := "res://Assets/models/props/cached_tin.tscn"
const WRECK := "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_01.tscn"
const FIRE := "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Campfire_01.tscn"
const INTERACT_RANGE := 4.5

var world: WorldGame
var markers: Dictionary = {}
var dialogue_panel: DialoguePanel
var dialogue_open := false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.continued.connect(func() -> void: _close())
	_spawn()


func try_interact() -> bool:
	if dialogue_open:
		return true
	var island_id := get_nearby_landing()
	if island_id == &"":
		return false
	_open(island_id)
	return true


func get_nearby_landing() -> StringName:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return &""
	var best := INTERACT_RANGE
	var found := &""
	for island_id in markers.keys():
		var node := markers[island_id] as Node3D
		if not is_instance_valid(node):
			continue
		var d := world.player.global_position.distance_to(node.global_position)
		if d < best:
			best = d
			found = StringName(island_id)
	return found


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var nearby := get_nearby_landing()
	for island_id in markers.keys():
		var node := markers[island_id] as Node3D
		if not is_instance_valid(node):
			continue
		var prompt := node.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = StringName(island_id) == nearby and not dialogue_open


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	if (event.keycode if event.keycode != 0 else event.physical_keycode) in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


func _spawn() -> void:
	if world == null:
		return
	for island_id in Catalog.island_ids():
		var island = world.islands.get(String(island_id)) as Island
		if island == null or island.definition == null or not island.definition.is_minor:
			continue
		var entry := Catalog.landing(island_id)
		var root := Node3D.new()
		root.name = "MinorLanding_%s" % String(island_id)
		world.add_child(root)
		root.global_position = Grounding.ground_island_offset(island, entry.get("offset", Vector3.ZERO) as Vector3, 0.4)
		var kind := StringName(entry.get("kind", &"cache"))
		var scene_path := TIN if kind == &"cache" else (WRECK if kind == &"wreck" else FIRE)
		if ResourceLoader.exists(scene_path):
			var packed := load(scene_path) as PackedScene
			if packed:
				var prop := packed.instantiate() as Node3D
				root.add_child(prop)
				_strip_collision(prop)
		var prompt := Label3D.new()
		prompt.name = "Prompt"
		prompt.add_to_group(&"far_label")
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.font_size = 18
		prompt.outline_size = 6
		prompt.position = Vector3(0.0, 2.0, 0.0)
		prompt.visible = false
		prompt.text = _prompt_text(kind)
		root.add_child(prompt)
		markers[String(island_id)] = root


func _prompt_text(kind: StringName) -> String:
	match kind:
		&"wreck":
			return "WRECK RIBS\n[E] DIVE"
		&"hide":
			return "HIDDEN SPIT\n[E] WAIT OUT THE HEAT"
		_:
			return "CACHED TIN\n[E] DIG"


func _open(island_id: StringName) -> void:
	var cycle: int = 0
	if is_instance_valid(world) and is_instance_valid(world.day_night):
		cycle = int(world.day_night.completed_cycles)
	var result: Dictionary = Catalog.loot(island_id, cycle)
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var title := String(island_id).replace("_", " ").capitalize()
	var island: Island = null
	if world:
		island = world.islands.get(String(island_id)) as Island
	if island and island.definition:
		title = island.definition.display_name
	if not bool(result.get("ok", false)):
		if result.get("reason") == "hold":
			var space := "one free space" if result.qty == 1 else "%d free spaces" % result.qty
			dialogue_panel.show_message(title.to_upper(), "You need %s in the hold. The cargo is still here." % space, "[Enter] Leave")
			return
		dialogue_panel.show_message(title.to_upper(), "Picked clean. The tide restocks with the next day.", "[Enter] Leave")
		return
	if StringName(result.get("kind", &"")) == &"hide":
		dialogue_panel.show_message(
			title.to_upper(),
			"Crown glass cannot see this spit. Heat falls while you wait.",
			"Heat -%d  •  [Enter] leave" % int(result.get("heat", 0)),
		)
		return
	var extra := ""
	if String(result.get("item", "")) != "":
		extra = "  •  %s x%d" % [ItemDatabase.get_item_name(String(result.item)), int(result.get("qty", 1))]
	dialogue_panel.show_message(
		title.to_upper(),
		"The landing pays. Come back after midnight and the cache will have grown a new layer.",
		"+%dG%s  •  [Enter] leave" % [int(result.get("gold", 0)), extra],
	)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(dialogue_panel):
		dialogue_panel.close_panel()


func _strip_collision(root: Node) -> void:
	if root is CollisionShape3D:
		(root as CollisionShape3D).disabled = true
	if root is CollisionObject3D:
		(root as CollisionObject3D).collision_layer = 0
		(root as CollisionObject3D).collision_mask = 0
	for child in root.get_children():
		_strip_collision(child)
