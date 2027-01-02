class_name Ship
extends RigidBody3D

signal ship_docked(port_id: String)
signal ship_undocked
signal damage_control_changed(breaches: int, flooding: float, anchored: bool)

const MODULE_CATALOG := preload("res://src/ship/ShipyardCatalog.gd")
const CANNON_SCRIPT := preload("res://src/ship/ShipCannon.gd")
const CANNONBALL_SCENE := preload("res://src/combat/Cannonball.tscn")
const GROUP := &"ships"
const CANNON_VISUAL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Extra_Gun_01_Pirate.tscn")
const DAMAGE_PRESENTATION_SCRIPT := preload("res://src/ship/ShipDamagePresentation.gd")
const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const BOW_WAVE_SCRIPT := preload("res://src/ship/BowWave.gd")

@export var sail_speed: float = 12.0
@export var hull_class: StringName = &"medium"
@export var turn_speed: float = 4.5
@export var sail_adjust_rate: float = 1.25
@export var max_hp: int = 500
@export var water_sample_distance: float = 2.0
## How far the hull origin sits below the water surface. Synty pirate hulls are
## authored with the keel at local Y=0 and the bulk of the mesh around Y=1.5–3.5;
## ~2.1 m of draft cuts the waterline through the hull body (not just under the keel).
@export var waterline_depth: float = 2.15
@export var buoyancy_stiffness: float = 18.0

## Top of the solid hull box above the water. It is lower than the deck that can
## be seen: people aboard stand at get_deck_y_offset().
const DECK_PLANE_OFFSET: float = 1.35
## Ships and wreckage come up only where the seabed lies deeper than this.
const OPEN_WATER_SEABED: float = -5.6
## Heights above the water, so guns and hits follow the draft of every hull.
const GUN_HEIGHT: float = 0.55
## How quickly a hull answers the waves under it.
const SWELL_RESPONSE: float = 8.0
const HIT_BODY_HEIGHT: float = 1.6
const CANNON_HIT_LAYER: int = 16
## Half the hull's width at gun height, by the size word in the model's file name.
const HULL_HALF_WIDTHS := {"Medium": 2.3, "Large": 3.5, "Warship": 4.3}
## Where the hull starts and ends along z at gun height.
const HULL_ENDS := {"Medium": [-5.6, 5.9], "Large": [-9.7, 11.2], "Warship": [-12.9, 11.0]}
## Top of the tallest mast.
const MAST_HEADS := {"Medium": Vector3(0.0, 20.8, 0.5), "Large": Vector3(0.0, 25.4, -1.4), "Warship": Vector3(0.0, 31.4, 0.0)}
const FLAG_SCALE := 1.8
## Where the player steers: right behind the wheel on the quarterdeck.
const HELM_Z := {"Medium": -5.2, "Large": -6.8, "Warship": -7.0}
## Where guns fit along a hull, clear of its rigging shelf and gun port frames.
const GUN_ROWS := {
	"Medium": [-2.1, 1.2, 2.65, -3.55, 4.1, -5.0],
	"Large": [-2.0, 0.4, 2.7, -4.4, 5.1],
	"Warship": [-0.8, 0.3, 2.2, -2.65, 3.3, -3.75, 5.1, -5.5, 6.2],
}
## The visible deck above the ship's origin, bow to stern: from this z aft, this height.
const DECK_HEIGHTS := {
	"Medium": [[INF, 2.4], [-0.5, 2.6], [-4.6, 3.45], [-5.7, 3.65]],
	"Large": [[INF, 2.65], [3.6, 2.8], [0.9, 2.65], [-1.8, 2.72], [-5.4, 3.95]],
	"Warship": [[INF, 7.55], [4.4, 6.36], [3.5, 6.55], [0.9, 6.36], [-1.3, 6.55], [-5.5, 8.65]],
}


## Where feet touch the deck at this z of the hull. It does not change with the draft.
func get_deck_y_offset(z: float = 0.0) -> float:
	var height := 0.0
	for step: Array in DECK_HEIGHTS[_get_hull_size()]:
		if z <= step[0]:
			height = step[1]
	return height


func get_helm_position() -> Vector3:
	var z: float = HELM_Z[_get_hull_size()]
	return Vector3(0.0, get_deck_y_offset(z), z)


@export var buoyancy_damping: float = 8.0
@export var cannon_reload_seconds: float = 3.0
@export var flood_rate_per_breach: float = 2.5
@export var max_breaches: int = 4

@onready var stats: ShipStats = $ShipStats
@onready var cannon_positions: Node3D = $CannonPositions
@onready var installed_modules_root: Node3D = $InstalledModules

