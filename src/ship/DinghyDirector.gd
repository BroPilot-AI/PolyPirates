class_name DinghyDirector
extends Node

## Playable rowing dinghy: launch at anchor from medium+ hulls, row, re-stow.
## Cannot be lost — auto-recovers to mother ship.

const DINGHY_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Rowing_01_Hull_Pirate.tscn")
const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const ROW_SPEED := 4.5
const STOW_RANGE := 12.0
const LAUNCH_RANGE := 8.0
const MAX_ROW_STAMINA := 100.0
const DINGHY_MAX_HP := 100
const GROUP := &"dinghy_director"

var world: WorldGame
var dinghy: Node3D
var dinghy_body: CharacterBody3D
var aboard_dinghy: bool = false
var _seating_rower := false
var _prompt: Label3D
var row_stamina: float = MAX_ROW_STAMINA
var turn_velocity: float = 0.0
var forward_speed: float = 0.0
var dinghy_hp: int = DINGHY_MAX_HP
var _wake: GPUParticles3D
var _wake_ribbon: Trail3D


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	add_to_group(GROUP)
	Events.player_died.connect(_release_oars)
	Events.player_respawned.connect(_release_oars)


func try_interact() -> bool:
	if not is_instance_valid(world.player_ship):
		return false
	if aboard_dinghy:
		if _near_mothership():
			_stow()
		else:
			_leave()
		return true
	if world.player_aboard and world.player_ship.is_anchored:
		_launch()
		return true
	if can_board():
		_board_dinghy()
		return true
	return false


## E goes to the dinghy first, so nothing beside it may name the key.
func takes_interact() -> bool:
	return is_instance_valid(world.player_ship) \
		and (aboard_dinghy or (world.player_aboard and world.player_ship.is_anchored) or can_board())


func can_board() -> bool:
	return (not aboard_dinghy and not world.player_aboard and is_instance_valid(dinghy)
		and not (world.harbor_craft_director and world.harbor_craft_director.is_active())
		and is_instance_valid(world.player) and world.player.stats.current_hp > 0
		and world.player.global_position.distance_to(dinghy.global_position) <= 4.0)


func is_active() -> bool:
	return aboard_dinghy


## For the save file; empty while the dinghy is stowed.
func get_save_state() -> Dictionary:
	if not is_instance_valid(dinghy_body):
		return {}
	return {"position": dinghy_body.global_position, "heading": dinghy_body.global_rotation.y,
		"rowing": aboard_dinghy, "dinghy_hp": dinghy_hp, "row_stamina": row_stamina}


func restore(state: Dictionary) -> void:
	if state.is_empty():
		return
	_build_dinghy(state["position"])
	dinghy_hp = state.get("dinghy_hp", DINGHY_MAX_HP)
	row_stamina = state.get("row_stamina", MAX_ROW_STAMINA)
	dinghy_body.global_rotation.y = state["heading"]
	if state["rowing"]:
		_seating_rower = true
		await get_tree().physics_frame
		_board_dinghy()
		_seating_rower = false


func get_status_text() -> String:
	if aboard_dinghy:
		var action := "E stow" if _near_mothership() else "E step out"
		var hull := "Dinghy %d/%d  •  " % [dinghy_hp, DINGHY_MAX_HP] if dinghy_hp < DINGHY_MAX_HP else ""
		return hull + "Oar %.0f%%  •  WASD row  •  %s" % [row_stamina, action]
	return ""


