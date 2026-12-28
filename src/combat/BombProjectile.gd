class_name BombProjectile
extends RigidBody3D

## Thrown powder bomb. Damages nearby enemies/ships; raises heat if witnessed ashore.

const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const BOMB_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bomb_01.tscn")
const EXPLODE_TIME := 1.35
const BLAST_RADIUS := 4.5
const BLAST_DAMAGE := 45

var shooter: Node
var fuse: float = EXPLODE_TIME
var exploded: bool = false
var _fuse_sparks: GPUParticles3D


func _ready() -> void:
	gravity_scale = 1.2
	contact_monitor = true
	max_contacts_reported = 4
	var bomb := BOMB_SCENE.instantiate() as Node3D
	bomb.get_node("MeshCollider").free()
	bomb.scale = Vector3.ONE * 2.2
	bomb.position = Vector3.DOWN * 0.18
	add_child(bomb)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.18
	shape.shape = ball
	add_child(shape)
	_fuse_sparks = _make_particles(Color(1.0, 0.42, 0.05, 0.95), 18, 0.24, 1.8, 0.045)
	_fuse_sparks.name = "FuseSparks"
	_fuse_sparks.position = Vector3(0.0, 0.22, 0.0)
	_fuse_sparks.emitting = true
	var trail := TRAIL_RIBBON.build(0.22, 0.35, Color(0.72, 0.72, 0.7, 0.55))
	trail.name = "FlightTrail"
	add_child(trail)


func _physics_process(delta: float) -> void:
	if exploded:
		return
	fuse -= delta
	if fuse <= 0.0:
		_explode()


func _explode() -> void:
	if exploded:
		return
	exploded = true
	set_physics_process(false)
	freeze = true
	visible = false
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	var origin := global_position
	# Damage bodies in radius via scene tree scan (reliable without physics layers).
	var root := get_tree().current_scene
	if root:
		_damage_tree(root, origin)
	# Witnessed use near ports adds heat.
	if GameState.campaign_state:
		var near_port := origin.length() > 0.0 # always check heat via ledger if heat stars high
		var Heat = load("res://src/sandbox/HeatLedger.gd")
		if Heat and GameState.campaign_state.navy_heat >= 10:
			Heat.add_heat_with_crime(8, &"bomb", "Used a powder bomb within Crown waters")
	var explosion_root := Node3D.new()
	explosion_root.name = "BombExplosion"
	get_parent().add_child(explosion_root)
	explosion_root.global_position = origin
	var flash := OmniLight3D.new()
	flash.light_energy = 6.0
	flash.omni_range = 8.0
	flash.light_color = Color(1.0, 0.55, 0.2)
	explosion_root.add_child(flash)
	flash.position = Vector3.ZERO
	var tween := flash.create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.35)
	var fireball := _make_particles(Color(1.0, 0.24, 0.025, 0.95), 110, 0.72, 6.5, 0.24, explosion_root)
	fireball.name = "Fireball"
	fireball.one_shot = true
	fireball.explosiveness = 0.92
	fireball.emitting = true
	var smoke := _make_particles(Color(0.11, 0.09, 0.08, 0.72), 86, 2.2, 3.0, 0.42, explosion_root)
	smoke.name = "SmokePlume"
	smoke.one_shot = true
	smoke.explosiveness = 0.58
	smoke.emitting = true
	var debris := _make_particles(Color(0.2, 0.11, 0.04, 1.0), 56, 1.25, 8.5, 0.075, explosion_root)
	debris.name = "Debris"
	debris.one_shot = true
	debris.explosiveness = 0.96
	debris.emitting = true
	var blast_ring := MeshInstance3D.new()
	blast_ring.name = "blast_ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.85
	ring_mesh.outer_radius = 1.0
	blast_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.58, 0.16, 0.78)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.22, 0.02)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blast_ring.material_override = ring_mat
	explosion_root.add_child(blast_ring)
	var ring_tween := blast_ring.create_tween().set_parallel(true)
	ring_tween.tween_property(blast_ring, "scale", Vector3.ONE * 6.2, 0.42)
	ring_tween.tween_property(ring_mat, "albedo_color:a", 0.0, 0.42)
	PolishAudio.play_explosion(origin, 1.0)
	FeelPass.pulse_explosion(1.0)
	get_tree().create_timer(2.6).timeout.connect(explosion_root.queue_free)
	queue_free()


func _make_particles(color: Color, amount: int, lifetime: float, speed: float, size: float, target_parent: Node = null) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.72
	particles.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 22, 24))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 180.0
	process.initial_velocity_min = speed * 0.45
	process.initial_velocity_max = speed
	process.gravity = Vector3(0.0, -5.0, 0.0)
	process.scale_min = size * 0.35
	process.scale_max = size
	process.color = color
	particles.process_material = process
	var draw := SphereMesh.new()
	draw.radius = size
	draw.height = size * 1.5
	particles.draw_pass_1 = draw
	var parent_node := target_parent if is_instance_valid(target_parent) else self
	parent_node.add_child(particles)
	return particles


func _damage_tree(node: Node, origin: Vector3) -> void:
	if node is Node3D:
		var n3 := node as Node3D
		if n3.global_position.distance_to(origin) <= BLAST_RADIUS:
			if node != shooter and node.has_method("take_damage"):
				node.take_damage(BLAST_DAMAGE, shooter if is_instance_valid(shooter) else null)
	for child in node.get_children():
		_damage_tree(child, origin)
