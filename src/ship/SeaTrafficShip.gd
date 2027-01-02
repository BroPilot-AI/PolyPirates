class_name SeaTrafficShip
extends Ship

## An escort follows this far astern, and turns away inside the smaller distance.
const ESCORT_SPACING := 60.0
const ESCORT_ROOM := 45.0
const CREW_SCENE := preload("res://src/story/StoryNPC.tscn")
const SANDBOX_REACTIONS := preload("res://src/sandbox/SandboxReactions.gd")
const Captains := preload("res://src/ship/CaptainLedger.gd")

signal mission_disabled(ship: SeaTrafficShip)

const PURSUIT_RANGE: float = 100.0
const SINK_SPEED: float = 2.0
## Deep enough to cover the mast tops of the tallest hull.
const SINK_DEPTH: float = 32.0
## Gold fished out of a wreck the captain made, lowest and highest by role.
const PLUNDER_GOLD: Dictionary = {
	&"merchant": Vector2i(35, 60),
	&"navy": Vector2i(40, 55),
	&"privateer": Vector2i(35, 50),
	&"neutral": Vector2i(25, 35),
	&"outlaw": Vector2i(30, 45),
}
const PLUNDER_GOODS: Array[String] = ["sugar", "rum", "timber", "cloth", "spices", "iron"]
## Open deck on every hull size: either side of the mast, and on the hatch behind it.
const CREW_SPOTS: Array[Vector3] = [Vector3(-0.9, 0.0, 0.3), Vector3(0.9, 0.0, 0.3), Vector3(0.45, 0.0, -2.2)]

var profile_id: StringName = &""
var display_name: String = "Passing Vessel"
var traffic_role: StringName = &"neutral"
var faction_id: StringName = &"unaffiliated"
var route_points: Array[Vector3] = []
var route_index: int = 0
var _manifest_port := &""
var _manifest_item := ""
## Offshore turning points from Port Royal to Mansion Isle. These are
## navigational marks only. Only the two real ports exchange cargo.
const BRIG_CHANNEL := [Vector3(630, 0, -215), Vector3(300, 0, -180),
	Vector3(-420, 0, -115), Vector3(-675, 0, -128)]
var _next_mark := 0
const Escort := preload("res://src/ship/BrigEscort.gd")
var _escort: Escort
var hostile_by_default: bool = false
var provoked: bool = false
var consequence_reported: bool = false
var crew_root: Node3D
## Story ships can opt out of the generic piracy penalty when a faction has
## explicitly authorized the engagement.
var suppress_standard_consequences: bool = false
## Mission targets stop at a damaged-but-boardable threshold instead of sinking.
var disable_instead_of_sink: bool = false
var mission_damage_enabled: bool = true
var disabled_threshold_ratio: float = 0.15
var _mission_disabled: bool = false
var behavior_state: StringName = &"patrol"
var convoy_leader: SeaTrafficShip
var convoy_spacing: float = 18.0
var escort_target: SeaTrafficShip
var port_wait_seconds: float = 4.0
var _port_wait_remaining: float = 0.0
var identification_label: Label3D
var _distressed: bool = false
var _assisted: bool = false
var combat_target: Ship
var conflict_origin: StringName = &""
var _personal_rival_damage_reported: bool = false
var _sunk: bool = false
## Fire and flooding name no attacker, so the last named one owns the sinking.
var _captain_hit_last: bool = false
var _sink_elapsed: float = 0.0


static func choose_behavior(role: StringName, hostile: bool, was_provoked: bool, target_distance: float, has_escort: bool) -> StringName:
	if was_provoked and role in [&"merchant", &"neutral"] and target_distance <= PURSUIT_RANGE:
		return &"flee"
	if hostile and target_distance <= PURSUIT_RANGE:
		return &"pursuit"
	if role == &"privateer" and has_escort:
		return &"escort"
	if role in [&"merchant", &"neutral"]:
		return &"trade"
	return &"patrol"


static func format_identification(ship_name: String, faction: StringName, role: StringName) -> String:
	var faction_name := String(faction).replace("_", " ").to_upper()
	if faction == &"merchants":
		faction_name = "MERCHANT COMPACT"
	elif faction == &"pirates":
		faction_name = "FREE CAPTAINS"
	elif faction == &"navy":
		faction_name = "CROWN NAVY"
	return "%s\n%s • %s" % [ship_name.to_upper(), faction_name, String(role).replace("_", " ").to_upper()]


