class_name CutlassPirate
extends CharacterBody3D

signal defeated(enemy: CutlassPirate)

const CUTLASS_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Cutlass_01.tscn")
const SHOT_EFFECTS := preload("res://src/combat/ShotEffects.gd")
const PROJECTILE_SCENE := preload("res://src/combat/PistolProjectile.tscn")
const CHARACTER_MATERIAL := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Characters_Material_01_A_mat.tres")
const Ragdolls := preload("res://src/combat/RagdollService.gd")
const Loadout := preload("res://src/story/GarrisonLoadout.gd")
const WeaponGrip := preload("res://src/combat/WeaponGrip.gd")
const ReloadMotion := preload("res://src/combat/ReloadMotion.gd")
const RIFLEMAN_CLIPS := {&"idle": &"rifle_idle", &"pistol_idle": &"rifle_aim", &"walk": &"rifle_run_forward",
		&"run": &"rifle_run_forward", &"sword_run": &"rifle_run_forward", &"pistol_fire": &"rifle_fire"}
## player_animated.glb baked these prop nodes with 100x-scaled meshes (cm→m
## unit bug in the Blender export chain) — they render as white untextured
## blobs. Hide them at load; cosmetics are re-attached elsewhere when needed.
const BROKEN_ATTACHMENT_PROPS: Array[String] = ["SM_Item_Bag_Attachment_01", "SM_Item_Potion_Attachment_01"]

## Seconds that a shot or a flinch is shown before he stands to anything else.
const BLOWS := {&"pistol_fire": 0.45, &"rifle_fire": 0.3, &"pistol_hit": 0.35}
const FLINCH := &"pistol_hit"
## Seconds of taking aim before a shot. Whoever is this close to shooting does not flinch.
const AIM_TIME := 0.45
## How far from its post a guard will go after the player.
const POST_RANGE := 40.0
const LOCKED_SHARE := 0.05
const LOCKED_FRAMES := 6
const UNLOCK_LIFT := 0.06
## Owners whose men keep the law: cutting down one who meant no harm is a crime.
const LAWFUL_OWNERS: Array[StringName] = [&"navy", &"french", &"merchants", &"islanders"]
const PATROL_KILL_HEAT := 8
const PATROL_KILL_REPUTATION := -8
## Everyone who fights at the captain's side.
const CREW_GROUP := &"captains_crew"

@export var max_hp: int = 85
@export var move_speed: float = 3.0
@export var attack_range: float = 1.9
@export var attack_damage: int = 12
@export var attack_cooldown: float = 1.25
@export var attack_hit_delay: float = 0.32
@export var combat_enabled: bool = true

@onready var health: HealthComponent = $HealthComponent
@onready var model: Node3D = $Model

var animation_player: AnimationPlayer
var cutlass: Node3D
var garrison_owner: StringName = &"pirates"
var equipped_weapon_path: String = ""
var is_defeated: bool = false
var _attack_timer: float = 0.5
var _attack_in_progress: bool = false
var _attack_id := 0
## The HUD reads the same physics clock that resolves this swing.
var _windup: SceneTreeTimer
var _victim: Node3D
var _strike_axis := Vector3.ZERO
const WARNING_GROUP := &"incoming_blades"
const SWING_DOT := 0.35
var _innocent_victim := false
var _attack_alternator: bool = false
var _stun_timer: float = 0.0
var _locked_frames: int = 0
var _was_lifted: bool = false
var _last_attacker: Node
var _last_impact_strength: float = 4.0
var _weapon_attachment: BoneAttachment3D
## 0 = pure melee. Navy loadouts set this for musket fire at range.
var shoot_range: float = 0.0
var preferred_range: float = 0.0
var shot_damage: int = 0
var shot_cooldown: float = 2.2
var _shot_timer: float = 0.9
var shots_fired: int = 0
var _loader: ReloadMotion
var _is_empty := false
## Once the player draws blood, crowns drop the polite-challenge rules.
var _aggro_forced: bool = false
var _challenge_barked: bool = false
## INF means no post: the enemy chases from anywhere.
var _post := Vector3.INF
## Shared so three estate guards don't triple-toast the same approach.
static var _last_challenge_msec: int = -99999


