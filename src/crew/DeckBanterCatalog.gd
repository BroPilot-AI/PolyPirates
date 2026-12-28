class_name DeckBanterCatalog
extends RefCounted

## Authored two-voice deck exchanges for named officers while under sail.
## Selection is pure so loyalty/event keys are unit-testable.

const EXCHANGES: Array[Dictionary] = [
	{"id": &"nell_nyx_powder", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"", "lines": [
		"Nell: Battery's dry as a sermon. Next prize, I want the powder first.",
		"Nyx: Next prize, you keep the gun deck. I keep the helm.",
	]},
	{"id": &"nell_nyx_quiet", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 30, "requires_flag": &"", "lines": [
		"Nell: You stare at empty water like it owes you a name.",
		"Nyx: It does. And it still won't pay.",
	]},
	{"id": &"coop_nell_stores", "a": &"coop_barrett", "b": &"nell_finch", "min_loyalty": 0, "requires_flag": &"", "lines": [
		"Coop: If Nell keeps firing for sport, we'll eat hardtack and pride.",
		"Nell: Pride keeps better than spoiled pork, cook.",
	]},
	{"id": &"coop_nyx_lime", "a": &"coop_barrett", "b": &"nyx_marrow", "min_loyalty": 20, "requires_flag": &"", "lines": [
		"Coop: Last lime's for the sick berth.",
		"Nyx: Last lime's for whoever stands the midnight watch. Choose.",
	]},
	{"id": &"nell_coop_mutiny_near", "a": &"nell_finch", "b": &"coop_barrett", "min_loyalty": 0, "requires_flag": &"crew_mutiny_pending", "lines": [
		"Nell: Hands are whispering. I can hear powder in it.",
		"Coop: Feed them or fight them. Empty bellies make brave fools.",
	]},
	{"id": &"nyx_coop_prize", "a": &"nyx_marrow", "b": &"coop_barrett", "min_loyalty": 0, "requires_flag": &"prize_registered", "lines": [
		"Nyx: That prize still smells of someone else's flag.",
		"Coop: So will the stew if I cook their salt beef. Waste not.",
	]},
	{"id": &"nell_nyx_heat", "a": &"nell_finch", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"high_heat", "lines": [
		"Nell: Navy glass is on us. I can feel the range.",
		"Nyx: Then load quiet and sail crooked.",
	]},
	{"id": &"coop_nell_good", "a": &"coop_barrett", "b": &"nell_finch", "min_loyalty": 40, "requires_flag": &"high_morality", "lines": [
		"Coop: Ports still tip their hats. Don't spend that cheaply.",
		"Nell: Hats don't stop grapeshot. But I'll take the wine.",
	]},
	{"id": &"nyx_nell_evil", "a": &"nyx_marrow", "b": &"nell_finch", "min_loyalty": 0, "requires_flag": &"low_morality", "lines": [
		"Nyx: They'll hang us with the same rope we sold them.",
		"Nell: Then we sell the rope thrice and keep the gold.",
	]},
	{"id": &"cutter_nyx_wind", "a": &"cutter_sails", "b": &"nyx_marrow", "min_loyalty": 0, "requires_flag": &"", "lines": [
		"Cutter: Wind's a liar today. She smiles and shears.",
		"Nyx: So do captains. Hold your course.",
	]},
	{"id": &"cutter_coop_galley", "a": &"cutter_sails", "b": &"coop_barrett", "min_loyalty": 10, "requires_flag": &"", "lines": [
		"Cutter: If the cook burns the fish again, the lookout will mutiny for flavor.",
		"Coop: Lookout can jump. I'll fry his boots.",
	]},
	{"id": &"nell_cutter_guns", "a": &"nell_finch", "b": &"cutter_sails", "min_loyalty": 0, "requires_flag": &"", "lines": [
		"Nell: Give me a beam wind and I'll give you a broadside poem.",
		"Cutter: Give me silence and I'll keep us off the reef.",
	]},
	{"id": &"coop_nyx_home", "a": &"coop_barrett", "b": &"nyx_marrow", "min_loyalty": 50, "requires_flag": &"", "lines": [
		"Coop: This deck's starting to feel like a kitchen that floats.",
		"Nyx: Don't get soft. Homes burn same as ships.",
	]},
	{"id": &"nyx_nell_memory", "a": &"nyx_marrow", "b": &"nell_finch", "min_loyalty": 25, "requires_flag": &"storm_brig", "lines": [
		"Nyx: When you remember the wreck, remember who held the line.",
		"Nell: I remember powder. The rest is still fog.",
	]},
]


static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in EXCHANGES:
		result.append(entry.duplicate(true))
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
			return entry.duplicate(true)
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
