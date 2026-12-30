class_name WildlifeCatalog
extends RefCounted

const ASSET_ROOT := "res://Assets/Quaternius/UltimateAnimatedAnimals"

const DAYS_AWAY := 2.0 ## Game days until another animal takes the place of a hunted one.

const SPECIES: Dictionary = {
	&"deer": {
		"id": &"deer", "display_name": "Deer", "model_path": ASSET_ROOT + "/Deer.gltf",
		"kind": &"wild", "temperament": &"flee", "health": 55, "walk_speed": 1.25, "run_speed": 5.4,
		"awareness": 13.0, "scale": 0.36, "collision_height": 1.25, "collision_radius": 0.42,
		"idle_animation": &"Eating", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Kick", "death_animation": &"Death",
		"drops": {"deer_pelt": 1, "raw_game_meat": 2}, "hunting_xp": 45,
	},
	&"stag": {
		"id": &"stag", "display_name": "Stag", "model_path": ASSET_ROOT + "/Stag.gltf",
		"kind": &"wild", "temperament": &"flee", "health": 85, "walk_speed": 1.3, "run_speed": 5.8,
		"awareness": 15.0, "scale": 0.4, "collision_height": 1.45, "collision_radius": 0.48,
		"idle_animation": &"Idle_Headlow", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Headbutt", "death_animation": &"Death",
		"drops": {"stag_pelt": 1, "raw_game_meat": 3}, "hunting_xp": 70,
	},
	&"fox": {
		"id": &"fox", "display_name": "Fox", "model_path": ASSET_ROOT + "/Fox.gltf",
		"kind": &"wild", "temperament": &"flee", "health": 35, "walk_speed": 1.5, "run_speed": 6.2,
		"awareness": 11.0, "scale": 0.36, "collision_height": 0.62, "collision_radius": 0.28,
		"idle_animation": &"Idle_2_HeadLow", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack", "death_animation": &"Death",
		"drops": {"fox_pelt": 1, "raw_game_meat": 1}, "hunting_xp": 55,
	},
	&"wolf": {
		"id": &"wolf", "display_name": "Wolf", "model_path": ASSET_ROOT + "/Wolf.gltf",
		"kind": &"wild", "temperament": &"predator", "health": 75, "walk_speed": 1.4, "run_speed": 5.7,
		"awareness": 12.0, "scale": 0.39, "collision_height": 0.75, "collision_radius": 0.32,
		"idle_animation": &"Idle", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack", "death_animation": &"Death",
		"drops": {"wolf_pelt": 1, "raw_game_meat": 1}, "hunting_xp": 80, "damage": 12,
	},
	&"cow": {
		"id": &"cow", "display_name": "Cow", "model_path": ASSET_ROOT + "/Cow.gltf",
		"kind": &"livestock", "temperament": &"protected", "health": 95, "walk_speed": 0.8, "run_speed": 3.8,
		"awareness": 9.0, "scale": 0.38, "collision_height": 1.35, "collision_radius": 0.5,
		"idle_animation": &"Eating", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Kick", "death_animation": &"Death",
		"drops": {"cattle_hide": 1, "raw_game_meat": 3}, "hunting_xp": 5,
	},
	&"bull": {
		"id": &"bull", "display_name": "Bull", "model_path": ASSET_ROOT + "/Bull.gltf",
		"kind": &"livestock", "temperament": &"protected", "health": 130, "walk_speed": 0.9, "run_speed": 4.4,
		"awareness": 10.0, "scale": 0.42, "collision_height": 1.5, "collision_radius": 0.56,
		"idle_animation": &"Idle_Headlow", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Headbutt", "death_animation": &"Death",
		"drops": {"cattle_hide": 1, "raw_game_meat": 4}, "hunting_xp": 5,
	},
	&"donkey": {
		"id": &"donkey", "display_name": "Donkey", "model_path": ASSET_ROOT + "/Donkey.gltf",
		"kind": &"livestock", "temperament": &"protected", "health": 80, "walk_speed": 0.9, "run_speed": 4.2,
		"awareness": 9.0, "scale": 0.37, "collision_height": 1.25, "collision_radius": 0.43,
		"idle_animation": &"Eating", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Kick", "death_animation": &"Death",
		"drops": {"cattle_hide": 1, "raw_game_meat": 2}, "hunting_xp": 5,
	},
	&"horse": {
		"id": &"horse", "display_name": "Horse", "model_path": ASSET_ROOT + "/Horse.gltf",
		"kind": &"livestock", "temperament": &"protected", "health": 100, "walk_speed": 1.1, "run_speed": 6.0,
		"awareness": 11.0, "scale": 0.4, "collision_height": 1.55, "collision_radius": 0.5,
		"idle_animation": &"Idle", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Kick", "death_animation": &"Death",
		"drops": {"cattle_hide": 1, "raw_game_meat": 2}, "hunting_xp": 5,
	},
	&"horse_white": {
		"id": &"horse_white", "display_name": "White Horse", "model_path": ASSET_ROOT + "/Horse_White.gltf",
		"kind": &"livestock", "temperament": &"protected", "health": 100, "walk_speed": 1.1, "run_speed": 6.1,
		"awareness": 11.0, "scale": 0.4, "collision_height": 1.55, "collision_radius": 0.5,
		"idle_animation": &"Idle", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack_Kick", "death_animation": &"Death",
		"drops": {"cattle_hide": 1, "raw_game_meat": 2}, "hunting_xp": 5,
	},
	&"husky": {
		"id": &"husky", "display_name": "Husky", "model_path": ASSET_ROOT + "/Husky.gltf",
		"kind": &"companion", "temperament": &"protected", "health": 40, "walk_speed": 1.4, "run_speed": 5.5,
		"awareness": 10.0, "scale": 0.34, "collision_height": 0.7, "collision_radius": 0.28,
		"idle_animation": &"Idle", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack", "death_animation": &"Death",
		"drops": {"fox_pelt": 1}, "hunting_xp": 0,
	},
	&"shiba": {
		"id": &"shiba", "display_name": "Shiba", "model_path": ASSET_ROOT + "/ShibaInu.gltf",
		"kind": &"companion", "temperament": &"protected", "health": 35, "walk_speed": 1.3, "run_speed": 5.2,
		"awareness": 9.0, "scale": 0.32, "collision_height": 0.55, "collision_radius": 0.24,
		"idle_animation": &"Idle", "move_animation": &"Walk", "run_animation": &"Gallop",
		"attack_animation": &"Attack", "death_animation": &"Death",
		"drops": {"fox_pelt": 1}, "hunting_xp": 0,
	},
}

