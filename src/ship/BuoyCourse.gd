extends Node3D
## Rina's measured mile. Only the booking and records persist. A reload
## restarts at the first gate, so no elapsed time or finish can be skipped.
const Art := preload("res://src/world/CoastalScenery.gd")
const SKIFF := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Rowing_01_Hull_Pirate.tscn")
const GOLD_BUOY := preload("res://Assets/models/props/navigation_buoy_gold.glb")
const BLUE_BUOY := preload("res://Assets/models/props/navigation_buoy_blue.glb")
const ROUTE := [Vector3(-160, 0, 24), Vector3(-63, 0, 4), Vector3(38, 0, 25), Vector3(140, 0, 0)]
const LIMIT := 100.0
const WIDTH := 16.0
const BOOKING := &"buoy_entry"
const BEST := &"buoy_best"
var world: WorldGame
var mode := ""
var next := 0
var elapsed := 0.0
var rival: Node3D
var rival_step := 1
var gates: Array[Node3D] = []
var previous := Vector3.ZERO


func setup(owner: WorldGame) -> void:
	world = owner
	mode = String(GameState.story_state.get_flag(BOOKING, ""))
	if mode not in ["solo", "race"]:
		mode = ""
	for index in ROUTE.size():
		var gate := Art.group(self, "Gate%d" % index, ROUTE[index])
		for sign in [-1, 1]:
			Art.model(gate, GOLD_BUOY if index == 0 else BLUE_BUOY, Vector3(0, -0.3, sign * WIDTH))
		gates.append(gate)
	_show_gates()
	Events.player_died.connect(cancel)
	Events.ship_sank.connect(_sunk)
	Events.player_board_changed.connect(_board_changed)
	if GameState.story_state.get_flag(&"race_pennant", false):
		_pennant()


func _show_gates() -> void:
	for index in gates.size():
		gates[index].visible = index == next or (not mode.is_empty() and index == next + 1)


func _sunk(ship: Node) -> void:
	if ship == world.player_ship:
		cancel()


func _board_changed(aboard: bool, _kind: StringName) -> void:
	if not aboard and next > 0:
		cancel()
	elif aboard and GameState.story_state.get_flag(&"race_pennant", false):
		_pennant()


func _pennant() -> void:
	var ship := world.player_ship
	if not is_instance_valid(ship) or ship.has_node("RinaPennant"):
		return
	var pole := Art.plank(ship, Vector3(0, 5, -4), Vector3(0.08, 3.6, 0.08), Art.OAK)
	pole.name = "RinaPennant"
	Art.plank(pole, Vector3(0, 1.4, -0.7), Vector3(0.08, 0.7, 1.45), Art.BRASS)


func near_start() -> bool:
	return (world.player_aboard and GameState.story_state.get_flag(&"opening_complete", false)
		and world.player_ship.global_position.distance_to(ROUTE[0]) < 65.0)


func enter(kind: String) -> void:
	if next > 0 or kind not in ["solo", "race"]:
		return
	mode = kind
	GameState.story_state.set_flag(BOOKING, kind)
	previous = world.player_ship.global_position
	_show_gates()
	Events.toast_requested.emit("THE NARROWS", "Cross the gold gate eastbound. Three blue gates follow.")


func cancel() -> void:
	if mode.is_empty():
		return
	mode = ""
	GameState.story_state.story_flags.erase(BOOKING)
	next = 0
	elapsed = 0
	if is_instance_valid(rival):
		rival.queue_free()
		rival = null
	_show_gates()


func guidance() -> Dictionary:
	if not world.player_aboard or (mode.is_empty() and not near_start()):
		return {}
	var goal: Vector3 = ROUTE[next]
	var status := "E enter a free race or time trial"
	var title := "THE NARROWS"
	if not mode.is_empty():
		status = "Sail east between gold flags  •  E withdraw"
		if next > 0:
			title += "  •  Gate %d/3  •  %.1f s" % [next, elapsed]
			status = "Blue gate  •  %ds left  •  X retire" % ceili(LIMIT - elapsed)
		elif world.player_ship.global_position.x >= goal.x:
			goal.x -= 42
			status = "Circle west of the start and turn east  •  E withdraw"
	return {"objective": "%s  •  %d m" % [title, goal.distance_to(world.player_ship.global_position)], "status": status, "tier": &"sailing", "position": goal}


