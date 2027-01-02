class_name InteriorDirector
extends Node

## Opens walkable Synty interiors, dresses them, and exposes stand points
## for residents (home / tavern / shop).

const Catalog := preload("res://src/world/InteriorCatalog.gd")
const StallCat := preload("res://src/economy/MarketStallCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const TavernRegular := preload("res://src/world/TavernRegular.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const BuildingFooting := preload("res://src/world/BuildingFooting.gd")
const PROMPT_RANGE := 4.5
const FRONT_DISTANCE := 1.2
const SERVICE_RANGE := 2.4
const DOORSTEPS := 2
## Deeper than a walker's radius, or the next rise stops him.
const DOORSTEP_TREAD := 0.5
## Runs under the next step, and reaches into the ground on a slope.
const DOORSTEP_SIZE := Vector3(0.55, 0.6, 1.4)

const WAY_HALF_WIDTH := 0.45
const FURNITURE_STEP := 0.2
const FURNITURE_RINGS := 9
const FURNITURE_INSET := 0.05
## The floor is looked for this far above and below the keeper's feet; a shop's
## deck lies a little over them.
const FLOOR_ABOVE := 0.5
const FLOOR_BELOW := 0.3
const FLOOR_UNEVEN := 0.1
const FOOT_CORNERS := [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]
const LANTERN_HOSTS := ["Table", "Barrel", "Crate"]
## A lantern this near the keeper would be inside him.
const LANTERN_CLEAR := 0.5
const FLOOR_LIFT := 0.15
const SIGHT_HEIGHT := 1.5

var world: WorldGame
var interiors: Array[Dictionary] = []
## Street-side spots before the houses whose doors are shut.
var house_fronts: Array[Dictionary] = []
var _rr: Dictionary = {}
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _active: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	Events.regional_day.connect(_show_new_prices, CONNECT_DEFERRED)
	_prepare_all()
	_seat_world_vendors()
	call_deferred("_spawn_keepers")


func get_anchor(island: Island, destination_type: StringName) -> Vector3:
	return _find_field(island, destination_type, "stand")


func get_door(island: Island, destination_type: StringName) -> Vector3:
	return _find_field(island, destination_type, "door")


func occupied_entry(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := SERVICE_RANGE
	for entry in interiors:
		var stand: Vector3 = entry.get("stand", Vector3.ZERO)
		var door: Vector3 = entry.get("door", stand)
		if player_pos.distance_to(door) <= player_pos.distance_to(stand):
			continue
		var d := player_pos.distance_to(stand)
		if d < best_d:
			best_d = d
			best = entry
	return best


func get_service_interior() -> Dictionary:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return {}
	return occupied_entry(world.player.global_position)


func try_interact() -> bool:
	if dialogue_open:
		return true
	var entry := get_service_interior()
	if entry.is_empty():
		return false
	var role := StringName(entry.get("role", &""))
	if role == &"shop":
		_open_shop(entry)
		return true
	if role == &"tavern":
		_open_tavern(entry)
		return true
	return false


func seat_npc(npc: Node3D, island: Island, destination_type: StringName) -> bool:
	if not is_instance_valid(npc) or island == null:
		return false
	var picked := pick_interior(island, destination_type, true)
	if picked.is_empty():
		return false
	var stand: Vector3 = picked.get("stand", Vector3.ZERO)
	var door: Vector3 = picked.get("door", stand)
	npc.global_position = stand
	var toward := door - stand
	toward.y = 0.0
	if toward.length() > 0.15:
		npc.look_at(stand + toward, Vector3.UP)
	picked["seated"] = true
	return true


## free_only skips stands already seated, so seating never stacks two NPCs.
func pick_interior(island: Island, destination_type: StringName, free_only: bool = false) -> Dictionary:
	var wanted := _role_for_destination(destination_type)
	if wanted == &"":
		return {}
	var island_id := StringName("")
	if island and island.definition:
		island_id = StringName(island.definition.island_id)
	var matches: Array[Dictionary] = []
	for entry in interiors:
		if StringName(entry.get("island_id", &"")) != island_id:
			continue
		if StringName(entry.get("role", &"")) != wanted:
			continue
		if bool(entry.get("hub", false)):
			continue
		if free_only and bool(entry.get("seated", false)):
			continue
		matches.append(entry)
	if matches.is_empty():
		return {}
	var key := "%s|%s" % [String(island_id), String(wanted)]
	var idx := int(_rr.get(key, 0)) % matches.size()
	_rr[key] = idx + 1
	return matches[idx]


func has_interiors_on(island_id: StringName) -> bool:
	for entry in interiors:
		if StringName(entry.get("island_id", &"")) == island_id:
			return true
	return false


func interior_count() -> int:
	return interiors.size()


func _process(_delta: float) -> void:
	if dialogue_open and StringName(_active.get("mode", &"")) == &"shop":
		_show_moved_prices()
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	if dialogue_open and _active.has("stand"):
		var stand: Vector3 = _active["stand"]
		if _active.get("drinking", false) and not world.player.animation_controller.drinking():
			_close()
			return
		if world.player.global_position.distance_to(stand) > SERVICE_RANGE:
			_close()
			return
	var occupied := get_service_interior()
	var nearby := _nearby_interior()
	for entry in interiors:
		var prompt := entry.get("prompt") as Label3D
		if prompt == null:
			continue
		var role := StringName(entry.get("role", &""))
		if entry == occupied and role in [&"shop", &"tavern"]:
			prompt.text = "%s\n%s" % [_label_for(role), _service_hint(role)]
			prompt.visible = not dialogue_open and not bool(entry.get("vendor", false)) and not world.is_key_taken_before(self)
		elif entry == nearby:
			prompt.text = "%s\nWALK IN" % _label_for(role)
			prompt.visible = not dialogue_open
		else:
			prompt.visible = false


func _prepare_all() -> void:
	if world == null or not interiors.is_empty():
		return
	for island_value in world.islands.values():
		var island := island_value as Island
		if island == null:
			continue
		var settlement := island.get_node_or_null("Content/PortSettlement")
		if settlement == null:
			continue
		for child in settlement.get_children():
			var building := child as Node3D
			if building == null:
				continue
			_prepare_building(building, island)
	var tavern := world.get_node_or_null("TortugaTavern") as Node3D
	if tavern:
		var tortuga := world.islands.get("tortuga") as Island
		if tortuga:
			_prepare_building(tavern, tortuga)
			if not interiors.is_empty() and interiors.back().get("building") == tavern:
				interiors.back()["hub"] = true


func _prepare_building(building: Node3D, island: Island) -> void:
	var role := Catalog.role_for_node(building)
	if role == &"":
		return
	if building.get_node_or_null("InteriorDressing") != null:
		return
	# Its walls stay as solid as they look, walk-in or not.
	Catalog.make_walkable(building)
	if not Catalog.DOOR_XZ_BY_SCENE.has(Catalog.scene_key(building)):
		_add_house_front(building, island)
		return
	building.set_meta("interior_role", role)
	_dress_furniture(building, role)
	_add_doorsteps(building, island)
	var stand_local := Catalog.stand_local(building)
	var door_local := Catalog.door_local(building)
	var stand := building.to_global(stand_local)
	var door := building.to_global(door_local)
	var prompt := Label3D.new()
	prompt.name = "InteriorPrompt"
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 18
	prompt.outline_size = 6
	prompt.modulate = Color(1.0, 0.92, 0.7)
	prompt.position = door_local + Vector3(0.0, 2.1, 0.0)
	prompt.text = "%s\nWALK IN" % _label_for(role)
	prompt.visible = false
	building.add_child(prompt)
	interiors.append({
		"building": building,
		"role": role,
		"island_id": StringName(island.definition.island_id) if island.definition else &"",
		"stand": stand,
		"door": door,
		"prompt": prompt,
	})


## Timber steps up to a deck too high to walk onto.
func _add_doorsteps(building: Node3D, island: Island) -> void:
	var scene := Catalog.scene_key(building)
	if not Catalog.DOORSTEP_BY_SCENE.has(scene):
		return
	var edge: Vector3 = Catalog.DOORSTEP_BY_SCENE[scene]
	var foot := building.to_global(edge + Vector3.LEFT * DOORSTEP_TREAD * DOORSTEPS)
	var ground := building.to_local(Grounding.ground_world(island, foot, 0.0)).y
	var mesh := BoxMesh.new()
	mesh.size = DOORSTEP_SIZE
	mesh.material = StandardMaterial3D.new()
	(mesh.material as StandardMaterial3D).albedo_color = BuildingFooting.TIMBER
	for tread in range(1, DOORSTEPS + 1):
		var step := MeshInstance3D.new()
		step.name = "Doorstep%d" % tread
		step.mesh = mesh
		building.add_child(step)
		var top := lerpf(edge.y, ground, float(tread) / (DOORSTEPS + 1))
		step.position = Vector3(edge.x - DOORSTEP_TREAD * tread + DOORSTEP_SIZE.x * 0.5, top - DOORSTEP_SIZE.y * 0.5, edge.z)
		step.create_trimesh_collision()


func _add_house_front(building: Node3D, island: Island) -> void:
	house_fronts.append({
		"island_id": StringName(island.definition.island_id) if island.definition else &"",
		"pos": building.to_global(Catalog.front_local(building, FRONT_DISTANCE)),
	})


## The next house front on the island in turn, or zero if it has no houses.
func house_front(island: Island) -> Vector3:
	if island == null or island.definition == null:
		return Vector3.ZERO
	var island_id := StringName(island.definition.island_id)
	var matches := house_fronts.filter(func(front: Dictionary) -> bool: return front.island_id == island_id)
	if matches.is_empty():
		return Vector3.ZERO
	var key := "%s|front" % island_id
	var index := int(_rr.get(key, 0)) % matches.size()
	_rr[key] = index + 1
	return matches[index].pos


func _dress_furniture(building: Node3D, role: StringName) -> void:
	# The floor the keeper stands on: the bar has a raised deck.
	var floor_y := Catalog.stand_local(building).y
	var hung := Node3D.new()
	hung.name = "InteriorDressing"
	building.add_child(hung)
	for spec in Catalog.furniture_for(role):
		var path := String(spec.get("scene", ""))
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var prop := packed.instantiate() as Node3D
		if prop == null:
			continue
		hung.add_child(prop)
		var local: Vector3 = spec.get("local", Vector3.ZERO)
		local = Catalog.clamp_furniture_local(building, local)
		local.y = floor_y + maxf(local.y, 0.0)
		prop.position = local
		prop.rotation_degrees.y = float(spec.get("yaw", 0.0))
		if Catalog.is_solid_furniture(path):
			_make_solid(prop)
		else:
			_strip_prop_collision(prop)
	var lamp := OmniLight3D.new()
	lamp.name = "InteriorLamp"
	lamp.light_energy = 1.35
	lamp.light_color = Color(1.0, 0.86, 0.62)
	lamp.omni_range = 6.5
	lamp.position = Vector3(0.0, 2.15, 0.0)
	hung.add_child(lamp)


func _make_solid(root: Node) -> void:
	if root is CollisionObject3D:
		(root as CollisionObject3D).collision_layer = 1
		(root as CollisionObject3D).collision_mask = 0
	for child in root.get_children():
		_make_solid(child)


## Gives every piece of furniture room, clear of walls, of the other pieces and
## of the way from the door to the keeper. A piece with no room is taken away.
func fit_furniture(solids) -> void:
	for entry in interiors:
		var building := entry.get("building") as Node3D
		if not is_instance_valid(building) or not building.has_node("InteriorDressing"):
			continue
		var served := StringName(entry.get("role", &"")) in [&"shop", &"tavern"]
		var way_from: Vector3 = entry.door if served else entry.stand
		var lanterns: Array[Node3D] = []
		var hosts: Array[Node3D] = []
		for prop in building.get_node("InteriorDressing").get_children():
			var path := String(prop.scene_file_path)
			if prop is OmniLight3D:
				continue
			if path.contains("Lantern"):
				lanterns.append(prop as Node3D)
			elif _find_room(solids, prop as Node3D, way_from, entry.stand):
				solids.add_tree(prop)
				if LANTERN_HOSTS.any(func(token: String) -> bool: return path.get_file().contains(token)):
					hosts.append(prop as Node3D)
			else:
				_discard(prop)
		for lantern in lanterns:
			if _set_down(solids, lantern, hosts, entry.stand):
				solids.add_tree(lantern)
			else:
				_discard(lantern)
		if entry.role == &"tavern" and is_instance_valid(world):
			TavernRegular.furnish(entry, world.player)


func _discard(prop: Node) -> void:
	prop.get_parent().remove_child(prop)
	prop.queue_free()


## Stands `lantern` on the table or barrel farthest from the keeper that has
## room on top; false if none has.
func _set_down(solids, lantern: Node3D, hosts: Array[Node3D], stand: Vector3) -> bool:
	var away := func(node: Node3D) -> float:
		var at := Grounding._global_aabb(node).get_center()
		return Vector2(at.x - stand.x, at.z - stand.z).length()
	hosts.sort_custom(func(a: Node3D, b: Node3D) -> bool: return away.call(a) > away.call(b))
	for host in hosts:
		if away.call(host) < LANTERN_CLEAR:
			return false
		var top := _top_at_middle(host as MeshInstance3D)
		if top == Vector3.INF:
			continue
		var box := Grounding._global_aabb(lantern)
		lantern.global_position += top - Vector3(box.get_center().x, box.position.y, box.get_center().z)
		lantern.position.y += FLOOR_LIFT
		var blocked: bool = solids.node_blocked(lantern, FURNITURE_INSET)
		lantern.position.y -= FLOOR_LIFT
		if not blocked:
			return true
	return false


## The highest point of the mesh over the middle of its box; INF if it has none there.
func _top_at_middle(host: MeshInstance3D) -> Vector3:
	var box := Grounding._global_aabb(host)
	var above := Vector3(box.get_center().x, box.end.y + 1.0, box.get_center().z)
	var faces := host.mesh.get_faces()
	var top := Vector3.INF
	for first in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(above, Vector3.DOWN,
				host.global_transform * faces[first], host.global_transform * faces[first + 1],
				host.global_transform * faces[first + 2])
		if hit != null and (top == Vector3.INF or (hit as Vector3).y > top.y):
			top = hit
	return top


## Shifts `prop` to the nearest clear place; false if there is none.
func _find_room(solids, prop: Node3D, way_from: Vector3, stand: Vector3) -> bool:
	var origin := prop.global_position
	if _has_room(solids, prop, way_from, stand):
		return true
	for ring in range(1, FURNITURE_RINGS + 1):
		for spot in range(8):
			var angle := TAU * float(spot) / 8.0
			prop.global_position = origin + Vector3(cos(angle), 0.0, sin(angle)) * FURNITURE_STEP * ring
			# Never through a wall: the new place must be in sight of the keeper.
			var height := Vector3.UP * SIGHT_HEIGHT
			var seen: bool = solids.sees(stand + height, Vector3(prop.global_position.x, stand.y, prop.global_position.z) + height)
			if seen and _has_room(solids, prop, way_from, stand):
				return true
	prop.global_position = origin
	return false


func _has_room(solids, prop: Node3D, way_from: Vector3, stand: Vector3) -> bool:
	var box := Grounding._global_aabb(prop)
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(WAY_HALF_WIDTH)
	var from := Vector2(way_from.x, way_from.z)
	var to := Vector2(stand.x, stand.z)
	var steps := int(from.distance_to(to) / FURNITURE_STEP) + 1
	for step in range(steps + 1):
		if area.has_point(from.lerp(to, float(step) / float(steps))):
			return false
	var floor_y := _floor_under(prop, stand.y)
	if is_nan(floor_y):
		return false
	prop.global_position.y = floor_y
	# Lifted for the test, so the floor it rests on does not count.
	prop.position.y += FLOOR_LIFT
	var blocked: bool = solids.node_blocked(prop, FURNITURE_INSET)
	prop.position.y -= FLOOR_LIFT
	return not blocked


## The height of the building's own floor under all four corners of the foot;
## NAN where one of them is past the deck or the floor there is uneven.
func _floor_under(prop: Node3D, stand_y: float) -> float:
	var dressing := prop.get_parent()
	var loose: Array[RID] = []
	for body in dressing.find_children("*", "CollisionObject3D", true, false):
		loose.append((body as CollisionObject3D).get_rid())
	var space := prop.get_world_3d().direct_space_state
	var box := Grounding._global_aabb(prop)
	var low := INF
	var high := -INF
	for corner: Vector2 in FOOT_CORNERS:
		var at := Vector3(box.position.x + box.size.x * corner.x, stand_y, box.position.z + box.size.z * corner.y)
		var ray := PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * FLOOR_ABOVE, at + Vector3.DOWN * FLOOR_BELOW, 1)
		ray.exclude = loose
		ray.hit_back_faces = true
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or not dressing.get_parent().is_ancestor_of(hit.collider):
			return NAN
		low = minf(low, hit.position.y)
		high = maxf(high, hit.position.y)
	return high if high - low <= FLOOR_UNEVEN else NAN


func _strip_prop_collision(root: Node) -> void:
	if root is CollisionShape3D:
		(root as CollisionShape3D).disabled = true
	if root is CollisionObject3D:
		(root as CollisionObject3D).collision_layer = 0
		(root as CollisionObject3D).collision_mask = 0
	for child in root.get_children():
		_strip_prop_collision(child)


func _nearby_interior() -> Dictionary:
	var best: Dictionary = {}
	var best_d := PROMPT_RANGE
	var player_pos := world.player.global_position
	for entry in interiors:
		var building := entry.get("building") as Node3D
		if not is_instance_valid(building):
			continue
		var stand: Vector3 = entry.get("stand", building.global_position)
		if player_pos.distance_to(stand) < 1.4:
			continue
		var door: Vector3 = entry.get("door", stand)
		var d := player_pos.distance_to(door)
		if d < best_d:
			best_d = d
			best = entry
	return best


func _find_field(island: Island, destination_type: StringName, field: String) -> Vector3:
	var wanted := _role_for_destination(destination_type)
	if wanted == &"":
		return Vector3.ZERO
	var island_id := StringName("")
	if island and island.definition:
		island_id = StringName(island.definition.island_id)
	for entry in interiors:
		if StringName(entry.get("island_id", &"")) != island_id:
			continue
		if StringName(entry.get("role", &"")) != wanted:
			continue
		return entry.get(field, Vector3.ZERO)
	return Vector3.ZERO


func _role_for_destination(destination_type: StringName) -> StringName:
	match destination_type:
		&"tavern":
			return &"tavern"
		&"market", &"work":
			return &"shop"
		_:
			return &""


func _label_for(role: StringName) -> String:
	return "TAVERN" if role == &"tavern" else "SHOP"


func _service_hint(role: StringName) -> String:
	if role == &"tavern":
		return "[E] DRINK  %dG" % Catalog.tavern_drink_price()
	return "[E] BUY / SELL"


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		if StringName(_active.get("mode", &"")) != &"shop":
			return
		var goods: Array = _active.get("goods", [])
		if index == goods.size():
			_sell()
		elif index >= 0 and index < goods.size():
			_buy(String(goods[index]))
	)
	dialogue_panel.continued.connect(func() -> void:
		_close()
	)