func _ready() -> void:
	add_to_group("enemies")

	if not has_meta("contract_target"):
		set_meta("contract_target", _contract_target_for(garrison_owner))
	health.max_hp = max_hp
	health.current_hp = max_hp
	health.died.connect(_on_died)
	animation_player = _find_animation_player(model)
	if animation_player:
		for loop_name in [&"idle", &"sword_run", &"walk", &"run", &"rifle_idle", &"rifle_run_forward",
				&"pistol_idle", &"rifle_aim"]:
			if animation_player.has_animation(loop_name):
				animation_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		AnimationRootMotion.pin_horizontal_root_on_player(
			animation_player,
			[&"idle", &"sword_run", &"walk", &"run", &"rifle_idle", &"rifle_run_forward",
				&"sword_slash_outward", &"sword_slash_inward", &"pistol_hit", &"pistol_fire",
				&"rifle_fire", &"pistol_death", &"pistol_idle", &"rifle_aim"]
		)
	_apply_character_material(model)
	_hide_broken_attachment_props(model)
	_equip_loadout()
	_play("idle", 0.0)


static func _contract_target_for(owner: StringName) -> StringName:
	return owner if LAWFUL_OWNERS.has(owner) else &"outlaw"


## Re-flag this guard for a faction. Safe before or after the node enters the
## tree — fort garrisons call it at spawn so a fort fields the crown on its
## flagpole instead of the stock cutlass pirate.
## `variant_seed` diversifies pirate boarding parties (axe / spear / cutlass).
func apply_loadout(owner: StringName, variant_seed: int = 0) -> void:
	if get_meta("contract_target", &"") == _contract_target_for(garrison_owner):
		set_meta("contract_target", _contract_target_for(owner))
	garrison_owner = owner
	var loadout: Dictionary = Loadout.for_owner(owner, variant_seed)
	max_hp = int(loadout.get("max_hp", max_hp))
	move_speed = float(loadout.get("move_speed", move_speed))
	attack_damage = int(loadout.get("attack_damage", attack_damage))
	attack_cooldown = float(loadout.get("attack_cooldown", attack_cooldown))
	attack_hit_delay = float(loadout.get("attack_hit_delay", attack_hit_delay))
	if loadout.has("attack_range"):
		attack_range = float(loadout.get("attack_range", attack_range))
	shoot_range = float(loadout.get("shoot_range", 0.0))
	if loadout.has("preferred_range"):
		preferred_range = float(loadout.get("preferred_range", 0.0))
	elif shoot_range > 0.0:
		preferred_range = shoot_range * 0.65
	else:
		preferred_range = 0.0
	shot_damage = int(loadout.get("shot_damage", 0))
	shot_cooldown = float(loadout.get("shot_cooldown", shot_cooldown))
	equipped_weapon_path = String(loadout.get("weapon_scene", equipped_weapon_path))
	if not is_node_ready():
		return
	health.max_hp = max_hp
	health.current_hp = max_hp
	_equip_loadout()
	_play(&"idle", 0.0)


func apply_stun(seconds: float, attacker: Node = null) -> void:
	if is_defeated:
		return
	_stun_timer = maxf(_stun_timer, seconds)
	_cancel_attack()
	_stop_horizontal(0.016)
	flash_hit()
	if animation_player and attacker is Player and attacker.animation_controller.sword_equipped:
		if preload("res://src/player/DeckActions.gd").stagger(animation_player, attacker, global_position):
			return
	if animation_player and animation_player.has_animation("pistol_hit"):
		animation_player.play("pistol_hit", 0.05)


