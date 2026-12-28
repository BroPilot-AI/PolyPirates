class_name TownCrierDirector
extends Node

## One crier each in Port Royal and Tortuga — the world audibly keeps score.

const Catalog := preload("res://src/sandbox/TownCrierCatalog.gd")
const Heat := preload("res://src/sandbox/HeatLedger.gd")
const FortCatalog := preload("res://src/story/FortCaptureCatalog.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")

const BARK_INTERVAL := 22.0
const AUDIBLE_RANGE := 28.0

const CRIER_SPAWNS: Array[Dictionary] = [
	{"island": &"port_royal", "offset": Vector3(8.0, 0.0, 12.0), "name": "Crier Alden"},
	{"island": &"tortuga", "offset": Vector3(10.0, 0.0, -8.0), "name": "Crier Nessa"},
]

var world: WorldGame
var criers: Array[Node3D] = []
var _bark_timer: float = 6.0
var _captions: Dictionary = {} ## crier -> Label3D
var _caption_timers: Dictionary = {}


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_spawn_criers()


func get_crier_count() -> int:
	return criers.size()


func _process(delta: float) -> void:
	_advance_captions(delta)
	_bark_timer -= delta
	if _bark_timer > 0.0:
		return
	_bark_timer = BARK_INTERVAL
	_try_bark()


func _spawn_criers() -> void:
	for entry in CRIER_SPAWNS:
		var island_id := StringName(entry.island)
		var island = world.islands.get(String(island_id)) as Island
		if island == null:
			continue
		var pos: Vector3 = Grounding.ground_island_offset(island, entry.offset as Vector3, 1.1)
		var npc := CharacterFactory.spawn(
			world,
			"TownCrier_%s" % String(island_id),
			"Character_Gentleman_01" if island_id == &"port_royal" else "Character_Female_Pirate_01",
			pos,
			"%s\nTOWN CRIER" % String(entry.name).to_upper(),
		)
		if not is_instance_valid(npc):
			continue
		npc.set_meta("crier_name", String(entry.name))
		npc.set_meta("island_id", island_id)
		criers.append(npc)
		var caption := Label3D.new()
		caption.name = "CrierBark"
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.font_size = 18
		caption.outline_size = 6
		caption.no_depth_test = true
		caption.modulate = Color(1.0, 0.95, 0.7)
		caption.visible = false
		npc.add_child(caption)
		caption.position = Vector3(0.0, 2.4, 0.0)
		_captions[npc] = caption
		_caption_timers[npc] = 0.0


func _try_bark() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var held := 0
	for fort_id in FortCatalog.get_fort_ids():
		if FortCatalog.is_player_held(fort_id):
			held += 1
	var seed_value: int = int(GameState.story_state.get_flag(&"crier_bark_count", 0)) * 31 \
		+ GameState.campaign_state.navy_heat + GameState.story_state.morality
	var line := Catalog.choose_line(
		Heat.get_score_events(),
		GameState.story_state.get_morality_tier(),
		Heat.heat_stars(GameState.campaign_state.navy_heat),
		held,
		seed_value,
	)
	GameState.story_state.set_flag(&"crier_bark_count", int(GameState.story_state.get_flag(&"crier_bark_count", 0)) + 1)
	GameState.story_state.set_flag(&"crier_last_line", line)
	for crier in criers:
		if not is_instance_valid(crier):
			continue
		var listener: Node3D = world.player
		if world.player_aboard and is_instance_valid(world.player_ship):
			# Still hear criers near the dock if ship is close.
			if world.player_ship.global_position.distance_to(crier.global_position) < AUDIBLE_RANGE + 20.0:
				listener = world.player_ship
		if listener.global_position.distance_to(crier.global_position) > AUDIBLE_RANGE:
			continue
		var caption: Label3D = _captions.get(crier) as Label3D
		if caption:
			caption.text = line
			caption.visible = true
			_caption_timers[crier] = 6.5


func _advance_captions(delta: float) -> void:
	for crier in criers:
		if not is_instance_valid(crier):
			continue
		var t := float(_caption_timers.get(crier, 0.0))
		if t <= 0.0:
			continue
		t -= delta
		_caption_timers[crier] = t
		if t <= 0.0:
			var caption: Label3D = _captions.get(crier) as Label3D
			if caption:
				caption.visible = false
