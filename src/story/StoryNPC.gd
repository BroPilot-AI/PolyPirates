class_name StoryNPC
extends Node3D

const IDLE_ANIMATION := &"Idle"
const WALK_ANIMATION := &"Walk"
const RUN_ANIMATION := &"Run"
const SYNTY_CHARACTER_MATERIAL := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Characters_Material_01_A_mat.tres")
const IN_PLACE_ANIMATIONS: Array[StringName] = [
	&"Idle", &"Idle2", &"Idle3", &"Stand", &"WeightShift",
	&"Walk", &"Run", &"StrafeLeft", &"StrafeRight",
	&"StrafeWalkLeft", &"StrafeWalkRight",
]
const ONE_SHOT_GESTURES: Array[StringName] = [
	&"Greeting", &"Wave", &"Talk", &"Talk2", &"TalkSit", &"Yes", &"No", &"HandRaise",
	&"Pray", &"Capoeira", &"Defeated", &"Dance",
	&"Salute", &"Bow", &"Yell", &"Ack", &"Angry", &"Annoyed", &"Cocky",
	&"Dismiss", &"Happy", &"YesNod", &"LookAway", &"Sigh", &"NoThoughtful",
]
# No "Idle3": on the male rig it is a crouched fighting stance.
# No "Stand": on the female rig it is one frame of a running stride.
const IDLE_VARIANT_CANDIDATES: Array[StringName] = [
	&"Idle", &"Idle2", &"WeightShift",
]
# No "Pray": it drops to a kneel, which reads wrong for someone standing in a street.
const AMBIENT_FIDGET_CANDIDATES: Array[StringName] = [
	&"HandRaise", &"Yes", &"Greeting", &"Wave",
	&"Ack", &"Cocky", &"Sigh", &"LookAway", &"Happy",
]
## The upright cylinder the arms sweep: how far in front it stands, its radius,
## its foot and its top. The other gestures stay inside the body's own room.
const GESTURE_ROOM: Dictionary = {
	&"HandRaise": [0.23, 0.55, 0.5, 2.2],
	&"Greeting": [0.3, 0.6, 1.4, 1.8],
	&"Wave": [0.3, 0.6, 1.4, 1.8],
	&"Cocky": [0.0, 0.7, 0.5, 1.0],
	&"Happy": [0.23, 0.47, 0.7, 1.1],
	&"Talk": [0.25, 0.6, 0.9, 1.5],
}

@onready var model: Node3D = $Model
@onready var prompt: Label3D = $Prompt

var animation_player: AnimationPlayer
## The visible world (VisibleSolids), once this person has been settled in it.
var solids
var uses_authentic_character_mesh: bool = false
var character_source: StringName = &"synty_female_pirate_01"
var procedural_idle_skeleton: Skeleton3D
var _left_shoulder: int = -1
var _right_shoulder: int = -1
var _spine: int = -1
var _left_leg: int = -1
var _right_leg: int = -1
var _idle_variants: Array[StringName] = []
var _ambient_fidgets: Array[StringName] = []
var _idle_hold_timer: float = 0.0
var _next_ambient_fidget_at: float = 8.0
var _busy_with_gesture: bool = false
var _is_walking: bool = false
## Only the rig sleeps. The actor, its route and its interactions stay live.
static var animate_distant := false
var _rig_asleep := false
var _distance_check := 0.5
var _prompt_wanted: bool = false
@export var walk_reference_speed: float = 1.5
@export var run_reference_speed: float = 3.3
@export var ambient_fidget_min_seconds: float = 7.0
@export var ambient_fidget_max_seconds: float = 16.0
@export var enable_ambient_fidgets: bool = true


func _ready() -> void:
	uses_authentic_character_mesh = _find_mesh(model) != null
	_apply_identity_material()
	animation_player = _find_animation_player(model)
	if animation_player == null or not animation_player.has_animation(IDLE_ANIMATION):
		_apply_relaxed_idle_pose()
		return
	for loop_name in IN_PLACE_ANIMATIONS:
		if animation_player.has_animation(loop_name):
			animation_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	for one_shot in ONE_SHOT_GESTURES:
		if animation_player.has_animation(one_shot):
			animation_player.get_animation(one_shot).loop_mode = Animation.LOOP_NONE
	# Short Mixamo hold poses need length so LOOP_LINEAR does not fire finished instantly.
	if animation_player.has_animation(&"Stand"):
		var stand := animation_player.get_animation(&"Stand")
		if stand.length < 0.5:
			stand.length = 2.5
		stand.loop_mode = Animation.LOOP_LINEAR
	var all_names: Array = []
	for animation_name in animation_player.get_animation_list():
		all_names.append(animation_name)
	AnimationRootMotion.pin_horizontal_root_on_player(animation_player, all_names)
	_idle_variants.clear()
	for idle_name in IDLE_VARIANT_CANDIDATES:
		if animation_player.has_animation(idle_name):
			_idle_variants.append(idle_name)
	if _idle_variants.is_empty():
		_idle_variants.append(IDLE_ANIMATION)
	_ambient_fidgets.clear()
	for fidget in AMBIENT_FIDGET_CANDIDATES:
		if animation_player.has_animation(fidget):
			_ambient_fidgets.append(fidget)
	animation_player.animation_finished.connect(_on_animation_finished)
	_play_idle(true)
	_schedule_next_ambient_fidget()