func _open_shop(entry: Dictionary) -> void:
	var island_id := StringName(entry.get("island_id", &""))
	var goods: Array[String] = Catalog.counter_goods(island_id)
	_active = {"mode": &"shop", "island_id": island_id, "goods": goods, "stand": entry.get("stand", Vector3.ZERO)}
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_shop("Coin on the counter. Goods on the table.")


## The stocks move overnight, and the prices with them.
func _show_new_prices() -> void:
	if dialogue_open and StringName(_active.get("mode", &"")) == &"shop":
		_refresh_shop("A new day. New prices on the counter.")


## As at the stalls: he sees a price that has moved before he pays it.
func _show_moved_prices() -> bool:
	if _active.get("board") == _board():
		return false
	_refresh_shop("New prices on the counter.")
	return true


func _board() -> PackedStringArray:
	var goods: Array = _active.get("goods", [])
	var island_id := StringName(_active.get("island_id", &""))
	var lines: PackedStringArray = []
	for i in goods.size():
		var item_id := String(goods[i])
		var price := StallCat.list_price(item_id, island_id)
		var tag := "  ·  CONTRABAND" if StallCat.is_illegal(item_id) else ""
		lines.append("%d  %s  %dG%s" % [i + 1, ItemDatabase.get_item_name(item_id), price, tag])
	return lines


