class_name KrakenSightDirector
extends Node

## Shining Force II-inspired open-water Kraken encounter.
## First contact is an ominous sighting. The next qualifying contact surrounds
## the ship with eight legs, two stronger arms, and a guarded head.

const TENTACLE_SCENE := "res://Assets/Quaternius/PirateKit/Characters_Tentacle.tscn"
const Rules := preload("res://src/world/KrakenBattleRules.gd")
const PartScript := preload("res://src/world/KrakenPart.gd")
const Blend := preload("res://src/world/VisualBlend.gd")

const RETREAT_DISTANCE := 175.0
## How far from the keel her arms rise.
const REACH := 80.0
const ATTACK_TELEGRAPH_SECONDS := 0.85

var world: WorldGame
var _cooldown: float = 90.0
var _active_root: Node3D
var _sight_timer: float = 0.0
var _battle_active: bool = false
var _head_exposed: bool = false
var _battle_origin: Vector3 = Vector3.ZERO
var _parts: Dictionary = {}
var _defeated_limb_count: int = 0
var _attack_timer: float = 4.0
var _attack_cursor: int = 0
var _attack_pending: bool = false
var _blocked_toast_until_msec: int = 0


func setup(owner_world: WorldGame) -> void:
	world = owner_world


func _process(delta: float) -> void:
	if _battle_active:
		_update_battle(delta)
		return
	if not is_instance_valid(world) or not is_instance_valid(world.player_ship):
		return
	if not world.player_aboard:
		return
	if bool(GameState.story_state.get_flag(&"opening_complete", false)) == false:
		return
	if is_instance_valid(world.story_director) and world.story_director.has_method("is_story_active") \
			and world.story_director.is_story_active():
		return
	if is_instance_valid(_active_root):
		_sight_timer -= delta
		_drift_tentacles(delta)
		if _sight_timer <= 0.0:
			_despawn()
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	if not _conditions_ok():
		_cooldown = 25.0
		return
	_spawn_contact()
	if not _battle_active:
		_cooldown = 220.0 + float(absi(Time.get_ticks_msec()) % 80)


func is_active() -> bool:
	return _battle_active


func get_active_encounter_id() -> StringName:
	return &"kraken_battle" if _battle_active else &""


func get_objective_text() -> String:
	if not _battle_active:
		return ""
	if _head_exposed:
		return "KRAKEN — DESTROY THE HEAD"
	return "KRAKEN — BREAK THE RING OF LIMBS"


func get_status_text() -> String:
	if not _battle_active:
		return ""
	if _head_exposed:
		var head := _parts.get(&"kraken_head") as KrakenPart
		if is_instance_valid(head):
			return "Head %d/%d  •  surviving limbs still strike" % [head.current_hp, head.max_hp]
		return "The head is exposed"
	return "%d more limbs to expose the head  •  Q broadside side  •  Space fire" % Rules.remaining_to_expose(_defeated_limb_count)


func get_guidance_target() -> Vector3:
	if not _battle_active:
		return Vector3.ZERO
	var desired_id := &"kraken_head" if _head_exposed else _nearest_alive_limb_id()
	var part := _parts.get(desired_id) as KrakenPart
	return part.global_position + Vector3.UP * 6.0 if is_instance_valid(part) else _battle_origin


func _conditions_ok() -> bool:
	var ship: Ship = world.player_ship
	if not is_instance_valid(ship):
		return false
	if is_instance_valid(world.sea_encounter_director) \
			and world.sea_encounter_director.has_method("get_active_encounter_id") \
			and world.sea_encounter_director.get_active_encounter_id() != &"":
		return false
	for reach: float in [REACH / 2.0, REACH]:
		for turn in 16:
			if not ship.is_open_water(ship.global_position + Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 16.0)):
				return false
	var night := false
	if is_instance_valid(world.day_night):
		var time_of_day: float = world.day_night.time_of_day
		night = time_of_day >= 0.72 or time_of_day < 0.2
	var weather := world.get_node_or_null("Weather")
	var rough := weather != null and float(weather.get("wind_strength")) >= 1.15
	return night or rough


