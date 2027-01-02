extends RefCounted
## Additional motions shared by the captain and compatible deckhand rigs.
## These clips are grounded at bake time. Never pin their seated roots again.

const LIBRARY := "res://Assets/animations/deckhand_actions.res"


static func install(animator: AnimationPlayer) -> bool:
	if animator.has_animation_library(&"deck"):
		return true
	if not ResourceLoader.exists(LIBRARY):
		return false
	var clips := load(LIBRARY) as AnimationLibrary
	return clips != null and animator.add_animation_library(&"deck", clips) == OK


static func stagger(animator: AnimationPlayer, captain: Player, target: Vector3) -> bool:
	if not install(animator):
		return false
	var offset := (target - captain.global_position).slide(Vector3.UP).normalized()
	var side := captain.get_facing().cross(offset).y
	var clip := "deck/recover_center"
	if absf(side) > 0.3:
		clip = "deck/recover_left" if side > 0.0 else "deck/recover_right"
	animator.speed_scale = 1.0
	animator.play(clip, 0.05)
	return true
