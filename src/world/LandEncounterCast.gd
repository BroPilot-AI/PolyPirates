class_name LandEncounterCast
extends RefCounted
## The people in a street encounter: puts them on the ground, dresses them, moves
## them, and clears them away once nobody is looking.

signal struck(body: StreetCutlassPirate)

const Ground := preload("res://src/world/LandEncounterGround.gd")

## Loadout variants that carry blades, and the mesh each man wears.
const TURF_VARIANTS: Dictionary = {
	&"french": [0, 2], &"merchants": [2, 2], &"pirates": [0, 3], &"islanders": [0, 1], &"player": [0, 0], &"navy": [0, 1],
}
const TURF_MESHES: Dictionary = {
	&"french": ["Character_English_Soldier_01", "Character_English_Soldier_01"],
	&"navy": ["Character_English_Soldier_01", "Character_English_Soldier_01"],
	&"pirates": ["Character_Pirate_Seaman_01", "Character_Pirate_First_Mate_01"],
	&"merchants": ["Character_Gentleman_01", "Character_Pirate_Seaman_01"],
	&"islanders": ["Islander_Spearwarden", "Islander_Scout"],
	&"player": ["Character_Pirate_First_Mate_01", "Character_Pirate_Seaman_01"],
}
const KNIFE_VARIANT := 4
const KNIFE_MAN := {"max_hp": 45, "attack_damage": 5, "attack_cooldown": 1.5}
const AMATEUR_HP := 60
const TURF_MAX_DAMAGE := 9
const SPACING := 1.5
const MIN_SPACING := 1.2
const TALK_DISTANCE := 3.4
const RUN_BEYOND := 8.0
const RUN_SPEED := 5.5
const WALK_SPEED := 2.5
const THIEF_SPEED := 4.6
const LEG_NEAR := 14.0
const LEG_FAR := 24.0
const LEG_TRIES := 6
## Out of long legs after this many looks, he takes a short one, past the player if he must.
const DESPERATE_AFTER := 45
const DESPERATE_NEAR := 5.0
const PASSING_ROOM := 4.0
const LABEL_HEIGHT := 2.1
const LABEL_LIGHTEN := 0.4
const FORGET_UNSEEN := 18.0
const FORGET_ALWAYS := 45.0
const FORGET_HOSTILE := 60.0

## Loaded here, not preloaded: the scene's script leads back to this one.
var _street_pirate: PackedScene = load("res://src/enemies/StreetCutlassPirate.tscn")

var world: WorldGame
var island: Island
var rng: RandomNumberGenerator
## Untyped: the dead free themselves, and a freed body cannot sit in a typed array.
var men: Array = []
var stranger: StoryNPC
var recipient: StoryNPC
var _leftovers: Array = []
var _leg_from := Vector3.INF
var _next_leg := Vector3.INF
var _leg_looks := 0


func _init(owner_world: WorldGame, source: RandomNumberGenerator) -> void:
	world = owner_world
	rng = source


## Puts the encounter's armed men around `at`. False, with nobody left behind, if they do not fit.
func spawn_men(id: StringName, context: Dictionary, on_island: Island, at: Vector3) -> bool:
	island = on_island
	var people: Array = LandEncounterCatalog.ENCOUNTERS[id].cast
	var spots := _spots_around(at, people.size())
	if spots.size() < people.size():
		return false
	men = []
	for index in people.size():
		men.append(_spawn_man(id, people[index], context.holder, index, spots[index]))
	return true


## Adds up to `count` of `holder`'s gang around `at`, as many as fit.
func spawn_gang(holder: StringName, count: int, on_island: Island, at: Vector3) -> void:
	island = on_island
	men = living()
	for spot in _spots_around(at, count):
		var index: int = men.size() % TURF_MESHES[holder].size()
		men.append(_spawn_man(&"colors_check", {"name": "GangMan"}, holder, index, spot))


func spawn_stranger(person: Dictionary, at: Vector3) -> StoryNPC:
	var npc := StoryCharacterFactory.spawn(world, person.name, person.mesh, at, "")
	if npc:
		_face_player(npc)
	return npc


