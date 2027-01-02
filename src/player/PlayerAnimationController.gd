class_name PlayerAnimationController
extends Node

signal sword_hit_requested()
signal gun_bash_hit_requested(kind: StringName)
signal pistol_fire_requested(origin: Vector3, direction: Vector3)
signal rifle_fire_requested(origin: Vector3, direction: Vector3)
signal pistol_ammo_changed(ammo: int, reloading: bool)
signal rifle_ammo_changed(ammo: int, reloading: bool)

const REQUIRED_ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"run", &"jump", &"fall", &"land"]
const REQUIRED_PISTOL_ANIMATIONS: Array[StringName] = [
	&"pistol_idle", &"pistol_walk_forward", &"pistol_run_forward",
	&"pistol_walk_backward", &"pistol_run_backward", &"pistol_strafe_left",
	&"pistol_strafe_right", &"pistol_jump", &"pistol_draw", &"pistol_fire",
	&"pistol_hit", &"pistol_melee", &"pistol_death",
]
const REQUIRED_SWORD_ANIMATIONS: Array[StringName] = [
	&"sword_draw", &"sword_sheath", &"sword_run", &"sword_slash_outward",
	&"sword_slash_inward", &"sword_combo",
]
const REQUIRED_SWIMMING_ANIMATIONS: Array[StringName] = [&"swim", &"tread_water"]
const REQUIRED_RIFLE_ANIMATIONS: Array[StringName] = [
	&"rifle_idle", &"rifle_aim", &"rifle_run_forward", &"rifle_run_backward",
	&"rifle_strafe_left", &"rifle_strafe_right", &"rifle_draw", &"rifle_sheath",
	&"rifle_fire", &"rifle_fire_alt", &"rifle_melee", &"rifle_hit", &"rifle_death",
]
const LOOPING_ANIMATIONS: Array[StringName] = [
	&"idle", &"idle_2", &"weight_shift",
	&"walk", &"run", &"fall", &"pistol_idle", &"pistol_walk_forward",
	&"pistol_run_forward", &"pistol_walk_backward", &"pistol_run_backward",
	&"pistol_strafe_left", &"pistol_strafe_right", &"pistol_kneel_idle",
	&"dual_pistol_idle", &"sword_run", &"swim", &"tread_water",
	&"rifle_idle", &"rifle_aim", &"rifle_run_forward", &"rifle_run_backward",
	&"rifle_strafe_left", &"rifle_strafe_right",
	&"sword_guard", &"dig", &"fish_idle",
]
# Only clips that stand upright with the feet down; crouched and kneeling takes are left out.
const BASE_IDLE_VARIANTS: Array[StringName] = [
	&"idle", &"idle_2", &"weight_shift",
]
const IDLE_FIDGET_CANDIDATES: Array[StringName] = [
	&"dual_pistol_idle", &"gesture_cocky", &"sigh", &"look_away", &"gesture_ack", &"wave",
]
const ONE_SHOT_GESTURES: Array[StringName] = [
	&"talk", &"talk_2", &"wave", &"salute", &"bow", &"yes", &"yell",
	&"gesture_ack", &"gesture_angry", &"gesture_annoyed", &"gesture_cocky",
	&"gesture_dismiss", &"gesture_happy", &"yes_hard", &"yes_nod", &"yes_long",
	&"look_away", &"sigh", &"yes_sarcastic", &"no", &"no_thoughtful",
]
const CHARACTER_MATERIAL := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Characters_Material_01_A_mat.tres")
const PISTOL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Pistol_02.tscn")
const SWORD_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Cutlass_01.tscn")
const RIFLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Weapons/SM_Wep_Rifle_01.tscn")
const PISTOL_AMMO_SCRIPT := preload("res://src/weapons/PistolAmmo.gd")
const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const WeaponGrip := preload("res://src/combat/WeaponGrip.gd")
const ReloadMotion := preload("res://src/combat/ReloadMotion.gd")
const HeldTool := preload("res://src/player/HeldTool.gd")
const SHOTS: Array[String] = ["pistol_fire", "rifle_fire", "rifle_fire_alt"]
## A shot fired on the move holds the legs no longer than this.
const SHOT_SECONDS := 0.4
const SWORD_SLASHES: Array[String] = ["sword_slash_outward", "sword_slash_inward", "sword_combo"]
const SWORD_TRAIL_MAX_STEP := 2.0
const GUARD_BLEND := 0.08
const ACTIVITY_TOOLS := {"dig": &"shovel", "fish_cast": &"rod", "fish_reel": &"rod"}
const ACTIVITY_BLEND := 0.25
const ACTIVITY_TURN_SPEED := 8.0
## He may still be coming to a stop this long after he sets to work.
const ACTIVITY_SETTLE := 0.3

@export var movement_blend: float = 0.16
@export var airborne_blend: float = 0.08
@export var landing_lock_seconds: float = 0.32
@export var pistol_reload_seconds: float = 1.4
@export var rifle_reload_seconds: float = 3.5
## Authored Mixamo stride speed (m/s) used to scale walk/run cadence to player velocity.
@export var walk_reference_speed: float = 1.6
@export var run_reference_speed: float = 4.2
@export var idle_fidget_min_seconds: float = 4.0
@export var idle_fidget_max_seconds: float = 8.5

