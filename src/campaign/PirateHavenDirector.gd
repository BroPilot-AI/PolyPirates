class_name PirateHavenDirector
extends Node

## Skull Cove pirate haven: claim, deed-based growth, rest/stash, fleet dispatch.

const Catalog := preload("res://src/campaign/PirateHavenCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const SolidWhenVisible := preload("res://Assets/models/solid_when_visible.gd")
const FLAG_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn")
const CAMP_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Campfire_Pot_01.tscn")
const CHEST_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn")
const GUN_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Extra_Gun_01_Pirate.tscn")
const STALL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Stall_Cloth_01.tscn")
const PIER_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_Dock_Platform_01.tscn")
const BERTH_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Buildings/SM_Bld_Rickety_Dock_01.tscn")
const BOARD_SCENE := preload("res://Assets/models/props/notice_board.tscn")
const MAST_SCENE := preload("res://Assets/models/flags/flag_mast.tscn")
const TOWER_SCENE := preload("res://Assets/models/props/skull_cove_bell_tower.tscn")
const WORKSHOP_SCENE := preload("res://Assets/models/props/haven_repair_workshop.tscn")
const BOLLARD_SCENE := preload("res://Assets/models/props/mooring_bollard.glb")
const FENDER_SCENE := preload("res://Assets/models/props/dock_fender.glb")
const WORKBENCH_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Table_02.tscn")
const Journal := preload("res://src/ship/VoyageJournal.gd")
## Height of the planks inside the pack's stilted dock pieces.
const PACK_DECK_HEIGHT := 7.2
## Deck height above the sand, so the planks clear the uneven beach.
const DECK_RISE := 0.35
const DOCK_SCRIPT := preload("res://src/campaign/HavenDock.gd")
## Where the pier leaves the beach, from the haven, and its heading out to sea.
const PIER_START := Vector3(26.8, 0.0, 22.5)
const SEAWARD_DEGREES := 50.0
const BERTH_SPACING := 7.0
const DOCK_LENGTH := 16.0
const DOCK_SECTION_LENGTH := 4.0
const INTERACT_RANGE := 5.0
## Between the workbench and the bell tower, clear of both.
const BENCH_FRONT := Vector3(-8.0, 0.0, 1.6)

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
## Purse and stash as the open chest shows them.
var _stash_quote := Vector2i.ZERO
var haven_root: Node3D
var claim_marker: Node3D
var rest_marker: Node3D
var stash_chest: Node3D
var _lid_player: AnimationPlayer
var dispatch_board: Node3D
var workbench: Node3D
var structure_nodes: Dictionary = {}
var _dispatch_ship: StringName = &""
var _route_ids: Array[StringName] = []


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	Events.merchant_escorted.connect(_bring_home)
	_build_dialogue()
	_spawn_haven_site()
	_refresh_structures()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not Catalog.is_claimed():
		if _near(claim_marker) and _can_offer_claim():
			_open_claim()
			return true
		return false
	# The stations share much of their reach. Keep the original priority on ties.
	var nearest: Node3D
	var best := INF
	for station: Node3D in [rest_marker, stash_chest, dispatch_board, workbench]:
		if not _near(station):
			continue
		var distance := world.player.global_position.distance_squared_to(station.global_position)
		if distance < best:
			best = distance
			nearest = station
	if nearest == null:
		return false
	if nearest == rest_marker:
		_rest()
	elif nearest == stash_chest:
		_open_stash()
	elif nearest == dispatch_board:
		_open_dispatch()
	else:
		_open_workbench()
	return true


func is_active() -> bool:
	if dialogue_open:
		return true
	if Catalog.is_claimed():
		return false
	return _can_offer_claim() and is_instance_valid(claim_marker) and _near(claim_marker)


func get_objective_text() -> String:
	if Catalog.is_claimed():
		return ""
	if _can_offer_claim():
		return "SKULL COVE — CLAIM YOUR HAVEN"
	return ""


func get_status_text() -> String:
	if Catalog.is_claimed():
		return "Haven structures: %d" % Catalog.get_unlocked_structures().size()
	return ""


func _process(_delta: float) -> void:
	if not Catalog.is_claimed():
		var claim_label := claim_marker.get_child(0) as Label3D
		claim_label.text = "DERELICT COVE\n[E] CLAIM HAVEN" if _can_offer_claim() else "DERELICT COVE"
		return
	# Wages at midnight change the purse while the chest stands open.
	if dialogue_open and dialogue_mode == &"stash" and _stash_quote != _get_stash_sums():
		_open_stash()
	var newly := Catalog.evaluate_unlocks()
	for structure_id in newly:
		_place_structure(structure_id)
		Events.toast_requested.emit("HAVEN GROWS", String(Catalog.STRUCTURES.get(structure_id, {}).get("name", structure_id)))


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
		return
	match dialogue_mode:
		&"claim":
			if key in [KEY_ENTER, KEY_SPACE]:
				_do_claim()
				get_viewport().set_input_as_handled()
		&"stash":
			if key == KEY_1:
				_stash_deposit()
				get_viewport().set_input_as_handled()
			elif key == KEY_2:
				_stash_withdraw()
				get_viewport().set_input_as_handled()
			elif key in [KEY_ENTER, KEY_SPACE]:
				_close()
				get_viewport().set_input_as_handled()
		&"dispatch_pick_ship":
			if key >= KEY_1 and key <= KEY_9:
				_pick_dispatch_ship(key - KEY_1)
				get_viewport().set_input_as_handled()
		&"dispatch_pick_route":
			if key >= KEY_1 and key <= KEY_3:
				_send_dispatch(key - KEY_1)
				get_viewport().set_input_as_handled()
		&"dispatch_collect":
			if key in [KEY_ENTER, KEY_SPACE]:
				_collect_ready()
				get_viewport().set_input_as_handled()
		&"workbench":
			if key == KEY_1:
				_workbench_workshop()
				get_viewport().set_input_as_handled()
			elif key == KEY_2:
				_workbench_bell_tower()
				get_viewport().set_input_as_handled()
			elif key in [KEY_ENTER, KEY_SPACE]:
				_close()
				get_viewport().set_input_as_handled()
		&"message":
			if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
				_close()
				get_viewport().set_input_as_handled()


func _can_offer_claim() -> bool:
	return Catalog.can_claim(
		GameState.campaign_state.completed_quests.size(),
		GameState.campaign_state.get_reputation(&"pirates"),
		bool(GameState.story_state.get_flag(&"opening_complete", false)),
	)


func _spawn_haven_site() -> void:
	var island = world.islands.get("skull_cove") as Island
	if island == null:
		return
	haven_root = Node3D.new()
	haven_root.name = "PirateHaven"
	world.add_child(haven_root)
	haven_root.global_position = Grounding.ground_island_offset(island, Vector3(-16.0, 0.0, 18.0), 1.0)

	claim_marker = _prompt_node("ClaimMarker", "DERELICT COVE", Vector3(0, 2.2, 0))
	haven_root.add_child(claim_marker)
	rest_marker = _prompt_node("RestMarker", "HAVEN REST\n[E] SLEEP", Vector3(3, 1.8, -2))
	haven_root.add_child(rest_marker)
	rest_marker.visible = false
	stash_chest = CHEST_SCENE.instantiate() as Node3D
	if stash_chest:
		stash_chest.name = "HavenStash"
		haven_root.add_child(stash_chest)
		stash_chest.position = Vector3(-2.5, 0.0, -1.5)
		stash_chest.global_position = Grounding.ground_world(island, stash_chest.global_position, 0.0)
		stash_chest.visible = false
		_install_lid()
	dispatch_board = BOARD_SCENE.instantiate() as Node3D
	if dispatch_board == null:
		dispatch_board = Node3D.new()
	dispatch_board.name = "DispatchBoard"
	haven_root.add_child(dispatch_board)
	dispatch_board.position = Vector3(1.5, 0.0, 2.0)
	dispatch_board.global_position = Grounding.ground_world(island, dispatch_board.global_position, -0.1)
	dispatch_board.visible = false
	var board_prompt := _prompt_node("DispatchPrompt", "FLEET DISPATCH\n[E] SEND SHIPS", Vector3(0, 2.7, 0))
	dispatch_board.add_child(board_prompt)
	workbench = WORKBENCH_SCENE.instantiate() as Node3D
	if workbench == null:
		workbench = Node3D.new()
	workbench.name = "Workbench"
	haven_root.add_child(workbench)
	workbench.position = Vector3(-8.0, 0.0, 0.0)
	workbench.global_position = Grounding.ground_world(island, workbench.global_position, 0.0)
	workbench.add_child(_prompt_node("WorkbenchPrompt", "HAVEN WORKBENCH\n[E] BUILD / REPAIR", Vector3(0, 1.8, 0)))
	workbench.visible = false
	SolidWhenVisible.apply(haven_root)


func _refresh_structures() -> void:
	if not Catalog.is_claimed():
		return
	claim_marker.visible = false
	rest_marker.visible = true
	for prop: Node3D in [stash_chest, dispatch_board, workbench]:
		if prop and not prop.visible:
			prop.visible = true
			world.placement_pass.settle_prop(prop)
	for structure_id in Catalog.get_unlocked_structures():
		_place_structure(structure_id)


func _place_structure(structure_id: StringName) -> void:
	if structure_nodes.has(structure_id):
		return
	var node := Node3D.new()
	node.name = "Haven_%s" % String(structure_id)
	haven_root.add_child(node)
	match structure_id:
		&"pier":
			node.position = PIER_START
			_add_dock(node, PIER_SCENE, 4.0)
			_add_moorings(node)
		&"campfire":
			node.position = Vector3(2.0, 0.0, -3.0)
			if CAMP_SCENE:
				node.add_child(CAMP_SCENE.instantiate())
		&"flag":
			node.position = Vector3(-1.0, 0.0, 0.0)
			if FLAG_SCENE:
				var flag := FLAG_SCENE.instantiate() as Node3D
				flag.position = Vector3.UP * 4.6
				node.add_child(flag)
				node.add_child(MAST_SCENE.instantiate())
		&"second_berth":
			node.position = PIER_START + Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(SEAWARD_DEGREES)) * BERTH_SPACING
			_add_dock(node, BERTH_SCENE, 1.8)
		&"cookfire":
			node.position = Vector3(4.0, 0.0, -4.0)
			if CAMP_SCENE:
				node.add_child(CAMP_SCENE.instantiate())
		&"fence_stall":
			node.position = Vector3(-2.0, 0.0, -8.0)
			if STALL_SCENE:
				node.add_child(STALL_SCENE.instantiate())
		&"rumor_board":
			node.position = Vector3(0.5, 0.0, -5.0)
			if BOARD_SCENE:
				node.add_child(BOARD_SCENE.instantiate())
		&"battery":
			node.position = Vector3(1.0, 0.0, 6.0)
			if GUN_SCENE:
				var gun := GUN_SCENE.instantiate() as Node3D
				gun.position.y = 0.44  # its origin is the axle
				node.add_child(gun)
		&"repair_workshop":
			node.position = Vector3(-9.0, 0.0, -2.5)  # a bank rises behind it
			node.add_child(WORKSHOP_SCENE.instantiate())
		&"bell_tower":
			node.position = Vector3(-8.0, 0.0, 4.5)
			node.add_child(TOWER_SCENE.instantiate())
	node.global_position = Grounding.ground_world(world.islands.get("skull_cove") as Island, node.global_position, 0.0)
	structure_nodes[structure_id] = node
	world.placement_pass.settle_prop(node)


