class_name FortGarrisonRules
extends RefCounted

const MAX_STAFF := 4
const WAGE_PER_GUARD := 6


static func daily_wage(staff_count: int) -> int:
	return clampi(staff_count, 0, MAX_STAFF) * WAGE_PER_GUARD


static func recapture_delay_multiplier(staff_count: int) -> float:
	return 1.0 + float(clampi(staff_count, 0, MAX_STAFF)) * 0.35


static func survivors_after_wave(staff_count: int, wave_number: int) -> int:
	var losses := maxi(1, ceili(float(maxi(wave_number, 1)) * 0.5))
	return maxi(clampi(staff_count, 0, MAX_STAFF) - losses, 0)
