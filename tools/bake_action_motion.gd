extends SceneTree
## Pass the two Bob GLBs in order, cannon_recoil then net_sink.
## Store offsets from rest in metres. Ignore any off-axis solver jitter.


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var paths := OS.get_cmdline_user_args()
	var ok := paths.size() == 2 and _track(paths[0], true) and _track(paths[1], false)
	print("ACTION_BAKE ", "PASS" if ok else "FAIL")
	preload("res://src/audio/GameExit.gd").request(self, int(not ok))


func _track(path: String, recoil: bool) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return false
	var scene := doc.generate_scene(state)
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if players.size() != 1:
		scene.free()
		return false
	var player := players[0] as AnimationPlayer
	var clip := player.get_animation(player.get_animation_list()[0])
	scene.free()
	var curve := Curve.new()
	curve.max_value = 1.5
	curve.max_domain = clip.length
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var start: Vector3 = clip.track_get_key_value(track, 0)
		for key in clip.track_get_key_count(track):
			var delta: Vector3 = clip.track_get_key_value(track, key) - start
			var distance := delta.z if recoil else -delta.y
			curve.add_point(Vector2(clip.track_get_key_time(track, key), snappedf(maxf(distance, 0), 0.0001)),
				0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	print("OFFSET ", curve.sample(0.2), " ", curve.sample(0.5), " ", curve.sample(1.0), " ", curve.sample(curve.max_domain))
	if recoil and (curve.sample(0.2) < 0.15 or curve.sample(0.6) > 0.001):
		return false
	if not recoil and curve.sample(1.0) < 0.95:
		return false
	return ResourceSaver.save(curve, "res://src/ship/cannon_recoil.tres" if recoil else "res://src/world/net_sink.tres") == OK
