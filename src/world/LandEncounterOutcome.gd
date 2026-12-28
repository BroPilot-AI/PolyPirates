class_name LandEncounterOutcome
extends RefCounted
## Applies what a street encounter costs or pays. See LandEncounterCatalog for the keys.

const Captain := preload("res://src/player/CaptainProgress.gd")


## False when the captain no longer has what the choice takes; nothing changes then.
static func apply(outcome: Dictionary, id: StringName, context: Dictionary, rng: RandomNumberGenerator = null) -> bool:
	var cost := int(outcome.get("cost", 0))
	if cost > GameState.gold:
		return false
	var takes := String(outcome.get("takes", ""))
	if takes != "" and (not GameState.has_item(takes) or not GameState.remove_item(takes, 1)):
		return false
	var gold := _gold_for(outcome, rng)
	var lost := 0
	if outcome.has("loses"):
		lost = mini(LandEncounterCatalog.share_of(outcome.loses, GameState.gold), GameState.gold)
	_change_gold(gold - cost - lost)
	_give_items(outcome.get("items", {}))
	_change_standing(outcome, id, context)
	_remember(outcome)
	if outcome.has("score"):
		HeatLedger.push_score_event(&"land", LandEncounterCatalog.fill(outcome.score, context))
	if outcome.get("xp", 0) > 0:
		Captain.add_xp(int(outcome.xp))
	if outcome.has("note"):
		var note := LandEncounterCatalog.fill(outcome.note, context.merged({"gold": gold, "lost": lost}, true))
		Events.toast_requested.emit(String(LandEncounterCatalog.ENCOUNTERS[id].title).to_upper(), note)
	return true


static func _gold_for(outcome: Dictionary, rng: RandomNumberGenerator) -> int:
	var gold: Variant = outcome.get("gold", 0)
	if gold is Array:
		return rng.randi_range(gold[0], gold[1]) if rng else int(gold[0])
	return int(gold)


static func _change_gold(amount: int) -> void:
	var change := maxi(amount, -GameState.gold)
	if change != 0:
		GameState.gold += change
		Events.gold_changed.emit(change)


static func _give_items(items: Dictionary) -> void:
	for item: String in items:
		GameState.add_item(item, int(items[item]))
		Events.item_collected.emit(item, int(items[item]))


static func _change_standing(outcome: Dictionary, id: StringName, context: Dictionary) -> void:
	var campaign = GameState.campaign_state
	for key: String in outcome.get("rep", {}):
		var faction := StringName(context.holder) if key == "owner" else StringName(key)
		if faction in campaign.FACTION_IDS:
			Events.reputation_changed.emit(String(faction), campaign.modify_reputation(faction, int(outcome.rep[key])))
	var morality := int(outcome.get("morality", 0))
	if morality != 0:
		var story = GameState.story_state
		var reason: String = LandEncounterCatalog.ENCOUNTERS[id].title
		story.adjust_morality(morality, reason)
		Events.morality_changed.emit(story.morality, story.get_morality_tier(), reason)
	var heat := int(outcome.get("heat", 0))
	if heat > 0:
		HeatLedger.add_heat_with_crime(heat, &"land", String(outcome.get("crime", "")))
	elif heat < 0:
		campaign.reduce_navy_heat(-heat)


static func _remember(outcome: Dictionary) -> void:
	var story = GameState.story_state
	for flag: StringName in outcome.get("flags", {}):
		story.set_flag(flag, outcome.flags[flag])
	if outcome.has("count"):
		story.set_flag(outcome.count, int(story.get_flag(outcome.count, 0)) + 1)
