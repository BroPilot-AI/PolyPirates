class_name StreetTalkCatalog
extends RefCounted

## Clocked town destinations and overheard street barks. Pure rules so
## unit tests can drive the SA pedestrian beat without booting a world.

const BARK_RANGE := 8.0
const BARK_INTERVAL := 9.0
const RECOIL_RANGE := 6.0
const RECOIL_IMMUNE: Array[StringName] = [&"guard", &"officer"]

const DEFAULT_OFFSETS: Dictionary = {
	&"home": Vector3(-4.5, 0.0, 4.5),
	&"work": Vector3(2.0, 0.0, -4.0),
	&"market": Vector3.ZERO,
	&"tavern": Vector3(-5.5, 0.0, -2.0),
	&"dock": Vector3(7.5, 0.0, 0.0),
}

## Settlement-relative stall clusters from SyntySandboxCatalog recipes.
const MARKET_STALLS: Dictionary = {
	&"port_royal": [
		Vector3(10.0, 0.0, -13.0),
		Vector3(14.0, 0.0, -11.0),
		Vector3(8.0, 0.0, -16.0),
	],
	&"tortuga": [
		Vector3(16.0, 0.0, -10.0),
		Vector3(18.0, 0.0, -12.0),
		Vector3(15.0, 0.0, -14.0),
	],
	&"fortaleza": [
		Vector3(16.0, 0.0, -12.0),
	],
	&"skull_cove": [
		Vector3(-8.0, 0.0, 6.0),
	],
}

const TAVERN_HANGOUTS: Dictionary = {
	&"port_royal": Vector3(-10.0, 0.0, 10.0),
	&"tortuga": Vector3(-10.0, 0.0, 15.0),
	&"skull_cove": Vector3(-8.0, 0.0, 6.0),
}

const ROLE_DAY_LINES: Dictionary = {
	&"vendor": &"street_vendor",
	&"merchant": &"street_merchant",
	&"sailor": &"street_sailor",
	&"dockworker": &"street_dockworker",
	&"guard": &"street_guard",
	&"officer": &"street_officer",
	&"civilian": &"street_civilian",
	&"quartermaster": &"street_quartermaster",
	&"free_captain": &"street_free_captain",
}


static func destination_for_hour(role: StringName, hour: int) -> StringName:
	var wrapped := posmod(hour, 24)
	var night := wrapped >= 22 or wrapped < 6
	if night:
		if role == &"guard" or role == &"officer":
			return &"work"
		return &"home"
	if wrapped >= 18:
		if role == &"guard" or role == &"officer":
			return &"work"
		return &"tavern"
	match role:
		&"vendor", &"merchant":
			return &"market"
		&"dockworker", &"sailor", &"free_captain":
			return &"dock" if wrapped < 12 else &"market"
		&"guard", &"officer":
			return &"work"
		&"quartermaster":
			return &"work" if wrapped < 14 else &"market"
		_:
			return &"market" if wrapped >= 10 else &"home"


static func destination_offset(
	island_id: StringName,
	destination_type: StringName,
	variant_index: int = 0,
) -> Vector3:
	if destination_type == &"market" and MARKET_STALLS.has(island_id):
		var stalls: Array = MARKET_STALLS[island_id]
		if not stalls.is_empty():
			var stall: Vector3 = stalls[posmod(variant_index, stalls.size())]
			# Stand in the aisle in front of the stall cloth, not inside it.
			return stall * 0.82
	if destination_type == &"tavern" and TAVERN_HANGOUTS.has(island_id):
		return TAVERN_HANGOUTS[island_id]
	return DEFAULT_OFFSETS.get(destination_type, Vector3.ZERO)


static func idle_seconds(destination_type: StringName, hour: int, rng: RandomNumberGenerator) -> float:
	var wrapped := posmod(hour, 24)
	if destination_type == &"home" and (wrapped >= 22 or wrapped < 6):
		return rng.randf_range(6.0, 12.0)
	if destination_type == &"market" or destination_type == &"tavern":
		return rng.randf_range(4.0, 9.0)
	if destination_type == &"work":
		return rng.randf_range(3.0, 7.0)
	return rng.randf_range(1.0, 4.0)


static func should_recoil(heat_stars: int, role: StringName) -> bool:
	return heat_stars >= 3 and role not in RECOIL_IMMUNE


static func passerby_pool(ctx: Dictionary) -> Array[String]:
	var heat_stars := int(ctx.get("heat_stars", 0))
	var tier := StringName(ctx.get("morality_tier", &"uncharted"))
	var role := StringName(ctx.get("role", &"civilian"))
	var hour := int(ctx.get("hour", 12))
	var drawn := bool(ctx.get("drawn_weapon", false))
	var pool: Array[String] = [
		VoyageDialogue.line(ROLE_DAY_LINES.get(role, &"street_fair_winds")).text,
	]
	if heat_stars >= 3:
		pool.append(VoyageDialogue.line(&"passerby_that_s_the_wanted").text)
		pool.append(VoyageDialogue.line(&"passerby_three_stars_and_climbing").text)
		pool.append(VoyageDialogue.line(&"passerby_crown_paper_names_that").text)
	elif heat_stars >= 2:
		pool.append(VoyageDialogue.line(&"passerby_i_ve_seen_that").text)
		pool.append(VoyageDialogue.line(&"passerby_keep_your_voice_down").text)
	if drawn:
		pool.append(VoyageDialogue.line(&"passerby_put_that_steel_away").text)
		pool.append(VoyageDialogue.line(&"passerby_a_drawn_blade_on").text)
	if hour >= 22 or hour < 6:
		pool.append(VoyageDialogue.line(&"passerby_late_for_honest_work").text)
		pool.append(VoyageDialogue.line(&"passerby_the_docks_get_quieter").text)
	if tier == &"virtuous" or tier == &"honorable":
		pool.append(VoyageDialogue.line(&"passerby_fair_winds_captain_folk").text)
	if tier == &"ruthless" or tier == &"dreaded":
		pool.append(VoyageDialogue.line(&"passerby_not_in_front_of").text)
		pool.append(VoyageDialogue.line(&"passerby_your_wake_has_a").text)
	return pool


static func passerby_line(ctx: Dictionary) -> String:
	var pool := passerby_pool(ctx)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(ctx.get("seed", 0))
	return pool[rng.randi_range(0, pool.size() - 1)]
