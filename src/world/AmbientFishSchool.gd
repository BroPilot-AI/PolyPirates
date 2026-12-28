class_name AmbientFishSchool
extends Node3D

const FISH_SCENES: Array[PackedScene] = [
	preload("res://Assets/Quaternius/AnimatedFish/Fish1.glb"),
	preload("res://Assets/Quaternius/AnimatedFish/Fish2.glb"),
	preload("res://Assets/Quaternius/AnimatedFish/Fish3.glb"),
]
const SWIM_ANIMATION := &"Swim"

@export_range(1, 48, 1) var fish_count: int = 12
@export_range(2.0, 40.0, 0.5) var patrol_radius: float = 12.0
@export_range(0.1, 5.0, 0.1) var minimum_depth: float = 0.35
@export_range(0.5, 8.0, 0.1) var maximum_depth: float = 3.6
@export_range(0.1, 2.0, 0.05) var near_surface_maximum_depth: float = 0.75
@export_range(0.0, 1.0, 0.05) var near_surface_fraction: float = 0.25
@export_range(0.1, 5.0, 0.1) var minimum_speed: float = 0.65
@export_range(0.1, 5.0, 0.1) var maximum_speed: float = 1.35
@export_range(0.02, 0.5, 0.01) var fish_scale: float = 0.11
@export var random_seed: int = 73013

var fish_members: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = random_seed
	spawn_school()


func _process(delta: float) -> void:
	simulate_school(delta)


func spawn_school() -> void:
	for existing in fish_members:
		if is_instance_valid(existing):
			existing.queue_free()
	fish_members.clear()

	var near_surface_count := maxi(1, roundi(fish_count * near_surface_fraction))
	for index in fish_count:
		var species_index := index % FISH_SCENES.size()
		var member := Node3D.new()
		member.name = "Fish_%02d" % index
		member.set_meta("species_index", species_index)
		member.set_meta("swim_speed", _rng.randf_range(minimum_speed, maximum_speed))
		var heading_angle := _rng.randf_range(0.0, TAU)
		member.set_meta("heading", Vector3(cos(heading_angle), _rng.randf_range(-0.04, 0.04), sin(heading_angle)).normalized())
		var distance := sqrt(_rng.randf()) * patrol_radius
		var position_angle := _rng.randf_range(0.0, TAU)
		var is_near_surface := index < near_surface_count
		var member_minimum_depth := minimum_depth if is_near_surface else maxf(near_surface_maximum_depth + 0.65, minimum_depth)
		var member_maximum_depth := near_surface_maximum_depth if is_near_surface else maximum_depth
		member.set_meta("near_surface", is_near_surface)
		member.set_meta("minimum_depth", member_minimum_depth)
		member.set_meta("maximum_depth", member_maximum_depth)
		member.position = Vector3(
			cos(position_angle) * distance,
			-_rng.randf_range(member_minimum_depth, member_maximum_depth),
			sin(position_angle) * distance
		)
		add_child(member)

		var model := FISH_SCENES[species_index].instantiate() as Node3D
		model.name = "Model"
		model.scale = Vector3.ONE * fish_scale
		model.rotation.y = PI * 0.5
		member.add_child(model)
		play_swim_animation(model, _rng.randf())
		_update_facing(member)
		fish_members.append(member)


func simulate_school(delta: float) -> void:
	for member in fish_members:
		if not is_instance_valid(member):
			continue
		var heading: Vector3 = member.get_meta("heading", Vector3.FORWARD)
		var speed: float = member.get_meta("swim_speed", minimum_speed)
		member.position += heading * speed * delta

		var horizontal := Vector2(member.position.x, member.position.z)
		if horizontal.length() > patrol_radius:
			var inward := Vector3(-member.position.x, heading.y, -member.position.z).normalized()
			heading = inward
			horizontal = horizontal.normalized() * patrol_radius
			member.position.x = horizontal.x
			member.position.z = horizontal.y

		var member_minimum_depth: float = member.get_meta("minimum_depth", minimum_depth)
		var member_maximum_depth: float = member.get_meta("maximum_depth", maximum_depth)
		var shallow_limit := -member_minimum_depth
		var deep_limit := -member_maximum_depth
		if member.position.y > shallow_limit:
			member.position.y = shallow_limit
			heading.y = -absf(heading.y) - 0.03
		elif member.position.y < deep_limit:
			member.position.y = deep_limit
			heading.y = absf(heading.y) + 0.03

		member.set_meta("heading", heading.normalized())
		_update_facing(member)


func play_swim_animation(model: Node, phase: float = 0.0) -> void:
	var player := _find_animation_player(model)
	if player == null or not player.has_animation(SWIM_ANIMATION):
		push_error("Animated fish asset is missing its Swim action")
		return
	var swim := player.get_animation(SWIM_ANIMATION)
	swim.loop_mode = Animation.LOOP_LINEAR
	player.play(SWIM_ANIMATION)
	player.seek(swim.length * phase, true)


func get_fish_count() -> int:
	return fish_members.size()


func get_active_species_count() -> int:
	var species: Dictionary = {}
	for member in fish_members:
		species[member.get_meta("species_index", -1)] = true
	return species.size()


func get_near_surface_fish_count() -> int:
	var count := 0
	for member in fish_members:
		if member.get_meta("near_surface", false):
			count += 1
	return count


func all_fish_use_natural_scale() -> bool:
	for member in fish_members:
		var model := member.get_node_or_null("Model") as Node3D
		if model == null or model.scale.x > 0.18:
			return false
	return not fish_members.is_empty()


func all_fish_are_below_surface() -> bool:
	for member in fish_members:
		if member.position.y > -minimum_depth + 0.001:
			return false
	return not fish_members.is_empty()


func all_fish_are_inside_patrol_volume() -> bool:
	for member in fish_members:
		if Vector2(member.position.x, member.position.z).length() > patrol_radius + 0.001:
			return false
		var member_minimum_depth: float = member.get_meta("minimum_depth", minimum_depth)
		var member_maximum_depth: float = member.get_meta("maximum_depth", maximum_depth)
		if member.position.y > -member_minimum_depth + 0.001 or member.position.y < -member_maximum_depth - 0.001:
			return false
	return not fish_members.is_empty()


func all_fish_are_animating() -> bool:
	for member in fish_members:
		var player := _find_animation_player(member)
		if player == null or not player.is_playing() or player.current_animation != SWIM_ANIMATION:
			return false
	return not fish_members.is_empty()


func _update_facing(member: Node3D) -> void:
	var heading: Vector3 = member.get_meta("heading", Vector3.FORWARD)
	member.rotation.y = atan2(-heading.x, -heading.z)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null
