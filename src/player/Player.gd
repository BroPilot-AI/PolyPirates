class_name Player extends CharacterBody3D

signal weapon_swung
signal weapon_hit(target: Node, damage: int)
signal shot_fired(projectile_scene: PackedScene, origin: Vector3, direction: Vector3)
signal died()

const PISTOL_PROJECTILE_SCENE := preload("res://src/combat/PistolProjectile.tscn")
const MUZZLE_FLASH_SCENE := preload("res://src/combat/MuzzleFlash.tscn")
const ARMOURY_CATALOG := preload("res://src/weapons/ArmouryCatalog.gd")
const SHOT_EFFECTS := preload("res://src/combat/ShotEffects.gd")
const BLOCK_WALK_SPEED := 1.8
const BLOCK_STAMINA_COST := 15.0
## Share of a blocked blade hit that still gets through.
const BLOCK_DAMAGE_SHARE := 0.25
## Smallest facing-to-attacker dot product the guard covers: about 70 degrees each side.
const BLOCK_FRONT_DOT := 0.35
const PARRY_WINDOW := 0.2
## A press this soon after the last one only blocks, so mashing never parries.
const PARRY_REARM_SECONDS := 0.5
const PARRY_STUN_SECONDS := 1.2
const COUNTER_WINDOW := 0.82
const CUTLASS_RADIUS := 1.35
const CUTLASS_REACH := 1.25
## Where the guarding blade sits from the player's feet, for the sparks.
const GUARD_REACH := 0.5
const GUARD_HEIGHT := 1.5
## The captain climbs whatever the townsfolk can walk onto, and a little to spare.
const STEP_UP := Grounding.WALK_STEP + 0.05
## How far ahead a step is felt for.
const STEP_REACH := 0.2
## Metres per second at which the body and the camera catch up after a step.
const STEP_EASE := 2.5
## A push this long that does not get him this far leads nowhere.
const WEDGED_SECONDS := 0.6
const WEDGED_RANGE := 0.3
## Places he stood lately, a step apart, are the way back out. Far from the last one, he was moved.
const TRAIL_STEP := 1.0
const TRAIL_LENGTH := 10
const TRAIL_BREAK := 8.0
## The way out of a tight spot he did not walk into: how far, over what, and how deep the ground may lie.
const WAY_OUT := 1.2
const WAY_OUT_OVER := 1.0
const WAY_OUT_DROP := 3.0
const REACTION_TIME := 3.0 ## Seconds.
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 7.0
@export var walk_footstep_interval: float = 0.44
@export var sprint_footstep_interval: float = 0.29
@export var jump_velocity: float = 6.0
@export var acceleration: float = 10.0
@export var turn_speed: float = 14.0
## Quick enough that he faces his target before the ball leaves.
@export var aim_turn_speed: float = 30.0
@export var gravity: float = 24.0
@export var swim_speed: float = 3.0
@export var swim_vertical_speed: float = 2.8
@export var water_surface_height: float = 0.0
@export var swim_surface_height: float = -0.65
@export var swim_entry_height: float = -0.35
@export var max_breath: float = 20.0
@export var breath_recovery_rate: float = 5.0
@export var drowning_damage: int = 8
@export var drowning_interval: float = 1.0

@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")
@onready var anim_tree: AnimationTree = get_node_or_null("AnimationTree")
@onready var state_machine: StateMachine = get_node_or_null("StateMachine")
@onready var stats: PlayerStats = $PlayerStats
@onready var inventory: PlayerInventory = $PlayerInventory
@onready var animation_controller: PlayerAnimationController = $PlayerAnimationController
var last_shot_origin: Vector3
var last_shot_direction: Vector3
var last_projectile: Node
var last_projectile_hit_name: String = ""
var last_projectile_hit_position: Vector3
var last_muzzle_flash: Node3D
var muzzle_flashes_spawned: int = 0
var is_swimming: bool = false
var current_breath: float = 20.0
var _drowning_timer: float = 0.0
var equipped_weapon_id: StringName = &""
var equipped_weapon_damage: int = 0
var footsteps_emitted: int = 0
var _footstep_timer: float = 0.0
var _is_dead: bool = false
## How far the body on screen still trails behind the captain after a step up.
var step_lag := Vector3.ZERO
var _trail: Array[Vector3] = []
var _still_at := Vector3.INF
var _push := Vector3.ZERO
var _push_time: float = 0.0
var _blocked_ways: Array[Vector3] = []
var _counter_target: Node3D
var _counter_left := 0.0
var _guard_held := false
var _block_press_age: float = PARRY_REARM_SECONDS
var _parry_armed: bool = false


## A panel may close in _input, before physics polls the same button.
## Keep the exact event per action so the next deliberate press still works.
const POLLED_PRESSES := [&"switch_weapon", &"cannon_fire", &"anchor_toggle", &"repair_ship", &"bail_water", &"jump", &"block"]
var _panel_presses: Dictionary[StringName, InputEvent] = {}