func is_stunned() -> bool:
	return _stun_timer > 0.0


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if _loader:
		_loader.free = not _attack_in_progress and _stun_timer <= 0.0
		_loader.striding = not Vector2(velocity.x, velocity.z).is_zero_approx()
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		_stop_horizontal(delta)
		_slide_free(delta)
		return

	var target := _pick_target() if combat_enabled else null
	if target == null:
		_stop_horizontal(delta)
		if not _attack_in_progress:
			_play("idle", 0.2)
		_slide_free(delta)
		return

	var flat_target := Vector3(target.global_position.x, global_position.y, target.global_position.z)
	var to_target := flat_target - global_position
	to_target.y = 0.0
	if not _attack_in_progress and is_inside_tree() and to_target.length_squared() > 0.01:
		rotation.y = Basis.looking_at(to_target.normalized(), Vector3.UP).get_euler().y
	var distance := global_position.distance_to(target.global_position)
	_maybe_challenge_bark(distance)
	_attack_timer -= delta
	_shot_timer = maxf(_shot_timer - delta, 0.0)
	if _is_empty and not is_mid_blow(animation_player):
		_is_empty = false
		_loader.start(_shot_timer - AIM_TIME)

	if _attack_in_progress:
		_stop_horizontal(delta)
	elif shoot_range > 0.0 and distance > attack_range + 0.55:
		# Line infantry: close to preferred band, hold, and fire.
		if distance > preferred_range:
			_shot_timer = maxf(_shot_timer, AIM_TIME)
		if distance > shoot_range:
			var direction := _steer(to_target.normalized(), delta)
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
			_play_locomotion("sword_run", 0.12, move_speed, 3.3)
		elif distance > preferred_range and preferred_range > 0.0:
			var creep := _steer(to_target.normalized(), delta)
			velocity.x = creep.x * move_speed * 0.55
			velocity.z = creep.z * move_speed * 0.55
			_play_locomotion("walk", 0.12, move_speed * 0.55, 2.2)
		else:
			_stop_horizontal(delta)
			if animation_player:
				animation_player.speed_scale = 1.0
			_play("idle" if _loader and _loader.is_loading() else "pistol_idle", 0.12)
			if not is_mid_blow(animation_player):
				WeaponGrip.sight(cutlass, target.global_position + Vector3.UP * 1.1)
			if _shot_timer <= 0.0:
				_fire_musket(target)
				_shot_timer = shot_cooldown
	elif distance > attack_range:
		var direction := _steer(to_target.normalized(), delta)
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		_play_locomotion("sword_run", 0.12, move_speed, 3.3)
	else:
		_stop_horizontal(delta)
		if _attack_timer <= 0.0:
			_start_attack(target)
		else:
			if animation_player:
				animation_player.speed_scale = 1.0
			_play("idle", 0.12)
	_slide_free(delta)


## move_and_slide, but lifts him free when a crease in the ground locks his feet, or
## when he is wedged off the floor, where gravity would build until he fell through it.
func _slide_free(delta: float) -> void:
	var before := global_position
	var stride := velocity.length() * delta
	move_and_slide()
	if is_on_floor() and not is_equal_approx(global_position.y, before.y):
		_was_lifted = false
	var pressing := is_on_floor() and is_on_wall()
	var locked := stride > 0.0 and not pressing \
			and global_position.distance_to(before) < stride * LOCKED_SHARE
	_locked_frames = _locked_frames + 1 if locked else 0
	if _locked_frames >= LOCKED_FRAMES:
		_locked_frames = 0
		velocity.y = 0.0
		# One lift per touch of the ground, or he would climb the air.
		if not _was_lifted:
			_was_lifted = true
			global_position.y += UNLOCK_LIFT


## The way to run when `direction` leads to the target.
func _steer(direction: Vector3, _delta: float) -> Vector3:
	return direction


## Who to fight now, or null to stand easy.
func _pick_target() -> Node3D:
	var captain := GameState.player_ref as Player
	if not is_instance_valid(captain) or not _wants_player_fight() or not _is_near_post(captain):
		return null
	var crewman := _crew_attacker_within(global_position.distance_to(captain.global_position))
	return crewman if crewman else captain