func _spawn_contact() -> void:
	var sightings := int(GameState.story_state.get_flag(&"kraken_sight_count", 0))
	var defeated := bool(GameState.story_state.get_flag(&"kraken_defeated", false))
	if Rules.should_start_battle(sightings, defeated):
		_start_battle()
	else:
		_spawn_sighting()


func _spawn_sighting() -> void:
	var packed := _load_tentacle_scene()
	if packed == null:
		return
	var ship: Ship = world.player_ship
	var forward := ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	_active_root = Node3D.new()
	_active_root.name = "KrakenBrush"
	world.add_child(_active_root)
	_active_root.global_position = ship.global_position + forward * 70.0 + lateral * 36.0
	_active_root.global_position.y = -4.0
	for index in 3:
		var tentacle := packed.instantiate() as Node3D
		if tentacle == null:
			continue
		_active_root.add_child(tentacle)
		tentacle.position = Vector3(float(index - 1) * 9.0, float(index) * -0.4, float(index) * -5.0)
		tentacle.scale = Vector3.ONE * (3.2 + float(index) * 0.45)
		tentacle.rotation.y = float(index) * 0.85 + 0.4
		tentacle.rotation.x = deg_to_rad(-8.0)
		Blend.harmonize_myth_silhouette(tentacle)
		_play_idle_if_any(tentacle)
	_sight_timer = 14.0
	var sight_count := int(GameState.story_state.get_flag(&"kraken_sight_count", 0)) + 1
	GameState.story_state.set_flag(&"kraken_sighted", true)
	GameState.story_state.set_flag(&"kraken_sight_count", sight_count)
	if bool(GameState.story_state.get_flag(&"kraken_defeated", false)):
		Events.toast_requested.emit("THE DEEP REMEMBERS", "Broken coils rise once, then slip beneath your keel.")
	elif sight_count == 1:
		Events.toast_requested.emit("SOMETHING IN THE DEEP", "Dark coils break the swell far off the bow…")
	else:
		Events.toast_requested.emit("THE DEEP AGAIN", "The ring closes. Next time, it will strike.")
	Events.sandbox_action.emit(&"myth", &"kraken_sight", 1)


func _start_battle() -> void:
	var packed := _load_tentacle_scene()
	if packed == null or not is_instance_valid(world.player_ship):
		return
	_battle_active = true
	_head_exposed = false
	_defeated_limb_count = 0
	_attack_pending = false
	_attack_cursor = 0
	_attack_timer = 3.2
	_parts.clear()
	var ship: Ship = world.player_ship
	_battle_origin = ship.global_position
	var forward := ship.get_forward_direction()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	_active_root = Node3D.new()
	_active_root.name = "KrakenBattle"
	world.add_child(_active_root)
	for entry in Rules.create_spawn_plan():
		var part := PartScript.new() as KrakenPart
		_active_root.add_child(part)
		var offset := entry.get("offset", Vector2.ZERO) as Vector2
		part.global_position = _battle_origin + lateral * offset.x + forward * offset.y
		part.global_position.y = -4.0 if StringName(entry.get("part_type", &"leg")) != &"head" else -3.0
		part.configure(entry, packed, ship)
		part.invulnerable = StringName(entry.get("part_type", &"leg")) == &"head"
		part.damaged.connect(_on_part_damaged)
		part.damage_blocked.connect(_on_part_damage_blocked)
		part.defeated.connect(_on_part_defeated)
		_parts[part.part_id] = part
	GameState.story_state.set_flag(&"kraken_battle_started", true)
	GameState.story_state.set_flag(&"kraken_sight_count", int(GameState.story_state.get_flag(&"kraken_sight_count", 1)) + 1)
	Events.toast_requested.emit(
		"THE KRAKEN",
		"Eight legs and two killing arms close around the hull. Break most of them to expose the head.",
	)
	Events.sandbox_action.emit(&"myth", &"kraken_battle_started", 1)
	FeelPass.request_shake(0.42, 0.8)


func _update_battle(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player_ship):
		_abort_battle("The sea closes over the abandoned fight.")
		return
	var ship: Ship = world.player_ship
	if ship.stats.is_sinking():
		_abort_battle("The Kraken drags the sinking hull from the ring.")
		return
	if not world.player_aboard or ship.global_position.distance_to(_battle_origin) > RETREAT_DISTANCE:
		_abort_battle("You escape the ring. The Kraken will remember the retreat.")
		return
	_attack_timer -= delta
	if _attack_timer > 0.0 or _attack_pending:
		return
	var attacker := _pick_attacker()
	if attacker == null:
		return
	_perform_attack(attacker)
	_attack_timer = 3.4 if _head_exposed else 4.6