var current_animation: String = ""
var animation_player: AnimationPlayer
var player: Player
var pistol_equipped: bool = false
var dual_pistol_equipped: bool = false
var pistol_model: Node3D
var left_pistol_model: Node3D
var pistol_attachment: BoneAttachment3D
var left_pistol_attachment: BoneAttachment3D
var sword_equipped: bool = false
var sword_model: Node3D
var sword_attachment: BoneAttachment3D
var _sword_trail: Trail3D
var _sword_trail_from := Vector3.ZERO
var rifle_equipped: bool = false
var rifle_model: Node3D
var rifle_attachment: BoneAttachment3D
var _reload_motion: ReloadMotion
var held_tool: HeldTool
## The clip he is working at, or empty: moving off, a fight or water ends it.
var activity: String = ""
var _before_drink: Transform3D
var _tankard: SkeletonModifier3D
var _stool_pose: Transform3D
var _activity_toward := Vector3.ZERO
var _activity_settle: float = 0.0
var weapon_mode: StringName = &"unarmed"
var _was_grounded: bool = false
var _landing_lock: float = 0.0
var _action_lock: float = 0.0
var _pending_sword_hits: int = 0
var _sword_attack_index: int = 0
var _was_swimming: bool = false
var pistol_ammo: RefCounted = PISTOL_AMMO_SCRIPT.new()
var pistol_shots_fired: int = 0
## What is left in each pistol he has drawn, by weapon id.
var _pistol_loads: Dictionary[StringName, RefCounted] = {}
var _saved_loads: Dictionary = {}
var rifle_ammo: RefCounted = PISTOL_AMMO_SCRIPT.new()
var rifle_shots_fired: int = 0
var _idle_variants: Array[StringName] = []
var _idle_fidgets: Array[StringName] = []
var _idle_hold_timer: float = 0.0
var _next_idle_fidget_at: float = 5.0
var _idle_variant_index: int = 0


func _ready() -> void:
	player = get_parent() as Player
	animation_player = _find_animation_player(player.get_node_or_null("Model"))
	if not animation_player:
		push_error("PlayerAnimationController could not find the model AnimationPlayer")
		set_physics_process(false)
		return
	_configure_animations()
	preload("res://src/player/DeckActions.gd").install(animation_player)
	_apply_character_material(player.get_node_or_null("Model"))
	_attach_pistol()
	_attach_sword()
	_attach_rifle()
	if rifle_attachment:
		_reload_motion = ReloadMotion.attach(rifle_attachment.get_parent() as Skeleton3D)
		held_tool = HeldTool.attach(rifle_attachment.get_parent() as Skeleton3D, animation_player)
	# Apply saved tailor/barber/jeweller look after base material.
	var AppearanceScript := preload("res://src/player/PlayerAppearance.gd")
	AppearanceScript.apply_to_player(player)
	_was_grounded = player.is_on_floor()
	_play_idle(0.0, true)


# The trail adds a point on every rendered frame, so it is checked just as often.
func _process(_delta: float) -> void:
	if player:
		_update_sword_trail()
		if _reload_motion:
			_reload_motion.free = _action_lock <= 0.0 and activity.is_empty() \
					and not player._is_dead and not player.is_blocking()
			_reload_motion.striding = Vector2(player.velocity.x, player.velocity.z).length() >= 0.15


func _physics_process(delta: float) -> void:
	if not player or not animation_player:
		return
	var grounded := player.is_on_floor()
	if not activity.is_empty():
		_update_activity(delta)
	if player._is_dead:
		_play("pistol_death", movement_blend)
		return
	if player.is_in_water():
		if not _was_swimming:
			_action_lock = 0.0
			_landing_lock = 0.0
			_set_weapon_models_visible(false)
		_update_swimming_locomotion()
		_was_swimming = true
		_was_grounded = false
		return
	if _was_swimming:
		_set_weapon_models_visible(true)
		current_animation = ""
		_was_swimming = false
	if not activity.is_empty():
		_was_grounded = grounded
		return
	if player.is_blocking() and current_animation != "deck/parry":
		# The guard may cut a swing's follow-through short, but never its hit.
		_action_lock = 0.0
	if is_shooting() and animation_player.current_animation_position > SHOT_SECONDS \
			and Vector2(player.velocity.x, player.velocity.z).length() >= 0.15:
		_action_lock = 0.0
	if _action_lock > 0.0:
		_action_lock = maxf(_action_lock - delta, 0.0)
		_was_grounded = grounded
		return
	if pistol_equipped:
		_update_pistol_locomotion(grounded)
		_was_grounded = grounded
		return
	if rifle_equipped:
		_update_rifle_locomotion(grounded)
		_was_grounded = grounded
		return
	if sword_equipped:
		_update_sword_locomotion(grounded)
		_was_grounded = grounded
		return
	if grounded and not _was_grounded:
		_landing_lock = landing_lock_seconds
		_play("land", airborne_blend)
	elif not grounded:
		_landing_lock = 0.0
		_play("jump" if player.velocity.y > 0.25 else "fall", airborne_blend)
	elif _landing_lock > 0.0:
		_landing_lock = maxf(_landing_lock - delta, 0.0)
	else:
		var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
		if planar_speed < 0.15:
			_update_idle(delta)
		elif Input.is_action_pressed("sprint") or planar_speed > player.walk_speed + 0.5:
			_play_locomotion("run", movement_blend, planar_speed, run_reference_speed)
		else:
			_play_locomotion("walk", movement_blend, planar_speed, walk_reference_speed)
	_was_grounded = grounded


func has_required_animations() -> bool:
	if not animation_player:
		return false
	for animation_name in REQUIRED_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			return false
	return true


func has_pistol_animations() -> bool:
	if not animation_player:
		return false
	for animation_name in REQUIRED_PISTOL_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			return false
	return true


func has_sword_animations() -> bool:
	if not animation_player:
		return false
	for animation_name in REQUIRED_SWORD_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			return false
	return true


func has_swimming_animations() -> bool:
	if not animation_player:
		return false
	for animation_name in REQUIRED_SWIMMING_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			return false
	return true


