class_name PortRoyalShipyard
extends Node3D

const Catalog := preload("res://src/ship/ShipyardCatalog.gd")
const SHOP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Shop_01.tscn")
const CRANE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crane_01.tscn")
const CRATE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_01.tscn")
const BARREL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Barrel_02.tscn")

var world: Node
var campaign_director: Node
var prompt: Label3D
var shop_page: int = 0
const SHOP_PAGE_SIZE := 5
## What Rooke charges, as a share of the list price, once her racks are restocked.
const SUPPLY_DISCOUNT := 0.9
const PLANK_SIZE := Vector3(0.44, 0.14, 2.96)
const PLANK_SPACING := 0.5
const PLANKS_ACROSS := 23
## Short boards end to end follow the beach; one long board would cut into it.
const PLANK_ROWS := 3
const PLANK_ROW_LENGTH := 3.0
## How far a plank's top stands above the sand: an edge shows, the rest sits in it.
const PLANK_LIFT := 0.08
## The planks climb the beach under the workshop, so its floor stands above the highest.
const SHOP_LIFT := 0.15
## The yard's distance inland of the shore line, clear of the town's houses.
const YARD_INLAND := 9.0
const Footing := preload("res://src/world/BuildingFooting.gd")


func setup(owner_world: Node, director: Node) -> void:
	world = owner_world
	campaign_director = director
	# After everyone who may light Mara's prompt.
	process_priority = 1
	_build_physical_yard()
	var start_island: Node3D = world.islands.get(world.starting_island) as Node3D
	var shore_x: float = start_island.definition.island_size * 0.42
	var local_position := Vector3(shore_x - YARD_INLAND, 1.0, 4.0)
	var terrain: TerrainGenerator = start_island.builder.terrain_generator if start_island.builder else null
	if terrain:
		local_position.y = Grounding.mesh_height(terrain, local_position.x, local_position.z) + 0.1
		_conform_planks(func(x: float, z: float) -> float: return Grounding.mesh_height(terrain, x, z), local_position)
	position = start_island.position + local_position
	if terrain:
		_ground_pieces(terrain, local_position, start_island.position)


func has_physical_shipyard() -> bool:
	return get_node_or_null("YardVisuals") != null and get_node("YardVisuals").get_child_count() >= 4


func can_interact() -> bool:
	return world != null and is_instance_valid(world.player) and world.player.global_position.distance_to(global_position) <= 8.0


func try_interact() -> bool:
	if not can_interact() or campaign_director == null:
		return false
	return campaign_director.interact_with_shipwright()


func purchase_module(module_id: StringName) -> int:
	if not GameState.campaign_state.shipyard_unlocked or not is_active_ship_registered():
		return -1
	if world.player_ship.has_module(module_id) or not world.player_ship.can_install_module(module_id) and _get_installed_in_slot(world.player_ship.get_module_slot(module_id)) == &"":
		return -1
	var price := get_module_price(module_id)
	if price < 0 or GameState.gold < price:
		return -1
	var active_ship_id: StringName = world.get_active_fleet_ship_id()
	var replaced_id := _get_installed_in_slot(world.player_ship.get_module_slot(module_id))
	if replaced_id != &"":
		if not world.player_ship.replace_module(replaced_id, module_id):
			return -1
		GameState.campaign_state.replace_fleet_ship_module(active_ship_id, replaced_id, module_id)
	else:
		if not world.player_ship.install_module(module_id):
			return -1
		GameState.campaign_state.install_fleet_ship_module(active_ship_id, module_id)
	if active_ship_id == &"starter_sloop" and module_id not in GameState.campaign_state.installed_ship_modules:
		GameState.campaign_state.installed_ship_modules.append(module_id)
	GameState.gold -= price
	GameState.sync_campaign_views()
	Events.gold_changed.emit(-price)
	Events.ship_upgraded.emit(String(module_id))
	return price


