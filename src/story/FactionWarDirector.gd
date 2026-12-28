class_name FactionWarDirector
extends Node

## Initiative 12 — cadence war tick that can flip island ownership without the
## player. Pure resolution lives in FactionWarCatalog; this node seeds state,
## advances time, applies flips, and surfaces HUD / crier feedback.
## Visible island banners update when ownership changes so the war is not
## only a chart/toast abstraction.

const Catalog := preload("res://src/story/FactionWarCatalog.gd")
const FortCatalog := preload("res://src/story/FortCaptureCatalog.gd")
const Loadout := preload("res://src/story/GarrisonLoadout.gd")
const FLAG_NAVY := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn")
const FLAG_PIRATE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn")
const FLAG_ISLANDER := preload("res://Assets/models/flags/flag_islander.tscn")
const MAST_SCENE := preload("res://Assets/models/flags/flag_mast.tscn")
## Islands where the usual spot beside the settlement is inside a building or prop.
const BANNER_OFFSETS := {
	&"mansion_isle": Vector3(16.0, 0.0, 6.0),
	&"fortaleza": Vector3(15.0, 0.0, 22.0),
	&"tortuga": Vector3(8.0, 0.0, 4.0),
	&"the_anvil": Vector3(5.0, 0.0, -2.0),
	&"cannibal_cay": Vector3(9.5, 0.0, 6.0),
}
const TICK_INTERVAL_SEC := 95.0

var world: WorldGame
var _timer: float = 0.0
var last_result: Dictionary = {}
## island_id string -> banner root Node3D
var island_banners: Dictionary = {}
## island_id string -> Array of ambient patrol CutlassPirates
var island_patrols: Dictionary = {}
var _last_turf_cycle: int = -1


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_seed_owners_from_data()
	# Traffic spawns before ownership is known, so recount it now.
	_refresh_sea_traffic()
	_refresh_all_banners()
	_refresh_all_patrols()
	if is_instance_valid(world.day_night):
		_last_turf_cycle = world.day_night.completed_cycles
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)
	if not Events.ship_sank.is_connected(_on_ship_sank):
		Events.ship_sank.connect(_on_ship_sank)


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	# Don't roll war during the opening.
	if bool(GameState.story_state.get_flag(&"opening_complete", false)) == false \
		and not bool(GameState.campaign_state.onboarding_complete):
		return
	_maybe_pay_turf_income()
	_timer += delta
	if _timer < TICK_INTERVAL_SEC:
		return
	_timer = 0.0
	advance_war_tick()


func _seed_owners_from_data() -> void:
	var data = null
	if is_instance_valid(world) and world.island_data != null:
		data = world.island_data
	else:
		data = load("res://src/world/island_data.tres")
	var defaults := Catalog.default_owners_from_island_data(data)
	GameState.campaign_state.ensure_island_owners(defaults)


func advance_war_tick(forced_seed: int = -1) -> Dictionary:
	_seed_owners_from_data()
	var owners: Dictionary = GameState.campaign_state.island_owners.duplicate(true)
	var fort_owners: Dictionary = _current_fort_owners()
	var bonuses: Dictionary = GameState.campaign_state.war_strength_bonus.duplicate(true)
	var tick: int = GameState.campaign_state.war_ticks_completed
	var seed: int = forced_seed if forced_seed >= 0 else 1337 + tick
	var result: Dictionary = Catalog.resolve_war_tick(owners, fort_owners, bonuses, tick, seed)
	GameState.campaign_state.war_ticks_completed = tick + 1
	last_result = result
	if bool(result.get("flipped", false)):
		var island_id: StringName = result.get("island_id", &"")
		var to_owner: StringName = result.get("to", &"neutral")
		var from_owner: StringName = result.get("from", &"neutral")
		TurfLedger.follow_island(island_id, from_owner, to_owner)
		hand_over_island(island_id, from_owner, to_owner)
	return result


func hand_over_island(island_id: StringName, from_owner: StringName, to_owner: StringName) -> void:
	GameState.campaign_state.set_island_owner(island_id, to_owner)
	if from_owner != to_owner:
		Events.regional_conflict.emit(island_id)
	_set_island_banner(island_id, to_owner)
	_set_island_patrol(island_id, to_owner)
	_announce_flip(island_id, from_owner, to_owner)
	_pulse_flip_feel()
	_refresh_sea_traffic()


func _current_fort_owners() -> Dictionary:
	var out := {}
	for fort_id in FortCatalog.get_fort_ids():
		out[String(fort_id)] = String(FortCatalog.resolve_owner_from_state(fort_id))
	return out