func has_rifle_animations() -> bool:
	if not animation_player:
		return false
	for animation_name in REQUIRED_RIFLE_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			return false
	return true


func play_swim_to_edge() -> void:
	if animation_player and animation_player.has_animation("swim_to_edge"):
		_play_action("swim_to_edge")


func _break_off_reload() -> void:
	pistol_ammo.cancel_reload()
	rifle_ammo.cancel_reload()


## Only a pistol he draws for the first time comes loaded.
func _take_pistol_load(capacity: int) -> void:
	var weapon_id := player.equipped_weapon_id if player else &""
	if not _pistol_loads.has(weapon_id) or _pistol_loads[weapon_id].max_ammo != capacity:
		_pistol_loads[weapon_id] = PISTOL_AMMO_SCRIPT.new()
		_pistol_loads[weapon_id].configure(capacity)
		if _saved_loads.has(String(weapon_id)):
			_pistol_loads[weapon_id].ammo = clampi(_saved_loads[String(weapon_id)], 0, capacity)
			_saved_loads.erase(String(weapon_id))
	pistol_ammo = _pistol_loads[weapon_id]


## Rounds left by weapon id. The long guns share one load.
func get_gun_loads() -> Dictionary:
	var loads := _saved_loads.duplicate()
	for weapon_id in _pistol_loads:
		loads[String(weapon_id)] = _pistol_loads[weapon_id].ammo
	loads["rifle"] = rifle_ammo.ammo
	return loads


## After a load, before he draws anything.
func restore_gun_loads(loads: Dictionary) -> void:
	_saved_loads = loads.duplicate()
	_pistol_loads.clear()
	rifle_ammo.ammo = clampi(loads.get("rifle", rifle_ammo.max_ammo), 0, rifle_ammo.max_ammo)


func set_pistol_equipped(equipped: bool, animate: bool = true) -> void:
	stop_activity()
	pistol_equipped = equipped
	dual_pistol_equipped = false
	sword_equipped = false
	rifle_equipped = false
	weapon_mode = &"pistol" if equipped else &"unarmed"
	_action_lock = 0.0
	current_animation = ""
	_break_off_reload()
	if equipped:
		_take_pistol_load(1)
	if pistol_model:
		pistol_model.visible = equipped
	if left_pistol_model:
		left_pistol_model.visible = false
	if sword_model:
		sword_model.visible = false
	if rifle_model:
		rifle_model.visible = false
	if not animation_player:
		return
	if animate and animation_player.has_animation("pistol_draw"):
		if equipped:
			_play_action("pistol_draw")
		else:
			animation_player.play_backwards("pistol_draw")
			current_animation = "pistol_holster"
			_action_lock = animation_player.get_animation("pistol_draw").length


func set_dual_pistol_equipped(equipped: bool, capacity: int = 2, animate: bool = true) -> void:
	stop_activity()
	dual_pistol_equipped = equipped
	pistol_equipped = equipped
	sword_equipped = false
	rifle_equipped = false
	weapon_mode = &"dual_pistol" if equipped else &"unarmed"
	_action_lock = 0.0
	current_animation = ""
	_break_off_reload()
	if equipped:
		_take_pistol_load(capacity)
	if pistol_model:
		pistol_model.visible = equipped
	if left_pistol_model:
		left_pistol_model.visible = equipped
	if sword_model:
		sword_model.visible = false
	if rifle_model:
		rifle_model.visible = false
	if not animation_player:
		return
	if animate and animation_player.has_animation("pistol_draw"):
		if equipped:
			if animation_player.has_animation("dual_pistol_idle"):
				_play_action("pistol_draw")
			else:
				_play_action("pistol_draw")
		else:
			animation_player.play_backwards("pistol_draw")
			current_animation = "pistol_holster"
			_action_lock = animation_player.get_animation("pistol_draw").length


func is_dual_pistol_visible() -> bool:
	return dual_pistol_equipped and is_instance_valid(left_pistol_model) and left_pistol_model.visible


func set_sword_equipped(equipped: bool, animate: bool = true) -> void:
	stop_activity()
	sword_equipped = equipped
	pistol_equipped = false
	dual_pistol_equipped = false
	rifle_equipped = false
	weapon_mode = &"sword" if equipped else &"unarmed"
	_action_lock = 0.0
	current_animation = ""
	_break_off_reload()
	if sword_model:
		sword_model.visible = equipped
	if pistol_model:
		pistol_model.visible = false
	if left_pistol_model:
		left_pistol_model.visible = false
	if rifle_model:
		rifle_model.visible = false
	if not animation_player:
		return
	if animate:
		_play_action("sword_draw" if equipped else "sword_sheath", 1.25)
		PolishAudio.play_blade_handled()


func is_sword_visible() -> bool:
	return is_instance_valid(sword_model) and sword_model.visible


func is_pistol_visible() -> bool:
	return is_instance_valid(pistol_model) and pistol_model.visible


func set_rifle_equipped(equipped: bool, animate: bool = true) -> void:
	stop_activity()
	rifle_equipped = equipped
	pistol_equipped = false
	dual_pistol_equipped = false
	sword_equipped = false
	weapon_mode = &"rifle" if equipped else &"unarmed"
	_action_lock = 0.0
	current_animation = ""
	_break_off_reload()
	if rifle_model:
		rifle_model.visible = equipped
	if pistol_model:
		pistol_model.visible = false
	if left_pistol_model:
		left_pistol_model.visible = false
	if sword_model:
		sword_model.visible = false
	if not animation_player:
		return
	if animate:
		_play_action("rifle_draw" if equipped else "rifle_sheath", 1.1)


