class_name WildlifeAnimal
extends CharacterBody3D

const Catalog := preload("res://src/wildlife/WildlifeCatalog.gd")

## Knee height: an animal steps over anything lower.
const STEP_OVER := 0.3
const SETTLE_STEP := 0.5
const SETTLE_RINGS := 14
const SETTLE_SPOTS := 12
const MAX_LEAN := PI / 6.0
## Half the length of the ground patch the body leans to.
const LEAN_SPAN := 0.5
const FEET_PAD := 0.02
## Below this height is beach or sea.
const DRY_HEIGHT := 0.55

@export var species_id: StringName = &"deer"
@export var load_authored_model: bool = true

var home_position := Vector3.ZERO
var island_origin := Vector3.ZERO
var terrain: TerrainGenerator
var authored_model: Node3D
var animation_player: AnimationPlayer
var current_state: StringName = &"idle"
var current_health: int = 1
var was_harmed: bool = false
var is_dead: bool = false
## The placement pass's map of visible things, once the world is built.
var solids
## Holds the game day another animal takes its place, once it is hunted.
var hunted_flag: StringName = &""
var attacks_landed: int = 0

var _entry: Dictionary = {}
var _wander_target := Vector3.ZERO
var _decision_timer: float = 0.0
var _attack_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func configure(id: StringName, home: Vector3, terrain_source: TerrainGenerator, origin: Vector3) -> void:
	species_id = id
	home_position = home
	_wander_target = home
	terrain = terrain_source
	island_origin = origin


func _ready() -> void:
	_entry = Catalog.get_species(species_id)
	if _entry.is_empty():
		push_error("Unknown wildlife species: %s" % species_id)
		set_physics_process(false)
		return
	_rng.seed = hash("%s:%s:%s" % [species_id, home_position.x, home_position.z])
	current_health = int(_entry.get("health", 50))
	name = "%s_%s" % [String(_entry.get("display_name", species_id)), get_instance_id()]
	add_to_group("wildlife")
	if StringName(_entry.get("temperament", &"")) == &"predator":
		add_to_group("enemies")
	_build_collision()
	if load_authored_model:
		_spawn_authored_model()
	_set_state(&"graze" if _entry.get("kind", &"wild") == &"livestock" else &"wander")


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_decision_timer = maxf(_decision_timer - delta, 0.0)
	var player := GameState.player_ref as Node3D
	var distance := INF
	if is_instance_valid(player):
		distance = global_position.distance_to(player.global_position)
	var response := Catalog.choose_response(species_id, distance, was_harmed)
	match response:
		&"flee":
			_flee_from(player, delta)
		&"attack":
			_hunt_player(player, delta)
		&"graze":
			_graze(delta)
		_:
			_wander(delta)


func take_damage(amount: int, attacker: Node = null) -> bool:
	if is_dead or amount <= 0:
		return false
	was_harmed = true
	current_health = maxi(current_health - amount, 0)
	if current_health > 0:
		_play(&"Idle_HitReact1", 0.04)
		return false
	is_dead = true
	if hunted_flag != &"":
		GameState.story_state.set_flag(hunted_flag, GameState.world_time + Catalog.DAYS_AWAY)
	velocity = Vector3.ZERO
	_play(StringName(_entry.get("death_animation", &"Death")), 0.08)
	collision_layer = 0
	collision_mask = 0
	_award_harvest(attacker)
	var timer := get_tree().create_timer(8.0)
	timer.timeout.connect(queue_free)
	return true


func is_livestock() -> bool:
	return StringName(_entry.get("kind", &"wild")) == &"livestock"


func has_authored_animation(animation_name: StringName) -> bool:
	return is_instance_valid(animation_player) and animation_player.has_animation(animation_name)


func _build_collision() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = float(_entry.get("collision_radius", 0.4))
	shape.height = float(_entry.get("collision_height", 1.0))
	var collision := CollisionShape3D.new()
	collision.name = "HuntCollision"
	collision.shape = shape
	collision.position.y = shape.height * 0.5
	add_child(collision)


