extends SceneTree
## Pass the GLB produced after -- (add loft for loft_lid.pipe).
## The installed lid
## already has its pivot on the back edge. Only copy the simulated rotation.
const OUTPUT := "res://src/campaign/haven_lid.tres"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var result := ERR_INVALID_PARAMETER
	var loft := args.size() == 2 and args[1] == "loft"
	if (args.size() == 1 or loft) and doc.append_from_file(args[0], state) == OK:
		var scene := doc.generate_scene(state)
		var players := scene.find_children("*", "AnimationPlayer", true, false)
		if players.size() == 1:
			var player := players[0] as AnimationPlayer
			result = _save_rotation(player.get_animation(player.get_animation_list()[0]), loft)
		scene.free()
	if result != OK:
		push_error("Expected a Bob GLB with a hinged lid")
	else:
		print("Baked loft lid" if loft else "Baked haven lid")
	preload("res://src/audio/GameExit.gd").request(self, int(result != OK))


func _save_rotation(source: Animation, loft: bool) -> Error:
	for track in source.get_track_count():
		if source.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var clip := Animation.new()
		clip.length = source.length
		clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(0, ^"SM_Prop_Chest_Lid_01")
		for key in source.track_get_key_count(track):
			var time := source.track_get_key_time(track, key)
			clip.rotation_track_insert_key(0, time, source.track_get_key_value(track, key))
		return ResourceSaver.save(clip, "res://src/campaign/loft_lid.tres" if loft else OUTPUT)
	return ERR_INVALID_DATA
