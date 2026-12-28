class_name EarnedMarksCatalog
extends RefCounted

## Authored permanent body marks. Identity, not punishment — no stat deltas.

const MARKS: Dictionary = {
	&"mark_drowned_scar": {
		"name": "Drowned Scar",
		"trigger": &"drowning",
		"desc": "Salt-white line from jaw to collar — the sea nearly kept you.",
		"look": &"look_salt",
		"hat": &"",
		"jewel": &"",
		"reactions": [
			"That drowned scar of yours — water still claims you, doesn't it?",
			"I've seen that mark on sailors the reef spat back.",
		],
	},
	&"mark_eyepatch": {
		"name": "Duel Eyepatch",
		"trigger": &"duel",
		"desc": "A dark patch earned when steel found you first.",
		"look": &"",
		"hat": &"hat_skull",
		"jewel": &"",
		"reactions": [
			"One eye is enough when the other learned the hard way.",
			"That patch tells a duel story no bard can improve.",
		],
	},
	&"mark_hook_hand": {
		"name": "Shark Hook",
		"trigger": &"shark",
		"desc": "A hooked prop on the off hand — the shark took more than pride.",
		"look": &"",
		"hat": &"",
		"jewel": &"jewel_pouch",
		"reactions": [
			"Your hook clinks like a threat and a promise.",
			"Shark marks never lie. Neither do the captains who wear them.",
		],
	},
	&"mark_weathered": {
		"name": "Weathered Hide",
		"trigger": &"sinking",
		"desc": "Sun-leathered skin from clinging to wreckage through a sinking.",
		"look": &"look_deep",
		"hat": &"",
		"jewel": &"",
		"reactions": [
			"You look like you swam a wreck home. Maybe you did.",
			"Weathered captains outlast pretty ones. The sea prefers leather.",
		],
	},
	&"mark_powder_scar": {
		"name": "Powder Burn",
		"trigger": &"cannon",
		"desc": "Gunpowder soot burned into brow and cheek.",
		"look": &"look_soot",
		"hat": &"",
		"jewel": &"",
		"reactions": [
			"Powder scars mean you stood too close to the glory.",
			"Cannon smoke leaves autographs. Yours is permanent.",
		],
	},
	&"mark_rope_burn": {
		"name": "Rope Burn",
		"trigger": &"near_death",
		"desc": "Rope-raw wrists — someone nearly hung a name on you.",
		"look": &"look_tanned",
		"hat": &"",
		"jewel": &"jewel_coins",
		"reactions": [
			"Rope burns heal wrong when the noose almost did its job.",
			"Folk notice wrists that remember a hanging tree.",
		],
	},
}


static func get_mark_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for mark_id in MARKS.keys():
		result.append(StringName(mark_id))
	return result


static func get_mark(mark_id: StringName) -> Dictionary:
	return (MARKS.get(mark_id, {}) as Dictionary).duplicate(true)


static func mark_count() -> int:
	return MARKS.size()


static func mark_for_trigger(trigger: StringName) -> StringName:
	for mark_id in MARKS.keys():
		if StringName(MARKS[mark_id].get("trigger", &"")) == trigger:
			return StringName(mark_id)
	return &""


static func get_owned_marks() -> Array[StringName]:
	var appearance: Dictionary = PlayerAppearance.get_appearance()
	var raw: Array = appearance.get("marks", []) as Array
	var result: Array[StringName] = []
	for entry in raw:
		result.append(StringName(entry))
	return result


static func has_mark(mark_id: StringName) -> bool:
	return mark_id in get_owned_marks()


static func can_offer(mark_id: StringName) -> bool:
	if mark_id == &"" or has_mark(mark_id):
		return false
	if bool(GameState.story_state.get_flag(StringName("mark_declined_%s" % String(mark_id)), false)):
		return false
	if bool(GameState.story_state.get_flag(StringName("mark_offered_%s" % String(mark_id)), false)):
		# Only one live offer window; director clears if declined/accepted.
		return false
	return get_owned_marks().size() < 6


static func accept_mark(mark_id: StringName) -> bool:
	if has_mark(mark_id):
		return false
	var entry := get_mark(mark_id)
	if entry.is_empty():
		return false
	if bool(GameState.story_state.get_flag(StringName("mark_declined_%s" % String(mark_id)), false)):
		return false
	var appearance: Dictionary = PlayerAppearance.get_appearance()
	var marks: Array = appearance.get("marks", []).duplicate()
	if not marks.has(String(mark_id)) and not marks.has(mark_id):
		marks.append(String(mark_id))
	appearance.marks = marks
	var look := StringName(entry.get("look", &""))
	if look != &"":
		appearance.look = look
		PlayerAppearance.grant(look)
	var hat := StringName(entry.get("hat", &""))
	if hat != &"":
		appearance.hat = hat
		PlayerAppearance.grant(hat)
	var jewel := StringName(entry.get("jewel", &""))
	if jewel != &"":
		appearance.jewel = jewel
		PlayerAppearance.grant(jewel)
	PlayerAppearance.set_appearance(appearance)
	GameState.story_state.set_flag(StringName("mark_earned_%s" % String(mark_id)), true)
	GameState.story_state.set_flag(StringName("mark_offered_%s" % String(mark_id)), false)
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat:
		Heat.push_score_event(&"mark", "Earned mark: %s" % String(entry.get("name", mark_id)))
	return true


static func decline_mark(mark_id: StringName) -> void:
	GameState.story_state.set_flag(StringName("mark_declined_%s" % String(mark_id)), true)
	GameState.story_state.set_flag(StringName("mark_offered_%s" % String(mark_id)), false)


static func begin_offer(mark_id: StringName) -> bool:
	if mark_id == &"" or has_mark(mark_id):
		return false
	if bool(GameState.story_state.get_flag(StringName("mark_declined_%s" % String(mark_id)), false)):
		return false
	if get_owned_marks().size() >= 6:
		return false
	GameState.story_state.set_flag(StringName("mark_offered_%s" % String(mark_id)), true)
	return true


static func reaction_for_marks(seed_value: int = 0) -> String:
	var owned := get_owned_marks()
	if owned.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else owned.size() * 17 + 3
	var mark_id: StringName = owned[rng.randi_range(0, owned.size() - 1)]
	var entry := get_mark(mark_id)
	var reactions: Array = entry.get("reactions", []) as Array
	if reactions.is_empty():
		return ""
	return String(reactions[rng.randi_range(0, reactions.size() - 1)])
