class_name ShipDamagePresentation
extends Node3D

## Progressive rig destruction and deck-fire simulation for every Ship subclass.
## Uses procedural geometry/particles so player, traffic, prize, and mission hulls
## share identical readable damage language without per-prefab authoring.

const Rules := preload("res://src/ship/ShipDamageRules.gd")
## Seconds between two bites of the fire.
const FIRE_INTERVAL := 2.5
const MIN_HARMFUL_FIRE := 0.35

var ship: Node
var damage_stage: int = 0
var fire_intensity: float = 0.0
var _target_fire: float = 0.0
var _fire_tick: float = FIRE_INTERVAL
var _fire_emitters: Array[GPUParticles3D] = []
var _smoke: GPUParticles3D
var _broken_spar: MeshInstance3D
var _torn_canvas: Array[MeshInstance3D] = []


func setup(owner_ship: Node) -> void:
	ship = owner_ship
	name = "DamagePresentation"
	_build_visuals()
	update_from_hull()


func _process(delta: float) -> void:
	if not is_instance_valid(ship):
		return
	fire_intensity = move_toward(fire_intensity, _target_fire, delta * (0.32 if _target_fire > fire_intensity else 0.55))
	_update_particle_strength()
	if fire_intensity < MIN_HARMFUL_FIRE or ship.stats.is_sinking():
		_fire_tick = FIRE_INTERVAL
		return
	_fire_tick -= delta
	if _fire_tick <= 0.0:
		_fire_tick = FIRE_INTERVAL
		var fire_damage := Rules.fire_damage_per_tick(fire_intensity)
		if fire_damage > 0:
			ship.stats.take_damage(fire_damage, self)
			_target_fire = clampf(_target_fire + 0.035, 0.0, 1.0)
			update_from_hull()


func update_from_hull() -> void:
	if not is_instance_valid(ship) or not is_instance_valid(ship.stats):
		return
	var previous := damage_stage
	damage_stage = Rules.damage_stage(ship.stats.current_hp, ship.stats.max_hp)
	position.y = ship.get_deck_y_offset()
	_target_fire = maxf(_target_fire, Rules.fire_target(ship.stats.current_hp, ship.stats.max_hp, ship.breach_count))
	if damage_stage < 2:
		_target_fire = 0.0
	elif fire_intensity <= 0.0:
		# The first lick of flame appears on the damage frame; _process then grows it
		# toward the sustained intensity instead of making the hit look inert.
		fire_intensity = minf(_target_fire, 0.18)
	_apply_stage_visuals()
	_update_particle_strength()
	if damage_stage > previous and damage_stage >= 2 and PolishAudio:
		PolishAudio.play_rig_break(ship.global_position, damage_stage)


func douse(amount: float) -> void:
	var reduction := clampf(amount / 65.0, 0.0, 0.85)
	_target_fire = maxf(_target_fire - reduction, 0.0)
	fire_intensity = maxf(fire_intensity - reduction * 0.65, 0.0)
	_update_particle_strength()


func put_out() -> void:
	_target_fire = 0.0
	fire_intensity = 0.0
	_fire_tick = FIRE_INTERVAL
	_update_particle_strength()


func repair_all() -> void:
	damage_stage = 0
	_target_fire = 0.0
	fire_intensity = 0.0
	_fire_tick = FIRE_INTERVAL
	_apply_stage_visuals()
	_update_particle_strength()


## How long the hull lasts if nobody fights the fire.
func get_seconds_to_burn() -> float:
	var size := maxf(fire_intensity, _target_fire)
	var bite: int = Rules.fire_damage_per_tick(size) - ship.stats.armor
	if size < MIN_HARMFUL_FIRE or bite <= 0:
		return INF
	return ceilf(float(ship.stats.current_hp) / bite) * FIRE_INTERVAL


## What the fire grows or dies down to.
func get_fire_size() -> float:
	return _target_fire


