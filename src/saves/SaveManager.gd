class_name SaveManager extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_EXT: String = ".tres"
const CAMPAIGN_STATE_SCRIPT := preload("res://src/campaign/CampaignState.gd")
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")
## Up to 1.1 the game also saved ships that were going down. Those must not load as already sinking.
const MIN_LOADED_HULL := 0.25
## Water in the hold, of 100. More would sink her before the captain can bail.
const MAX_LOADED_FLOOD := 50.0
## Autosaves live in slots 0 to 7, newest first.
const AUTOSAVE_COUNT := 8
const PAUSE_REASON := "Paused"
const TEMP_PATH := SAVE_DIR + "new_autosave" + SAVE_EXT


func _slot_path(slot: int) -> String:
	return SAVE_DIR + "slot_" + str(slot) + SAVE_EXT


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func save_game(slot: int) -> void:
	var data := build_save_data()
	# Every production caller does SaveManager.new() without parenting it, so
	# _ready() never runs and the save directory never exists on a fresh install.
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var err := ResourceSaver.save(data, SAVE_DIR + "slot_" + str(slot) + SAVE_EXT)
	if err == OK:
		Events.game_saved.emit(slot)
	else:
		push_error("Save slot %d failed: %s" % [slot, error_string(err)])


func build_save_data() -> SaveData:
	var data := SaveData.new()
	data.format = SaveData.FORMAT
	data.complete = true
	data.gold = GameState.gold
	data.player_level = GameState.player_level
	data.player_xp = GameState.player_xp
	data.stat_ranks = GameState.stat_ranks.duplicate()
	data.current_island = GameState.current_island
	data.active_quests = GameState.active_quests.duplicate()
	data.completed_quests = GameState.completed_quests.duplicate()
	data.reputation = GameState.reputation.duplicate()
	data.discovered_islands = GameState.discovered_islands.duplicate()
	data.voyage = GameState.voyage
	data.world_time = GameState.world_time
	data.morality = GameState.story_state.morality
	for memory_id in GameState.story_state.unlocked_memories:
		data.unlocked_memories.append(String(memory_id))
	data.story_flags = GameState.story_state.story_flags.duplicate(true)
	data.campaign_reputation = GameState.campaign_state.reputation.duplicate(true)
	data.campaign_quest_stages = GameState.campaign_state.quest_stages.duplicate(true)
	data.campaign_quest_objective_progress = GameState.campaign_state.quest_objective_progress.duplicate(true)
	for quest_id in GameState.campaign_state.completed_quests:
		data.campaign_completed_quests.append(String(quest_id))
	for module_id in GameState.campaign_state.installed_ship_modules:
		data.installed_ship_modules.append(String(module_id))
	data.shipyard_unlocked = GameState.campaign_state.shipyard_unlocked
	for lesson_id in GameState.campaign_state.completed_lessons:
		data.completed_lessons.append(String(lesson_id))
	data.onboarding_complete = GameState.campaign_state.onboarding_complete
	data.active_treasure_map = String(GameState.campaign_state.active_treasure_map)
	for map_id in GameState.campaign_state.completed_treasures:
		data.completed_treasures.append(String(map_id))
	for prize_id in GameState.campaign_state.owned_prize_ships:
		data.owned_prize_ships.append(String(prize_id))
	data.active_prize_ship = String(GameState.campaign_state.active_prize_ship)
	data.fleet_ship_records = GameState.campaign_state.fleet_ship_records.duplicate(true)
	data.navy_heat = GameState.campaign_state.navy_heat
	data.livelihood_xp = GameState.campaign_state.livelihood_xp.duplicate(true)
	data.livelihood_catches = GameState.campaign_state.livelihood_catches.duplicate(true)
	data.lawful_cycles = GameState.campaign_state.lawful_cycles
	data.island_owners = GameState.campaign_state.island_owners.duplicate(true)
	data.war_strength_bonus = GameState.campaign_state.war_strength_bonus.duplicate(true)
	data.war_ticks_completed = GameState.campaign_state.war_ticks_completed
	data.timestamp = Time.get_datetime_string_from_system()

	if GameState.player_ref:
		var p: Player = GameState.player_ref as Player
		data.current_hp = p.stats.current_hp
		data.max_hp = p.stats.max_hp
		data.player_position = p.global_position
		data.player_breath = p.current_breath
		data.player_stamina = p.stats.current_stamina
		data.equipment = p.inventory.equipment.duplicate()
		data.gun_loads = p.animation_controller.get_gun_loads()
		data.drawn_weapon = "" if p.animation_controller.weapon_mode == &"unarmed" else String(p.get_equipped_weapon_id())

	if GameState.ship_ref:
		var s: Ship = GameState.ship_ref as Ship
		data.ship_hp = s.stats.current_hp
		data.ship_position = s.global_position
		data.ship_heading = s.rotation.y
		data.ship_breaches = s.breach_count
		data.ship_flood = s.flood_level
		data.ship_rig_damage = s.get_damage_stage()
		data.ship_fire = s.get_fire_size()
		data.ship_sail = s.current_sail
		data.ship_broadside = s.active_broadside
		data.ship_reloads = s.get_reloads()
		data.player_aboard = s.is_player_controlled
		data.ship_anchored = s.is_anchored
		data.ship_port = s.current_port_id
		var dinghy_director := s.get_tree().get_first_node_in_group(DinghyDirector.GROUP) as DinghyDirector
		if dinghy_director != null:
			data.dinghy = dinghy_director.get_save_state()
		var harbor_craft := s.get_tree().get_first_node_in_group(HarborCraftDirector.GROUP) as HarborCraftDirector
		if harbor_craft != null:
			data.harbor_launch = harbor_craft.get_save_state()
		var keeper := s.get_tree().get_first_node_in_group(CheckpointKeeper.GROUP) as CheckpointKeeper
		if keeper != null:
			data.at_sea = keeper.at_sea
			var others: Dictionary = keeper.world.get_other_ships()
			for id: StringName in others:
				data.other_ships[String(id)] = others[id].get_condition()
			data.story_ships = keeper.world.get_story_ships()
		if s.get("is_captured") == true and s.get("is_registered") == false:
			data.commandeered_prize_id = String(s.get("prize_id"))
		for other in s.get_tree().get_nodes_in_group(Ship.GROUP):
			if other != s and other.get("is_captured") == true and other.get("is_registered") == false:
				data.left_prizes[String(other.get("prize_id"))] = other.global_position

	for stack in GameState.get_inventory().items:
		data.inventory_items.append({"item_id": stack.item_id, "quantity": stack.quantity})
	return data


