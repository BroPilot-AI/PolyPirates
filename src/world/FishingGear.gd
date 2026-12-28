class_name FishingGear
extends RefCounted

## Selectable rods and baits for the fishing livelihood. Pure rules so unit
## tests and FishingActivity share one source of truth.

const RODS: Dictionary = {
	"fishing_rod_basic": {
		"name": "Dockside Cane Rod",
		"value": 0,
		"bite_wait_mult": 1.0,
		"hook_window_mult": 1.0,
		"rare_bonus": 0.0,
	},
	"fishing_rod_ashwood": {
		"name": "Ashwood Shore Rod",
		"value": 85,
		"bite_wait_mult": 0.82,
		"hook_window_mult": 1.18,
		"rare_bonus": 0.12,
	},
	"fishing_rod_ivory": {
		"name": "Ivory Deepwater Rod",
		"value": 220,
		"bite_wait_mult": 0.68,
		"hook_window_mult": 1.32,
		"rare_bonus": 0.28,
	},
}

const BAITS: Dictionary = {
	"bait_scrap": {
		"name": "Scrap Bait",
		"value": 4,
		"bite_wait_mult": 0.95,
		"rare_bonus": 0.0,
		"night_only": false,
	},
	"bait_shrimp": {
		"name": "Live Shrimp",
		"value": 12,
		"bite_wait_mult": 0.8,
		"rare_bonus": 0.16,
		"night_only": false,
	},
	"bait_glow_worm": {
		"name": "Glow Worms",
		"value": 28,
		"bite_wait_mult": 0.72,
		"rare_bonus": 0.35,
		"night_only": true,
	},
}


static func is_rod(item_id: String) -> bool:
	return RODS.has(item_id)


static func is_bait(item_id: String) -> bool:
	return BAITS.has(item_id)


static func get_rod(item_id: String) -> Dictionary:
	return (RODS.get(item_id, {}) as Dictionary).duplicate(true)


static func get_bait(item_id: String) -> Dictionary:
	return (BAITS.get(item_id, {}) as Dictionary).duplicate(true)


static func select_best_rod(owned_ids: Array) -> String:
	var best_id := "fishing_rod_basic"
	var best_score := -1.0
	for raw_id in owned_ids:
		var item_id := String(raw_id)
		if not is_rod(item_id):
			continue
		var rod := get_rod(item_id)
		var score := float(rod.get("rare_bonus", 0.0)) + float(rod.get("hook_window_mult", 1.0))
		if score > best_score:
			best_score = score
			best_id = item_id
	return best_id


static func select_best_bait(owned_ids: Array, is_night: bool) -> String:
	var best_id := ""
	var best_score := -1.0
	for raw_id in owned_ids:
		var item_id := String(raw_id)
		if not is_bait(item_id):
			continue
		var bait := get_bait(item_id)
		if bool(bait.get("night_only", false)) and not is_night:
			continue
		var score := float(bait.get("rare_bonus", 0.0)) - float(bait.get("bite_wait_mult", 1.0))
		if score > best_score:
			best_score = score
			best_id = item_id
	return best_id


static func get_time_modifiers(time_of_day: float) -> Dictionary:
	## Day fraction: night and dawn favor rares; midday is fastest bites.
	var is_night := time_of_day >= 0.75 or time_of_day < 0.22
	var is_dawn := time_of_day >= 0.22 and time_of_day < 0.35
	var is_dusk := time_of_day >= 0.62 and time_of_day < 0.75
	if is_night:
		return {"bite_wait_mult": 1.15, "hook_window_mult": 0.92, "rare_bonus": 0.22, "label": "night water"}
	if is_dawn:
		return {"bite_wait_mult": 0.9, "hook_window_mult": 1.08, "rare_bonus": 0.12, "label": "dawn bite"}
	if is_dusk:
		return {"bite_wait_mult": 0.95, "hook_window_mult": 1.05, "rare_bonus": 0.1, "label": "dusk rise"}
	return {"bite_wait_mult": 0.88, "hook_window_mult": 1.0, "rare_bonus": 0.0, "label": "daylight"}


static func combine_modifiers(rod_id: String, bait_id: String, time_of_day: float, mastery_bonus: float) -> Dictionary:
	var rod := get_rod(rod_id) if is_rod(rod_id) else get_rod("fishing_rod_basic")
	var bait := get_bait(bait_id) if is_bait(bait_id) else {}
	var time_mod := get_time_modifiers(time_of_day)
	var bite := float(rod.get("bite_wait_mult", 1.0)) * float(bait.get("bite_wait_mult", 1.0)) * float(time_mod.bite_wait_mult)
	var hook := float(rod.get("hook_window_mult", 1.0)) * float(time_mod.hook_window_mult) * (1.0 + mastery_bonus)
	var rare := float(rod.get("rare_bonus", 0.0)) + float(bait.get("rare_bonus", 0.0)) + float(time_mod.rare_bonus) + mastery_bonus * 0.5
	return {
		"bite_wait_mult": bite,
		"hook_window_mult": hook,
		"rare_bonus": rare,
		"rod_id": rod_id if is_rod(rod_id) else "fishing_rod_basic",
		"bait_id": bait_id,
		"time_label": String(time_mod.label),
	}
