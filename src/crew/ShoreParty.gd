extends Node
## Brings the captain's named crew ashore: who comes, where they walk, whom they
## fight, and when they go back aboard. Nothing here is saved.

const Ground := preload("res://src/world/LandEncounterGround.gd")
const CrewDuty := preload("res://src/crew/CrewDutySystem.gd")
const MATE_SCRIPT := preload("res://src/crew/ShoreMate.gd")

const PARTY_SIZE := 2
## The men who were knocked out: they stay aboard until the captain has been back.
const LAID_UP_FLAG := &"shore_laid_up"
const MATE_HP := 70
const MATE_DAMAGE := 5
const FALLBACK_MESH := "Character_Pirate_Deckhand_01"
const LABEL_HEIGHT := 2.25
const LABEL_COLOUR := Color(0.75, 0.92, 1.0)
const LOOK_SECONDS := 0.25
## Where each walks: metres to the captain's side and behind.
const SLOTS: Array[Vector2] = [Vector2(-0.9, 2.7), Vector2(0.9, 3.3)]
const SLOT_REACHED := 0.6
## A standing captain is left alone by anyone this close.
const SETTLE_RANGE := 4.5
const RUN_BEYOND := 8.0
const WALK_SPEED := 3.0
const RUN_SPEED := 7.5
const STILL_SPEED := 0.3
const LOST_RANGE := 35.0
## No farther than this in this time: he is stuck, or paces up and down behind a wall.
const STUCK_SECONDS := 4.0
const STUCK_RANGE := 4.0
## After finding nowhere hidden to set him down, how long before looking again.
const SEARCH_AGAIN_SECONDS := 2.0
const FIGHT_RANGE := 12.0
const REACH_SLACK := 0.5
const STRUCK_SECONDS := 8.0
## Left on the shore, they go once this far off and out of sight.
const STRANDED_RANGE := 12.0
const ARRIVE_NEAR := 4.0
const ARRIVE_FAR := 14.0
const CATCH_UP_NEAR := 4.0
const CATCH_UP_FAR := 12.0
## After this long with nowhere hidden to come from, they arrive in view.
const ARRIVE_PATIENCE := 3.0
const BEHIND_TRIES := 4
## How far from a captain against a wall to look for open ground.
const BESIDE_REACH := 3
const CHEST := Vector3.UP * 1.2
const BODY_SECONDS := 3.0
const BARK_SECONDS := 60.0
const BARK_SPREAD := 60.0
const BARKS: Array[String] = [
	"Right behind you, Captain.",
	"Solid ground. I'd almost forgot it.",
	"Say the word and we'll draw steel.",
	"Keep an eye on the alleys, Captain.",
]

## The first landing of a session is announced.
static var _greeted := false

## Loaded here, not preloaded: the scene's script leads back to this one.
var _mate_scene: PackedScene = load("res://src/enemies/StreetCutlassPirate.tscn")

var world: Node
var island: Island
var _party: Array = []
## Crew id to the body ashore.
var _bodies := {}
var _struck = null
var _struck_until := 0.0
var _clock := 0.0
var _next_look := 0.0
var _waited := 0.0
var _bark_at := 0.0
var _rng := RandomNumberGenerator.new()


func setup(owner_world: Node) -> void:
	world = owner_world
	_rng.randomize()
	Events.game_loaded.connect(func(_slot: int) -> void: dismiss())
	Events.player_respawned.connect(dismiss)
	world.player.weapon_hit.connect(_on_captain_hit)


static func choose(ids: Array, loyalty: Dictionary) -> Array:
	var ranked := ids.duplicate()
	ranked.sort_custom(func(a, b) -> bool:
		var first: int = loyalty.get(a, 50)
		var second: int = loyalty.get(b, 50)
		return ids.find(a) < ids.find(b) if first == second else first > second)
	return ranked.slice(0, PARTY_SIZE)


## Everyone ashore, standing or knocked out.
func bodies() -> Array:
	return _bodies.values().filter(func(body) -> bool: return is_instance_valid(body) and not body.is_queued_for_deletion())


