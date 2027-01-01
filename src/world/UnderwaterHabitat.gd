class_name UnderwaterHabitat
extends Node3D

const MicroDetailsScript := preload("res://src/world/UnderwaterMicroDetails.gd")
const FishSchoolScript := preload("res://src/world/FishSchool.gd")
const Blend := preload("res://src/world/VisualBlend.gd")
const BOID_FISH_SCENE := preload("res://Assets/Quaternius/AnimatedFish/Fish2.glb")

const REEF_SCENES: Array[PackedScene] = [
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet.glb"),
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet_02.glb"),
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet_03.glb"),
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet_04.glb"),
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet_05.glb"),
	preload("res://Assets/PolyPizza/CoralReefSet/CoralReefSet_06.glb"),
]
const ANEMONE_SCENES: Array[PackedScene] = [
	preload("res://Assets/PolyPizza/GoogleUnderwater/Anemone_A.glb"),
	preload("res://Assets/PolyPizza/GoogleUnderwater/Anemone_B.glb"),
]
const SEAHORSE_SCENES: Array[PackedScene] = [
	preload("res://Assets/PolyPizza/GoogleUnderwater/Seahorse_A.glb"),
	preload("res://Assets/PolyPizza/GoogleUnderwater/Seahorse_B.glb"),
]
const LARGE_CREATURE_SCENES: Array[PackedScene] = [
	preload("res://Assets/Quaternius/AnimatedFish/Dolphin.glb"),
	preload("res://Assets/Quaternius/AnimatedFish/MantaRay.glb"),
	preload("res://Assets/Quaternius/AnimatedFish/Whale.glb"),
]
const LARGE_CREATURE_EXTENTS: Array[float] = [4.2, 4.6, 12.0]

## Poly Pizza shopping-list accents (kelp / starfish / clam / shell / urchin / sand dollar).
## Baked to .tscn so they also load headless.
const ACCENT_PATHS: Array[String] = [
	"res://Assets/PolyPizza/ReefExtras/Starfish.tscn",
	"res://Assets/PolyPizza/ReefExtras/Kelp.tscn",
	"res://Assets/PolyPizza/ReefExtras/Clam.tscn",
	"res://Assets/PolyPizza/ReefExtras/Seashell.tscn",
	"res://Assets/PolyPizza/ReefExtras/SeaUrchin.tscn",
	"res://Assets/PolyPizza/ReefExtras/SandDollar.tscn",
]
# Believable-stylized prop sizes.
const ACCENT_EXTENTS: Array[float] = [0.3, 1.4, 0.26, 0.24, 0.22, 0.15]

@export_range(1, 12, 1) var reef_cluster_count: int = 6
@export_range(0, 40, 1) var anemone_count: int = 10
@export_range(0, 30, 1) var seahorse_count: int = 6
@export_range(0, 48, 1) var accent_count: int = 14
@export_range(8.0, 80.0, 1.0) var habitat_radius: float = 30.0
@export_range(1.0, 12.0, 0.25) var reef_depth: float = 4.5
@export var random_seed: int = 1742

var reef_clusters: Array[Node3D] = []
var seabed_patches: Array[MeshInstance3D] = []
var anemones: Array[Node3D] = []
var seahorses: Array[Node3D] = []
var reef_accents: Array[Node3D] = []
var large_creatures: Array[Node3D] = []
var micro_details: Node3D
var reef_boid_school: Node3D
var _rng := RandomNumberGenerator.new()
var _elapsed: float = 0.0
var _terrain_generator: TerrainGenerator
var _island_origin_global := Vector3.ZERO
var _deep_habitat_visible: bool = true
var _accent_scenes: Array[PackedScene] = []
var _accent_multimesh_root: Node3D


func _ready() -> void:
	_rng.seed = random_seed
	_load_accent_scenes()
	_spawn_reef_clusters()
	_spawn_small_reef_life()
	_spawn_reef_accents()
	_spawn_large_creatures()
	_spawn_living_micro_details()


func _process(delta: float) -> void:
	_elapsed += delta
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(camera):
		update_camera_visibility(camera.global_position.y, camera.global_position)
	if not _deep_habitat_visible:
		return
	_animate_seahorses()
	_patrol_large_creatures()