func is_rifle_visible() -> bool:
	return is_instance_valid(rifle_model) and rifle_model.visible


func set_weapon_visual(scene_path: String, family: StringName) -> bool:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return false
	var replacement := packed.instantiate() as Node3D
	if replacement == null:
		return false
	_remove_static_bodies(replacement)
	if (family == &"pistol" or family == &"dual_pistol") and is_instance_valid(pistol_attachment):
		var was_visible := pistol_equipped and (not is_instance_valid(pistol_model) or pistol_model.visible)
		if is_instance_valid(pistol_model):
			pistol_model.free()
		pistol_model = replacement
		pistol_model.name = "EquippedPistol"
		WeaponGrip.align_firearm(pistol_model)
		pistol_model.visible = was_visible
		pistol_attachment.add_child(pistol_model)
		if family == &"dual_pistol" and is_instance_valid(left_pistol_attachment):
			var left_path := scene_path
			var left_packed := load(left_path) as PackedScene
			if left_packed:
				if is_instance_valid(left_pistol_model):
					left_pistol_model.free()
				left_pistol_model = left_packed.instantiate() as Node3D
				if left_pistol_model:
					_remove_static_bodies(left_pistol_model)
					left_pistol_model.name = "EquippedLeftPistol"
					WeaponGrip.align_firearm(left_pistol_model, true)
					left_pistol_model.visible = was_visible
					left_pistol_attachment.add_child(left_pistol_model)
		elif is_instance_valid(left_pistol_model):
			left_pistol_model.visible = false
		return true
	if family == &"sword" and is_instance_valid(sword_attachment):
		var was_visible := sword_equipped and (not is_instance_valid(sword_model) or sword_model.visible)
		if is_instance_valid(sword_model):
			sword_model.free()
		sword_model = replacement
		sword_model.name = "EquippedBlade"
		WeaponGrip.align_blade(sword_model)
		sword_model.visible = was_visible
		_attach_sword_trail()
		sword_attachment.add_child(sword_model)
		return true
	if family == &"rifle" and is_instance_valid(rifle_attachment):
		var was_visible := rifle_equipped and (not is_instance_valid(rifle_model) or rifle_model.visible)
		if is_instance_valid(rifle_model):
			rifle_model.free()
		rifle_model = replacement
		rifle_model.name = "EquippedRifle"
		WeaponGrip.align_firearm(rifle_model)
		rifle_model.visible = was_visible
		rifle_attachment.add_child(rifle_model)
		return true
	replacement.free()
	return false


func play_pistol_fire() -> void:
	if not pistol_equipped or not pistol_ammo.try_fire():
		return
	pistol_shots_fired += 1
	pistol_ammo_changed.emit(pistol_ammo.ammo, pistol_ammo.reloading)
	_play_action("pistol_fire")
	await get_tree().create_timer(0.12).timeout
	if not pistol_equipped:
		return
	# Dual pistols alternate right/left barrels; single pistol always uses the right hand.
	var use_left := dual_pistol_equipped and pistol_shots_fired % 2 == 0 and is_instance_valid(left_pistol_model)
	var model := left_pistol_model if use_left else pistol_model
	if is_instance_valid(model):
		var origin := WeaponGrip.muzzle(model)
		var direction := model.global_basis.z.normalized()
		pistol_fire_requested.emit(origin, direction)


func reload_pistol() -> void:
	if not pistol_equipped or not pistol_ammo.begin_reload():
		return
	pistol_ammo_changed.emit(pistol_ammo.ammo, pistol_ammo.reloading)
	_start_reload_motion(pistol_reload_seconds)
	var reload: int = pistol_ammo.reloads_begun
	var pistol := pistol_ammo
	await get_tree().create_timer(pistol_reload_seconds).timeout
	if not pistol.reloading or pistol.reloads_begun != reload:
		return
	pistol.finish_reload()
	pistol_ammo_changed.emit(pistol_ammo.ammo, pistol_ammo.reloading)


## The arms load while the legs go on with whatever clip they need.
func _start_reload_motion(seconds: float) -> void:
	_action_lock = 0.0
	if _reload_motion:
		_reload_motion.start(seconds)


func get_pistol_ammo() -> int:
	return pistol_ammo.ammo


func is_pistol_reloading() -> bool:
	return pistol_ammo.reloading


func is_shooting() -> bool:
	return _action_lock > 0.0 and current_animation in SHOTS


func play_rifle_fire() -> void:
	if not rifle_equipped or not rifle_ammo.try_fire():
		return
	rifle_shots_fired += 1
	rifle_ammo_changed.emit(rifle_ammo.ammo, rifle_ammo.reloading)
	# The pack includes two genuinely different firing performances. Alternate
	# them across reloads so neither authored clip is discarded.
	_play_action("rifle_fire" if rifle_shots_fired % 2 == 1 else "rifle_fire_alt")
	await get_tree().create_timer(0.16).timeout
	if rifle_equipped and is_instance_valid(rifle_model):
		var origin := WeaponGrip.muzzle(rifle_model)
		var direction := rifle_model.global_basis.z.normalized()
		rifle_fire_requested.emit(origin, direction)


func reload_rifle() -> void:
	if not rifle_equipped or not rifle_ammo.begin_reload():
		return
	rifle_ammo_changed.emit(rifle_ammo.ammo, rifle_ammo.reloading)
	_start_reload_motion(rifle_reload_seconds)
	var reload: int = rifle_ammo.reloads_begun
	await get_tree().create_timer(rifle_reload_seconds).timeout
	if not rifle_ammo.reloading or rifle_ammo.reloads_begun != reload:
		return
	rifle_ammo.finish_reload()
	rifle_ammo_changed.emit(rifle_ammo.ammo, rifle_ammo.reloading)


