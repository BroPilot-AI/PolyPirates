class_name UnderwaterMicroDetails
extends Node3D

const CAUSTICS_SHADER := preload("res://src/world/seabed_caustics.gdshader")
const BUBBLE_SHADER := preload("res://src/world/bubble_streams.gdshader")

@export_range(10.0, 160.0, 1.0) var effect_width: float = 70.0
@export_range(1.0, 20.0, 0.25) var seabed_depth: float = 5.0
@export_range(0.02, 1.0, 0.01) var caustic_scale: float = 0.18
@export_range(0.0, 3.0, 0.01) var caustic_speed: float = 0.32
@export_range(1.0, 12.0, 0.1) var caustic_sharpness: float = 5.5
@export_range(0.0, 8.0, 0.05) var caustic_brightness: float = 0.9


func _ready() -> void:
	_build_caustics_plane()
	_build_marine_snow()
	_build_bubble_streams()


func _build_caustics_plane() -> void:
	var plane := MeshInstance3D.new()
	plane.name = "CausticsPlane"
	var plane_mesh := PlaneMesh.new()
	plane_mesh.size = Vector2.ONE * effect_width
	plane.mesh = plane_mesh
	plane.position.y = -seabed_depth + 0.08
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var material := ShaderMaterial.new()
	material.shader = CAUSTICS_SHADER
	material.set_shader_parameter("noise_primary", _create_simplex_texture(1937, 0.027))
	material.set_shader_parameter("noise_secondary", _create_simplex_texture(7103, 0.041))
	material.set_shader_parameter("caustic_scale", caustic_scale)
	material.set_shader_parameter("caustic_speed", caustic_speed)
	material.set_shader_parameter("caustic_sharpness", caustic_sharpness)
	material.set_shader_parameter("brightness_intensity", caustic_brightness)
	plane.material_override = material
	add_child(plane)


func _build_marine_snow() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "MarineSnow"
	particles.amount = 560
	particles.lifetime = 22.0
	particles.randomness = 0.82
	particles.preprocess = 2.0
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-effect_width * 0.5, -seabed_depth, -effect_width * 0.5), Vector3(effect_width, seabed_depth * 1.8, effect_width))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(effect_width * 0.46, seabed_depth * 0.72, effect_width * 0.46)
	process.direction = Vector3.DOWN
	process.spread = 28.0
	process.initial_velocity_min = 0.025
	process.initial_velocity_max = 0.10
	process.gravity = Vector3(0.0, -0.018, 0.0)
	process.scale_min = 0.55
	process.scale_max = 1.35
	process.turbulence_enabled = true
	process.turbulence_noise_scale = 3.5
	process.turbulence_noise_strength = 0.38
	process.turbulence_noise_speed = Vector3(0.035, 0.008, -0.024)
	process.turbulence_noise_speed_random = 0.32
	process.turbulence_influence_min = 0.035
	process.turbulence_influence_max = 0.12
	particles.process_material = process
	particles.draw_pass_1 = _create_snow_mesh()
	add_child(particles)


func _build_bubble_streams() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "BubbleStreams"
	particles.position.y = -seabed_depth + 0.18
	particles.amount = 84
	particles.lifetime = maxf(4.5, seabed_depth / 1.35)
	particles.randomness = 0.68
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-effect_width * 0.3, -0.5, -effect_width * 0.3), Vector3(effect_width * 0.6, seabed_depth + 2.0, effect_width * 0.6))

	var process := ShaderMaterial.new()
	process.shader = BUBBLE_SHADER
	process.set_shader_parameter("emitter_extents", Vector3(effect_width * 0.27, 0.22, effect_width * 0.27))
	process.set_shader_parameter("rise_speed", 1.75)
	process.set_shader_parameter("wave_amplitude", 0.18)
	process.set_shader_parameter("wave_frequency", 2.2)
	process.set_shader_parameter("grow_factor", 1.5)
	process.set_shader_parameter("stream_count", 6.0)
	particles.process_material = process
	particles.draw_pass_1 = _create_bubble_mesh()
	add_child(particles)


func _create_simplex_texture(seed_value: int, frequency: float) -> NoiseTexture2D:
	var simplex := FastNoiseLite.new()
	simplex.noise_type = FastNoiseLite.TYPE_SIMPLEX
	simplex.seed = seed_value
	simplex.frequency = frequency
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.normalize = true
	texture.noise = simplex
	return texture


func _create_snow_mesh() -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.038, 0.038)
	mesh.orientation = PlaneMesh.FACE_Z
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(0.78, 0.9, 0.78, 0.5)
	mesh.material = material
	return mesh


func _create_bubble_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.085
	mesh.height = 0.17
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.62, 0.9, 1.0, 0.36)
	material.roughness = 0.12
	material.metallic_specular = 0.85
	mesh.material = material
	return mesh
