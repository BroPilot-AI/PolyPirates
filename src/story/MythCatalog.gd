class_name MythCatalog
extends RefCounted

## Rumor-driven mysteries. Never chart-marked until solved.

const MYSTERIES: Dictionary = {
	&"siren_cove": {
		"title": "Siren Cove",
		"rumor": "At night, glass sandbars sing — pretty enough to drown for.",
		"site": &"glass_sandbar",
		"payoff": "siren_pearl",
		"stages": [&"rumor", &"heard_song", &"resolved"],
	},
	&"cursed_doubloon": {
		"title": "The Returning Doubloon",
		"rumor": "A gold coin that will not stay sold — it finds its way back into the purse.",
		"site": &"",
		"payoff": "doubloon_banished",
		"stages": [&"rumor", &"carried", &"traced", &"resolved"],
	},
	&"hermit_memory": {
		"title": "The Hermit Who Knew",
		"rumor": "A castaway on Hermit Cay greets captains by names they have forgotten.",
		"site": &"hermit_cay",
		"payoff": "memory_echo_hermit",
		"stages": [&"rumor", &"visit_1", &"visit_2", &"visit_3", &"resolved"],
	},
	&"ghost_lantern_echo": {
		"title": "Second Lantern",
		"rumor": "Where the Sable Lantern hunts, a second light answers once.",
		"site": &"",
		"payoff": "lantern_charm",
		"stages": [&"rumor", &"sighted", &"resolved"],
	},
}


static func get_mystery_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for mid in MYSTERIES.keys():
		result.append(StringName(mid))
	return result


static func get_mystery(mystery_id: StringName) -> Dictionary:
	return (MYSTERIES.get(mystery_id, {}) as Dictionary).duplicate(true)


static func mystery_count() -> int:
	return MYSTERIES.size()


static func stage_key(mystery_id: StringName) -> StringName:
	return StringName("myth_%s_stage" % String(mystery_id))


static func get_stage(mystery_id: StringName) -> StringName:
	return StringName(GameState.story_state.get_flag(stage_key(mystery_id), ""))


static func set_stage(mystery_id: StringName, stage: StringName) -> void:
	GameState.story_state.set_flag(stage_key(mystery_id), String(stage))
	if stage == &"resolved":
		Events.checkpoint_requested.emit("Mystery solved")


static func is_solved(mystery_id: StringName) -> bool:
	return get_stage(mystery_id) == &"resolved"


static func start_from_rumor(mystery_id: StringName) -> bool:
	if get_stage(mystery_id) != &"":
		return false
	set_stage(mystery_id, &"rumor")
	GameState.story_state.set_flag(StringName("myth_rumor_%s" % String(mystery_id)), true)
	return true


static func chart_visible(mystery_id: StringName) -> bool:
	## Never map-marked until solved (acceptance).
	return is_solved(mystery_id)


static func advance_hermit_visit() -> StringName:
	var stage := get_stage(&"hermit_memory")
	if stage == &"" or stage == &"rumor":
		set_stage(&"hermit_memory", &"visit_1")
		return &"visit_1"
	if stage == &"visit_1":
		set_stage(&"hermit_memory", &"visit_2")
		return &"visit_2"
	if stage == &"visit_2":
		set_stage(&"hermit_memory", &"visit_3")
		return &"visit_3"
	if stage == &"visit_3":
		set_stage(&"hermit_memory", &"resolved")
		GameState.story_state.unlock_memory(&"memory_echo_hermit")
		GameState.story_state.set_flag(&"myth_hermit_identity", true)
		return &"resolved"
	return stage


static func resolve_siren(keep_distance: bool) -> Dictionary:
	if is_solved(&"siren_cove"):
		return {"ok": false}
	set_stage(&"siren_cove", &"resolved")
	if keep_distance:
		GameState.story_state.adjust_morality(3, "Resisted the siren song")
		return {"ok": true, "gold": 40, "loyalty": 0, "item": "siren_pearl"}
	# Approach: gold + risk loyalty
	GameState.story_state.adjust_morality(-2, "Followed the siren song")
	return {"ok": true, "gold": 80, "loyalty": -5, "item": "siren_pearl"}


static func tick_cursed_doubloon() -> bool:
	## Returns true if coin reappeared.
	var stage := get_stage(&"cursed_doubloon")
	if stage == &"resolved":
		# Saves from before 1.2 still hold the coin after the rite.
		GameState.remove_item("cursed_doubloon")
	if stage != &"carried" and stage != &"traced":
		return false
	var has_coin := GameState.has_item("cursed_doubloon")
	if not has_coin:
		GameState.add_item("cursed_doubloon", 1)
		GameState.story_state.set_flag(&"cursed_doubloon_returns", int(GameState.story_state.get_flag(&"cursed_doubloon_returns", 0)) + 1)
		return true
	return false


static func banish_doubloon(return_it: bool) -> Dictionary:
	set_stage(&"cursed_doubloon", &"resolved")
	GameState.remove_item("cursed_doubloon")
	if return_it:
		GameState.story_state.adjust_morality(6, "Returned the cursed doubloon")
		GameState.gold += 30
		return {"ok": true, "path": &"returned"}
	GameState.story_state.adjust_morality(-4, "Banished the cursed doubloon")
	GameState.gold += 10
	return {"ok": true, "path": &"banished"}