func _remember_panel_input(event: InputEvent) -> void:
	if not is_inside_tree() or not event.is_pressed() or event.is_echo():
		return
	if not (get_tree().paused or is_reading() or _is_in_dialogue()):
		return
	for action: StringName in POLLED_PRESSES:
		if event.is_action_pressed(action):
			_panel_presses[action] = event
	# Closing a panel can leave its button held across many physics ticks.
	# Release only mapped gameplay actions. UI actions still receive the event.
	for action: StringName in SettingsService.HELD_ACTIONS:
		if event.is_action_pressed(action):
			Input.action_release(action)


func panel_used_press(action: StringName) -> bool:
	return _panel_presses.has(action) and Input.is_action_just_pressed_by_event(action, _panel_presses[action])


func _ready() -> void:
	get_window().window_input.connect(_remember_panel_input)
	current_breath = max_breath
	animation_controller.sword_hit_requested.connect(_resolve_cutlass_hit)
	animation_controller.gun_bash_hit_requested.connect(_resolve_gun_bash)
	animation_controller.pistol_fire_requested.connect(_spawn_pistol_projectile)
	animation_controller.rifle_fire_requested.connect(_spawn_pistol_projectile)


func _physics_process(delta: float) -> void:
	_track_block_press(delta)
	_update_swimming_state()
	advance_breath(delta, is_submerged())
	if is_swimming:
		_process_swimming(delta)
	else:
		_process_land_movement(delta)
	_free_if_wedged(delta)


## Puts a captain who is jammed between rocks or walls back where he last stood.
func _free_if_wedged(delta: float) -> void:
	var footing := is_on_floor() or is_swimming
	if _trail and Vector2(global_position.x - _trail.back().x, global_position.z - _trail.back().z).length() > TRAIL_BREAK:
		_trail.clear()
	if footing and (_trail.is_empty() or global_position.distance_to(_trail.back()) > TRAIL_STEP):
		_trail.append(global_position)
		if _trail.size() > TRAIL_LENGTH:
			_trail.pop_front()
	if global_position.distance_to(_still_at) > WEDGED_RANGE:
		_still_at = global_position
		_push = Vector3.ZERO
		_blocked_ways.clear()
	var push := _get_camera_relative_direction() if footing else Vector3.DOWN
	if push.dot(_push) < 0.9:
		_push = push
		_push_time = 0.0
	_push_time += delta
	if push == Vector3.ZERO or _push_time < WEDGED_SECONDS:
		return
	_push_time = 0.0
	# Beside a plain wall the way back is open. Nobody hangs in the air.
	if not footing or _blocked_ways.any(func(way: Vector3) -> bool: return way.dot(push) < -0.7):
		while _trail.size() > 1 and global_position.distance_to(_trail.back()) < TRAIL_STEP:
			_trail.pop_back()
		# A saved game can start him in a tight spot, with no way in to follow back.
		var lost := _trail.is_empty() or global_position.distance_to(_trail.back()) < TRAIL_STEP
		var back: Vector3 = global_position if _trail.is_empty() else _trail.pop_back()
		global_position = _open_ground_near(back) if lost else back
		velocity = Vector3.ZERO
	else:
		_blocked_ways.append(push)


## Ground beside a spot with room for him and no wall in between, or else the spot itself.
func _open_ground_near(spot: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var over := spot + Vector3.UP * WAY_OUT_OVER
	var hit := KinematicCollision3D.new()
	for turn in 8:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0) * WAY_OUT
		# Walls stop a ray from their front only, so look both ways.
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + ahead, collision_mask, [get_rid()])) \
				or space.intersect_ray(PhysicsRayQueryParameters3D.create(over + ahead, over, collision_mask, [get_rid()])):
			continue
		var there := Transform3D(global_basis, spot + ahead + Vector3.UP * STEP_UP)
		if not test_move(there, Vector3.ZERO, null, safe_margin, true) \
				and test_move(there, Vector3.DOWN * WAY_OUT_DROP, hit) \
				and hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
			return there.origin + hit.get_travel()
	return spot


