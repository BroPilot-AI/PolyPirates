class_name CombatPirate
extends CharacterBody3D

signal defeated(enemy: CombatPirate)

const PISTOL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Pistol_02.tscn")
const WeaponGrip := preload("res://src/combat/WeaponGrip.gd")
const ReloadMotion := preload("res://src/combat/ReloadMotion.gd")
const SHOT_EFFECTS := preload("res://src/combat/ShotEffects.gd")
const PISTOL_PROJECTILE_SCENE := preload("res://src/combat/PistolProjectile.tscn")
const CHARACTER_MATERIAL := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Characters_Material_01_A_mat.tres")
const Ragdolls := preload("res://src/combat/RagdollService.gd")
## player_animated.glb baked these prop nodes with 100x-scaled meshes (cm→m
## unit bug in the Blender export chain) — they render as white untextured
## blobs. Hide them at load; cosmetics are re-attached elsewhere when needed.
const BROKEN_ATTACHMENT_PROPS: Array[String] = ["SM_Item_Bag_Attachment_01", "SM_Item_Potion_Attachment_01"]

@export var max_hp: int = 100
@export var move_speed: float = 2.2
@export var preferred_range: float = 7.0
@export var shot_cooldown: float = 1.8
@export var combat_enabled: bool = true

@onready var health: HealthComponent = $HealthComponent
@onready var model: Node3D = $Model

var animation_player: AnimationPlayer
var right_pistol: Node3D
var left_pistol: Node3D
var is_defeated: bool = false
var _shot_timer: float = 0.8
var _stun_timer: float = 0.0
var shots_fired: int = 0
var _loader: ReloadMotion
var _is_empty := false
var last_shot_origin := Vector3.ZERO
var last_shot_direction := Vector3.ZERO
var last_projectile_hit_name: String = ""
var last_projectile_hit_position := Vector3.ZERO
var last_projectile_position := Vector3.ZERO
var _last_attacker: Node
var _last_impact_strength: float = 4.0


func _ready() -> void:
	add_to_group("enemies")
	if not has_meta("contract_target"):
		set_meta("contract_target", &"outlaw")
	health.max_hp = max_hp
	health.current_hp = max_hp
	health.died.connect(_on_died)
	animation_player = _find_animation_player(model)
	if animation_player:
		for loop_name in [&"dual_pistol_idle", &"run", &"walk", &"pistol_idle"]:
			if animation_player.has_animation(loop_name):
				animation_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		AnimationRootMotion.pin_horizontal_root_on_player(
			animation_player,
			[&"dual_pistol_idle", &"run", &"walk", &"pistol_idle", &"pistol_run_forward", &"pistol_walk_forward",
				&"pistol_hit", &"pistol_fire", &"pistol_death"]
		)
	_apply_character_material(model)
	_hide_broken_attachment_props(model)
	_attach_pistols()
	_play("dual_pistol_idle", 0.0)


func _hide_broken_attachment_props(node: Node) -> void:
	if node is MeshInstance3D and String(node.name) in BROKEN_ATTACHMENT_PROPS:
		node.visible = false
	for child in node.get_children():
		_hide_broken_attachment_props(child)


func apply_stun(seconds: float, _attacker: Node = null) -> void:
	if is_defeated:
		return
	_stun_timer = maxf(_stun_timer, seconds)
	velocity.x = 0.0
	velocity.z = 0.0
	flash_hit()
	_play("pistol_hit", 0.05)


func is_stunned() -> bool:
	return _stun_timer > 0.0


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if _loader:
		_loader.free = _stun_timer <= 0.0
		_loader.striding = not Vector2(velocity.x, velocity.z).is_zero_approx()
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 8.0)
		move_and_slide()
		return
	var target := GameState.player_ref as Player
	if not combat_enabled or not is_instance_valid(target):
		_play("dual_pistol_idle", 0.2)
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 5.0)
		move_and_slide()
		return
	var flat_target := Vector3(target.global_position.x, global_position.y, target.global_position.z)
	var to_target := flat_target - global_position
	to_target.y = 0.0
	if is_inside_tree() and to_target.length_squared() > 0.01:
		# Yaw only — look_at can introduce pitch and fight the Mixamo Model PI offset.
		rotation.y = Basis.looking_at(to_target.normalized(), Vector3.UP).get_euler().y
	var distance := global_position.distance_to(target.global_position)
	if _is_empty and not CutlassPirate.is_mid_blow(animation_player):
		_is_empty = false
		_loader.start(_shot_timer - CutlassPirate.AIM_TIME)
	if distance > preferred_range:
		_shot_timer = maxf(_shot_timer, CutlassPirate.AIM_TIME)
		var direction := to_target.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		_play_locomotion("run", 0.15, move_speed, 4.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 6.0)
		if animation_player:
			animation_player.speed_scale = 1.0
		_play("dual_pistol_idle" if _loader and _loader.is_loading() else "pistol_idle", 0.15)
		if not CutlassPirate.is_mid_blow(animation_player):
			WeaponGrip.sight(right_pistol, target.global_position + Vector3.UP)
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_fire_at(target)
			_shot_timer = shot_cooldown
	move_and_slide()