func _process(delta: float) -> void:
	if not aboard_dinghy or not is_instance_valid(dinghy_body):
		_stop_wake()
		_auto_recover_if_lost()
		if is_instance_valid(dinghy_body):
			dinghy_body.global_position.y = 0.15 + Ocean.surface_at(dinghy_body, dinghy_body.global_position)
		return
	var reading: bool = is_instance_valid(world.player) and world.player.is_reading()
	var throttle := 0.0 if reading else Input.get_axis("move_back", "move_forward")
	var steer := 0.0 if reading else Input.get_axis("move_right", "move_left")
	var can_pull := row_stamina > 1.0
	var target_speed := throttle * ROW_SPEED * (1.0 if can_pull else 0.35)
	forward_speed = move_toward(forward_speed, target_speed, delta * (5.2 if absf(target_speed) > absf(forward_speed) else 3.0))
	var steer_authority := clampf(absf(forward_speed) / ROW_SPEED + 0.25, 0.25, 1.0)
	turn_velocity = move_toward(turn_velocity, steer * 1.45 * steer_authority, delta * 3.4)
	turn_velocity = move_toward(turn_velocity, 0.0, delta * 0.55 if absf(steer) < 0.05 else 0.0)
	dinghy_body.rotate_y(turn_velocity * delta)
	if absf(throttle) > 0.05:
		row_stamina = maxf(row_stamina - delta * (10.0 + absf(throttle) * 8.0), 0.0)
	else:
		row_stamina = minf(row_stamina + delta * 15.0, MAX_ROW_STAMINA)
	var forward := -dinghy_body.global_transform.basis.z
	dinghy_body.velocity = forward * forward_speed + SailingSystem.current_at(dinghy_body.global_position) * minf(absf(forward_speed), 1.0)
	dinghy_body.velocity.y = 0.0
	dinghy_body.move_and_slide()
	var bob := sin(Time.get_ticks_msec() * 0.0045) * 0.035
	dinghy_body.global_position.y = 0.15 + bob + Ocean.surface_at(dinghy_body, dinghy_body.global_position)
	if is_instance_valid(_wake):
		_wake.emitting = absf(forward_speed) > 0.65
		_wake_ribbon.emitting = _wake.emitting
		_wake.amount_ratio = clampf(absf(forward_speed) / ROW_SPEED, 0.2, 1.0)
	if is_instance_valid(world.player):
		HarborCraftDirector.hold_rower(world.player, dinghy_body)


func _launch() -> void:
	var ship: Ship = world.player_ship
	var side := ship.global_transform.basis.x.normalized() * 6.0
	if is_instance_valid(dinghy_body):
		dinghy_body.global_position = ship.global_position + side
		dinghy_body.global_position.y = 0.15
		_board_dinghy()
		return
	_build_dinghy(ship.global_position + side)
	# The new hull only becomes solid on the next physics step; the rower lands on it.
	await get_tree().physics_frame
	_board_dinghy()
	if not aboard_dinghy:
		return
	Events.toast_requested.emit("DINGHY", "Shove off — row quiet for night landings.")


func _build_dinghy(place: Vector3) -> void:
	dinghy_body = CharacterBody3D.new()
	dinghy_body.name = "PlayerDinghy"
	dinghy_body.collision_layer = 1
	dinghy_body.collision_mask = 1
	dinghy_body.add_to_group(Cannonball.SMALL_BOATS)
	world.add_child(dinghy_body)
	dinghy_body.global_position = Vector3(place.x, 0.15, place.z)
	dinghy = HarborCraftDirector.build_hull(DINGHY_SCENE)
	dinghy_body.add_child(dinghy)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.6, 3.5)
	col.shape = box
	col.position = Vector3(0, 0.3, 0)
	dinghy_body.add_child(col)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 16
	_prompt.outline_size = 5
	_prompt.text = "DINGHY"
	_prompt.position = Vector3(0, 1.5, 0)
	dinghy_body.add_child(_prompt)
	_build_wake()
	dinghy_hp = DINGHY_MAX_HP
	row_stamina = MAX_ROW_STAMINA
	forward_speed = 0.0
	turn_velocity = 0.0
	GameState.story_state.set_flag(&"dinghy_launched", true)


func _board_dinghy() -> void:
	# A launch or restore can finish a physics tick after the captain falls.
	if not is_instance_valid(dinghy_body) or not is_instance_valid(world.player) or world.player.stats.current_hp <= 0:
		return
	aboard_dinghy = true
	if is_instance_valid(_prompt):
		_prompt.hide()
	world.player_aboard = false
	if is_instance_valid(world.player_ship):
		world.player_ship.is_player_controlled = false
	if is_instance_valid(world.player):
		# Coming off the ship, the player is still in helm state.
		world.player.collision_layer = 2
		world.player.collision_mask = 1
		if world.player.camera_pivot:
			world.player.camera_pivot.set_sailing_mode(false)
		HarborCraftDirector.seat_rower(world.player, dinghy_body)


## Clear motion on death, revival, or a voluntary exit.
## Only a voluntary exit should move the captain next to the boat.
func _release_oars() -> void:
	aboard_dinghy = false
	if is_instance_valid(_prompt):
		_prompt.show()
	forward_speed = 0.0
	turn_velocity = 0.0
	if is_instance_valid(dinghy_body):
		dinghy_body.velocity = Vector3.ZERO
	_stop_wake()