var current_sail: float = 0.0
var wind_angle: float = 0.0
var _wind_strength := 1.0
var is_player_controlled: bool = true
var is_docked: bool = false
var current_port_id: String = ""
var helm_input: float = 0.0
var installed_modules: Array[StringName] = []
var cannons: Array = []
var active_broadside: int = 1
var breach_count: int = 0
var flood_level: float = 0.0
var is_anchored: bool = false
## What the waves do to the hull: lift in metres, pitch and roll in radians.
var swell: Vector3 = Vector3.ZERO
## Keeps the hull level in any sea, for a fight on her deck.
var holds_level: bool = false
var crew_reload_multiplier: float = 1.0
var crew_sail_multiplier: float = 1.0
var crew_turn_multiplier: float = 1.0
var crew_flood_multiplier: float = 1.0
var field_repair_hp: int = 25
var module_flood_multiplier: float = 1.0
var _base_configuration: Dictionary = {}
var _wake_ribbon: Trail3D
var _creak_player: AudioStreamPlayer3D
var _creak_timer: float = 0.0
var _last_sail_visual: float = -1.0
var _last_sail_band: int = 0
var damage_presentation: Node
var _world_game: Node3D
var _shore_state: StringName = &"deep"
var _heel: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	gravity_scale = 0.0
	# These are arcade sailing hulls, not free tumbling rigid bodies. Shoreline
	# contacts may turn the ship but can never roll or pitch it onto the island.
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	# Synty hull prefabs include nested hull, mast, and rigging StaticBody shapes.
	# A movable RigidBody must use only this scene's controlled hull collider;
	# keeping prefab shapes creates self-collision and shoreline solver stalls.
	_strip_static_bodies($Hull)
	apply_hull_class_defaults()
	capture_base_configuration()
	rebuild_cannon_battery()
	_setup_wake_and_audio()
	_setup_damage_presentation()
	snap_to_waterline()
	_apply_sail_visual_state()


func _physics_process(delta: float) -> void:
	var captain := get_node_or_null("../Player") as Player if is_player_controlled else null
	var controls := is_player_controlled
	if controls and captain:
		var world := get_parent() as WorldGame
		if world and world.player_ship == self and world.player == captain:
			controls = world.voyage_chart.sync(world) in [&"Helm", &"Anchor"]
		else:
			controls = not (captain.is_reading() or captain._is_in_dialogue())
	if controls:
		current_sail = clampf(current_sail + Input.get_axis("move_back", "move_forward") * delta * sail_adjust_rate, 0.0, 1.0)
		helm_input = Input.get_axis("move_right", "move_left")
		if Input.is_action_just_pressed("switch_weapon") and not (captain and captain.panel_used_press(&"switch_weapon")):
			active_broadside *= -1
		if Input.is_action_just_pressed("cannon_fire") and not (captain and captain.panel_used_press(&"cannon_fire")):
			fire_broadside(active_broadside)
		if Input.is_action_just_pressed("anchor_toggle") and not (captain and captain.panel_used_press(&"anchor_toggle")):
			toggle_anchor()
		if Input.is_action_just_pressed("repair_ship") and not (captain and captain.panel_used_press(&"repair_ship")):
			repair_one_breach()
		if Input.is_action_just_pressed("bail_water") and not (captain and captain.panel_used_press(&"bail_water")):
			bail_water()
	else:
		helm_input = 0.0
	advance_flooding(delta)
	_update_sail_feedback(delta)
	if is_docked:
		# Docked ships stay frozen but must still rest at the waterline so the
		# hull does not hover above the ocean while moored at a berth.
		_ride_swell(delta)
		snap_to_waterline()
		_update_wake(0.0)
		return
	apply_buoyancy(delta)
	if is_anchored:
		linear_velocity *= pow(0.06, delta)
		angular_velocity *= pow(0.03, delta)
		_update_wake(0.0)
	else:
		apply_sailing(delta)
		_update_wake(current_sail)



func apply_buoyancy(delta: float) -> void:
	# Arcade waterline lock. RigidBody forces alone were unreliable with
	# gravity_scale=0 and high mass; ships hovered and cast shadows on the ocean.
	# Directly settle Y to the authored draft every physics tick.
	_ride_swell(delta)
	var target_y := get_target_float_y(global_position)
	var settle := minf(14.0 * delta, 1.0)
	global_position.y = lerpf(global_position.y, target_y, settle)
	linear_velocity.y = 0.0
	angular_velocity.x = 0.0
	angular_velocity.z = 0.0
	# Shoreline contacts can spike the solver; a spinning or launched hull reads
	# as the ship flipping. Bound the yaw rate and horizontal speed.
	angular_velocity.y = clampf(angular_velocity.y, -1.6, 1.6)
	var flat_velocity := Vector2(linear_velocity.x, linear_velocity.z)
	if flat_velocity.length() > 26.0:
		flat_velocity = flat_velocity.normalized() * 26.0
		linear_velocity.x = flat_velocity.x
		linear_velocity.z = flat_velocity.y
	linear_damp = clampf(1.5 + absf(target_y - global_position.y) * 0.8, 1.5, 8.0)
	_apply_shore_guard(delta)


## Lies the hull along the waves, with a little heel when the helm is hard over under sail.
func _ride_swell(delta: float) -> void:
	swell = swell.lerp(_sample_swell(), minf(SWELL_RESPONSE * delta, 1.0))
	var heel_target := 0.0
	if is_player_controlled and not is_docked and not is_anchored and current_sail > 0.15:
		heel_target = clampf(-helm_input * current_sail * 0.12, -0.14, 0.14)
	_heel = lerpf(_heel, heel_target, minf(3.5 * delta, 1.0))
	var settle := minf(14.0 * delta, 1.0)
	rotation.x = lerpf(rotation.x, swell.y, settle)
	rotation.z = lerpf(rotation.z, _heel + swell.z, settle)