func dismiss() -> void:
	for body in bodies():
		body.queue_free()
	_bodies.clear()
	_party.clear()
	_struck = null
	island = null
	_waited = 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	var captain: Player = world.player
	if not is_instance_valid(captain):
		return
	if world.player_aboard:
		GameState.story_state.story_flags.erase(LAID_UP_FLAG)
		dismiss()
	elif captain._is_dead:
		dismiss()
	elif _clock >= _next_look:
		_next_look = _clock + LOOK_SECONDS
		_look()


func _look() -> void:
	var ashore := _island_ashore()
	if island and ashore and ashore != island:
		dismiss()
	if ashore == null:
		_leave_on_the_shore()
		return
	if world.interior_director and not world.interior_director.get_service_interior().is_empty():
		_hold_all()
		return
	island = ashore
	_muster()
	var slot := 0
	for mate in bodies():
		if not mate.is_defeated:
			_lead(mate, slot)
			slot += 1
	_bark()


## The island the captain is walking on, or null when swimming, afloat or at sea.
func _island_ashore() -> Island:
	var captain: Player = world.player
	if captain.is_swimming:
		return null
	for craft in [world.dinghy_director, world.harbor_craft_director]:
		if craft and craft.is_active():
			return null
	return Ground.island_under(world, captain.global_position)


func _hold_all() -> void:
	for mate in bodies():
		mate.ease_off()
		mate.stop_walking()


func _leave_on_the_shore() -> void:
	_hold_all()
	for mate in bodies():
		if mate.global_position.distance_to(world.player.global_position) > STRANDED_RANGE \
				and not Ground.is_in_view(world, mate.global_position):
			mate.queue_free()


func _muster() -> void:
	if not world.player.is_on_floor() or not world.crew_duty_system:
		return
	var recruited: Array[StringName] = world.crew_duty_system.get_recruited_ids()
	for id: StringName in _party.duplicate():
		if not recruited.has(id):
			var body = _bodies.get(id)
			if is_instance_valid(body):
				body.queue_free()
			_bodies.erase(id)
			_party.erase(id)
	if _party.is_empty():
		_party = _pick_party()
	var arrived: Array[String] = []
	var missing := false
	for id: StringName in _party:
		var body = _bodies.get(id)
		if _laid_up().has(id) or (is_instance_valid(body) and not body.is_queued_for_deletion()):
			continue
		var spot := _arrival_spot()
		if spot == Ground.NOWHERE:
			missing = true
			continue
		_land(id, spot)
		arrived.append(CrewDuty.CREW[id].name)
	_waited = _waited + LOOK_SECONDS if missing else 0.0
	if not arrived.is_empty():
		_greet(arrived)


func _laid_up() -> Array:
	return GameState.story_state.get_flag(LAID_UP_FLAG, [])


## Nobody takes the place of a man who was knocked out.
func _pick_party() -> Array:
	var ids: Array = world.crew_duty_system.get_recruited_ids().filter(
			func(id: StringName) -> bool:
				return not _laid_up().has(id) and not world.crew_duty_system.is_injured(id))
	var loyalty := {}
	for id: StringName in ids:
		loyalty[id] = int(GameState.story_state.get_flag(StringName("crew_%s_loyalty" % id), 50))
	return (_laid_up() + choose(ids, loyalty)).slice(0, PARTY_SIZE)


func _greet(names: Array[String]) -> void:
	_bark_at = _clock + BARK_SECONDS + _rng.randf_range(0.0, BARK_SPREAD)
	if _greeted:
		return
	_greeted = true
	var verb := "follows" if names.size() == 1 else "follow"
	Events.toast_requested.emit("CREW ASHORE", "%s %s you ashore." % [" and ".join(names), verb])


func _arrival_spot() -> Vector3:
	var spot := _point_behind(ARRIVE_NEAR, ARRIVE_FAR, true)
	if spot == Ground.NOWHERE and _waited >= ARRIVE_PATIENCE:
		spot = _point_behind(ARRIVE_NEAR, ARRIVE_FAR, false)
	return spot