## The crew man who last hurt him, if still fighting and nearer than `limit` metres.
func _crew_attacker_within(limit: float) -> Node3D:
	if is_instance_valid(_last_attacker) and _last_attacker.is_in_group(CREW_GROUP) \
			and not _last_attacker.is_defeated and _last_attacker.get("combat_enabled") != false \
			and global_position.distance_to(_last_attacker.global_position) < limit:
		return _last_attacker as Node3D
	return null


## Whether being hurt by `attacker` counts for the camera, the music and contracts.
func _is_captains_business(_attacker: Node) -> bool:
	return true


func force_hostile() -> void:
	_aggro_forced = true


func hold_post(post: Vector3) -> void:
	_post = post


func _is_near_post(target: Node3D) -> bool:
	return _post == Vector3.INF or target.global_position.distance_to(_post) <= POST_RANGE


func _wants_player_fight() -> bool:
	if _aggro_forced:
		return true
	if has_meta("war_patrol"):
		return Loadout.patrol_is_hostile_to_player(garrison_owner)
	return Loadout.crown_is_hostile_to_player(garrison_owner)


func _maybe_challenge_bark(distance: float) -> void:
	if _challenge_barked or distance > 14.0:
		return
	if not Loadout.is_crown(garrison_owner):
		return
	_challenge_barked = true
	var now := Time.get_ticks_msec()
	if now - _last_challenge_msec < 8000:
		return
	_last_challenge_msec = now
	var line := "HALT — ENGLISH COLORS"
	if garrison_owner == &"french":
		line = "HALT — FRENCH COLONIAL GROUND"
	Events.toast_requested.emit("CROWN CHALLENGE", line)


func take_damage(amount: int, attacker: Node) -> void:
	if is_defeated:
		return
	_last_attacker = attacker
	if attacker != null and (attacker == GameState.player_ref or attacker is Player):
		if not _aggro_forced:
			_innocent_victim = _is_lawful_patrolman() and not _wants_player_fight()
		_aggro_forced = true
	_last_impact_strength = clampf(float(amount) * 0.12, 3.0, 9.0)
	health.damage(amount)
	if _is_captains_business(attacker):
		Events.enemy_damaged.emit(self, amount)
	flash_hit()
	var is_steady := shoot_range > 0.0 and _shot_timer < AIM_TIME
	if not health.is_dead() and not is_steady and animation_player and animation_player.has_animation(FLINCH):
		if _attack_in_progress:
			_cancel_attack()
		animation_player.play(FLINCH, 0.05)


func flash_hit() -> void:
	if not is_instance_valid(model):
		return
	# Node3D has no modulate — punch scale + brief red light for hit juice.
	model.scale = Vector3.ONE
	var base_scale := model.scale
	model.scale = base_scale * 1.08
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.25, 0.12)
	light.light_energy = 2.4
	light.omni_range = 3.5
	light.position = Vector3(0.0, 1.2, 0.0)
	add_child(light)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(model, "scale", base_scale, 0.14)
	tween.tween_property(light, "light_energy", 0.0, 0.16)
	tween.chain().tween_callback(light.queue_free)


func _start_attack(target: Node3D) -> void:
	if _attack_in_progress or is_defeated or is_stunned():
		return
	_attack_in_progress = true
	_victim = target
	_strike_axis = (target.global_position - global_position).slide(Vector3.UP).normalized() if is_instance_valid(target) else Vector3.ZERO
	if target is Player:
		add_to_group(WARNING_GROUP)
	var attack_id := _attack_id
	_attack_timer = attack_cooldown
	_attack_alternator = not _attack_alternator
	var attack_name: StringName = &"sword_slash_inward" if _attack_alternator else &"sword_slash_outward"
	if animation_player and animation_player.has_animation(attack_name):
		# A chase scales the run cycle to the loadout. A slash has its own clock.
		animation_player.speed_scale = 1.0
		animation_player.play(attack_name, 0.07, 1.15)
	Events.enemy_blade_swung.emit(global_position + Vector3.UP * 1.3)
	_windup = get_tree().create_timer(attack_hit_delay, false, true)
	await _windup.timeout
	if attack_id != _attack_id:
		return
	_clear_warning()
	if not is_defeated and is_instance_valid(target) and covers_target(target):
		_land_blow(target)
	await get_tree().create_timer(0.32, false, true).timeout
	if attack_id == _attack_id:
		_attack_in_progress = false


