extends RefCounted
## Only the model's hinged child moves. Collision and interaction range stay fixed.


static func attach(chest: Node3D, clip: Animation) -> AnimationPlayer:
	var library := AnimationLibrary.new()
	library.add_animation(&"open", clip)
	var player := AnimationPlayer.new()
	player.name = "StashLid"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	player.add_animation_library(&"", library)
	chest.add_child(player)
	return player


static func move(player: AnimationPlayer, opening: bool, speed: float) -> void:
	if not is_instance_valid(player):
		return
	# A quick cancel or re-open should reverse from the current angle.
	var position := player.current_animation_position if player.is_playing() else -1.0
	player.play(&"open", -1.0, speed if opening else -speed, not opening)
	if position >= 0.0:
		player.seek(position, true)