func get_rifle_ammo() -> int:
	return rifle_ammo.ammo


func is_rifle_reloading() -> bool:
	return rifle_ammo.reloading


func play_rifle_melee() -> void:
	if not rifle_equipped:
		return
	_play_action("rifle_melee", 1.15)
	await get_tree().create_timer(0.22).timeout
	if rifle_equipped and current_animation == "rifle_melee":
		gun_bash_hit_requested.emit(&"rifle_butt")


func play_pistol_hit() -> void:
	if pistol_equipped:
		_play_action("pistol_hit")


func play_pistol_melee() -> void:
	if not pistol_equipped:
		return
	_play_action("pistol_melee")
	await get_tree().create_timer(0.18).timeout
	if pistol_equipped and current_animation == "pistol_melee":
		gun_bash_hit_requested.emit(&"pistol_whip")


## Only the contact gets a deflection. The next strike can interrupt it immediately.
func play_parry() -> void:
	if sword_equipped and animation_player.has_animation("deck/parry") and not is_sword_hit_pending():
		_play_action("deck/parry", 2.2)
		animation_player.seek(0.24, true)
		_action_lock = 0.30


func play_sword_attack() -> void:
	if not sword_equipped or is_sword_hit_pending():
		return
	var attacks: Array[String] = ["sword_slash_outward", "sword_slash_inward", "sword_combo"]
	var attack_name := attacks[_sword_attack_index]
	_play_action(attack_name, 1.4)
	_sword_attack_index = (_sword_attack_index + 1) % attacks.size()
	_pending_sword_hits += 1
	await get_tree().create_timer(0.24, false, true).timeout
	_pending_sword_hits -= 1
	if sword_equipped and current_animation == attack_name:
		sword_hit_requested.emit()


func is_sword_hit_pending() -> bool:
	return _pending_sword_hits > 0


func _unhandled_input(event: InputEvent) -> void:
	if player and (player._is_dead or player.is_in_water() or player.is_reading()):
		return
	if player and not player.is_physics_processing() and not event.is_action_pressed("melee_attack"):
		return
	if InputBindings.pressed_once(event, &"switch_weapon"):
		_cycle_weapon()
	elif InputBindings.pressed_once(event, &"shoot"):
		if rifle_equipped:
			play_rifle_fire()
		else:
			play_pistol_fire()
	elif InputBindings.pressed_once(event, &"reload"):
		if rifle_equipped:
			reload_rifle()
		else:
			reload_pistol()
	elif InputBindings.pressed_once(event, &"melee_attack"):
		if player and player.equipped_weapon_id == &"bomb_01":
			# Off while he sails, rows or lies dead.
			if player.is_physics_processing():
				player.throw_bomb()
		elif sword_equipped:
			play_sword_attack()
		elif pistol_equipped:
			play_pistol_melee()
		elif rifle_equipped:
			play_rifle_melee()


func _cycle_weapon() -> void:
	match weapon_mode:
		&"unarmed":
			player.equip_weapon(player.get_carried_blade())
		&"sword":
			player.equip_weapon("pistol_01")
		&"pistol":
			if _has_dual_pistol_item():
				_equip_owned_dual_pistol()
			elif GameState.has_item("musket_01"):
				player.equip_weapon("musket_01")
			else:
				set_pistol_equipped(false)
		&"dual_pistol":
			if GameState.has_item("musket_01"):
				player.equip_weapon("musket_01")
			else:
				set_dual_pistol_equipped(false)
		_:
			set_rifle_equipped(false)


func _has_dual_pistol_item() -> bool:
	return GameState.has_item("double_barrel_01") or GameState.has_item("smuggler_pistol_02")


func _equip_owned_dual_pistol() -> void:
	if GameState.has_item("smuggler_pistol_02"):
		player.equip_weapon("smuggler_pistol_02")
	elif GameState.has_item("double_barrel_01"):
		player.equip_weapon("double_barrel_01")
	else:
		set_dual_pistol_equipped(true, 2)


func _update_pistol_locomotion(grounded: bool) -> void:
	if not grounded:
		_play("pistol_jump", airborne_blend)
		return
	var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if planar_speed < 0.15:
		if dual_pistol_equipped and animation_player.has_animation("dual_pistol_idle"):
			_play("dual_pistol_idle", movement_blend)
		else:
			_play("pistol_idle", movement_blend)
		return
	# The body faces the way it moves, so every step is a step ahead.
	var is_sprint := Input.is_action_pressed("sprint")
	_play_locomotion(
		"pistol_run_forward" if is_sprint else "pistol_walk_forward",
		movement_blend,
		planar_speed,
		run_reference_speed if is_sprint else walk_reference_speed
	)


func _update_sword_locomotion(grounded: bool) -> void:
	if not grounded:
		_play("jump" if player.velocity.y > 0.25 else "fall", airborne_blend)
		return
	var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_blocking():
		_update_guard_locomotion(planar_speed)
	elif planar_speed < 0.15:
		_play_idle(movement_blend)
	else:
		_play_locomotion("sword_run", movement_blend, planar_speed, run_reference_speed)


## The guard clip stands still. The pistol walks raise both hands in front, which
## holds the cutlass level across the chest on the move.
func _update_guard_locomotion(planar_speed: float) -> void:
	if planar_speed < 0.15:
		_play("sword_guard", GUARD_BLEND)
		return
	var backward := player.velocity.dot(player.get_facing()) < 0.0
	_play_locomotion(
		"pistol_walk_backward" if backward else "pistol_walk_forward",
		GUARD_BLEND,
		planar_speed,
		walk_reference_speed
	)