func _pick_attacker() -> KrakenPart:
	var attackers: Array[KrakenPart] = []
	for value in _parts.values():
		var part := value as KrakenPart
		if not is_instance_valid(part) or part.current_hp <= 0:
			continue
		if part.part_type == &"head" and not _head_exposed:
			continue
		attackers.append(part)
	if attackers.is_empty():
		return null
	_attack_cursor %= attackers.size()
	var selected := attackers[_attack_cursor]
	_attack_cursor = (_attack_cursor + 1) % attackers.size()
	return selected


func _perform_attack(part: KrakenPart) -> void:
	_attack_pending = true
	part.telegraph_attack()
	if part.part_type == &"head":
		Events.toast_requested.emit("BUBBLE BREATH", "Turn the bow or brace—the deep is about to break over you.")
	else:
		_spawn_attack_marker(part.global_position, Color(0.24, 0.58, 0.72, 0.55))
	await get_tree().create_timer(ATTACK_TELEGRAPH_SECONDS).timeout
	if not _battle_active or not is_instance_valid(part) or not is_instance_valid(world.player_ship):
		_attack_pending = false
		return
	if part.part_type == &"head":
		_spawn_bubble_breath(part.global_position, world.player_ship.global_position)
	else:
		_spawn_attack_marker(world.player_ship.global_position, Color(0.72, 0.84, 0.9, 0.58))
	world.player_ship.take_damage(part.attack_damage, part)
	FeelPass.request_shake(0.4 if part.part_type == &"head" else 0.28, 0.42)
	_attack_pending = false


func _on_part_damaged(_part: KrakenPart, _amount: int) -> void:
	pass


func _on_part_damage_blocked(_part: KrakenPart) -> void:
	var now := Time.get_ticks_msec()
	if now < _blocked_toast_until_msec:
		return
	_blocked_toast_until_msec = now + 1600
	Events.toast_requested.emit("THE HEAD IS GUARDED", "Break eight of the ten surrounding limbs first.")


func _on_part_defeated(part: KrakenPart) -> void:
	# KrakenPart sinks and queues itself after emitting this signal. Do not keep
	# the soon-to-be-freed object in the typed attack/guidance registry: casting
	# that stale Variant on later frames produces a script error every tick.
	_parts.erase(part.part_id)
	if not _battle_active:
		return
	if part.part_type == &"head":
		_complete_victory()
		return
	_defeated_limb_count += 1
	Events.sandbox_action.emit(&"myth", &"kraken_limb_severed", 1)
	FeelPass.request_shake(0.32, 0.35)
	if not _head_exposed and Rules.is_head_exposed(_defeated_limb_count):
		_head_exposed = true
		var head := _parts.get(&"kraken_head") as KrakenPart
		if is_instance_valid(head):
			head.set_exposed()
		Events.toast_requested.emit("THE HEAD RISES", "Its guard is broken. Turn the guns on the Kraken's head!")
		FeelPass.request_shake(0.5, 0.9)
	else:
		var remaining := Rules.remaining_to_expose(_defeated_limb_count)
		if remaining > 0:
			Events.toast_requested.emit("LIMB SEVERED", "%d more before the head loses its guard." % remaining)


func _complete_victory() -> void:
	_battle_active = false
	_attack_pending = false
	# Keep the sighting countdown from insta-despawning the carcass before the
	# 2.5s victory dwell below runs.
	_sight_timer = 4.0
	var reward := Rules.get_first_victory_reward()
	GameState.gold += reward
	Events.gold_changed.emit(reward)
	GameState.story_state.set_flag(&"kraken_defeated", true)
	GameState.story_state.set_flag(&"kraken_battle_started", false)
	GameState.story_state.set_flag(&"kraken_trophy", &"eye_of_the_deep")
	Events.sandbox_action.emit(&"myth", &"kraken_defeated", 1)
	Events.checkpoint_requested.emit("Kraken beaten")
	Events.toast_requested.emit(
		"KRAKEN VANQUISHED — %dG" % reward,
		"The ring collapses. You keep the Eye of the Deep as proof.",
	)
	FeelPass.request_shake(0.58, 1.2)
	await get_tree().create_timer(2.5).timeout
	_despawn()
	_cooldown = 300.0


