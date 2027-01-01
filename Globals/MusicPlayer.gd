extends Node

const AudioBuses := preload("res://src/audio/AudioBusSetup.gd")

@export var music_bus: String = "Music"
@export var sfx_bus: String = "SFX"

var _current_music: AudioStreamPlayer
var _current_ambient: AudioStreamPlayer
var _music_queue: Array[AudioStream] = []
var _music_context: StringName = &""
var _quitting := false


func _ready() -> void:
	# Earliest audio autoload: buses must exist before GameSettings._ready
	# applies saved Music/SFX volumes and before PolishAudio builds its loops.
	AudioBuses.ensure_buses()
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


func request_quit(exit_code: int = 0) -> void:
	if _quitting:
		return
	# SceneTree._initialize runs before the autoload enters the tree.
	if not is_inside_tree():
		request_quit.call_deferred(exit_code)
		return
	var tree := get_tree()
	var drained := await drain_audio()
	tree.quit(exit_code if drained or exit_code != 0 else 1)


## GUT owns its exit code and can await the same teardown before quitting.
func drain_audio() -> bool:
	_quitting = true
	var healthy := true
	var tree := get_tree()
	var effects := tree.root.get_node_or_null("PolishAudio")
	if effects:
		if "enabled" in effects:
			effects.enabled = false
		else:
			healthy = false
			push_error("PolishAudio is missing the enabled property")
	for type in ["AudioStreamPlayer", "AudioStreamPlayer3D", "AudioStreamPlayer2D"]:
		for player in tree.root.find_children("*", type, true, false):
			player.stop()
			player.stream = null
	tree.paused = true
	# The audio mixer runs on wall time, even with --fixed-fps. Let the
	# engine retire stopped playbacks over several frames before teardown.
	var deadline := Time.get_ticks_msec() + 200
	var frames := 0
	while Time.get_ticks_msec() < deadline or frames < 3:
		# A paused headless tree can burn through thousands of --quit-after
		# frames before the mixer wakes up. Yield wall time during exit only.
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(2)
		await tree.process_frame
		frames += 1
	return healthy


func play_music(stream: AudioStream, fade_time: float = 1.0, speed: float = 1.0, bus: String = music_bus) -> void:
	if _quitting:
		return
	if _current_music:
		var old: AudioStreamPlayer = _current_music
		var tween := create_tween()
		tween.tween_property(old, "volume_db", -80.0, fade_time)
		tween.tween_callback(old.queue_free)

	_current_music = AudioStreamPlayer.new()
	_current_music.bus = bus
	_current_music.pitch_scale = speed
	_current_music.stream = stream
	_current_music.volume_db = -80.0
	add_child(_current_music)
	_current_music.play()

	var tween := create_tween()
	tween.tween_property(_current_music, "volume_db", 0.0, fade_time)


func play_context_music(context: StringName, stream: AudioStream, fade_time: float = 1.0, speed: float = 1.0, bus: String = music_bus) -> void:
	if _quitting:
		return
	if context == _music_context and is_instance_valid(_current_music) and _current_music.playing:
		return
	_music_context = context
	play_music(stream, fade_time, speed, bus)


func get_music_context() -> StringName:
	return _music_context


func play_ambient(stream: AudioStream, fade_time: float = 2.0) -> void:
	if _quitting:
		return
	if _current_ambient:
		var old: AudioStreamPlayer = _current_ambient
		var tween := create_tween()
		tween.tween_property(old, "volume_db", -80.0, fade_time)
		tween.tween_callback(old.queue_free)

	_current_ambient = AudioStreamPlayer.new()
	_current_ambient.bus = music_bus
	_current_ambient.stream = stream
	_current_ambient.volume_db = -80.0
	add_child(_current_ambient)
	_current_ambient.play()

	var tween := create_tween()
	tween.tween_property(_current_ambient, "volume_db", -10.0, fade_time)


func play_sfx(stream: AudioStream) -> void:
	if _quitting:
		return
	var player := AudioStreamPlayer.new()
	player.bus = sfx_bus
	player.stream = stream
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func stop_music(fade_time: float = 1.0) -> void:
	_music_context = &""
	if _current_music:
		var tween := create_tween()
		tween.tween_property(_current_music, "volume_db", -80.0, fade_time)
		tween.tween_callback(_current_music.queue_free)
		_current_music = null