func _process_land_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	var direction := _get_camera_relative_direction()
	var moving := direction.length_squared() > 0.01
	var blocking := is_blocking()
	var wants_sprint := Input.is_action_pressed("sprint") and moving and not blocking and stats.can_sprint()
	var speed := sprint_speed if wants_sprint else walk_speed
	if blocking:
		speed = BLOCK_WALK_SPEED
	var target_velocity := direction * speed
	velocity.x = lerpf(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = lerpf(velocity.z, target_velocity.z, acceleration * delta)
	# Both a block and a parry keep the cued facing, including the first
	# held tick before the input edge. A longer guard follows the camera.
	var committing := blocking and (not _guard_held or _block_press_age <= PARRY_WINDOW)
	_guard_held = blocking
	# Settle a stationary parry toward the crossed blades, even for a glancing
	# blow at the edge of the guard. A movement command takes control back.
	if moving or not _has_opening() or not animation_controller.sword_equipped:
		_counter_target = null
	# A second blade can still land on the opposite edge of the same guard.
	if _counter_target and not committing:
		_face_movement((_counter_target.global_position - global_position).slide(Vector3.UP), delta)
	elif not committing:
		var shooting := animation_controller != null and animation_controller.is_shooting()
		_face_movement(-camera_pivot.global_basis.z if (blocking or shooting) and camera_pivot else direction,
				delta, aim_turn_speed if shooting else turn_speed)
	stats.advance_stamina(delta, wants_sprint, moving)

	if Input.is_action_just_pressed("jump") and not panel_used_press(&"jump") and is_on_floor() and not is_reading():
		var menu := get_node_or_null("../PauseMenu") as PauseMenu
		if not menu or not menu.used_jump_for_dialogue():
			# Always allow the jump; tax stamina when any remains.
			if stats.current_stamina > 0:
				stats.try_spend_stamina(10.0)
			velocity.y = jump_velocity

	if moving and is_on_floor() and velocity.y <= 0.0:
		_step_up(direction)
	move_and_slide()
	_update_footsteps(delta, moving, wants_sprint)


## Climbs a step in the way, such as a shop's sill: up, forward and down onto it.
func _step_up(direction: Vector3) -> void:
	var ahead := direction * STEP_REACH
	var lift := Vector3.UP * STEP_UP
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, ahead, hit) or hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return
	var raised := global_transform.translated(lift)
	if test_move(global_transform, lift) or test_move(raised, ahead) \
			or not test_move(raised.translated(ahead), -lift, hit) \
			or hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return
	var climb := ahead + lift + hit.get_travel()
	global_position += climb
	step_lag -= climb


## Runs at the helm and at the oars too, where the captain's physics rest.
func _process(delta: float) -> void:
	if step_lag == Vector3.ZERO:
		return
	step_lag = step_lag.move_toward(Vector3.ZERO, STEP_EASE * delta)
	($Model as Node3D).position = step_lag


func _update_footsteps(delta: float, moving: bool, sprinting: bool) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if not moving or not is_on_floor() or horizontal_speed < 0.6:
		# Retain a short lead-in so starting to move feels responsive without
		# producing a footfall every time the player feathers a movement key.
		_footstep_timer = minf(_footstep_timer, 0.08)
		return
	_footstep_timer -= delta
	if _footstep_timer > 0.0:
		return
	var surface := _detect_footstep_surface()
	var intensity := 1.0 if sprinting else 0.68
	Events.player_footstep.emit(global_position, surface, intensity)
	footsteps_emitted += 1
	_spawn_footstep_dust(surface, intensity)
	_footstep_timer = sprint_footstep_interval if sprinting else walk_footstep_interval


func _detect_footstep_surface() -> StringName:
	if not is_inside_tree():
		return &"sand"
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.35, global_position + Vector3.DOWN * 1.15, collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return &"sand"
	var collider := hit.get("collider") as Node
	if collider == null:
		return &"sand"
	var surface_hint := collider.name.to_lower()
	if collider.get_parent() != null:
		surface_hint += " " + collider.get_parent().name.to_lower()
	if "dock" in surface_hint or "pier" in surface_hint or "plank" in surface_hint or "ship" in surface_hint or "deck" in surface_hint:
		return &"wood"
	if "stone" in surface_hint or "fort" in surface_hint or "road" in surface_hint or "brick" in surface_hint:
		return &"stone"
	return &"sand"


func _spawn_footstep_dust(surface: StringName, intensity: float) -> void:
	if not is_inside_tree():
		return
	var particles := GPUParticles3D.new()
	particles.name = "FootstepDust"
	particles.one_shot = true
	particles.amount = 7 if intensity > 0.8 else 4
	particles.lifetime = 0.34
	particles.explosiveness = 1.0
	particles.visibility_aabb = AABB(Vector3(-0.65, -0.1, -0.65), Vector3(1.3, 1.0, 1.3))
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3.UP
	material.spread = 52.0
	material.initial_velocity_min = 0.35
	material.initial_velocity_max = 0.8 * intensity
	material.gravity = Vector3(0.0, -1.6, 0.0)
	material.scale_min = 0.035
	material.scale_max = 0.09
	match surface:
		&"wood":
			material.color = Color(0.48, 0.34, 0.2, 0.42)
		&"stone":
			material.color = Color(0.55, 0.56, 0.55, 0.38)
		_:
			material.color = Color(0.78, 0.66, 0.43, 0.5)
	particles.process_material = material
	var mote := QuadMesh.new()
	mote.size = Vector2(0.08, 0.08)
	particles.draw_pass_1 = mote
	var root_node: Node = get_tree().current_scene
	if root_node == null:
		root_node = get_tree().root
	root_node.add_child(particles)
	particles.global_position = global_position + Vector3.UP * 0.05
	particles.emitting = true
	get_tree().create_timer(0.7).timeout.connect(particles.queue_free)