func get_shop_text() -> String:
	var merchant_rep := GameState.campaign_state.get_reputation(&"merchants")
	var stock := get_current_shop_stock()
	var page_count := get_shop_page_count()
	var lines: Array[String] = [
		"GOLD: %d  •  MERCHANT COMPACT: %+d  •  %s HULL" % [GameState.gold, merchant_rep, String(world.player_ship.get_hull_class()).to_upper()],
		"Mass %.0f  •  Speed %.1f  •  Turn %.1f  •  Hull %d  •  Guns %d" % [world.player_ship.mass, world.player_ship.sail_speed, world.player_ship.turn_speed, world.player_ship.stats.max_hp, world.player_ship.stats.cannon_count],
	]
	if has_supply_discount():
		lines.append("Rooke's restocked yard: %d%% off parts and repairs." % roundi((1.0 - SUPPLY_DISCOUNT) * 100.0))
	for index in stock.size():
		var module_id := stock[index]
		var slot := StringName(Catalog.get_module(module_id).get("slot", &""))
		var installed_id := _get_installed_in_slot(slot)
		var state := "  [INSTALLED]" if installed_id == module_id else "  [REPLACES %s]" % Catalog.get_display_name(installed_id).to_upper() if installed_id != &"" else ""
		lines.append("[%d] %s — %dg  •  %s%s" % [index + 1, Catalog.get_display_name(module_id), get_module_price(module_id), Catalog.get_description(module_id), state])
	var page := "Construction page %d/%d" % [shop_page + 1, page_count]
	# A pad has no such keys: it has the buttons below.
	lines.append(page if InputBindings.using_pad else "[Left/Right] %s  •  [F] Fleet Anchorage  •  [Esc] Close" % page)
	return "\n".join(lines)


func has_supply_discount() -> bool:
	return bool(GameState.story_state.get_flag(&"rooke_supply_discount", false))


## The price shown and charged; -1 for a module the yard does not sell.
func get_module_price(module_id: StringName) -> int:
	return _discounted(Catalog.get_price(module_id, GameState.campaign_state.get_reputation(&"merchants")))


func _discounted(cost: int) -> int:
	return roundi(cost * SUPPLY_DISCOUNT) if cost > 0 and has_supply_discount() else cost


func get_shop_page_count() -> int:
	var count := Catalog.get_modules_for_hull(world.player_ship.get_hull_class()).size()
	return maxi(ceili(float(count) / float(SHOP_PAGE_SIZE)), 1)


func get_current_shop_stock() -> Array[StringName]:
	var all_modules := Catalog.get_modules_for_hull(world.player_ship.get_hull_class())
	shop_page = clampi(shop_page, 0, get_shop_page_count() - 1)
	var result: Array[StringName] = []
	for index in range(shop_page * SHOP_PAGE_SIZE, mini((shop_page + 1) * SHOP_PAGE_SIZE, all_modules.size())):
		result.append(all_modules[index])
	return result


func change_shop_page(direction: int) -> void:
	shop_page = posmod(shop_page + direction, get_shop_page_count())


func purchase_shop_slot(slot_index: int) -> int:
	var stock := get_current_shop_stock()
	if slot_index < 0 or slot_index >= stock.size():
		return -1
	return purchase_module(stock[slot_index])


func _get_installed_in_slot(slot: StringName) -> StringName:
	if slot == &"" or not is_instance_valid(world.player_ship):
		return &""
	for module_id in world.player_ship.installed_modules:
		if world.player_ship.get_module_slot(module_id) == slot:
			return module_id
	return &""


func get_fleet_text() -> String:
	var lines: Array[String] = ["Owned vessels remain yours when another ship is active."]
	var ids := GameState.campaign_state.get_owned_fleet_ship_ids()
	for index in range(ids.size()):
		var ship_id := ids[index]
		var label := "Starter Sloop"
		if ship_id != &"starter_sloop":
			var definition := preload("res://src/ship/LegendaryShipCatalog.gd").get_ship(ship_id)
			label = "%s — %s" % [definition.ship_name, definition.captain_name]
		var record := GameState.campaign_state.get_fleet_ship_record(ship_id)
		var custom_name := String(record.get("custom_name", ""))
		if not custom_name.is_empty():
			label = "%s (%s)" % [custom_name, label]
		var active: bool = GameState.campaign_state.active_prize_ship == ship_id or (ship_id == &"starter_sloop" and GameState.campaign_state.active_prize_ship == &"")
		var condition := int(record.get("current_hp", -1))
		active = active and is_active_ship_registered()
		var away: bool = world and world.pirate_haven_director and world.pirate_haven_director.is_ship_away(ship_id)
		if away:
			label += "  [OUT]"
		if world:
			condition = world.fleet_hull(ship_id, condition)
		lines.append("[%d] %s%s  •  Hull %s  •  Modules %d" % [index + 1, label, "  [ACTIVE]" if active else "", "uninspected" if condition < 0 else str(condition), GameState.campaign_state.get_fleet_ship_modules(ship_id).size()])
	if is_active_ship_registered():
		lines.append(get_repair_line())
	if not InputBindings.using_pad:
		lines.append("[R] Repair active ship   •   [N] Rename active ship   •   [B] Upgrades   •   [Esc] Close")
	return "\n".join(lines)