func _refresh_shop(status: String) -> void:
	var goods: Array = _active.get("goods", [])
	var board := _board()
	_active["board"] = board
	var choices: Array[String] = []
	for i in goods.size():
		choices.append("%d  %s" % [i + 1, ItemDatabase.get_item_name(String(goods[i])).to_upper()])
	choices.append("4  SELL FROM THE HOLD")
	dialogue_panel.present(VoyageDialogue.render(&"interior_refresh_shop", {"body": "\n".join(board) + "\n\n" + status, "choices": choices}), "Treasury %dG  •  %s  •  Esc leave" % [GameState.gold, ShipStats.hold_label()])


func _buy(item_id: String) -> void:
	if _show_moved_prices():
		return
	var island_id := StringName(_active.get("island_id", &""))
	var result: Dictionary = StallCat.buy(item_id, island_id)
	if bool(result.get("ok", false)):
		_refresh_shop("Sold. %s for %dG." % [ItemDatabase.get_item_name(item_id), int(result.price)])
	elif String(result.get("reason", "")) == "gold":
		_refresh_shop("Not enough coin.")
	elif String(result.get("reason", "")) == "hold":
		_refresh_shop(ShipStats.HOLD_FULL)
	elif String(result.get("reason", "")) == "stock":
		_refresh_shop("Sold out. Try after the next delivery or after midnight.")
	else:
		_refresh_shop("The keeper shakes their head.")


