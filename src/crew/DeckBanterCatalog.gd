class_name DeckBanterCatalog
extends RefCounted

## Authored two-voice deck exchanges for named officers while under sail.
## Selection is pure so loyalty/event keys are unit-testable.

const EXCHANGES: Array[Dictionary] = [
	{"id": &"nell_nyx_powder", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"", "cues": [&"deck_nell_nyx_powder", &"deck_nell_nyx_powder_2"]},
	{"id": &"nell_nyx_quiet", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 30, "requires_flag": &"", "cues": [&"deck_nell_nyx_quiet", &"deck_nell_nyx_quiet_2"]},
	{"id": &"coop_nell_stores", "a": &"coop_barrett", "b": &"nell_finch", "min_loyalty": 0, "requires_flag": &"", "cues": [&"deck_coop_nell_stores", &"deck_coop_nell_stores_2"]},
	{"id": &"coop_nyx_lime", "a": &"coop_barrett", "b": &"nyx_marrow", "min_loyalty": 20, "requires_flag": &"", "cues": [&"deck_coop_nyx_lime", &"deck_coop_nyx_lime_2"]},
	{"id": &"nell_coop_mutiny_near", "a": &"nell_finch", "b": &"coop_barrett", "min_loyalty": 0, "requires_flag": &"crew_mutiny_pending", "cues": [&"deck_nell_coop_mutiny_near", &"deck_nell_coop_mutiny_near_2"]},
	{"id": &"nyx_coop_prize", "a": &"nyx_marrow", "b": &"coop_barrett", "min_loyalty": 0, "requires_flag": &"prize_registered", "cues": [&"deck_nyx_coop_prize", &"deck_nyx_coop_prize_2"]},
	{"id": &"nell_nyx_heat", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"high_heat", "cues": [&"deck_nell_nyx_heat", &"deck_nell_nyx_heat_2"]},
	{"id": &"coop_nell_good", "a": &"coop_barrett", "b": &"nell_finch", "min_loyalty": 40, "requires_flag": &"high_morality", "cues": [&"deck_coop_nell_good", &"deck_coop_nell_good_2"]},
	{"id": &"nyx_nell_evil", "a": &"nyx_marrow", "b": &"nell_finch", "min_loyalty": 0, "requires_flag": &"low_morality", "cues": [&"deck_nyx_nell_evil", &"deck_nyx_nell_evil_2"]},
	{"id": &"cutter_nyx_wind", "a": &"cutter_sails", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"", "cues": [&"deck_cutter_nyx_wind", &"deck_cutter_nyx_wind_2"]},
	{"id": &"cutter_coop_galley", "a": &"cutter_sails", "b": &"coop_barrett", "min_loyalty": 10, "requires_flag": &"", "cues": [&"deck_cutter_coop_galley", &"deck_cutter_coop_galley_2"]},
	{"id": &"nell_cutter_guns", "a": &"nell_finch", "b": &"cutter_sails", "min_loyalty": 0, "requires_flag": &"", "cues": [&"deck_nell_cutter_guns", &"deck_nell_cutter_guns_2"]},
	{"id": &"coop_nyx_home", "a": &"coop_barrett", "b": &"nyx_marrow", "min_loyalty": 50, "requires_flag": &"", "cues": [&"deck_coop_nyx_home", &"deck_coop_nyx_home_2"]},
	{"id": &"nyx_nell_memory", "a": &"nyx_marrow", "b": &"nell_finch", "min_loyalty": 25, "requires_flag": &"storm_brig", "cues": [&"deck_nyx_nell_memory", &"deck_nyx_nell_memory_2"]},
]


static func _spoken(entry: Dictionary) -> Dictionary:
	var copy := entry.duplicate(true)
	var lines: Array[String] = []
	for cue: StringName in entry.cues:
		var line := VoyageDialogue.line(cue)
		lines.append("%s: %s" % [line.character, line.text])
	copy.lines = lines
	return copy


static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in EXCHANGES:
		result.append(_spoken(entry))
	return result


static func choose_exchange(
	recruited: Array,
	loyalty_by_id: Dictionary,
	flags: Dictionary,
	last_id: StringName,
	seed_value: int,
) -> StringName:
	var recruited_ids: Array[StringName] = []
	for raw in recruited:
		recruited_ids.append(StringName(raw))
	var pool: Array[Dictionary] = []
	for entry in EXCHANGES:
		if entry.id == last_id:
			continue
		var a := StringName(entry.a)
		var b := StringName(entry.b)
		if a not in recruited_ids or b not in recruited_ids:
			continue
		var min_loyalty := int(entry.get("min_loyalty", 0))
		var la := int(loyalty_by_id.get(a, 50))
		var lb := int(loyalty_by_id.get(b, 50))
		if la < min_loyalty or lb < min_loyalty:
			continue
		var req := StringName(entry.get("requires_flag", &""))
		if req != &"" and not bool(flags.get(req, false)):
			continue
		pool.append(entry)
	if pool.is_empty():
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return StringName(pool[rng.randi_range(0, pool.size() - 1)].id)


static func get_exchange(exchange_id: StringName) -> Dictionary:
	for entry in EXCHANGES:
		if entry.id == exchange_id:
			return _spoken(entry)
	return {}


static func build_context_flags(morality: int, navy_heat: int, mutiny_pending: bool, prize_registered: bool, storm_memory: bool) -> Dictionary:
	return {
		&"crew_mutiny_pending": mutiny_pending,
		&"prize_registered": prize_registered,
		&"high_heat": navy_heat >= 40,
		&"high_morality": morality >= 25,
		&"low_morality": morality <= -25,
		&"storm_brig": storm_memory,
	}
