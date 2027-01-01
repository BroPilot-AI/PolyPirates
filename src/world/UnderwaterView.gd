class_name UnderwaterView
extends CanvasLayer

@onready var tint: ColorRect = $Tint
@onready var controls: Label = $Controls

var world: Node
var environment: Environment
var active: bool = false
var _normal_fog_density: float
var _normal_fog_color: Color
var _normal_aerial_perspective: float
var _normal_ambient_color: Color
var _normal_background_mode: int
var _normal_background_color: Color
var _normal_exposure: float


func _ready() -> void:
	world = get_parent()
	var world_environment := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_environment:
		environment = world_environment.environment
	tint.visible = false
	controls.visible = false


func _process(_delta: float) -> void:
	var next_active := false
	if world and is_instance_valid(world.player) and world.player.has_method("is_in_water"):
		var camera := get_viewport().get_camera_3d()
		var swimming: bool = world.player.is_in_water()
		# Detached cameras can be submerged while the player stays on land.
		# A ship or shore camera dipping slightly below zero is still dry.
		var detached: bool = camera != null and not world.player.is_ancestor_of(camera)
		next_active = (swimming and world.player.global_position.y < -1.45) or (
			camera != null and camera.global_position.y < -0.05 and (swimming or detached)
		)
	if next_active != active:
		_set_underwater_active(next_active)


func is_underwater_active() -> bool:
	return active


func _set_underwater_active(enabled: bool, exiting := false) -> void:
	active = enabled
	tint.visible = enabled
	controls.visible = false
	if world and world.has_method("set_surface_detail_visible"):
		world.set_surface_detail_visible(not enabled)
	if not environment:
		return
	if enabled:
		# Save the live surface, including any scene-specific overrides.
		_normal_fog_density = environment.fog_density
		_normal_fog_color = environment.fog_light_color
		_normal_aerial_perspective = environment.fog_aerial_perspective
		_normal_ambient_color = environment.ambient_light_color
		_normal_background_mode = environment.background_mode
		_normal_background_color = environment.background_color
		_normal_exposure = environment.tonemap_exposure
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0.025, 0.22, 0.28)
		environment.tonemap_exposure = 0.82
		environment.fog_density = 0.022
		environment.fog_light_color = Color(0.035, 0.25, 0.3)
		environment.fog_aerial_perspective = 1.0
		environment.ambient_light_color = Color(0.08, 0.34, 0.4)
	else:
		environment.background_mode = _normal_background_mode
		environment.background_color = _normal_background_color
		environment.tonemap_exposure = _normal_exposure
		environment.fog_density = _normal_fog_density
		environment.fog_light_color = _normal_fog_color
		environment.fog_aerial_perspective = _normal_aerial_perspective
		environment.ambient_light_color = _normal_ambient_color
		# Time and weather can change during a dive. Never regrade on teardown.
		if not exiting and is_inside_tree() and is_instance_valid(world):
			var director := world.get_node_or_null("AtmosphereDirector") as AtmosphereDirector
			if director and director.is_inside_tree() and not world.is_queued_for_deletion():
				director.restore_surface_grade()


func _exit_tree() -> void:
	if active:
		_set_underwater_active(false, true)
