class_name PrizeShip
extends Ship

signal prize_disabled(prize: PrizeShip)
signal prize_captured(prize: PrizeShip)

const Catalog := preload("res://src/ship/LegendaryShipCatalog.gd")
const CaptainScene := preload("res://src/story/StoryNPC.tscn")
const COMMANDEERED_HULL := 0.45
const DUEL_DECK_LAYER := 32

@export var prize_id: StringName = &"crimson_albatross"
@export var capture_distance: float = 18.0
@export var auto_gunner_range: float = 90.0
@export var broadside_arc_ratio: float = 1.15

var ship_name: String = ""
var captain_name: String = ""
var history: String = ""
var faction: StringName = &""
var is_disabled: bool = false
var is_captured: bool = false
var is_registered: bool = false
var patrol_points: Array[Vector3] = []
var patrol_index: int = 0
var identity_prompt: Label3D
var _duel_deck: AnimatableBody3D


func _ready() -> void:
	super()
	is_player_controlled = false
	is_docked = false
	_configure_from_catalog()


func _physics_process(delta: float) -> void:
	if is_captured:
		super(delta)
		return
	if is_disabled:
		current_sail = 0.0
		helm_input = 0.0
		apply_buoyancy(delta)
		_update_wake(current_sail)
		_label_disabled()
		return
	advance_flooding(delta)
	if _yield_if_beaten():
		return
	current_sail = 0.72
	var gunner_target := GameState.ship_ref
	if is_instance_valid(gunner_target) and gunner_target is Node3D:
		advance_auto_gunners(gunner_target as Node3D)
	_update_patrol_helm()
	apply_buoyancy(delta)
	apply_sailing(delta)
	_update_wake(current_sail)


func set_patrol_points(points: Array[Vector3]) -> void:
	patrol_points = points.duplicate()


func take_damage(amount: int, attacker: Node) -> void:
	if is_disabled or amount <= 0:
		return
	if is_captured:
		# Only the ship under sail can be lost. The rest of the fleet is safe at its berth.
		if GameState.ship_ref == self:
			super(amount, attacker)
		return
	var hp_before := stats.current_hp
	stats.take_damage(amount, attacker)
	_register_hull_damage(hp_before - stats.current_hp)
	_yield_if_beaten()


## Shot, burnt or flooded: a prize never sinks, she gives up.
func _yield_if_beaten() -> bool:
	var disabled_hp := maxi(1, ceili(float(stats.max_hp) * 0.15))
	if stats.current_hp > disabled_hp:
		return false
	stats.current_hp = disabled_hp
	_disable_for_boarding()
	return true


func can_be_captured(player_position: Vector3) -> bool:
	return is_disabled and not is_captured and _duel_deck == null \
		and global_position.distance_to(player_position) <= capture_distance


## The solid hull box is far below the drawn deck, so a duel gets a floor of its own. The gunners step aside.
## The ship lies still for it: waves would move the floor under the fighters.
func open_duel_deck() -> void:
	close_duel_deck()
	holds_level = true
	swell = Vector3.ZERO
	rotation = Vector3(0.0, rotation.y, 0.0)
	snap_to_waterline()
	var ends: Array = HULL_ENDS[_get_hull_size()]
	var box := BoxShape3D.new()
	box.size = Vector3(get_hull_half_width() * 2.0, 0.2, ends[1] - ends[0])
	var collision := CollisionShape3D.new()
	collision.shape = box
	_duel_deck = AnimatableBody3D.new()
	_duel_deck.name = "DuelDeck"
	_duel_deck.sync_to_physics = false
	_duel_deck.collision_layer = DUEL_DECK_LAYER
	_duel_deck.collision_mask = 0
	_duel_deck.position = Vector3(0.0, get_deck_y_offset() - 0.1, (ends[0] + ends[1]) * 0.5)
	_duel_deck.add_child(collision)
	add_child(_duel_deck)
	_show_gunners(false)


func close_duel_deck() -> void:
	if is_instance_valid(_duel_deck):
		_duel_deck.queue_free()
	_duel_deck = null
	holds_level = false
	_show_gunners(true)


func _show_gunners(shown: bool) -> void:
	var gunners := get_node_or_null("GunnerCrew") as Node3D
	if gunners:
		gunners.visible = shown


func capture_by_player() -> bool:
	return commandeer_by_player()


func commandeer_by_player() -> bool:
	if not is_disabled or is_captured:
		return false
	is_disabled = false
	is_captured = true
	is_player_controlled = false
	current_sail = 0.0
	patch_up(COMMANDEERED_HULL)
	if identity_prompt:
		identity_prompt.text = "%s\nCAPTURED — SAIL TO A FRIENDLY SHIPYARD" % ship_name.to_upper()
	_hide_old_captain()
	prize_captured.emit(self)
	return true


