class_name FishSchool
extends Node3D

@export_range(1, 256, 1) var fish_count: int = 48
@export var boundary_size := Vector3(24.0, 7.0, 20.0)
@export_range(0.1, 10.0, 0.1) var minimum_speed: float = 1.0
@export_range(0.1, 10.0, 0.1) var maximum_speed: float = 2.4
@export_range(0.1, 10.0, 0.1) var neighbor_radius: float = 3.2
@export_range(0.05, 5.0, 0.05) var separation_radius: float = 0.85
@export_range(0.01, 10.0, 0.05) var maximum_steering: float = 2.6
@export_range(0.0, 5.0, 0.05) var separation_weight: float = 1.7
@export_range(0.0, 5.0, 0.05) var alignment_weight: float = 0.9
@export_range(0.0, 5.0, 0.05) var cohesion_weight: float = 0.75
@export_range(0.0, 5.0, 0.05) var target_weight: float = 0.55
@export_range(0.0, 5.0, 0.05) var boundary_weight: float = 1.8
@export_range(0.5, 40.0, 0.5) var threat_radius: float = 9.0
@export_range(0.0, 10.0, 0.1) var threat_weight: float = 4.2
@export_range(1.0, 3.0, 0.05) var panic_speed_multiplier: float = 1.45
@export_range(0.1, 12.0, 0.1) var obstacle_look_ahead: float = 3.5
@export_range(1, 16, 1) var obstacle_check_stride: int = 4
@export_flags_3d_physics var obstacle_collision_mask: int = 1
@export_range(0.01, 2.0, 0.01) var fish_scale: float = 0.18
@export var fish_mesh: Mesh
## Rotates mesh-space geometry so the model's nose lines up with -Z before the
## look-at aim. Quaternius fish meshes point +X, so without this the school
## swims tail-first.
@export var mesh_basis_correction: Basis = Basis.IDENTITY
@export var random_seed: int = 44117

var positions := PackedVector3Array()
var velocities := PackedVector3Array()
var target_waypoint := Vector3.ZERO

var _renderer: MultiMeshInstance3D
var _grid: Dictionary = {}
# Each grid rebuild starts a new snapshot. Fish in one cell share the same
# ordered candidates, but still test each distance and force independently.
var _neighbors_by_cell: Dictionary = {}
static var _stencil: Array[Vector3i] = _make_stencil()
var _obstacle_ray := PhysicsRayQueryParameters3D.new()


static func _make_stencil() -> Array[Vector3i]:
	var offsets: Array[Vector3i] = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				offsets.append(Vector3i(x, y, z))
	return offsets
var _cached_avoidance := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _waypoint_age: float = 0.0
var _simulation_frame: int = 0
var _threats: Array[WeakRef] = []


func _ready() -> void:
	_rng.seed = random_seed
	spawn_school()


func _process(delta: float) -> void:
	simulate_school(delta)


func spawn_school() -> void:
	positions.resize(fish_count)
	velocities.resize(fish_count)
	_cached_avoidance.resize(fish_count)
	var half := boundary_size * 0.5
	for index in fish_count:
		positions[index] = Vector3(
			_rng.randf_range(-half.x, half.x),
			_rng.randf_range(-half.y, half.y),
			_rng.randf_range(-half.z, half.z)
		) * 0.72
		var direction := Vector3(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-0.25, 0.25),
			_rng.randf_range(-1.0, 1.0)
		).normalized()
		velocities[index] = direction * _rng.randf_range(minimum_speed, maximum_speed)
		_cached_avoidance[index] = Vector3.ZERO
	_choose_waypoint()
	_build_renderer()
	_rebuild_spatial_grid()
	_sync_multimesh()


func simulate_school(delta: float) -> void:
	if fish_count <= 0 or positions.size() != fish_count:
		return
	_waypoint_age += delta
	if _waypoint_age >= 8.0 or _school_center().distance_to(target_waypoint) < 2.0:
		_choose_waypoint()
	_rebuild_spatial_grid()

	var next_positions := positions.duplicate()
	var next_velocities := velocities.duplicate()
	for index in fish_count:
		if (_simulation_frame + index) % obstacle_check_stride == 0:
			_cached_avoidance[index] = sample_obstacle_avoidance(index)
		_compute_flocking_forces(index)
		var threat_force := get_threat_avoidance_force(index)
		var acceleration: Vector3 = (
			_force_separation * separation_weight
			+ _force_alignment * alignment_weight
			+ _force_cohesion * cohesion_weight
			+ _force_target * target_weight
			+ _boundary_steering(positions[index]) * boundary_weight
			+ _cached_avoidance[index] * 2.2
			+ threat_force * threat_weight
		)
		var velocity := velocities[index] + _limit(acceleration, maximum_steering) * delta
		var current_maximum_speed := maximum_speed * (panic_speed_multiplier if threat_force.length_squared() > 0.0001 else 1.0)
		var speed := clampf(velocity.length(), minimum_speed, current_maximum_speed)
		velocity = velocity.normalized() * speed if velocity.length_squared() > 0.0001 else Vector3.FORWARD * minimum_speed
		var next_position := positions[index] + velocity * delta
		next_positions[index] = _clamp_to_boundary(next_position)
		next_velocities[index] = velocity
	positions = next_positions
	velocities = next_velocities
	_simulation_frame += 1
	_sync_multimesh()