static func is_attack_witnessed(victim_role: StringName, witnesses: Array[Dictionary], witness_range: float = 140.0) -> bool:
	# Organized crews can report an attack against their own hull. Truly
	# unaffiliated boats only create Crown heat when another lawful ship sees it.
	if victim_role in [&"merchant", &"navy", &"privateer"]:
		return true
	for witness in witnesses:
		if StringName(witness.get("role", &"outlaw")) == &"outlaw":
			continue
		if float(witness.get("distance", INF)) <= witness_range and bool(witness.get("line_of_sight", false)):
			return true
	return false


static func get_convoy_sail_factor(distance_to_leader: float, desired_spacing: float) -> float:
	if distance_to_leader < desired_spacing * 0.65:
		return 0.45
	if distance_to_leader < desired_spacing * 1.35:
		return 0.75
	return 1.0


static func get_navy_hostility_threshold(has_honest_customs: bool) -> int:
	# Publicly cleaning Fortaleza customs gives legitimate captains more room
	# before patrol commanders treat heat as proof of outlawry.
	return 40 if has_honest_customs else 25


func _ready() -> void:
	super()
	is_player_controlled = false
	is_docked = false
	current_sail = 0.62
	stats.ship_sinking.connect(_begin_sinking)


func configure(new_profile_id: StringName, profile: Dictionary, route: Array[Vector3]) -> void:
	profile_id = new_profile_id
	display_name = String(profile.get("display_name", "Passing Vessel"))
	traffic_role = StringName(profile.get("role", &"neutral"))
	faction_id = StringName(profile.get("faction", &"unaffiliated"))
	hostile_by_default = bool(profile.get("hostile_by_default", false))
	route_points = route.duplicate()
	sail_speed = float(profile.get("sail_speed", 8.0))
	stats.cannon_count = int(profile.get("cannon_count", 4))
	_replace_hull(String(profile.get("hull_scene", "")))
	_build_flag(String(profile.get("flag_scene", "")))
	_build_crew(profile.get("crew", []) as Array)
	rebuild_cannon_battery()
	set_meta("traffic_role", traffic_role)
	set_meta("faction", faction_id)
	behavior_state = choose_behavior(traffic_role, hostile_by_default, false, INF, false)
	_build_identification_label()


func place_frozen_at_route_waterline(route_point: Vector3) -> void:
	# Frozen mission ships never run buoyancy, so they must spawn exactly at
	# their own hull's waterline instead of inheriting the route's +0.45 m lift.
	global_position = Vector3(route_point.x, -waterline_depth, route_point.z)


func set_convoy(new_leader: SeaTrafficShip, spacing: float = 18.0) -> void:
	convoy_leader = new_leader
	convoy_spacing = spacing


func set_escort_target(target: SeaTrafficShip) -> void:
	escort_target = target
	convoy_spacing = ESCORT_SPACING


func set_combat_target(target: Ship, origin: StringName = &"faction_battle") -> bool:
	if target == null or target == self:
		return false
	combat_target = target
	conflict_origin = origin
	return true


func clear_combat_target() -> void:
	combat_target = null
	conflict_origin = &""


func has_live_combat_target() -> bool:
	return is_instance_valid(combat_target) and combat_target.stats.current_hp > 0


func _physics_process(delta: float) -> void:
	if _sunk:
		_advance_sinking(delta)
		return
	advance_flooding(delta)
	if _escort:
		_advance_escort(delta)
	_update_behavior(delta)
	_apply_shore_avoidance_helm()
	apply_buoyancy(delta)
	apply_sailing(delta)
	_update_wake(current_sail)
	_update_identification()
	if is_instance_valid(combat_target):
		_advance_auto_gunners(combat_target)
	elif is_hostile_to_player() and is_instance_valid(GameState.ship_ref) \
			and get_sighted_distance(GameState.ship_ref as Node3D) <= PURSUIT_RANGE:
		_advance_auto_gunners(GameState.ship_ref as Node3D)


func _begin_sinking() -> void:
	# Fire and flooding can also empty a story ship's hull. Those stay afloat.
	if _sunk or disable_instead_of_sink:
		return
	_sunk = true
	_settle_manifest(false)
	behavior_state = &"sinking"
	_update_identification()
	if is_instance_valid(identification_label):
		identification_label.top_level = true
	clear_combat_target()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_update_wake(0.0)
	if provoked and _captain_hit_last:
		_give_up_plunder()
	Events.ship_sank.emit(self)