## Work on an unregistered prize would be charged to, and saved on, another ship.
func is_active_ship_registered() -> bool:
	return world != null and is_instance_valid(world.player_ship) and world.player_ship != world.commandeered_prize


func get_repair_line() -> String:
	var cost := _get_repair_cost()
	return "Repairing her hull costs %dg." % cost if cost > 0 else "Her hull is sound."


func _get_repair_cost() -> int:
	return _discounted(calculate_repair_cost(world.player_ship.stats.max_hp - world.player_ship.stats.current_hp, bool(GameState.story_state.get_flag(&"quince_repair_discount", false))))


func repair_active_ship() -> int:
	if not is_active_ship_registered():
		return -1
	var missing_hp: int = world.player_ship.stats.max_hp - world.player_ship.stats.current_hp
	var cost := _get_repair_cost()
	if GameState.gold < cost:
		return -1
	GameState.gold -= cost
	world.player_ship.full_repair()
	Events.ship_repaired.emit(missing_hp)
	GameState.campaign_state.set_fleet_ship_condition(world.get_active_fleet_ship_id(), world.player_ship.stats.current_hp)
	Events.gold_changed.emit(-cost)
	return cost


static func calculate_repair_cost(missing_hp: int, has_quince_favor: bool) -> int:
	var base_cost := maxi(missing_hp, 0) * 2
	return ceili(float(base_cost) * (0.75 if has_quince_favor else 1.0))


func rename_active_ship(custom_name: String) -> bool:
	if not is_active_ship_registered():
		return false
	return GameState.campaign_state.rename_fleet_ship(world.get_active_fleet_ship_id(), custom_name)


func select_fleet_slot(slot_index: int) -> bool:
	var ids := GameState.campaign_state.get_owned_fleet_ship_ids()
	if slot_index < 0 or slot_index >= ids.size() or world == null:
		return false
	return world.switch_active_fleet_ship(ids[slot_index])


## The beach slopes, so one shared height buried the inland planks. Each plank
## rests on the sand under its own ends; yard_origin is the yard's island-local
## position, and height_at(x, z) the sand height in the same space.
func _conform_planks(height_at: Callable, yard_origin: Vector3) -> void:
	for plank: MeshInstance3D in get_node("YardVisuals").find_children("WorkPlank*", "MeshInstance3D", false, false):
		var size := (plank.mesh as BoxMesh).size
		var x := yard_origin.x + plank.position.x
		var z := yard_origin.z + plank.position.z
		var near_end := float(height_at.call(x, z - size.z * 0.5))
		var far_end := float(height_at.call(x, z + size.z * 0.5))
		var tilt := asin(clampf((near_end - far_end) / size.z, -1.0, 1.0))
		plank.rotation.x = tilt
		var middle := (near_end + far_end) * 0.5
		plank.position.y = middle - yard_origin.y + PLANK_LIFT - size.y * 0.5 * cos(tilt)


## Every piece stands on the sand under it, not on the height of the yard's middle.
func _ground_pieces(terrain: TerrainGenerator, yard_origin: Vector3, island_origin: Vector3) -> void:
	for piece in get_node("YardVisuals").get_children():
		if not piece is Node3D or piece is Label3D or String(piece.name).begins_with("WorkPlank"):
			continue
		var x: float = yard_origin.x + piece.position.x
		var z: float = yard_origin.z + piece.position.z
		piece.position.y = Grounding.mesh_height(terrain, x, z) - yard_origin.y + PLANK_LIFT
	var shop := get_node("YardVisuals/RookesWorkshop") as Node3D
	shop.position.y += SHOP_LIFT
	Footing.settle(shop, func(at: Vector3) -> float:
		return island_origin.y + Grounding.mesh_height(terrain, at.x - island_origin.x, at.z - island_origin.z), false)


