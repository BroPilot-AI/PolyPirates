class_name AppearanceShopDirector
extends Node

## Physical tailor, barber, and jeweller for player customization.

const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const Appearance := preload("res://src/player/PlayerAppearance.gd")
const Catalog := preload("res://src/player/PlayerAppearanceCatalog.gd")
const INTERACT_RANGE := 4.0

const SHOPS: Dictionary = {
	&"tailor": {
		"title": "MADAME PELL — TAILOR",
		"character": "Character_Female_Wench_01",
		"island": &"port_royal",
		"offset": Vector3(16.0, 0.0, -10.0),
		"prompt": "MADAME PELL\n[E] TAILOR",
		"intro": "Canvas, dye, and pride. A captain's coat tells the port who is coming before the flag does.",
	},
	&"barber": {
		"title": "RAZOR TOM — BARBER",
		"character": "Character_Pirate_Seaman_01",
		"island": &"port_royal",
		"offset": Vector3(18.0, 0.0, -12.0),
		"prompt": "RAZOR TOM\n[E] BARBER",
		"intro": "Weather, salt, and a little scissors work. I cannot grow you a new face—only the story written on this one.",
	},
	&"jeweller": {
		"title": "GOLDTOOTH — JEWELLER",
		"character": "Character_Gentleman_01",
		"island": &"tortuga",
		"offset": Vector3(10.0, 0.0, -6.0),
		"prompt": "GOLDTOOTH\n[E] JEWELLER",
		"intro": "Gems, coins, compasses, and other honest lies for the chest. Coin first, sparkle second.",
	},
}

var world: WorldGame
var vendors: Dictionary = {}
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _active_shop: StringName = &""
var _stock: Array[StringName] = []


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_vendors()
	call_deferred("_apply_saved_look")


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return vendors.values().any(func(npc: Node3D) -> bool: return _near(npc))


func try_interact() -> bool:
	if dialogue_open:
		return true
	for shop_id in vendors.keys():
		var npc := vendors[shop_id] as Node3D
		if _near(npc):
			_open_shop(StringName(shop_id))
			return true
	return false


func is_active() -> bool:
	return false


func get_objective_text() -> String:
	return ""


func get_status_text() -> String:
	return "Tailor and barber keep Port Royal; jeweller works Tortuga."


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	for shop_id in vendors.keys():
		var npc := vendors[shop_id] as StoryNPC
		if is_instance_valid(npc):
			npc.set_interaction_available(_near(npc) and not dialogue_open and not world.is_key_taken_before(self))


func _spawn_vendors() -> void:
	for shop_id in SHOPS.keys():
		var def: Dictionary = SHOPS[shop_id]
		var island_id := StringName(def.island)
		var pos := _ground(island_id, def.offset as Vector3)
		# The jeweller has no shop to stand in and works where he is put.
		if shop_id != &"jeweller" and world.interior_director and world.interior_director.has_method("pick_interior"):
			var island = world.islands.get(String(island_id)) as Island
			var picked: Dictionary = world.interior_director.pick_interior(island, &"market")
			if picked.is_empty():
				picked = world.interior_director.pick_interior(island, &"tavern")
			if not picked.is_empty():
				pos = picked.get("stand", pos)
				picked["seated"] = true
		var npc := CharacterFactory.spawn(world, "Vendor_%s" % String(shop_id), String(def.character), pos, String(def.prompt))
		if npc:
			vendors[shop_id] = npc


func _apply_saved_look() -> void:
	if is_instance_valid(world) and is_instance_valid(world.player):
		Appearance.apply_to_player(world.player)


