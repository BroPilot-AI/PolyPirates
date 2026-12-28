class_name SeaEncounterCatalog
extends RefCounted

## Authored open-water encounters. Pure rules so unit tests drive selection and
## consequences without a live ocean scene.

const ENCOUNTERS: Array[Dictionary] = [
	{
		"id": &"drifting_survivor",
		"title": "Drifting Survivor",
		"summary": "A half-swamped dinghy holds one sailor with a scrap of the past.",
		"weight": 3,
		"min_distance_from_port": 90.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"haul_aboard", "label": "HAUL ABOARD", "gold": 0, "morality": 5, "rep": {"islanders": 4}, "flag": &"encounter_survivor_saved"},
			{"id": &"take_scrap", "label": "TAKE THE SCRAP, LEAVE HIM", "gold": 35, "morality": -8, "heat": 5, "flag": &"encounter_survivor_abandoned"},
		],
		"story_line": "He whispers that a black sail still hunts the leeward lanes.",
	},
	{
		"id": &"burning_merchant",
		"title": "Burning Merchant",
		"summary": "A merchant hull smokes. Screams and cargo both still float.",
		"weight": 3,
		"min_distance_from_port": 100.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"rescue_crew", "label": "RESCUE THE CREW", "gold": 40, "morality": 8, "rep": {"merchants": 10}, "heat": -5},
			{"id": &"loot_holds", "label": "LOOT THE HOLDS", "gold": 120, "morality": -12, "rep": {"merchants": -14}, "heat": 18},
		],
		"story_line": "The smoke smells of sugar and powder.",
	},
	{
		"id": &"navy_pirate_skirmish",
		"title": "Skirmish On The Horizon",
		"summary": "Navy cutters and Free Captain sails trade shot mid-lane.",
		"weight": 2,
		"min_distance_from_port": 110.0,
		"night_ok": false,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"aid_navy", "label": "AID THE NAVY", "gold": 50, "morality": 2, "rep": {"navy": 12, "pirates": -10}, "heat": -8},
			{"id": &"aid_pirates", "label": "AID THE FREE CAPTAINS", "gold": 70, "morality": -2, "rep": {"pirates": 12, "navy": -12}, "heat": 10},
			{"id": &"pass_by", "label": "PASS BY", "gold": 0, "morality": 0},
		],
		"story_line": "Whoever you back will remember the silhouette of your flag.",
	},
	{
		"id": &"cargo_field",
		"title": "Floating Cargo Field",
		"summary": "Crates bob from a wreck that never made port.",
		"weight": 3,
		"min_distance_from_port": 80.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"salvage", "label": "LASH BOTH CRATES • TWO HOLD SPACES", "gold": 65, "morality": 0, "items": {"timber": 1, "cloth": 1}},
			{"id": &"mark_chart", "label": "MARK FOR THE HARBOR", "gold": 20, "morality": 4, "rep": {"merchants": 5}},
		],
		"story_line": "Some crates still bear the Merchant Compact seal.",
	},
	{
		"id": &"becalmed_rival",
		"title": "Becalmed Rival",
		"summary": "A named rival lies still in a windless pocket and challenges a race.",
		"weight": 2,
		"min_distance_from_port": 120.0,
		"night_ok": false,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"accept_race", "label": "MEET AT THE NARROWS", "gold": 0, "morality": 0},
			{"id": &"decline", "label": "DECLINE", "gold": 0, "morality": 1},
		],
		"story_line": "Captain Redwake points to the gold gate on your chart. Race east through three blue gates for a pennant.",
	},
	{
		"id": &"shark_frenzy",
		"title": "Shark Frenzy",
		"summary": "Fins circle a floating carcass. The water is not safe for a man overboard.",
		"weight": 2,
		"min_distance_from_port": 100.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": true,
		"choices": [
			{"id": &"steer_clear", "label": "STEER CLEAR", "gold": 0, "morality": 0},
			{"id": &"harvest_fins", "label": "HARVEST WHAT YOU CAN", "gold": 45, "morality": -4, "items": {"shark_meat": 1}},
		],
		"story_line": "The carcass might have been a sailor yesterday.",
	},
	{
		"id": &"message_bottle",
		"title": "Message In A Bottle",
		"summary": "A sealed bottle knocks against the hull with paper inside.",
		"weight": 2,
		"min_distance_from_port": 70.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": false,
		"choices": [
			{"id": &"read_chart", "label": "READ THE CHART", "gold": 15, "morality": 0, "flag": &"encounter_bottle_chart"},
			{"id": &"toss_back", "label": "TOSS IT BACK", "gold": 0, "morality": 1},
		],
		"story_line": "The scrap points east of a sandbar no chart names.",
	},
	{
		"id": &"pirate_hunter_probe",
		"title": "Hunter's Probe",
		"summary": "A lean black cutter cuts your wake and signals with one cold gun.",
		"weight": 1,
		"min_distance_from_port": 130.0,
		"night_ok": true,
		"day_ok": true,
		"storm_preferred": false,
		"requires_infamy": true,
		"choices": [
			{"id": &"show_guns", "label": "SHOW GUNS", "gold": 0, "morality": -2, "heat": 8, "flag": &"hunter_probe_defied"},
			{"id": &"run_silent", "label": "RUN SILENT", "gold": 0, "morality": 0, "heat": 3, "flag": &"hunter_probe_evaded"},
		],
		"story_line": "Someone is measuring you for a noose.",
	},
]