func _sell() -> void:
	var result: Dictionary = StallCat.sell_one_trade_good(StringName(_active.get("island_id", &"")))
	if bool(result.get("ok", false)):
		_refresh_shop("Taken. +%dG for %s." % [int(result.gold), ItemDatabase.get_item_name(String(result.item))])
	else:
		_refresh_shop("Nothing they will buy.")


func _open_tavern(entry: Dictionary) -> void:
	var result: Dictionary = Catalog.sip_rum()
	dialogue_open = true
	_active = {"mode": &"tavern", "stand": entry.get("stand", Vector3.ZERO)}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if bool(result.get("ok", false)):
		if is_instance_valid(world) and is_instance_valid(world.player) and world.player.has_method("heal"):
			var before: int = world.player.stats.current_hp
			world.player.heal(int(result.get("heal", 15)))
			result["restored"] = world.player.stats.current_hp - before
			var stool := entry.get("stool") as Node3D
			var seated := is_instance_valid(stool) and stool.global_position.distance_to(world.player.global_position) <= 2.0
			var seat := TavernRegular.place(stool, entry.building) if seated else Transform3D.IDENTITY
			world.player.animation_controller.take_drink(seat, seated)
			_active["drinking"] = world.player.animation_controller.drinking()
		var restored := int(result.get("restored", 0))
		var benefit := "+%d health" % restored if restored > 0 else "Already at full health"
		dialogue_panel.present(VoyageDialogue.line(&"interior_tavern"), "%s  •  −%dG  •  [Enter] leave" % [benefit, int(result.price)])
	else:
		dialogue_panel.present(VoyageDialogue.line(&"interior_tavern_2"), "[Enter] leave")


