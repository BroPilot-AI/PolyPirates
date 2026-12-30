class_name ArmouryDirector
extends Node

const Catalog := preload("res://src/weapons/ArmouryCatalog.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const TABLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_01.tscn")
const INTERACT_RANGE := 5.0
## Table top above its foot, and the room weapons take across it.
const TABLE_TOP := 0.95
const DISPLAY_SPREAD := 0.84
## Taller than this, a weapon is standing on end and has to be laid down.
const LYING_HEIGHT := 0.2

var world: WorldGame
var legal_vendor: StoryNPC
var black_market_vendor: StoryNPC
var legal_display: Node3D
var black_market_display: Node3D
var shop_panel: PanelContainer
var dialogue_open: bool:
	get: return is_instance_valid(shop_panel) and shop_panel.visible
var shop_layer: CanvasLayer
var shop_title: Label
var shop_status: Label
var stock_list: VBoxContainer
var active_market: StringName = &""
## The arms on the open list. The day may turn while he reads.
var _on_show: Array[StringName] = []


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_spawn_vendors()
	_build_shop_ui()


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var shop_open := is_instance_valid(shop_panel) and shop_panel.visible
	if shop_open and shop_status.text.begins_with("Gold: ") and not shop_status.text.begins_with("Gold: %d " % GameState.gold):
		# Wages fell due while he reads.
		_refresh_shop()
	legal_vendor.set_interaction_available(not shop_open and _near(legal_vendor))
	black_market_vendor.set_interaction_available(not shop_open and _near(black_market_vendor))


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(shop_panel) or not shop_panel.visible or not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close_shop()
		get_viewport().set_input_as_handled()
		return
	var index := int(key) - int(KEY_1)
	if index >= 0 and index < _on_show.size():
		purchase(_on_show[index], active_market)
		get_viewport().set_input_as_handled()


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return _near(legal_vendor) or _near(black_market_vendor)


func try_interact() -> bool:
	if is_instance_valid(shop_panel) and shop_panel.visible:
		return true
	if _near(legal_vendor):
		_open_market(&"legal")
		return true
	if _near(black_market_vendor):
		_open_market(&"black_market")
		return true
	return false


func purchase(item_id: StringName, market: StringName) -> bool:
	if item_id not in Catalog.get_stock(market) or GameState.has_item(String(item_id)):
		return false
	if market == &"legal" and not Catalog.can_access_legal(GameState.campaign_state.navy_heat, GameState.campaign_state.get_reputation(&"navy")):
		return false
	if market == &"black_market" and not Catalog.can_access_black_market(GameState.story_state.morality):
		return false
	var reputation := GameState.campaign_state.get_reputation(&"merchants" if market == &"legal" else &"smugglers")
	var price := Catalog.get_price(item_id, market, reputation)
	if price <= 0 or GameState.gold < price:
		return false
	GameState.gold -= price
	GameState.add_item(String(item_id), 1)
	GameState.story_state.set_flag(StringName("armoury_purchase_%s" % item_id), true)
	Events.gold_changed.emit(-price)
	if is_instance_valid(world.player):
		world.player.equip_weapon(String(item_id))
	if is_instance_valid(shop_panel) and shop_panel.visible:
		_refresh_shop("Purchased %s for %d gold." % [ItemDatabase.get_item_name(String(item_id)), price])
	return true


func vendors_are_staged() -> bool:
	return is_instance_valid(legal_vendor) and is_instance_valid(black_market_vendor) \
		and CharacterFactory.uses_mesh(legal_vendor, "Character_English_Captain_01") \
		and CharacterFactory.uses_mesh(black_market_vendor, "Character_Pirate_First_Mate_01") \
		and is_instance_valid(legal_display) and legal_display.get_child_count() >= 2 \
		and is_instance_valid(black_market_display) and black_market_display.get_child_count() >= 2