func _open_shop(shop_id: StringName) -> void:
	_active_shop = shop_id
	_stock = _shop_page_stock(shop_id)
	var def: Dictionary = SHOPS[shop_id]
	var lines: Array[String] = [String(def.intro), ""]
	var choices: Array[String] = []
	var appearance: Dictionary = Appearance.get_appearance()
	for index in _stock.size():
		var item_id := _stock[index]
		var entry: Dictionary = Catalog.get_entry(item_id)
		var owned := Appearance.owns(item_id)
		var equipped := _is_equipped(shop_id, item_id, appearance)
		var tag := "WORN" if equipped else ("OWNED" if owned else "%dG" % int(entry.get("price", 0)))
		choices.append("%d  %s (%s)" % [index + 1, String(entry.get("name", item_id)), tag])
		lines.append("%s — %s" % [String(entry.get("name", item_id)), String(entry.get("desc", ""))])
	dialogue_mode = &"shop"
	dialogue_open = true
	dialogue_panel.present(VoyageDialogue.live(String(def.title), "\n".join(lines), choices), "1–6 select  •  Esc leave  •  purse %dG" % GameState.gold)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _shop_page_stock(shop_id: StringName) -> Array[StringName]:
	var full: Array[StringName] = Catalog.get_shop_stock(shop_id)
	if shop_id != &"barber":
		# Tailor has 12 dyes — offer a representative page of 6.
		var page: Array[StringName] = []
		for index in mini(full.size(), 6):
			page.append(full[index])
		return page
	# Barber: 3 weathering looks + 3 head props so both services are visible.
	var looks: Array[StringName] = []
	var hats: Array[StringName] = []
	for item_id in full:
		if Catalog.LOOKS.has(item_id):
			looks.append(item_id)
		elif Catalog.HEADGEAR.has(item_id):
			hats.append(item_id)
	var mixed: Array[StringName] = []
	for index in mini(looks.size(), 3):
		mixed.append(looks[index])
	for index in mini(hats.size(), 3):
		mixed.append(hats[index])
	return mixed


func _is_equipped(shop_id: StringName, item_id: StringName, appearance: Dictionary) -> bool:
	match shop_id:
		&"tailor":
			return StringName(appearance.get("dye", &"")) == item_id
		&"barber":
			return StringName(appearance.get("look", &"")) == item_id or StringName(appearance.get("hat", &"")) == item_id
		&"jeweller":
			return StringName(appearance.get("jewel", &"")) == item_id
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
		return
	if dialogue_mode == &"shop" and key >= KEY_1 and key <= KEY_6:
		_choose_item(key - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if key in [KEY_ENTER, KEY_SPACE]:
		_close()
		get_viewport().set_input_as_handled()


func _choose_item(index: int) -> void:
	if index < 0 or index >= _stock.size():
		return
	var item_id := _stock[index]
	var entry := PlayerAppearanceCatalog.get_entry(item_id)
	var price := int(entry.get("price", 0))
	if not Appearance.owns(item_id):
		if GameState.gold < price:
			_show_msg(VoyageDialogue.render(&"appearance_shop_choose_item", {"values": price}), "Purse %dG" % GameState.gold)
			return
		if price > 0:
			GameState.gold -= price
			Events.gold_changed.emit(-price)
		Appearance.grant(item_id)
	var slot := _slot_for_item(item_id)
	Appearance.equip_slot(slot, item_id)
	if is_instance_valid(world.player):
		Appearance.apply_to_player(world.player)
	# Refresh the same shop with updated OWNED/WORN tags.
	_open_shop(_active_shop)


func _slot_for_item(item_id: StringName) -> String:
	if Catalog.DYES.has(item_id):
		return "dye"
	if Catalog.LOOKS.has(item_id):
		return "look"
	if Catalog.HEADGEAR.has(item_id):
		return "hat"
	return "jewel"


func _show_msg(entry: DialogueLine, hint: String) -> void:
	dialogue_mode = &"message"
	dialogue_open = true
	dialogue_panel.present(entry, hint)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	dialogue_open = false
	dialogue_mode = &""
	_active_shop = &""
	dialogue_panel.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _near(node: Node3D) -> bool:
	return is_instance_valid(node) and is_instance_valid(world.player) \
		and world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _ground(island_id: StringName, local: Vector3) -> Vector3:
	var island := world.islands.get(String(island_id)) as Island
	if island == null or island.builder == null:
		return Vector3.ZERO
	var height := Grounding.mesh_height(island.builder.terrain_generator, local.x, local.z)
	return island.global_position + Vector3(local.x, height + 0.08, local.z)


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.continued.connect(func() -> void:
		if dialogue_mode == &"message":
			_open_shop(_active_shop) if _active_shop != &"" else _close()
		else:
			_close()
	)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		if dialogue_mode == &"shop":
			_choose_item(index)
	)