func _sample_swell() -> Vector3:
	if holds_level:
		return Vector3.ZERO
	var ends: Array = HULL_ENDS[_get_hull_size()]
	var side := get_hull_half_width()
	var upright := Transform3D(Basis(Vector3.UP, global_rotation.y), global_position)
	var bow := Ocean.swell_at(self, upright * Vector3(0.0, 0.0, ends[1]))
	var stern := Ocean.swell_at(self, upright * Vector3(0.0, 0.0, ends[0]))
	var left := Ocean.swell_at(self, upright * Vector3(side, 0.0, 0.0))
	var right := Ocean.swell_at(self, upright * Vector3(-side, 0.0, 0.0))
	return Vector3((bow + stern + left + right) / 4.0,
		-atan((bow - stern) / (ends[1] - ends[0])), atan((left - right) / (side * 2.0)))


func get_target_float_y(world_pos: Vector3) -> float:
	# Flooded hulls sit lower so damage control has a visible consequence.
	# Kept below GUN_HEIGHT, or a flooded ship fires from under water.
	var flood_sink := flood_level * 0.004
	return get_water_height_at(world_pos) + swell.x - waterline_depth - flood_sink


static func shore_guard_state(seabed_world_y: float, water_world_y: float, draft: float, margin: float = 0.4) -> StringName:
	# &"deep": full drive. &"shoal": not enough water under the keel, cut drive
	# toward shore. &"grounded": hull is inside the terrain, push back out.
	var keel_clearance := water_world_y - draft - seabed_world_y
	if keel_clearance >= margin:
		return &"deep"
	if keel_clearance >= -0.35:
		return &"shoal"
	return &"grounded"


func get_shore_state() -> StringName:
	return _shore_state


func _resolve_world_game() -> Node3D:
	if is_instance_valid(_world_game):
		return _world_game
	var node: Node = get_parent()
	while node != null:
		if node is Node3D and node.get("islands") != null:
			_world_game = node as Node3D
			break
		node = node.get_parent()
	return _world_game


func _sample_shore(world_pos: Vector3) -> Dictionary:
	var world_node := _resolve_world_game()
	if world_node == null:
		return {"found": false}
	var depth = world_node.get(&"sailing_depth")
	if depth != null:
		return depth.sample(world_pos)
	var islands: Dictionary = world_node.get("islands")
	var result: Dictionary = {"found": false}
	var best_seabed := -INF
	for island_value in islands.values():
		var island := island_value as Node3D
		if island == null:
			continue
		var definition = island.get("definition")
		var island_size: float = float(definition.island_size) if definition != null else 200.0
		if Vector2(world_pos.x - island.global_position.x, world_pos.z - island.global_position.z).length() > island_size:
			continue
		var builder = island.get("builder")
		if builder == null or builder.terrain_generator == null:
			continue
		var local := world_pos - island.global_position
		var seabed := island.global_position.y + Grounding.mesh_height(builder.terrain_generator, local.x, local.z)
		if seabed > best_seabed:
			best_seabed = seabed
			result = {"found": true, "seabed_y": seabed, "island_center": island.global_position}
	return result


## Deep water this far from the ship. Close to land the offset turns around her until it finds some.
func find_open_water(offset: Vector3) -> Vector3:
	for turn: float in [0.0, PI / 2, -PI / 2, PI]:
		var point := global_position + offset.rotated(Vector3.UP, turn)
		if is_open_water(point):
			return point
	return Vector3.INF


func is_open_water(point: Vector3) -> bool:
	var shore := _sample_shore(point)
	return not shore.found or float(shore.seabed_y) < OPEN_WATER_SEABED


func _apply_shore_guard(delta: float) -> void:
	var shore := _sample_shore(global_position)
	if not bool(shore.get("found", false)):
		_shore_state = &"deep"
		return
	_shore_state = shore_guard_state(float(shore["seabed_y"]), get_water_height_at(global_position), waterline_depth)
	if _shore_state == &"deep":
		return
	var center: Vector3 = shore["island_center"]
	var escape := Vector3(global_position.x - center.x, 0.0, global_position.z - center.z).normalized()
	if escape.is_zero_approx():
		escape = -get_forward_direction()
	if _shore_state == &"grounded":
		# The hull would clip visibly into the island. Slide it back to sea and
		# kill the solver fight that flips hulls on shore contacts.
		global_position += escape * minf(6.0 * delta, 1.0) * 3.0
		linear_velocity = linear_velocity * 0.15 + escape * 2.5
		angular_velocity = Vector3.ZERO
	else:
		var into := -escape
		var speed_into := maxf(linear_velocity.dot(into), 0.0)
		linear_velocity -= into * speed_into * minf(8.0 * delta, 1.0)


func snap_to_waterline() -> void:
	var target := global_position
	target.y = get_target_float_y(global_position)
	global_position = target
	linear_velocity.y = 0.0


func apply_sailing(_delta: float) -> void:
	var forward_direction := get_forward_direction()
	wind_angle = _sample_wind_angle(forward_direction)

	var speed_mult: float = SailingSystem.get_ship_speed_multiplier(wind_angle, current_sail)
	# Preserve the established quarter drive at half canvas. The helm
	# remains linear, so captains can still make a tight harbour turn.
	speed_mult *= SailingSystem.wind_factor(_wind_strength, get_hull_class())
	var forward_force: float = sail_speed * crew_sail_multiplier * current_sail * speed_mult * get_sail_efficiency() * mass
	# Luff the sails rather than drive the bow into a beach the keel cannot clear.
	var probe := global_position + forward_direction * (10.0 + linear_velocity.length() * 1.4)
	var shore := _sample_shore(probe)
	if bool(shore.get("found", false)) and shore_guard_state(float(shore["seabed_y"]), get_water_height_at(probe), waterline_depth) != &"deep":
		forward_force = 0.0
	apply_central_force(forward_direction * forward_force)
	if forward_force > 0.0:
		apply_central_force(SailingSystem.current_at(global_position) * mass * linear_damp * current_sail)

	if absf(helm_input) > 0.01 and current_sail > 0.0:
		apply_torque(Vector3.UP * helm_input * turn_speed * crew_turn_multiplier * mass * current_sail)


