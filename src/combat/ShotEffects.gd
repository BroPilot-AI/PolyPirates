extends RefCounted
## Gun smoke and splashes: one-shot puffs that free themselves.

const MUZZLE_FLASH := preload("res://src/combat/MuzzleFlash.tscn")
const GROUP := &"shot_effects"
## Keeps a fleet action from piling up particles and flash lights, and far-off
## fights from using up the player's share.
const MAX_LIVE := 32
const MAX_DISTANCE := 250.0
const FLASH_SIZE := 3.5
## Size of a pistol's or musket's smoke and flash next to a cannon's.
const SMALL_ARMS := 0.35


## Render only the smoke and flash in a separate world during scene startup.
## This gives the driver time to compile the effects before the first volley.
static func prepare(parent: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var preview := SubViewport.new()
	preview.size = Vector2i(32, 32)
	preview.own_world_3d = true
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(preview)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 5)
	preview.add_child(camera)
	camera.make_current()
	muzzle(preview, Vector3.ZERO, Vector3.RIGHT)
	for frame in 4:
		await RenderingServer.frame_post_draw
	if is_instance_valid(preview):
		preview.queue_free()


static func muzzle(parent: Node, at: Vector3, direction: Vector3, size: float = 1.0) -> void:
	var smoke := _puff(parent, at, direction, Color(0.78, 0.76, 0.72, 0.55), 14, 1.4)
	if smoke == null:
		return
	smoke.spread = 24.0
	smoke.scale_min = 1.2 * size
	smoke.scale_max = 3.0 * size
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 6.0
	smoke.damping_min = 3.0
	smoke.damping_max = 4.0
	smoke.gravity = Vector3(0.0, 0.5, 0.0)
	var flash := MUZZLE_FLASH.instantiate() as MuzzleFlash
	flash.size = FLASH_SIZE * size
	parent.add_child(flash)
	flash.look_at_from_position(at, at + direction, Vector3.UP)


static func splash(parent: Node, at: Vector3) -> void:
	var spray := _puff(parent, Vector3(at.x, 0.0, at.z), Vector3.UP, Color(0.88, 0.95, 1.0, 0.6), 70, 1.1)
	if spray == null:
		return
	spray.spread = 14.0
	spray.scale_min = 0.2
	spray.scale_max = 0.9
	spray.initial_velocity_min = 1.0
	spray.initial_velocity_max = 8.5


static func sparks(parent: Node, at: Vector3, direction: Vector3) -> void:
	var burst := _puff(parent, at, direction, Color(1.0, 0.8, 0.35), 18, 0.3)
	if burst == null:
		return
	burst.spread = 70.0
	burst.scale_min = 0.06
	burst.scale_max = 0.14
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 5.0


## Returns the puff's motion for the caller to shape, or null when too far away or
## at the cap.
static func _puff(parent: Node, at: Vector3, direction: Vector3, color: Color, amount: int, lifetime: float) -> ParticleProcessMaterial:
	var camera := parent.get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(at) > MAX_DISTANCE:
		return null
	if parent.get_tree().get_nodes_in_group(GROUP).size() >= MAX_LIVE:
		return null
	var particles := GPUParticles3D.new()
	particles.add_to_group(GROUP)
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = lifetime
	particles.explosiveness = 0.92
	particles.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 12, 16))
	var process := ParticleProcessMaterial.new()
	process.direction = direction
	process.scale_min = 0.5
	process.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	var draw := SphereMesh.new()
	draw.radius = 0.22
	draw.height = 0.44
	draw.radial_segments = 8
	draw.rings = 4
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	draw.material = material
	particles.draw_pass_1 = draw
	parent.add_child(particles)
	particles.global_position = at
	parent.get_tree().create_timer(lifetime + 0.2).timeout.connect(particles.queue_free)
	return process
