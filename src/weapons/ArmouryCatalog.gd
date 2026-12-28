class_name ArmouryCatalog
extends RefCounted

## Authoritative stock shared by the physical vendors, purchase UI, player
## equipment, and tests. Each stocked family has a distinct animation and held
## visual path; unsupported long guns remain unavailable.

const LEGAL_STOCK: Array[StringName] = [&"cutlass_02", &"sabre_01", &"rapier_01", &"pistol_01", &"musket_01"]
const BLACK_MARKET_STOCK: Array[StringName] = [&"dagger_01", &"boarding_axe_01", &"double_barrel_01", &"smuggler_pistol_02", &"bomb_01"]

const ENTRIES: Dictionary = {
	&"cutlass_02": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Cutlass_02.tscn", "animation_family": &"sword", "base_price": 150},
	&"sabre_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Sabre_01.tscn", "animation_family": &"sword", "base_price": 100},
	&"rapier_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Rapier_01.tscn", "animation_family": &"sword", "base_price": 120},
	&"pistol_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Pistol_01.tscn", "animation_family": &"pistol", "base_price": 100, "ammo_capacity": 1},
	&"musket_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Rifle_01.tscn", "animation_family": &"rifle", "base_price": 200},
	&"dagger_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Dagger_01.tscn", "animation_family": &"sword", "base_price": 30},
	&"boarding_axe_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Axe_01.tscn", "animation_family": &"sword", "base_price": 80},
	&"double_barrel_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Pistol_DoubleBarrel_01.tscn", "animation_family": &"dual_pistol", "base_price": 160, "ammo_capacity": 2},
	&"smuggler_pistol_02": {"scene": "res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Pistol_DoubleBarrel_01.tscn", "animation_family": &"dual_pistol", "base_price": 220, "ammo_capacity": 2},
	&"bomb_01": {"scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bomb_01.tscn", "animation_family": &"throw", "base_price": 90, "ammo_capacity": 3},
}


static func is_dual_pistol_family(family: StringName) -> bool:
	return family == &"dual_pistol"


static func get_stock(market: StringName) -> Array[StringName]:
	return (LEGAL_STOCK if market == &"legal" else BLACK_MARKET_STOCK).duplicate()


static func get_rotating_stock(market: StringName, cycle: int, display_count: int = 4) -> Array[StringName]:
	var pool := get_stock(market)
	var result: Array[StringName] = []
	if pool.is_empty() or display_count <= 0:
		return result
	# A dependable basic weapon remains stocked; specialty pieces rotate daily.
	result.append(pool[0])
	var rotating_count := mini(display_count - 1, pool.size() - 1)
	var rotating_size := pool.size() - 1
	for offset in range(rotating_count):
		result.append(pool[1 + posmod(cycle + offset, rotating_size)])
	return result


static func get_entry(item_id: StringName) -> Dictionary:
	return (ENTRIES.get(item_id, {}) as Dictionary).duplicate(true)


static func get_price(item_id: StringName, market: StringName, reputation: int) -> int:
	var entry := get_entry(item_id)
	if entry.is_empty():
		return 0
	var base_price := int(entry.get("base_price", 0))
	if market == &"legal":
		# Crown/Merchant trust removes up to 30% of the legal 15% markup.
		return roundi(base_price * clampf(1.15 - float(reputation) * 0.002, 0.85, 1.35))
	# Smuggler trust removes up to 40% of the contraband 30% markup.
	return roundi(base_price * clampf(1.30 - float(reputation) * 0.003, 0.90, 1.60))


static func can_access_legal(navy_heat: int, navy_reputation: int) -> bool:
	return navy_heat < 50 and navy_reputation > -30


static func can_access_black_market(_morality: int) -> bool:
	return true
