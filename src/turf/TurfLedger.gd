class_name TurfLedger
extends RefCounted
## Who holds each street. Kept in one story flag, so it is saved and reset with
## the rest of the story.

const FLAG := &"turf_owners"
const PLAYER := &"player"


static func owners() -> Dictionary:
	var saved: Dictionary = GameState.story_state.get_flag(FLAG, {})
	var all := {}
	for id: StringName in TurfCatalog.DISTRICTS:
		all[String(id)] = String(saved.get(String(id), TurfCatalog.DISTRICTS[id].home))
	return all


static func holder(id: StringName) -> StringName:
	return StringName(owners().get(String(id), ""))


static func set_holder(id: StringName, owner: StringName) -> void:
	var all := owners()
	all[String(id)] = String(owner)
	GameState.story_state.set_flag(FLAG, all)


static func held_by(owner: StringName) -> Array[StringName]:
	var held: Array[StringName] = []
	for id: StringName in TurfCatalog.DISTRICTS:
		if holder(id) == owner:
			held.append(id)
	return held


## When the war hands an island over, its new owner gets a foot in the door: one
## street, and only if they have none there. The old owner's goes first, and yours
## never do. Anything more and a long war would leave every town one color.
static func follow_island(island_id: StringName, from: StringName, to: StringName) -> void:
	var streets := TurfCatalog.districts_on(island_id)
	if streets.any(func(id: StringName) -> bool: return holder(id) == to):
		return
	var losable := streets.filter(func(id: StringName) -> bool: return holder(id) != PLAYER)
	var old_owners := losable.filter(func(id: StringName) -> bool: return holder(id) == from)
	if not losable.is_empty():
		set_holder(losable[0] if old_owners.is_empty() else old_owners[0], to)


## Who should own the island now that `taker` has taken a street on it.
static func island_owner_after(island_id: StringName, current: StringName, taker: StringName) -> StringName:
	var all_yours := TurfCatalog.districts_on(island_id).all(func(id: StringName) -> bool: return holder(id) == PLAYER)
	if all_yours:
		return PLAYER
	return taker if current == PLAYER else current


## Streets of a town that is wholly yours pay as part of the island instead.
static func daily_income() -> int:
	var paying := held_by(PLAYER).filter(func(id: StringName) -> bool:
		return GameState.campaign_state.get_island_owner(TurfCatalog.town_of(id)) != PLAYER)
	return paying.size() * TurfCatalog.INCOME


## Who comes for a street: the gang that lost it, or else another from that town.
static func rival_for(id: StringName, rng: RandomNumberGenerator) -> StringName:
	var now := holder(id)
	var home: StringName = TurfCatalog.DISTRICTS[id].home
	if home != now:
		return home
	var others := TurfCatalog.gangs_on(TurfCatalog.town_of(id)).filter(func(gang: StringName) -> bool: return gang != now)
	return others[rng.randi_range(0, others.size() - 1)]
