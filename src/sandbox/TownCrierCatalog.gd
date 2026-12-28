class_name TownCrierCatalog
extends RefCounted

## Pure line selection for Port Royal and Tortuga town criers.

const GENERIC_LINES: Array[String] = [
	"Hear ye — fair winds and full holds!",
	"The Crown counts every favor and every offense!",
	"Rumors travel faster than cutters!",
]


static func choose_line(
	score_events: Array,
	morality_tier: StringName,
	heat_stars: int,
	held_forts: int,
	seed_value: int,
) -> String:
	var pool: Array[String] = []
	pool.append_array(GENERIC_LINES)
	if heat_stars >= 2:
		pool.append("Hear ye — a wanted captain walks these docks under %d stars!" % heat_stars)
	if heat_stars >= 4:
		pool.append("The Crown's net tightens! Report black sails to the fort!")
	if morality_tier == &"virtuous" or morality_tier == &"honorable":
		pool.append("Hear ye — a captain of uncommon mercy still sails these waters!")
	if morality_tier == &"ruthless" or morality_tier == &"dreaded":
		pool.append("Hear ye — dread follows a black name across the archipelago!")
	if held_forts > 0:
		pool.append("Hear ye — a fort has changed colors! Territory is not a rumor!")
	for event in score_events:
		if not (event is Dictionary):
			continue
		var kind := String(event.get("kind", ""))
		var line := String(event.get("line", ""))
		if line.is_empty():
			continue
		match kind:
			"crime":
				pool.append("Hear ye — witnessed crime: %s!" % line)
			"fort":
				pool.append("Hear ye — %s!" % line)
			"prize":
				pool.append("Hear ye — legendary prize news: %s!" % line)
			"mark":
				pool.append("Hear ye — a captain wears new scars: %s!" % line)
			"hunter":
				pool.append("Hear ye — %s!" % line)
			_:
				pool.append("Hear ye — %s!" % line)
	if pool.is_empty():
		return GENERIC_LINES[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return pool[rng.randi_range(0, pool.size() - 1)]
