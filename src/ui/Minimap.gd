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
var _waypoint := Vector3.ZERO
var _waypoint_timer := 0.0
var chart_button: Button
var _cursor_requested := false
var _pointer_hint: Label
var _used_chart := false
var _alt_available := true


func _ready() -> void:
	world = get_parent() as WorldGame
	_refresh_pointer_binding()
	process_priority = 10
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	chart_button = Button.new()
	chart_button.name = "OpenChart"
	chart_button.focus_mode = Control.FOCUS_NONE
	chart_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	chart_button.tooltip_text = chart_help()
	chart_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	chart_button.pressed.connect(_open_chart)
	PirateUITheme.apply(chart_button)
	chart_button.add_theme_font_size_override("font_size", 14)
	chart_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(chart_button)
	_pointer_hint = Label.new()
	_pointer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pointer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer_hint.add_theme_font_size_override("font_size", 13)
	_pointer_hint.add_theme_constant_override("outline_size", 4)
	_pointer_hint.add_theme_color_override("font_outline_color", Color("05141f"))
	_pointer_hint.text = "Alt for pointer"
	add_child(_pointer_hint)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The chart button and disc share the same navigation anchor.
	set_meta("kenney_rpg_ui", true)
	_place_in_viewport()
	_force_redraw = true
	queue_redraw()


func _process(delta: float) -> void:
	if world == null:
		return
	if get_viewport_rect().size != _last_viewport_size:
		_place_in_viewport()
		_force_redraw = true
	var world_map := world.get_node_or_null("WorldMap")
	var map_open := world_map != null and bool(world_map.get("is_open"))
	if map_open:
		_used_chart = true
	_pointer_hint.visible = not _used_chart and not InputBindings.using_pad and _alt_available
	var should_show: bool = not world.dialogue_covers_hud and not map_open and not (is_instance_valid(world.player) and world.player.is_reading()) and not (world.story_director and world.story_director.dialogue_open) \
			and not (is_instance_valid(world._death_panel) and world._death_panel.visible)
	if visible != should_show:
		visible = should_show
		_force_redraw = true
	if not visible:
		return
	_refresh_heading()
	_waypoint_timer -= delta
	if _force_redraw or _waypoint_timer <= 0.0:
		_waypoint_timer = 0.1
		_refresh_waypoint(world.get_guidance_waypoint())
	if _force_redraw or _tracked_pose_changed():
		_force_redraw = false
		queue_redraw()


## Enemies move and quest targets change even when the captain stands still.
func _refresh_waypoint(next: Vector3) -> void:
	if (_waypoint == Vector3.ZERO) != (next == Vector3.ZERO) or _waypoint.distance_squared_to(next) >= 0.01:
		_waypoint = next
		_force_redraw = true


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
	var diameter := clampf(floorf(_last_viewport_size.y * 0.19), 96.0, 148.0)
	size = Vector2.ONE * diameter
	position = Vector2(maxf(0.0, _last_viewport_size.x - diameter - 14.0), 10.0)
	chart_button.position = Vector2(0, diameter + 4)
	chart_button.size = Vector2(diameter, 32)
	_update_button_text()
	_pointer_hint.position = Vector2(0, chart_button.position.y + chart_button.size.y + 2)
	_pointer_hint.size = Vector2(diameter, 20)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_pointer_binding()


func _refresh_pointer_binding() -> void:
	_alt_available = alt_is_free()
	if is_instance_valid(chart_button):
		chart_button.tooltip_text = chart_help()
		_update_button_text()


func _update_button_text() -> void:
	var caption := tr("M chart")
	var font := chart_button.get_theme_font("font")
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var padding := chart_button.get_theme_stylebox("normal").get_minimum_size().x
	chart_button.text = caption if width + padding + 2 <= chart_button.size.x else "Chart"


static func chart_help() -> String:
	if InputBindings.using_pad:
		return "%s opens the chart." % KeyNames.pad_text([&"toggle_map"])
	var hint := "%s opens the chart." % SettingsService.get_binding_text(&"toggle_map")
	return hint + " Hold Alt for the pointer." if alt_is_free() else hint


static func alt_is_free() -> bool:
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.physical_keycode = KEY_ALT
	return not SettingsService.get_rebindable_actions().any(func(action: StringName) -> bool: return alt.is_action(action))


func _can_open() -> bool:
	return is_visible_in_tree() and not get_tree().paused and is_instance_valid(world.player) \
			and not world.player.is_reading() and not WorldMapUI.someone_talks(self)


func _open_chart() -> void:
	if not _can_open():
		return
	var chart := world.get_node_or_null("WorldMap") as WorldMapUI
	if chart:
		_release_cursor()
		chart.open()


## Hold Alt for the pointer unless the captain assigned it to a game action.
func _input(event: InputEvent) -> void:
	if _cursor_requested and event.is_pressed() and not event.is_echo() and (
			event.is_action_pressed("toggle_map") or event.is_action_pressed("toggle_inventory")
			or event.is_action_pressed("toggle_crew") or event.is_action_pressed("toggle_pause")):
		_release_cursor()
	if not event is InputEventKey or event.keycode != KEY_ALT or event.echo:
		return
	if not event.pressed:
		_release_cursor()
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _alt_available and _can_open():
		_cursor_requested = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _release_cursor() -> void:
	if _cursor_requested:
		_cursor_requested = false
		if _can_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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

	# Outer bearing marks stay clear of the contacts.
	draw_circle(center, radius + 3.0, Color(0.04, 0.08, 0.1, 0.75))
	draw_circle(center, radius, Color(0.02, 0.16, 0.22, 0.78))
	# Brushed rim, lit from port. The glass reflection ends before the contact rings.
	draw_arc(center, radius, 0.0, TAU, 64, Color("ab8049"), 3.0, true)
	draw_arc(center, radius + 0.5, -2.98, -0.74, 32, Color("ffe5a9"), 1.5, true)
	draw_arc(center, radius - 1.0, 0.32, 2.13, 24, Color("634528"), 1.5, true)
	draw_arc(center, radius - 6.0, -2.81, -1.27, 24, Color("9aeeff25"), 6.0, true)
	draw_arc(center, radius - 4.0, -2.58, -1.87, 16, Color("c1f7ff77"), 1.3, true)

	for tick in 24:
		var ray := Vector2.UP.rotated(tick * TAU / 24.0)
		draw_line(center + ray * (radius - (6 if tick % 6 == 0 else 3)), center + ray * radius, Color("e8c879"), 1.2, true)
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
		var waypoint := _waypoint
		if waypoint != Vector3.ZERO:
			var delta := waypoint - tracked.global_position
			var ray := Vector2(delta.x, delta.z).normalized()
			if not ray.is_zero_approx():
				var tip := center + ray * (radius + 2.0)
				var foot := tip - ray * 10.0
				var wing := ray.orthogonal() * 5.0
				draw_colored_polygon(PackedVector2Array([tip, foot + wing, foot - wing]), Color.GOLD)
				var wp_marker := _relative_marker(tracked.global_position, waypoint, center, radius)
				if wp_marker != Vector2.INF and center.distance_to(wp_marker) > 14.0:
					draw_circle(wp_marker, 4, Color.GOLD)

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
	draw_string(font, Vector2(center.x - 5.0, center.y - radius + 19.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(1.0, 0.83, 0.42))
	var baseline := Vector2(0, center.y + radius * 0.64)
	draw_string_outline(font, baseline, _heading_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, 4, Color("061822"))
	draw_string(font, baseline, _heading_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color("ffe9ad"))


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
