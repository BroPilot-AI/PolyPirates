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

var _settings_menu: SettingsMenu
var _autosave_menu: AutosaveMenu
var _how_to_play: HowToPlay
var _credits_menu: CreditsMenu


func _ready() -> void:
	PirateTheme.apply(buttons)
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	new_game_button.connect("pressed", Callable(self, "_on_new_game"))
	continue_button.connect("pressed", Callable(self, "_on_continue"))
	load_button.connect("pressed", Callable(self, "_on_load"))
	settings_button.connect("pressed", Callable(self, "_on_settings"))
	how_to_play_button.connect("pressed", Callable(self, "_on_how_to_play"))
	credits_button.connect("pressed", Callable(self, "_on_credits"))
	quit_button.connect("pressed", Callable(self, "_on_quit"))
	_offer_saves()
	(new_game_button if continue_button.disabled else continue_button).grab_focus()
	MusicPlayer.play_context_music(&"ambient_menu", MENU_TUNE, 1.5)
	if not SplashScreen.seen:
		add_child(SplashScreen.new())


func _offer_saves() -> void:
	var manager := SaveManager.new()
	var newest := manager.newest_readable_slot()
	continue_button.disabled = newest < 0
	load_button.disabled = newest < 0
	if newest != 0 and manager.slot_exists(0):
		notice.text = "The newest checkpoint is damaged. " + ("No older one can be read." if newest < 0 else "Continue uses the one before it.")
		notice.show()
	manager.free()


func _on_new_game() -> void:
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
		button.grab_focus())


func _on_load() -> void:
	if _autosave_menu == null:
		_autosave_menu = AutosaveMenu.new()
		_autosave_menu.name = "AutosaveMenu"
		_make_room_for(_autosave_menu, load_button)
	buttons.hide()
	_autosave_menu.open_menu()


func _on_settings() -> void:
	if _settings_menu == null:
		var SettingsMenuScript := load("res://src/ui/SettingsMenu.gd")
		_settings_menu = SettingsMenuScript.new()
		_settings_menu.name = "SettingsMenu"
		_make_room_for(_settings_menu, settings_button)
	buttons.hide()
	_settings_menu.open_menu()


func _on_how_to_play() -> void:
	if _how_to_play == null:
		_how_to_play = HowToPlay.new()
		_how_to_play.name = "HowToPlay"
		_make_room_for(_how_to_play, how_to_play_button)
	buttons.hide()
	_how_to_play.open_menu()


func _on_credits() -> void:
	if _credits_menu == null:
		_credits_menu = CreditsMenu.new()
		_credits_menu.name = "CreditsMenu"
		_make_room_for(_credits_menu, credits_button)
	buttons.hide()
	_credits_menu.open_menu()


func _on_quit() -> void:
	preload("res://src/audio/GameExit.gd").request(get_tree())