func _process_swimming(delta: float) -> void:
	var direction := _get_camera_relative_direction()
	var target_velocity := direction * swim_speed
	velocity.x = lerpf(velocity.x, target_velocity.x, minf(acceleration * 0.65 * delta, 1.0))
	velocity.z = lerpf(velocity.z, target_velocity.z, minf(acceleration * 0.65 * delta, 1.0))
	_face_movement(direction, delta)
	var reading := is_reading()
	if Input.is_action_just_pressed("jump") and not panel_used_press(&"jump") and not reading and try_exit_water(direction):
		return
	if Input.is_action_pressed("jump") and not reading:
		velocity.y = lerpf(velocity.y, swim_vertical_speed, minf(5.0 * delta, 1.0))
	elif Input.is_action_pressed("swim_down") and not reading:
		velocity.y = lerpf(velocity.y, -swim_vertical_speed, minf(5.0 * delta, 1.0))
	else:
		var buoyancy_target := clampf((swim_surface_height - global_position.y) * 2.0, -1.25, 1.75)
		velocity.y = lerpf(velocity.y, buoyancy_target, minf(3.0 * delta, 1.0))
	move_and_slide()
	# Let the capsule ride a walkable beach up through the waterline.
	# Clamping first pushes it back inside the slope every physics tick.
	if is_on_floor() and global_position.y >= swim_surface_height - 0.35:
		velocity.y = 0.0
		_leave_water()
	elif global_position.y > swim_surface_height:
		global_position.y = swim_surface_height
		velocity.y = minf(velocity.y, 0.0)


func try_exit_water(preferred_direction: Vector3 = Vector3.ZERO) -> bool:
	if not is_swimming or global_position.y < swim_surface_height - 0.55:
		return false
	# Prefer authored climb surfaces (piers/docks) before generic shoreline rays.
	if _try_climb_nearby_dock():
		return true
	var directions: Array[Vector3] = []
	if preferred_direction.length_squared() > 0.01:
		directions.append(preferred_direction.normalized())
	var camera_forward := Vector3.ZERO
	if camera_pivot:
		camera_forward = -camera_pivot.global_basis.z
		camera_forward.y = 0.0
		if camera_forward.length_squared() > 0.01:
			directions.append(camera_forward.normalized())
	for direction in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		directions.append(direction)
	var space_state := get_world_3d().direct_space_state
	for reach in [1.45, 2.4, 3.4]:
		for direction in directions:
			var sample_xz: Vector3 = global_position + direction * reach
			var ray_start := Vector3(sample_xz.x, water_surface_height + 3.2, sample_xz.z)
			var ray_end := Vector3(sample_xz.x, water_surface_height - 1.2, sample_xz.z)
			var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1)
			query.exclude = [get_rid()]
			var hit := space_state.intersect_ray(query)
			if hit.is_empty():
				continue
			var landing: Vector3 = hit.position
			# Allow pier decks (~1.25) and beaches up to a few metres above water.
			if landing.y <= water_surface_height + 0.05 or landing.y > water_surface_height + 3.5:
				continue
			global_position = landing + Vector3.UP * 0.1
			_leave_water()
			velocity = direction * minf(swim_speed, 2.2) + Vector3.UP * 1.8
			if animation_controller and animation_controller.has_method("play_swim_to_edge"):
				animation_controller.play_swim_to_edge()
			return true
	return false


func _try_climb_nearby_dock() -> bool:
	if not is_inside_tree():
		return false
	var best_point := Vector3.ZERO
	var best_distance := 4.5
	var found := false
	for node in get_tree().get_nodes_in_group("climb_surface"):
		if not (node is Node3D):
			continue
		var surface := node as Node3D
		var point := surface.global_position
		# Prefer standing near the edge of the pier closest to the swimmer.
		if surface.has_method("get_climb_point"):
			point = surface.get_climb_point(global_position)
		else:
			var toward := global_position - point
			toward.y = 0.0
			if toward.length_squared() > 0.01:
				point += toward.normalized() * minf(toward.length(), 2.8)
			point.y = surface.global_position.y
		var flat := Vector3(point.x, global_position.y, point.z)
		var distance := global_position.distance_to(flat)
		if distance < best_distance and point.y > water_surface_height + 0.35:
			best_distance = distance
			best_point = point
			found = true
	if not found:
		return false
	global_position = best_point + Vector3.UP * 0.12
	_leave_water()
	velocity = Vector3.ZERO
	if animation_controller and animation_controller.has_method("play_swim_to_edge"):
		animation_controller.play_swim_to_edge()
	return true


