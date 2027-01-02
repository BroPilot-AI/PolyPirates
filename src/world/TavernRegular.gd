extends Node3D
## Only use furniture that survived the floor, door and keeper clearance checks.
## Keep the first stool available for the captain, even in a one-stool tavern.

const Actions := preload("res://src/player/DeckActions.gd")
const Tankard := preload("res://src/player/Tankard.gd")
const Factory := preload("res://src/story/StoryCharacterFactory.gd")
const POSES := ["deck/sit", "deck/forward", "deck/sit_drink", "deck/lean", "deck/feet_down"]
const REGULARS := ["Character_English_Soldier_01", "Character_Gentleman_01", "Character_Pirate_First_Mate_01"]
const ACTIVE_RANGE := 28.0
const HIP_ABOVE_TOP := 0.10
const SEATED_HIP := 0.55

var _player: Player
var _model: Node3D
var _animator: AnimationPlayer
var _cup: SkeletonModifier3D
var _pose: int
var _time_left := 0.0


static func furnish(entry: Dictionary, player: Player) -> void:
	var building := entry.building as Node3D
	if building.has_node("TavernRegular"):
		return
	var seats: Array[Node3D] = []
	for prop in building.get_node("InteriorDressing").get_children():
		if not prop.is_queued_for_deletion() and prop.scene_file_path.contains("Stool_"):
			seats.append(prop)
	if seats.is_empty():
		return
	entry["stool"] = seats.front()
	if seats.size() < 2 or not ResourceLoader.exists(Actions.LIBRARY):
		return
	var regular := new()
	regular.name = "TavernRegular"
	regular._player = player
	building.add_child(regular)
	regular.global_transform = place(seats[1], building, true)
	var identity := 2 if entry.get("hub", false) else (1 if entry.island_id == &"fortaleza" else 0)
	regular._pose = identity
	regular._model = Factory._build_model_for_character(REGULARS[identity])
	regular.add_child(regular._model)
	regular._model.rotation = Vector3.ZERO
	regular._animator = regular._model.find_children("*", "AnimationPlayer", true, false)[0]
	if not Actions.install(regular._animator):
		regular.queue_free()
		return
	regular._change_pose()
	regular._animator.advance(0.0)
	regular._animator.active = false
	regular.hide()


static func place(stool: Node3D, building: Node3D, patron := false) -> Transform3D:
	var box := Grounding._global_aabb(stool)
	var feet := box.get_center()
	feet.y = box.end.y + HIP_ABOVE_TOP - SEATED_HIP
	var side := signf(building.to_local(feet).x)
	var gaze := Vector3(-side, 0, -0.46 if patron else 0.46)
	return Transform3D(Basis.looking_at(building.global_basis * gaze, Vector3.UP, true), feet)


func _process(delta: float) -> void:
	var near := is_instance_valid(_player) and global_position.distance_squared_to(_player.global_position) < ACTIVE_RANGE * ACTIVE_RANGE
	if near != visible:
		visible = near
		_animator.active = near
	if not near:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_pose = (_pose + 1) % POSES.size()
		_change_pose()


func _change_pose() -> void:
	var clip: String = POSES[_pose]
	_animator.play(clip, 0.45 if _time_left < 0.0 else 0.0)
	if _cup:
		_cup.free()
		_cup = null
	if clip == "deck/sit_drink":
		_cup = Tankard.attach(_model, _animator, true)
		_time_left = _animator.get_animation(clip).length - 0.05
	else:
		_time_left = 3.5 + _pose * 0.75