func apply_hull_class_defaults() -> void:
	# Deeper draft for larger Synty hulls so each class sits in the waterline.
	match get_hull_class():
		&"small":
			waterline_depth = 1.55
		&"medium":
			waterline_depth = 2.15
		&"large":
			waterline_depth = 2.55
		&"warship":
			waterline_depth = 2.90
		_:
			waterline_depth = 2.15


func get_wind_status_text() -> String:
	var angle_deg := rad_to_deg(wind_angle)
	return "%.0f° to wind  •  %s" % [angle_deg, SailingSystem.current_text(global_position)]


func get_sail_status_text() -> String:
	if is_anchored:
		return "Sails furled (anchor)"
	if current_sail < 0.05:
		return "Sails idle — hold W"
	return "Sails full" if current_sail >= 1.0 else "Sails %d%%" % floori(current_sail * 100.0)


func _sample_wind_angle(forward_direction: Vector3) -> float:
	var weather_node: Node = get_tree().get_first_node_in_group("weather") if is_inside_tree() else null
	if weather_node == null and is_inside_tree():
		var world_root := get_tree().current_scene
		if world_root:
			weather_node = world_root.get_node_or_null("Weather")
	if weather_node and weather_node.has_method("get_wind_direction"):
		_wind_strength = weather_node.get_wind_strength() if weather_node.has_method("get_wind_strength") else 1.0
		return SailingSystem.get_wind_angle(forward_direction, weather_node.get_wind_direction())
	return 0.0


func get_forward_direction() -> Vector3:
	# The authored Synty hull's bow points along local +Z, opposite Godot's
	# conventional camera/character forward axis. Kept level when waves tip the hull.
	return (global_transform.basis.z * Vector3(1.0, 0.0, 1.0)).normalized()


func get_water_height_at(sample_position: Vector3) -> float:
	# Prefer a live Ocean node (group or sibling under the world root). The old
	# hard-coded /root/World/Water path never resolved, so every sample returned 0.
	var ocean_node: Node = get_tree().get_first_node_in_group("ocean") if is_inside_tree() else null
	if ocean_node == null and is_inside_tree():
		var world_root := get_tree().current_scene
		if world_root:
			ocean_node = world_root.get_node_or_null("Ocean")
	if ocean_node:
		if ocean_node.has_method("get_height"):
			return ocean_node.get_height(sample_position)
		if ocean_node.has_method("sample_water_height"):
			return ocean_node.sample_water_height(sample_position)
	return 0.0


func dock(port_id: String) -> void:
	is_docked = true
	freeze = true
	current_port_id = port_id
	snap_to_waterline()
	Events.docked_at_port.emit(port_id, "")
	ship_docked.emit(port_id)


func undock() -> void:
	is_docked = false
	freeze = false
	snap_to_waterline()
	Events.left_port.emit(current_port_id)
	current_port_id = ""
	ship_undocked.emit()


func take_damage(amount: int, attacker: Node) -> void:
	var hp_before := stats.current_hp
	stats.take_damage(amount, attacker)
	_register_hull_damage(hp_before - stats.current_hp)
	if is_instance_valid(damage_presentation):
		damage_presentation.update_from_hull()


func _register_hull_damage(effective_damage: int) -> void:
	if effective_damage < 20:
		return
	var before := breach_count
	var new_breaches := maxi(1, ceili(float(effective_damage) / 60.0))
	breach_count = mini(breach_count + new_breaches, max_breaches)
	damage_control_changed.emit(breach_count, flood_level, is_anchored)
	var opened := breach_count - before
	if opened > 0 and is_player_controlled:
		Events.ship_breach_opened.emit(opened, breach_count, self)


func advance_flooding(delta: float) -> void:
	if breach_count <= 0 or delta <= 0.0 or stats.is_sinking():
		return
	var was_flooded := flood_level
	flood_level = clampf(flood_level + _get_leak_rate() * delta, 0.0, 100.0)
	if flood_level != was_flooded:
		damage_control_changed.emit(breach_count, flood_level, is_anchored)
	if flood_level >= 100.0 and was_flooded < 100.0:
		stats.take_damage(stats.current_hp + stats.armor, null)


func _get_leak_rate() -> float:
	return float(breach_count) * flood_rate_per_breach * crew_flood_multiplier * module_flood_multiplier


## How long she floats if nobody planks her leaks, bails or fights the fire.
func get_seconds_afloat() -> float:
	var until_burnt: float = damage_presentation.get_seconds_to_burn() if is_instance_valid(damage_presentation) else INF
	return minf(until_burnt, (100.0 - flood_level) / _get_leak_rate() if breach_count > 0 else INF)