func covers_target(target: Node3D) -> bool:
	var offset := target.global_position - global_position
	if offset.length_squared() > pow(attack_range + 0.45, 2):
		return false
	var flat := offset.slide(Vector3.UP)
	if not flat.is_zero_approx() and not _strike_axis.is_zero_approx() and _strike_axis.dot(flat.normalized()) < SWING_DOT:
		return false
	return blade_path_open(self, target)


## The weapon can clear a low rail, but solid scenery between chests stops a
## cut from either side. Only check committed swings already inside the arc.
static func blade_path_open(attacker: CollisionObject3D, target: Node3D) -> bool:
	var chest := Vector3.UP * 1.05
	var ray := PhysicsRayQueryParameters3D.create(attacker.global_position + chest,
		target.global_position + chest, 1, [attacker.get_rid()])
	var hit := attacker.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider == target


func incoming_time(captain: Player) -> float:
	if not _windup or not is_instance_valid(_victim) or _victim != captain:
		return INF
	return _windup.time_left


func _clear_warning() -> void:
	if is_in_group(WARNING_GROUP):
		remove_from_group(WARNING_GROUP)
	_windup = null
	_victim = null


## Drops the swing in hand: what it was still waiting to do never happens.
func _cancel_attack() -> void:
	_clear_warning()
	_attack_id += 1
	_attack_in_progress = false


func _is_lawful_patrolman() -> bool:
	return LAWFUL_OWNERS.has(garrison_owner)


func _answer_for_patrolman() -> void:
	HeatLedger.add_heat_with_crime(PATROL_KILL_HEAT, &"murder", "Cut down a patrolman who meant no harm")
	var standing := GameState.campaign_state.modify_reputation(garrison_owner, PATROL_KILL_REPUTATION)
	Events.reputation_changed.emit(String(garrison_owner), standing)


func _land_blow(target: Node3D) -> void:
	if target is Player:
		target.take_melee_hit(attack_damage, self)
	else:
		target.take_damage(attack_damage, self)
		Events.blades_met.emit(target.global_position + Vector3.UP * 1.3)


func _fire_musket(target: Node3D) -> void:
	if is_defeated or not is_instance_valid(target) or get_tree() == null:
		return
	if animation_player and animation_player.has_animation("pistol_fire"):
		animation_player.play(_carried_clip(&"pistol_fire"), 0.08, 1.05)
	var projectile: Node = PROJECTILE_SCENE.instantiate()
	projectile.damage = shot_damage if shot_damage > 0 else attack_damage
	# World (1) + combatants (2) — same mask as CombatPirate dual-pistol raiders.
	projectile.collision_mask = 1 | 2
	get_tree().root.add_child(projectile)
	var origin := global_position + Vector3.UP * 1.45
	if is_instance_valid(cutlass):
		origin = WeaponGrip.muzzle(cutlass)
	projectile.global_position = origin
	var shot_direction := (target.global_position + Vector3.UP * 1.1 - origin).normalized()
	projectile.launch(shot_direction, self)
	shots_fired += 1
	_is_empty = _loader != null
	var family := &"musket"
	if equipped_weapon_path.contains("Blunder"):
		family = &"double"
	Events.enemy_gun_fired.emit(origin, family)
	SHOT_EFFECTS.muzzle(get_tree().root, origin, shot_direction, SHOT_EFFECTS.SMALL_ARMS)


func _on_died() -> void:
	if is_defeated:
		return
	is_defeated = true
	_cancel_attack()
	if _innocent_victim and (_last_attacker == GameState.player_ref or _last_attacker is Player):
		_answer_for_patrolman()
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	defeated.emit(self)
	if _is_captains_business(_last_attacker):
		Events.enemy_killed.emit(self, _last_attacker)
	var ragdoll_started := await Ragdolls.activate(self, model, _last_attacker, _last_impact_strength)
	if not ragdoll_started and animation_player and animation_player.has_animation("pistol_death"):
		animation_player.active = true
		animation_player.play("pistol_death", 0.1)
	await get_tree().create_timer(8.0 if ragdoll_started else 2.0).timeout
	queue_free()