func update_camera_visibility(camera_height: float, camera_position: Variant = null) -> void:
	var within_streaming_range := true
	if camera_position is Vector3:
		var camera_world := camera_position as Vector3
		within_streaming_range = Vector2(camera_world.x, camera_world.z).distance_to(Vector2(global_position.x, global_position.z)) <= maxf(habitat_radius * 4.0, 180.0)
	var should_show := camera_height < -0.05 and within_streaming_range
	if should_show == _deep_habitat_visible:
		return
	_deep_habitat_visible = should_show
	for node in reef_clusters + anemones + seahorses + reef_accents + large_creatures:
		if is_instance_valid(node):
			node.visible = should_show
	if is_instance_valid(micro_details):
		micro_details.visible = should_show
	if is_instance_valid(reef_boid_school):
		# Visibility alone leaves flocking, threat queries and raycasts running.
		reef_boid_school.set_process(should_show)
		reef_boid_school.visible = should_show
	for creature in large_creatures:
		if is_instance_valid(creature):
			var swimmer := _find_animation_player(creature)
			if swimmer:
				swimmer.active = should_show
	if is_instance_valid(_accent_multimesh_root):
		_accent_multimesh_root.visible = should_show


func is_deep_habitat_visible() -> bool:
	return _deep_habitat_visible


func get_reef_cluster_count() -> int:
	return reef_clusters.size()


func get_seabed_patch_count() -> int:
	return seabed_patches.size()


func get_caustic_overlay_count() -> int:
	var count := 0
	for cluster in reef_clusters:
		if cluster.get_node_or_null("CausticOverlay") != null:
			count += 1
	return count


func get_bubble_vent_count() -> int:
	var count := 0
	for cluster in reef_clusters:
		if cluster.get_node_or_null("BubbleVent") != null:
			count += 1
	return count


func get_reef_variant_count() -> int:
	var variants: Dictionary = {}
	for cluster in reef_clusters:
		variants[cluster.get_meta("variant", -1)] = true
	return variants.size()


func get_anemone_count() -> int:
	return anemones.size()


func get_seahorse_count() -> int:
	return seahorses.size()


func get_accent_count() -> int:
	return reef_accents.size()


func get_accent_variant_count() -> int:
	var variants: Dictionary = {}
	for accent in reef_accents:
		variants[int(accent.get_meta("variant", -1))] = true
	return variants.size()


func get_small_life_variant_count() -> int:
	var variants: Dictionary = {}
	for anemone in anemones:
		variants["anemone_%d" % int(anemone.get_meta("variant", -1))] = true
	for seahorse in seahorses:
		variants["seahorse_%d" % int(seahorse.get_meta("variant", -1))] = true
	return variants.size()


func get_large_creature_count() -> int:
	return large_creatures.size()


func set_swimmer_threat(swimmer: Node3D) -> void:
	_register_school_threat(swimmer)


func set_predator_threat(predator: Node3D) -> void:
	_register_school_threat(predator)


func get_registered_school_threat_count() -> int:
	if not is_instance_valid(reef_boid_school) or not reef_boid_school.has_method("get_registered_threat_count"):
		return 0
	return int(reef_boid_school.get_registered_threat_count())


func _register_school_threat(threat: Node3D) -> void:
	if is_instance_valid(reef_boid_school) and is_instance_valid(threat) and reef_boid_school.has_method("add_threat"):
		reef_boid_school.add_threat(threat)