func get_sail_efficiency() -> float:
	var rig_efficiency: float = float(damage_presentation.get_rig_efficiency()) if is_instance_valid(damage_presentation) else 1.0
	return clampf((1.0 - flood_level * 0.006 - float(breach_count) * 0.04) * rig_efficiency, 0.18, 1.0)


func toggle_anchor() -> bool:
	is_anchored = not is_anchored
	if is_anchored:
		current_sail = 0.0
	damage_control_changed.emit(breach_count, flood_level, is_anchored)
	if is_player_controlled:
		Events.ship_anchor_changed.emit(is_anchored, self)
	return is_anchored


func repair_one_breach() -> bool:
	if not is_anchored or breach_count <= 0:
		return false
	breach_count -= 1
	stats.repair(field_repair_hp)
	damage_control_changed.emit(breach_count, flood_level, is_anchored)
	if is_player_controlled:
		Events.ship_breach_planked.emit(breach_count, self)
	return true


func bail_water(amount: float = 20.0) -> bool:
	if not is_anchored or amount <= 0.0:
		return false
	var had_flood := flood_level > 0.0
	var had_fire: bool = is_instance_valid(damage_presentation) and damage_presentation.fire_intensity > 0.0
	if not had_flood and not had_fire:
		return false
	flood_level = maxf(flood_level - amount, 0.0)
	if is_instance_valid(damage_presentation):
		damage_presentation.douse(amount)
	damage_control_changed.emit(breach_count, flood_level, is_anchored)
	if is_player_controlled:
		Events.ship_bailed.emit(flood_level, self)
	return true


func full_repair() -> void:
	stats.repair(stats.max_hp)
	breach_count = 0
	flood_level = 0.0
	if is_instance_valid(damage_presentation):
		damage_presentation.repair_all()
	damage_control_changed.emit(breach_count, flood_level, is_anchored)


## After a load.
func restore_leaks(breaches: int, water: float) -> void:
	breach_count = clampi(breaches, 0, max_breaches)
	flood_level = clampf(water, 0.0, 100.0)
	damage_control_changed.emit(breach_count, flood_level, is_anchored)


## Where a ship the captain is not commanding lies and what she has suffered, for a save.
func get_condition() -> Dictionary:
	return {
		"position": global_position, "heading": rotation.y, "port": current_port_id, "anchored": is_anchored,
		"hull": stats.current_hp, "leaks": breach_count, "water": flood_level,
		"rig": get_damage_stage(), "fire": get_fire_size(),
	}


func restore_condition(saved: Dictionary) -> void:
	global_position = saved.position
	rotation.y = saved.heading
	# Quietly: docking for real is news for the quests.
	current_port_id = saved.port
	is_docked = not current_port_id.is_empty()
	freeze = is_docked
	is_anchored = saved.anchored
	stats.current_hp = clampi(saved.hull, 1, stats.max_hp)
	restore_leaks(saved.leaks, saved.water)
	if is_instance_valid(damage_presentation):
		damage_presentation.restore(saved.rig, saved.fire)


## Stops the leaks and the fire and gets the hull to at least this share of its strength. Never repairs the rig.
func patch_up(min_hull := 0.0) -> void:
	var wanted := maxi(1, ceili(float(stats.max_hp) * min_hull))
	stats.repair(maxi(wanted - stats.current_hp, 0))
	breach_count = 0
	flood_level = 0.0
	if is_instance_valid(damage_presentation):
		damage_presentation.put_out()
	damage_control_changed.emit(breach_count, flood_level, is_anchored)


func get_damage_stage() -> int:
	return damage_presentation.damage_stage if is_instance_valid(damage_presentation) else 0


func get_fire_intensity() -> float:
	return damage_presentation.fire_intensity if is_instance_valid(damage_presentation) else 0.0


func get_fire_size() -> float:
	return damage_presentation.get_fire_size() if is_instance_valid(damage_presentation) else 0.0


func install_module(module_id: StringName) -> bool:
	if not can_install_module(module_id):
		return false
	installed_modules.append(module_id)
	_recompute_module_stats()
	_apply_rig_visual_state()
	var entry := MODULE_CATALOG.get_module(module_id)
	var packed := load(String(entry.get("scene", ""))) as PackedScene
	if packed == null:
		installed_modules.erase(module_id)
		_recompute_module_stats()
		return false
	var visual := packed.instantiate() as Node3D
	visual.name = String(module_id)
	_apply_module_transform(visual, entry)
	installed_modules_root.add_child(visual)
	_strip_static_bodies(visual)
	if StringName(entry.get("slot", &"")) == &"battery":
		rebuild_cannon_battery()
	return true


func can_install_module(module_id: StringName) -> bool:
	if module_id in installed_modules or not MODULE_CATALOG.is_compatible(module_id, get_hull_class()):
		return false
	var requested_slot := get_module_slot(module_id)
	for installed_id in installed_modules:
		if get_module_slot(installed_id) == requested_slot:
			return false
	return requested_slot != &""


func remove_module(module_id: StringName) -> bool:
	if module_id not in installed_modules:
		return false
	var slot := get_module_slot(module_id)
	installed_modules.erase(module_id)
	var visual := installed_modules_root.get_node_or_null(String(module_id))
	if visual:
		visual.free()
	_recompute_module_stats()
	_apply_rig_visual_state()
	if slot == &"battery":
		rebuild_cannon_battery()
	return true


