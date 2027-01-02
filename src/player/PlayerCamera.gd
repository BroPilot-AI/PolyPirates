class_name PlayerCamera extends Node3D

const VisibleSolids := preload("res://src/world/VisibleSolids.gd")
## Pressed against a wall the camera ends up inside the captain; closer than the
## first distance his body is not drawn, beyond the second it is drawn again.
const BODY_HIDE_DISTANCE := 0.9
const BODY_SHOW_DISTANCE := 1.1

@export var mouse_sensitivity: float = 0.002
@export var joy_look_speed: float = 2.6
@export var zoom_min: float = 2.0
@export var zoom_max: float = 15.0
@export var zoom_speed: float = 1.0
@export var orbit_speed: float = 5.0
@export var follow_height: float = 1.35

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var current_zoom: float = 5.5
var _sailing_view: bool = false
var _sailing_hull: CollisionObject3D
var _anchor_tick := -1
var _previous_anchor := Vector3.ZERO
var _current_anchor := Vector3.ZERO
var _ship_visuals: Dictionary[Node3D, Transform3D] = {}
var _visuals_dirty := false
var _captain_model: Node3D
var _previous_pose := Transform3D.IDENTITY
var _current_pose := Transform3D.IDENTITY
var _excluded_hull_rid: RID
var _orbit_yaw: float = 0.0
var _follow_offset := Vector3(0.0, 1.35, 0.0)
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _shake_duration: float = 0.18
## Meshes hidden for a close camera, each with its own shadow setting.
var _hidden_body: Dictionary = {}
var _cinematic_target: Node3D
var _cinematic_until_msec: int = 0
var _cinematic_saved_zoom: float = 5.5


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	# Follow player in world space so body facing never yaws the camera.
	top_level = true
	_follow_offset = Vector3(0.0, follow_height, 0.0)
	_orbit_yaw = global_rotation.y
	_apply_settings_sensitivity()
	# Many walls stop nobody or stand off their collision boxes; the camera needs their true shape.
	spring_arm.collision_mask |= VisibleSolids.CAMERA_LAYER
	# Event-driven juice lives on FeelPass autoload; this node owns add_shake.


func _apply_settings_sensitivity() -> void:
	mouse_sensitivity = GameSettings.get_effective_mouse_sensitivity()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := GameSettings.get_effective_mouse_sensitivity()
		var invert := -1.0 if GameSettings.invert_y else 1.0
		# Not `relative`: that shrinks as the screens are shown larger (SettingsService).
		_orbit_yaw -= event.screen_relative.x * sens
		spring_arm.rotation.x -= event.screen_relative.y * sens * invert
		spring_arm.rotation.x = clampf(spring_arm.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))


func _unhandled_input(event: InputEvent) -> void:
	# Pause is owned by PauseMenu (process always). Do not free the cursor here
	# or it fights the real pause UI.
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE and not (owner as Player)._is_dead:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			current_zoom = maxf(current_zoom - zoom_speed, zoom_min)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			current_zoom = minf(current_zoom + zoom_speed, zoom_max)


func _process(delta: float) -> void:
	_apply_joy_look(delta)
	_tick_cinematic_focus(delta)
	var player := owner as Player
	var shake_offset := _tick_shake(delta)
	if is_instance_valid(player):
		var anchor := _get_follow_anchor(player)
		if _sailing_view and is_instance_valid(_sailing_hull):
			anchor = _sailing_anchor(anchor, Engine.get_physics_frames(), Engine.get_physics_interpolation_fraction())
		global_position = anchor + shake_offset
		global_rotation = Vector3(0.0, _orbit_yaw, 0.0)
	elif is_instance_valid(camera):
		camera.position = shake_offset
	spring_arm.spring_length = lerpf(spring_arm.spring_length, current_zoom, minf(orbit_speed * delta, 1.0))
	if is_instance_valid(player):
		update_body_visibility(player, spring_arm.get_hit_length())


func update_body_visibility(player: Node3D, camera_distance: float) -> void:
	var hidden := not _hidden_body.is_empty()
	var limit := BODY_SHOW_DISTANCE if hidden else BODY_HIDE_DISTANCE
	var hide := camera_distance < limit and not _sailing_view
	if hide == hidden:
		return
	if hide:
		for mesh: GeometryInstance3D in player.get_node("Model").find_children("*", "GeometryInstance3D", true, false):
			_hidden_body[mesh] = mesh.cast_shadow
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		return
	for mesh in _hidden_body:
		if is_instance_valid(mesh):
			mesh.cast_shadow = _hidden_body[mesh]
	_hidden_body.clear()