func _give_up_plunder() -> void:
	var range_: Vector2i = PLUNDER_GOLD.get(traffic_role, PLUNDER_GOLD[&"neutral"])
	var gold := randi_range(range_.x, range_.y)
	GameState.gold += gold
	Events.gold_changed.emit(gold)
	var haul := "%dG" % gold
	var captain := GameState.ship_ref as Ship
	if traffic_role == &"merchant" and is_instance_valid(captain) and captain.stats.get_cargo_remaining() > 0:
		var goods: String = PLUNDER_GOODS.pick_random()
		GameState.add_item(goods, 1)
		haul += " and %s" % ItemDatabase.get_item_name(goods)
	Events.toast_requested.emit("PLUNDER", "You fish %s from the wreck of %s." % [haul, display_name])


func _advance_sinking(delta: float) -> void:
	_sink_elapsed += delta
	global_position.y -= SINK_SPEED * minf(_sink_elapsed / 5.0, 1.0) * delta
	rotate_object_local(Vector3.RIGHT, 0.02 * delta)
	if global_position.y < -SINK_DEPTH:
		queue_free()


func take_damage(amount: int, attacker: Node) -> void:
	if disable_instead_of_sink and not mission_damage_enabled:
		return
	if _mission_disabled or _sunk:
		return
	var hp_before := stats.current_hp
	var player_attack := attacker != null and (attacker == GameState.ship_ref or attacker == GameState.player_ref)
	if attacker != null:
		_captain_hit_last = player_attack
	if player_attack:
		provoked = true
	elif attacker is Ship:
		set_combat_target(attacker as Ship, &"retaliation")
	if not suppress_standard_consequences and not consequence_reported and player_attack:
		consequence_reported = true
		_apply_player_attack_consequences(_attack_has_witnesses())
	if disable_instead_of_sink:
		var threshold := maxi(1, ceili(float(stats.max_hp) * disabled_threshold_ratio))
		var effective_damage := maxi(amount - stats.armor, 0)
		if stats.current_hp - effective_damage <= threshold:
			# Apply only enough damage to reach the boarding threshold. This keeps
			# ShipStats from emitting ship_sinking for a non-lethal story objective.
			var damage_to_threshold := maxi(stats.current_hp - threshold + stats.armor, 0)
			super(damage_to_threshold, attacker)
			_mission_disabled = true
			provoked = false
			current_sail = 0.0
			freeze = true
			set_physics_process(false)
			FeelPass.play_disable_cinematic(self)
			mission_disabled.emit(self)
			return
	super(amount, attacker)
	_report_personal_rival_damage(hp_before - stats.current_hp, player_attack)


func rival_temper() -> String:
	return String(Captains.TEMPER.get(StringName(get_meta("personal_rival_prize_id", &"")), ""))


func _report_personal_rival_damage(effective_damage: int, player_attack: bool) -> void:
	if not player_attack or effective_damage <= 0 or _personal_rival_damage_reported:
		return
	var temper := rival_temper()
	if temper.is_empty():
		return
	_personal_rival_damage_reported = true
	var captain_name := String(LegendaryShipCatalog.get_ship(StringName(get_meta("personal_rival_prize_id"))).captain_name)
	var line: String = VoyageDialogue.line(Captains.HIT_LINES[temper]).text
	Events.toast_requested.emit(captain_name.to_upper(), line)


func is_hostile_to_player() -> bool:
	if _mission_disabled or _sunk:
		return false
	if hostile_by_default or provoked:
		return true
	var honest_customs := bool(GameState.story_state.get_flag(&"honest_customs", false))
	if faction_id == &"navy" and GameState.campaign_state.navy_heat >= get_navy_hostility_threshold(honest_customs):
		return true
	if faction_id == &"unaffiliated":
		return false
	return GameState.campaign_state.get_reputation(faction_id) <= -30


## False colors fool the Crown and the merchants until the captain comes close, or attacks.
func get_sighted_distance(ship: Node3D) -> float:
	var distance := global_position.distance_to(ship.global_position)
	if provoked or hostile_by_default or faction_id not in [&"navy", &"merchants"]:
		return distance
	return distance / FalseColorsCatalog.detection_range_multiplier(FalseColorsCatalog.get_active_flag())