static func crosses(a: Vector3, b: Vector3, gate: Vector3) -> bool:
	if a.x >= gate.x or b.x < gate.x or a.distance_to(b) > 6:
		return false
	return absf(lerpf(a.z, b.z, (gate.x - a.x) / (b.x - a.x)) - gate.z) <= WIDTH


func _physics_process(delta: float) -> void:
	if not world or not world.player_aboard or not is_instance_valid(world.player_ship):
		return
	var ship := world.player_ship
	var here := ship.global_position
	if mode.is_empty():
		previous = here
		return
	if next > 0:
		elapsed += delta
		if elapsed > LIMIT or ship.is_anchored or here.distance_to(previous) > 6 or here.distance_to(ROUTE[next]) > 185:
			cancel()
			Events.toast_requested.emit("COURSE CLOSED", "Return to the gold gate for another free run.")
			return
		_move_rival(delta)
	if not ship.is_anchored and crosses(previous, here, ROUTE[next]):
		next += 1
		if next == 1 and mode == "race":
			_spawn_rival()
		if next == ROUTE.size():
			_finish()
		else:
			_show_gates()
			Events.toast_requested.emit("GATE CLEAR", "Through the blue flags to the east.")
	previous = here


func _spawn_rival() -> void:
	# A noncombat course runner, outside the collision lane.
	rival_step = 1
	rival = Art.group(self, "Redwake", ROUTE[0] + Vector3.BACK * 21)
	Art.dressing(rival, SKIFF, Vector3(0, 0.37, 0), Vector3(2.2, 1.1, 5))
	Art.plank(rival, Vector3(0, 0.57, -1), Vector3(1.6, 0.14, 1.35), Art.OAK)
	Art.plank(rival, Vector3(0, 3, 0.65), Vector3(0.1, 5.4, 0.1), Art.OAK)
	for level in 5:
		var span := 3.3 - level * 0.4
		var depth := 0.89 - 0.055 * (level - 2) ** 2
		Art.plank(rival, Vector3(0, 3.25 + level * 0.47, depth), Vector3(span, 0.49, 0.15), Color("b73927") if level != 3 else Color("f3db90"))
	StoryCharacterFactory.spawn(rival, "Redwake", "Smuggler_Runner", rival.global_position + Vector3(0, 0.64, -1), "")


func _move_rival(delta: float) -> void:
	if not is_instance_valid(rival) or rival_step >= ROUTE.size():
		return
	var dest: Vector3 = ROUTE[rival_step] + Vector3.BACK * 21
	var dir := (dest - rival.global_position).slide(Vector3.UP)
	rival.rotation.y = atan2(dir.x, dir.z)
	var travel := dir.normalized() * 5.65 + SailingSystem.current_at(rival.global_position)
	rival.global_position += travel * delta
	rival.global_position.y = Ocean.surface_at(rival, rival.global_position)
	if dir.length() <= maxf(0.3, travel.length() * delta):
		rival_step += 1


func _finish() -> void:
	var story := GameState.story_state
	var best := float(story.get_flag(BEST, 0.0))
	var record := best <= 0 or elapsed < best
	if record:
		story.set_flag(BEST, elapsed)
	var title := "PERSONAL BEST" if record else "TIME TRIAL"
	if mode == "race":
		title = "REDWAKE FINISHED FIRST"
		if rival_step < ROUTE.size():
			title = "REDWAKE BEATEN"
			story.set_flag(&"race_wins", int(story.get_flag(&"race_wins", 0)) + 1)
			story.set_flag(&"encounter_rival_race_won", true)
			story.set_flag(&"race_pennant", true)
			_pennant()
	var result := "%.2f s  •  Best %.2f s" % [elapsed, story.get_flag(BEST)]
	cancel()
	Events.toast_requested.emit(title, result)
	Events.sandbox_action.emit(&"sailing", &"buoy_finish", 1)
	Events.checkpoint_requested.emit("The Narrows")