func _point_behind(near: float, far: float, unseen: bool) -> Vector3:
	var at := _open_ground_by_captain()
	var facing: Vector3 = world.player.get_facing()
	# With a wall at his back, anywhere out of sight will do.
	var elsewhere := Ground.NOWHERE
	for attempt in BEHIND_TRIES:
		var point := Ground.find_point(world, island, at, near, far, _rng, unseen)
		if point == Ground.NOWHERE:
			continue
		if (point - at).dot(facing) < 0.0:
			return point
		if unseen:
			elsewhere = point
	return elsewhere


## Where the captain stands, or the nearest open ground beside him when he is
## against a wall or under eaves: no walk would count as reaching him there.
func _open_ground_by_captain() -> Vector3:
	var at: Vector3 = world.player.global_position
	for reach in BESIDE_REACH + 1:
		for step in 8:
			var spot := Ground.standing_point(island, at + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 8.0) * reach,
					Ground.MIN_PATH_HEIGHT, Ground.MAX_PATH_SLOPE)
			if spot != Ground.NOWHERE and _in_reach(at, spot):
				return spot
	return at


## Nothing solid stands between the captain and `spot`.
func _in_reach(at: Vector3, spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + CHEST, spot + CHEST, Ground.SOLID_MASK)
	return world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func make_mate(id: StringName) -> CharacterBody3D:
	var entry: Dictionary = CrewDuty.CREW[id]
	var mate := _mate_scene.instantiate()
	mate.set_script(MATE_SCRIPT)
	mate.name = "Shore_%s" % id
	mate.combat_enabled = false
	mate.apply_loadout(&"pirates")
	mate.garrison_owner = &""
	mate.max_hp = MATE_HP
	mate.attack_damage = MATE_DAMAGE
	if not StoryCharacterFactory.dress_combat_body(mate, entry.get("character", FALLBACK_MESH)):
		StoryCharacterFactory.dress_combat_body(mate, FALLBACK_MESH)
	_dress_look(mate, entry.get("character", FALLBACK_MESH), entry.get("look", &""))
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = entry.name
	label.modulate = LABEL_COLOUR
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.outline_size = 8
	label.position = Vector3.UP * LABEL_HEIGHT
	mate.add_child(label)
	mate.knocked_out.connect(_on_knocked_out.bind(id))
	return mate


## The mate's rig has no skull or sabre, so he borrows them as his figure shows them aboard.
func _dress_look(mate: Node, character: String, look: StringName) -> void:
	var donor := StoryCharacterFactory.build_model_for_character(character)
	var skeletons := mate.find_children("*", "Skeleton3D", true, false)
	if donor != null:
		StoryCharacterFactory.apply_look(donor, look)
		var sabre := donor.find_child(StoryCharacterFactory.FEMALE_SABRE, true, false)
		if sabre != null and not skeletons.is_empty():
			skeletons[0].add_child(sabre.get_parent().duplicate())
		donor.free()
	StoryCharacterFactory.apply_look(mate, look)


func _land(id: StringName, at: Vector3) -> void:
	var mate := make_mate(id)
	world.add_child(mate)
	mate.global_position = at
	# He would otherwise snag on the captain he is following.
	mate.add_collision_exception_with(world.player)
	_bodies[id] = mate


func _on_knocked_out(mate: Node, id: StringName) -> void:
	GameState.story_state.set_flag(LAID_UP_FLAG, _laid_up() + [id])
	Events.toast_requested.emit("MAN DOWN", "%s is carried back to the ship." % CrewDuty.CREW[id].name)
	var fade := mate.create_tween()
	fade.tween_interval(BODY_SECONDS)
	fade.tween_callback(mate.queue_free)


func _lead(mate: Node, slot: int) -> void:
	var gap: float = mate.global_position.distance_to(world.player.global_position)
	if (gap > LOST_RANGE or mate.held >= STUCK_SECONDS) and _bring_up(mate):
		return
	var foe := foe_for(mate)
	if foe:
		mate.engage(foe)
		var reach: float = mate.attack_range + REACH_SLACK
		_note_headway(mate, mate.global_position.distance_to(foe.global_position) <= reach)
		return
	mate.ease_off()
	_follow(mate, slot, gap)