func vendors_clear_shared_interactions() -> bool:
	# Vendors need their own readable market corner. A five-metre shop radius
	# overlapping another activity makes the hard-priority interaction router
	# open the shop while the player is standing at a mentor or game table.
	var protected: Array[Node3D] = []
	var mentor_director := world.get_node_or_null("MentorDirector")
	if mentor_director:
		for mentor in mentor_director.get("mentors").values():
			if mentor is Node3D:
				protected.append(mentor as Node3D)
	var faction_story := world.get_node_or_null("FactionQuestDirector")
	if faction_story:
		for key in [&"ilo", &"ledger"]:
			var person = faction_story.get(String(key))
			if person is Node3D:
				protected.append(person as Node3D)
	var hub := world.get_node_or_null("TortugaHubDirector")
	if hub:
		for key in [&"rumor_board", &"card_table", &"crew_board", &"dice_table", &"contract_board", &"bard"]:
			var station = hub.get(String(key))
			if station is Node3D:
				protected.append(station as Node3D)
	for vendor in [legal_vendor, black_market_vendor]:
		for target in protected:
			if vendor.global_position.distance_to(target.global_position) < INTERACT_RANGE * 2.0 + 1.0:
				return false
	return true


func get_vendor_interaction_conflicts() -> Array[String]:
	var conflicts: Array[String] = []
	var protected: Array[Node3D] = []
	var mentor_director := world.get_node_or_null("MentorDirector")
	if mentor_director:
		for mentor in mentor_director.get("mentors").values():
			if mentor is Node3D: protected.append(mentor as Node3D)
	var faction_story := world.get_node_or_null("FactionQuestDirector")
	if faction_story:
		for key in [&"ilo", &"ledger"]:
			var person = faction_story.get(String(key))
			if person is Node3D: protected.append(person as Node3D)
	var hub := world.get_node_or_null("TortugaHubDirector")
	if hub:
		for key in [&"rumor_board", &"card_table", &"crew_board", &"dice_table", &"contract_board", &"bard"]:
			var station = hub.get(String(key))
			if station is Node3D: protected.append(station as Node3D)
	for vendor in [legal_vendor, black_market_vendor]:
		for target in protected:
			var distance: float = vendor.global_position.distance_to(target.global_position)
			if distance < INTERACT_RANGE * 2.0 + 1.0:
				conflicts.append("%s/%s=%.2f" % [vendor.name, target.name, distance])
	return conflicts


func _spawn_vendors() -> void:
	# Deliberate market corners keep each counter in the town without stacking it
	# on Finn's dock lesson or Tortuga's dense tavern activity ring.
	var legal_position := _settlement_point(&"port_royal", Vector3(-12.0, 0.0, 14.0))
	var black_position := _settlement_point(&"tortuga", Vector3(-22.0, 0.0, -22.0))
	legal_vendor = CharacterFactory.spawn(world, "QuartermasterTobiasHale", "Character_English_Captain_01", legal_position, "QUARTERMASTER TOBIAS HALE\n[E] BROWSE LEGAL ARMS")
	black_market_vendor = CharacterFactory.spawn(world, "ArmourerSableKnox", "Character_Pirate_First_Mate_01", black_position, "ARMOURER SABLE KNOX\n[E] BROWSE CONTRABAND")
	legal_display = _build_weapon_display("LegalArmouryDisplay", legal_position + Vector3(2.5, 0.0, 0.0), _current_stock(&"legal"))
	black_market_display = _build_weapon_display("BlackMarketDisplay", black_position + Vector3(2.5, 0.0, 0.0), _current_stock(&"black_market"))


func _build_weapon_display(node_name: String, position: Vector3, stock: Array[StringName]) -> Node3D:
	var display := Node3D.new()
	display.name = node_name
	world.add_child(display)
	display.global_position = position
	var table := TABLE_SCENE.instantiate() as Node3D
	table.name = "WeaponTable"
	display.add_child(table)
	for index in stock.size():
		var entry := Catalog.get_entry(stock[index])
		var packed := load(String(entry.get("scene", ""))) as PackedScene
		if packed == null:
			continue
		var weapon := packed.instantiate() as Node3D
		weapon.name = "Display_%s" % stock[index]
		weapon.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_remove_collision(weapon)
		display.add_child(weapon)
		var across := 0.0 if stock.size() < 2 else float(index) / float(stock.size() - 1) - 0.5
		_lay_on_table(weapon, display, across * DISPLAY_SPREAD)
	return display


func _lay_on_table(weapon: Node3D, display: Node3D, across: float) -> void:
	var box := Grounding._global_aabb(weapon)
	if box.size.y > LYING_HEIGHT:
		weapon.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		box = Grounding._global_aabb(weapon)
	var target := display.global_position + Vector3(across, TABLE_TOP, 0.0)
	weapon.global_position += target - Vector3(box.get_center().x, box.position.y, box.get_center().z)