func can_climb_out_nearby() -> bool:
	if not is_swimming:
		return false
	if not is_inside_tree():
		return false
	for node in get_tree().get_nodes_in_group("climb_surface"):
		if not (node is Node3D):
			continue
		var surface := node as Node3D
		var point := surface.global_position
		if surface.has_method("get_climb_point"):
			point = surface.get_climb_point(global_position)
		if global_position.distance_to(Vector3(point.x, global_position.y, point.z)) <= 4.5:
			return true
	return false


## Screen controls should not move the captain or use his weapons.
func is_reading() -> bool:
	if animation_controller and animation_controller.drinking():
		return true
	var crew := get_node_or_null("../CrewDutySystem") as CrewDutySystem
	if crew and crew.is_management_open():
		return true
	var book := get_node_or_null("../PirateLogbook") as PirateLogbook
	var chart := get_node_or_null("../WorldMap") as WorldMapUI
	var director := get_node_or_null("../CampaignDirector") as CampaignDirector
	if director and director.dialogue_open and director.dialogue_mode == &"shop":
		return true
	var chosen := get_viewport().gui_get_focus_owner()
	return (book != null and book.is_open) or (chart != null and chart.is_open) or chosen is LineEdit or chosen is BaseButton


func _get_camera_relative_direction() -> Vector3:
	if is_reading():
		return Vector3.ZERO
	var input_dir := Vector3(
		Input.get_axis("move_left", "move_right"),
		0.0,
		Input.get_axis("move_forward", "move_back")
	)
	if not camera_pivot:
		return Vector3.ZERO
	# Camera looks along -Z; use that as movement "forward" so W matches view.
	var forward := -camera_pivot.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return Vector3.ZERO
	forward = forward.normalized()
	var right := camera_pivot.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	# get_axis(forward, back): W is negative. Negate so W moves along camera forward.
	var direction := forward * (-input_dir.z) + right * input_dir.x
	return direction.normalized() if direction.length_squared() > 0.0 else Vector3.ZERO


func _face_movement(direction: Vector3, delta: float, speed := turn_speed) -> void:
	if direction.length_squared() < 0.0001:
		return
	# Yaw the visual mesh only. CameraPivot is independent (see PlayerCamera),
	# so orbiting the camera must not spin the walk cycle.
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	# looking_at aligns -Z with direction; imported Mixamo mesh faces +Z so
	# add PI so the nose matches movement (matches Player.tscn Model yaw).
	var target_yaw := Basis.looking_at(direction.normalized(), Vector3.UP).get_euler().y + PI
	model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(speed * delta, 1.0))


func _update_swimming_state() -> void:
	# Floor snap can follow the bottom all the way out. Use a deeper
	# re-entry threshold than the exit depth to avoid oscillating.
	if not is_swimming and global_position.y <= swim_entry_height and (not is_on_floor() or global_position.y < swim_surface_height - 0.45) and _ocean_available():
		is_swimming = true
		velocity.y = maxf(velocity.y, -1.0)
		Events.player_swim_changed.emit(true, global_position)
	elif is_swimming and (not _ocean_available() or global_position.y > water_surface_height + 0.25):
		_leave_water()


func _leave_water() -> void:
	is_swimming = false
	Events.player_swim_changed.emit(false, global_position)


func _ocean_available() -> bool:
	var world := get_parent()
	return world != null and world.get_node_or_null("Ocean") != null


func is_in_water() -> bool:
	return is_swimming


## On solid ground, not on a ship or a boat. Looks below the feet: is_on_floor() keeps its
## last answer while the captain rows.
func is_on_land() -> bool:
	if is_swimming or not is_on_floor():
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.35, global_position + Vector3.DOWN * 0.35, 1, [get_rid()])
	var ground := get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Node
	return ground != null and not ground is Ship and not ground.is_in_group(Cannonball.SMALL_BOATS)


func advance_breath(delta: float, submerged: bool) -> void:
	if submerged:
		current_breath = maxf(current_breath - delta, 0.0)
		if current_breath <= 0.0:
			_drowning_timer += delta
			while _drowning_timer >= drowning_interval:
				_drowning_timer -= drowning_interval
				take_damage(drowning_damage, null)
		else:
			_drowning_timer = 0.0
	else:
		current_breath = minf(current_breath + breath_recovery_rate * delta, max_breath)
		_drowning_timer = 0.0


func is_submerged() -> bool:
	return is_swimming and global_position.y < -1.45


## Before he drowns, if he starts for the surface in a moment.
func can_reach_air() -> bool:
	if not is_submerged():
		return true
	var seconds_left := current_breath + ceilf(float(stats.current_hp) / drowning_damage) * drowning_interval
	return seconds_left > REACTION_TIME - global_position.y / swim_speed