func _process(delta: float) -> void:
	_distance_check -= delta
	if _distance_check <= 0.0:
		_distance_check = 0.2
		var camera := get_viewport().get_camera_3d()
		if camera and animation_player:
			var distance := global_position.distance_squared_to(camera.global_position)
			var far := not animate_distant and distance > (140.0 * 140.0 if _rig_asleep else 160.0 * 160.0)
			if far != _rig_asleep:
				_rig_asleep = far
				animation_player.active = not far
				model.visible = not far
	if _prompt_wanted:
		prompt.visible = not _is_dialogue_open()
	if _rig_asleep or not enable_ambient_fidgets or animation_player == null or _is_walking or _busy_with_gesture:
		return
	if not _is_base_idle(StringName(animation_player.current_animation)):
		return
	_idle_hold_timer += delta
	if _ambient_fidgets.is_empty() or _idle_hold_timer < _next_ambient_fidget_at:
		return
	var fidget := _ambient_fidgets[randi() % _ambient_fidgets.size()]
	play_dialogue_gesture(fidget)
	_schedule_next_ambient_fidget()


func set_interaction_available(available: bool) -> void:
	_prompt_wanted = available
	prompt.visible = available and not _is_dialogue_open()


func _is_dialogue_open() -> bool:
	return is_inside_tree() and DialoguePanel.is_any_open(get_tree())


func is_idle_animation_playing() -> bool:
	if animation_player == null or not animation_player.is_playing():
		return false
	return _is_base_idle(StringName(animation_player.current_animation))


## Measured on the live pose: both arms hang, where a T-pose holds them level.
func has_relaxed_idle_pose() -> bool:
	var skeleton := _find_skeleton(model)
	if skeleton == null:
		return false
	for side in ["L", "R"]:
		var arm := skeleton.find_bone("UpperArm_" + side)
		if arm < 0:
			arm = skeleton.find_bone("Shoulder_" + side)
		var hand := skeleton.find_bone("Hand_" + side)
		if arm < 0 or hand < 0:
			return false
		var reach := skeleton.global_basis * (skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_pose(arm).origin)
		if reach.angle_to(Vector3.DOWN) > deg_to_rad(40.0):
			return false
	return true


func set_walking(walking: bool, planar_speed: float = -1.0) -> void:
	if animation_player == null:
		return
	if not walking and not _is_walking:
		return
	_is_walking = walking
	if not walking:
		animation_player.speed_scale = 1.0
		_busy_with_gesture = false
		_play_idle(false)
		return
	_busy_with_gesture = false
	var requested := WALK_ANIMATION
	if planar_speed > walk_reference_speed * 1.35 and animation_player.has_animation(RUN_ANIMATION):
		requested = RUN_ANIMATION
	if not animation_player.has_animation(requested):
		return
	var reference := run_reference_speed if requested == RUN_ANIMATION else walk_reference_speed
	var speed := planar_speed if planar_speed > 0.0 else reference
	var speed_scale := clampf(speed / maxf(reference, 0.1), 0.7, 1.8)
	if animation_player.current_animation != requested:
		animation_player.play(requested, 0.18)
	animation_player.speed_scale = speed_scale


func has_textured_synty_material() -> bool:
	var mesh_instance := _find_mesh(model)
	if mesh_instance == null or mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
		return false
	var material := mesh_instance.get_active_material(0) as StandardMaterial3D
	return material != null and material.albedo_texture != null


func play_dialogue_gesture(gesture: StringName) -> void:
	if animation_player == null:
		return
	var resolved := _resolve_gesture_name(gesture)
	if resolved == &"" or not animation_player.has_animation(resolved):
		return
	if not _has_room_for(resolved):
		# A nod keeps the hands down, but it would say yes to a refusal.
		if gesture == &"No":
			return
		resolved = &"Yes"
	_busy_with_gesture = true
	_is_walking = false
	animation_player.speed_scale = 1.0
	animation_player.play(resolved, 0.15)