func slot_point(slot: int) -> Vector3:
	var ahead: Vector3 = world.player.get_facing()
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var side := ahead.cross(Vector3.UP)
	var offset := SLOTS[slot % SLOTS.size()]
	return world.player.global_position + side * offset.x - ahead * offset.y


func _follow(mate: Node, slot: int, gap: float) -> void:
	var goal := slot_point(slot)
	var speed: Vector3 = world.player.velocity
	var still := Vector2(speed.x, speed.z).length() < STILL_SPEED
	var away := goal - mate.global_position as Vector3
	if (still and gap <= SETTLE_RANGE) or Vector2(away.x, away.z).length() <= SLOT_REACHED:
		mate.stop_walking()
		mate.running = false
		mate.held = 0.0
		return
	# Something fills the way: he waits there rather than pace behind it.
	if still and gap <= RUN_BEYOND and mate.held >= STUCK_SECONDS:
		mate.stop_walking()
		mate.running = false
		return
	mate.running = gap > RUN_BEYOND or (mate.running and gap > SETTLE_RANGE)
	mate.walk_to(goal, RUN_SPEED if mate.running else WALK_SPEED, island)
	_note_headway(mate, gap <= SETTLE_RANGE)


## Counts how long he has been trying to get somewhere without coming away from where he was.
func _note_headway(mate: Node, there: bool) -> void:
	if there or mate.mark == Vector3.INF or mate.global_position.distance_to(mate.mark) >= STUCK_RANGE:
		mate.mark = mate.global_position
		mate.held = 0.0
	else:
		mate.held += LOOK_SECONDS


## Sets a lost or stuck man down behind the captain, where nobody sees him arrive.
func _bring_up(mate: Node) -> bool:
	if _clock < mate.retry_at:
		return false
	var point := _point_behind(CATCH_UP_NEAR, CATCH_UP_FAR, true)
	if point == Ground.NOWHERE:
		mate.retry_at = _clock + SEARCH_AGAIN_SECONDS
		return false
	mate.ease_off()
	mate.stop_walking()
	mate.velocity = Vector3.ZERO
	mate.global_position = point
	mate.mark = Vector3.INF
	mate.held = 0.0
	return true


## The nearest man he may fight, or null.
func foe_for(mate: Node) -> Node3D:
	if is_instance_valid(world.captain_opponent) or is_instance_valid(world._duel_ship):
		return null
	var best: Node3D = null
	var nearest := INF
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var distance: float = mate.global_position.distance_to(enemy.global_position)
		if distance < nearest and _is_fair(enemy):
			nearest = distance
			best = enemy
	return best


func _is_fair(enemy: Node) -> bool:
	if enemy.is_in_group(CutlassPirate.CREW_GROUP) or enemy.get("is_defeated") == true \
			or enemy.get("combat_enabled") != true or _is_raid_bystander(enemy) \
			or enemy.global_position.distance_to(world.player.global_position) > FIGHT_RANGE:
		return false
	if is_instance_valid(_struck) and _struck == enemy and _clock < _struck_until:
		return true
	# A gunman has no say in it: armed and in combat, he is after the captain.
	return not enemy.has_method("_wants_player_fight") or enemy._wants_player_fight()


## In a raid, a side the captain has not struck is none of their business.
func _is_raid_bystander(enemy: Node) -> bool:
	var turf = world.turf_director
	if not turf or not turf.life.raid:
		return false
	var raid = turf.life.raid
	if enemy not in raid.raiders.men and enemy not in raid.street.cast.men:
		return false
	return enemy.garrison_owner not in raid.against


func _on_captain_hit(target: Node, _damage: int) -> void:
	_struck = target
	_struck_until = _clock + STRUCK_SECONDS


func _bark() -> void:
	var standing := bodies().filter(func(mate) -> bool: return not mate.is_defeated)
	if standing.is_empty() or _clock < _bark_at:
		return
	_bark_at = _clock + BARK_SECONDS + _rng.randf_range(0.0, BARK_SPREAD)
	var mate = standing[_rng.randi_range(0, standing.size() - 1)]
	var speaker := (mate.get_node("NameLabel") as Label3D).text
	Events.toast_requested.emit(speaker.to_upper(), BARKS[_rng.randi_range(0, BARKS.size() - 1)])