func is_mission_disabled() -> bool:
	return _mission_disabled


func restore_as_disabled() -> void:
	_mission_disabled = true
	current_sail = 0.0


func get_condition() -> Dictionary:
	return super().merged({"mark": route_index, "sailing": not freeze, "disabled": _mission_disabled,
		"provoked": provoked, "reported": consequence_reported})


func restore_condition(saved: Dictionary) -> void:
	super(saved)
	route_index = clampi(saved.mark, 0, maxi(route_points.size() - 1, 0))
	provoked = saved.provoked
	consequence_reported = saved.reported
	freeze = not saved.sailing
	set_physics_process(saved.sailing)
	if saved.disabled:
		restore_as_disabled()


func mark_distressed() -> bool:
	if traffic_role not in [&"merchant", &"neutral"] or _assisted:
		return false
	_distressed = true
	current_sail = 0.0
	freeze = true
	return true


func can_receive_assistance() -> bool:
	return _distressed and not _assisted and not _sunk and traffic_role in [&"merchant", &"neutral"]


func offer_assistance() -> Dictionary:
	if not can_receive_assistance():
		return {"success": false}
	_assisted = true
	_distressed = false
	stats.current_hp = maxi(stats.current_hp, ceili(float(stats.max_hp) * 0.45))
	freeze = false
	current_sail = 0.45
	var storm_bonus := false
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if world == null and is_inside_tree():
		var node: Node = self
		while node:
			if node.get("day_night") != null:
				world = node
				break
			node = node.get_parent()
	if world and world.get("day_night") != null:
		var time: float = world.day_night.time_of_day
		storm_bonus = time >= 0.7 or time < 0.25
	return SANDBOX_REACTIONS.resolve_rescue(traffic_role, storm_bonus)


func _apply_player_attack_consequences(witnessed: bool = true) -> void:
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	GameState.story_state.set_flag(&"piracy_count", int(GameState.story_state.get_flag(&"piracy_count", 0)) + 1)
	var heat_multiplier := FalseColorsCatalog.attack_heat_multiplier()
	var colors_note := " under false colors" if heat_multiplier > 1 else ""
	match traffic_role:
		&"merchant":
			var heat_amt := (25 if witnessed else 10) * heat_multiplier
			if Heat:
				Heat.add_heat_with_crime(heat_amt, &"piracy", "Attacked merchant shipping" + colors_note + (" (witnessed)" if witnessed else ""))
			else:
				GameState.campaign_state.add_navy_heat(heat_amt)
			GameState.campaign_state.modify_reputation(&"merchants", -20)
			GameState.story_state.adjust_morality(-5, "Attacked civilian merchant shipping")
		&"navy":
			var heat_amt := (35 if witnessed else 15) * heat_multiplier
			if Heat:
				Heat.add_heat_with_crime(heat_amt, &"piracy", "Fired on Crown navy" + colors_note + (" (witnessed)" if witnessed else ""))
			else:
				GameState.campaign_state.add_navy_heat(heat_amt)
			GameState.campaign_state.modify_reputation(&"navy", -25)
		&"neutral":
			if witnessed:
				if Heat:
					Heat.add_heat_with_crime(15 * heat_multiplier, &"piracy", "Attacked an unaffiliated vessel" + colors_note + " (witnessed)")
				else:
					GameState.campaign_state.add_navy_heat(15 * heat_multiplier)
			GameState.story_state.adjust_morality(-5, "Attacked an unaffiliated vessel")
		&"privateer":
			GameState.campaign_state.modify_reputation(&"pirates", -15)
		&"outlaw":
			pass


func has_visible_crew() -> bool:
	if not is_instance_valid(crew_root) or crew_root.get_child_count() < 2:
		return false
	for sailor in crew_root.get_children():
		var has_bound_mesh := false
		for mesh_node in sailor.find_children("*", "MeshInstance3D", true, false):
			var mesh := mesh_node as MeshInstance3D
			if mesh.visible and String(mesh.name).begins_with("Character_") and not mesh.skeleton.is_empty():
				has_bound_mesh = true
		if not has_bound_mesh:
			return false
	return true


