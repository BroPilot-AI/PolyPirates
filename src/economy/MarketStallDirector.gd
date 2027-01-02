class_name MarketStallDirector
extends Node

## Staffed stall rows. Interact with the stall itself — vendors already walk there.

const Catalog := preload("res://src/economy/MarketStallCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const Talk := preload("res://src/sandbox/StreetTalkCatalog.gd")

var world: WorldGame
var stalls: Array[Node3D] = []
var dialogue_panel: DialoguePanel
var dialogue_open := false
var _active: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	if not Events.merchant_voyage.is_connected(Catalog.Ledger.shipment):
		Events.merchant_voyage.connect(Catalog.Ledger.shipment)
	if not Events.regional_day.is_connected(Catalog.Ledger.advance_day):
		Events.regional_day.connect(Catalog.Ledger.advance_day)
	Events.regional_day.connect(_show_new_prices, CONNECT_DEFERRED)
	Events.regional_conflict.connect(_blockade)
	_build_dialogue()
	_spawn_stalls()


func _blockade(port: StringName) -> void:
	Catalog.Ledger.change(port, "timber", -8, "Blockade")


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return get_nearby_stall() != null


func try_interact() -> bool:
	if dialogue_open:
		return true
	var stall := get_nearby_stall()
	if stall == null:
		return false
	_open_stall(stall)
	return true


func get_nearby_stall() -> Node3D:
	if not is_instance_valid(world) or not is_instance_valid(world.player) or world.is_key_taken_before(self):
		return null
	var nearest: Node3D
	var best := Catalog.INTERACT_RANGE
	for stall in stalls:
		if not is_instance_valid(stall):
			continue
		var distance := world.player.global_position.distance_to(stall.global_position)
		if distance < best:
			best = distance
			nearest = stall
	if nearest and world.appearance_shop_director:
		for vendor in world.appearance_shop_director.vendors.values():
			if is_instance_valid(vendor) and vendor.global_position.distance_to(world.player.global_position) < best:
				return null
	if nearest and world.interior_director:
		# A stall against a shop's wall leaves E to the keeper inside.
		var room: Dictionary = world.interior_director.get_service_interior()
		if not room.is_empty() and (room.stand as Vector3).distance_to(world.player.global_position) < best:
			return null
	return nearest


func _process(_delta: float) -> void:
	if dialogue_open:
		_show_moved_prices()
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	if dialogue_open and is_instance_valid(_active.get("stall")):
		var stall: Node3D = _active["stall"]
		if world.player.global_position.distance_to(stall.global_position) > Catalog.INTERACT_RANGE:
			_close()
			return
	var nearby := get_nearby_stall()
	for stall in stalls:
		if not is_instance_valid(stall):
			continue
		var prompt := stall.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = stall == nearby and not dialogue_open


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_4 or key == KEY_5:
		_sell(key == KEY_5)
		get_viewport().set_input_as_handled()
		return
	var index := int(key) - int(KEY_1)
	var goods: Array = _active.get("goods", [])
	if index >= 0 and index < goods.size():
		_buy(String(goods[index]))
		get_viewport().set_input_as_handled()


func _spawn_stalls() -> void:
	if world == null:
		return
	for island_id in Catalog.island_ids():
		var island = world.islands.get(String(island_id)) as Island
		if island == null:
			continue
		var count := Catalog.stall_count(island_id)
		for index in range(count):
			var offset: Vector3 = Talk.destination_offset(island_id, &"market", index)
			var stall := Node3D.new()
			stall.name = "MarketStall_%s_%d" % [String(island_id), index]
			stall.set_meta("island_id", island_id)
			stall.set_meta("stall_index", index)
			world.add_child(stall)
			stall.global_position = Grounding.ground_island_offset(island, offset, 1.1)
			var prompt := Label3D.new()
			prompt.name = "Prompt"
			prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			prompt.font_size = 18
			prompt.outline_size = 6
			prompt.modulate = Color(1.0, 0.9, 0.55)
			prompt.position = Vector3(0.0, 2.2, 0.0)
			var entry: Dictionary = Catalog.stall_entry(island_id, index)
			prompt.text = "%s\n[E] BUY / SELL" % String(entry.get("name", "STALL")).to_upper()
			prompt.visible = false
			stall.add_child(prompt)
			stalls.append(stall)


func _open_stall(stall: Node3D) -> void:
	var island_id := StringName(stall.get_meta("island_id", &""))
	var index := int(stall.get_meta("stall_index", 0))
	var entry := Catalog.stall_entry(island_id, index)
	var goods := Catalog.goods_for(island_id, index)
	_active = {"island_id": island_id, "index": index, "goods": goods, "name": entry.get("name", "Stall"), "stall": stall}
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh("Coin on the board. Goods on the cloth.")


## The stocks move overnight, and the prices with them.
func _show_new_prices() -> void:
	if dialogue_open:
		_refresh("A new day. New prices on the board.")


## Traders come in and blockades begin by day. He pays what the board says, so
## when it has moved he sees it before anything changes hands.
func _show_moved_prices() -> bool:
	if _active.get("board") == _board():
		return false
	_refresh("New prices on the board.")
	return true


func _board() -> PackedStringArray:
	var goods: Array = _active.get("goods", [])
	var island_id := StringName(_active.get("island_id", &""))
	var lines: PackedStringArray = []
	for i in goods.size():
		var item_id := String(goods[i])
		var price := Catalog.list_price(item_id, island_id)
		var tag := "  ·  CONTRABAND" if Catalog.is_illegal(item_id) else ""
		var row := Catalog.Ledger.quote(island_id, item_id)
		if not row.is_empty():
			tag += "  •  Stock %d/%d" % [row.stock, row.target]
		lines.append("%d  %s  %dG%s" % [i + 1, ItemDatabase.get_item_name(item_id), price, tag])
	lines.append(Catalog.local_tip(island_id))
	return lines


func _refresh(status: String) -> void:
	var goods: Array = _active.get("goods", [])
	var island_id := StringName(_active.get("island_id", &""))
	var board := _board()
	_active["board"] = board
	var choices: Array[String] = []
	for i in goods.size():
		choices.append("%d  %s" % [i + 1, ItemDatabase.get_item_name(String(goods[i])).to_upper()])
	choices.append("4  SELL FROM THE HOLD")
	var wanted := Catalog.Ledger.need(island_id)
	_active["wanted"] = wanted
	if wanted != "":
		choices.append("5  SELL " + wanted.to_upper())
	dialogue_panel.present(VoyageDialogue.live(String(_active.get("name", "STALL")).to_upper(), "\n".join(board.slice(0, -1)) + "\n\n" + status + "\n" + board[-1], choices), "Treasury %dG  •  %s  •  Esc leave" % [GameState.gold, ShipStats.hold_label()])


func _buy(item_id: String) -> void:
	if _show_moved_prices():
		return
	var island_id := StringName(_active.get("island_id", &""))
	var result: Dictionary = Catalog.buy(item_id, island_id)
	if bool(result.get("ok", false)):
		_refresh("Sold. %s for %dG." % [ItemDatabase.get_item_name(item_id), int(result.price)])
	elif String(result.get("reason", "")) == "gold":
		_refresh("Not enough coin. %s is %dG." % [ItemDatabase.get_item_name(item_id), int(result.get("price", 0))])
	elif String(result.get("reason", "")) == "hold":
		_refresh(ShipStats.HOLD_FULL)
	elif String(result.get("reason", "")) == "stock":
		_refresh("Sold out. Try after the next delivery or after midnight.")
	else:
		_refresh("The stallkeeper shakes their head.")


func _sell(requested := false) -> void:
	if _show_moved_prices():
		return
	var cargo := String(_active.get("wanted", "")) if requested else ""
	if requested and cargo == "":
		return
	var result: Dictionary = Catalog.sell_one_trade_good(StringName(_active.get("island_id", &"")), cargo)
	if bool(result.get("ok", false)):
		_refresh("Taken. +%dG for %s." % [int(result.gold), ItemDatabase.get_item_name(String(result.item))])
	elif requested:
		_refresh("Bring a crate of %s to this stall." % cargo)
	else:
		_refresh("Nothing in the hold they will buy.")


func _close() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_open = false
	_active = {}
	if is_instance_valid(dialogue_panel):
		dialogue_panel.close_panel()


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	add_child(dialogue_panel)
	dialogue_panel.choice_selected.connect(func(index: int) -> void:
		var goods: Array = _active.get("goods", [])
		if index == goods.size():
			_sell()
		elif index == goods.size() + 1:
			_sell(true)
		elif index >= 0 and index < goods.size():
			_buy(String(goods[index]))
	)
	dialogue_panel.continued.connect(func() -> void:
		_close()
	)