func _spawn_living_micro_details() -> void:
	micro_details = MicroDetailsScript.new() as Node3D
	micro_details.name = "MicroDetails"
	micro_details.set("effect_width", habitat_radius * 2.35)
	micro_details.set("seabed_depth", reef_depth)
	add_child(micro_details)

	reef_boid_school = FishSchoolScript.new() as Node3D
	reef_boid_school.name = "ReefBoidSchool"
	reef_boid_school.set("fish_count", 40)
	reef_boid_school.set("boundary_size", Vector3(habitat_radius * 1.45, 3.8, habitat_radius * 1.25))
	reef_boid_school.position.y = -3.1
	reef_boid_school.set("minimum_speed", 0.75)
	reef_boid_school.set("maximum_speed", 1.65)
	reef_boid_school.set("neighbor_radius", 2.7)
	reef_boid_school.set("fish_scale", 0.12)
	reef_boid_school.set("random_seed", random_seed + 991)
	# Reuse an authentic Quaternius fish surface in the MultiMesh. The school
	# does not need 40 skeletons—the boid transforms supply the organic motion.
	var source := BOID_FISH_SCENE.instantiate() as Node3D
	var mesh_instance := _find_mesh_instance(source)
	if mesh_instance != null:
		reef_boid_school.set("fish_mesh", mesh_instance.mesh)
		# Quaternius fish noses point +X (AmbientFishSchool applies the same
		# PI/2 yaw to whole scenes). Compose any basis baked on the GLB mesh
		# node so the MultiMesh school faces travel instead of swimming
		# tail-first. The branch is detached, so walk transforms by hand —
		# global_transform is unavailable outside the tree.
		var node_transform := mesh_instance.transform
		var walker := mesh_instance.get_parent()
		while walker != null and walker != source:
			if walker is Node3D:
				node_transform = (walker as Node3D).transform * node_transform
			walker = walker.get_parent()
		reef_boid_school.set("mesh_basis_correction", Basis(Vector3.UP, PI * 0.5) * node_transform.basis.orthonormalized())
	source.free()
	add_child(reef_boid_school)


func configure_seabed(terrain_generator: TerrainGenerator, island_origin_global: Vector3) -> void:
	_terrain_generator = terrain_generator
	_island_origin_global = island_origin_global
	_ground_reef_dressing()
	_build_accent_multimeshes()
	_align_living_details_to_seabed()


func living_details_match_seabed(tolerance: float) -> bool:
	if reef_clusters.is_empty() or not is_instance_valid(micro_details) or not is_instance_valid(reef_boid_school):
		return false
	var average_depth := _average_reef_depth()
	var caustics := micro_details.get_node_or_null("CausticsPlane") as Node3D
	var bubbles := micro_details.get_node_or_null("BubbleStreams") as Node3D
	if caustics == null or bubbles == null:
		return false
	var caustic_depth := micro_details.position.y + caustics.position.y
	var bubble_depth := micro_details.position.y + bubbles.position.y
	var boundary: Vector3 = reef_boid_school.get("boundary_size")
	var school_bottom := reef_boid_school.position.y - boundary.y * 0.5
	return (
		absf(caustic_depth - (average_depth + 0.08)) <= tolerance
		and absf(bubble_depth - (average_depth + 0.18)) <= tolerance
		and absf(school_bottom - (average_depth + 0.45)) <= tolerance
	)


func _align_living_details_to_seabed() -> void:
	if reef_clusters.is_empty() or not is_instance_valid(micro_details) or not is_instance_valid(reef_boid_school):
		return
	var average_depth := _average_reef_depth()
	# The rig authors its plane and vents at -reef_depth. Offset the rig root so
	# those local heights land on the generated shelf instead of an assumed Y.
	micro_details.position.y = average_depth + reef_depth
	_install_reef_caustic_overlays()
	_install_grounded_bubble_vents()
	var boundary: Vector3 = reef_boid_school.get("boundary_size")
	reef_boid_school.position.y = average_depth + boundary.y * 0.5 + 0.45


func _install_reef_caustic_overlays() -> void:
	var template := micro_details.get_node_or_null("CausticsPlane") as MeshInstance3D
	if template == null or template.material_override == null:
		return
	# A single horizontal plane cannot follow the procedural shelf. Keep the
	# reusable template for flat scenes, but use small overlays that inherit each
	# reef patch's grounded transform in the live island habitat.
	template.visible = false
	for cluster in reef_clusters:
		if cluster.get_node_or_null("CausticOverlay") != null:
			continue
		var patch := cluster.get_node_or_null("SeabedPatch") as MeshInstance3D
		if patch == null:
			continue
		var overlay := MeshInstance3D.new()
		overlay.name = "CausticOverlay"
		overlay.mesh = patch.mesh
		overlay.position = patch.position + Vector3.UP * 0.025
		overlay.material_override = template.material_override
		overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(overlay)


