class_name FortCaptureCatalog
extends RefCounted

## Authored capturable strongholds. Pure rules for ownership, capture aftermath,
## and recapture pressure — unit-testable without a live world.

const FORTS: Dictionary = {
	&"fortaleza_citadel": {
		"display_name": "Fortaleza Citadel",
		"island_id": &"fortaleza",
		"default_owner": &"navy",
		"commandant": "Commandant Ruy Calderon",
		"commandant_character": "Character_English_Captain_01",
		"garrison_count": 4,
		"shore_cannon_damage": 18,
		"offset": Vector3(14.0, 0.0, 24.0),
		"flag_offset": Vector3(-6.0, 6.5, 7.0),
		"capture_gold": 350,
		"recapture_delay_sec": 180.0,
	},
	&"skull_cove_battery": {
		"display_name": "Skull Cove Battery",
		"island_id": &"skull_cove",
		"default_owner": &"pirates",
		"commandant": "Captain Brine Hook",
		"commandant_character": "Character_Pirate_Captain_01",
		"garrison_count": 3,
		"shore_cannon_damage": 14,
		"offset": Vector3(6.0, 0.0, 22.0),
		"flag_offset": Vector3(-3.0, 5.8, 2.0),
		"capture_gold": 280,
		"recapture_delay_sec": 210.0,
	},
}

const OWNER_COLORS: Dictionary = {
	&"navy": Color("244f8f"),
	&"pirates": Color("b82732"),
	&"player": Color("2f9e44"),
	&"merchants": Color("c9a227"),
	&"neutral": Color("8a8a8a"),
}

const CAPTURE_DELTAS: Dictionary = {
	&"fortaleza_citadel": {
		"morality": -5,
		"navy": -25,
		"pirates": 15,
		"merchants": -5,
		"smugglers": 5,
		"heat": 20,
		"gold": 350,
	},
	&"skull_cove_battery": {
		"morality": -2,
		"navy": 5,
		"pirates": -20,
		"merchants": 0,
		"smugglers": 8,
		"heat": 8,
		"gold": 280,
	},
}


static func get_fort_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for fort_id in FORTS.keys():
		result.append(StringName(fort_id))
	return result


static func get_fort(fort_id: StringName) -> Dictionary:
	return (FORTS.get(fort_id, {}) as Dictionary).duplicate(true)


static func fort_count() -> int:
	return FORTS.size()


static func get_capture_delta(fort_id: StringName) -> Dictionary:
	return (CAPTURE_DELTAS.get(fort_id, {}) as Dictionary).duplicate(true)


static func owner_flag_key(fort_id: StringName) -> StringName:
	return StringName("fort_owner_%s" % String(fort_id))


static func stage_flag_key(fort_id: StringName) -> StringName:
	return StringName("fort_stage_%s" % String(fort_id))


static func guards_flag_key(fort_id: StringName) -> StringName:
	return StringName("fort_guards_%s" % String(fort_id))


static func recapture_flag_key(fort_id: StringName) -> StringName:
	return StringName("fort_recapture_at_%s" % String(fort_id))


static func get_owner(fort_id: StringName, story_flags: Dictionary = {}) -> StringName:
	var key := String(owner_flag_key(fort_id))
	if story_flags.has(key):
		return StringName(story_flags[key])
	# Also accept GameState-style flag bags that store string keys.
	var entry := get_fort(fort_id)
	return StringName(entry.get("default_owner", &"neutral"))


static func resolve_owner_from_state(fort_id: StringName) -> StringName:
	var stored := String(GameState.story_state.get_flag(owner_flag_key(fort_id), ""))
	if not stored.is_empty():
		return StringName(stored)
	return StringName(get_fort(fort_id).get("default_owner", &"neutral"))


static func is_player_held(fort_id: StringName) -> bool:
	return resolve_owner_from_state(fort_id) == &"player"


static func owner_color(owner: StringName) -> Color:
	return OWNER_COLORS.get(owner, OWNER_COLORS[&"neutral"]) as Color


static func capture_sets_owner(fort_id: StringName, chosen_banner: StringName = &"player") -> StringName:
	# Player always holds the fort; banner is cosmetic/faction alignment tag.
	if chosen_banner == &"navy" or chosen_banner == &"pirates":
		GameState.story_state.set_flag(StringName("fort_banner_%s" % String(fort_id)), String(chosen_banner))
	return &"player"


static func traffic_modifier_for_held_forts() -> Dictionary:
	## Returns additive profile pressure for sea traffic when forts are held.
	var navy_cutters := 0
	var raiders := 0
	if is_player_held(&"fortaleza_citadel"):
		navy_cutters -= 1
		raiders += 1
	if is_player_held(&"skull_cove_battery"):
		raiders -= 1
		navy_cutters += 0
	return {"navy_cutters": navy_cutters, "unaffiliated_raider": raiders}


static func port_price_modifier(island_id: StringName) -> float:
	## Multiplier for supply prices near held forts.
	if island_id == &"fortaleza" and is_player_held(&"fortaleza_citadel"):
		return 0.88 # captured citadel: smuggled/black-market lean, cheaper illicit-friendly stores
	if island_id == &"skull_cove" and is_player_held(&"skull_cove_battery"):
		return 0.92
	if island_id == &"fortaleza" and resolve_owner_from_state(&"fortaleza_citadel") == &"navy":
		return 1.0
	return 1.0


static func can_begin_assault(player_heat: int, navy_rep: int, fort_id: StringName) -> bool:
	# Soft gate: mid-game heat or enough notoriety; not hard-blocked for testing.
	if fort_id == &"fortaleza_citadel":
		return player_heat >= 15 or navy_rep <= 10
	return true


static func recapture_wave_profile(fort_id: StringName) -> StringName:
	var owner_was := StringName(get_fort(fort_id).get("default_owner", &"navy"))
	if owner_was == &"navy":
		return &"navy_cutters"
	return &"unaffiliated_raider"
