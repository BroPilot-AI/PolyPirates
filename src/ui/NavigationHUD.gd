class_name NavigationHUD
extends CanvasLayer

## Compact nav readout. Heading lives on the minimap disc now — this strip only
## carries location, wind, and breath so we are not boxing "COMPASS" twice.

var world: WorldGame
var location_label: Label
var wind_label: Label
var breath_label: Label
var _heading_text := "N 000°"
var _breath_text := "BREATH 100%"
var _last_location := ""
var _last_wind := ""
var _watch_hint := ""
var _check_in := 0.0


func _ready() -> void:
	world = get_parent() as WorldGame
	_build_panel()


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = 0.4
		_watch_hint = ""
		if world.player_aboard and world.sea_traffic:
			for ship in world.sea_traffic.ships:
				if is_instance_valid(ship) and ship.profile_id == &"merchant_brig":
					_watch_hint = ship.escort_hint()
					if not _watch_hint.is_empty():
						break
	_update_heading()
	_update_location()
	_update_wind()
	_update_breath()


func get_heading_text() -> String:
	return _heading_text


func get_breath_text() -> String:
	return _breath_text


func _update_heading() -> void:
	_heading_text = CompassMath.heading_text(
		CompassMath.tracked_forward(world.player, world.player_ship, world.player_aboard)
	)


func _update_location() -> void:
	var tracked: Node3D = world.player
	if world.player_aboard and is_instance_valid(world.player_ship):
		tracked = world.player_ship
	if not is_instance_valid(tracked):
		return
	var nearest := world.get_island_at_position(tracked.global_position)
	var base := ""
	if nearest and WorldMapUI.should_render_island(nearest.definition.island_id, GameState.discovered_islands, world.starting_island):
		base = "%s  •  %.0f m" % [nearest.definition.display_name, tracked.global_position.distance_to(nearest.global_position)]
	if world.has_method("get_guidance_waypoint"):
		var waypoint: Vector3 = world.get_guidance_waypoint()
		if waypoint != Vector3.ZERO:
			var dist := tracked.global_position.distance_to(waypoint)
			var to_wp := waypoint - tracked.global_position
			to_wp.y = 0.0
			var bearing := fposmod(rad_to_deg(atan2(to_wp.x, -to_wp.z)), 360.0)
			var loc := "%s  •  OBJ %.0f m @ %03d°" % [base if not base.is_empty() else "At sea", dist, roundi(bearing)]
			if loc != _last_location:
				_last_location = loc
				location_label.text = loc
			return
	var open_water := base if not base.is_empty() else "Open water"
	if open_water != _last_location:
		_last_location = open_water
		location_label.text = open_water


func _update_wind() -> void:
	var text := "M chart  •  ⚓ docks"
	if world.player_aboard and is_instance_valid(world.player_ship):
		var angle_degrees := rad_to_deg(world.player_ship.wind_angle)
		var wind_name := SailingSystem.get_wind_name(angle_degrees)
		var weather := get_tree().get_first_node_in_group("weather") as Weather
		if weather:
			var wind := weather.get_wind_direction()
			var heading := int(fposmod(rad_to_deg(atan2(wind.x, -wind.z)), 360.0))
			text = "%s  •  Wind to %03d° ×%.2f" % [wind_name.to_upper(), heading, weather.get_wind_strength()]
		else:
			text = wind_name.to_upper()
		if not _watch_hint.is_empty():
			text += "\n" + _watch_hint
	elif world.turf_director and not world.turf_director.street_text().is_empty():
		text = world.turf_director.street_text()
	if text != _last_wind:
		_last_wind = text
		wind_label.text = text


func _update_breath() -> void:
	var percent := roundi(world.player.get_breath_fraction() * 100.0)
	var next := "BREATH %d%%" % percent
	var show := world.player.is_in_water() or percent < 100
	if next != _breath_text or breath_label.visible != show:
		_breath_text = next
		breath_label.text = _breath_text
		breath_label.visible = show
		breath_label.modulate = Color(1.0, 0.35, 0.25) if percent <= 25 else Color(0.45, 0.9, 1.0)


func _build_panel() -> void:
	# Flat labels only — no Kenney panel / inset / third frame around the compass.
	var root := Control.new()
	root.name = "NavStrip"
	root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	root.position = Vector2(-300.0, 14.0)
	root.size = Vector2(286.0, 72.0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 2)
	root.add_child(box)
	location_label = Label.new()
	location_label.add_theme_font_size_override("font_size", 15)
	location_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	location_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	location_label.add_theme_constant_override("outline_size", 4)
	box.add_child(location_label)
	wind_label = Label.new()
	wind_label.add_theme_font_size_override("font_size", 14)
	wind_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	wind_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	wind_label.add_theme_constant_override("outline_size", 4)
	box.add_child(wind_label)
	breath_label = Label.new()
	breath_label.add_theme_font_size_override("font_size", 14)
	breath_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	breath_label.add_theme_constant_override("outline_size", 4)
	box.add_child(breath_label)