func _update_rifle_locomotion(grounded: bool) -> void:
	if not grounded:
		_play("jump" if player.velocity.y > 0.25 else "fall", airborne_blend)
		return
	var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
	if planar_speed < 0.15:
		_play("rifle_idle", movement_blend)
		return
	_play_locomotion("rifle_run_forward", movement_blend, planar_speed, run_reference_speed)


func _update_swimming_locomotion() -> void:
	var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var actively_swimming := (
		planar_speed >= 0.15
		or Input.is_action_pressed("jump")
		or Input.is_action_pressed("swim_down")
	)
	if actively_swimming:
		_play_locomotion("swim", movement_blend, maxf(planar_speed, 1.0), 1.8)
	else:
		_play("tread_water", movement_blend)


func _configure_animations() -> void:
	for animation_name in REQUIRED_ANIMATIONS + REQUIRED_PISTOL_ANIMATIONS + REQUIRED_SWORD_ANIMATIONS + REQUIRED_SWIMMING_ANIMATIONS + REQUIRED_RIFLE_ANIMATIONS:
		if not animation_player.has_animation(animation_name):
			push_error("Missing player animation: " + animation_name)
			continue
		var animation := animation_player.get_animation(animation_name)
		animation.loop_mode = Animation.LOOP_LINEAR if animation_name in LOOPING_ANIMATIONS else Animation.LOOP_NONE
	var optional_animations: Array[StringName] = [
		&"pistol_kneel", &"pistol_kneel_idle", &"pistol_stand", &"dual_pistol_idle",
		&"sword_duel_win", &"sword_duel_lose", &"swim_to_edge",
		&"idle_2", &"weight_shift", &"sword_guard", &"dig", &"fish_cast", &"fish_idle", &"fish_reel",
	]
	optional_animations.append_array(ONE_SHOT_GESTURES)
	for optional_animation in optional_animations:
		if animation_player.has_animation(optional_animation):
			animation_player.get_animation(optional_animation).loop_mode = (
				Animation.LOOP_LINEAR if optional_animation in LOOPING_ANIMATIONS else Animation.LOOP_NONE
			)
	# Kill residual Mixamo root travel so walk/run loops no longer skate and snap.
	var all_names: Array = []
	for animation_name in animation_player.get_animation_list():
		all_names.append(animation_name)
	AnimationRootMotion.pin_horizontal_root_on_player(animation_player, all_names)
	for loop_name in LOOPING_ANIMATIONS:
		if animation_player.has_animation(loop_name):
			animation_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	for one_shot in ONE_SHOT_GESTURES:
		if animation_player.has_animation(one_shot):
			animation_player.get_animation(one_shot).loop_mode = Animation.LOOP_NONE
	_idle_variants.clear()
	for idle_name in BASE_IDLE_VARIANTS:
		if animation_player.has_animation(idle_name):
			_idle_variants.append(idle_name)
	if _idle_variants.is_empty():
		_idle_variants.append(&"idle")
	_idle_fidgets.clear()
	for fidget_name in IDLE_FIDGET_CANDIDATES:
		if animation_player.has_animation(fidget_name):
			_idle_fidgets.append(fidget_name)
	_schedule_next_idle_fidget()


func _update_idle(delta: float) -> void:
	_idle_hold_timer += delta
	if _is_idle_fidget(current_animation):
		# Action lock held the fidget; once it expires, resume a base idle.
		_play_idle(movement_blend, true)
		return
	if not _is_base_idle(current_animation):
		_play_idle(movement_blend, true)
		return
	if _idle_fidgets.is_empty() or _idle_hold_timer < _next_idle_fidget_at:
		return
	var fidget := _idle_fidgets[randi() % _idle_fidgets.size()]
	_play(String(fidget), movement_blend)
	var fidget_length := 4.0
	if animation_player.has_animation(fidget):
		fidget_length = minf(animation_player.get_animation(fidget).length, 5.5)
	_action_lock = fidget_length
	_schedule_next_idle_fidget()


func _play_idle(blend: float, force_new_variant: bool = false) -> void:
	if _idle_variants.is_empty():
		_play("idle", blend)
		return
	if force_new_variant or not _is_base_idle(current_animation):
		_idle_variant_index = (_idle_variant_index + 1) % _idle_variants.size()
		_idle_hold_timer = 0.0
	_play(String(_idle_variants[_idle_variant_index]), blend)


func _schedule_next_idle_fidget() -> void:
	_idle_hold_timer = 0.0
	_next_idle_fidget_at = randf_range(idle_fidget_min_seconds, idle_fidget_max_seconds)


func _is_base_idle(animation_name: String) -> bool:
	return StringName(animation_name) in _idle_variants


func _is_idle_fidget(animation_name: String) -> bool:
	return StringName(animation_name) in _idle_fidgets


func has_idle_variants() -> bool:
	return _idle_variants.size() > 1 or not _idle_fidgets.is_empty()


func has_gesture_library() -> bool:
	if not animation_player:
		return false
	for required in [&"talk", &"yes", &"no", &"wave"]:
		if not animation_player.has_animation(required):
			return false
	return true


func play_gesture(gesture: StringName) -> void:
	## One-shot social / dialogue clip. Locomotion resumes after action lock.
	if not animation_player:
		return
	var resolved := _resolve_gesture(gesture)
	if resolved == &"" or not animation_player.has_animation(resolved):
		return
	_play_action(String(resolved), 1.0)