func _announce_flip(island_id: StringName, from_owner: StringName, to_owner: StringName) -> void:
	var island_name := String(island_id).replace("_", " ").capitalize()
	var from_name := _faction_label(from_owner)
	var to_name := _faction_label(to_owner)
	Events.toast_requested.emit(
		"TERRITORY SHIFTS",
		"%s falls from %s to %s — new colors on the mast" % [island_name, from_name, to_name]
	)
	# Feed the world-score / crier pipeline if present.
	if GameState.story_state != null:
		var events: Array = GameState.story_state.get_flag(&"world_score_events", [])
		if not (events is Array):
			events = []
		events = (events as Array).duplicate()
		events.append({
			"kind": "territory",
			"island": String(island_id),
			"from": String(from_owner),
			"to": String(to_owner),
			"line": "%s now flies %s colors." % [island_name, to_name],
		})
		# Cap ledger growth.
		while events.size() > 12:
			events.remove_at(0)
		GameState.story_state.set_flag(&"world_score_events", events)


func _refresh_all_banners() -> void:
	if not is_instance_valid(world) or world.islands.is_empty():
		return
	for island_id in world.islands.keys():
		var owner := GameState.campaign_state.get_island_owner(StringName(island_id))
		if owner == &"" or owner == &"neutral":
			var island := world.islands.get(island_id) as Island
			if is_instance_valid(island) and island.definition != null:
				owner = StringName(island.definition.faction_owner)
		_set_island_banner(StringName(island_id), owner)


func _refresh_all_patrols() -> void:
	for island_id in Catalog.PATROL_ISLANDS:
		var owner := GameState.campaign_state.get_island_owner(island_id)
		if owner == &"" or owner == &"neutral":
			var island := world.islands.get(String(island_id)) as Island if is_instance_valid(world) else null
			if is_instance_valid(island) and island.definition != null:
				owner = StringName(island.definition.faction_owner)
		_set_island_patrol(island_id, owner)


func _set_island_patrol(island_id: StringName, owner: StringName) -> void:
	var key := String(island_id)
	var prior: Array = island_patrols.get(key, [])
	for unit in prior:
		if is_instance_valid(unit):
			unit.queue_free()
	island_patrols[key] = []
	if not is_instance_valid(world) or not Catalog.is_war_faction(owner):
		return
	if not Catalog.PATROL_ISLANDS.has(island_id):
		return
	var island := world.islands.get(key) as Island
	if not is_instance_valid(island):
		return
	var GarrisonScene := load("res://src/enemies/CutlassPirate.tscn") as PackedScene
	if GarrisonScene == null:
		return
	var units: Array = []
	var count := 2
	if island.definition != null and bool(island.definition.is_minor):
		count = 1
	for i in count:
		var unit := GarrisonScene.instantiate() as Node
		if unit == null:
			continue
		if unit.has_method("apply_loadout"):
			unit.apply_loadout(owner, i)
		LandEncounterCast.dress_by_owner(unit, owner, i)
		unit.set_meta("war_patrol", true)
		unit.set_meta("garrison_island", island_id)
		world.add_child(unit)
		if unit is Node3D:
			var offset := Vector3(float(i) * 4.0 - 2.0, 0.0, 5.0 + float(i) * 2.0)
			var pos := island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
			pos += island.global_basis * offset
			(unit as Node3D).global_position = Grounding.ground_world(island, pos)
			unit.hold_post((unit as Node3D).global_position)
		units.append(unit)
	island_patrols[key] = units


func _pulse_flip_feel() -> void:
	if FeelPass and FeelPass.has_method("request_shake"):
		FeelPass.request_shake(0.22, 0.28)


func _refresh_sea_traffic() -> void:
	if not is_instance_valid(world):
		return
	var traffic := world.sea_traffic
	if is_instance_valid(traffic) and traffic.has_method("refresh_campaign_outcomes"):
		traffic.refresh_campaign_outcomes()


func _maybe_pay_turf_income() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.day_night):
		return
	var cycle: int = world.day_night.completed_cycles
	if cycle <= _last_turf_cycle:
		return
	_last_turf_cycle = cycle
	Events.regional_day.emit()
	var paid := pay_turf_income()
	if paid > 0:
		Events.toast_requested.emit("TURF INCOME", "+%dg from streets, islands and forts under your colors" % paid)