func load_game(slot: int) -> bool:
	var data := get_save_info(slot)
	if not data:
		return false

	if slot > 0 and slot < AUTOSAVE_COUNT:
		# The one you play on from is the newest again: Continue and the death screen load slot 0.
		var err := DirAccess.rename_absolute(_slot_path(slot), TEMP_PATH)
		if err != OK:
			push_error("Autosave rotation failed for slot %d: %s" % [slot, error_string(err)])
			return false
		if not _put_first(slot):
			push_error("Autosave rotation failed for slot %d" % slot)
			return false

	if not apply_save_data(data):
		return false
	Events.game_loaded.emit(slot)
	return true


func apply_save_data(data: SaveData) -> bool:
	if not apply_global_save_data(data):
		return false
	if apply_node_save_data(data):
		GameState.pending_node_save_data = null
	else:
		GameState.pending_node_save_data = data
	return true


func _campaign_from_save(data: SaveData) -> CampaignState:
	var campaign := CAMPAIGN_STATE_SCRIPT.new()
	campaign.reputation = data.campaign_reputation.duplicate(true)
	campaign.ensure_factions()
	campaign.quest_stages.clear()
	for quest_id in data.campaign_quest_stages.keys():
		campaign.quest_stages[StringName(quest_id)] = StringName(data.campaign_quest_stages[quest_id])
	campaign.quest_objective_progress = data.campaign_quest_objective_progress.duplicate(true)
	for quest_id in data.campaign_completed_quests:
		campaign.completed_quests.append(StringName(quest_id))
	for module_id in data.installed_ship_modules:
		campaign.installed_ship_modules.append(StringName(module_id))
	campaign.shipyard_unlocked = data.shipyard_unlocked
	for lesson_id in data.completed_lessons:
		campaign.completed_lessons.append(StringName(lesson_id))
	campaign.onboarding_complete = data.onboarding_complete
	campaign.active_treasure_map = StringName(data.active_treasure_map)
	for map_id in data.completed_treasures:
		campaign.completed_treasures.append(StringName(map_id))
	for prize_id in data.owned_prize_ships:
		campaign.owned_prize_ships.append(StringName(prize_id))
	campaign.active_prize_ship = StringName(data.active_prize_ship)
	campaign.fleet_ship_records = data.fleet_ship_records.duplicate(true)
	campaign.navy_heat = clampi(data.navy_heat, 0, 100)
	campaign.livelihood_xp = data.livelihood_xp.duplicate(true)
	campaign.livelihood_catches = data.livelihood_catches.duplicate(true)
	campaign.lawful_cycles = maxi(data.lawful_cycles, 0)
	campaign.island_owners = data.island_owners.duplicate(true) if data.island_owners else {}
	campaign.war_strength_bonus = data.war_strength_bonus.duplicate(true) if data.war_strength_bonus else {}
	campaign.war_ticks_completed = maxi(data.war_ticks_completed, 0)
	return campaign