func _install_grounded_bubble_vents() -> void:
	var template := micro_details.get_node_or_null("BubbleStreams") as GPUParticles3D
	if template == null or template.process_material == null:
		return
	template.visible = false
	for cluster in reef_clusters:
		if cluster.get_node_or_null("BubbleVent") != null:
			continue
		var vent := GPUParticles3D.new()
		vent.name = "BubbleVent"
		vent.position = Vector3(0.8, 0.16, -0.55)
		vent.amount = 36
		vent.lifetime = maxf(3.0, (-cluster.position.y - 0.5) / 1.75)
		vent.randomness = 0.72
		vent.preprocess = minf(2.5, vent.lifetime * 0.65)
		vent.local_coords = true
		vent.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, -cluster.position.y + 1.0, 4.0))
		var process := template.process_material.duplicate() as ShaderMaterial
		process.set_shader_parameter("emitter_extents", Vector3(0.42, 0.16, 0.42))
		process.set_shader_parameter("stream_count", 1.0)
		process.set_shader_parameter("wave_amplitude", 0.12)
		vent.process_material = process
		vent.draw_pass_1 = template.draw_pass_1
		cluster.add_child(vent)


func _average_reef_depth() -> float:
	var depth_sum := 0.0
	for reef in reef_clusters:
		depth_sum += reef.position.y
	return depth_sum / float(maxi(reef_clusters.size(), 1))


func all_reef_clusters_match_seabed(tolerance: float) -> bool:
	if _terrain_generator == null or reef_clusters.is_empty():
		return false
	for cluster in reef_clusters:
		if absf(cluster.position.y - _local_seabed_height(cluster.position)) > tolerance:
			return false
	return true


func all_reef_variants_are_compact(maximum_raw_spread: float) -> bool:
	for cluster in reef_clusters:
		if float(cluster.get_meta("packed_spread", INF)) > maximum_raw_spread:
			return false
	return not reef_clusters.is_empty()


func all_dressing_is_below_surface() -> bool:
	for prop in reef_clusters + anemones + seahorses + reef_accents:
		if prop.position.y > -1.0:
			return false
	return not reef_clusters.is_empty()


func all_visible_reef_geometry_is_submerged(surface_limit: float = -0.55) -> bool:
	for wrapper in reef_clusters + anemones + seahorses + reef_accents:
		if _highest_visible_geometry_y(wrapper) > surface_limit + 0.01:
			return false
	return not reef_clusters.is_empty()


func all_large_creatures_are_animating() -> bool:
	for creature in large_creatures:
		var animation_player := _find_animation_player(creature)
		if animation_player == null or not animation_player.is_playing():
			return false
	return not large_creatures.is_empty()


func _spawn_reef_clusters() -> void:
	for index in reef_cluster_count:
		var variant := index % REEF_SCENES.size()
		var wrapper := Node3D.new()
		wrapper.name = "ReefCluster_%02d" % index
		wrapper.set_meta("variant", variant)
		var angle := TAU * float(index) / float(maxi(reef_cluster_count, 1)) + _rng.randf_range(-0.18, 0.18)
		var radius := _rng.randf_range(habitat_radius * 0.28, habitat_radius * 0.72)
		wrapper.position = Vector3(cos(angle) * radius, -reef_depth - _rng.randf_range(0.0, 1.4), sin(angle) * radius)
		wrapper.rotation.y = _rng.randf_range(0.0, TAU)
		add_child(wrapper)
		var seabed_patch := _create_seabed_patch(index)
		wrapper.add_child(seabed_patch)
		seabed_patches.append(seabed_patch)
		var model := REEF_SCENES[variant].instantiate() as Node3D
		model.name = "Model"
		wrapper.add_child(model)
		wrapper.set_meta("packed_spread", _pack_reef_showcase(model, index))
		_fit_grounded_model_to_extent(model, _rng.randf_range(4.5, 6.5))
		reef_clusters.append(wrapper)


