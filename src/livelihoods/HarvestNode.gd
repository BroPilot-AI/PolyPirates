class_name HarvestNode
extends Node3D

@export var item_id: String = "island_herbs"
@export_range(1, 6, 1) var yield_count: int = 2
@export_range(1.0, 1200.0, 1.0) var respawn_seconds: float = 240.0
@export_range(1.5, 6.0, 0.1) var interaction_range: float = 3.2

var player: Node3D
var remaining_yield: int = 0
var _respawn_timer: float = 0.0
var prompt: Label3D


func _ready() -> void:
	remaining_yield = yield_count
	_build_prompt()


func _process(delta: float) -> void:
	advance_respawn(delta)
	if prompt:
		prompt.visible = can_interact()


func setup(target_player: Node3D) -> void:
	player = target_player


func can_interact() -> bool:
	return remaining_yield > 0 and is_instance_valid(player) \
		and player.global_position.distance_to(global_position) <= interaction_range


func harvest() -> bool:
	if remaining_yield <= 0 or ShipStats.player_room_for(item_id) <= 0:
		return false
	remaining_yield -= 1
	GameState.add_item(item_id, 1)
	GameState.campaign_state.record_livelihood_yield(&"gathering", item_id, 18)
	if remaining_yield == 0:
		_respawn_timer = respawn_seconds
		visible = false
	return true


func try_interact() -> bool:
	return can_interact() and harvest()


func advance_respawn(delta: float) -> void:
	if remaining_yield > 0 or _respawn_timer <= 0.0:
		return
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		remaining_yield = yield_count
		visible = true


func _build_prompt() -> void:
	prompt = Label3D.new()
	prompt.name = "HarvestPrompt"
	prompt.position = Vector3.UP * 1.65
	prompt.text = "E  HARVEST %s" % String(ItemDatabase.get_item_name(item_id)).to_upper()
	prompt.font_size = 30
	prompt.outline_size = 7
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	add_child(prompt)