func apply_global_save_data(data: SaveData) -> bool:
	if not _valid_progress(data):
		return false
	var campaign := _campaign_from_save(data)
	if campaign == null:
		return false
	GameState.gold = data.gold
	# Saves from before levels worked hold XP but always say level 1.
	GameState.player_level = CaptainProgress.level_for_xp(data.player_xp)
	GameState.player_xp = data.player_xp
	GameState.stat_ranks = data.stat_ranks.duplicate()
	GameState.current_island = data.current_island
	GameState.active_quests = data.active_quests.duplicate()
	GameState.completed_quests = data.completed_quests.duplicate()
	GameState.reputation = data.reputation.duplicate()
	GameState.discovered_islands = data.discovered_islands.duplicate()
	GameState.voyage = data.voyage
	# A resumed pause is ours. Other pauses may contain progress ahead of this checkpoint.
	GameState.has_session_pause = data.reason == PAUSE_REASON
	GameState.world_time = data.world_time
	GameState.story_state.morality = data.morality
	GameState.story_state.unlocked_memories.clear()
	for memory_id in data.unlocked_memories:
		GameState.story_state.unlocked_memories.append(StringName(memory_id))
	GameState.story_state.story_flags = data.story_flags.duplicate(true)
	GameState.campaign_state = campaign
	PrizeCaptainOutcomes.settle_nyx()
	GameState.sync_campaign_views()

	var items: Array[ItemStack] = []
	for entry in data.inventory_items:
		var stack := ItemStack.new()
		stack.item_id = entry.item_id
		stack.quantity = entry.quantity
		items.append(stack)
	GameState.get_inventory().items.assign(items)
	return true


func apply_node_save_data(data: SaveData) -> bool:
	var applied := false
	if is_instance_valid(GameState.player_ref):
		var player := GameState.player_ref as Player
		if player != null:
			player.stats.current_hp = maxi(data.current_hp, 1)
			player.stats.max_hp = data.max_hp
			player.global_position = data.player_position
			player.current_breath = minf(data.player_breath, player.max_breath) if data.player_breath >= 0.0 else player.max_breath
			if data.player_stamina >= 0:
				player.stats.restore_stamina(data.player_stamina)
			player.inventory.equipment = data.equipment.duplicate()
			player.animation_controller.restore_gun_loads(data.gun_loads)
			player.restore_weapon(data.drawn_weapon)
			applied = true

	if is_instance_valid(GameState.ship_ref):
		var ship := GameState.ship_ref as Ship
		if ship != null:
			ship.global_position = data.ship_position
			if is_finite(data.ship_heading):
				ship.rotation.y = data.ship_heading
			if ship.is_anchored != data.ship_anchored:
				ship.toggle_anchor()
			ship.current_sail = data.ship_sail
			# Only the first sloop: a prize gets her own modules from the fleet records.
			if ship.get("prize_id") == null:
				ship.restore_modules(GameState.campaign_state.installed_ship_modules)
			# After the modules: they change her strength and put new guns aboard.
			var is_old := data.format < SaveData.FORMAT
			ship.stats.current_hp = clampi(data.ship_hp, ceili(float(ship.stats.max_hp) * MIN_LOADED_HULL) if is_old else 1, ship.stats.max_hp)
			ship.restore_leaks(data.ship_breaches, minf(data.ship_flood, MAX_LOADED_FLOOD) if is_old else data.ship_flood)
			ship.restore_battery(data.ship_broadside, data.ship_reloads)
			if is_instance_valid(ship.damage_presentation):
				ship.damage_presentation.restore(data.ship_rig_damage, data.ship_fire)
			applied = true
	return applied


func apply_pending_node_save_data() -> bool:
	var data := GameState.pending_node_save_data as SaveData
	if data == null or not apply_node_save_data(data):
		return false
	GameState.pending_node_save_data = null
	return true



