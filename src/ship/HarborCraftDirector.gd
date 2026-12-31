class_name HarborCraftDirector
extends Node

## Stealable harbor launches at every port — the pirate jacked-car analog.

const HULL_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Rowing_01_Hull.tscn")
const ROW_SPEED := 4.2
const BOARD_RANGE := 4.5
const LEAVE_RANGE := 5.0
const GROUP := &"harbor_craft_director"

const PORT_IDS: Array[StringName] = [
	&"port_royal", &"tortuga", &"fortaleza", &"skull_cove", &"mansion_isle", &"cannibal_cay", &"isla_perdita",
]
## Pier-local berth: afloat, within reach of the deck, clear of the moored boats
## on the other side and of the fishing spot at the pier origin.
const BERTH_OFFSET := Vector3(4.0, 0.0, -5.0)
## Launch-local spot on the floorboards, between two benches.
const ROWER_STAND := Vector3(0.0, 0.11, 0.27)

var world: WorldGame
var boats: Array[CharacterBody3D] = []
var aboard: CharacterBody3D
var forward_speed: float = 0.0
var turn_velocity: float = 0.0


static func steal_heat_for_owner(owner: StringName) -> int:
	match owner:
		&"navy", &"french":
			return 12
		&"merchants":
			return 6
		&"islanders":
			return 8
		_:
			return 0


static func apply_theft(owner: StringName) -> int:
	var heat := steal_heat_for_owner(owner)
	if heat <= 0:
		return 0
	return HeatLedger.add_heat_with_crime(heat, &"theft", "Stole a harbor launch")


## Rowing-boat hull seated in the water, bow along the body's -Z.
static func build_hull(scene: PackedScene) -> Node3D:
	var hull := scene.instantiate() as Node3D
	hull.scale = Vector3.ONE * 0.9
	hull.position.y = -0.3 # keel 15 cm under, like the moored boats
	hull.rotation.y = PI # the prefab's bow is +Z
	# The prefab's own collider sits inside the boat's box and jams it in place.
	for collider in hull.find_children("*", "CollisionObject3D", true, false):
		collider.free()
	return hull


## Touch the player down on the boat once so they idle there instead of falling.
static func seat_rower(player: Player, boat: Node3D) -> void:
	player.visible = true
	player.is_swimming = false
	player.global_position = boat.global_position + Vector3.UP * 0.62
	player.velocity = Vector3.DOWN * 10.0
	player.move_and_slide()
	player.set_physics_process(false)


static func hold_rower(player: Player, boat: Node3D) -> void:
	player.global_position = boat.global_transform * ROWER_STAND
	player.velocity = Vector3.ZERO
	(player.get_node("Model") as Node3D).rotation.y = boat.global_rotation.y + PI


static func step_out(player: Player, boat: Node3D) -> void:
	var drop := boat.global_position + boat.global_transform.basis.x * 2.2
	drop.y = maxf(drop.y, 1.1)
	player.global_position = drop
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	add_to_group(GROUP)
	Events.player_died.connect(_release_oars)
	Events.player_respawned.connect(_release_oars)
	_spawn_boats()


func is_active() -> bool:
	return is_instance_valid(aboard)


## E goes to the launch first, so nothing beside it may name the key.
func takes_interact() -> bool:
	return is_active() or get_nearby_boat() != null


## Every launch he took, where he left it, and the one he sits in.
func get_save_state() -> Dictionary:
	var taken: Array[Dictionary] = []
	for boat in boats:
		if is_instance_valid(boat) and bool(boat.get_meta("stolen", false)):
			taken.append({"island_id": boat.get_meta("island_id"), "position": boat.global_position, "heading": boat.global_rotation.y})
	if taken.is_empty():
		return {}
	return {"boats": taken, "aboard": aboard.get_meta("island_id") if is_instance_valid(aboard) else &""}


func restore(state: Dictionary) -> void:
	# A save from 1.1 holds only the launch he sat in.
	var taken: Array = state.get("boats", [state] if state.has("island_id") else [])
	var rowed: StringName = state.get("aboard", state.get("island_id", &""))
	var seat: CharacterBody3D
	for entry: Dictionary in taken:
		for boat in boats:
			if boat.get_meta("island_id") == entry["island_id"]:
				boat.global_position = entry["position"]
				boat.global_rotation.y = entry["heading"]
				# The theft was paid for before the save.
				boat.set_meta("stolen", true)
				if entry["island_id"] == rowed:
					seat = boat
	if seat != null:
		await get_tree().physics_frame
		_board(seat)


func get_nearby_boat() -> CharacterBody3D:
	if not is_instance_valid(world) or not is_instance_valid(world.player) or world.player_aboard:
		return null
	if world.player.stats.current_hp <= 0:
		return null
	var nearest: CharacterBody3D
	var best := BOARD_RANGE
	for boat in boats:
		if not is_instance_valid(boat) or boat == aboard:
			continue
		var distance := world.player.global_position.distance_to(boat.global_position)
		if distance < best:
			best = distance
			nearest = boat
	return nearest