func take_damage(amount: int, attacker: Node) -> void:
	if is_defeated:
		return
	_last_attacker = attacker
	_last_impact_strength = clampf(float(amount) * 0.12, 3.0, 9.0)
	health.damage(amount)
	Events.enemy_damaged.emit(self, amount)
	flash_hit()
	if not health.is_dead() and _shot_timer >= CutlassPirate.AIM_TIME:
		_play("pistol_hit", 0.05)


func flash_hit() -> void:
	if not is_instance_valid(model):
		return
	model.scale = Vector3.ONE
	var base_scale := model.scale
	model.scale = base_scale * 1.07
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.25, 0.12)
	light.light_energy = 2.2
	light.omni_range = 3.2
	light.position = Vector3(0.0, 1.2, 0.0)
	add_child(light)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(model, "scale", base_scale, 0.14)
	tween.tween_property(light, "light_energy", 0.0, 0.16)
	tween.chain().tween_callback(light.queue_free)


func _fire_at(target: Player) -> void:
	if animation_player and animation_player.has_animation("pistol_fire"):
		animation_player.play("pistol_fire", 0.08, 1.2)
	var projectile: Node = PISTOL_PROJECTILE_SCENE.instantiate()
	projectile.damage = 7
	# World (1) blocks shots; combatants (2) take them — mask 1 alone let raider
	# fire pass clean through the layer-2 player.
	projectile.collision_mask = 1 | 2
	get_tree().root.add_child(projectile)
	var origin := global_position + Vector3.UP * 1.45
	if is_instance_valid(right_pistol):
		origin = WeaponGrip.muzzle(right_pistol)
	projectile.global_position = origin
	var shot_direction := (target.global_position + Vector3.UP - origin).normalized()
	last_shot_origin = origin
	last_shot_direction = shot_direction
	shots_fired += 1
	_is_empty = _loader != null
	projectile.launch(shot_direction, self)
	Events.enemy_gun_fired.emit(origin, &"pistol")
	SHOT_EFFECTS.muzzle(get_tree().root, origin, shot_direction, SHOT_EFFECTS.SMALL_ARMS)


func _on_died() -> void:
	if is_defeated:
		return
	is_defeated = true
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	defeated.emit(self)
	Events.enemy_killed.emit(self, _last_attacker)
	var ragdoll_started := await Ragdolls.activate(self, model, _last_attacker, _last_impact_strength)
	if not ragdoll_started and animation_player and animation_player.has_animation("pistol_death"):
		animation_player.active = true
		animation_player.play("pistol_death", 0.1)
	await get_tree().create_timer(8.0 if ragdoll_started else 2.0).timeout
	queue_free()


func record_projectile_hit(body: Node, hit_position: Vector3) -> void:
	last_projectile_hit_name = body.name if is_instance_valid(body) else "MISS"
	last_projectile_hit_position = hit_position


func record_projectile_position(projectile_position: Vector3) -> void:
	last_projectile_position = projectile_position


func _play(animation_name: StringName, blend: float) -> void:
	if CutlassPirate.is_mid_blow(animation_player):
		return
	if animation_player and animation_player.has_animation(animation_name) and animation_player.current_animation != animation_name:
		animation_player.speed_scale = 1.0
		animation_player.play(animation_name, blend)


func _play_locomotion(animation_name: StringName, blend: float, planar_speed: float, reference_speed: float) -> void:
	if not animation_player or not animation_player.has_animation(animation_name):
		return
	var speed_scale := clampf(planar_speed / maxf(reference_speed, 0.1), 0.65, 1.8)
	if animation_player.current_animation != animation_name:
		animation_player.play(animation_name, blend)
	animation_player.speed_scale = speed_scale


func _attach_pistols() -> void:
	var skeleton := _find_skeleton(model)
	if not skeleton:
		return
	right_pistol = _attach_pistol(skeleton, "Hand_R", "RightPistol", false)
	left_pistol = _attach_pistol(skeleton, "Hand_L", "LeftPistol", true)
	_loader = ReloadMotion.attach(skeleton)


func _attach_pistol(skeleton: Skeleton3D, bone_name: StringName, node_name: String, off_hand: bool) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = node_name + "Attachment"
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	var pistol := PISTOL_SCENE.instantiate() as Node3D
	pistol.name = node_name
	WeaponGrip.align_firearm(pistol, off_hand)
	_remove_static_bodies(pistol)
	attachment.add_child(pistol)
	WeaponGrip.close_fist_on(skeleton, attachment, animation_player, bone_name)
	return pistol


func _remove_static_bodies(node: Node) -> void:
	for child in node.get_children():
		if child is StaticBody3D:
			child.free()
		else:
			_remove_static_bodies(child)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _apply_character_material(node: Node) -> void:
	if node is MeshInstance3D and not node.has_meta(SyntyRetarget.OWN_MATERIAL):
		(node as MeshInstance3D).material_override = CHARACTER_MATERIAL
	for child in node.get_children():
		_apply_character_material(child)
