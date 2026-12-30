class_name SandboxToysCatalog
extends RefCounted

## Pure math for Initiative 8 toys.


const DRINK_ROUNDS := 4
const DRINK_HITS_TO_WIN := 3
const DRINK_FIRST_LIMIT := 3.0
const DRINK_LAST_LIMIT := 1.6


static func drink_time_limit(round_index: int) -> float:
	return lerpf(DRINK_FIRST_LIMIT, DRINK_LAST_LIMIT, float(round_index) / float(DRINK_ROUNDS - 1))


static func drinking_won(player_score: int, rival_score: int) -> bool:
	return player_score > rival_score


static func drinking_payout(won: bool) -> int:
	return 45 if won else 0


static func plank_morality_delta() -> int:
	return -18


static func plank_heat(witnessed: bool) -> int:
	return 22 if witnessed else 8


static func dive_clean_bonus() -> Dictionary:
	return {"morale_bark": true, "damage": 0, "log": "A clean dive from on high"}


static func dive_shallow_penalty() -> Dictionary:
	return {"morale_bark": false, "damage": 12, "log": "Shallow dive — hull of bone meets sand"}