func _close() -> void:
	if _active.get("drinking", false) and is_instance_valid(world) and is_instance_valid(world.player):
		world.player.animation_controller.finish_drink()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_open = false
	_active = {}
	if is_instance_valid(dialogue_panel):
		dialogue_panel.close_panel()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE or (StringName(_active.get("mode", &"")) == &"tavern" and key in [KEY_ENTER, KEY_SPACE]):
		_close()
		get_viewport().set_input_as_handled()
		return
	if StringName(_active.get("mode", &"")) != &"shop":
		return
	if key == KEY_4:
		_sell()
		get_viewport().set_input_as_handled()
		return
	var index := int(key) - int(KEY_1)
	var goods: Array = _active.get("goods", [])
	if index >= 0 and index < goods.size():
		_buy(String(goods[index]))
		get_viewport().set_input_as_handled()


func _seat_world_vendors() -> void:
	if world == null:
		return
	var port := world.islands.get("port_royal") as Island
	var tortuga := world.islands.get("tortuga") as Island
	if world.sandbox_toys_director and tortuga:
		seat_npc(world.sandbox_toys_director.get("tavern_host") as Node3D, tortuga, &"tavern")
	if world.armoury_director:
		if port:
			seat_npc(world.armoury_director.get("legal_vendor") as Node3D, port, &"market")
		if tortuga:
			# No home fallback: a closed hut hides him. Without a free counter he
			# keeps the armoury's authored market corner.
			if not seat_npc(world.armoury_director.get("black_market_vendor") as Node3D, tortuga, &"market"):
				seat_npc(world.armoury_director.get("black_market_vendor") as Node3D, tortuga, &"tavern")
		_nudge_armoury_display(world.armoury_director.get("legal_vendor") as Node3D, world.armoury_director.get("legal_display") as Node3D, port)
		_nudge_armoury_display(world.armoury_director.get("black_market_vendor") as Node3D, world.armoury_director.get("black_market_display") as Node3D, tortuga)