## Pack dock sections end to end, from the beach (z = 0) out over the water. The
## pack's collision is one solid block up to the post tops, so the deck gets its own
## slab. Its landward edge slopes into the sand, because the player has no step-up.
func _add_dock(parent: Node3D, scene: PackedScene, width: float) -> void:
	parent.rotation_degrees.y = SEAWARD_DEGREES
	for index in int(DOCK_LENGTH / DOCK_SECTION_LENGTH):
		var section := scene.instantiate() as Node3D
		section.position = Vector3(0.0, DECK_RISE - PACK_DECK_HEIGHT, (index + 0.5) * DOCK_SECTION_LENGTH)
		world._disable_visual_collisions(section)
		parent.add_child(section)
	var deck := DOCK_SCRIPT.new() as StaticBody3D
	deck.position.y = DECK_RISE
	deck.setup(width, DOCK_LENGTH)
	parent.add_child(deck)


## Bollards along both edges of the pier, short of the landing at its head and without
## collision like the pack posts, with a fender hung outside each.
func _add_moorings(pier: Node3D) -> void:
	for side in [-1.0, 1.0]:
		for z in [9.0, 13.0]:
			var bollard := BOLLARD_SCENE.instantiate() as Node3D
			bollard.position = Vector3(side * 1.65, DECK_RISE, z)
			pier.add_child(bollard)
			var fender := FENDER_SCENE.instantiate() as Node3D
			fender.position = Vector3(side * 2.35, DECK_RISE - 1.1, z)
			pier.add_child(fender)