func register_at_yard() -> bool:
	if not is_captured or is_registered:
		return false
	is_registered = true
	if identity_prompt:
		identity_prompt.text = "%s\nREGISTERED AT FLEET ANCHORAGE" % ship_name.to_upper()
	return true


func restore_as_owned() -> void:
	is_disabled = false
	is_captured = true
	is_registered = true
	is_player_controlled = false
	current_sail = 0.0
	if identity_prompt:
		identity_prompt.text = "%s\nOWNED PRIZE" % ship_name.to_upper()
	_hide_old_captain()


## Beaten before the game was saved: she lies still again, without the cinematic.
func restore_as_disabled() -> void:
	is_disabled = true
	current_sail = 0.0
	_label_disabled()


## The key is named only where it works.
func _label_disabled() -> void:
	if identity_prompt == null:
		return
	var hint := _get_boarding_hint()
	identity_prompt.text = "%s — DISABLED\n%s%s" % [ship_name.to_upper(), hint + "  •  " if hint else "", captain_name.to_upper()]


## Beside her: the key, or what still takes it. Empty out of reach and during the duel.
func _get_boarding_hint() -> String:
	if not is_instance_valid(GameState.player_ref) or not can_be_captured(GameState.player_ref.global_position):
		return ""
	var world := get_parent() as WorldGame
	if world and world.player_aboard:
		return "LEAVE THE HELM TO BOARD"
	if world and world.get_boat_taking_interact():
		return "LEAVE THE %s BEHIND TO BOARD" % world.get_boat_taking_interact()
	if world and world.sea_encounter_director and world.sea_encounter_director.takes_interact():
		return "ANSWER THE SEA ENCOUNTER TO BOARD"
	return "[E] BOARD"


func get_condition() -> Dictionary:
	return super().merged({"disabled": is_disabled, "patrol_index": patrol_index})


func restore_condition(saved: Dictionary) -> void:
	super(saved)
	patrol_index = clampi(saved.patrol_index, 0, maxi(patrol_points.size() - 1, 0))
	if saved.disabled:
		restore_as_disabled()


## Bought modules stand where the old captain stood.
func _hide_old_captain() -> void:
	var captain := get_node_or_null("Captain") as Node3D
	if captain:
		captain.visible = false


func get_identity_text() -> String:
	return "%s — %s" % [ship_name, captain_name]


func get_capture_status_text() -> String:
	if is_captured:
		return "%s seized  •  sail it to Rooke's yard to register" % ship_name
	if is_disabled and not is_captured:
		if _duel_deck:
			return "Capt. %s fights for the ship" % captain_name
		var hint := _get_boarding_hint()
		return "HULL DISABLED  •  %s" % (hint if hint else "approach within %.0fm" % capture_distance)
	var threshold := maxi(1, ceili(float(stats.max_hp) * 0.15))
	return "Disable to ~%d HP (now %d/%d)  •  then board her  •  Capt. %s" % [
		threshold, stats.current_hp, stats.max_hp, captain_name,
	]


func advance_auto_gunners(target: Node3D) -> Array:
	if target == null or target == self or is_disabled or is_captured:
		return []
	var local_target := to_local(target.global_position)
	var horizontal_range := Vector2(local_target.x, local_target.z).length()
	if horizontal_range > auto_gunner_range or horizontal_range < 6.0:
		return []
	if absf(local_target.x) < absf(local_target.z) * broadside_arc_ratio:
		return []
	return fire_broadside(signi(local_target.x))


func _configure_from_catalog() -> void:
	var definition := Catalog.get_ship(prize_id)
	if definition.is_empty():
		prize_id = Catalog.get_ship_ids()[0]
		definition = Catalog.get_ship(prize_id)
	ship_name = String(definition.ship_name)
	captain_name = String(definition.captain_name)
	history = String(definition.history)
	faction = StringName(definition.faction)
	sail_speed = float(definition.sail_speed)
	turn_speed = float(definition.turn_speed)
	stats.max_hp = int(definition.max_hp)
	stats.current_hp = stats.max_hp
	stats.armor = int(definition.armor)
	stats.cannon_count = int(definition.cannon_count)
	stats.cannon_damage = int(definition.cannon_damage)
	_replace_hull(String(definition.hull_scene))
	_build_captain(
		String(definition.get("captain_character", "")),
		String(definition.captain_mesh),
		String(definition.captain_skin)
	)
	StoryCharacterFactory.apply_look(get_node_or_null("Captain"), definition.get("captain_look", &""))
	_build_gunner_crew()
	_build_banner(definition.banner_color as Color)
	capture_base_configuration()
	rebuild_cannon_battery()
	_build_identity_prompt()