## After a load. A stage below zero goes by the hull.
func restore(stage: int, fire: float) -> void:
	damage_stage = clampi(stage, 0, 3) if stage >= 0 else Rules.damage_stage(ship.stats.current_hp, ship.stats.max_hp)
	_target_fire = clampf(fire, 0.0, 1.0)
	fire_intensity = _target_fire
	_fire_tick = FIRE_INTERVAL
	_apply_stage_visuals()
	_update_particle_strength()


func get_rig_efficiency() -> float:
	return Rules.rig_efficiency(damage_stage)


func _build_visuals() -> void:
	_broken_spar = MeshInstance3D.new()
	_broken_spar.name = "BrokenMastSpar"
	var spar := CylinderMesh.new()
	spar.top_radius = 0.09
	spar.bottom_radius = 0.15
	spar.height = 6.4
	_broken_spar.mesh = spar
	_broken_spar.position = Vector3(0.35, 2.3, 0.2)
	_broken_spar.rotation_degrees = Vector3(0.0, 0.0, 62.0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.09, 0.035)
	wood.roughness = 0.92
	_broken_spar.material_override = wood
	add_child(_broken_spar)
	for index in 3:
		var shred := MeshInstance3D.new()
		shred.name = "TornSail_%d" % index
		var canvas := PlaneMesh.new()
		canvas.size = Vector2(1.9 - float(index) * 0.3, 1.2 + float(index) * 0.25)
		shred.mesh = canvas
		shred.position = Vector3(-0.8 + float(index) * 0.75, 3.3 - float(index) * 0.7, -0.15)
		shred.rotation_degrees = Vector3(0.0, 90.0, -12.0 - float(index) * 13.0)
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(0.32, 0.29, 0.23, 0.88)
		cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.roughness = 1.0
		shred.material_override = cloth
		add_child(shred)
		_torn_canvas.append(shred)
	_smoke = _make_particles("DamageSmoke", Color(0.12, 0.11, 0.1, 0.62), 70, 3.2, Vector3(0.0, 1.7, 0.0), 0.42)
	_smoke.position = Vector3(0.0, 0.2, -0.4)
	for index in 3:
		var fire := _make_particles("DeckFire_%d" % index, Color(1.0, 0.3 + float(index) * 0.08, 0.03, 0.88), 44, 0.75, Vector3(0.0, 2.8, 0.0), 0.24)
		fire.position = [Vector3(-0.8, 0.2, -1.4), Vector3(0.85, 0.0, 0.2), Vector3(-0.2, 0.2, 1.7)][index]
		_fire_emitters.append(fire)


func _make_particles(node_name: String, color: Color, amount: int, lifetime: float, velocity: Vector3, size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.62
	particles.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 18, 16))
	var process := ParticleProcessMaterial.new()
	process.direction = velocity.normalized()
	process.spread = 34.0
	process.initial_velocity_min = velocity.length() * 0.55
	process.initial_velocity_max = velocity.length() * 1.25
	process.gravity = Vector3(0.0, 0.8, 0.0)
	process.scale_min = size * 0.45
	process.scale_max = size
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	var draw := SphereMesh.new()
	draw.radius = 1.0
	draw.height = 1.5
	draw.radial_segments = 8
	draw.rings = 4
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw.material = material
	particles.draw_pass_1 = draw
	particles.emitting = false
	add_child(particles)
	return particles


func _apply_stage_visuals() -> void:
	if not is_instance_valid(_broken_spar):
		return
	_broken_spar.visible = damage_stage >= 3
	for index in _torn_canvas.size():
		_torn_canvas[index].visible = damage_stage >= 2 and index <= damage_stage - 1
	if is_instance_valid(_smoke):
		_smoke.emitting = damage_stage >= 1
		_smoke.amount_ratio = [0.0, 0.25, 0.58, 1.0][damage_stage]


func _update_particle_strength() -> void:
	for index in _fire_emitters.size():
		var emitter := _fire_emitters[index]
		var threshold := 0.12 + float(index) * 0.24
		emitter.emitting = fire_intensity > threshold
		emitter.amount_ratio = clampf((fire_intensity - threshold) * 1.65, 0.0, 1.0)