func _open_claim() -> void:
	dialogue_mode = &"claim"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(
		"DERELICT COVE — SKULL COVE",
		"A broken pier, a cold firepit, and a staff without colors. Free Captains respect captains who plant a flag and keep it.",
		"[Enter] Claim as your pirate haven",
	)


func _do_claim() -> void:
	if not Catalog.claim():
		_close()
		return
	_refresh_structures()
	Catalog.evaluate_unlocks()
	_refresh_structures()
	Events.checkpoint_requested.emit("Haven claimed")
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"HAVEN CLAIMED",
		"Your flag flies at Skull Cove. Rest, stash gold, and dispatch idle fleet ships from the board. Growth unlocks by deed — prizes, officers, verdicts.",
		"[Enter] Continue",
	)
	Events.toast_requested.emit("PIRATE HAVEN", "Skull Cove is yours")
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat:
		Heat.push_score_event(&"fort", "A pirate haven rises at Skull Cove")


func _rest() -> void:
	if is_instance_valid(world.player) and world.player.stats:
		world.player.stats.current_hp = world.player.stats.max_hp
		if "current_stamina" in world.player:
			world.player.current_stamina = world.player.max_stamina if "max_stamina" in world.player else 100.0
		if "current_breath" in world.player:
			world.player.current_breath = world.player.max_breath if "max_breath" in world.player else 20.0
	dialogue_mode = &"message"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message("HAVEN REST", "You sleep under your own flag. Health and breath restored.", "[Enter] Rise")