func _stop_horizontal(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 7.0)
	velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 7.0)


## A man with a long gun uses the captain's rifle clips, not the cutlass ones.
func _carried_clip(animation_name: StringName) -> StringName:
	if not is_instance_valid(cutlass) or not WeaponGrip.is_long_gun(cutlass):
		return animation_name
	return RIFLEMAN_CLIPS.get(animation_name, animation_name)


static func is_mid_blow(animations: AnimationPlayer) -> bool:
	return animations != null and animations.is_playing() \
			and animations.current_animation_position < BLOWS.get(StringName(animations.current_animation), 0.0)


func _play(animation_name: StringName, blend: float) -> void:
	if is_mid_blow(animation_player):
		return
	animation_name = _carried_clip(animation_name)
	if animation_player and animation_player.has_animation(animation_name) and animation_player.current_animation != animation_name:
		animation_player.speed_scale = 1.0
		animation_player.play(animation_name, blend)


func _play_locomotion(animation_name: StringName, blend: float, planar_speed: float, reference_speed: float) -> void:
	animation_name = _carried_clip(animation_name)
	if not animation_player or not animation_player.has_animation(animation_name):
		return
	var speed_scale := clampf(planar_speed / maxf(reference_speed, 0.1), 0.65, 1.8)
	if animation_player.current_animation != animation_name:
		animation_player.play(animation_name, blend)
	animation_player.speed_scale = speed_scale


func _equip_loadout() -> void:
	var skeleton := _find_skeleton(model)
	if not skeleton:
		push_error("Cannot equip garrison weapon: animated enemy has no Skeleton3D")
		return
	if is_instance_valid(_weapon_attachment):
		_weapon_attachment.queue_free()
		_weapon_attachment = null
	cutlass = null
	# Path is already baked by apply_loadout into equipped_weapon_path when
	# present; fall back to owner default for stock cutlass pirates.
	if equipped_weapon_path.is_empty():
		equipped_weapon_path = Loadout.weapon_scene_for(garrison_owner)
	var packed := CUTLASS_SCENE
	if ResourceLoader.exists(equipped_weapon_path):
		packed = load(equipped_weapon_path) as PackedScene
	else:
		push_error("Garrison weapon missing, falling back to cutlass: %s" % equipped_weapon_path)
		equipped_weapon_path = CUTLASS_SCENE.resource_path
	_weapon_attachment = BoneAttachment3D.new()
	_weapon_attachment.name = "CutlassAttachment"
	_weapon_attachment.bone_name = "Hand_R"
	skeleton.add_child(_weapon_attachment)
	cutlass = packed.instantiate() as Node3D
	cutlass.name = "EquippedCutlass"
	_remove_static_bodies(cutlass)
	_weapon_attachment.add_child(cutlass)
	if WeaponGrip.is_firearm(cutlass):
		WeaponGrip.align_firearm(cutlass)
	else:
		WeaponGrip.align_blade(cutlass)
	WeaponGrip.close_fist_on(skeleton, _weapon_attachment, animation_player)
	if WeaponGrip.is_firearm(cutlass) and _loader == null:
		_loader = ReloadMotion.attach(skeleton)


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


## player_animated.glb baked these prop nodes with 100x-scaled meshes (cm→m
## unit bug in the Blender export chain) — they render as white untextured
## blobs around the pelvis. Hide them; cosmetics are re-attached properly
## scaled elsewhere when needed.
func _hide_broken_attachment_props(node: Node) -> void:
	if node is MeshInstance3D and String(node.name) in BROKEN_ATTACHMENT_PROPS:
		node.visible = false
	for child in node.get_children():
		_hide_broken_attachment_props(child)