func _update_behavior(delta: float) -> void:
	if is_instance_valid(combat_target) and combat_target.stats.current_hp > 0:
		behavior_state = &"faction_battle" if conflict_origin == &"faction_battle" else &"recovery"
		current_sail = 0.84
		var temper := rival_temper()
		if conflict_origin == &"personal_rival" and not temper.is_empty():
			_steer_rival(temper)
			return
		_steer_broadside_to(combat_target.global_position)
		return
	elif combat_target != null:
		clear_combat_target()
	var player_ship := GameState.ship_ref as Node3D
	var target_distance := INF
	if is_instance_valid(player_ship):
		target_distance = get_sighted_distance(player_ship)
	if behavior_state == &"docked":
		_port_wait_remaining -= delta
		current_sail = 0.0
		helm_input = 0.0
		linear_velocity *= pow(0.18, delta)
		if _port_wait_remaining <= 0.0:
			route_index = (route_index + 1) % route_points.size()
			load_manifest()
			behavior_state = choose_behavior(traffic_role, is_hostile_to_player(), provoked, target_distance, is_instance_valid(escort_target))
		return
	behavior_state = choose_behavior(traffic_role, is_hostile_to_player(), provoked, target_distance, is_instance_valid(escort_target))
	current_sail = 0.7
	match behavior_state:
		&"pursuit":
			_steer_toward(player_ship.global_position if is_instance_valid(player_ship) else _route_target())
		&"flee":
			var away := global_position + (global_position - player_ship.global_position).normalized() * 90.0 if is_instance_valid(player_ship) else _route_target()
			_steer_toward(away)
			current_sail = 1.0
		&"escort":
			var merchant := escort_target.global_position
			var gap := global_position.distance_to(merchant)
			if gap < ESCORT_ROOM:
				# Hard over, because a brig leaving port turns back on her escort.
				_steer_toward(global_position * 2.0 - merchant)
				if get_forward_direction().dot(merchant - global_position) > 0.0:
					helm_input = -1.0 if helm_input < 0.0 else 1.0
				current_sail = 1.0
			else:
				_steer_toward(_escort_position())
				current_sail = get_convoy_sail_factor(gap, convoy_spacing)
		_:
			_update_route_helm()
	if is_instance_valid(convoy_leader) and behavior_state in [&"trade", &"patrol"]:
		current_sail *= get_convoy_sail_factor(global_position.distance_to(convoy_leader.global_position), convoy_spacing)


func _apply_shore_avoidance_helm() -> void:
	# Turn away well before the shallows so traffic never mounts a beach even
	# when a route leg, pursuit, or flee line crosses an island.
	var probe := global_position + get_forward_direction() * 40.0
	var shore := _sample_shore(probe)
	if not bool(shore.get("found", false)):
		return
	if shore_guard_state(float(shore["seabed_y"]), get_water_height_at(probe), waterline_depth, 1.4) == &"deep":
		return
	var center: Vector3 = shore["island_center"]
	var escape := Vector3(global_position.x - center.x, 0.0, global_position.z - center.z).normalized()
	if escape.is_zero_approx():
		escape = -get_forward_direction()
	_steer_toward(global_position + escape * 70.0)
	current_sail = minf(current_sail, 0.5)


func _update_route_helm() -> void:
	if route_points.is_empty():
		helm_input = 0.16
		return
	var target := route_points[route_index]
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var aim := flat_target
	if _manifest_port != &"" and route_points.size() == 2:
		# Follow the channel in reverse on the return trip, keeping to
		# separate lanes. A ship diverted near port can go straight in.
		var west := route_index == 1
		var distance := global_position.distance_to(flat_target)
		if distance < 165.0:
			_next_mark = BRIG_CHANNEL.size()
		while _next_mark < BRIG_CHANNEL.size():
			var mark: Vector3 = BRIG_CHANNEL[_next_mark if west else -1 - _next_mark]
			mark.z += -18.0 if west else 18.0
			if global_position.distance_to(mark) > 46.0:
				aim = mark
				break
			_next_mark += 1
		if _next_mark == BRIG_CHANNEL.size():
			var leg := (target - route_points[1 - route_index]).normalized()
			aim += leg.cross(Vector3.UP) * 15.0
		var bypass := _pass_distressed_hull(aim)
		# Half canvas tightens the turning circle coming out of a bend.
		current_sail = 0.85 if bypass == aim else 0.45
		aim = bypass
	_steer_toward(aim)
	if _manifest_port != &"" and get_forward_direction().dot(aim - global_position) < 0.0:
		# A returning ship can be facing directly away from its next mark.
		helm_input = -1.0 if helm_input < 0.0 else 1.0
		current_sail = 0.45
	if global_position.distance_to(flat_target) < 26.0:
		behavior_state = &"docked"
		_port_wait_remaining = port_wait_seconds
		_settle_manifest(true)