func _get_stash_sums() -> Vector2i:
	return Vector2i(GameState.gold, int(GameState.story_state.get_flag(&"haven_stash_gold", 0)))


func _install_lid() -> void:
	var library := AnimationLibrary.new()
	library.add_animation(&"open", preload("res://src/campaign/haven_lid.tres"))
	_lid_player = AnimationPlayer.new()
	_lid_player.name = "StashLid"
	_lid_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_lid_player.add_animation_library(&"", library)
	stash_chest.add_child(_lid_player)


func _open_stash() -> void:
	if _lid_player and dialogue_mode != &"stash":
		_lid_player.play(&"open", -1.0, 1.5)
	_stash_quote = _get_stash_sums()
	var purse := _stash_quote.x
	var gold := _stash_quote.y
	dialogue_mode = &"stash"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(
		"HAVEN STASH",
		"Stashed: %dG  •  Purse: %dG" % [gold, purse],
		"Deposit or withdraw.",
		[
			"1  DEPOSIT %dG" % mini(50, purse) if purse > 0 else "1  NO GOLD TO DEPOSIT",
			"2  WITHDRAW %dG" % mini(50, gold) if gold > 0 else "2  NOTHING TO WITHDRAW",
		],
	)


func _stash_deposit() -> void:
	var amount := mini(50, GameState.gold)
	if amount <= 0:
		return
	GameState.gold -= amount
	GameState.story_state.set_flag(&"haven_stash_gold", int(GameState.story_state.get_flag(&"haven_stash_gold", 0)) + amount)
	Events.gold_changed.emit(-amount)
	_open_stash()


