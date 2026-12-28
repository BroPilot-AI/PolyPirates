extends Node

## FEEL-PASS combat juice — hit-stop, intensity-scaled camera shake, impact pulses.
## Owns event-driven feel so combat reads weighty.

const HIT_STOP_COOLDOWN_MSEC := 100
const DEFAULT_HIT_SCALE := 0.07

var enabled: bool = true
var _hit_stop_busy: bool = false
var _cooldown_until_msec: int = 0
var _suppress_enemy_hit_until_msec: int = 0
var _cinematic_busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.connect(_on_player_damaged)
	if not Events.enemy_damaged.is_connected(_on_enemy_damaged):
		Events.enemy_damaged.connect(_on_enemy_damaged)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)
	if not Events.ship_damaged.is_connected(_on_ship_damaged):
		Events.ship_damaged.connect(_on_ship_damaged)
	if not Events.cannon_fired.is_connected(_on_cannon_fired):
		Events.cannon_fired.connect(_on_cannon_fired)
	if not Events.projectiles_impacted.is_connected(_on_projectiles_impacted):
		Events.projectiles_impacted.connect(_on_projectiles_impacted)
	if not Events.player_gun_fired.is_connected(_on_player_gun_fired):
		Events.player_gun_fired.connect(_on_player_gun_fired)


func request_hit_stop(duration_sec: float = 0.045, time_scale: float = DEFAULT_HIT_SCALE) -> void:
	if not enabled or duration_sec <= 0.0:
		return
	var now := Time.get_ticks_msec()
	# Single time_scale arbiter: never dip while any time effect owns the scale.
	if _hit_stop_busy or _cinematic_busy or now < _cooldown_until_msec:
		return
	_hit_stop_busy = true
	_cooldown_until_msec = now + HIT_STOP_COOLDOWN_MSEC
	Engine.time_scale = clampf(time_scale, 0.02, 1.0)
	await get_tree().create_timer(duration_sec, true, true, true).timeout
	# A cinematic may have preempted this hit-stop; only the live owner restores.
	if _hit_stop_busy:
		Engine.time_scale = 1.0
	_hit_stop_busy = false


func request_shake(strength: float, duration: float = 0.18) -> void:
	if not enabled or strength <= 0.0:
		return
	var cam := _find_player_camera()
	if cam != null and cam.has_method("add_shake"):
		cam.add_shake(strength, duration)


func pulse_player_gun(family: StringName = &"pistol") -> void:
	match family:
		&"rifle", &"musket":
			request_shake(0.16, 0.16)
		&"double":
			request_shake(0.14, 0.14)
		_:
			request_shake(0.10, 0.12)


func pulse_melee_hit(heavy: bool = false) -> void:
	# Melee already juiced here — ignore the paired enemy_damaged tick.
	_suppress_enemy_hit_until_msec = Time.get_ticks_msec() + 80
	if heavy:
		request_shake(0.18, 0.2)
		request_hit_stop(0.065, 0.05)
	else:
		request_shake(0.12, 0.15)
		request_hit_stop(0.04, 0.07)


func pulse_parry() -> void:
	request_shake(0.14, 0.16)
	request_hit_stop(0.07, 0.05)


func pulse_player_hurt(amount: int) -> void:
	var strength := clampf(0.16 + float(amount) * 0.004, 0.16, 0.34)
	request_shake(strength, 0.24)
	if amount >= 18:
		request_hit_stop(0.05, 0.08)


func pulse_enemy_hit(amount: int) -> void:
	# Light confirmation on gun/melee damage that did not go through pulse_melee_hit.
	if amount <= 0:
		return
	request_shake(clampf(0.08 + float(amount) * 0.002, 0.08, 0.16), 0.12)


func pulse_enemy_kill() -> void:
	request_shake(0.15, 0.2)
	request_hit_stop(0.055, 0.06)