func living() -> Array:
	return men.filter(func(man) -> bool: return is_instance_valid(man) and not man.is_defeated)


func nearest_distance(to: Vector3) -> float:
	var nearest := INF
	for man in living():
		nearest = minf(nearest, man.global_position.distance_to(to))
	return nearest


func nearest_position(to: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var nearest := INF
	for man in living():
		var distance: float = man.global_position.distance_to(to)
		if distance < nearest:
			nearest = distance
			best = man.global_position
	return best


func is_mid_swing() -> bool:
	return living().any(func(man) -> bool: return man._attack_in_progress)


## Sends the men to stand abreast in front of the player, running if they must.
func approach(player: Player) -> void:
	var group := living()
	if group.is_empty():
		return
	var middle := Vector3.ZERO
	for man in group:
		middle += man.global_position / group.size()
	var away := middle - player.global_position
	# Talk range includes height. On a slope aim closer in the horizontal plane.
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	var player_moves := Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	for index in group.size():
		var side := (index - (group.size() - 1) * 0.5) * SPACING
		var goal: Vector3 = player.global_position + away * TALK_DISTANCE + away.cross(Vector3.UP) * side
		var far: bool = group[index].global_position.distance_to(player.global_position) > RUN_BEYOND
		group[index].walk_to(goal, RUN_SPEED if far or player_moves else WALK_SPEED, island)


func halt() -> void:
	for man in living():
		man.stop_walking()


func turn_hostile() -> void:
	var group := living()
	for index in group.size():
		group[index].turn_hostile(0.5 + 0.5 * index)


## Plans a thief's first dash from `at`. False if there is nowhere to run.
func has_way_out(on_island: Island, at: Vector3, chaser: Vector3) -> bool:
	island = on_island
	_plan_from(at)
	for attempt in LEG_TRIES:
		_look_for_leg(chaser)
		if _next_leg != Vector3.INF:
			return true
	return false


## Keeps the thief moving. The next leg is looked for while he runs this one, one try
## a call; with none found he hesitates, which is the player's chance.
func flee(player: Player) -> void:
	var group := living()
	if group.is_empty():
		return
	var thief: StreetCutlassPirate = group[0]
	if not thief.is_walking() and thief.global_position.distance_to(_leg_from) > 1.0:
		# Something stopped him short, so the leg planned from the far end is no use.
		_plan_from(thief.global_position)
	if _next_leg == Vector3.INF:
		_look_for_leg(player.global_position)
	if thief.is_walking() or _next_leg == Vector3.INF:
		return
	thief.walk_to(_next_leg, THIEF_SPEED, island)
	if thief.is_walking():
		_plan_from(_next_leg)


func _plan_from(point: Vector3) -> void:
	_leg_from = point
	_next_leg = Vector3.INF
	_leg_looks = 0


func _look_for_leg(chaser: Vector3) -> void:
	_leg_looks += 1
	var desperate := _leg_looks > DESPERATE_AFTER
	var point := Ground.find_point(world, island, _leg_from,
			DESPERATE_NEAR if desperate else LEG_NEAR, LEG_FAR, rng, false)
	if point == Ground.NOWHERE:
		return
	var away := (point - _leg_from).dot(_leg_from - chaser) > 0.0
	var closest := Geometry3D.get_closest_point_to_segment(chaser, _leg_from, point)
	if away or (desperate and closest.distance_to(chaser) > PASSING_ROOM):
		_next_leg = point


## Ends their part. They walk away and vanish once out of sight.
func dismiss() -> void:
	for man in living():
		man.stand_down()
		_leftovers.append(man)
	for npc in [stranger, recipient]:
		if is_instance_valid(npc):
			_leftovers.append(npc)
	_forget_everyone()


## Sends another crew's men away with these leftovers.
func see_off(others: Array) -> void:
	for man in others:
		man.stand_down()
		_leftovers.append(man)


## Removes everyone at once, for a death or a load.
func drop() -> void:
	for body in men + [stranger, recipient] + _leftovers:
		if is_instance_valid(body):
			body.queue_free()
	_leftovers = []
	_forget_everyone()


func sweep_leftovers(player_at: Vector3) -> void:
	var kept: Array = []
	for body in _leftovers:
		if not is_instance_valid(body) or body.is_queued_for_deletion() or body.get("is_defeated") == true:
			continue
		if _can_forget(body, player_at):
			body.queue_free()
			continue
		if body is StreetCutlassPirate and not body.combat_enabled and not body.is_walking():
			_walk_off(body)
		kept.append(body)
	_leftovers = kept


func is_leftover(body: Node) -> bool:
	return _leftovers.has(body)


func _forget_everyone() -> void:
	men = []
	stranger = null
	recipient = null


func _can_forget(body: Node3D, player_at: Vector3) -> bool:
	var distance := body.global_position.distance_to(player_at)
	if body.get("combat_enabled") == true:
		return distance > FORGET_HOSTILE
	return distance > FORGET_ALWAYS or (distance > FORGET_UNSEEN and not Ground.is_in_view(world, body.global_position))


func _walk_off(man: StreetCutlassPirate) -> void:
	var goal := Ground.find_point(world, island, man.global_position, LEG_NEAR, LEG_FAR, rng, false)
	if goal != Ground.NOWHERE:
		man.walk_to(goal, WALK_SPEED, island)


func _spots_around(at: Vector3, count: int) -> Array[Vector3]:
	var spots: Array[Vector3] = [at]
	for ring in [SPACING, SPACING * 2.0]:
		for step in 8:
			if spots.size() >= count:
				return spots
			var angle := TAU * step / 8.0
			var spot := Ground.standing_point(island, at + Vector3(cos(angle), 0.0, sin(angle)) * ring)
			if spot != Ground.NOWHERE and spots.all(func(taken: Vector3) -> bool: return taken.distance_to(spot) >= MIN_SPACING):
				spots.append(spot)
	return spots


## Dresses a combat body in the owner's colours; unknown owners read as pirates.
static func dress_by_owner(body: Node, owner: StringName, index: int) -> void:
	var meshes: Array = TURF_MESHES.get(owner, TURF_MESHES[&"pirates"])
	StoryCharacterFactory.dress_combat_body(body, meshes[index % meshes.size()])


func _spawn_man(id: StringName, person: Dictionary, holder: StringName, index: int, at: Vector3) -> StreetCutlassPirate:
	var man := _street_pirate.instantiate() as StreetCutlassPirate
	man.name = person.name
	man.walk_island = island
	var mesh: String = person.get("mesh", "")
	if id == &"colors_check":
		mesh = TURF_MESHES[holder][index]
		_arm_for_turf(man, holder, TURF_VARIANTS[holder][index])
	else:
		man.apply_loadout(&"pirates", KNIFE_VARIANT)
		man.garrison_owner = &""
		for stat in KNIFE_MAN:
			man.set(stat, KNIFE_MAN[stat])
	if id == &"poster_amateur":
		man.max_hp = AMATEUR_HP
	if LandEncounterCatalog.ENCOUNTERS[id].get("turf", false):
		man.set_meta("contract_target", &"turf")
	elif id == &"cutpurse_run":
		man.set_meta("contract_target", &"thief")
	StoryCharacterFactory.dress_combat_body(man, mesh)
	man.struck.connect(func(body: StreetCutlassPirate) -> void: struck.emit(body))
	world.add_child(man)
	man.global_position = at
	if id == &"cutpurse_run":
		man.cutlass.visible = false
	_face_player(man)
	return man


func _arm_for_turf(man: StreetCutlassPirate, holder: StringName, variant: int) -> void:
	man.apply_loadout(holder, variant)
	man.shoot_range = 0.0
	man.attack_damage = mini(man.attack_damage, TURF_MAX_DAMAGE)
	var label := Label3D.new()
	label.name = "TurfLabel"
	label.text = GarrisonLoadout.display_name_for(holder, variant)
	label.modulate = GarrisonLoadout.owner_chart_color(holder).lightened(LABEL_LIGHTEN)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.outline_size = 8
	label.position = Vector3.UP * LABEL_HEIGHT
	man.add_child(label)


func _face_player(body: Node3D) -> void:
	var look := world.player.global_position - body.global_position
	body.rotation.y = atan2(-look.x, -look.z)