func _stash_withdraw() -> void:
	var stash := int(GameState.story_state.get_flag(&"haven_stash_gold", 0))
	var amount := mini(50, stash)
	if amount <= 0:
		return
	GameState.gold += amount
	GameState.story_state.set_flag(&"haven_stash_gold", stash - amount)
	Events.gold_changed.emit(amount)
	_open_stash()


func _open_workbench() -> void:
	dialogue_mode = &"workbench"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_workbench_dialogue()


func _refresh_workbench_dialogue() -> void:
	var workshop_built := Catalog.structure_unlocked(Catalog.REPAIR_WORKSHOP)
	var bell_built := Catalog.structure_unlocked(Catalog.BELL_TOWER)
	var lines: Array[String] = ["Build with the salvage you raised, or repair your active hull."]
	if workshop_built:
		lines.append("Repair workshop: built. Repair damaged hull for 1 timber.")
	else:
		lines.append("Repair workshop: %s." % ("keel clamps ready — press 1 to build" if Catalog.can_build(Catalog.REPAIR_WORKSHOP) else "requires salvaged keel clamps from The Widow's Keel"))
	if bell_built:
		lines.append("Bell tower: built. Future fleet dispatches take 25% less time.")
	else:
		lines.append("Bell tower: %s." % ("bronze bell ready — press 2 to build" if Catalog.can_build(Catalog.BELL_TOWER) else "requires the bronze bell from The Bell Below"))
	var workshop_choice := "1  REPAIR ACTIVE SHIP — 1 TIMBER" if workshop_built else "1  BUILD REPAIR WORKSHOP"
	var bell_choice := "2  BELL TOWER BUILT" if bell_built else "2  BUILD BELL TOWER"
	dialogue_panel.show_message("HAVEN WORKBENCH", "\n".join(lines), "1 / 2 choose  •  Esc leave", [workshop_choice, bell_choice])


func _workbench_message(title: String, body: String, help: String) -> void:
	dialogue_mode = &"message"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(title, body, help)


func _workbench_workshop() -> void:
	if Catalog.structure_unlocked(Catalog.REPAIR_WORKSHOP):
		_repair_active_ship_with_timber()
		return
	if not Catalog.can_build(Catalog.REPAIR_WORKSHOP):
		_workbench_message("REPAIR WORKSHOP", "Salvage the keel clamps from The Widow's Keel before building the repair workshop.", "[Enter] Back")
		return
	Catalog.mark_built(Catalog.REPAIR_WORKSHOP)
	_place_structure(Catalog.REPAIR_WORKSHOP)
	step_out_of_workshop()
	Events.toast_requested.emit("HAVEN GROWS", "Repair Workshop")
	var lines: Array[String] = ["Keel clamps fitted; the repair workshop stands ready."]
	var ship := _registered_active_ship()
	if ship == null:
		lines.append("No registered active ship at anchor — hull restoration skipped.")
	else:
		var missing_hp := ship.stats.max_hp - ship.stats.current_hp
		ship.full_repair()
		Events.ship_repaired.emit(missing_hp)
		var active_id: StringName = world.get_active_fleet_ship_id()
		var fitted := _grant_reinforced_hull(ship, active_id)
		GameState.campaign_state.set_fleet_ship_condition(active_id, ship.stats.current_hp)
		GameState.sync_campaign_views()
		var log_line := "Skull Cove repair workshop restored the hull"
		if fitted:
			log_line += " and fitted a reinforced hull"
			Events.ship_upgraded.emit("reinforced_hull")
		Journal.record(log_line + ".")
		lines.append("Active ship restored to full hull." + (" Reinforced hull fitted." if fitted else " Hull slot not free — no module replaced."))
	_workbench_message("REPAIR WORKSHOP BUILT", "\n".join(lines), "[Enter] Continue")