## Reserve the time to turn upward and reach breathing depth from a dive.
func should_surface() -> bool:
	if not is_submerged():
		return false
	var ascent := maxf(0.0, -1.45 - global_position.y) / maxf(swim_vertical_speed, 0.1)
	return current_breath <= maxf(max_breath * 0.25, ascent + REACTION_TIME)


func get_breath_fraction() -> float:
	return current_breath / maxf(max_breath, 0.001)


func take_damage(amount: int, attacker: Node) -> void:
	# HP clamps at 0, so without this latch every later hit on the corpse would
	# re-fire death: stacking the death sting and re-arming the earned-mark offer.
	if _is_dead:
		return
	if animation_controller:
		animation_controller.finish_drink()
	stats.take_damage(amount)
	Events.player_damaged.emit(amount, attacker)
	if stats.current_hp <= 0:
		_is_dead = true
		Events.player_died.emit()
		died.emit()


func can_parry_on_press() -> bool:
	return _block_press_age >= PARRY_REARM_SECONDS


func can_stop_blade(in_seconds: float) -> bool:
	return stats.can_spend_stamina(BLOCK_STAMINA_COST) or (_parry_armed and _block_press_age + in_seconds <= PARRY_WINDOW)


func has_guard_weapon() -> bool:
	return animation_controller.sword_equipped and equipped_weapon_id != &"bomb_01"


func is_blocking() -> bool:
	return (
		Input.is_action_pressed("block")
		and has_guard_weapon()
		and not animation_controller.is_sword_hit_pending()
		and not is_swimming
		and not _is_dead
		# Sailing, rowing and boarding switch the player's physics off.
		and is_physics_processing()
		and not _is_in_dialogue()
		and not is_reading()
	)


## Blade hits come through here so the guard can answer them. Shots, blasts, bites
## and falls call take_damage directly and cannot be blocked.
func take_melee_hit(amount: int, attacker: Node3D) -> void:
	if not is_blocking() or not _is_in_guard_arc(attacker):
		take_damage(amount, attacker)
		return
	var parried := _parry_armed and _block_press_age <= PARRY_WINDOW
	if not parried and not stats.try_spend_stamina(BLOCK_STAMINA_COST):
		take_damage(amount, attacker)
		return
	var blade := global_position + get_facing() * GUARD_REACH + Vector3.UP * GUARD_HEIGHT
	SHOT_EFFECTS.sparks(get_tree().root, blade, get_facing())
	_counter_target = attacker if parried else null
	_counter_left = COUNTER_WINDOW if parried else 0.0
	Events.player_blocked.emit(parried)
	if not parried:
		take_damage(ceili(amount * BLOCK_DAMAGE_SHARE), attacker)
		return
	animation_controller.play_parry()
	FeelPass.pulse_parry()
	if attacker.has_method("apply_stun"):
		attacker.apply_stun(PARRY_STUN_SECONDS, self)


func _track_block_press(delta: float) -> void:
	_counter_left = maxf(0.0, _counter_left - delta)
	_block_press_age += delta
	if Input.is_action_just_pressed("block") and not panel_used_press(&"block"):
		_counter_target = null
		_parry_armed = can_parry_on_press()
		_block_press_age = 0.0


func _is_in_guard_arc(attacker: Node3D) -> bool:
	var to_attacker := attacker.global_position - global_position
	to_attacker.y = 0.0
	return get_facing().normalized().dot(to_attacker.normalized()) >= BLOCK_FRONT_DOT


func _is_in_dialogue() -> bool:
	var world := get_parent()
	if world is WorldGame and world.player == self:
		return world.voyage_chart.sync(world) in [&"Dialogue", &"Prize", &"Down", &"Pause"]
	return world.has_method("get_open_dialogue_directors") and not world.get_open_dialogue_directors().is_empty()


func revive() -> void:
	## Clears the death latch and restores vitals. Must be called by any path that
	## puts the player back in play, or take_damage stays latched shut forever.
	_counter_target = null
	_is_dead = false
	stats.current_hp = stats.max_hp
	current_breath = max_breath


func heal(amount: int) -> void:
	# Payroll and meal events continue while the captain is down.
	if _is_dead:
		return
	stats.heal(amount)
	Events.player_healed.emit(amount)


