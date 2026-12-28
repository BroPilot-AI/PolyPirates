class_name KrakenBattleRules
extends RefCounted

## Pure encounter rules for the Shining Force II-inspired Kraken battle.
## Eight legs and two stronger arms surround the ship; destroying most limbs
## exposes the head without forcing the player to clear every last target.

const LEG_COUNT := 8
const ARM_COUNT := 2
const LIMBS_TO_EXPOSE_HEAD := 8
const FIRST_VICTORY_GOLD := 900

const LEG_OFFSETS: Array[Vector2] = [
	Vector2(-30.0, -22.0),
	Vector2(-12.0, -31.0),
	Vector2(12.0, -31.0),
	Vector2(30.0, -22.0),
	Vector2(-35.0, 2.0),
	Vector2(35.0, 2.0),
	Vector2(-27.0, 24.0),
	Vector2(27.0, 24.0),
]


static func create_spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for index in LEG_COUNT:
		plan.append({
			"id": StringName("kraken_leg_%02d" % (index + 1)),
			"part_type": &"leg",
			"offset": LEG_OFFSETS[index],
			"max_hp": 30,
			"attack_damage": 9,
			"visual_scale": 3.4,
		})
	plan.append({
		"id": &"kraken_arm_port",
		"part_type": &"arm",
		"offset": Vector2(-18.0, 42.0),
		"max_hp": 60,
		"attack_damage": 16,
		"visual_scale": 4.6,
	})
	plan.append({
		"id": &"kraken_arm_starboard",
		"part_type": &"arm",
		"offset": Vector2(18.0, 42.0),
		"max_hp": 60,
		"attack_damage": 16,
		"visual_scale": 4.6,
	})
	plan.append({
		"id": &"kraken_head",
		"part_type": &"head",
		"offset": Vector2(0.0, 58.0),
		"max_hp": 210,
		"attack_damage": 26,
		"visual_scale": 1.0,
	})
	return plan


static func should_start_battle(sighting_count: int, already_defeated: bool) -> bool:
	return sighting_count >= 1 and not already_defeated


static func is_head_exposed(defeated_limb_count: int) -> bool:
	return defeated_limb_count >= LIMBS_TO_EXPOSE_HEAD


static func remaining_to_expose(defeated_limb_count: int) -> int:
	return maxi(LIMBS_TO_EXPOSE_HEAD - defeated_limb_count, 0)


static func get_first_victory_reward() -> int:
	return FIRST_VICTORY_GOLD