## The workshop can go up around the captain, or load around him from an older save,
## and he cannot get out from between its bench and walls.
func step_out_of_workshop() -> void:
	var shop := structure_nodes.get(Catalog.REPAIR_WORKSHOP) as Node3D
	if shop == null or not is_instance_valid(world.player):
		return
	var local := shop.to_local(world.player.global_position)
	if absf(local.x) > 2.2 or absf(local.z) > 1.7 or absf(local.y) > 2.0:
		return
	var island := world.islands.get("skull_cove") as Island
	world.player.global_position = Grounding.ground_world(island, haven_root.to_global(BENCH_FRONT), 0.0) + Vector3.UP * 0.1


func _workbench_bell_tower() -> void:
	if not Catalog.can_build(Catalog.BELL_TOWER):
		var body := "The bronze bell is already hung." if Catalog.structure_unlocked(Catalog.BELL_TOWER) else "Raise the bronze bell from The Bell Below before building the bell tower."
		_workbench_message("BELL TOWER", body, "[Enter] Back")
		return
	Catalog.mark_built(Catalog.BELL_TOWER)
	_place_structure(Catalog.BELL_TOWER)
	Events.toast_requested.emit("HAVEN GROWS", "Bell Tower")
	_workbench_message("BELL TOWER BUILT", "The bronze bell hangs over Skull Cove. Future fleet dispatches take 25% less time.", "[Enter] Continue")


func _registered_active_ship() -> Ship:
	if world == null or not is_instance_valid(world.player_ship):
		return null
	if world.player_ship == world.commandeered_prize:
		return null
	return world.player_ship as Ship


func _grant_reinforced_hull(ship: Ship, active_ship_id: StringName) -> bool:
	if not ship.can_install_module(&"reinforced_hull"):
		return false
	if not ship.install_module(&"reinforced_hull"):
		return false
	GameState.campaign_state.install_fleet_ship_module(active_ship_id, &"reinforced_hull")
	if active_ship_id == &"starter_sloop" and &"reinforced_hull" not in GameState.campaign_state.installed_ship_modules:
		GameState.campaign_state.installed_ship_modules.append(&"reinforced_hull")
	return true


func _ship_damaged(ship: Ship) -> bool:
	return ship.stats.current_hp < ship.stats.max_hp or ship.breach_count > 0 or ship.flood_level > 0.0


func _repair_active_ship_with_timber() -> void:
	var ship := _registered_active_ship()
	if ship == null:
		_workbench_message("REPAIR WORKSHOP", "No registered active ship at anchor.", "[Enter] Back")
		return
	if not _ship_damaged(ship):
		_workbench_message("REPAIR WORKSHOP", "The active ship's hull is already sound.", "[Enter] Back")
		return
	if not GameState.has_item("timber"):
		_workbench_message("REPAIR WORKSHOP", "Repairing the hull needs 1 timber.", "[Enter] Back")
		return
	GameState.remove_item("timber", 1)
	var missing_hp := ship.stats.max_hp - ship.stats.current_hp
	ship.full_repair()
	Events.ship_repaired.emit(missing_hp)
	var active_id: StringName = world.get_active_fleet_ship_id()
	GameState.campaign_state.set_fleet_ship_condition(active_id, ship.stats.current_hp)
	Journal.record("Skull Cove repair workshop restored the hull for 1 timber.")
	_workbench_message("HULL REPAIRED", "Spent 1 timber. Active ship restored to full hull.", "[Enter] Continue")