func _abort_battle(reason: String) -> void:
	_battle_active = false
	_attack_pending = false
	GameState.story_state.set_flag(&"kraken_battle_started", false)
	GameState.story_state.set_flag(
		&"kraken_retreats",
		int(GameState.story_state.get_flag(&"kraken_retreats", 0)) + 1,
	)
	Events.toast_requested.emit("ESCAPED THE KRAKEN", reason)
	_despawn()
	_cooldown = 90.0


func _nearest_alive_limb_id() -> StringName:
	if not is_instance_valid(world) or not is_instance_valid(world.player_ship):
		return &""
	var best_id: StringName = &""
	var best_distance := INF
	for key in _parts:
		var part := _parts[key] as KrakenPart
		if not is_instance_valid(part) or part.current_hp <= 0 or part.part_type == &"head":
			continue
		var distance := world.player_ship.global_position.distance_squared_to(part.global_position)
		if distance < best_distance:
			best_distance = distance
			best_id = StringName(key)
	return best_id


func _spawn_attack_marker(position: Vector3, color: Color) -> void:
	if not is_instance_valid(_active_root):
		return
	var marker := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 16
	mesh.rings = 6
	marker.mesh = mesh
	marker.scale = Vector3(2.0, 0.12, 2.0)
	marker.material_override = _make_effect_material(color)
	_active_root.add_child(marker)
	marker.global_position = Vector3(position.x, 0.15, position.z)
	var tween := marker.create_tween()
	tween.set_parallel(true)
	tween.tween_property(marker, "scale", Vector3(8.0, 0.06, 8.0), 0.8)
	tween.tween_property(marker, "rotation:y", TAU, 0.8)
	tween.set_parallel(false)
	tween.tween_callback(Callable(marker, "queue_free"))


func _spawn_bubble_breath(origin: Vector3, destination: Vector3) -> void:
	if not is_instance_valid(_active_root):
		return
	for index in 3:
		var bubble := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 1.1
		mesh.height = 2.2
		mesh.radial_segments = 12
		mesh.rings = 6
		bubble.mesh = mesh
		bubble.global_position = origin + Vector3.UP * (4.0 + float(index))
		bubble.material_override = _make_effect_material(Color(0.22, 0.7, 0.88, 0.5))
		_active_root.add_child(bubble)
		var target := destination + Vector3(float(index - 1) * 1.4, 2.0, 0.0)
		var tween := bubble.create_tween()
		tween.set_parallel(true)
		tween.tween_property(bubble, "global_position", target, 0.72 + float(index) * 0.08)
		tween.tween_property(bubble, "scale", Vector3.ONE * 2.3, 0.72)
		tween.set_parallel(false)
		tween.tween_callback(Callable(bubble, "queue_free"))


func _make_effect_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = 1.35
	return material


func _drift_tentacles(delta: float) -> void:
	if not is_instance_valid(_active_root):
		return
	_active_root.position.y += sin(Time.get_ticks_msec() * 0.0015) * 0.15 * delta * 10.0
	_active_root.rotate_y(delta * 0.05)


func _load_tentacle_scene() -> PackedScene:
	if not ResourceLoader.exists(TENTACLE_SCENE) \
			and not FileAccess.file_exists(ProjectSettings.globalize_path(TENTACLE_SCENE)):
		return null
	return load(TENTACLE_SCENE) as PackedScene


func _play_idle_if_any(node: Node) -> void:
	var animation_player := _find_animation_player(node)
	if animation_player == null:
		return
	for animation_name in animation_player.get_animation_list():
		var lowered := String(animation_name).to_lower()
		if lowered.contains("idle") or lowered.contains("swim") or lowered.contains("loop"):
			animation_player.play(animation_name)
			return
	if not animation_player.get_animation_list().is_empty():
		animation_player.play(animation_player.get_animation_list()[0])


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _despawn() -> void:
	if is_instance_valid(_active_root):
		_active_root.queue_free()
	_active_root = null
	_parts.clear()
