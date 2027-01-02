class_name TownCrierCatalog
extends RefCounted

## Pure line selection for Port Royal and Tortuga town criers.

const GENERIC_LINES: Array[StringName] = [&"generic_lines", &"generic_lines_2", &"generic_lines_3"]


static func choose_line(
	score_events: Array,
	morality_tier: StringName,
	heat_stars: int,
	held_forts: int,
	seed_value: int,
) -> String:
	var pool: Array[String] = []
	for cue in GENERIC_LINES:
		pool.append(VoyageDialogue.line(cue).text)
	if heat_stars >= 2:
		pool.append(VoyageDialogue.line(&"crier_hear_ye_a_wanted").text % heat_stars)
	if heat_stars >= 4:
		pool.append(VoyageDialogue.line(&"crier_the_crown_s_net").text)
	if morality_tier == &"virtuous" or morality_tier == &"honorable":
		pool.append(VoyageDialogue.line(&"crier_hear_ye_a_captain").text)
	if morality_tier == &"ruthless" or morality_tier == &"dreaded":
		pool.append(VoyageDialogue.line(&"crier_hear_ye_dread_follows").text)
	if held_forts > 0:
		pool.append(VoyageDialogue.line(&"crier_hear_ye_a_fort").text)
	for event in score_events:
		if not (event is Dictionary):
			continue
		var kind := String(event.get("kind", ""))
		var line := String(event.get("line", ""))
		if line.is_empty():
			continue
		match kind:
			"crime":
				pool.append(VoyageDialogue.line(&"crier_hear_ye_witnessed_crime").text % line)
			"fort":
				pool.append(VoyageDialogue.line(&"crier_news").text % line)
			"prize":
				pool.append(VoyageDialogue.line(&"crier_hear_ye_legendary_prize").text % line)
			"mark":
				pool.append(VoyageDialogue.line(&"crier_hear_ye_a_captain_2").text % line)
			"hunter":
				pool.append(VoyageDialogue.line(&"crier_news").text % line)
			_:
				pool.append(VoyageDialogue.line(&"crier_news").text % line)
	if pool.is_empty():
		return VoyageDialogue.line(GENERIC_LINES[0]).text
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return pool[rng.randi_range(0, pool.size() - 1)]
