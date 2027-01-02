class_name ShipCannon
extends Node3D

signal cannon_fired(projectile: Node)

const RECOIL := preload("res://src/ship/cannon_recoil.tres")
var _carriage: Node3D
var _seat: Vector3
var _inboard: Vector3
var _kick: Tween

const SHOT_EFFECTS := preload("res://src/combat/ShotEffects.gd")

## Keeps a shot above the water for about 45 m and below the rail of its target.
const SHOT_LIFT_DEGREES: float = 2.5
## A flooded ship in a trough would otherwise fire from under water.
const LOWEST_MUZZLE: float = 0.25

@export var elevation_speed: float = 30.0
@export var min_elevation: float = -10.0
@export var max_elevation: float = 45.0
@export var projectile_scene: PackedScene

@onready var muzzle: Node3D = $Muzzle

var current_elevation: float = 0.0
var is_reloading: bool = false
var reload_time: float = 3.0
var reload_remaining: float = 0.0
var battery_side: int = 1
var cannon_index: int = 0
var owner_ship: Node


func aim_up(delta: float) -> void:
	if is_reloading:
		return
	current_elevation = minf(current_elevation + elevation_speed * delta, max_elevation)
	rotation.x = deg_to_rad(current_elevation)


func aim_down(delta: float) -> void:
	if is_reloading:
		return
	current_elevation = maxf(current_elevation - elevation_speed * delta, min_elevation)
	rotation.x = deg_to_rad(current_elevation)


## The rendered carriage slides in ship-local space. The firing solution
## and the ship's interpolation anchor never follow the visual kick.
func mount_carriage(visual: Node3D) -> void:
	_carriage = visual
	_seat = visual.position
	_inboard = -visual.basis.z.normalized()


func _recoil(time: float) -> void:
	if is_instance_valid(_carriage):
		_carriage.position = _seat + _inboard * RECOIL.sample(time)


func fire() -> Node:
	if is_reloading or projectile_scene == null:
		return null

	is_reloading = true
	reload_remaining = reload_time
	var projectile: Node = projectile_scene.instantiate()
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	scene_root.add_child(projectile)
	var aim := _get_level_aim()
	aim.origin.y = maxf(aim.origin.y, LOWEST_MUZZLE)
	projectile.global_position = aim.origin
	var direction: Vector3 = -aim.basis.z
	var shot_damage: int = owner_ship.stats.cannon_damage if is_instance_valid(owner_ship) else 30
	# A frozen hull cannot move, but scripted sail/buoyancy code still writes
	# its linear_velocity property every frame and the stale value accumulates;
	# inheriting it would launch shots with phantom drift.
	var inherited_velocity: Vector3 = Vector3.ZERO
	if owner_ship is RigidBody3D and not (owner_ship as RigidBody3D).freeze:
		inherited_velocity = (owner_ship as RigidBody3D).linear_velocity
	if projectile.has_method("launch"):
		projectile.launch(direction, owner_ship, shot_damage, inherited_velocity)
	SHOT_EFFECTS.muzzle(scene_root, aim.origin, direction)

	if is_instance_valid(_carriage):
		if _kick and _kick.is_valid():
			_kick.kill()
		_kick = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_kick.tween_method(_recoil, 0.0, 0.55, 0.55)
	Events.cannon_fired.emit(owner_ship, cannon_index)
	cannon_fired.emit(projectile)
	return projectile


## The muzzle as it is when the ship rides upright. A hard turn leans the hull
## 7 degrees, which would send shots into the sea or over the target.
func _get_level_aim() -> Transform3D:
	var aim := muzzle.global_transform
	if owner_ship is Node3D:
		var ship := owner_ship as Node3D
		var upright := Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.global_position)
		aim = upright * ship.global_transform.affine_inverse() * aim
	return aim.rotated_local(Vector3.RIGHT, deg_to_rad(SHOT_LIFT_DEGREES))


func advance_reload(delta: float) -> void:
	if not is_reloading:
		return
	reload_remaining = maxf(reload_remaining - delta, 0.0)
	if reload_remaining <= 0.0:
		is_reloading = false


func _process(delta: float) -> void:
	advance_reload(delta)