func replace_module(current_id: StringName, replacement_id: StringName) -> bool:
	if current_id not in installed_modules or get_module_slot(current_id) != get_module_slot(replacement_id):
		return false
	if not MODULE_CATALOG.is_compatible(replacement_id, get_hull_class()) or replacement_id in installed_modules:
		return false
	if not remove_module(current_id):
		return false
	if install_module(replacement_id):
		return true
	install_module(current_id)
	return false


func restore_modules(module_ids: Array[StringName]) -> void:
	for module_id in module_ids:
		install_module(module_id)


func has_module(module_id: StringName) -> bool:
	return module_id in installed_modules


func get_module_slot(module_id: StringName) -> StringName:
	return StringName(MODULE_CATALOG.get_module(module_id).get("slot", &""))


func get_hull_class() -> StringName:
	var id := StringName(get("prize_id")) if get("prize_id") != null else &""
	match id:
		&"crimson_albatross": return &"medium"
		&"mourning_star": return &"large"
		&"kings_ransom": return &"warship"
	return hull_class


func capture_base_configuration() -> void:
	_base_configuration = {
		"mass": mass, "sail_speed": sail_speed, "turn_speed": turn_speed,
		"max_hp": stats.max_hp, "armor": stats.armor,
		"cargo": stats.cargo_capacity, "cannons": stats.cannon_count,
		"cannon_damage": stats.cannon_damage, "reload_seconds": cannon_reload_seconds,
	}


func _recompute_module_stats() -> void:
	if _base_configuration.is_empty():
		capture_base_configuration()
	var existing_damage := maxi(stats.max_hp - stats.current_hp, 0)
	mass = float(_base_configuration.mass)
	sail_speed = float(_base_configuration.sail_speed)
	turn_speed = float(_base_configuration.turn_speed)
	stats.max_hp = int(_base_configuration.max_hp)
	stats.armor = int(_base_configuration.armor)
	stats.cargo_capacity = int(_base_configuration.cargo)
	stats.cannon_count = int(_base_configuration.cannons)
	stats.cannon_damage = int(_base_configuration.cannon_damage)
	cannon_reload_seconds = float(_base_configuration.reload_seconds)
	field_repair_hp = 25
	module_flood_multiplier = 1.0
	for module_id in installed_modules:
		var effects: Dictionary = MODULE_CATALOG.get_module(module_id).get("effects", {})
		mass += float(effects.get("mass", 0.0))
		sail_speed += float(effects.get("sail_speed", 0.0))
		turn_speed += float(effects.get("turn_speed", 0.0))
		stats.max_hp += int(effects.get("max_hp", 0))
		stats.armor += int(effects.get("armor", 0))
		stats.cargo_capacity += int(effects.get("cargo", 0))
		stats.cannon_count += int(effects.get("cannons", 0))
		stats.cannon_damage += int(effects.get("cannon_damage", 0))
		cannon_reload_seconds += float(effects.get("reload_seconds", 0.0))
		field_repair_hp += int(effects.get("field_repair", 0))
		module_flood_multiplier += float(effects.get("flood_multiplier", 0.0))
	stats.current_hp = clampi(stats.max_hp - existing_damage, 1, stats.max_hp)
	module_flood_multiplier = clampf(module_flood_multiplier, 0.5, 1.2)


func _apply_module_transform(visual: Node3D, entry: Dictionary) -> void:
	var hull_scale := float({&"small": 1.0, &"medium": 1.25, &"large": 1.55, &"warship": 1.8}.get(get_hull_class(), 1.0))
	var place := "position"
	var turn := "rotation"
	if _get_hull_size() != "Medium" and entry.has("big_position"):
		place = "big_position"
		turn = "big_rotation"
	visual.position = (entry.get(place, Vector3.ZERO) as Vector3) * hull_scale
	visual.rotation_degrees = entry.get(turn, Vector3.ZERO) as Vector3
	visual.scale = Vector3.ONE * float(entry.get("scale", 1.0)) * hull_scale
	if entry.get("slot") in [&"rigging", &"cosmetic"]:
		# Both are flags: the bought colours under a prize banner, the rig's under those.
		var above := 1 if has_node("PrizeBanner") else 0
		fly_flag(visual, above + (1 if entry.slot == &"rigging" else 0))
		return
	# Deck goods: the place follows the hull model, and y counts from its deck.
	var spread := 1.25 if _get_hull_size() == "Medium" else 1.55
	visual.position.x *= spread / hull_scale
	visual.position.z *= spread / hull_scale
	visual.position.y += get_deck_y_offset(visual.position.z)


func _apply_rig_visual_state() -> void:
	_apply_sail_visual_state()


func _apply_sail_visual_state() -> void:
	var hull := get_node_or_null("Hull")
	if hull == null:
		return
	var working_sails := hull.find_child("*Sails_Pirate", true, false) as MeshInstance3D
	var raised_sails := hull.find_child("*Sails_Up_Pirate", true, false) as MeshInstance3D
	var storm_fitted := has_module(&"storm_canvas")
	var sails_working := not storm_fitted and current_sail > 0.08 and not is_anchored and not is_docked
	if working_sails:
		working_sails.visible = sails_working or (not storm_fitted and is_docked)
		# Gentle billow so full sail reads as filled canvas.
		var fill := 0.92 + current_sail * 0.12
		working_sails.scale = Vector3(fill, 1.0, fill) if sails_working else Vector3.ONE
	if raised_sails:
		raised_sails.visible = storm_fitted or (not sails_working and not is_docked and current_sail <= 0.08)
	var stage := get_damage_stage()
	if stage >= 2 and working_sails:
		working_sails.visible = false
	if stage >= 3 and raised_sails:
		raised_sails.visible = false


