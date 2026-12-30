class_name StreetCutlassPirate
extends CutlassPirate
## A cutlass pirate who can also walk, run and stand about without a fight. While
## combat_enabled is off nothing hurts him: a blow from the player only emits `struck`,
## as does the first one to land on him in a raid.

signal struck(enemy: StreetCutlassPirate)

const Ground := preload("res://src/world/LandEncounterGround.gd")
const StreetPaths := preload("res://src/world/StreetPaths.gd")

const ARRIVE_RANGE := 0.3
const RUN_SPEED := 3.0
const PROBE_SECONDS := 0.25
const STUCK_SECONDS := 2.0
const STUCK_RANGE := 0.3
const BLOCKED_SECONDS := 1.5
## Feeling the way round other people.
const FEEL_SECONDS := 0.1
const FEEL_RANGE := 0.9
const FEEL_LIFT := 0.35
const FEEL_ANGLES: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 105.0, -105.0, 140.0, -140.0]
## Rather than turn any further than this, a fighter asks the man ahead to move.
const ASK_ANGLE := 35.0
## Stepping out of a fighter's way: to either side first, then on ahead of him.
const ASIDE_STEP := 1.2
const ASIDE_SPEED := 2.2
const ASIDE_SECONDS := 1.5
const ASIDE_ANGLES: Array[float] = [90.0, -90.0, 70.0, -70.0, 45.0, -45.0, 20.0, -20.0, 10.0, -10.0, 0.0]

## Standing about, he turns to watch the captain only within this many metres.
var watch_range := INF
## The other gang while a raid is on. He leaves the captain out of it until struck.
var rivals: Array = []
var walk_goal := Vector3.INF
var walk_speed := 2.5
var walk_island: Island
var _probe := 0.0
var _leg_time := 0.0
var _leg_start := Vector3.INF
var _blocked := 0.0
var _detour := false
var _feel := 0.0
var _turn := 0.0
var _paths: StreetPaths
var _aside := Vector3.INF
var _aside_left := 0.0
## Stands calmly behind another fighter until there is a way past.
var _waiting := false


func _ready() -> void:
	super()
	_challenge_barked = true
	$EnemyMarker.visible = false


## Tries a straight walk first. After a blockage, retry by the street corners.
func walk_to(goal: Vector3, speed: float, island: Island) -> void:
	if _blocked > 0.0:
		return
	if walk_goal == Vector3.INF:
		_leg_time = 0.0
		_leg_start = global_position
	walk_goal = goal
	walk_speed = speed
	walk_island = island


func is_walking() -> bool:
	return walk_goal != Vector3.INF


func stop_walking() -> void:
	walk_goal = Vector3.INF
	_detour = false


func turn_hostile(first_swing_delay: float = 0.5) -> void:
	stop_walking()
	$EnemyMarker.visible = true
	cutlass.visible = true
	_attack_timer = first_swing_delay
	force_hostile()
	combat_enabled = true


func stand_down() -> void:
	_cancel_attack()
	combat_enabled = false
	_aside = Vector3.INF
	rivals = []
	$EnemyMarker.visible = false


## Joins a fight between gangs, against the men in `others`.
func brawl(others: Array) -> void:
	rivals = others
	if combat_enabled:
		return
	stop_walking()
	cutlass.visible = true
	_aggro_forced = false
	combat_enabled = true


func _pick_target() -> Node3D:
	if rivals.is_empty():
		return super()
	var best: Node3D = null
	var nearest := INF
	for man in rivals:
		if is_instance_valid(man) and not man.is_defeated and global_position.distance_to(man.global_position) < nearest:
			nearest = global_position.distance_to(man.global_position)
			best = man
	var captain := GameState.player_ref as Player
	if _aggro_forced and is_instance_valid(captain) and not captain._is_dead \
			and global_position.distance_to(captain.global_position) < nearest:
		nearest = global_position.distance_to(captain.global_position)
		best = captain
	var crewman := _crew_attacker_within(nearest)
	return crewman if crewman else best