func _spawn_authored_model() -> void:
	var model_scene := load(String(_entry.get("model_path", ""))) as PackedScene
	if model_scene == null:
		push_error("Unable to load authored animal model for %s" % species_id)
		return
	authored_model = model_scene.instantiate() as Node3D
	authored_model.name = "Quaternius%s" % String(_entry.get("display_name", species_id))
	authored_model.scale = Vector3.ONE * float(_entry.get("scale", 1.0))
	# Quaternius glTF animals face +Z; the controller's forward vector is -Z.
	authored_model.rotation.y = PI
	add_child(authored_model)
	_disable_embedded_collisions(authored_model)
	# Soften shiny imports without stripping animal textures (Synty-compatible ecology).
	var Blend := load("res://src/world/VisualBlend.gd")
	if Blend:
		Blend.soft_harmonize_wildlife(authored_model)
	# Only the render surfaces fade. Hunting, wandering, damage, death and
	# harvest still run on the original character and collision body.
	for part: MeshInstance3D in authored_model.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = 115.0
		part.visibility_range_end_margin = 15.0
		part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	animation_player = _find_animation_player(authored_model)
	if animation_player:
		for animation_name in animation_player.get_animation_list():
			var animation := animation_player.get_animation(animation_name)
			if animation and animation_name not in [&"Death", &"Idle_HitReact1", &"Idle_HitReact2", &"Attack", &"Attack_Kick", &"Attack_Headbutt"]:
				animation.loop_mode = Animation.LOOP_LINEAR


func _wander(delta: float) -> void:
	if _decision_timer <= 0.0 or global_position.distance_to(_wander_target) < 0.6:
		_choose_wander_target(8.0 if is_livestock() else 13.0)
		_decision_timer = _rng.randf_range(2.0, 5.0)
	_move_toward(_wander_target, float(_entry.get("walk_speed", 1.0)), delta, &"move_animation")


func _graze(delta: float) -> void:
	if _decision_timer <= 0.0:
		if _rng.randf() < 0.62:
			_set_state(&"graze")
			velocity = Vector3.ZERO
			_play(StringName(_entry.get("idle_animation", &"Eating")), 0.2)
			_decision_timer = _rng.randf_range(3.0, 7.0)
		else:
			_choose_wander_target(7.0)
			_decision_timer = _rng.randf_range(2.0, 4.0)
	if current_state == &"graze":
		_snap_to_terrain()
		return
	_move_toward(_wander_target, float(_entry.get("walk_speed", 0.8)), delta, &"move_animation")


func _flee_from(threat: Node3D, delta: float) -> void:
	if not is_instance_valid(threat):
		_wander(delta)
		return
	var away := global_position - threat.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT
	var destination := global_position + away.normalized() * 10.0
	_move_toward(destination, float(_entry.get("run_speed", 5.0)), delta, &"run_animation")


func _hunt_player(player: Node3D, delta: float) -> void:
	if not is_instance_valid(player):
		_wander(delta)
		return
	var distance := global_position.distance_to(player.global_position)
	if distance <= 1.45:
		velocity = Vector3.ZERO
		_set_state(&"attack")
		_play(StringName(_entry.get("attack_animation", &"Attack")), 0.08)
		if _attack_timer <= 0.0 and player.has_method("take_damage"):
			player.take_damage(int(_entry.get("damage", 10)), self)
			attacks_landed += 1
			_attack_timer = 1.5
		return
	_move_toward(player.global_position, float(_entry.get("run_speed", 5.0)), delta, &"run_animation")


func _move_toward(destination: Vector3, speed: float, delta: float, animation_key: StringName) -> void:
	var offset := destination - global_position
	offset.y = 0.0
	if offset.length_squared() < 0.04:
		velocity = Vector3.ZERO
		return
	var direction := offset.normalized()
	for turn in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var turned := direction.rotated(Vector3.UP, turn)
		var next := global_position + turned * minf(speed * delta, offset.length())
		# One that is already wedged or wet may still walk out.
		if solids != null and not _fits(next) and _fits(global_position):
			continue
		if terrain != null and not _is_dry(next) and _is_dry(global_position):
			continue
		global_position = next
		rotation.y = lerp_angle(rotation.y, atan2(-turned.x, -turned.z), minf(delta * 7.0, 1.0))
		_set_state(&"moving")
		_play(StringName(_entry.get(String(animation_key), &"Walk")), 0.18)
		_snap_to_terrain()
		return
	velocity = Vector3.ZERO
	_wander_target = home_position
	_decision_timer = 0.0
	_play(StringName(_entry.get("idle_animation", &"Eating")), 0.2)


func _is_dry(at: Vector3) -> bool:
	return Grounding.mesh_height(terrain, at.x - island_origin.x, at.z - island_origin.z) > DRY_HEIGHT