func _setup_damage_presentation() -> void:
	if is_instance_valid(damage_presentation):
		return
	damage_presentation = DAMAGE_PRESENTATION_SCRIPT.new()
	add_child(damage_presentation)
	damage_presentation.setup(self)


func _setup_wake_and_audio() -> void:
	# The hull origin sits waterline_depth under the surface and the bow is +Z.
	_wake_ribbon = TRAIL_RIBBON.build_wake(2.6, 5.0)
	_fit_wake()
	add_child(_wake_ribbon)

	_creak_player = AudioStreamPlayer3D.new()
	_creak_player.name = "HullCreak"
	_creak_player.max_distance = 55.0
	_creak_player.unit_size = 8.0
	_creak_player.volume_db = -10.0
	_creak_player.bus = &"SFX"
	_creak_player.stream = PolishAudio.get_sound(&"creak")
	add_child(_creak_player)


func _update_wake(sail_factor: float) -> void:
	if not is_instance_valid(_wake_ribbon):
		return
	var speed := linear_velocity.length()
	var active := sail_factor > 0.12 and speed > 0.6 and not is_docked
	_wake_ribbon.emitting = active


func _update_sail_feedback(delta: float) -> void:
	_apply_sail_visual_state()
	_emit_sail_band_if_changed()
	_creak_timer = maxf(_creak_timer - delta, 0.0)
	if is_docked or is_anchored or current_sail < 0.15:
		return
	if _creak_timer > 0.0 or not is_instance_valid(_creak_player):
		return
	if absf(helm_input) > 0.2 or current_sail > 0.55:
		_creak_player.pitch_scale = randf_range(0.85, 1.15)
		_creak_player.play()
		_creak_timer = randf_range(2.8, 5.5)


func _emit_sail_band_if_changed() -> void:
	if not is_player_controlled:
		return
	var band := 0
	if current_sail >= 0.75:
		band = 2
	elif current_sail >= 0.25:
		band = 1
	if band == _last_sail_band:
		return
	_last_sail_band = band
	Events.ship_sail_changed.emit(current_sail, self)


func _disable_module_collisions(node: Node) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = true
	for child in node.get_children():
		_disable_module_collisions(child)


func _strip_static_bodies(node: Node) -> void:
	for child in node.get_children():
		if child is StaticBody3D:
			child.free()
		else:
			_strip_static_bodies(child)


func rebuild_cannon_battery() -> void:
	for child in cannon_positions.get_children():
		child.free()
	var visual_root := get_node_or_null("CannonVisuals") as Node3D
	if visual_root == null:
		visual_root = Node3D.new()
		visual_root.name = "CannonVisuals"
		add_child(visual_root)
	for child in visual_root.get_children():
		child.free()
	cannons.clear()
	var guns_per_side := maxi(ceili(float(stats.cannon_count) * 0.5), 1)
	var gun_x := get_hull_half_width() - 0.2
	for index in range(stats.cannon_count):
		var side := -1 if index % 2 == 0 else 1
		var row: int = index / 2
		var cannon = CANNON_SCRIPT.new()
		cannon.name = "PortCannon%02d" % (row + 1) if side < 0 else "StarboardCannon%02d" % (row + 1)
		cannon.battery_side = side
		cannon.cannon_index = index
		cannon.owner_ship = self
		cannon.projectile_scene = CANNONBALL_SCENE
		cannon.reload_time = cannon_reload_seconds * crew_reload_multiplier
		cannon.position = Vector3(side * gun_x, waterline_depth + GUN_HEIGHT, _get_gun_z(row, guns_per_side))
		cannon.rotation.y = PI * 0.5 if side < 0 else -PI * 0.5
		var muzzle := Node3D.new()
		muzzle.name = "Muzzle"
		muzzle.position = Vector3(0.0, 0.1, -0.7)
		cannon.add_child(muzzle)
		cannon_positions.add_child(cannon)
		cannons.append(cannon)
		var gun_visual := CANNON_VISUAL_SCENE.instantiate() as Node3D
		gun_visual.name = "LongGun%02d" % (index + 1)
		gun_visual.transform = cannon.transform
		gun_visual.scale = Vector3.ONE * 0.48
		gun_visual.rotate_y(PI)  # the model's barrel points along +Z
		visual_root.add_child(gun_visual)
		cannon.mount_carriage(gun_visual)
		_disable_module_collisions(gun_visual)
		# Leave the hull, rigging, faction flag, muzzle and actual gun
		# intact. Fade the miniature carriage, barrel and cover together.
		var detail: Array[Node] = gun_visual.find_children("*", "MeshInstance3D", true, false)
		if gun_visual is MeshInstance3D:
			detail.append(gun_visual)
		for part: MeshInstance3D in detail:
			part.visibility_range_end = 148.0
			part.visibility_range_end_margin = 18.0
			part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_fit_hit_body()
	_fit_bow_wave()
	_fit_wake()


func get_hull_half_width() -> float:
	return HULL_HALF_WIDTHS[_get_hull_size()]


func _get_hull_size() -> String:
	var model_path: String = $Hull.scene_file_path
	for size_word: String in HULL_HALF_WIDTHS:
		if model_path.contains(size_word):
			return size_word
	return "Medium"


