class_name PortEconomy extends RefCounted

## Shared port modifiers. MarketStallCatalog handles stock, trade and regional prices.
static func calculate_supply_price(base_price: int, has_sallie_favor: bool, has_faction_favor: bool = false, has_open_charter: bool = false, has_merchant_monopoly: bool = false, fort_price_mult: float = 1.0) -> int:
	var multiplier := 1.0
	if has_sallie_favor:
		multiplier *= 0.85
	if has_faction_favor:
		multiplier *= 0.90
	if has_open_charter:
		multiplier *= 0.90
	if has_merchant_monopoly:
		multiplier *= 1.10
	multiplier *= fort_price_mult
	return roundi(float(maxi(base_price, 0)) * multiplier)


static func calculate_sale_revenue(base_revenue: int, has_smuggler_market: bool, has_merchant_monopoly: bool = false) -> int:
	var multiplier := 1.25 if has_smuggler_market else 1.0
	if has_merchant_monopoly:
		multiplier *= 1.15
	return roundi(float(maxi(base_revenue, 0)) * multiplier)