func _process(_delta: float) -> void:
	if prompt:
		prompt.visible = can_interact() and not WorldMapUI.someone_talks(world.player)
		var mara = world.story_director.mara if world.get("story_director") else null
		if prompt.visible and is_instance_valid(mara) and mara.prompt.visible:
			var memories = world.get("memory_quest_director")
			prompt.visible = is_instance_valid(memories) and memories.mara_has_business() and campaign_director.rooke_is_nearer_than_mara()
			mara.set_interaction_available(not prompt.visible)


func _build_physical_yard() -> void:
	var visuals := Node3D.new()
	visuals.name = "YardVisuals"
	add_child(visuals)
	# Alternating tones and a gap between boards, so the floor reads as planks.
	var woods: Array[StandardMaterial3D] = []
	for tone in [Color(0.34, 0.27, 0.21), Color(0.39, 0.31, 0.245), Color(0.3, 0.24, 0.19)]:
		var wood := StandardMaterial3D.new()
		wood.albedo_color = tone
		wood.roughness = 0.92
		woods.append(wood)
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = PLANK_SIZE
	for index in range(PLANKS_ACROSS * PLANK_ROWS):
		var column := index % PLANKS_ACROSS
		var row := index / PLANKS_ACROSS
		var plank := MeshInstance3D.new()
		plank.name = "WorkPlank%02d" % index
		plank.mesh = plank_mesh
		plank.position = Vector3((column - (PLANKS_ACROSS - 1) * 0.5) * PLANK_SPACING, 0.0, (row - (PLANK_ROWS - 1) * 0.5) * PLANK_ROW_LENGTH)
		plank.material_override = woods[(column * 2 + row) % woods.size()]
		visuals.add_child(plank)

	var shop := SHOP_SCENE.instantiate() as Node3D
	shop.name = "RookesWorkshop"
	shop.position = Vector3(-2.5, 0.1, 2.5)
	shop.rotation.y = PI * 0.5
	visuals.add_child(shop)

	var crane := CRANE_SCENE.instantiate() as Node3D
	crane.name = "ShipyardCrane"
	crane.position = Vector3(2.5, 0.1, -1.0)
	crane.rotation.y = -PI * 0.5
	visuals.add_child(crane)

	for placement in [Vector3(-0.5, 0.0, -2.0), Vector3(0.5, 0.0, -2.2), Vector3(1.4, 0.0, -2.0)]:
		var crate := CRATE_SCENE.instantiate() as Node3D
		crate.position = placement + Vector3.UP * 0.1
		visuals.add_child(crate)
	for placement in [Vector3(-1.5, 0.0, -1.6), Vector3(-2.3, 0.0, -2.0)]:
		var barrel := BARREL_SCENE.instantiate() as Node3D
		barrel.position = placement + Vector3.UP * 0.1
		visuals.add_child(barrel)

	# Synty skins don't bind to the Mixamo rig; the factory dresses the rig's own body.
	var rooke := StoryCharacterFactory.build_model_for_character("Character_Female_Wench_01")
	rooke.name = "MasterShipwrightElizaRooke"
	rooke.position = Vector3(-0.5, 0.1, 0.4)
	rooke.rotation.y = PI
	var animation_player := _find_animation_player(rooke)
	if animation_player and animation_player.has_animation(&"Idle"):
		animation_player.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
		animation_player.play(&"Idle")
	visuals.add_child(rooke)

	prompt = Label3D.new()
	prompt.name = "ShipwrightPrompt"
	prompt.position = Vector3(0.0, 3.0, 0.0)
	prompt.text = "MASTER SHIPWRIGHT ELIZA ROOKE\n[E] Talk"
	prompt.font_size = 48
	prompt.outline_size = 12
	prompt.modulate = Color(1.0, 0.82, 0.3)
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.visible = false
	visuals.add_child(prompt)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null
