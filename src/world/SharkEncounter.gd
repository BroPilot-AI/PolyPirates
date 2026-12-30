class_name SharkEncounter
extends CharacterBody3D

const SHARK_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Characters/Shark.tscn")
const Wildlife := preload("res://src/wildlife/WildlifeCatalog.gd")
const TAIL_BONES: Array[StringName] = [&"tail_01", &"tail_02", &"tail_03", &"tail_04", &"tail_05"]

@export_range(5.0, 80.0, 1.0) var detection_radius: float = 28.0
@export_range(0.5, 10.0, 0.1) var attack_range: float = 2.4
@export_range(0.5, 10.0, 0.1) var hunt_speed: float = 5.2
@export_range(0.2, 10.0, 0.1) var patrol_speed: float = 1.6
@export_range(1, 100, 1) var bite_damage: int = 20
@export_range(0.0, 10.0, 0.1) var attack_cooldown: float = 1.6
@export_range(1.0, 20.0, 0.5) var patrol_radius: float = 7.0
@export_range(10, 500, 5) var maximum_health: int = 120

var target: Node3D
var safe_zone_center: Vector3 = Vector3.ZERO
var safe_zone_radius: float = 0.0
var home_position: Vector3
var shark_model: Node3D
var skeleton: Skeleton3D
var attacks_landed: int = 0
var _hunting: bool = false
var _attack_timer: float = 0.0
var _swim_phase: float = 0.0
var _tail_bone_indices: Array[int] = []
var _tail_base_rotations: Array[Quaternion] = []
var _current_health: int = 0
var _harvested: bool = false
## Holds the game day another shark comes, once this one is killed.
var hunted_flag: StringName = &""
var _layers := Vector2i.ZERO


func _ready() -> void:
	home_position = global_position
	_current_health = maximum_health
	_spawn_authentic_model()
	_layers = Vector2i(collision_layer, collision_mask)
	Events.regional_day.connect(_return_when_due)
	if GameState.world_time < float(GameState.story_state.get_flag(hunted_flag, 0.0)):
		_set_harvested(true)


func _process(delta: float) -> void:
	simulate_encounter(delta)


func setup(swimmer: Node3D, shore_center: Vector3, shore_safe_radius: float) -> void:
	target = swimmer
	safe_zone_center = shore_center
	safe_zone_radius = shore_safe_radius
	home_position = global_position


func simulate_encounter(delta: float) -> void:
	_swim_phase += delta
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_animate_rig()

	if _should_hunt_target():
		_hunting = true
		_hunt_target(delta)
	else:
		_hunting = false
		_patrol_or_return(delta)


func is_hunting() -> bool:
	return _hunting


func get_attacks_landed() -> int:
	return attacks_landed


func get_swim_phase() -> float:
	return _swim_phase


func take_damage(amount: int, _source: Node = null) -> bool:
	if _harvested or amount <= 0:
		return false
	PolishAudio.play_effect(&"slash", global_position, -6.0, 0.7)
	_current_health = maxi(_current_health - amount, 0)
	if _current_health > 0:
		return false
	if hunted_flag != &"":
		GameState.story_state.set_flag(hunted_flag, GameState.world_time + Wildlife.DAYS_AWAY)
	GameState.add_item("shark_meat", 2)
	GameState.add_item("shark_tooth", 1)
	GameState.campaign_state.record_livelihood_yield(&"hunting", "shark", 80)
	_set_harvested(true)
	return true


func _set_harvested(gone: bool) -> void:
	_harvested = gone
	set_process(not gone)
	collision_layer = 0 if gone else _layers.x
	collision_mask = 0 if gone else _layers.y
	visible = not gone


func _return_when_due() -> void:
	if _harvested and GameState.story_state.get_flag(hunted_flag, INF) <= GameState.world_time:
		GameState.story_state.story_flags.erase(hunted_flag)
		global_position = home_position
		_current_health = maximum_health
		_set_harvested(false)