## The vendor stands on a shop floor; the table ends up outside, so it takes the ground height.
func _nudge_armoury_display(vendor: Node3D, display: Node3D, island: Island) -> void:
	if not is_instance_valid(vendor) or not is_instance_valid(display) or island == null:
		return
	display.global_position = Grounding.ground_world(island, vendor.global_position + Vector3(1.1, 0.0, 0.35))


func _spawn_keepers() -> void:
	if world == null:
		return
	for entry in interiors:
		var role := StringName(entry.get("role", &""))
		if role != &"shop" and role != &"tavern":
			continue
		if bool(entry.get("hub", false)):
			continue
		if bool(entry.get("seated", false)):
			# A vendor of another trade answers E here and shows a sign of their own.
			entry["vendor"] = true
			continue
		var stand: Vector3 = entry.get("stand", Vector3.ZERO)
		if _npc_near(stand, 2.4):
			entry["seated"] = true
			continue
		var island_id := String(entry.get("island_id", ""))
		var character := "Character_Female_Wench_01" if role == &"shop" else "Character_Pirate_Seaman_01"
		var prompt := "KEEPER\n[E] %s" % ("BUY" if role == &"shop" else "DRINK")
		var npc := CharacterFactory.spawn(
			world,
			"InteriorKeeper_%s_%d" % [island_id, interiors.find(entry)],
			character,
			stand,
			prompt,
		)
		if npc:
			StoryCharacterFactory.wear_look(npc, character, hash(String(npc.name)))
			var door: Vector3 = entry.get("door", stand)
			var toward := door - stand
			toward.y = 0.0
			if toward.length() > 0.15:
				npc.look_at(stand + toward, Vector3.UP)
			entry["seated"] = true


func _npc_near(stand: Vector3, radius: float) -> bool:
	if world == null:
		return false
	for child in world.get_children():
		if child is StoryNPC and (child as Node3D).global_position.distance_to(stand) < radius:
			return true
	return false