func _get_gun_z(row: int, guns_per_side: int) -> float:
	var rows: Array = GUN_ROWS.get(_get_hull_size(), [])
	if guns_per_side <= rows.size():
		return rows[row]
	return -float(guns_per_side - 1) * 0.72 + float(row) * 1.45


## Only cannonballs hit this body. The solid hull box stays low.
func _fit_hit_body() -> void:
	var hit_body := get_node_or_null("HitBody") as AnimatableBody3D
	if hit_body == null:
		hit_body = AnimatableBody3D.new()
		hit_body.name = "HitBody"
		hit_body.sync_to_physics = false
		hit_body.collision_layer = CANNON_HIT_LAYER
		hit_body.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		hit_body.add_child(collision)
		add_child(hit_body)
	var ends: Array = HULL_ENDS[_get_hull_size()]
	var hit_shape := hit_body.get_child(0) as CollisionShape3D
	var height := waterline_depth + HIT_BODY_HEIGHT
	(hit_shape.shape as BoxShape3D).size = Vector3(get_hull_half_width() * 2.0, height, ends[1] - ends[0])
	hit_shape.position = Vector3(0.0, height * 0.5, (ends[0] + ends[1]) * 0.5)


## Hangs a flag at the mast head, or `place` flags below it.
func fly_flag(flag: Node3D, place: int = 0) -> void:
	flag.scale = Vector3.ONE * FLAG_SCALE
	flag.position = MAST_HEADS[_get_hull_size()] + Vector3.DOWN * (1.6 + 2.8 * place)


func _fit_wake() -> void:
	if not is_instance_valid(_wake_ribbon):
		return
	_wake_ribbon.width = get_hull_half_width() * 1.13
	_wake_ribbon.position = Vector3(0.0, waterline_depth + 0.06, HULL_ENDS[_get_hull_size()][0] + 0.85)


func _fit_bow_wave() -> void:
	var bow_wave := get_node_or_null("BowWake")
	if bow_wave == null:
		bow_wave = BOW_WAVE_SCRIPT.new()
		bow_wave.name = "BowWake"
		add_child(bow_wave)
	# The stem runs about a metre past the hull box.
	var bow: float = HULL_ENDS[_get_hull_size()][1] + 1.0
	bow_wave.position = Vector3(0.0, waterline_depth + 0.06, bow)
	bow_wave.fit(get_hull_half_width(), bow * 1.5)


func get_cannon_count() -> int:
	return cannons.size()


func get_cannons_for_side(side: int) -> Array:
	var result: Array = []
	for cannon in cannons:
		if cannon.battery_side == signi(side):
			result.append(cannon)
	return result


func get_ready_cannon_count(side: int) -> int:
	var ready := 0
	for cannon in get_cannons_for_side(side):
		if not cannon.is_reloading:
			ready += 1
	return ready


func fire_broadside(side: int = 0) -> Array:
	var selected_side := active_broadside if side == 0 else signi(side)
	active_broadside = selected_side
	var projectiles: Array = []
	for cannon in get_cannons_for_side(selected_side):
		# ShipCannon.fire() already emits Events.cannon_fired for each shot;
		# emitting here too doubled every FeelPass/audio/crew cannon event.
		var projectile = cannon.fire()
		if projectile:
			projectiles.append(projectile)
	if projectiles.is_empty() and is_player_controlled:
		# Dry click feedback — player knows the battery is still reloading.
		Events.toast_requested.emit("GUNS RELOADING", get_broadside_status_text())
	elif not projectiles.is_empty() and is_player_controlled:
		# FEEL-PASS: one weighted broadside pulse for the volley.
		FeelPass.pulse_broadside_fire(projectiles.size())
	return projectiles


func get_reloads() -> Array:
	return cannons.map(func(cannon) -> float: return cannon.reload_remaining)


## After a load. Guns the save says nothing about are loaded.
func restore_battery(side: int, reloads: Array) -> void:
	active_broadside = side
	for i in cannons.size():
		cannons[i].reload_remaining = reloads[i] if i < reloads.size() else 0.0
		cannons[i].is_reloading = cannons[i].reload_remaining > 0.0


func advance_cannon_reload(delta: float) -> void:
	for cannon in cannons:
		cannon.advance_reload(delta)


func get_broadside_status_text() -> String:
	var side_name := "PORT" if active_broadside < 0 else "STARBOARD"
	var total := get_cannons_for_side(active_broadside).size()
	var ready := get_ready_cannon_count(active_broadside)
	if total <= 0:
		return "NO GUNS"
	if ready >= total:
		return "%s BROADSIDE READY — Space fire  •  Q switch side" % side_name
	return "%s BROADSIDE %d/%d reloading" % [side_name, ready, total]


func configure_crew_bonuses(reload_multiplier: float, sail_multiplier: float, turn_multiplier: float, flood_multiplier: float) -> void:
	crew_reload_multiplier = clampf(reload_multiplier, 0.4, 1.0)
	crew_sail_multiplier = clampf(sail_multiplier, 1.0, 1.25)
	crew_turn_multiplier = clampf(turn_multiplier, 1.0, 1.35)
	crew_flood_multiplier = clampf(flood_multiplier, 0.5, 1.0)
	for cannon in cannons:
		cannon.reload_time = cannon_reload_seconds * crew_reload_multiplier