func equip_weapon(requested_id: String) -> bool:
	var weapon_id := requested_id
	if weapon_id == "sword":
		weapon_id = "cutlass_01"
	elif weapon_id == "pistol":
		weapon_id = "pistol_01"
	if weapon_id.begins_with("rifle") or weapon_id.begins_with("blunderbuss"):
		return false
	var item := ItemDatabase.get_item(weapon_id)
	if String(item.get("type", "")) != "weapon":
		return false
	var catalog_entry := ARMOURY_CATALOG.get_entry(StringName(weapon_id))
	var family: StringName = StringName(catalog_entry.get("animation_family", &"pistol" if String(item.get("category", "")) == "ranged" else &"sword"))
	if family == &"throw":
		# Bombs use item scene as held prop; fire via throw_bomb().
		if not catalog_entry.is_empty():
			animation_controller.set_weapon_visual(String(catalog_entry.get("scene", "")), &"sword")
		animation_controller.set_sword_equipped(true)
		equipped_weapon_id = StringName(weapon_id)
		equipped_weapon_damage = int(item.get("damage", 45))
		return true
	equipped_weapon_id = StringName(weapon_id)
	# Blades the armouries don't stock are held as the plain cutlass.
	var plain_blade: String = animation_controller.SWORD_SCENE.resource_path
	animation_controller.set_weapon_visual(String(catalog_entry.get("scene", plain_blade)), family)
	if family == &"dual_pistol":
		var capacity := int(catalog_entry.get("ammo_capacity", 2))
		animation_controller.set_dual_pistol_equipped(true, capacity)
	elif family == &"pistol":
		animation_controller.set_pistol_equipped(true)
	elif family == &"rifle":
		animation_controller.rifle_reload_seconds = float(item.get("reload_time", 3.5))
		animation_controller.set_rifle_equipped(true)
	else:
		animation_controller.set_sword_equipped(true)
	equipped_weapon_damage = int(item.get("damage", 0))
	if family == &"sword":
		stats.base_melee_damage = equipped_weapon_damage
	inventory.equip("weapon" if family == &"sword" else "off_hand", weapon_id)
	return true


## After a load. Saves from before the hand was written down draw his blade.
func restore_weapon(weapon_id: String) -> void:
	var blade := get_carried_blade()
	stats.base_melee_damage = int(ItemDatabase.get_item(blade).get("damage", stats.base_melee_damage))
	var drawn := blade if weapon_id == SaveData.WEAPON_UNKNOWN else weapon_id
	if GameState.has_item(drawn):
		equip_weapon(drawn)


## The blade the weapon key draws: the one he held last, or else the best he owns.
func get_carried_blade() -> String:
	var held := String(inventory.equipment.get("weapon", ""))
	if GameState.has_item(held) and ItemDatabase.get_item(held).get("category", "") == "melee":
		return held
	var best := "cutlass_01"
	for stack in GameState.get_inventory().items:
		var item := ItemDatabase.get_item(stack.item_id)
		if item.get("category", "") == "melee" and int(item.get("damage", 0)) > int(ItemDatabase.get_item(best).get("damage", 0)):
			best = stack.item_id
	return best


const BOMB_COOLDOWN_MSEC := 2000
var _next_bomb_msec := 0


func throw_bomb() -> bool:
	if equipped_weapon_id != &"bomb_01":
		return false
	if Time.get_ticks_msec() < _next_bomb_msec:
		return false
	var BombScript := load("res://src/combat/BombProjectile.gd")
	if BombScript == null:
		return false
	var bomb = BombScript.new()
	bomb.shooter = self
	get_tree().root.add_child(bomb)
	_next_bomb_msec = Time.get_ticks_msec() + BOMB_COOLDOWN_MSEC
	var facing := get_facing()
	var origin := global_position + Vector3.UP * 1.4 + facing * 0.8
	bomb.global_position = origin
	var dir := facing + Vector3.UP * 0.35
	var camera := get_viewport().get_camera_3d()
	if camera:
		dir = -camera.global_basis.z + Vector3.UP * 0.25
	if bomb is RigidBody3D:
		(bomb as RigidBody3D).linear_velocity = dir.normalized() * 12.0
	return true


func get_equipped_weapon_id() -> StringName:
	return equipped_weapon_id


func get_equipped_weapon_damage() -> int:
	return equipped_weapon_damage


func get_blade_damage() -> int:
	return roundi(stats.base_melee_damage * CaptainProgress.get_multiplier(&"swordarm"))


func get_shot_damage() -> int:
	return roundi(equipped_weapon_damage * CaptainProgress.get_multiplier(&"marksmanship"))


func _has_opening() -> bool:
	return _counter_left > 0.0 and is_instance_valid(_counter_target) and _counter_target.is_inside_tree() \
			and not _counter_target.is_queued_for_deletion() and _counter_target.has_method("is_stunned") and _counter_target.is_stunned()


func can_counter() -> bool:
	if not _has_opening() or not animation_controller.sword_equipped or animation_controller.is_sword_hit_pending():
		return false
	for hit in _melee_contacts(CUTLASS_RADIUS, CUTLASS_REACH):
		if hit.collider == _counter_target:
			return not _counter_target.is_in_group(CutlassPirate.CREW_GROUP) and CutlassPirate.blade_path_open(self, _counter_target)
	return false


