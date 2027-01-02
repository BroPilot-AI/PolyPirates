extends StateChart
## Route input for the captain, vessels, interactions and HUD. Saves restore the
## captain and boats, then the next query derives the matching state.
const MODES := [&"Shore", &"Helm", &"Anchor", &"Tender", &"Launch", &"Swim",
	&"Dive", &"Reading", &"Dialogue", &"Prize", &"Pause", &"Down"]

var mode: StringName = &""
var _voyage := CompoundState.new()


func _init() -> void:
	name = "VoyageChart"
	_voyage.name = "Voyage"
	add_child(_voyage)
	for key: StringName in MODES:
		var state := AtomicState.new()
		state.name = key
		state.state_entered.connect(_enter_mode.bind(key))
		_voyage.add_child(state)
		# Parent transitions also support instant changes such as loading a
		# save in a different boat or dying underwater.
		var transition := Transition.new()
		transition.name = "To" + String(key)
		transition.to = NodePath("../" + String(key))
		transition.event = key
		_voyage.add_child(transition)
	_voyage.initial_state = ^"Shore"


func _enter_mode(key: StringName) -> void:
	mode = key


func sync(world: WorldGame) -> StringName:
	var target := _owner_for(world)
	# The addon enters its initial state deferred, after parent setup.
	if not _voyage.active:
		return target
	if target != mode:
		send_event(target)
	return mode


func _owner_for(world: WorldGame) -> StringName:
	if not is_instance_valid(world.player) or world.captain_down():
		return &"Down"
	if world.pause_menu and world.pause_menu.is_open():
		return &"Pause"
	if world.prize_confrontation_open:
		return &"Prize"
	if world.talking():
		return &"Dialogue"
	if world.player.is_inside_tree() and world.player.is_reading():
		return &"Reading"
	if world.player_aboard:
		return &"Anchor" if is_instance_valid(world.player_ship) and world.player_ship.is_anchored else &"Helm"
	if world.dinghy_director and world.dinghy_director.aboard_dinghy:
		return &"Tender"
	if world.harbor_craft_director and world.harbor_craft_director.is_active():
		return &"Launch"
	if world.player.is_swimming:
		return &"Dive" if world.player.global_position.y < -1.5 else &"Swim"
	return &"Shore"