func _build_shop_ui() -> void:
	shop_layer = CanvasLayer.new()
	shop_layer.name = "ArmouryLayer"
	shop_layer.layer = 14
	shop_layer.visible = false
	add_child(shop_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_layer.add_child(center)
	shop_panel = PanelContainer.new()
	shop_panel.custom_minimum_size = Vector2(720.0, 480.0)
	shop_panel.visible = false
	shop_panel.add_to_group(DialoguePanel.OPEN_GROUP)
	shop_panel.add_to_group(DialoguePanel.LIST_GROUP)
	PirateTheme.apply(shop_panel)
	center.add_child(shop_panel)
	var margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		margin.add_theme_constant_override("margin_%s" % ["left", "top", "right", "bottom"][side], 24)
	shop_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	shop_title = Label.new()
	shop_title.add_theme_color_override("font_color", PirateTheme.GOLD)
	shop_title.add_theme_font_size_override("font_size", 27)
	column.add_child(shop_title)
	shop_status = Label.new()
	shop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_status.custom_minimum_size.y = 58.0
	column.add_child(shop_status)
	stock_list = VBoxContainer.new()
	stock_list.add_theme_constant_override("separation", 6)
	column.add_child(stock_list)
	var close := Button.new()
	close.text = "CLOSE  [Esc]"
	close.pressed.connect(_close_shop)
	column.add_child(close)


func _open_market(market: StringName) -> void:
	active_market = market
	_on_show = _current_stock(market)
	shop_layer.visible = true
	shop_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_shop()


func _refresh_shop(message: String = "") -> void:
	var chosen := DialoguePanel.get_chosen(shop_panel)
	for child in stock_list.get_children():
		child.queue_free()
	var legal := active_market == &"legal"
	shop_title.text = "ROOKE'S CROWN QUARTERMASTER" if legal else "SABLE KNOX — TORTUGA ARMOURER"
	var faction: StringName = &"merchants" if legal else &"smugglers"
	var reputation := GameState.campaign_state.get_reputation(faction)
	var locked := legal and not Catalog.can_access_legal(GameState.campaign_state.navy_heat, GameState.campaign_state.get_reputation(&"navy"))
	if not message.is_empty():
		shop_status.text = message
	elif locked:
		shop_status.text = "Crown heat or hostile Navy standing has closed this counter. Reduce your heat or trade in Tortuga."
	else:
		shop_status.text = "Gold: %d   •   %s standing: %+d   •   Purchased arms equip immediately." % [GameState.gold, String(faction).capitalize(), reputation]
	for index in _on_show.size():
		var item_id := _on_show[index]
		var item := ItemDatabase.get_item(String(item_id))
		var price := Catalog.get_price(item_id, active_market, reputation)
		var button := Button.new()
		button.text = "%d  %s — %dG   Damage %d%s" % [index + 1, String(item.get("name", item_id)), price, int(item.get("damage", 0)), "  OWNED" if GameState.has_item(String(item_id)) else ""]
		button.disabled = locked or GameState.has_item(String(item_id)) or GameState.gold < price
		button.pressed.connect(purchase.bind(item_id, active_market))
		stock_list.add_child(button)
	if InputBindings.using_pad:
		DialoguePanel.walk_list(shop_panel, chosen)


func _close_shop() -> void:
	shop_panel.visible = false
	shop_layer.visible = false
	active_market = &""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _current_stock(market: StringName) -> Array[StringName]:
	var cycle := world.day_night.completed_cycles if is_instance_valid(world) and is_instance_valid(world.day_night) else 0
	return Catalog.get_rotating_stock(market, cycle, 4)


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground_point(island_id: StringName, local: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	if island == null or island.builder == null or island.builder.terrain_generator == null:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)


func _settlement_point(island_id: StringName, offset: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	if island == null or island.definition == null:
		return Vector3.ZERO
	return _ground_point(island_id, Vector3(island.definition.island_size * 0.24 + offset.x, 0.0, offset.z))


func _remove_collision(node: Node) -> void:
	for child in node.get_children():
		if child is CollisionObject3D:
			child.free()
		else:
			_remove_collision(child)
