class_name ShipsDogDirector
extends Node

## Earnable ship's dog that patrols the deck when owned; tavern husky at Tortuga.
## Pairs with parrot toy (Initiative 8) — pure charm, no stats.

const Catalog := preload("res://src/wildlife/WildlifeCatalog.gd")
const AnimalScript := preload("res://src/wildlife/WildlifeAnimal.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const DOG_REACH := 3.5

var world: WorldGame
var deck_dog: Node
var tavern_dog: Node
var dialogue_panel: DialoguePanel
var dialogue_open := false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_tavern_dog()
	if bool(GameState.story_state.get_flag(&"has_ships_dog", false)):
		_spawn_deck_dog()


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not takes_interact():
		return false
	_offer_dog()
	return true


## True where E is answered here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	if not is_instance_valid(tavern_dog) or not is_instance_valid(world.player):
		return false
	if world.interior_director and not world.interior_director.get_service_interior().is_empty():
		return false
	var distance: float = world.player.global_position.distance_to(tavern_dog.global_position)
	return distance < DOG_REACH and not _station_is_nearer(distance)


## The dog wanders among the tavern's tables and boards: whatever the player stands closer to gets the key.
func _station_is_nearer(dog_distance: float) -> bool:
	var hub := world.get_node_or_null("TortugaHubDirector")
	return hub != null and hub.nearest_station_distance() < dog_distance


func _process(_delta: float) -> void:
	if is_instance_valid(tavern_dog):
		(tavern_dog.get_node("Prompt") as Label3D).visible = not dialogue_open and takes_interact() and not world.is_key_taken_before(self)
	if not is_instance_valid(deck_dog) or not is_instance_valid(world.player_ship):
		return
	if bool(GameState.story_state.get_flag(&"has_ships_dog", false)):
		var angle := Time.get_ticks_msec() / 1000.0 * 0.4
		var ship: Ship = world.player_ship
		deck_dog.global_position = ship.to_global(get_deck_spot(ship, angle))


## Where the dog's paws are on its round of the deck, in the ship's own space.
func get_deck_spot(ship: Ship, angle: float) -> Vector3:
	# Clear of the masts of every hull, and of the player at the helm.
	var z := 0.3 + cos(angle) * 1.3
	return Vector3(sin(angle) * 1.2, ship.get_deck_y_offset(z), z)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if dialogue_mode == &"offer":
		if key == KEY_1:
			_take_dog()
			get_viewport().set_input_as_handled()
		elif key in [KEY_2, KEY_ESCAPE]:
			_close()
			get_viewport().set_input_as_handled()
	elif key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_close()
		get_viewport().set_input_as_handled()


var dialogue_mode: StringName = &""


func _spawn_tavern_dog() -> void:
	var tortuga = world.islands.get("tortuga") as Island
	if tortuga == null:
		return
	tavern_dog = AnimalScript.new()
	var center: Vector3 = tortuga.get_settlement_center_world() if tortuga.has_method("get_settlement_center_world") else tortuga.global_position
	tavern_dog.configure(&"husky", center + Vector3(3, 0, -2), tortuga.builder.terrain_generator if tortuga.builder else null, tortuga.global_position)
	tavern_dog.name = "TavernDog"
	world.add_child(tavern_dog)
	tavern_dog.global_position = Grounding.ground_island_offset(tortuga, Vector3(4.0, 0.0, -3.0), 1.1)
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.position = Vector3.UP * 1.4
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 30
	prompt.outline_size = 8
	prompt.no_depth_test = true
	prompt.text = "TAVERN DOG\n[E] PET"
	prompt.visible = false
	tavern_dog.add_child(prompt)


func _spawn_deck_dog() -> void:
	if is_instance_valid(deck_dog) or not is_instance_valid(world.player_ship):
		return
	deck_dog = AnimalScript.new()
	deck_dog.configure(&"shiba", world.player_ship.global_position, null, world.player_ship.global_position)
	deck_dog.name = "ShipsDog"
	world.add_child(deck_dog)


func _offer_dog() -> void:
	if bool(GameState.story_state.get_flag(&"has_ships_dog", false)):
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		dialogue_mode = &"message"
		dialogue_panel.show_message("TAVERN DOG", "The husky thumps its tail. Your own dog already claims the deck.", "[Enter] Leave")
		return
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"offer"
	dialogue_panel.show_message(
		"A DOG BY THE HEARTH",
		"A shiba-eyed mutt has been living off kitchen scraps. Forty gold buys loyalty, a deck patrol and company.",
		"Charm only.",
		["1  TAKE THE DOG 40G", "2  LEAVE IT"],
	)


func _take_dog() -> void:
	if GameState.gold < 40:
		dialogue_mode = &"message"
		dialogue_panel.show_message("TOO POOR", "The dog knows cheap captains.", "[Enter] Leave")
		return
	GameState.gold -= 40
	Events.gold_changed.emit(-40)
	GameState.story_state.set_flag(&"has_ships_dog", true)
	_spawn_deck_dog()
	dialogue_mode = &"message"
	dialogue_panel.show_message("SHIP'S DOG", "It bounds for the pier. The deck just got less lonely.", "[Enter] Leave")


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "ShipsDogDialogue"
	world.add_child(dialogue_panel)


func _close() -> void:
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()