func _spawn_small_reef_life() -> void:
	for index in anemone_count:
		var variant := index % ANEMONE_SCENES.size()
		var wrapper := _spawn_reef_companion("Anemone_%02d" % index, variant, -0.05)
		var model := ANEMONE_SCENES[variant].instantiate() as Node3D
		model.name = "Model"
		wrapper.add_child(model)
		_fit_grounded_model_to_extent(model, _rng.randf_range(0.4, 0.65))
		# These hand-sized accents cost more triangles than the large reef
		# forms. Keep their authored colours and fade before the fog horizon.
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_end = 24.0
			part.visibility_range_end_margin = 5.0
			part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		anemones.append(wrapper)
	for index in seahorse_count:
		var variant := index % SEAHORSE_SCENES.size()
		var wrapper := _spawn_reef_companion("Seahorse_%02d" % index, variant, 0.7)
		wrapper.set_meta("base_y", wrapper.position.y)
		wrapper.set_meta("phase", _rng.randf_range(0.0, TAU))
		var model := SEAHORSE_SCENES[variant].instantiate() as Node3D
		model.name = "Model"
		wrapper.add_child(model)
		_fit_model_to_extent(model, _rng.randf_range(0.25, 0.4))
		seahorses.append(wrapper)


func _load_accent_scenes() -> void:
	_accent_scenes.clear()
	for path in ACCENT_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var scene := load(path) as PackedScene
		if scene != null:
			_accent_scenes.append(scene)


func _spawn_reef_accents() -> void:
	if _accent_scenes.is_empty() or accent_count <= 0 or reef_clusters.is_empty():
		return
	for index in accent_count:
		var variant := index % _accent_scenes.size()
		var wrapper := _spawn_reef_companion("ReefAccent_%02d" % index, variant, 0.02)
		var model := _accent_scenes[variant].instantiate() as Node3D
		model.name = "Model"
		wrapper.add_child(model)
		# Keep Google Poly textures; strip foreign collision + plastic shine.
		Blend.soft_harmonize_wildlife(model)
		var base_extent := ACCENT_EXTENTS[variant % ACCENT_EXTENTS.size()]
		_fit_grounded_model_to_extent(model, _rng.randf_range(base_extent * 0.85, base_extent * 1.2))
		# Kelp (variant 1) may lean slightly; starfish/shells sit flat on the shelf.
		if variant == 1:
			wrapper.rotation.x = _rng.randf_range(-0.08, 0.08)
		reef_accents.append(wrapper)


func _build_accent_multimeshes() -> void:
	## Batch every repeated mesh ordinal per accent variant. The self-contained
	## baked scenes retain shared texture resources while the reef pays one draw
	## per mesh/material batch instead of one draw per placed prop.
	if is_instance_valid(_accent_multimesh_root) and _accent_multimesh_root.get_child_count() > 0:
		return
	for wrapper in reef_accents:
		if not is_instance_valid(wrapper):
			continue
		for mesh_node in wrapper.find_children("*", "MeshInstance3D", true, false):
			(mesh_node as MeshInstance3D).visible = true
	_accent_multimesh_root = Node3D.new()
	_accent_multimesh_root.name = "ReefAccentMultiMeshes"
	add_child(_accent_multimesh_root)
	var batches: Dictionary = {}
	for wrapper in reef_accents:
		if not is_instance_valid(wrapper):
			continue
		var variant := int(wrapper.get_meta("variant", -1))
		var ordinal := 0
		for mesh_node in wrapper.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			var key := "%d:%d" % [variant, ordinal]
			if not batches.has(key):
				batches[key] = {
					"mesh": mesh_instance.mesh,
					"material": mesh_instance.material_override,
					"transforms": [],
				}
			var batch_dict := batches[key] as Dictionary
			var transforms: Array = batch_dict.get("transforms", []) as Array
			transforms.append(global_transform.affine_inverse() * mesh_instance.global_transform)
			batch_dict["transforms"] = transforms
			batches[key] = batch_dict
			mesh_instance.visible = false
			ordinal += 1
	for key in batches:
		var batch := batches[key] as Dictionary
		var transforms := batch.get("transforms", []) as Array
		if transforms.is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = batch.get("mesh") as Mesh
		multi.instance_count = transforms.size()
		for index in transforms.size():
			multi.set_instance_transform(index, transforms[index] as Transform3D)
		var instance := MultiMeshInstance3D.new()
		instance.name = "AccentBatch_%s" % String(key).replace(":", "_")
		instance.multimesh = multi
		instance.material_override = batch.get("material") as Material
		_accent_multimesh_root.add_child(instance)
	# The transforms, meshes, and shared materials now live in MultiMesh. Keep the
	# lightweight wrappers for gameplay metadata/counting, but discard the hidden
	# imported scene trees so they no longer consume thousands of render objects.
	for wrapper in reef_accents:
		if not is_instance_valid(wrapper):
			continue
		for model_root in wrapper.get_children():
			model_root.queue_free()
		wrapper.set_meta("multimesh_batched", true)
	_accent_multimesh_root.visible = _deep_habitat_visible