func _replace_hull(scene_path: String) -> void:
	var old_hull := get_node_or_null("Hull")
	if old_hull:
		remove_child(old_hull)
		old_hull.queue_free()
	var hull_scene := load(scene_path) as PackedScene
	var hull := hull_scene.instantiate() as Node3D
	hull.name = "Hull"
	add_child(hull)
	move_child(hull, 0)
	_strip_static_bodies(hull)


func _build_captain(character_name: String, mesh_path: String, skin_path: String) -> void:
	var captain := CaptainScene.instantiate() as Node3D
	captain.name = "Captain"
	var factory_model: Node3D = null
	if not character_name.is_empty():
		factory_model = StoryCharacterFactory.build_model_for_character(character_name)
	if factory_model:
		var old_model := captain.get_node_or_null("Model")
		if old_model:
			old_model.free()
		factory_model.name = "Model"
		captain.add_child(factory_model)
	else:
		var mesh_instance := _find_mesh(captain)
		if mesh_instance and not mesh_path.is_empty():
			mesh_instance.mesh = load(mesh_path) as Mesh
			if not skin_path.is_empty():
				mesh_instance.skin = load(skin_path) as Skin
	if captain is StoryNPC and not character_name.is_empty():
		(captain as StoryNPC).character_source = StringName(character_name)
	captain.position = Vector3(0.0, get_deck_y_offset(-2.7), -2.7)
	captain.rotation.y = PI
	captain.scale = Vector3.ONE
	var prompt := captain.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = false
	add_child(captain)


func _build_gunner_crew() -> void:
	var existing := get_node_or_null("GunnerCrew")
	if existing:
		existing.queue_free()
	var crew_root := Node3D.new()
	crew_root.name = "GunnerCrew"
	add_child(crew_root)
	var crew_looks: Array[Dictionary] = [
		{"character": "Character_Pirate_Seaman_01"},
		{"character": "Character_Female_Pirate_01"},
	]
	for index in crew_looks.size():
		var gunner := CaptainScene.instantiate() as Node3D
		gunner.name = "Gunner%02d" % (index + 1)
		var old_model := gunner.get_node_or_null("Model")
		if old_model:
			old_model.free()
		var character_name := String(crew_looks[index].character)
		var model := StoryCharacterFactory.build_model_for_character(character_name)
		if model == null:
			gunner.free()
			continue
		model.name = "Model"
		gunner.add_child(model)
		if gunner is StoryNPC:
			(gunner as StoryNPC).character_source = StringName(character_name)
		gunner.position = Vector3(-1.05 if index == 0 else 1.05, get_deck_y_offset(), 0.35)
		gunner.rotation.y = -PI * 0.5 if index == 0 else PI * 0.5
		gunner.scale = Vector3.ONE
		var prompt := gunner.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = false
		crew_root.add_child(gunner)


func _build_banner(color: Color) -> void:
	var banner := GarrisonLoadout.make_colored_flag(color)
	banner.name = "PrizeBanner"
	fly_flag(banner)
	add_child(banner)


func _build_identity_prompt() -> void:
	identity_prompt = Label3D.new()
	identity_prompt.name = "Identity"
	identity_prompt.position = Vector3(0.0, 8.0, 0.0)
	identity_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	identity_prompt.font_size = 38
	identity_prompt.outline_size = 10
	identity_prompt.add_to_group(&"far_label")
	identity_prompt.modulate = Color(1.0, 0.78, 0.25)
	identity_prompt.no_depth_test = true
	identity_prompt.text = "%s\n%s" % [ship_name.to_upper(), captain_name.to_upper()]
	add_child(identity_prompt)


func _disable_for_boarding() -> void:
	restore_as_disabled()
	linear_velocity *= 0.25
	angular_velocity *= 0.25
	FeelPass.play_disable_cinematic(self)
	prize_disabled.emit(self)


func _update_patrol_helm() -> void:
	if patrol_points.is_empty():
		helm_input = 0.22
		return
	var target := patrol_points[patrol_index]
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var direction := global_position.direction_to(flat_target)
	var cross := get_forward_direction().cross(direction).y
	helm_input = clampf(cross * 1.8, -1.0, 1.0)
	if global_position.distance_to(flat_target) < 24.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found:
			return found
	return null