func _open_dispatch() -> void:
	# Collect ready first.
	var ready := _ready_dispatch_reports()
	if not ready.is_empty():
		dialogue_mode = &"dispatch_collect"
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		dialogue_panel.show_message("DISPATCH RETURNS", "\n".join(ready), "[Enter] Collect all ready runs")
		return
	var fleet: Array[StringName] = GameState.campaign_state.get_owned_fleet_ship_ids()
	var active: StringName = GameState.campaign_state.active_prize_ship
	if active == &"":
		active = &"starter_sloop"
	var choices: Array[String] = []
	_route_ids.clear()
	var body_lines: Array[String] = ["Send idle hulls on timed runs. Escort a merchant brig to bring home captured crews."]
	var index := 0
	for ship_id in fleet:
		if ship_id == active:
			continue
		if _is_ship_dispatched(ship_id):
			body_lines.append("%s still outbound…" % String(ship_id))
			continue
		if GameState.story_state.get_flag(StringName("haven_rescue_%s" % ship_id), false):
			continue
		index += 1
		if index > 9:
			break
		choices.append("%d  %s" % [index, String(ship_id).replace("_", " ").capitalize()])
		_route_ids.append(ship_id) # reuse as ship list then route
	if choices.is_empty():
		dialogue_mode = &"message"
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var hint := "No idle hulls available. Capture prizes or leave a ship at anchorage."
		if GameState.story_state.get_flag(&"haven_rescue_lead", "") != "":
			hint = "Escort a brig between Port Royal and Mansion Isle to bring home the missing hands."
		var body := "\n".join(body_lines)
		if not body.is_empty():
			body += "\n\n" + hint
		else:
			body = hint
		dialogue_panel.show_message("FLEET DISPATCH", body, "[Enter] Leave")
		return
	# Store ship pick list in _route_ids temporarily
	dialogue_mode = &"dispatch_pick_ship"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_dispatch_ship_options = _route_ids.duplicate()
	dialogue_panel.show_message("FLEET DISPATCH — PICK SHIP", "\n".join(body_lines), "Choose a hull to send.", choices)


var _dispatch_ship_options: Array[StringName] = []


func _pick_dispatch_ship(index: int) -> void:
	if index < 0 or index >= _dispatch_ship_options.size():
		return
	_dispatch_ship = _dispatch_ship_options[index]
	_route_ids.clear()
	var choices: Array[String] = []
	var routes := Catalog.get_routes()
	for i in routes.size():
		var route: Dictionary = routes[i]
		_route_ids.append(StringName(route.id))
		choices.append("%d  %s" % [i + 1, String(route.title)])
	dialogue_mode = &"dispatch_pick_route"
	dialogue_panel.show_message(
		"DISPATCH — %s" % String(_dispatch_ship).to_upper(),
		"Where does this hull sail?",
		"Trade safer; raid richer; fish calmer.",
		choices,
	)


func _send_dispatch(route_index: int) -> void:
	if route_index < 0 or route_index >= _route_ids.size() or _dispatch_ship == &"":
		_close()
		return
	var route_id := _route_ids[route_index]
	var route := Catalog.get_route(route_id)
	var hours := float(route.get("hours", 1.0)) * Catalog.dispatch_time_multiplier()
	var runs := int(GameState.story_state.get_flag(&"haven_dispatch_count", 0))
	var payload := {
		"ship_id": String(_dispatch_ship),
		"route_id": String(route_id),
		"returns_at": Time.get_unix_time_from_system() + hours * 12.0,
		"seed": hash("%s/%s/%d" % [_dispatch_ship, route_id, runs]),
		"collected": false,
	}
	GameState.story_state.set_flag(Catalog.dispatch_state_key(_dispatch_ship), payload)
	GameState.story_state.set_flag(&"haven_dispatch_count", int(GameState.story_state.get_flag(&"haven_dispatch_count", 0)) + 1)
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"SHIP SENT",
		"%s sails the %s. Return when the board shows ready." % [String(_dispatch_ship).replace("_", " "), String(route.get("title", route_id))],
		"[Enter] Leave",
	)
	_dispatch_ship = &""


func _bring_home(port: StringName, _item: String) -> void:
	var story := GameState.story_state
	var lead := String(story.get_flag(&"haven_rescue_lead", ""))
	if lead.is_empty():
		return
	story.story_flags.erase(StringName("haven_rescue_" + lead))
	story.story_flags.erase(&"haven_rescue_lead")
	for id in GameState.campaign_state.get_owned_fleet_ship_ids():
		if story.get_flag(StringName("haven_rescue_%s" % id), false):
			story.set_flag(&"haven_rescue_lead", String(id))
			break
	Events.toast_requested.emit("CREW RETURNED", "%s's missing hands were aboard the brig at %s." % [lead.capitalize(), String(port).capitalize()])


## A returned ship can sail again even while the report still waits at the board.
func is_ship_away(ship_id: StringName) -> bool:
	var data = GameState.story_state.get_flag(Catalog.dispatch_state_key(ship_id), {})
	return data is Dictionary and not data.get("collected", false) and float(data.get("returns_at", 0.0)) > Time.get_unix_time_from_system()