func is_harvested() -> bool:
	return _harvested


func has_authentic_shark_model() -> bool:
	return is_instance_valid(shark_model) and is_instance_valid(skeleton) and _tail_bone_indices.size() == TAIL_BONES.size()


func _should_hunt_target() -> bool:
	if not is_instance_valid(target) or not target.has_method("is_in_water") or not target.is_in_water():
		return false
	var target_horizontal := Vector2(target.global_position.x, target.global_position.z)
	var safe_center_horizontal := Vector2(safe_zone_center.x, safe_zone_center.z)
	if target_horizontal.distance_to(safe_center_horizontal) <= safe_zone_radius:
		return false
	return global_position.distance_to(target.global_position) <= detection_radius


func _hunt_target(delta: float) -> void:
	var pursuit_point := target.global_position
	pursuit_point.y = clampf(target.global_position.y - 0.35, -5.5, -0.9)
	var offset := pursuit_point - global_position
	var distance := offset.length()
	if distance > 0.01:
		var direction := offset / distance
		global_position += direction * minf(hunt_speed * delta, distance)
		_face_direction(direction)
	if global_position.distance_to(target.global_position) <= attack_range and _attack_timer <= 0.0:
		target.take_damage(bite_damage, self)
		PolishAudio.play_effect(&"splash", global_position, -4.0, 0.85)
		attacks_landed += 1
		_attack_timer = attack_cooldown


func _patrol_or_return(delta: float) -> void:
	var home_offset := home_position - global_position
	if home_offset.length() > patrol_radius * 1.5:
		var return_direction := home_offset.normalized()
		global_position += return_direction * minf(hunt_speed * delta, home_offset.length())
		_face_direction(return_direction)
		return
	var patrol_target := home_position + Vector3(
		cos(_swim_phase * 0.35) * patrol_radius,
		-0.25 + sin(_swim_phase * 0.7) * 0.25,
		sin(_swim_phase * 0.35) * patrol_radius
	)
	var patrol_offset := patrol_target - global_position
	if patrol_offset.length() > 0.01:
		var patrol_direction := patrol_offset.normalized()
		global_position += patrol_direction * minf(patrol_speed * delta, patrol_offset.length())
		_face_direction(patrol_direction)


func _spawn_authentic_model() -> void:
	shark_model = SHARK_SCENE.instantiate() as Node3D
	shark_model.name = "SyntySharkModel"
	# The authored shark's nose points along local -X; rotate it onto this
	# controller's conventional local -Z forward axis.
	shark_model.rotation.y = -PI * 0.5
	add_child(shark_model)
	_disable_model_collisions(shark_model)
	skeleton = _find_skeleton(shark_model)
	if not skeleton:
		push_error("Synty shark prefab is missing its Skeleton3D")
		return
	for bone_name in TAIL_BONES:
		var bone_index := skeleton.find_bone(bone_name)
		if bone_index < 0:
			push_error("Synty shark rig is missing bone: " + bone_name)
			continue
		_tail_bone_indices.append(bone_index)
		_tail_base_rotations.append(skeleton.get_bone_pose_rotation(bone_index))


func _animate_rig() -> void:
	if not skeleton:
		return
	for index in _tail_bone_indices.size():
		var wave := sin(_swim_phase * 5.5 - float(index) * 0.7)
		var amplitude := deg_to_rad(7.0 + float(index) * 2.5)
		var sway := Quaternion(Vector3.UP, wave * amplitude)
		skeleton.set_bone_pose_rotation(_tail_bone_indices[index], _tail_base_rotations[index] * sway)


func _face_direction(direction: Vector3) -> void:
	var horizontal := Vector3(direction.x, 0.0, direction.z)
	if horizontal.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-horizontal.x, -horizontal.z), 0.16)


func _disable_model_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_model_collisions(child)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null