const WILD_SPECIES: Array[StringName] = [&"deer", &"stag", &"fox", &"wolf"]
const LIVESTOCK_SPECIES: Array[StringName] = [&"cow", &"bull", &"donkey", &"horse", &"horse_white"]
const COMPANION_SPECIES: Array[StringName] = [&"husky", &"shiba"]


static func get_species(species_id: StringName) -> Dictionary:
	return (SPECIES.get(species_id, {}) as Dictionary).duplicate(true)


static func get_all_species() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(WILD_SPECIES + LIVESTOCK_SPECIES + COMPANION_SPECIES)
	return result


static func get_wild_species() -> Array[StringName]:
	return WILD_SPECIES.duplicate()


static func get_livestock_species() -> Array[StringName]:
	return LIVESTOCK_SPECIES.duplicate()


static func choose_response(species_id: StringName, player_distance: float, was_harmed: bool) -> StringName:
	var entry := get_species(species_id)
	if entry.is_empty():
		return &"idle"
	if player_distance > float(entry.get("awareness", 10.0)) * (3.0 if was_harmed else 1.0):
		return &"wander"
	match StringName(entry.get("temperament", &"flee")):
		&"predator":
			return &"attack"
		&"protected":
			return &"flee" if was_harmed else &"graze"
		&"companion":
			return &"flee" if was_harmed else &"graze"
		_:
			return &"flee"
