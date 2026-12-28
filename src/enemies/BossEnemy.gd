class_name BossEnemy
extends CutlassPirate

signal boss_phase_changed(phase: int)

@export var phase_2_hp_threshold: float = 0.5
@export var phase_2_damage: int = 26
@export var phase_2_move_speed: float = 4.2
@export var bone_storm_damage: int = 12
@export var bone_storm_interval: float = 4.2

var current_phase: int = 1
var _bone_storm_timer: float = 3.0
var _phase_transitioning: bool = false
var _boss_label: Label3D
var _phase_light: OmniLight3D


func _ready() -> void:
	super()
	add_to_group("bosses")
	_build_boss_readability()
	_update_boss_label()


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	super(delta)
	_update_boss_label()
	if current_phase != 2 or _phase_transitioning:
		return
	_bone_storm_timer -= delta
	if _bone_storm_timer > 0.0:
		return
	var target := GameState.player_ref as Player
	if is_instance_valid(target) and global_position.distance_to(target.global_position) <= 7.0:
		_cast_bone_storm(target)
	_bone_storm_timer = bone_storm_interval


func take_damage(amount: int, attacker: Node) -> void:
	if is_defeated:
		return
	if _phase_transitioning:
		# Grave-fire reassembly shields the lord for the transition beat.
		return
	if current_phase == 1:
		# Phase 1 is never lethal: overkill floors at 1 HP so phase 2 always plays.
		amount = mini(amount, maxi(health.current_hp - 1, 0))
	super(amount, attacker)
	_update_boss_label()
	if not is_defeated and current_phase == 1:
		var hp_ratio := float(health.current_hp) / maxf(float(health.max_hp), 1.0)
		if hp_ratio <= phase_2_hp_threshold:
			enter_phase_2()


func enter_phase_2() -> void:
	if current_phase == 2 or is_defeated:
		return
	current_phase = 2
	_phase_transitioning = true
	attack_damage = phase_2_damage
	attack_cooldown = 0.86
	move_speed = phase_2_move_speed
	_bone_storm_timer = 1.4
	if is_instance_valid(_phase_light):
		_phase_light.light_color = Color(0.35, 0.72, 1.0)
		_phase_light.light_energy = 5.0
	FeelPass.request_shake(0.38, 0.65)
	Events.toast_requested.emit(
		"THE LORD REASSEMBLES",
		"Blue grave-fire binds the broken bones. Keep moving when the circle flashes.",
	)
	boss_phase_changed.emit(2)
	var base_scale := scale
	var tween := create_tween()
	tween.tween_property(self, "scale", base_scale * 1.14, 0.25).set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "scale", base_scale * 1.08, 0.18)
	await get_tree().create_timer(0.55).timeout
	_phase_transitioning = false


func _cast_bone_storm(target: Player) -> void:
	if not is_instance_valid(target) or is_defeated:
		return
	var marker := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 4.2
	mesh.bottom_radius = 4.2
	mesh.height = 0.06
	marker.mesh = mesh
	marker.material_override = _make_storm_material()
	var effect_root: Node = get_tree().current_scene
	if not is_instance_valid(effect_root):
		# Bare SceneTree scripts attach the
		# game below root without assigning current_scene.
		effect_root = get_tree().root
	effect_root.add_child(marker)
	var target_position := target.global_position
	marker.global_position = target_position + Vector3.UP * 0.06
	var tween := marker.create_tween()
	tween.set_parallel(true)
	tween.tween_property(marker, "scale", Vector3(1.2, 1.0, 1.2), 0.62)
	tween.tween_property(marker, "rotation:y", TAU, 0.62)
	await get_tree().create_timer(0.62).timeout
	if not is_defeated and is_instance_valid(target) and target.global_position.distance_to(target_position) <= 4.2:
		target.take_damage(bone_storm_damage, self)
		FeelPass.request_shake(0.3, 0.3)
	if is_instance_valid(marker):
		marker.queue_free()


func _build_boss_readability() -> void:
	_boss_label = Label3D.new()
	_boss_label.name = "BossHealth"
	_boss_label.position = Vector3(0.0, 2.8, 0.0)
	_boss_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_boss_label.font_size = 28
	_boss_label.outline_size = 8
	_boss_label.no_depth_test = true
	_boss_label.modulate = Color(0.74, 0.9, 1.0)
	add_child(_boss_label)
	_phase_light = OmniLight3D.new()
	_phase_light.name = "GraveFire"
	_phase_light.position = Vector3(0.0, 1.4, 0.0)
	_phase_light.light_color = Color(0.22, 0.48, 0.8)
	_phase_light.light_energy = 2.6
	_phase_light.omni_range = 5.0
	add_child(_phase_light)


func _update_boss_label() -> void:
	if not is_instance_valid(_boss_label) or not is_instance_valid(health):
		return
	_boss_label.text = "SKELETON LORD — PHASE %d\n%d / %d" % [
		current_phase,
		health.current_hp,
		health.max_hp,
	]


func _make_storm_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.18, 0.62, 1.0, 0.42)
	material.emission_enabled = true
	material.emission = Color(0.08, 0.34, 0.88)
	material.emission_energy_multiplier = 1.8
	return material