## A distress call freezes the casualty in the lane until the player helps.
## Pass on the nearer side without advancing the mark or ending the rescue.
func _pass_distressed_hull(aim: Vector3) -> Vector3:
	var traffic := get_node_or_null("../SeaTraffic")
	if traffic == null:
		return aim
	var leg := (aim - global_position).slide(Vector3.UP)
	var ahead := leg.normalized()
	var side := ahead.cross(Vector3.UP)
	for other in traffic.ships:
		if not is_instance_valid(other) or other == self or not other.can_receive_assistance():
			continue
		var offset: Vector3 = other.global_position - global_position
		var along := offset.dot(ahead)
		var across := offset.dot(side)
		if along > 0.0 and along < minf(leg.length(), 100.0) and absf(across) < 22.0:
			return other.global_position + side * (-32.0 if across > 0.0 else 32.0)
	return aim


func load_manifest() -> void:
	if profile_id != &"merchant_brig" or traffic_role != &"merchant" or _manifest_port != &"":
		return
	var ports: Array = preload("res://src/ship/SeaTrafficCatalog.gd").get_profile(profile_id).route_islands
	if route_points.size() != ports.size() or route_index >= ports.size():
		return
	_manifest_port = ports[route_index]
	_next_mark = 0
	_manifest_item = "sugar" if _manifest_port == &"port_royal" else "timber"
	_escort = Escort.new()


func _alongside() -> bool:
	var world := get_parent() as WorldGame
	var ship := GameState.ship_ref as Ship
	return not provoked and world != null and world.player_aboard and is_instance_valid(ship) \
		and ship.stats.current_hp > 0 and ship.global_position.distance_squared_to(global_position) <= Escort.RANGE * Escort.RANGE


func _advance_escort(delta: float) -> void:
	var close := _alongside()
	var ship := GameState.ship_ref as Ship
	_escort.advance(delta, close, close and not ship.is_anchored and not ship.is_docked and ship.linear_velocity.length_squared() > 1.0)


func escort_hint() -> String:
	if can_receive_assistance() and _alongside():
		return "Disabled brig • E within 32 m"
	return _escort.label(_manifest_port) if _escort and _alongside() else ""


func _settle_manifest(arrived: bool) -> void:
	if _manifest_port == &"":
		return
	var destination := _manifest_port
	_manifest_port = &""
	var earned := _escort.finish(arrived and _alongside())
	_escort = null
	Events.merchant_voyage.emit(destination, _manifest_item, arrived)
	if earned:
		GameState.gold += Escort.PAY
		Events.gold_changed.emit(Escort.PAY)
		Events.merchant_escorted.emit(destination, _manifest_item)
		Events.toast_requested.emit("ESCORT COMPLETE", "%s delivered to %s • +%dG" % [_manifest_item.capitalize(), String(destination).capitalize(), Escort.PAY])
		Events.checkpoint_requested.emit("Merchant escort")


func _steer_toward(target: Vector3) -> void:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var direction := global_position.direction_to(flat_target)
	helm_input = clampf(get_forward_direction().cross(direction).y * 2.0, -1.0, 1.0)


## Each captain keeps a different distance. A tactic marked astern sits in the
## target's wake, and closes only once the target's hull drops to close_below.
static func rival_plan(temper: String, target_hull: float) -> Dictionary:
	var plan: Dictionary = Captains.TACTICS[temper]
	var astern: bool = plan.astern and target_hull > float(plan.close_below)
	return {"range": float(plan.range), "sail": float(plan.sail), "astern": astern}


func _steer_rival(temper: String) -> void:
	var hull := float(combat_target.stats.current_hp) / float(maxi(combat_target.stats.max_hp, 1))
	var plan := rival_plan(temper, hull)
	current_sail = plan.sail
	var target := combat_target.global_position
	if plan.astern:
		var station := target - combat_target.get_forward_direction() * float(plan.range)
		if global_position.distance_to(station) > 20.0:
			_steer_toward(station)
			return
	_steer_broadside_to(target, float(plan.range))