func play_reaction(kind: StringName) -> void:
	match kind:
		&"talk", &"explain":
			play_gesture(&"talk")
		&"approve", &"yes", &"accept":
			play_gesture(&"yes")
		&"refuse", &"no", &"warn":
			play_gesture(&"no")
		&"greet", &"hello", &"wave":
			play_gesture(&"wave")
		&"salute", &"navy":
			play_gesture(&"salute")
		&"bow", &"respect":
			play_gesture(&"bow")
		&"angry", &"threat":
			play_gesture(&"gesture_angry")
		&"cocky", &"boast":
			play_gesture(&"gesture_cocky")
		&"dismiss":
			play_gesture(&"gesture_dismiss")
		&"happy", &"celebrate":
			play_gesture(&"gesture_happy")
		&"sigh", &"relief":
			play_gesture(&"sigh")
		&"yell", &"shout":
			play_gesture(&"yell")
		&"look_away":
			play_gesture(&"look_away")
		_:
			play_gesture(&"talk")


func _resolve_gesture(gesture: StringName) -> StringName:
	if animation_player and animation_player.has_animation(gesture):
		return gesture
	match gesture:
		&"Talking", &"Talk":
			return &"talk"
		&"Agree", &"Agreeing", &"Yes":
			return &"yes"
		&"No", &"Refuse":
			return &"no"
		&"Wave", &"Waving", &"Hello":
			return &"wave"
		&"Bow", &"FormalBow":
			return &"bow"
		&"Salute":
			return &"salute"
		&"Yell", &"Yelling":
			return &"yell"
		_:
			return &""


func _play(animation_name: String, blend: float) -> void:
	if current_animation == animation_name or not animation_player.has_animation(animation_name):
		return
	animation_player.speed_scale = 1.0
	animation_player.play(animation_name, blend)
	current_animation = animation_name


func _play_locomotion(
	animation_name: String,
	blend: float,
	planar_speed: float,
	reference_speed: float
) -> void:
	if not animation_player.has_animation(animation_name):
		return
	# Keep cadence close to 1× so Mixamo foot plants stay readable. Extreme
	# speed_scale values make the loop hitch read as a backwards hop.
	var speed_scale := clampf(planar_speed / maxf(reference_speed, 0.1), 0.75, 1.35)
	if current_animation != animation_name or not animation_player.is_playing():
		animation_player.play(animation_name, blend)
		current_animation = animation_name
	animation_player.speed_scale = speed_scale


## Sets him to work at a clip, with its tool in his hands, turned toward a point.
func play_activity(animation_name: String, toward: Vector3, speed: float = 1.0) -> void:
	stop_activity()
	activity = animation_name
	_activity_toward = toward
	_activity_settle = ACTIVITY_SETTLE
	_action_lock = 0.0
	if ACTIVITY_TOOLS.has(animation_name):
		_set_weapon_models_visible(false)
		held_tool.take(ACTIVITY_TOOLS[animation_name])
	current_animation = animation_name
	animation_player.speed_scale = 1.0
	animation_player.play(animation_name, ACTIVITY_BLEND, speed)


func drinking() -> bool:
	return activity == "deck/drink" or activity == "deck/sit_drink"


func take_drink(seat: Transform3D, seated: bool) -> void:
	var clip := "deck/sit_drink" if seated else "deck/drink"
	if not animation_player.has_animation(clip) or player._is_dead or player.is_in_water():
		return
	var model := player.get_node("Model") as Node3D
	play_activity(clip, player.global_position, 1.35)
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.step_lag = Vector3.ZERO
	model.position = Vector3.ZERO
	_before_drink = model.transform
	_stool_pose = seat
	if seated:
		model.global_transform = seat
	_set_weapon_models_visible(false)
	_tankard = preload("res://src/player/Tankard.gd").attach(model, animation_player, seated)
	animation_player.seek(0.65 if seated else 2.0, true)


func finish_drink() -> void:
	if drinking():
		stop_activity()


func stop_activity() -> void:
	if activity.is_empty():
		return
	if drinking():
		(player.get_node("Model") as Node3D).transform = _before_drink
		if _tankard:
			_tankard.free()
			_tankard = null
	activity = ""
	current_animation = ""
	held_tool.drop()
	_set_weapon_models_visible(true)


func _update_activity(delta: float) -> void:
	_activity_settle -= delta
	var moving := Vector2(player.velocity.x, player.velocity.z).length() >= 0.15
	if player._is_dead or player.is_in_water() or player.is_blocking() or (moving and _activity_settle <= 0.0):
		stop_activity()
		return
	if drinking():
		# The capsule stays on walkable ground so exiting, saving and falling
		# never strand the player in solid furniture.
		if activity == "deck/sit_drink":
			(player.get_node("Model") as Node3D).global_transform = _stool_pose
		if not animation_player.is_playing():
			if _tankard:
				_tankard.free()
				_tankard = null
			_play("deck/sit" if activity == "deck/sit_drink" else "idle", ACTIVITY_BLEND)
		return
	var toward := _activity_toward - player.global_position
	player._face_movement(Vector3(toward.x, 0.0, toward.z), delta, ACTIVITY_TURN_SPEED)
	# Only the fishing clips end; between them he waits for a bite.
	if not animation_player.is_playing():
		_play("fish_idle", ACTIVITY_BLEND)


func _play_action(animation_name: String, speed: float = 1.0) -> void:
	if not animation_player or not animation_player.has_animation(animation_name):
		return
	stop_activity()
	current_animation = ""
	animation_player.speed_scale = 1.0
	animation_player.play(animation_name, airborne_blend, speed)
	current_animation = animation_name
	_action_lock = animation_player.get_animation(animation_name).length / speed


func _find_animation_player(node: Node) -> AnimationPlayer:
	if not node:
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var result := _find_animation_player(child)
		if result:
			return result
	return null


