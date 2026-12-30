class_name KrakenPart
extends StaticBody3D

signal damaged(part: KrakenPart, amount: int)
signal damage_blocked(part: KrakenPart)
signal defeated(part: KrakenPart)

const Blend := preload("res://src/world/VisualBlend.gd")
const HEAD_SCENE := preload("res://Assets/models/creatures/kraken_head.glb")
## Behind and beside the head, so the thick trunks never cover the face.
const CROWN_OFFSETS: Array[Vector3] = [
	Vector3(-8.6, -0.8, -2.5), Vector3(-3.4, -0.8, -7.8), Vector3(3.4, -0.8, -7.8), Vector3(8.6, -0.8, -2.5),
]

var part_id: StringName = &""
var part_type: StringName = &"leg"
var max_hp: int = 30
var current_hp: int = 30
var attack_damage: int = 8
var invulnerable: bool = false
var target_ship: Ship

var _rest_y: float = 0.0
var _bob_phase: float = 0.0
var _health_label: Label3D
var _base_scale: Vector3 = Vector3.ONE
var _defeated: bool = false


func configure(entry: Dictionary, tentacle_scene: PackedScene, ship: Ship) -> void:
	part_id = StringName(entry.get("id", &"kraken_part"))
	part_type = StringName(entry.get("part_type", &"leg"))
	max_hp = int(entry.get("max_hp", 30))
	current_hp = max_hp
	attack_damage = int(entry.get("attack_damage", 8))
	target_ship = ship
	name = String(part_id).to_pascal_case()
	collision_layer = 1
	collision_mask = 0
	_bob_phase = float(absi(String(part_id).hash()) % 628) * 0.01
	_build_collision()
	if part_type == &"head":
		_build_head(tentacle_scene)
	else:
		_build_limb(tentacle_scene, float(entry.get("visual_scale", 3.4)))
	_build_health_label()
	_base_scale = scale
	_rest_y = global_position.y
	_update_label()


func _physics_process(_delta: float) -> void:
	if _defeated:
		return
	var elapsed := Time.get_ticks_msec() * 0.001
	global_position.y = _rest_y + sin(elapsed * 1.4 + _bob_phase) * 0.32
	if part_type == &"head" and is_instance_valid(target_ship):
		var target := target_ship.global_position
		target.y = global_position.y
		look_at(target, Vector3.UP, true)


func take_damage(amount: int, _attacker: Node = null) -> bool:
	if amount <= 0 or _defeated:
		return false
	if invulnerable:
		damage_blocked.emit(self)
		_flash_label(Color(0.55, 0.78, 1.0))
		return false
	var before := current_hp
	current_hp = maxi(current_hp - amount, 0)
	var effective := before - current_hp
	if effective <= 0:
		return false
	_update_label()
	_flash_label(Color(1.0, 0.52, 0.28))
	PolishAudio.play_effect(&"slash", global_position, -6.0, 0.7)
	damaged.emit(self, effective)
	Events.enemy_damaged.emit(self, effective)
	if current_hp <= 0:
		_begin_defeat()
	return current_hp <= 0


func set_exposed() -> void:
	invulnerable = false
	_update_label()
	_flash_label(Color(1.0, 0.72, 0.24))


func telegraph_attack() -> void:
	if _defeated:
		return
	PolishAudio.play_effect(&"splash", global_position, 0.0, 0.6)
	_flash_label(Color(1.0, 0.2, 0.16))
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "scale", _base_scale * 1.1, 0.18)
	tween.tween_property(self, "scale", _base_scale, 0.22)


func get_status_text() -> String:
	if part_type == &"head" and invulnerable:
		return "HEAD — GUARDED"
	return "%s — %d/%d" % [String(part_type).to_upper(), current_hp, max_hp]


func _build_collision() -> void:
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	if part_type == &"head":
		shape.radius = 5.4
		shape.height = 11.0
		collider.position.y = 5.0
		for crown: Vector3 in [CROWN_OFFSETS.front(), CROWN_OFFSETS.back()]:
			var arm := CollisionShape3D.new()
			var arm_shape := CapsuleShape3D.new()
			arm_shape.radius = 2.0
			arm_shape.height = 12.0
			arm.shape = arm_shape
			arm.position = Vector3(crown.x, 5.0, crown.z)
			add_child(arm)
	else:
		shape.radius = 2.0 if part_type == &"leg" else 2.7
		shape.height = 12.0 if part_type == &"leg" else 15.0
		collider.position.y = 3.5
	collider.shape = shape
	add_child(collider)


func _build_limb(tentacle_scene: PackedScene, visual_scale: float) -> void:
	if tentacle_scene == null:
		return
	var visual := tentacle_scene.instantiate() as Node3D
	if visual == null:
		return
	add_child(visual)
	visual.scale = Vector3.ONE * visual_scale
	visual.rotation.x = deg_to_rad(-7.0 if part_type == &"leg" else -14.0)
	visual.rotation.y = _bob_phase
	Blend.harmonize_myth_silhouette(visual)
	_play_animation(visual)


func _build_head(tentacle_scene: PackedScene) -> void:
	var body := HEAD_SCENE.instantiate() as Node3D
	body.position.y = 1.5
	add_child(body)
	if tentacle_scene == null:
		return
	for index in CROWN_OFFSETS.size():
		var crown := tentacle_scene.instantiate() as Node3D
		if crown == null:
			continue
		add_child(crown)
		crown.position = CROWN_OFFSETS[index]
		crown.scale = Vector3.ONE * 2.3
		crown.rotation.y = float(index) * 1.35
		Blend.harmonize_myth_silhouette(crown)
		_play_animation(crown)


func _build_health_label() -> void:
	_health_label = Label3D.new()
	_health_label.name = "HealthLabel"
	_health_label.position.y = 12.5 if part_type == &"head" else 10.0
	_health_label.font_size = 34 if part_type == &"head" else 24
	_health_label.outline_size = 8
	_health_label.add_to_group(&"far_label")
	_health_label.modulate = Color(0.94, 0.9, 0.72)
	_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_health_label.no_depth_test = true
	add_child(_health_label)


func _update_label() -> void:
	if not is_instance_valid(_health_label):
		return
	var title := String(part_type).to_upper()
	if part_type == &"head" and invulnerable:
		_health_label.text = "KRAKEN HEAD\nGUARDED BY THE LIMBS"
	else:
		_health_label.text = "KRAKEN %s\n%d / %d" % [title, current_hp, max_hp]


func _flash_label(color: Color) -> void:
	if not is_instance_valid(_health_label):
		return
	_health_label.modulate = color
	var tween := create_tween()
	tween.tween_property(_health_label, "modulate", Color(0.94, 0.9, 0.72), 0.35)


func _begin_defeat() -> void:
	_defeated = true
	collision_layer = 0
	collision_mask = 0
	defeated.emit(self)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 12.0, 1.1)
	tween.tween_property(self, "scale", _base_scale * 0.45, 1.1)
	tween.set_parallel(false)
	tween.tween_callback(Callable(self, "queue_free"))


func _play_animation(node: Node) -> void:
	var player := _find_animation_player(node)
	if player == null:
		return
	for animation_name in player.get_animation_list():
		var lowered := String(animation_name).to_lower()
		if lowered.contains("idle") or lowered.contains("swim") or lowered.contains("loop"):
			player.play(animation_name)
			return
	if not player.get_animation_list().is_empty():
		player.play(player.get_animation_list()[0])


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