func _steer_broadside_to(target: Vector3, turn_range: float = 62.0) -> void:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var distance := global_position.distance_to(flat_target)
	if distance > turn_range:
		_steer_toward(flat_target)
		return
	# Once in range, turn the hull ninety degrees so a battery—not the prow—
	# faces the opponent and the existing cannon simulation can do real damage.
	var direction := global_position.direction_to(flat_target)
	var broadside_heading := direction.rotated(Vector3.UP, -PI * 0.5)
	_steer_toward(global_position + broadside_heading * 35.0)
	current_sail = 0.55


func _route_target() -> Vector3:
	return route_points[route_index] if not route_points.is_empty() else global_position + get_forward_direction() * 30.0


func _escort_position() -> Vector3:
	if not is_instance_valid(escort_target):
		return _route_target()
	return escort_target.global_position - escort_target.get_forward_direction() * convoy_spacing + escort_target.global_transform.basis.x * 8.0


func _attack_has_witnesses() -> bool:
	var director := get_parent().get_node_or_null("SeaTraffic")
	var witnesses: Array[Dictionary] = []
	if director and director.has_method("get_witness_snapshots"):
		witnesses = director.get_witness_snapshots(self)
	return is_attack_witnessed(traffic_role, witnesses)


func _build_identification_label() -> void:
	identification_label = Label3D.new()
	identification_label.name = "VesselIdentification"
	identification_label.add_to_group(&"far_label")
	identification_label.position = Vector3(0.0, 7.0, 0.0)
	identification_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	identification_label.font_size = 30
	identification_label.outline_size = 8
	identification_label.no_depth_test = true
	identification_label.text = format_identification(display_name, faction_id, traffic_role)
	identification_label.visible = false
	add_child(identification_label)


func _update_identification() -> void:
	if not is_instance_valid(identification_label):
		return
	var observer := GameState.ship_ref as Node3D
	if not is_instance_valid(observer):
		observer = GameState.player_ref as Node3D
	identification_label.visible = is_instance_valid(observer) and global_position.distance_to(observer.global_position) <= 70.0
	if identification_label.visible:
		identification_label.text = "%s\n%s" % [format_identification(display_name, faction_id, traffic_role), String(behavior_state).replace("_", " ").to_upper()]
		if can_receive_assistance():
			identification_label.text += "\nE  ASSIST WITHIN 32 m"
		elif _escort and not provoked:
			identification_label.text += "\n" + _escort.label(_manifest_port)


func _advance_auto_gunners(target: Node3D) -> void:
	var local_target := to_local(target.global_position)
	if Vector2(local_target.x, local_target.z).length() > 75.0:
		return
	if absf(local_target.x) < absf(local_target.z) * 1.1:
		return
	fire_broadside(signi(local_target.x))


func _replace_hull(scene_path: String) -> void:
	if scene_path.is_empty():
		return
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	var old_hull := get_node_or_null("Hull")
	if old_hull:
		old_hull.free()
	var hull := scene.instantiate() as Node3D
	hull.name = "Hull"
	add_child(hull)
	move_child(hull, 0)
	_disable_module_collisions(hull)


func _build_flag(scene_path: String) -> void:
	if scene_path.is_empty():
		return
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	var flag := scene.instantiate() as Node3D
	flag.name = "TrafficFlag"
	fly_flag(flag)
	add_child(flag)
	_disable_module_collisions(flag)


func _build_crew(characters: Array) -> void:
	crew_root = Node3D.new()
	crew_root.name = "Crew"
	add_child(crew_root)
	for index in range(mini(characters.size(), CREW_SPOTS.size())):
		var character_name := String(characters[index])
		var person := CREW_SCENE.instantiate() as Node3D
		person.name = "Sailor%02d" % (index + 1)
		var old_model := person.get_node_or_null("Model")
		if old_model:
			old_model.free()
		var model := StoryCharacterFactory.build_model_for_character(character_name)
		if model == null:
			person.free()
			continue
		model.name = "Model"
		person.add_child(model)
		if person is StoryNPC:
			(person as StoryNPC).character_source = StringName(character_name)
		var spot := CREW_SPOTS[index]
		person.position = Vector3(spot.x, get_deck_y_offset(spot.z), spot.z)
		var prompt := person.get_node_or_null("Prompt") as Label3D
		if prompt:
			prompt.visible = false
		crew_root.add_child(person)