func add_shake(strength: float = 0.12, duration: float = 0.18) -> void:
	if not GameSettings.camera_shake:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, duration)
	_shake_duration = maxf(duration, 0.05)


func begin_cinematic_focus(target: Node3D, duration: float = 0.46) -> void:
	if not is_instance_valid(target):
		return
	_cinematic_target = target
	_cinematic_until_msec = Time.get_ticks_msec() + maxi(int(duration * 1000.0), 80)
	_cinematic_saved_zoom = current_zoom
	current_zoom = clampf(8.5 if _sailing_view else 4.2, zoom_min, zoom_max)
	add_shake(0.2, duration)


func snap_to_target(target_position: Vector3, pitch_degrees: float = -18.0) -> void:
	_anchor_tick = -1
	# Deterministic framing hook used by authored reveals and visual QA. The
	# camera pivot is top-level, so rotating the player alone cannot aim it.
	var player := owner as Player
	if is_instance_valid(player):
		# Teleports and boarding can call this before the next _process tick.
		# Aim from the new anchor, never from the previous island/ship position.
		global_position = _get_follow_anchor(player)
	var direction := global_position.direction_to(target_position)
	_orbit_yaw = atan2(-direction.x, -direction.z)
	spring_arm.rotation.x = deg_to_rad(clampf(pitch_degrees, -55.0, 35.0))


func _tick_cinematic_focus(delta: float) -> void:
	if _cinematic_until_msec <= 0:
		return
	if Time.get_ticks_msec() >= _cinematic_until_msec or not is_instance_valid(_cinematic_target):
		_cinematic_target = null
		_cinematic_until_msec = 0
		current_zoom = _cinematic_saved_zoom
		return
	var direction := global_position.direction_to(_cinematic_target.global_position)
	var desired_yaw := atan2(-direction.x, -direction.z)
	_orbit_yaw = lerp_angle(_orbit_yaw, desired_yaw, clampf(delta * 9.0, 0.0, 1.0))
	var horizontal := Vector2(direction.x, direction.z).length()
	var desired_pitch := -atan2(direction.y, maxf(horizontal, 0.01))
	spring_arm.rotation.x = lerpf(spring_arm.rotation.x, clampf(desired_pitch, deg_to_rad(-55.0), deg_to_rad(35.0)), clampf(delta * 7.0, 0.0, 1.0))


func _tick_shake(delta: float) -> Vector3:
	if not GameSettings.camera_shake:
		_shake_time = 0.0
	if _shake_time <= 0.0:
		_shake_strength = 0.0
		return Vector3.ZERO
	_shake_time = maxf(_shake_time - delta, 0.0)
	var falloff := clampf(_shake_time / maxf(_shake_duration, 0.05), 0.0, 1.0)
	var mag := _shake_strength * falloff
	return Vector3(randf_range(-mag, mag), randf_range(-mag * 0.6, mag * 0.6), randf_range(-mag, mag))


func _apply_joy_look(delta: float) -> void:
	var look_x := Input.get_axis("look_left", "look_right")
	var look_y := Input.get_axis("look_up", "look_down")
	if absf(look_x) < 0.08 and absf(look_y) < 0.08:
		return
	# A controller can aim without a captured mouse. Menus and conversations
	# still own the controls while the cursor is up.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		var player := owner as Player
		if not player or player._is_dead or player.is_reading() or DialoguePanel.is_any_open(get_tree()):
			return
		var world := player.get_parent() as WorldGame
		if world and world.prize_confrontation_open:
			return
	var sens := joy_look_speed * GameSettings.look_sensitivity
	var invert := -1.0 if GameSettings.invert_y else 1.0
	_orbit_yaw -= look_x * sens * delta
	spring_arm.rotation.x -= look_y * sens * delta * invert
	spring_arm.rotation.x = clampf(spring_arm.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))


func snap_to_combat() -> void:
	current_zoom = zoom_min + 1.0
	spring_arm.rotation.x = deg_to_rad(-15.0)


func snap_to_exploration() -> void:
	current_zoom = 10.0
	spring_arm.rotation.x = deg_to_rad(-30.0)


