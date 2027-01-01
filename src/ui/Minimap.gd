class_name Minimap
extends Control

## Local circular chart. Drawn only when the tracked pose or heading changes
## enough to matter — full _draw every frame is wasteful on open-world scenes.

@export var world_range: float = 230.0
@export var redraw_move_threshold: float = 1.25
@export var redraw_heading_threshold_deg: float = 2.0

var world: WorldGame
var _visible_island_count: int = 0
var _visible_traffic_count: int = 0
var _last_viewport_size := Vector2.ZERO
var _heading_text := "N"
var _last_draw_origin := Vector3.INF
var _last_draw_heading_deg: float = -999.0
var _force_redraw := true
var _home := Vector2.ZERO


func _ready() -> void:
	world = get_parent() as WorldGame
	process_priority = 10 # Read the camera after it follows the helm.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	# Square chart only — no padded multi-border frame chewing the corner.
	size = Vector2(196.0, 196.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Theme meta for smoke tests; do not apply panel chrome to this Control.
	set_meta("kenney_rpg_ui", true)
	_place_in_viewport()
	_force_redraw = true
	queue_redraw()


func _process(_delta: float) -> void:
	if world == null:
		return
	if get_viewport_rect().size != _last_viewport_size:
		_place_in_viewport()
		_force_redraw = true
	var world_map := world.get_node_or_null("WorldMap")
	var map_open := world_map != null and bool(world_map.get("is_open"))
	var should_show: bool = not map_open and not (world.story_director and world.story_director.dialogue_open)
	if visible != should_show:
		visible = should_show
		_force_redraw = true
	if not visible:
		return
	_avoid_ship()
	_refresh_heading()
	if _force_redraw or _tracked_pose_changed():
		_force_redraw = false
		queue_redraw()


func _tracked_pose_changed() -> bool:
	var tracked: Node3D = world.player_ship if world.player_aboard and is_instance_valid(world.player_ship) else world.player
	if not is_instance_valid(tracked) or not tracked.is_inside_tree():
		return false
	var origin := tracked.global_position
	# Read the real forward: the player root never yaws, so rotation.y never
	# tripped this gate and turning in place on foot left a stale arrow drawn.
	var heading_deg := rad_to_deg(CompassMath.heading_radians(_tracked_forward()))
	if _last_draw_origin == Vector3.INF:
		_last_draw_origin = origin
		_last_draw_heading_deg = heading_deg
		return true
	if origin.distance_to(_last_draw_origin) >= redraw_move_threshold:
		_last_draw_origin = origin
		_last_draw_heading_deg = heading_deg
		return true
	if absf(wrapf(heading_deg - _last_draw_heading_deg, -180.0, 180.0)) >= redraw_heading_threshold_deg:
		_last_draw_origin = origin
		_last_draw_heading_deg = heading_deg
		return true
	return false


func _place_in_viewport() -> void:
	_last_viewport_size = get_viewport_rect().size
	size = Vector2.ONE * clampf(floorf(_last_viewport_size.y * 0.36), 112.0, 196.0)
	_home = Vector2(
		maxf(12.0, _last_viewport_size.x - size.x - 16.0),
		maxf(12.0, _last_viewport_size.y - size.y - 16.0)
	)
	position = _home


## Keep one corner through a turn. The other berth is above the health bars.
## Change sides only if the hull encroaches and the other side is clear.
func _avoid_ship() -> void:
	var camera := get_viewport().get_camera_3d()
	var ship := world.player_ship as Ship
	if not world.player_aboard or not is_instance_valid(ship) or not camera or _last_viewport_size.y < 540:
		position = _home
		return
	var hull := ship.get_node_or_null("Hull") as Node3D
	if not hull or camera.is_position_behind(hull.global_position):
		return
	var kind := ship._get_hull_size()
	var half_width := ship.get_hull_half_width()
	var bounds := Rect2(camera.unproject_position(hull.global_position), Vector2.ZERO)
	for z: float in Ship.HULL_ENDS[kind]:
		for x: float in [-half_width, half_width]:
			for y: float in [ship.waterline_depth, ship.get_deck_y_offset(z) + 2.0]:
				var at := hull.to_global(Vector3(x, y, z))
				if not camera.is_position_behind(at):
					bounds = bounds.expand(camera.unproject_position(at))
	position = _clear_corner(bounds)


func _clear_corner(bounds: Rect2) -> Vector2:
	var other := Vector2(16.0, _home.y - 112.0) if position == _home else _home
	if Rect2(position, size).grow(16.0).intersects(bounds) and not Rect2(other, size).grow(48.0).intersects(bounds):
		return other
	return position


func get_visible_island_count() -> int:
	return _visible_island_count


func get_visible_traffic_count() -> int:
	return _visible_traffic_count


func has_live_player_marker() -> bool:
	return world != null and (is_instance_valid(world.player) or is_instance_valid(world.player_ship))


func _refresh_heading() -> void:
	if not is_instance_valid(world.player):
		return
	_heading_text = CompassMath.heading_text(_tracked_forward())


func _tracked_forward() -> Vector3:
	return CompassMath.tracked_forward(world.player, world.player_ship, world.player_aboard)


func _draw() -> void:
	if world == null:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.46

	# Single frame: dark glass disc + one gold rim. No nested StyleBox panels.
	draw_circle(center, radius + 3.0, Color(0.04, 0.08, 0.1, 0.75))
	draw_circle(center, radius, Color(0.02, 0.16, 0.22, 0.78))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.86, 0.7, 0.32, 0.8), 2.0, true)

	for ring_ratio in [0.4, 0.72]:
		draw_arc(center, radius * ring_ratio, 0.0, TAU, 40, Color(0.7, 0.82, 0.78, 0.12), 1.0, true)
	draw_line(center + Vector2(-radius * 0.9, 0.0), center + Vector2(radius * 0.9, 0.0), Color(0.7, 0.82, 0.78, 0.12), 1.0)
	draw_line(center + Vector2(0.0, -radius * 0.9), center + Vector2(0.0, radius * 0.9), Color(0.7, 0.82, 0.78, 0.12), 1.0)

	var tracked: Node3D = world.player_ship if world.player_aboard else world.player
	if not is_instance_valid(tracked):
		return

	_visible_island_count = 0
	for island_value in world.islands.values():
		var island := island_value as Island
		if island.definition.island_id not in GameState.discovered_islands and island.definition.island_id != world.starting_island:
			continue
		var marker := _relative_marker(tracked.global_position, island.global_position, center, radius)
		if marker == Vector2.INF:
			continue
		_visible_island_count += 1
		draw_circle(marker, 4.5, Color(0.82, 0.72, 0.38))
		if island.definition.has_port:
			draw_arc(marker, 7.0, 0.0, TAU, 16, Color(0.96, 0.78, 0.25), 1.4, true)

	if world.minor_site_director and world.minor_site_director.has_method("get_discovered_ids"):
		for site_id in world.minor_site_director.get_discovered_ids():
			var site_pos: Vector3 = world.minor_site_director.get_site_position(site_id)
			var site_marker := _relative_marker(tracked.global_position, site_pos, center, radius)
			if site_marker != Vector2.INF:
				draw_circle(site_marker, 3.0, Color(0.55, 0.78, 0.85))

	for activity in world.fishing_activities:
		if not is_instance_valid(activity) or not activity.is_inside_tree():
			continue
		var fish_marker := _relative_marker(tracked.global_position, activity.global_position, center, radius)
		if fish_marker != Vector2.INF:
			draw_colored_polygon(PackedVector2Array([
				fish_marker + Vector2(0, -3.0), fish_marker + Vector2(3.0, 0),
				fish_marker + Vector2(0, 3.0), fish_marker + Vector2(-3.0, 0),
			]), Color(0.95, 0.72, 0.2))

	if is_instance_valid(world.starter_dock):
		var dock_marker := _relative_marker(tracked.global_position, world.starter_dock.global_position, center, radius)
		if dock_marker != Vector2.INF:
			draw_rect(Rect2(dock_marker - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.55, 0.85, 1.0), false, 1.5)

	if not world.player_aboard and is_instance_valid(world.player_ship):
		var berth := _relative_marker(tracked.global_position, world.player_ship.global_position, center, radius)
		if berth != Vector2.INF:
			draw_colored_polygon(PackedVector2Array([
				berth + Vector2(0, -4.5), berth + Vector2(3.5, 3.5), berth + Vector2(-3.5, 3.5),
			]), Color(0.25, 0.95, 0.75))

	if world.campaign_director and is_instance_valid(world.campaign_director.shipyard) and world.campaign_director.shipyard.is_inside_tree():
		var yard := _relative_marker(tracked.global_position, world.campaign_director.shipyard.global_position, center, radius)
		if yard != Vector2.INF:
			draw_rect(Rect2(yard - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.55, 0.15), true)

	_visible_traffic_count = 0
	if world.sea_traffic:
		for ship in world.sea_traffic.ships:
			if not is_instance_valid(ship) or not ship.is_inside_tree():
				continue
			var traffic_marker := _relative_marker(tracked.global_position, ship.global_position, center, radius)
			if traffic_marker == Vector2.INF:
				continue
			_visible_traffic_count += 1
			draw_colored_polygon(PackedVector2Array([
				traffic_marker + Vector2(0, -3.5), traffic_marker + Vector2(3.0, 3.5), traffic_marker + Vector2(-3.0, 3.5),
			]), _traffic_color(ship.traffic_role))

	for prize in world.legendary_prize_ships:
		if not is_instance_valid(prize) or not prize.is_inside_tree() or prize.is_captured:
			continue
		var prize_marker := _relative_marker(tracked.global_position, prize.global_position, center, radius)
		if prize_marker != Vector2.INF:
			draw_colored_polygon(PackedVector2Array([
				prize_marker + Vector2(0, -4.5), prize_marker + Vector2(4.5, 0),
				prize_marker + Vector2(0, 4.5), prize_marker + Vector2(-4.5, 0),
			]), Color(0.95, 0.25, 0.16))

	if world.has_method("get_guidance_waypoint"):
		var waypoint: Vector3 = world.get_guidance_waypoint()
		if waypoint != Vector3.ZERO:
			var wp_marker := _relative_marker(tracked.global_position, waypoint, center, radius)
			if wp_marker != Vector2.INF:
				draw_line(center, wp_marker, Color(1.0, 0.35, 0.2, 0.8), 1.8)
				draw_circle(wp_marker, 5.0, Color(1.0, 0.28, 0.15))

	# Same angle as the cardinal readout, so the arrow and the text can never
	# disagree. Rotating the screen-up triangle by -rotation.y used to aim it at
	# the stern, and on foot the un-yawed root pinned it to screen north.
	var heading := CompassMath.heading_radians(_tracked_forward())
	var arrow := PackedVector2Array([Vector2(0, -8), Vector2(5, 6), Vector2(0, 3.5), Vector2(-5, 6)])
	for index in range(arrow.size()):
		arrow[index] = center + arrow[index].rotated(heading)
	draw_colored_polygon(arrow, Color(0.18, 0.82, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color.WHITE, 1.0)

	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(center.x - 5.0, center.y - radius + 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(1.0, 0.83, 0.42))
	# Compact heading under the disc — no second boxed "COMPASS" chrome.
	draw_string_outline(font, Vector2(8.0, size.y - 8.0), _heading_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 4, Color(0.02, 0.04, 0.06, 0.9))
	draw_string(font, Vector2(8.0, size.y - 8.0), _heading_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(0.95, 0.88, 0.55))


func _relative_marker(origin: Vector3, target: Vector3, center: Vector2, radius: float) -> Vector2:
	var relative := Vector2(target.x - origin.x, target.z - origin.z)
	if relative.length() > world_range:
		return Vector2.INF
	return center + relative / world_range * radius


func _traffic_color(role: StringName) -> Color:
	match role:
		&"navy": return Color(0.28, 0.52, 1.0)
		&"merchant": return Color(0.95, 0.76, 0.25)
		&"privateer": return Color(0.65, 0.34, 0.88)
		&"outlaw": return Color(0.95, 0.22, 0.16)
	return Color(0.82, 0.86, 0.78)