func try_interact() -> bool:
	if is_instance_valid(aboard):
		_leave()
		return true
	var boat := get_nearby_boat()
	if boat == null:
		return false
	_board(boat)
	return true


func _process(delta: float) -> void:
	_update_prompts()
	for boat in boats:
		if is_instance_valid(boat):
			boat.global_position.y = 0.15 + Ocean.surface_at(boat, boat.global_position)
	if not is_instance_valid(aboard):
		return
	var reading: bool = is_instance_valid(world.player) and world.player.is_reading()
	var throttle := 0.0 if reading else Input.get_axis("move_back", "move_forward")
	var steer := 0.0 if reading else Input.get_axis("move_right", "move_left")
	var target_speed := throttle * ROW_SPEED
	forward_speed = move_toward(forward_speed, target_speed, delta * 4.6)
	var authority := clampf(absf(forward_speed) / ROW_SPEED + 0.25, 0.25, 1.0)
	turn_velocity = move_toward(turn_velocity, steer * 1.4 * authority, delta * 3.2)
	aboard.rotate_y(turn_velocity * delta)
	var forward := -aboard.global_transform.basis.z
	aboard.velocity = forward * forward_speed + SailingSystem.current_at(aboard.global_position) * minf(absf(forward_speed), 1.0)
	aboard.velocity.y = 0.0
	aboard.move_and_slide()
	aboard.global_position.y = 0.15 + sin(Time.get_ticks_msec() * 0.0045) * 0.03 \
		+ Ocean.surface_at(aboard, aboard.global_position)
	if is_instance_valid(world.player):
		hold_rower(world.player, aboard)


func _spawn_boats() -> void:
	if world == null:
		return
	for island_id in PORT_IDS:
		var island = world.islands.get(String(island_id)) as Island
		if island == null or island.definition == null or not island.definition.has_port:
			continue
		var pier := world.get_fishing_activity_for_island(String(island_id)) as Node3D
		if pier == null:
			continue
		var body := CharacterBody3D.new()
		body.name = "HarborLaunch_%s" % String(island_id)
		body.collision_layer = 1
		body.collision_mask = 1
		body.add_to_group(Cannonball.SMALL_BOATS)
		body.set_meta("island_id", island_id)
		body.set_meta("stolen", false)
		world.add_child(body)
		var pos := pier.global_transform * BERTH_OFFSET
		pos.y = 0.15
		body.global_position = pos
		# Bow (-Z) seaward, along the pier's +X.
		body.global_rotation.y = pier.global_rotation.y - PI * 0.5
		body.add_child(build_hull(HULL_SCENE))
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 0.6, 3.5)
		col.shape = box
		col.position = Vector3(0.0, 0.3, 0.0)
		body.add_child(col)
		var prompt := Label3D.new()
		prompt.name = "Prompt"
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.font_size = 16
		prompt.outline_size = 5
		prompt.modulate = Color(0.85, 0.95, 1.0)
		prompt.position = Vector3(0.0, 1.6, 0.0)
		prompt.text = "HARBOR LAUNCH\n[E] TAKE"
		prompt.visible = false
		body.add_child(prompt)
		boats.append(body)


func _board(boat: CharacterBody3D) -> void:
	if not is_instance_valid(world.player) or world.player.stats.current_hp <= 0:
		return
	aboard = boat
	forward_speed = 0.0
	turn_velocity = 0.0
	world.player_aboard = false
	if is_instance_valid(world.player_ship):
		world.player_ship.is_player_controlled = false
	if is_instance_valid(world.player):
		seat_rower(world.player, boat)
	if not bool(boat.get_meta("stolen", false)):
		boat.set_meta("stolen", true)
		var island_id := StringName(boat.get_meta("island_id", &""))
		var owner := GameState.campaign_state.get_island_owner(island_id)
		var heat := apply_theft(owner)
		if heat > 0:
			Events.toast_requested.emit("STOLEN LAUNCH", "The quay saw you take it  •  +%d heat" % heat)
		else:
			Events.toast_requested.emit("HARBOR LAUNCH", "Shove off. WASD row  •  E leave")
	else:
		Events.toast_requested.emit("HARBOR LAUNCH", "WASD row  •  E leave")


func _release_oars() -> void:
	forward_speed = 0.0
	turn_velocity = 0.0
	if is_instance_valid(aboard):
		aboard.velocity = Vector3.ZERO
	aboard = null


func _leave() -> void:
	if not is_instance_valid(aboard):
		return
	if is_instance_valid(world.player):
		step_out(world.player, aboard)
	_release_oars()
	Events.toast_requested.emit("ASHORE", "Launch left at the waterline.")


func _update_prompts() -> void:
	var nearby := get_nearby_boat()
	for boat in boats:
		if not is_instance_valid(boat):
			continue
		var prompt := boat.get_node_or_null("Prompt") as Label3D
		if prompt == null:
			continue
		if boat == aboard:
			prompt.text = "E  LEAVE LAUNCH"
			prompt.visible = true
		else:
			prompt.text = "HARBOR LAUNCH\n[E] TAKE"
			prompt.visible = boat == nearby and not world.is_key_taken_before(self)