func set_sailing_mode(enabled: bool, controlled_hull: CollisionObject3D = null) -> void:
	_anchor_tick = -1
	if is_instance_valid(_sailing_hull):
		_sailing_hull.child_order_changed.disconnect(_mark_visuals_dirty)
	for visual in _ship_visuals:
		if is_instance_valid(visual):
			visual.transform = _ship_visuals[visual]
	_ship_visuals.clear()
	if is_instance_valid(_captain_model):
		_captain_model.position = (owner as Player).step_lag
	_captain_model = null
	_sailing_view = enabled
	_sailing_hull = controlled_hull if enabled else null
	if _excluded_hull_rid.is_valid():
		spring_arm.remove_excluded_object(_excluded_hull_rid)
		_excluded_hull_rid = RID()
	if enabled:
		# Raise the anchor above the deck and exclude the controlled rigid body.
		# Otherwise SpringArm3D immediately collapses against the player's own
		# hull and leaves the camera staring into the mast/deck geometry.
		_follow_offset = Vector3(18.0, 16.0, -4.0)
		current_zoom = 15.0
		spring_arm.spring_length = current_zoom
		spring_arm.rotation.x = deg_to_rad(-38.0)
		if is_instance_valid(controlled_hull):
			controlled_hull.child_order_changed.connect(_mark_visuals_dirty)
			_mark_visuals_dirty()
			if owner is Player:
				_captain_model = owner.get_node_or_null("Model") as Node3D
			# Synty bows point local +Z while the camera looks local -Z.
			_orbit_yaw = controlled_hull.global_rotation.y + PI
			_excluded_hull_rid = controlled_hull.get_rid()
			spring_arm.add_excluded_object(_excluded_hull_rid)
	else:
		_follow_offset = Vector3(0.0, follow_height, 0.0)
		current_zoom = 5.5
		spring_arm.spring_length = current_zoom
		spring_arm.rotation.x = deg_to_rad(-18.0)


func is_sailing_view() -> bool:
	return _sailing_view


func get_follow_offset() -> Vector3:
	return _follow_offset


func is_excluding_hull(hull: CollisionObject3D) -> bool:
	return is_instance_valid(hull) and _excluded_hull_rid.is_valid() and _excluded_hull_rid == hull.get_rid()


func _get_follow_anchor(player: Player) -> Vector3:
	if _sailing_view and is_instance_valid(_sailing_hull):
		return player.global_position + Basis(Vector3.UP, _sailing_hull.global_rotation.y) * _follow_offset
	if player.animation_controller and player.animation_controller.activity == "deck/sit_drink":
		return (player.get_node("Model") as Node3D).global_position + _follow_offset + Vector3.DOWN * 0.4
	return player.global_position + player.step_lag + _follow_offset


func _mark_visuals_dirty() -> void:
	_visuals_dirty = true


## Resolve new fittings after setup, once per change. Keep the original
## local pose of every retained visual. Muzzles and colliders stay at physics time.
func _refresh_ship_visuals() -> void:
	var live: Dictionary[Node3D, Transform3D] = {}
	for child in _sailing_hull.get_children():
		var visual := child as Node3D
		if not visual:
			continue
		if visual.is_in_group(&"ship_deck_visual") or visual.name in [
			&"Hull", &"CannonVisuals", &"InstalledModules", &"DamagePresentation",
			&"GunnerCrew", &"PrizeBanner", &"CalmWreckPennant", &"BowWake"]:
			live[visual] = _ship_visuals.get(visual, visual.transform)
	_ship_visuals = live
	_visuals_dirty = false


## Render between helm samples. Keep orbit input and shake at render rate and
## never write the interpolated position back to the player or the rigid body.
func _sailing_anchor(at: Vector3, tick: int, fraction: float) -> Vector3:
	var pose := _sailing_hull.global_transform
	if _anchor_tick < 0 or at.distance_squared_to(_current_anchor) > 4.0:
		# Boarding, warps and checkpoint restores start a new pair of samples.
		_previous_anchor = at
		_current_anchor = at
		_previous_pose = pose
		_current_pose = pose
	elif tick != _anchor_tick:
		# If a frame contained several ticks, only interpolate the last interval.
		var share := 1.0 / maxi(tick - _anchor_tick, 1)
		_previous_anchor = at.lerp(_current_anchor, share)
		_current_anchor = at
		_previous_pose = pose.interpolate_with(_current_pose, share)
		_current_pose = pose
	_anchor_tick = tick
	var weight := clampf(fraction, 0.0, 1.0)
	var drawn := _previous_pose.interpolate_with(_current_pose, weight)
	if _visuals_dirty:
		_refresh_ship_visuals()
	for visual in _ship_visuals:
		if is_instance_valid(visual):
			visual.global_transform = drawn * _ship_visuals[visual]
	if is_instance_valid(_captain_model):
		# The player root is fixed at the real helm and never yaws.
		# A step started just before boarding continues to ease at the helm.
		var captain := owner as Player
		var helm := captain.global_position
		_captain_model.position = captain.step_lag + (drawn * (pose.affine_inverse() * helm) - helm)
	return _previous_anchor.lerp(_current_anchor, weight)
