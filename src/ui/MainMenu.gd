class_name MainMenu extends Control

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const MENU_TUNE := preload("res://Assets/music/sailors_chant.ogg")

@onready var buttons: VBoxContainer = $VBox
@onready var new_game_button: Button = $VBox/NewGame
@onready var continue_button: Button = $VBox/Continue
@onready var load_button: Button = $VBox/Load
@onready var settings_button: Button = $VBox/Settings
@onready var how_to_play_button: Button = $VBox/HowToPlay
@onready var credits_button: Button = $VBox/Credits
@onready var quit_button: Button = $VBox/Quit
@onready var notice: Label = $Notice
@onready var voyage_warning: PanelContainer = $VoyageWarning

var _starting := false
var _restore_notice := false
var _settings_menu: SettingsMenu
var _autosave_menu: AutosaveMenu
var _how_to_play: HowToPlay
var _credits_menu: CreditsMenu


func _ready() -> void:
	PirateTheme.apply(buttons)
	PirateTheme.apply(voyage_warning)
	PirateTheme.fit_dialog(self, voyage_warning, Vector2(510, 262))
	$VoyageWarning/Content/Choices/Back.pressed.connect(_cancel_voyage)
	$VoyageWarning/Content/Choices/Start.pressed.connect(_start_film)
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	new_game_button.connect("pressed", Callable(self, "_begin_voyage"))
	continue_button.connect("pressed", Callable(self, "_on_continue"))
	load_button.connect("pressed", Callable(self, "_on_load"))
	settings_button.connect("pressed", Callable(self, "_on_settings"))
	how_to_play_button.connect("pressed", Callable(self, "_on_how_to_play"))
	credits_button.connect("pressed", Callable(self, "_on_credits"))
	quit_button.connect("pressed", Callable(self, "_on_quit"))
	resized.connect(_fit_buttons)
	buttons.resized.connect(_fit_buttons)
	notice.resized.connect(_fit_buttons)
	notice.visibility_changed.connect(_fit_buttons)
	_offer_saves()
	_fit_buttons()
	var initial := new_game_button if continue_button.disabled else continue_button
	PirateTheme.emphasize(initial)
	initial.grab_focus()
	MusicPlayer.play_context_music(&"ambient_menu", MENU_TUNE, 1.5)
	if not SplashScreen.seen:
		add_child(SplashScreen.new())


## Reserve the warning's actual height, including a wrapped second line.
func _fit_buttons() -> void:
	var bottom := notice.position.y if notice.visible else size.y
	var room := maxf(bottom - 24.0, 1.0)
	var gap := 3 if room < 400.0 else 12
	if buttons.get_theme_constant("separation") != gap:
		buttons.add_theme_constant_override("separation", gap)
		buttons.size.y = buttons.get_combined_minimum_size().y
	var factor := minf(1.0, room / buttons.size.y)
	buttons.scale = Vector2.ONE * factor
	buttons.position.y = roundf((bottom - buttons.size.y * factor) * 0.5)


func _offer_saves() -> void:
	var manager := SaveManager.new()
	var newest := manager.newest_readable_slot()
	continue_button.disabled = newest < 0
	load_button.disabled = newest < 0
	if newest != 0 and manager.slot_exists(0):
		notice.text = "The newest checkpoint is damaged. " + ("No older one can be read." if newest < 0 else "Continue uses the latest readable checkpoint.")
		notice.show()
	manager.free()


## Only an explicit New Game gets the prologue. Restores go directly to the world.
func _begin_voyage() -> void:
	if _starting or voyage_warning.visible:
		return
	if continue_button.disabled:
		_start_film()
		return
	_restore_notice = notice.visible
	notice.hide()
	buttons.hide()
	voyage_warning.show()
	$VoyageWarning/Content/Choices/Back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if voyage_warning.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_voyage()


func _cancel_voyage() -> void:
	voyage_warning.hide()
	notice.visible = _restore_notice
	buttons.show()
	new_game_button.grab_focus()


func _start_film() -> void:
	if _starting:
		return
	_starting = true
	voyage_warning.hide()
	new_game_button.release_focus()
	hide()
	MusicPlayer.stop_music(0.6)
	var prologue := load("res://src/cinematic/Wreckage.gd") as GDScript
	if prologue == null or not prologue.can_instantiate():
		show()
		_on_new_game()
		return
	var film: Node3D = prologue.new()
	add_child(film)
	await Signal(film, &"finished")
	film.queue_free()
	show()
	_on_new_game()


func _on_new_game() -> void:
	if not _starting:
		MusicPlayer.stop_music(0.6)
	GameState.begin_new_game()
	_open_world()


func _on_continue() -> void:
	# SaveManager is a Node, so load_autosave is not static — calling it on the
	# class was a parse error that stripped the script off the whole menu.
	var manager := SaveManager.new()
	var loaded := manager.load_autosave()
	manager.free()
	if not loaded:
		notice.text = "The checkpoint could not be loaded."
		notice.show()
		return
	MusicPlayer.stop_music(0.6)
	_open_world()


func _open_world() -> void:
	buttons.hide()
	notice.hide()
	$Version.hide()
	$Shade.hide()
	$Picture.modulate = Color(0.36, 0.4, 0.48)
	$Loading.show()
	# Building the islands holds up the picture, so the text has to be drawn first.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://src/main.tscn")


## The buttons make room for the screen, so no key reaches them underneath it.
func _make_room_for(screen: CanvasLayer, button: Button) -> void:
	add_child(screen)
	screen.connect("closed", func() -> void:
		buttons.show()
		notice.visible = _restore_notice
		button.grab_focus())


func _show_submenu(screen: CanvasLayer) -> void:
	_restore_notice = notice.visible
	notice.hide()
	buttons.hide()
	screen.open_menu()


func _on_load() -> void:
	if _autosave_menu == null:
		_autosave_menu = AutosaveMenu.new()
		_autosave_menu.name = "AutosaveMenu"
		_make_room_for(_autosave_menu, load_button)
	_show_submenu(_autosave_menu)


func _on_settings() -> void:
	if _settings_menu == null:
		var SettingsMenuScript := load("res://src/ui/SettingsMenu.gd")
		_settings_menu = SettingsMenuScript.new()
		_settings_menu.name = "SettingsMenu"
		_make_room_for(_settings_menu, settings_button)
	_show_submenu(_settings_menu)


func _on_how_to_play() -> void:
	if _how_to_play == null:
		_how_to_play = HowToPlay.new()
		_how_to_play.name = "HowToPlay"
		_make_room_for(_how_to_play, how_to_play_button)
	_show_submenu(_how_to_play)


func _on_credits() -> void:
	if _credits_menu == null:
		_credits_menu = CreditsMenu.new()
		_credits_menu.name = "CreditsMenu"
		_make_room_for(_credits_menu, credits_button)
	_show_submenu(_credits_menu)


func _on_quit() -> void:
	preload("res://src/audio/GameExit.gd").request(get_tree())