static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in ENCOUNTERS:
		result.append(entry.duplicate(true))
	return result


static func get_encounter(encounter_id: StringName) -> Dictionary:
	for entry in ENCOUNTERS:
		if entry.id == encounter_id:
			return entry.duplicate(true)
	return {}


static func encounter_count() -> int:
	return ENCOUNTERS.size()


static func can_roll(
	player_aboard: bool,
	distance_from_nearest_port: float,
	is_night: bool,
	story_blocking: bool,
	naval_combat_active: bool,
	cooldown_remaining: float,
) -> bool:
	if not player_aboard:
		return false
	if story_blocking or naval_combat_active:
		return false
	if cooldown_remaining > 0.0:
		return false
	if distance_from_nearest_port < 70.0:
		return false
	return true


static func choose_encounter(
	seed_value: int,
	last_id: StringName,
	distance_from_nearest_port: float,
	is_night: bool,
	is_storm: bool,
	infamy: bool,
) -> StringName:
	var pool: Array[Dictionary] = []
	var total_weight := 0
	for entry in ENCOUNTERS:
		if entry.id == last_id:
			continue
		if float(entry.get("min_distance_from_port", 0.0)) > distance_from_nearest_port:
			continue
		if is_night and not bool(entry.get("night_ok", true)):
			continue
		if not is_night and not bool(entry.get("day_ok", true)):
			continue
		if bool(entry.get("requires_infamy", false)) and not infamy:
			continue
		var weight := int(entry.get("weight", 1))
		if is_storm and bool(entry.get("storm_preferred", false)):
			weight += 2
		pool.append({"id": entry.id, "weight": weight})
		total_weight += weight
	if pool.is_empty() or total_weight <= 0:
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var roll := rng.randi_range(1, total_weight)
	for item in pool:
		roll -= int(item.weight)
		if roll <= 0:
			return StringName(item.id)
	return StringName(pool.back().id)


static func apply_choice(encounter_id: StringName, choice_index: int) -> Dictionary:
	var entry := get_encounter(encounter_id)
	if entry.is_empty():
		return {"success": false, "reason": "unknown_encounter"}
	var choices: Array = entry.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return {"success": false, "reason": "bad_choice"}
	var choice: Dictionary = choices[choice_index]
	var gold := int(choice.get("gold", 0))
	if gold != 0:
		GameState.gold += gold
		Events.gold_changed.emit(gold)
	var morality := int(choice.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, "Sea encounter: %s" % String(encounter_id))
	var heat := int(choice.get("heat", 0))
	if heat > 0:
		GameState.campaign_state.add_navy_heat(heat)
	elif heat < 0:
		GameState.campaign_state.reduce_navy_heat(-heat)
	var rep: Dictionary = choice.get("rep", {})
	for faction_key in rep.keys():
		var faction := StringName(faction_key)
		var amount := int(rep[faction_key])
		var value := GameState.campaign_state.modify_reputation(faction, amount)
		Events.reputation_changed.emit(String(faction), value)
	var items: Dictionary = choice.get("items", {})
	for item_id in items.keys():
		var qty := int(items[item_id])
		GameState.add_item(String(item_id), qty)
		Events.item_collected.emit(String(item_id), qty)
	var flag := StringName(choice.get("flag", &""))
	if flag != &"":
		GameState.story_state.set_flag(flag, true)
	GameState.story_state.set_flag(&"sea_encounter_last", String(encounter_id))
	GameState.story_state.set_flag(&"sea_encounter_last_choice", String(choice.get("id", "")))
	var count := int(GameState.story_state.get_flag(&"sea_encounter_count", 0)) + 1
	GameState.story_state.set_flag(&"sea_encounter_count", count)
	Events.sandbox_action.emit(&"sea_encounter", encounter_id, 1)
	Events.toast_requested.emit(String(entry.title).to_upper(), String(choice.get("label", "Resolved")))
	return {
		"success": true,
		"encounter_id": encounter_id,
		"choice_id": choice.get("id", &""),
		"gold": gold,
		"story_line": String(entry.get("story_line", "")),
	}