func _apply_character_material(node: Node) -> void:
	if not node:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = CHARACTER_MATERIAL
	for child in node.get_children():
		_apply_character_material(child)


func _find_skeleton(node: Node) -> Skeleton3D:
	if not node:
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var result := _find_skeleton(child)
		if result:
			return result
	return null


func _attach_pistol() -> void:
	var skeleton := _find_skeleton(player.get_node_or_null("Model"))
	if not skeleton:
		push_error("Cannot attach pistol: animated model has no Skeleton3D")
		return
	pistol_attachment = BoneAttachment3D.new()
	pistol_attachment.name = "PistolAttachment"
	pistol_attachment.bone_name = "Hand_R"
	skeleton.add_child(pistol_attachment)
	pistol_model = PISTOL_SCENE.instantiate() as Node3D
	pistol_model.name = "EquippedPistol"
	WeaponGrip.align_firearm(pistol_model)
	_remove_static_bodies(pistol_model)
	pistol_model.visible = false
	pistol_attachment.add_child(pistol_model)
	left_pistol_attachment = BoneAttachment3D.new()
	left_pistol_attachment.name = "LeftPistolAttachment"
	left_pistol_attachment.bone_name = "Hand_L"
	skeleton.add_child(left_pistol_attachment)
	left_pistol_model = PISTOL_SCENE.instantiate() as Node3D
	left_pistol_model.name = "EquippedLeftPistol"
	WeaponGrip.align_firearm(left_pistol_model, true)
	_remove_static_bodies(left_pistol_model)
	left_pistol_model.visible = false
	left_pistol_attachment.add_child(left_pistol_model)
	WeaponGrip.close_fist_on(skeleton, pistol_attachment, animation_player)
	WeaponGrip.close_fist_on(skeleton, left_pistol_attachment, animation_player,
			WeaponGrip.OFF_HAND_BONE)


func _attach_sword() -> void:
	var skeleton := _find_skeleton(player.get_node_or_null("Model"))
	if not skeleton:
		push_error("Cannot attach sword: animated model has no Skeleton3D")
		return
	sword_attachment = BoneAttachment3D.new()
	sword_attachment.name = "SwordAttachment"
	sword_attachment.bone_name = "Hand_R"
	skeleton.add_child(sword_attachment)
	sword_model = SWORD_SCENE.instantiate() as Node3D
	sword_model.name = "EquippedCutlass"
	WeaponGrip.align_blade(sword_model)
	_remove_static_bodies(sword_model)
	_attach_sword_trail()
	sword_model.visible = false
	sword_attachment.add_child(sword_model)
	WeaponGrip.close_fist_on(skeleton, sword_attachment, animation_player)


func _attach_sword_trail() -> void:
	# The blade runs along the model's local +Y, so the ribbon's width axis (local X) is turned onto it.
	var blade := sword_model as MeshInstance3D
	var blade_length: float = blade.get_aabb().end.y if blade and blade.mesh else 0.8
	# Only the outer third draws; a full-length ribbon hid the player behind a white sheet.
	var streak_width: float = blade_length * 0.35
	_sword_trail = TRAIL_RIBBON.build(streak_width, 0.18, Color(0.9, 0.95, 1.0, 0.5))
	_sword_trail.name = "SwordTrail"
	_sword_trail.mesh_alignment = Trail3D.MESH_ALIGNMENT_LOCAL
	_sword_trail.min_section_length = 0.05
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.0))
	_sword_trail.width_curve = taper
	_sword_trail.position = Vector3(0.0, blade_length - streak_width * 0.5, 0.0)
	_sword_trail.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_sword_trail.emitting = false
	sword_model.add_child(_sword_trail)


func _update_sword_trail() -> void:
	# A jump this long in one frame is a teleport (boarding, stepping off a ship).
	var jumped := player.global_position.distance_to(_sword_trail_from) > SWORD_TRAIL_MAX_STEP
	_sword_trail_from = player.global_position
	if is_instance_valid(_sword_trail):
		if jumped:
			_sword_trail.clear()
		_sword_trail.emitting = not jumped and sword_equipped and _action_lock > 0.0 and current_animation in SWORD_SLASHES


func _attach_rifle() -> void:
	var skeleton := _find_skeleton(player.get_node_or_null("Model"))
	if not skeleton:
		push_error("Cannot attach rifle: animated model has no Skeleton3D")
		return
	rifle_attachment = BoneAttachment3D.new()
	rifle_attachment.name = "RifleAttachment"
	rifle_attachment.bone_name = "Hand_R"
	skeleton.add_child(rifle_attachment)
	rifle_model = RIFLE_SCENE.instantiate() as Node3D
	rifle_model.name = "EquippedRifle"
	WeaponGrip.align_firearm(rifle_model)
	_remove_static_bodies(rifle_model)
	rifle_model.visible = false
	rifle_attachment.add_child(rifle_model)
	WeaponGrip.close_fist_on(skeleton, rifle_attachment, animation_player)


func _remove_static_bodies(node: Node) -> void:
	for child in node.get_children():
		if child is StaticBody3D:
			child.free()
		else:
			_remove_static_bodies(child)


func _set_weapon_models_visible(visible_for_equipped_weapon: bool) -> void:
	if pistol_model:
		pistol_model.visible = visible_for_equipped_weapon and pistol_equipped
	if left_pistol_model:
		left_pistol_model.visible = visible_for_equipped_weapon and dual_pistol_equipped
	if sword_model:
		sword_model.visible = visible_for_equipped_weapon and sword_equipped
	if rifle_model:
		rifle_model.visible = visible_for_equipped_weapon and rifle_equipped