## False if the arms would reach into a wall, a roof edge or a stall.
func _has_room_for(gesture: StringName) -> bool:
	if solids == null or not GESTURE_ROOM.has(gesture):
		return true
	var room: Array = GESTURE_ROOM[gesture]
	var middle: Vector3 = global_position + model.global_basis.z.normalized() * room[0]
	return solids.blocker_at(middle, room[1], room[3], room[2]) == null


func play_reaction(kind: StringName) -> void:
	## High-level mood API for story directors.
	match kind:
		&"warm", &"approve", &"accept":
			play_dialogue_gesture(&"Yes")
		&"cold", &"refuse", &"warn":
			play_dialogue_gesture(&"No")
		&"greet", &"hello":
			play_dialogue_gesture(&"Greeting")
		&"talk", &"explain":
			play_dialogue_gesture(&"Talk")
		&"solemn", &"pray", &"mourn":
			play_dialogue_gesture(&"Pray")
		&"defeated", &"hurt", &"exhausted":
			play_dialogue_gesture(&"Defeated")
		&"show_off", &"celebrate":
			if animation_player and animation_player.has_animation(&"Capoeira"):
				play_dialogue_gesture(&"Capoeira")
			elif animation_player and animation_player.has_animation(&"Dance"):
				play_dialogue_gesture(&"Dance")
			else:
				play_dialogue_gesture(&"HandRaise")
		&"dance":
			play_dialogue_gesture(&"Dance")
		_:
			play_dialogue_gesture(&"Talk")


func has_dialogue_gesture(gesture: StringName) -> bool:
	if animation_player == null:
		return false
	return _resolve_gesture_name(gesture) != &""


func has_mara_gesture_library() -> bool:
	if animation_player == null:
		return false
	for gesture in [&"Greeting", &"Talk", &"Yes", &"No"]:
		if not animation_player.has_animation(gesture):
			return false
	return true


func has_male_npc_gesture_library() -> bool:
	if animation_player == null:
		return false
	for gesture in [&"Idle", &"Walk", &"Talk", &"Wave", &"Yes", &"No"]:
		if not animation_player.has_animation(gesture):
			return false
	return true


func _resolve_gesture_name(gesture: StringName) -> StringName:
	if animation_player == null:
		return &""
	# The female rig's "No" doubles over at the waist. Only that rig has "TalkSit".
	if gesture == &"No" and animation_player.has_animation(&"TalkSit"):
		return &"Talk"
	if animation_player.has_animation(gesture):
		return gesture
	match gesture:
		&"Wave", &"Hello", &"Waving":
			if animation_player.has_animation(&"Wave"):
				return &"Wave"
			return &"Greeting" if animation_player.has_animation(&"Greeting") else &""
		&"Greeting":
			if animation_player.has_animation(&"Greeting"):
				return &"Greeting"
			return &"Wave" if animation_player.has_animation(&"Wave") else &""
		&"Agree", &"Agreeing":
			return &"Yes" if animation_player.has_animation(&"Yes") else &""
		&"Talking":
			return &"Talk" if animation_player.has_animation(&"Talk") else &""
		&"Praying":
			return &"Pray" if animation_player.has_animation(&"Pray") else &""
		&"Rumba", &"RumbaDancing":
			return &"Dance" if animation_player.has_animation(&"Dance") else &""
		&"StandingPose", &"StandPose":
			return &"Idle" if animation_player.has_animation(&"Idle") else &""
		&"Salute", &"Bow", &"Yell", &"Ack", &"Angry", &"Cocky", &"Dismiss", &"Happy", &"Sigh":
			return gesture if animation_player.has_animation(gesture) else &""
		_:
			return &""


func _play_idle(force_new_variant: bool) -> void:
	if animation_player == null or _idle_variants.is_empty():
		return
	var pick := _idle_variants[0]
	if force_new_variant or not _is_base_idle(StringName(animation_player.current_animation)):
		pick = _idle_variants[randi() % _idle_variants.size()]
	elif _is_base_idle(StringName(animation_player.current_animation)):
		return
	animation_player.speed_scale = 1.0
	animation_player.play(pick, 0.18)
	_idle_hold_timer = 0.0


func _is_base_idle(animation_name: StringName) -> bool:
	return animation_name in _idle_variants


func _schedule_next_ambient_fidget() -> void:
	_idle_hold_timer = 0.0
	_next_ambient_fidget_at = randf_range(ambient_fidget_min_seconds, ambient_fidget_max_seconds)


func _on_animation_finished(animation_name: StringName) -> void:
	if _is_base_idle(animation_name):
		return
	if animation_name == WALK_ANIMATION or animation_name == RUN_ANIMATION:
		return
	_busy_with_gesture = false
	if _is_walking:
		return
	_play_idle(true)


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found:
			return found
	return null


