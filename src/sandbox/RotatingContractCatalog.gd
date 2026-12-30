class_name RotatingContractCatalog
extends RefCounted

## Repeatable work deliberately reuses complete sandbox verbs. These are not
## generated fetch errands: each card names a place, a quantity and an outcome.
const CONTRACTS: Array[Dictionary] = [
	{"id": &"tortuga_snapper_order", "kind": &"fishing", "title": "Red Supper", "target": "red_snapper", "amount": 3, "reward": 90, "faction": &"pirates", "summary": "Land three red snapper for Tortuga's galley."},
	{"id": &"tidewatch_reef_catch", "kind": &"fishing", "title": "Reef Table", "target": "parrot_fish", "amount": 2, "reward": 85, "faction": &"islanders", "summary": "Hook two parrot fish off the reefs for Tidewatch's tables."},
	{"id": &"mercy_lane_rescue", "kind": &"rescue", "title": "No Sailor Left", "target": "merchant", "amount": 1, "reward": 125, "faction": &"merchants", "summary": "Help one distressed merchant or neutral ship, wherever you meet her."},
	{"id": &"perdita_wolf_cull", "kind": &"hunting", "title": "Teeth at the Fence", "target": "wolf", "amount": 2, "reward": 140, "faction": &"islanders", "summary": "Cull two wolves. They prowl Isla Perdita, Skull Cove and Tidewatch Isle."},
	{"id": &"rooke_timber_run", "kind": &"shipping", "title": "Rooke's Timber", "target": "timber", "amount": 4, "reward": 115, "faction": &"merchants", "summary": "Bring four timber to Port Royal's notice board for Rooke's shipyard."},
	{"id": &"fortaleza_iron_manifest", "kind": &"shipping", "title": "Iron Under Seal", "target": "iron", "amount": 3, "reward": 130, "faction": &"navy", "summary": "Bring three iron to Port Royal's notice board. The clerk ships it to Fortaleza under seal."},
	{"id": &"free_captain_mark", "kind": &"bounty", "title": "A Blacker Mark", "target": "outlaw", "amount": 3, "reward": 175, "faction": &"pirates", "summary": "Defeat three raiders who fight under no lawful flag. Street thieves and turf men don't count."},
	{"id": &"crown_lane_defense", "kind": &"naval", "title": "Clear the Horizon", "target": "outlaw_ship", "amount": 1, "reward": 210, "faction": &"navy", "summary": "Fight and sink one outlaw ship, wherever you find her."},
	{"id": &"glow_worm_night_set", "kind": &"fishing", "title": "Blue Water Supper", "target": "tuna", "amount": 2, "reward": 110, "faction": &"pirates", "summary": "Land two tuna, by day or by night. Deep water holds the most."},
	{"id": &"storm_salvage_posting", "kind": &"rescue", "title": "After the Squall", "target": "merchant", "amount": 1, "reward": 160, "faction": &"merchants", "summary": "Foul weather left ships in trouble. Help one distressed merchant or neutral ship."},
	{"id": &"jade_lane_bounty", "kind": &"bounty", "title": "Greenwake Trouble", "target": "outlaw", "amount": 2, "reward": 150, "faction": &"pirates", "summary": "Cut down two raiders who fight under no lawful flag. Street thieves and turf men don't count."},
	{"id": &"ivory_rod_order", "kind": &"shipping", "title": "Iron for the Forge", "target": "iron", "amount": 2, "reward": 100, "faction": &"merchants", "summary": "Bring two iron to Port Royal's notice board for Rooke's forge."},
]


static func get_all() -> Array[Dictionary]:
	return CONTRACTS.duplicate(true)


static func get_rotation(cycle: int, count: int = 3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if CONTRACTS.is_empty() or count <= 0:
		return result
	var start := posmod(cycle, CONTRACTS.size())
	for offset in range(mini(count, CONTRACTS.size())):
		result.append(CONTRACTS[(start + offset) % CONTRACTS.size()].duplicate(true))
	return result


static func get_contract(contract_id: StringName) -> Dictionary:
	for contract: Dictionary in CONTRACTS:
		if contract.id == contract_id:
			return contract.duplicate(true)
	return {}
