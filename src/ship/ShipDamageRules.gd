class_name ShipDamageRules
extends RefCounted

## Pure thresholds shared by ship damage presentation and tests.


static func damage_stage(current_hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 3
	var ratio := clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	if ratio <= 0.25:
		return 3
	if ratio <= 0.45:
		return 2
	if ratio <= 0.75:
		return 1
	return 0


static func fire_target(current_hp: int, max_hp: int, breaches: int) -> float:
	var stage := damage_stage(current_hp, max_hp)
	if stage < 2:
		return 0.0
	var base := 0.28 if stage == 2 else 0.72
	return clampf(base + float(maxi(breaches, 0)) * 0.08, 0.0, 1.0)


static func rig_efficiency(stage: int) -> float:
	return [1.0, 0.92, 0.68, 0.35][clampi(stage, 0, 3)]


static func fire_damage_per_tick(intensity: float) -> int:
	return ceili(clampf(intensity, 0.0, 1.0) * 6.0)