## Pure enough for tests: counts player holdings and pays gold once.
func pay_turf_income() -> int:
	_seed_owners_from_data()
	var owners: Dictionary = GameState.campaign_state.island_owners.duplicate(true)
	var fort_owners: Dictionary = _current_fort_owners()
	var minor_ids: Array = []
	if is_instance_valid(world):
		for island_id in world.islands.keys():
			var island := world.islands.get(island_id) as Island
			if is_instance_valid(island) and island.definition != null and bool(island.definition.is_minor):
				minor_ids.append(String(island_id))
	var gold: int = Catalog.turf_income_for_player(owners, fort_owners, minor_ids) + TurfLedger.daily_income()
	for district in TurfLedger.held_by(TurfLedger.PLAYER):
		gold += preload("res://src/turf/DistrictWatch.gd").bonus(district)
	if gold <= 0:
		return 0
	GameState.gold += gold
	Events.gold_changed.emit(gold)
	return gold


func _set_island_banner(island_id: StringName, owner: StringName) -> void:
	if not is_instance_valid(world):
		return
	var key := String(island_id)
	var existing: Node = island_banners.get(key)
	if is_instance_valid(existing):
		existing.queue_free()
		island_banners.erase(key)
	# No mast for pure neutral rock with nothing to claim.
	if owner == &"" or owner == &"neutral":
		return
	var island := world.islands.get(key) as Island
	if not is_instance_valid(island):
		return
	var root := Node3D.new()
	root.name = "WarBanner_%s" % key.to_pascal_case()
	root.set_meta("war_banner", true)
	root.set_meta("war_owner", String(owner))
	world.add_child(root)
	var center := island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
	# Slightly seaward of settlement so it reads from the water without blocking streets.
	var offset := Vector3(8.0, 0.0, 6.0)
	if island.definition != null and bool(island.definition.is_minor):
		offset = Vector3(3.0, 0.0, 2.0)
	offset = BANNER_OFFSETS.get(island_id, offset)
	var pos := center + offset
	if island.builder != null and island.builder.terrain_generator != null:
		pos = Grounding.ground_world(island, pos)
	else:
		pos.y = maxf(pos.y, 1.0)
	root.global_position = pos
	root.add_child(MAST_SCENE.instantiate())
	_attach_banner_visual(root, owner)
	island_banners[key] = root


func _attach_banner_visual(root: Node3D, owner: StringName) -> void:
	var flag: Node3D = null
	match owner:
		&"navy":
			flag = FLAG_NAVY.instantiate() as Node3D
		&"pirates", &"player":
			flag = FLAG_PIRATE.instantiate() as Node3D
		&"merchants":
			flag = _make_colored_banner(FortCatalog.OWNER_COLORS[&"merchants"])
		&"french":
			flag = Loadout.make_french_banner()
		&"islanders":
			flag = FLAG_ISLANDER.instantiate() as Node3D
		_:
			flag = _make_colored_banner(Color(0.75, 0.68, 0.39))
	if flag == null:
		flag = _make_colored_banner(Color(0.7, 0.7, 0.7))
	flag.name = "BannerMesh"
	root.add_child(flag)
	flag.position = Vector3(0.0, 4.5, 0.0)
	flag.scale = Vector3.ONE * 0.85


func _make_colored_banner(color: Color) -> Node3D:
	return Loadout.make_colored_flag(color)


func _faction_label(faction_id: StringName) -> String:
	match faction_id:
		&"navy":
			return "the Crown Navy"
		&"french":
			return "the French Colonial"
		&"pirates":
			return "the Free Captains"
		&"merchants":
			return "the Merchant Compact"
		&"islanders":
			return "the Islander Clans"
		&"player":
			return "your banner"
		&"neutral":
			return "no banner"
		_:
			return String(faction_id)


func _on_enemy_killed(enemy: Node, killer: Node) -> void:
	if not is_instance_valid(killer):
		return
	# Player (or player ship) kills weaken that garrison's faction and boost the player war thumb.
	var player_side := killer == GameState.player_ref or killer == GameState.ship_ref
	if not player_side and killer is Node and is_instance_valid(GameState.player_ref):
		player_side = GameState.player_ref.is_ancestor_of(killer) if GameState.player_ref is Node else false
	if not player_side:
		return
	var faction := &""
	if enemy != null and "garrison_owner" in enemy:
		faction = enemy.garrison_owner as StringName
	if faction == &"" or not Catalog.is_war_faction(faction):
		return
	GameState.campaign_state.add_war_strength(faction, -2)
	# Opportunistic boost to rival crown if any.
	var rival: StringName = GameState.campaign_state.CROWN_RIVALS.get(faction, &"") as StringName
	if rival != &"":
		GameState.campaign_state.add_war_strength(rival, 1)


## Ships also sink each other, so only the player's own fights count.
func _on_ship_sank(ship: Node) -> void:
	var traffic := ship as SeaTrafficShip
	if traffic == null or not traffic.provoked or not Catalog.is_war_faction(traffic.faction_id):
		return
	GameState.campaign_state.add_war_strength(traffic.faction_id, -3)