func get_flocking_forces(index: int) -> Dictionary:
	if index < 0 or index >= positions.size():
		return {"separation": Vector3.ZERO, "alignment": Vector3.ZERO, "cohesion": Vector3.ZERO, "target": Vector3.ZERO}
	_compute_flocking_forces(index)
	return {"separation": _force_separation, "alignment": _force_alignment,
		"cohesion": _force_cohesion, "target": _force_target}


# Scratch values belong to this school. Only the public inspection API
# needs to allocate a dictionary. The update loop consumes these immediately.
var _force_separation: Vector3
var _force_alignment: Vector3
var _force_cohesion: Vector3
var _force_target: Vector3


func _compute_flocking_forces(index: int) -> void:
	var current_position := positions[index]
	var current_velocity := velocities[index]
	var separation := Vector3.ZERO
	var average_velocity := Vector3.ZERO
	var center_of_mass := Vector3.ZERO
	var neighbor_count := 0
	for neighbor_index in _neighbor_indices(current_position):
		if neighbor_index == index:
			continue
		var offset := current_position - positions[neighbor_index]
		var distance_squared := offset.length_squared()
		if distance_squared <= 0.0001 or distance_squared > neighbor_radius * neighbor_radius:
			continue
		neighbor_count += 1
		average_velocity += velocities[neighbor_index]
		center_of_mass += positions[neighbor_index]
		if distance_squared < separation_radius * separation_radius:
			# Separation is inverse-square: a fish twice as close pushes four
			# times harder, preventing dense clumps without a physics body.
			separation += offset / distance_squared

	var alignment := Vector3.ZERO
	var cohesion := Vector3.ZERO
	if neighbor_count > 0:
		# Alignment steers toward the neighbors' average velocity direction.
		average_velocity /= float(neighbor_count)
		alignment = _steer_toward_velocity(current_velocity, average_velocity.normalized() * maximum_speed)
		# Cohesion points from this fish toward the neighbors' center of mass.
		center_of_mass /= float(neighbor_count)
		cohesion = _steer_toward_velocity(current_velocity, (center_of_mass - current_position).normalized() * maximum_speed)
	var target := _steer_toward_velocity(current_velocity, (target_waypoint - current_position).normalized() * maximum_speed)
	_force_separation = _limit(separation, maximum_steering)
	_force_alignment = alignment
	_force_cohesion = cohesion
	_force_target = target


func add_threat(threat: Node3D) -> void:
	if not is_instance_valid(threat):
		return
	for entry in _threats:
		if entry.get_ref() == threat:
			return
	_threats.append(weakref(threat))


func clear_threats() -> void:
	_threats.clear()


func get_registered_threat_count() -> int:
	_prune_invalid_threats()
	return _threats.size()


func get_threat_avoidance_force(index: int) -> Vector3:
	if index < 0 or index >= positions.size() or threat_radius <= 0.0:
		return Vector3.ZERO
	_prune_invalid_threats()
	var fish_global_position := to_global(positions[index])
	var flee_global := Vector3.ZERO
	var radius_squared := threat_radius * threat_radius
	for entry in _threats:
		var threat := entry.get_ref() as Node3D
		if threat == null:
			continue
		var offset := fish_global_position - threat.global_position
		var distance_squared := offset.length_squared()
		if distance_squared <= 0.0001 or distance_squared > radius_squared:
			continue
		# Like boid separation, inverse-square falloff creates a decisive burst
		# close to a swimmer or predator while leaving distant fish undisturbed.
		flee_global += offset / distance_squared
	if flee_global.length_squared() <= 0.0001:
		return Vector3.ZERO
	var flee_local := global_basis.inverse() * flee_global
	return _limit(flee_local, maximum_steering)


func _prune_invalid_threats() -> void:
	for index in range(_threats.size() - 1, -1, -1):
		if not is_instance_valid(_threats[index].get_ref()):
			_threats.remove_at(index)


func sample_obstacle_avoidance(index: int) -> Vector3:
	if index < 0 or index >= positions.size() or not is_inside_tree() or velocities[index].length_squared() < 0.0001:
		return Vector3.ZERO
	var direction := velocities[index].normalized()
	var start := to_global(positions[index])
	var finish := start + global_basis * direction * obstacle_look_ahead
	var query := _obstacle_ray
	query.from = start
	query.to = finish
	query.collision_mask = obstacle_collision_mask
	query.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.ZERO
	var local_normal := global_basis.inverse() * (hit["normal"] as Vector3)
	# The surface normal is the cheapest safe escape direction. Adding a small
	# lateral component stops the school from repeatedly braking head-on.
	var lateral := direction.cross(Vector3.UP)
	if lateral.length_squared() < 0.001:
		lateral = Vector3.RIGHT
	return _limit(local_normal.normalized() + lateral.normalized() * 0.35, maximum_steering)