func _leave() -> void:
	_release_oars()
	if is_instance_valid(world.player):
		HarborCraftDirector.step_out(world.player, dinghy_body)


func _stow() -> void:
	aboard_dinghy = false
	if is_instance_valid(dinghy_body):
		dinghy_body.queue_free()
	dinghy_body = null
	dinghy = null
	_wake = null
	GameState.story_state.set_flag(&"dinghy_launched", false)
	if is_instance_valid(world.player) and is_instance_valid(world.player_ship):
		world.player.global_position = world.player_ship.global_position + Vector3(0, 2.0, 0)
		# Re-board mothership via existing board path if available.
		if world.has_method("_board_ship"):
			world._board_ship()
	Events.toast_requested.emit("DINGHY STOWED", "Back aboard.")


func take_dinghy_damage(amount: int, attacker: Node = null) -> bool:
	if amount <= 0 or not is_instance_valid(dinghy_body):
		return false
	dinghy_hp = maxi(dinghy_hp - amount, 0)
	FeelPass.pulse_ship_impact(amount)
	if dinghy_hp > 0:
		Events.toast_requested.emit("DINGHY HIT", "%d/%d hull" % [dinghy_hp, DINGHY_MAX_HP])
		return false
	_wreck_dinghy(attacker)
	return true


func _wreck_dinghy(_attacker: Node) -> void:
	aboard_dinghy = false
	if is_instance_valid(world.player):
		world.player.set_physics_process(true)
		world.player.is_swimming = true
		world.player.global_position = dinghy_body.global_position + Vector3.UP * 0.4
	var wreck_position := dinghy_body.global_position
	PolishAudio.play_rig_break(wreck_position, 3)
	if is_instance_valid(dinghy_body):
		dinghy_body.queue_free()
	dinghy_body = null
	dinghy = null
	_wake = null
	GameState.story_state.set_flag(&"dinghy_launched", false)
	Events.toast_requested.emit("DINGHY WRECKED", "You are thrown clear. A spare will be recovered at the mother ship.")


func _build_wake() -> void:
	if not is_instance_valid(dinghy_body):
		return
	_wake = GPUParticles3D.new()
	_wake.name = "BowWake"
	_wake.position = Vector3(0.0, 0.05, 1.65)
	_wake.amount = 28
	_wake.lifetime = 0.9
	_wake.randomness = 0.55
	_wake.visibility_aabb = AABB(Vector3(-3, -1, -5), Vector3(6, 3, 10))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.28, 1.0)
	process.spread = 32.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.8
	process.gravity = Vector3(0.0, -0.45, 0.0)
	process.scale_min = 0.045
	process.scale_max = 0.13
	process.color = Color(0.82, 0.91, 0.98, 0.58)
	_wake.process_material = process
	var foam := SphereMesh.new()
	foam.radius = 0.09
	foam.height = 0.12
	_wake.draw_pass_1 = foam
	_wake.emitting = false
	dinghy_body.add_child(_wake)
	_wake_ribbon = TRAIL_RIBBON.build_wake(0.9, 3.0)
	_wake_ribbon.position = Vector3(0.0, -0.08, 1.7)
	dinghy_body.add_child(_wake_ribbon)


func _stop_wake() -> void:
	if is_instance_valid(_wake):
		_wake.emitting = false
		_wake_ribbon.emitting = false


func _near_mothership() -> bool:
	if not is_instance_valid(world.player_ship) or not is_instance_valid(dinghy_body):
		return false
	return dinghy_body.global_position.distance_to(world.player_ship.global_position) <= STOW_RANGE


func _auto_recover_if_lost() -> void:
	# Leave a diver's boat by the reef, including the frame between loading
	# the hull and seating its rower. Only recover an abandoned dinghy.
	if not is_instance_valid(dinghy_body) or aboard_dinghy or _seating_rower:
		return
	if not is_instance_valid(world.player_ship):
		return
	if is_instance_valid(world.player) and world.player.global_position.distance_to(dinghy_body.global_position) < 45.0:
		return
	if dinghy_body.global_position.distance_to(world.player_ship.global_position) > 80.0:
		dinghy_body.global_position = world.player_ship.global_position + world.player_ship.global_transform.basis.x * 5.0
		dinghy_body.global_position.y = 0.15