func _spawn_reef_companion(node_name: String, variant: int, height_offset: float) -> Node3D:
	var anchor := reef_clusters[_rng.randi_range(0, reef_clusters.size() - 1)]
	var wrapper := Node3D.new()
	wrapper.name = node_name
	wrapper.set_meta("variant", variant)
	wrapper.position = anchor.position + Vector3(
		_rng.randf_range(-3.5, 3.5),
		height_offset,
		_rng.randf_range(-3.5, 3.5)
	)
	wrapper.rotation.y = _rng.randf_range(0.0, TAU)
	add_child(wrapper)
	return wrapper


func _spawn_large_creatures() -> void:
	for index in LARGE_CREATURE_SCENES.size():
		var wrapper := Node3D.new()
		wrapper.name = ["Dolphin", "MantaRay", "Whale"][index]
		wrapper.set_meta("phase", TAU * float(index) / float(LARGE_CREATURE_SCENES.size()))
		wrapper.set_meta("patrol_radius", habitat_radius * (1.60 + float(index) * 0.60))
		wrapper.set_meta("patrol_speed", 0.13 - float(index) * 0.025)
		wrapper.set_meta("depth", -6.0 - float(index) * 2.2)
		add_child(wrapper)
		var model := LARGE_CREATURE_SCENES[index].instantiate() as Node3D
		model.name = "Model"
		wrapper.add_child(model)
		_fit_model_to_extent(model, LARGE_CREATURE_EXTENTS[index])
		model.rotation.y = PI * 0.5
		_play_first_looping_animation(model)
		large_creatures.append(wrapper)
	_patrol_large_creatures()


func _animate_seahorses() -> void:
	for seahorse in seahorses:
		var base_y: float = seahorse.get_meta("base_y", seahorse.position.y)
		var phase: float = seahorse.get_meta("phase", 0.0)
		seahorse.position.y = base_y + sin(_elapsed * 1.1 + phase) * 0.12
		seahorse.rotation.y += 0.0015


func _patrol_large_creatures() -> void:
	for creature in large_creatures:
		var phase: float = creature.get_meta("phase", 0.0)
		var speed: float = creature.get_meta("patrol_speed", 0.1)
		var angle := phase + _elapsed * speed
		var radius: float = creature.get_meta("patrol_radius", habitat_radius)
		var depth: float = creature.get_meta("depth", -7.0)
		creature.position = Vector3(cos(angle) * radius, depth + sin(angle * 1.7) * 0.8, sin(angle) * radius)
		creature.rotation.y = -angle + PI * 0.5


func _play_first_looping_animation(node: Node) -> void:
	var animation_player := _find_animation_player(node)
	if not animation_player:
		push_error("Quaternius sea creature is missing its AnimationPlayer")
		return
	var animation_names := animation_player.get_animation_list()
	var animation_name: StringName = &"Swim" if animation_player.has_animation(&"Swim") else animation_names[0]
	var animation := animation_player.get_animation(animation_name)
	animation.loop_mode = Animation.LOOP_LINEAR
	animation_player.play(animation_name)


func _fit_model_to_extent(model: Node3D, desired_extent: float) -> void:
	var bounds := _calculate_model_bounds(model)
	var current_extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if current_extent > 0.0001:
		var scale_factor := desired_extent / current_extent
		model.scale = Vector3.ONE * scale_factor
		model.position = -bounds.get_center() * scale_factor


func _fit_grounded_model_to_extent(model: Node3D, desired_extent: float) -> void:
	var bounds := _calculate_model_bounds(model)
	var current_extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if current_extent > 0.0001:
		var scale_factor := desired_extent / current_extent
		model.scale = Vector3.ONE * scale_factor
		model.position = Vector3(
			-bounds.get_center().x * scale_factor,
			-bounds.position.y * scale_factor,
			-bounds.get_center().z * scale_factor
		)