func _wants_player_fight() -> bool:
	return _aggro_forced if not rivals.is_empty() else super()


## A man in a street fight is no patrol, whoever's colours he wears.
func _is_lawful_patrolman() -> bool:
	return false


func _is_captains_business(attacker: Node) -> bool:
	return not attacker is StreetCutlassPirate or attacker.is_in_group(CREW_GROUP)


func take_damage(amount: int, attacker: Node) -> void:
	if is_defeated:
		return
	if not rivals.is_empty() and not _aggro_forced and attacker and attacker == GameState.player_ref:
		struck.emit(self)
	if combat_enabled:
		super(amount, attacker)
	elif attacker and attacker == GameState.player_ref:
		struck.emit(self)


func flash_hit() -> void:
	# Overlapping flashes would each keep the last one's swollen size.
	model.scale = Vector3.ONE
	super()


func _physics_process(delta: float) -> void:
	if is_defeated or combat_enabled:
		super(delta)
		if combat_enabled and not is_defeated:
			_ask_way()
		return
	_blocked = maxf(_blocked - delta, 0.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 24.0 * delta
	if _stun_timer > 0.0:
		_stun_timer -= delta
		_stop_horizontal(delta)
	elif _aside != Vector3.INF:
		_walk_aside(delta)
	elif is_walking():
		_walk_to_goal(delta)
	else:
		_stand_facing_player(delta)
	_slide_free(delta)


func _walk_to_goal(delta: float) -> void:
	var step := walk_goal - global_position
	step.y = 0.0
	var arrived := step.length() <= ARRIVE_RANGE
	var direction := step.normalized()
	if _detour:
		direction = _along_path(walk_goal, direction, delta)
	direction = _round_people(direction, delta)
	# At the end of a way that stops short of the goal there is nowhere left to go.
	if arrived or direction.is_zero_approx() or _is_blocked(direction, delta):
		stop_walking()
		_detour = not arrived
		_blocked = 0.0 if arrived else BLOCKED_SECONDS
		return
	_head(direction, walk_speed)


func _head(direction: Vector3, speed: float) -> void:
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	rotation.y = atan2(-direction.x, -direction.z)
	var run := speed > RUN_SPEED
	_play_locomotion(&"run" if run else &"walk", 0.15, speed, 3.3 if run else 2.2)


## Asks any man at ease that he has run into to let him by.
func _ask_way() -> void:
	for index in get_slide_collision_count():
		_ask(get_slide_collision(index).get_collider(), -global_basis.z)


func _ask(body: Object, path: Vector3) -> void:
	var man := body as StreetCutlassPirate
	if man and not man.combat_enabled and not man.is_defeated:
		man.make_way(self, path)


## Walks a step out of `fighter`'s `path`, where there is dry, level room for it.
func make_way(fighter: StreetCutlassPirate, path: Vector3) -> void:
	if _aside != Vector3.INF or _stun_timer > 0.0:
		return
	var island: Island = walk_island if walk_island else fighter.walk_island
	var from := _feel_from()
	path = Vector3(path.x, 0.0, path.z).normalized()
	var offset := global_position - fighter.global_position
	var side := 1.0 if offset.dot(path.rotated(Vector3.UP, PI / 2.0)) >= 0.0 else -1.0
	for angle in ASIDE_ANGLES:
		var step := path.rotated(Vector3.UP, deg_to_rad(angle) * side) * ASIDE_STEP
		if not test_move(from, step) \
				and Ground.path_clear(island, global_position, global_position + step):
			_aside = global_position + step
			_aside_left = ASIDE_SECONDS
			return


func _walk_aside(delta: float) -> void:
	_aside_left -= delta
	var step := _aside - global_position
	step.y = 0.0
	if step.length() > ARRIVE_RANGE and _aside_left > 0.0:
		_head(step.normalized(), ASIDE_SPEED)
		return
	_aside = Vector3.INF
	# The leg he was on is timed afresh from where he now stands.
	_leg_time = 0.0
	_leg_start = global_position
	_stop_horizontal(delta)


## Which way to set off for `target`, round walls and furniture.
func _along_path(target: Vector3, straight: Vector3, delta: float) -> Vector3:
	if walk_island == null:
		return straight
	if _paths == null or not _paths.covers(global_position):
		_paths = StreetPaths.around(walk_island, global_position)
	return _paths.heading(self, target, straight, delta)


func _steer(direction: Vector3, delta: float) -> Vector3:
	var way := _along_path(_pick_target().global_position, direction, delta)
	var heading := _round_people(way, delta)
	if way == Vector3.ZERO or _waiting:
		_waiting = true
		return Vector3.ZERO
	rotation.y = atan2(-heading.x, -heading.z)
	return heading


## `way`, turned past whoever is standing in it.
func _round_people(way: Vector3, delta: float) -> Vector3:
	_feel -= delta
	if _feel <= 0.0:
		_feel = FEEL_SECONDS
		_turn = _open_turn(way)
	return way.rotated(Vector3.UP, _turn)


## Lifted over whatever he could step on, or as far as low eaves let him: up
## against them every way looks blocked.
func _feel_from() -> Transform3D:
	var lift := Vector3.UP * FEEL_LIFT
	var roof := KinematicCollision3D.new()
	return global_transform.translated(roof.get_travel() if test_move(global_transform, lift, roof) else lift)


## The smallest turn that leads past the people in the way, never into something
## solid. A fighter with no easy way round asks the man ahead to let him by.
## With no room at all he may have to wait.
func _open_turn(direction: Vector3) -> float:
	var from := _feel_from()
	var hit := KinematicCollision3D.new()
	var ahead: Object = null
	_waiting = false
	for angle in FEEL_ANGLES:
		var turn := deg_to_rad(angle)
		if combat_enabled and absf(angle) > ASK_ANGLE:
			_ask(ahead, direction)
		if not test_move(from, direction.rotated(Vector3.UP, turn) * FEEL_RANGE, hit) \
				or (turn == 0.0 and not hit.get_collider() is CharacterBody3D):
			return turn
		if turn == 0.0:
			ahead = hit.get_collider()
	_waiting = _is_behind_a_fighter(from, direction)
	return 0.0


## True when the man straight ahead is fighting too and is the nearer to the captain.
func _is_behind_a_fighter(from: Transform3D, direction: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	var captain := GameState.player_ref as Node3D
	if not is_instance_valid(captain) or not test_move(from, direction * FEEL_RANGE, hit):
		return false
	var man := hit.get_collider() as StreetCutlassPirate
	return man != null and man.combat_enabled and not man.is_defeated \
			and man.global_position.distance_to(captain.global_position) \
			< global_position.distance_to(captain.global_position)


func _play_locomotion(animation_name: StringName, blend: float, planar_speed: float, reference_speed: float) -> void:
	if _waiting and combat_enabled:
		_play(&"idle", blend)
		return
	super(animation_name, blend, planar_speed, reference_speed)


func _is_blocked(direction: Vector3, delta: float) -> bool:
	_leg_time += delta
	if _leg_time >= STUCK_SECONDS:
		if global_position.distance_to(_leg_start) < STUCK_RANGE:
			return true
		_leg_time = 0.0
		_leg_start = global_position
	_probe -= delta
	if _probe > 0.0:
		return false
	_probe = PROBE_SECONDS
	return Ground.standing_point(walk_island, global_position + direction,
			Ground.MIN_PATH_HEIGHT, Ground.MAX_PATH_SLOPE) == Ground.NOWHERE


func _stand_facing_player(delta: float) -> void:
	_stop_horizontal(delta)
	var target := GameState.player_ref as Node3D
	if is_instance_valid(target) and global_position.distance_to(target.global_position) <= watch_range:
		var look := target.global_position - global_position
		rotation.y = atan2(-look.x, -look.z)
	if animation_player and not _attack_in_progress:
		animation_player.speed_scale = 1.0
		_play(&"idle", 0.2)