func _is_ship_dispatched(ship_id: StringName) -> bool:
	var raw = GameState.story_state.get_flag(Catalog.dispatch_state_key(ship_id), {})
	if not (raw is Dictionary) or (raw as Dictionary).is_empty():
		return false
	return not bool((raw as Dictionary).get("collected", true))


func _ready_dispatch_reports() -> Array[String]:
	var reports: Array[String] = []
	var now := Time.get_unix_time_from_system()
	for ship_id in GameState.campaign_state.get_owned_fleet_ship_ids():
		var key := Catalog.dispatch_state_key(ship_id)
		var raw = GameState.story_state.get_flag(key, {})
		if not (raw is Dictionary) or (raw as Dictionary).is_empty():
			continue
		var data: Dictionary = raw
		if bool(data.get("collected", false)):
			continue
		# Old process-relative deadlines cannot survive a restart. Let those return.
		if float(data.get("returns_at", 0.0)) > now:
			continue
		reports.append("%s READY — %s" % [String(ship_id), String(data.get("route_id", ""))])
	return reports


func _collect_ready() -> void:
	var now := Time.get_unix_time_from_system()
	var summary: Array[String] = []
	for ship_id in GameState.campaign_state.get_owned_fleet_ship_ids():
		var key := Catalog.dispatch_state_key(ship_id)
		var raw = GameState.story_state.get_flag(key, {})
		if not (raw is Dictionary) or (raw as Dictionary).is_empty():
			continue
		var data: Dictionary = raw
		if bool(data.get("collected", false)):
			continue
		if float(data.get("returns_at", 0.0)) > now:
			continue
		var seed_value := int(data.get("seed", hash(String(ship_id))))
		var record := GameState.campaign_state.get_fleet_ship_record(ship_id)
		var hp_frac := 1.0
		if int(record.get("current_hp", -1)) >= 0:
			var max_hp := int(LegendaryShipCatalog.get_ship(ship_id).get("max_hp", 0))
			if max_hp > 0:
				hp_frac = clampf(float(record.current_hp) / max_hp, 0.0, 1.0)
		var crew_n := 1
		var result := Catalog.resolve_dispatch(StringName(data.get("route_id", "")), hp_frac, crew_n, seed_value)
		data["collected"] = true
		data["result"] = result
		GameState.story_state.set_flag(key, data)
		if bool(result.get("success", false)):
			var gold := int(result.get("gold", 0))
			GameState.gold += gold
			Events.gold_changed.emit(gold)
			var goods := String(result.get("goods", ""))
			if not goods.is_empty():
				GameState.add_item(goods, 1)
			summary.append("%s: +%dG (%s)" % [String(ship_id), gold, goods])
		elif String(result.get("outcome", "")) == "captured":
			GameState.story_state.set_flag(StringName("haven_rescue_%s" % String(ship_id)), true)
			GameState.story_state.set_flag(&"haven_rescue_lead", String(ship_id))
			summary.append("%s crew taken. Escort a merchant brig between Port Royal and Mansion Isle to rescue them." % String(ship_id))
		else:
			summary.append("%s failed: %s" % [String(ship_id), String(result.get("reason", ""))])
	dialogue_mode = &"message"
	dialogue_panel.show_message("DISPATCH COLLECTED", "\n".join(summary) if not summary.is_empty() else "Nothing ready.", "[Enter] Leave")


func _near(node: Node3D) -> bool:
	if not is_instance_valid(node) or not node.visible or not is_instance_valid(world.player):
		return false
	return world.player.global_position.distance_to(node.global_position) <= INTERACT_RANGE


func _prompt_node(node_name: String, text: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 16
	label.outline_size = 5
	label.no_depth_test = true
	label.text = text
	label.position = Vector3(0, 0.5, 0)
	root.add_child(label)
	return root


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "PirateHavenDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	if _lid_player and dialogue_mode == &"stash":
		_lid_player.play_backwards(&"open")
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