func _pack_reef_showcase(model: Node3D, cluster_index: int) -> float:
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(model, model, meshes)
	if meshes.size() <= 1:
		return 0.0
	var maximum_radius := 0.0
	for index in meshes.size():
		var mesh := meshes[index]
		var angle := TAU * float(index) / float(meshes.size()) + float(cluster_index) * 0.43
		var radius := 0.55 + 0.28 * float(index % 3)
		mesh.position.x = cos(angle) * radius
		mesh.position.z = sin(angle) * radius
		mesh.position.y = -mesh.get_aabb().position.y
		mesh.rotation.y = angle + PI * 0.5
		maximum_radius = maxf(maximum_radius, radius)
	return maximum_radius * 2.0


func _create_seabed_patch(index: int) -> MeshInstance3D:
	var patch := MeshInstance3D.new()
	patch.name = "SeabedPatch"
	var patch_mesh := PlaneMesh.new()
	patch_mesh.size = Vector2(11.0 + float(index % 3), 8.5 + float(index % 2))
	patch.mesh = patch_mesh
	patch.position.y = 0.035
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float distance_from_center = length(centered);
	float edge_fade = 1.0 - smoothstep(0.48, 1.0, distance_from_center);
	ALBEDO = vec3(0.48, 0.40, 0.24);
	ROUGHNESS = 1.0;
	ALPHA = edge_fade * 0.72;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	patch.material_override = material
	return patch


func _collect_mesh_instances(root_model: Node3D, node: Node, meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node != root_model:
		meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(root_model, child, meshes)


func _ground_reef_dressing() -> void:
	if _terrain_generator == null:
		return
	for cluster in reef_clusters:
		cluster.position.y = _local_seabed_height(cluster.position)
	for anemone in anemones:
		anemone.position.y = _local_seabed_height(anemone.position)
	for accent in reef_accents:
		accent.position.y = _local_seabed_height(accent.position)
	for seahorse in seahorses:
		seahorse.position.y = _local_seabed_height(seahorse.position) + 0.7
		seahorse.set_meta("base_y", seahorse.position.y)
	for wrapper in reef_clusters + anemones + seahorses + reef_accents:
		_fit_dressing_inside_water_column(wrapper, -0.7)
	for seahorse in seahorses:
		seahorse.set_meta("base_y", seahorse.position.y)


func _fit_dressing_inside_water_column(wrapper: Node3D, surface_limit: float) -> void:
	var model := wrapper.get_node_or_null("Model") as Node3D
	if model == null:
		return
	var highest := _highest_visible_geometry_y(model)
	if highest <= surface_limit:
		return
	var base_y := wrapper.global_position.y
	var visible_height := maxf(highest - base_y, 0.001)
	var available_height := maxf(surface_limit - base_y, 0.08)
	var scale_ratio := clampf(available_height / visible_height, 0.05, 1.0)
	model.scale *= scale_ratio
	model.position *= scale_ratio


func _highest_visible_geometry_y(root_node: Node) -> float:
	var highest := -INF
	var meshes := root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.push_front(root_node)
	for mesh_node in meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null or not mesh_instance.visible:
			continue
		var bounds := mesh_instance.get_aabb()
		for x in [0.0, 1.0]:
			for y in [0.0, 1.0]:
				for z in [0.0, 1.0]:
					var corner := bounds.position + bounds.size * Vector3(x, y, z)
					highest = maxf(highest, (mesh_instance.global_transform * corner).y)
	return highest


func _local_seabed_height(local_position: Vector3) -> float:
	var world_position := global_transform * local_position
	var island_relative := world_position - _island_origin_global
	return Grounding.mesh_height(_terrain_generator, island_relative.x, island_relative.z) - global_position.y


func _calculate_model_bounds(model: Node3D) -> AABB:
	var points: Array[Vector3] = []
	_collect_mesh_bounds(model, model, points)
	if points.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds


func _collect_mesh_bounds(root_model: Node3D, node: Node, points: Array[Vector3]) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var relative := root_model.global_transform.affine_inverse() * mesh_instance.global_transform
		var bounds := mesh_instance.get_aabb()
		for x in [0.0, 1.0]:
			for y in [0.0, 1.0]:
				for z in [0.0, 1.0]:
					points.append(relative * (bounds.position + bounds.size * Vector3(x, y, z)))
	for child in node.get_children():
		_collect_mesh_bounds(root_model, child, points)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null