func _choose_wander_target(radius: float) -> void:
	var angle := _rng.randf_range(-PI, PI)
	var distance := _rng.randf_range(radius * 0.35, radius)
	_wander_target = home_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	_set_state(&"moving")


## Moves an animal that stands in something to the nearest free open ground.
func settle(map) -> void:
	solids = map
	var from := global_position
	for ring in SETTLE_RINGS:
		for spot in SETTLE_SPOTS:
			var angle := TAU * float(spot) / float(SETTLE_SPOTS)
			var at := from + Vector3(cos(angle), 0.0, sin(angle)) * SETTLE_STEP * ring
			if terrain != null:
				var height := Grounding.mesh_height(terrain, at.x - island_origin.x, at.z - island_origin.z)
				if height <= DRY_HEIGHT:
					continue
				at.y = island_origin.y + height + FEET_PAD
			if _fits(at):
				global_position = at
				home_position = at
				_wander_target = at
				_snap_to_terrain()
				return


func _fits(at: Vector3) -> bool:
	return not solids.is_covered(at + Vector3.UP * STEP_OVER) and solids.blocker_at(at,
		float(_entry.get("collision_radius", 0.4)), float(_entry.get("collision_height", 1.0)),
		STEP_OVER, solids.LAYER | solids.TRUNK_LAYER) == null


## Tips the body with the slope, so that every paw meets it.
func _lean_to_ground(local: Vector3) -> void:
	if authored_model == null:
		return
	var rise_x := Grounding.mesh_height(terrain, local.x + LEAN_SPAN, local.z) - Grounding.mesh_height(terrain, local.x - LEAN_SPAN, local.z)
	var rise_z := Grounding.mesh_height(terrain, local.x, local.z + LEAN_SPAN) - Grounding.mesh_height(terrain, local.x, local.z - LEAN_SPAN)
	var normal := global_basis.inverse() * Vector3(-rise_x, LEAN_SPAN * 2.0, -rise_z).normalized()
	var lean := Quaternion(Vector3.UP, normal.normalized())
	if lean.get_angle() > MAX_LEAN:
		lean = Quaternion(lean.get_axis().normalized(), MAX_LEAN)
	authored_model.basis = (Basis(lean) * Basis(Vector3.UP, PI)).scaled_local(Vector3.ONE * float(_entry.get("scale", 1.0)))


func _snap_to_terrain() -> void:
	if terrain == null:
		return
	var local := global_position - island_origin
	var height := Grounding.mesh_height(terrain, local.x, local.z)
	if height > DRY_HEIGHT:
		global_position.y = island_origin.y + height + FEET_PAD
		_lean_to_ground(local)
	else:
		# Reject a target that wandered onto the beach or into the ocean.
		_wander_target = home_position


func _award_harvest(_attacker: Node) -> void:
	var drops: Dictionary = _entry.get("drops", {})
	var left_behind := false
	for item_id in drops:
		var taken := mini(int(drops[item_id]), ShipStats.player_room_for(String(item_id)))
		left_behind = left_behind or taken < int(drops[item_id])
		if taken > 0:
			GameState.add_item(String(item_id), taken)
	if left_behind:
		Events.toast_requested.emit("HOLD", ShipStats.HOLD_FULL)
	GameState.campaign_state.record_livelihood_yield(&"hunting", String(species_id), int(_entry.get("hunting_xp", 10)))
	Events.sandbox_action.emit(&"hunting", species_id, 1)
	if is_livestock():
		GameState.story_state.adjust_morality(-18, "Harmed protected settlement livestock")
		GameState.campaign_state.modify_reputation(&"merchants", -12)
		var harmed := int(GameState.story_state.get_flag(&"livestock_harmed", 0)) + 1
		GameState.story_state.set_flag(&"livestock_harmed", harmed)
		Events.sandbox_action.emit(&"livestock_harmed", species_id, 1)
	elif species_id == &"wolf":
		var culls := int(GameState.story_state.get_flag(&"wolf_culls", 0)) + 1
		GameState.story_state.set_flag(&"wolf_culls", culls)
		GameState.campaign_state.modify_reputation(&"islanders", 1)


func _set_state(next_state: StringName) -> void:
	current_state = next_state


func _play(animation_name: StringName, blend: float) -> void:
	if animation_player and animation_player.has_animation(animation_name) and animation_player.current_animation != animation_name:
		animation_player.play(animation_name, blend)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _disable_embedded_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_embedded_collisions(child)