func _apply_identity_material() -> void:
	var material: Material = SYNTY_CHARACTER_MATERIAL
	var source := String(character_source)
	if not source.is_empty():
		var skin_path := "res://Assets/PolygonPirates/Models/Characters/extracted/%s_skin.tres" % source
		if ResourceLoader.exists(skin_path):
			var skin := load(skin_path) as Material
			if skin != null:
				material = skin
	_apply_material_override(model, material)


func _apply_material_override(node: Node, material: Material) -> void:
	if node is MeshInstance3D and not node.has_meta(SyntyRetarget.OWN_MATERIAL):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh:
			for surface_index in mesh_instance.mesh.get_surface_count():
				mesh_instance.set_surface_override_material(surface_index, material)
	for child in node.get_children():
		_apply_material_override(child, material)


func _apply_synty_character_material(node: Node) -> void:
	_apply_material_override(node, SYNTY_CHARACTER_MATERIAL)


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


func _apply_relaxed_idle_pose() -> void:
	procedural_idle_skeleton = _find_skeleton(model)
	if procedural_idle_skeleton == null:
		return
	_left_shoulder = procedural_idle_skeleton.find_bone("Shoulder_L")
	_right_shoulder = procedural_idle_skeleton.find_bone("Shoulder_R")
	_spine = procedural_idle_skeleton.find_bone("Spine_03")
	_left_leg = procedural_idle_skeleton.find_bone("UpperLeg_L")
	_right_leg = procedural_idle_skeleton.find_bone("UpperLeg_R")
	if _left_shoulder >= 0:
		procedural_idle_skeleton.set_bone_pose_rotation(_left_shoulder, Quaternion(Vector3.FORWARD, 1.12))
	if _right_shoulder >= 0:
		procedural_idle_skeleton.set_bone_pose_rotation(_right_shoulder, Quaternion(Vector3.FORWARD, 1.12))
	procedural_idle_skeleton.force_update_all_bone_transforms()
	if animation_player == null:
		return
	var library: AnimationLibrary
	if animation_player.has_animation_library(&""):
		library = animation_player.get_animation_library(&"")
	else:
		library = AnimationLibrary.new()
		animation_player.add_animation_library(&"", library)
	var idle := Animation.new()
	idle.length = 2.0
	idle.loop_mode = Animation.LOOP_LINEAR
	_add_bone_rotation_track(idle, "Shoulder_L", Quaternion(Vector3.FORWARD, 1.12), Quaternion(Vector3.FORWARD, 1.10), idle.length)
	_add_bone_rotation_track(idle, "Shoulder_R", Quaternion(Vector3.FORWARD, 1.12), Quaternion(Vector3.FORWARD, 1.10), idle.length)
	_add_bone_rotation_track(idle, "Spine_03", Quaternion(Vector3.FORWARD, -0.018), Quaternion(Vector3.FORWARD, 0.018), idle.length)
	if library.has_animation(IDLE_ANIMATION):
		library.remove_animation(IDLE_ANIMATION)
	library.add_animation(IDLE_ANIMATION, idle)
	var walk := Animation.new()
	walk.length = 0.9
	walk.loop_mode = Animation.LOOP_LINEAR
	var arm_down := Quaternion(Vector3.FORWARD, 1.12)
	_add_bone_rotation_track(walk, "Shoulder_L", arm_down * Quaternion(Vector3.RIGHT, 0.28), arm_down * Quaternion(Vector3.RIGHT, -0.28), walk.length)
	_add_bone_rotation_track(walk, "Shoulder_R", arm_down * Quaternion(Vector3.RIGHT, -0.28), arm_down * Quaternion(Vector3.RIGHT, 0.28), walk.length)
	_add_bone_rotation_track(walk, "UpperLeg_L", Quaternion(Vector3.RIGHT, -0.34), Quaternion(Vector3.RIGHT, 0.34), walk.length)
	_add_bone_rotation_track(walk, "UpperLeg_R", Quaternion(Vector3.RIGHT, 0.34), Quaternion(Vector3.RIGHT, -0.34), walk.length)
	if library.has_animation(&"Walk"):
		library.remove_animation(&"Walk")
	library.add_animation(&"Walk", walk)
	animation_player.play(IDLE_ANIMATION)


func _add_bone_rotation_track(animation: Animation, bone_name: String, first: Quaternion, second: Quaternion, duration: float) -> void:
	if procedural_idle_skeleton.find_bone(bone_name) < 0:
		return
	var track := animation.add_track(Animation.TYPE_ROTATION_3D)
	var animation_root := animation_player.get_node(animation_player.root_node)
	var skeleton_path := String(animation_root.get_path_to(procedural_idle_skeleton))
	animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone_name]))
	animation.rotation_track_insert_key(track, 0.0, first)
	animation.rotation_track_insert_key(track, duration * 0.5, second)
	animation.rotation_track_insert_key(track, duration, first)