## Null when the file is damaged. One that was cut off can still load, with everything after
## the cut at its default, but then it has lost its last line (up to 1.1: the timestamp near its end).
func get_save_info(slot: int) -> SaveData:
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return null
	# Autosaves change slots, so a cached copy could be the wrong one.
	var data := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveData
	if data == null or data.timestamp.is_empty() or (data.format >= SaveData.FORMAT and not data.complete):
		return null
	return data if _valid_progress(data) else null


# Validate before the picker, Continue or death can promote a broken save.
func _valid_progress(data: SaveData) -> bool:
	if data == null:
		return false
	for key in data.campaign_quest_stages:
		var stage = data.campaign_quest_stages[key]
		if not (key is String or key is StringName) or String(key).is_empty():
			return false
		if not (stage is String or stage is StringName) or String(stage).is_empty():
			return false
	for entry in data.inventory_items:
		if not entry is Dictionary or not entry.get("item_id") is String or not _known_item(entry.item_id):
			return false
		if not entry.get("quantity") is int or entry.quantity <= 0:
			return false
	return true


func _known_item(id: String) -> bool:
	if id.is_empty():
		return false
	if not ItemDatabase.get_item(id).is_empty():
		return true
	# Some map rewards, including the ledger stone, have no shop entry.
	for treasure in TreasureCatalog.MAPS.values():
		if treasure.get("loot_item") == id:
			return true
	return false


func delete_save(slot: int) -> void:
	var path := SAVE_DIR + "slot_" + str(slot) + SAVE_EXT
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(SAVE_DIR + "slot_" + str(slot) + SAVE_EXT)


func get_slot_count() -> int:
	var dir := DirAccess.open(SAVE_DIR)
	if not dir:
		return 0
	var count := 0
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.ends_with(SAVE_EXT) and file_name.begins_with("slot_"):
			count += 1
		file_name = dir.get_next()
	return count


## Returns whether the save is on the disk as the newest one.
func autosave(reason: String = "Autosave") -> bool:
	# Pausing on the death screen must not replace the checkpoint with a dead captain.
	if is_instance_valid(GameState.player_ref) and GameState.player_ref.stats.current_hp <= 0:
		return false
	var data := build_save_data()
	data.reason = reason
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var err := ResourceSaver.save(data, TEMP_PATH)
	if err != OK:
		push_error("Autosave failed: %s" % error_string(err))
		return false
	if not _put_first(_slot_to_replace(reason)):
		push_error("Autosave failed: the save files could not be moved")
		return false
	if reason == PAUSE_REASON:
		GameState.has_session_pause = true
	Events.game_saved.emit(0)
	return true


## Pausing often must not push the checkpoints out, so reuse the current session’s pause.
func _slot_to_replace(reason: String) -> int:
	for slot in AUTOSAVE_COUNT:
		if not slot_exists(slot):
			return slot
		if reason == PAUSE_REASON and GameState.has_session_pause:
			var data := get_save_info(slot)
			if data != null and data.reason == PAUSE_REASON and data.voyage == GameState.voyage:
				return slot
	return AUTOSAVE_COUNT - 1


## Moves the file at TEMP_PATH to slot 0; slots before `last` move one back and `last` is overwritten.
## A file that will not move ends it: the new one then takes the free slot, so none is lost.
func _put_first(last: int) -> bool:
	for slot in range(last, 0, -1):
		if slot_exists(slot - 1) and DirAccess.rename_absolute(_slot_path(slot - 1), _slot_path(slot)) != OK:
			DirAccess.rename_absolute(TEMP_PATH, _slot_path(slot))
			return false
	return DirAccess.rename_absolute(TEMP_PATH, _slot_path(0)) == OK


## -1 when there is no save that can be read.
func newest_readable_slot() -> int:
	for slot in AUTOSAVE_COUNT:
		if get_save_info(slot) != null:
			return slot
	return -1


## A death must not carry on another captain's voyage. -1 when this one has no save.
func newest_slot_of_this_voyage() -> int:
	for slot in AUTOSAVE_COUNT:
		var data := get_save_info(slot)
		if data != null and data.voyage == GameState.voyage:
			return slot
	return -1


## A damaged newest file must not hide the older ones.
func load_autosave() -> bool:
	return load_game(newest_readable_slot())


func load_into_new_scene(slot: int, tree: SceneTree) -> bool:
	if not load_game(slot):
		return false
	GameState.pending_node_save_data = get_save_info(0)
	tree.paused = false
	tree.change_scene_to_file("res://src/main.tscn")
	return true