func set_agent_state(index: int, local_position: Vector3, velocity: Vector3) -> void:
	if index < 0 or index >= positions.size():
		return
	positions[index] = local_position
	velocities[index] = velocity
	_rebuild_spatial_grid()
	_sync_multimesh()


func get_fish_count() -> int:
	return positions.size()


func uses_multimesh_rendering() -> bool:
	return is_instance_valid(_renderer) and _renderer.multimesh != null


func all_agents_inside_boundary() -> bool:
	var half := boundary_size * 0.5 + Vector3.ONE * 0.001
	for point in positions:
		if absf(point.x) > half.x or absf(point.y) > half.y or absf(point.z) > half.z:
			return false
	return not positions.is_empty()


func is_target_inside_boundary() -> bool:
	var half := boundary_size * 0.5 + Vector3.ONE * 0.001
	return absf(target_waypoint.x) <= half.x and absf(target_waypoint.y) <= half.y and absf(target_waypoint.z) <= half.z


func _build_renderer() -> void:
	if is_instance_valid(_renderer):
		_renderer.queue_free()
	_renderer = MultiMeshInstance3D.new()
	_renderer.name = "FishMultiMesh"
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = fish_mesh if fish_mesh != null else _create_default_fish_mesh()
	multimesh.instance_count = fish_count
	_renderer.multimesh = multimesh
	add_child(_renderer)


func _create_default_fish_mesh() -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.18, 0.16, 0.52)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.18, 0.68, 0.72)
	material.roughness = 0.72
	mesh.material = material
	return mesh


func _sync_multimesh() -> void:
	if not uses_multimesh_rendering():
		return
	for index in positions.size():
		var direction := velocities[index].normalized()
		var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		var basis := (Basis.looking_at(direction, up) * mesh_basis_correction).scaled(Vector3.ONE * fish_scale)
		_renderer.multimesh.set_instance_transform(index, Transform3D(basis, positions[index]))


func _rebuild_spatial_grid() -> void:
	_grid.clear()
	_neighbors_by_cell.clear()
	var cell_size := maxf(neighbor_radius, 0.1)
	for index in positions.size():
		var cell := Vector3i(
			floori(positions[index].x / cell_size),
			floori(positions[index].y / cell_size),
			floori(positions[index].z / cell_size)
		)
		if not _grid.has(cell):
			_grid[cell] = [] as Array[int]
		(_grid[cell] as Array[int]).append(index)


func _neighbor_indices(point: Vector3) -> Array[int]:
	var cell_size := maxf(neighbor_radius, 0.1)
	var center := Vector3i(floori(point.x / cell_size), floori(point.y / cell_size), floori(point.z / cell_size))
	if _neighbors_by_cell.has(center):
		return _neighbors_by_cell[center]
	var result: Array[int] = []
	for offset in _stencil:
		var members = _grid.get(center + offset)
		if members != null:
			result.append_array(members as Array[int])
	_neighbors_by_cell[center] = result
	return result


func _boundary_steering(point: Vector3) -> Vector3:
	var half := boundary_size * 0.5
	var margin := Vector3(maxf(half.x * 0.2, 0.5), maxf(half.y * 0.25, 0.5), maxf(half.z * 0.2, 0.5))
	var force := Vector3.ZERO
	if absf(point.x) > half.x - margin.x:
		force.x = -signf(point.x)
	if absf(point.y) > half.y - margin.y:
		force.y = -signf(point.y)
	if absf(point.z) > half.z - margin.z:
		force.z = -signf(point.z)
	return force.normalized() * maximum_steering if force.length_squared() > 0.0 else Vector3.ZERO


func _clamp_to_boundary(point: Vector3) -> Vector3:
	var half := boundary_size * 0.5
	return Vector3(
		clampf(point.x, -half.x, half.x),
		clampf(point.y, -half.y, half.y),
		clampf(point.z, -half.z, half.z)
	)


func _steer_toward_velocity(current: Vector3, desired: Vector3) -> Vector3:
	return _limit(desired - current, maximum_steering)


func _limit(vector: Vector3, maximum_length: float) -> Vector3:
	return vector.normalized() * maximum_length if vector.length_squared() > maximum_length * maximum_length else vector


func _choose_waypoint() -> void:
	var half := boundary_size * 0.5 * 0.78
	target_waypoint = Vector3(
		_rng.randf_range(-half.x, half.x),
		_rng.randf_range(-half.y, half.y),
		_rng.randf_range(-half.z, half.z)
	)
	_waypoint_age = 0.0


func _school_center() -> Vector3:
	if positions.is_empty():
		return Vector3.ZERO
	var center := Vector3.ZERO
	for point in positions:
		center += point
	return center / float(positions.size())