func pulse_ship_impact(amount: int) -> void:
	if amount <= 0:
		return
	var strength := clampf(0.18 + float(amount) * 0.0035, 0.18, 0.42)
	request_shake(strength, 0.26)
	if amount >= 22:
		request_hit_stop(0.055, 0.08)


func pulse_broadside_fire(projectile_count: int = 1) -> void:
	var strength := clampf(0.18 + float(projectile_count) * 0.04, 0.18, 0.32)
	request_shake(strength, 0.18)
	if projectile_count >= 2:
		request_hit_stop(0.03, 0.12)


func pulse_cannon_impact(damage: int) -> void:
	var strength := clampf(0.14 + float(damage) * 0.003, 0.14, 0.36)
	request_shake(strength, 0.2)
	if damage >= 20:
		request_hit_stop(0.04, 0.09)


func pulse_explosion(strength: float = 1.0) -> void:
	request_shake(clampf(0.32 * strength, 0.22, 0.58), 0.42)
	request_hit_stop(0.065, 0.07)


func play_disable_cinematic(target: Node3D, duration_sec: float = 0.46) -> void:
	if not enabled or _cinematic_busy or not is_instance_valid(target):
		return
	# The cinematic outranks a pending hit-stop: clear its flag so the stale
	# hit-stop timer cannot restore time_scale mid-cinematic.
	_hit_stop_busy = false
	_cinematic_busy = true
	Engine.time_scale = 0.22
	var cam := _find_player_camera()
	if cam != null and cam.has_method("begin_cinematic_focus"):
		cam.begin_cinematic_focus(target, duration_sec)
	request_shake(0.3, duration_sec)
	await get_tree().create_timer(duration_sec, true, true, true).timeout
	if _cinematic_busy:
		Engine.time_scale = 1.0
	_cinematic_busy = false


func cancel_time_effects() -> void:
	_hit_stop_busy = false
	_cinematic_busy = false
	Engine.time_scale = 1.0


func is_hit_stop_active() -> bool:
	return _hit_stop_busy


func _on_player_gun_fired(_position: Vector3, family: StringName) -> void:
	pulse_player_gun(family)


func _on_player_damaged(amount: int, _attacker: Node) -> void:
	pulse_player_hurt(amount)


func _on_enemy_damaged(_enemy: Node, amount: int) -> void:
	# Melee path already calls pulse_melee_hit; this covers gun/projectile hits.
	if Time.get_ticks_msec() < _suppress_enemy_hit_until_msec:
		return
	if amount >= 8:
		pulse_enemy_hit(amount)


func _on_enemy_killed(enemy: Node, killer: Node) -> void:
	var player := GameState.player_ref as Node3D
	if not is_instance_valid(player) or not is_instance_valid(enemy) or not enemy is Node3D:
		return
	if killer != null and killer != player and killer != GameState.ship_ref:
		return
	if player.global_position.distance_to((enemy as Node3D).global_position) > 18.0:
		return
	pulse_enemy_kill()


func _on_ship_damaged(amount: int, _attacker: Node, ship: Node) -> void:
	# Juice only when the player's tracked hull takes the hit.
	if not is_instance_valid(ship) or ship != GameState.ship_ref:
		return
	pulse_ship_impact(amount)


func _on_cannon_fired(ship: Node, _cannon_index: int) -> void:
	if not is_instance_valid(ship):
		return
	if ship.get("is_player_controlled") != true:
		return
	# Per-gun tick; broadside path also calls pulse_broadside_fire once for weight.
	request_shake(0.1, 0.1)


func _on_projectiles_impacted(position: Vector3, damage: int) -> void:
	var player := GameState.player_ref as Node3D
	if not is_instance_valid(player):
		return
	if player.global_position.distance_to(position) > 48.0:
		return
	pulse_cannon_impact(damage)


func _find_player_camera() -> Node:
	var player := GameState.player_ref as Node
	if not is_instance_valid(player):
		return null
	var cam := player.get_node_or_null("CameraPivot")
	if cam != null:
		return cam
	return player.get_node_or_null("PlayerCamera")