func _resolve_cutlass_hit() -> void:
	_counter_target = null
	_resolve_melee_sphere(CUTLASS_RADIUS, CUTLASS_REACH, get_blade_damage(), 0.0, &"cutlass")


func _resolve_gun_bash(kind: StringName) -> void:
	# Pistol whip is quick and stuns hard; rifle butt hits harder with a longer daze.
	var damage := 8
	var stun := 1.35
	var radius := 1.25
	var reach := 1.15
	if kind == &"rifle_butt":
		damage = 14
		stun = 1.85
		radius = 1.45
		reach = 1.35
	_resolve_melee_sphere(radius, reach, damage, stun, kind)


func get_facing() -> Vector3:
	# The root never yaws (see _face_movement) — only the Model child does, and its
	# +Z is the nose. Read facing from the model, matching the muzzle origin in
	# PlayerAnimationController.
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return global_basis.z
	return model.global_basis.z


func _melee_sphere_center(reach: float) -> Vector3:
	return global_position + get_facing() * reach + Vector3.UP * 1.05


func _melee_contacts(radius: float, reach: float) -> Array[Dictionary]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _melee_sphere_center(reach))
	query.collision_mask = 2
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 8)


func _resolve_melee_sphere(radius: float, reach: float, damage: int, stun_seconds: float, kind: StringName) -> void:
	var hits := _melee_contacts(radius, reach)
	var damaged: Dictionary = {}
	for hit in hits:
		var target: Node = hit.get("collider")
		if target == null or damaged.has(target) or target.is_in_group(CutlassPirate.CREW_GROUP):
			continue
		if target is CharacterBody3D and not CutlassPirate.blade_path_open(self, target):
			continue
		if target.has_method("take_damage"):
			target.take_damage(damage, self)
			damaged[target] = true
			weapon_hit.emit(target, damage)
		if stun_seconds > 0.0 and target.has_method("apply_stun"):
			target.apply_stun(stun_seconds, self)
		elif stun_seconds > 0.0 and target.has_method("flash_hit"):
			target.flash_hit()
		if target is Node3D and target.has_method("flash_hit") and stun_seconds <= 0.0:
			target.flash_hit()
	if not damaged.is_empty():
		# FEEL-PASS: hit-stop + weighted camera punch on connected melee.
		FeelPass.pulse_melee_hit(stun_seconds > 0.0)
		Events.player_melee_swung.emit(true, stun_seconds > 0.0)
	else:
		Events.player_melee_swung.emit(false, false)
	weapon_swung.emit()


func _spawn_pistol_projectile(origin: Vector3, direction: Vector3) -> void:
	var family := &"pistol"
	if equipped_weapon_id != &"" and String(equipped_weapon_id).begins_with("rifle"):
		family = &"rifle"
	elif equipped_weapon_id != &"" and String(equipped_weapon_id).contains("double"):
		family = &"double"
	Events.player_gun_fired.emit(origin, family)
	var mask := (1 | 2) if is_physics_processing() else 2
	var camera := get_viewport().get_camera_3d()
	if camera:
		var camera_direction := -camera.global_basis.z.normalized()
		var ray_end := camera.global_position + camera_direction * 100.0
		var aim_query := PhysicsRayQueryParameters3D.create(camera.global_position, ray_end, mask)
		# The camera sits behind the shooter, who is also on layer 2 — without
		# this exclude the aim ray hits the player's own back and shots reverse.
		aim_query.exclude = [get_rid()]
		var aim_hit := get_world_3d().direct_space_state.intersect_ray(aim_query)
		var aim_point: Vector3 = aim_hit.get("position", ray_end)
		direction = (aim_point - origin).normalized()
	var projectile: Node = PISTOL_PROJECTILE_SCENE.instantiate()
	if equipped_weapon_damage > 0:
		projectile.damage = get_shot_damage()
	else:
		projectile.damage = roundi(projectile.damage * CaptainProgress.get_multiplier(&"marksmanship"))
	projectile.collision_mask = mask
	get_tree().root.add_child(projectile)
	projectile.global_position = origin
	projectile.launch(direction, self)
	var muzzle_flash: Node3D = MUZZLE_FLASH_SCENE.instantiate()
	get_tree().root.add_child(muzzle_flash)
	muzzle_flash.global_position = origin
	if direction.length_squared() > 0.0:
		muzzle_flash.look_at(origin + direction, Vector3.UP)
	last_muzzle_flash = muzzle_flash
	muzzle_flashes_spawned += 1
	last_shot_origin = origin
	last_shot_direction = direction
	last_projectile = projectile
	shot_fired.emit(PISTOL_PROJECTILE_SCENE, origin, direction)


func record_projectile_hit(body: Node, hit_position: Vector3) -> void:
	last_projectile_hit_name = body.name if is_instance_valid(body) else "MISS"
	last_projectile_hit_position = hit_position
