class_name WorldMapUI
extends Control

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const GarrisonLoadout := preload("res://src/story/GarrisonLoadout.gd")
const Discovery := preload("res://src/world/IslandDiscoveryDirector.gd")
const Grounding := preload("res://src/world/Grounding.gd")
const MAP_MARGIN := Vector2(150.0, 85.0)
const HINT_SIZE := 15
const NAME_FONT_SIZE := 15
## The outer ring round an island's middle, and the space between its coast and its name.
const RING_RADIUS := 15.5
const NAME_GAP := 6.0
## Half of the diamond at your goal, and of the disc where you are, with its line.
const MARK_RADIUS := 12.0

var is_open: bool = false
var legend_visible: bool = true
var world: WorldGame
var _map_rect := Rect2()
## Shorelines in world metres by island id, measured once.
var _shores := {}
var _previous_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _refresh_in := 0.0
const BRASS := Color("f8cf80")
const IVORY := Color("ede7d4")
const AQUA := Color("74d6e5")


func _ready() -> void:
	world = get_parent() as WorldGame
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	PirateTheme.apply(self)
	# Drawn above the on-screen info, like the logbook.
	var sheet := CanvasLayer.new()
	sheet.layer = 12
	add_child(sheet)
	RenderingServer.canvas_item_set_parent(get_canvas_item(), sheet.get_canvas())
	var close_button := Button.new()
	close_button.name = "CloseChart"
	close_button.text = "Close"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	add_child(close_button)
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_button.offset_left = -116
	close_button.offset_right = -18
	close_button.offset_top = 9
	close_button.offset_bottom = 51
	hide()


func _process(delta: float) -> void:
	if not is_open:
		return
	if someone_talks(self):
		close()
		return
	# Avoid rebuilding all 48 × 48 chart cells at the render rate.
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 0.2
		queue_redraw()


## GUI buttons receive clicks after global shortcuts, including remapped mouse actions.
func owns_click(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var button := get_node_or_null("CloseChart" if is_open else "../Minimap/OpenChart") as Button
	return button != null and button.is_visible_in_tree() and button.get_global_rect().has_point(event.position)


func _input(event: InputEvent) -> void:
	if not is_open or owns_click(event):
		return
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	var legend_action: StringName = KeyNames.chart_pad_action() if pad else &"switch_weapon"
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause") or InputBindings.pressed_once(event, &"toggle_map"):
		close()
	elif _is_legend_key(event) or InputBindings.pressed_once(event, legend_action):
		toggle_legend()
	else:
		return
	get_viewport().set_input_as_handled()


## The hint is drawn, so it has to be drawn again when its keys change.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open and InputBindings.pressed_once(event, &"toggle_map") and not someone_talks(self):
		open()
		get_viewport().set_input_as_handled()


func _is_legend_key(event: InputEvent) -> bool:
	return event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_L


func open() -> void:
	var crew := get_node_or_null("../CrewDutySystem") as CrewDutySystem
	if crew:
		crew.close_management()
	var book := get_node_or_null("../PirateLogbook") as PirateLogbook
	if book != null and book.is_open:
		book.close()
	_previous_mouse_mode = Input.MOUSE_MODE_CAPTURED if someone_talks(self) else Input.mouse_mode
	is_open = true
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close() -> void:
	is_open = false
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if someone_talks(self) else _previous_mouse_mode


## A talk can begin or end behind an open screen, and it needs the cursor.
## No screen opens over a talk: its number keys would still pick answers.
## The death screen counts as one.
static func someone_talks(screen: Node) -> bool:
	var place := screen.get_parent() as WorldGame
	if place and is_instance_valid(place.player):
		return place.voyage_chart.sync(place) in [&"Dialogue", &"Prize", &"Down", &"Pause"]
	var death_panel := screen.get_parent().get("_death_panel") as Control
	if death_panel != null and death_panel.visible:
		return true
	return screen.get_parent().get("prize_confrontation_open") == true or screen.get_parent().get_children().any(func(other: Node) -> bool: return other.get("dialogue_open") == true)


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


## The top left corner of an island's name: past its coast on the right, or on the first other side
## where neither your goal nor you are drawn over it.
static func place_name(island: Vector2, reach: float, name_size: Vector2, marks: Array[Vector2], area: Rect2) -> Vector2:
	var middle := island - name_size * 0.5
	var beside := name_size * 0.5 + Vector2.ONE * (reach + NAME_GAP)
	var right := middle + Vector2(beside.x, 0.0)
	var above := middle - Vector2(0.0, beside.y)
	for place: Vector2 in [right, middle - Vector2(beside.x, 0.0), middle + Vector2(0.0, beside.y), above, above - Vector2(0, name_size.y + 3)]:
		var name_rect := Rect2(place, name_size)
		if area.encloses(name_rect) and not marks.any(func(mark: Vector2) -> bool: return name_rect.grow(MARK_RADIUS).has_point(mark)):
			return place
	return right.clamp(area.position, area.end - name_size)


func toggle_legend() -> void:
	legend_visible = not legend_visible
	queue_redraw()


static func should_render_island(island_id: String, discovered: Array, starting_island: String) -> bool:
	return island_id == starting_island or island_id in discovered


static func should_render_activity(island_id: String, discovered: Array, starting_island: String) -> bool:
	return should_render_island(island_id, discovered, starting_island)


static func should_render_quest_marker(island_id: String, discovered: Array, starting_island: String, explicitly_tracked: bool) -> bool:
	return explicitly_tracked and should_render_island(island_id, discovered, starting_island)


func get_rendered_island_count() -> int:
	if world == null:
		return 0
	return world.islands.keys().filter(func(id): return should_render_island(id, GameState.discovered_islands, world.starting_island)).size()


func has_fishing_marker_for(island_id: String) -> bool:
	return world != null and world.get_fishing_activity_for_island(island_id) != null


func chart_title() -> String:
	var warning := GuidanceSystem.reading_warning(world)
	return warning if not warning.is_empty() else "ARCHIPELAGO CHART"


func _draw() -> void:
	if world == null:
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("071620"))
	var margin := clampf(size.y * 0.1, 56, MAP_MARGIN.y)
	var side := minf(size.x - MAP_MARGIN.x * 2, size.y - margin * 2)
	_map_rect = Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	draw_rect(_map_rect, Color("12627a"))
	_draw_land()
	_draw_cover()
	for i in range(1, 12):
		var start := _map_rect.position
		var d := side * i / 12
		var line := Color(AQUA, 0.15 if i % 3 == 0 else 0.065)
		draw_line(start + Vector2(d, 0), start + Vector2(d, side), line)
		draw_line(start + Vector2(0, d), start + Vector2(side, d), line)
	draw_rect(_map_rect, Color(BRASS, 0.8), false, 1.5)
	draw_rect(_map_rect.grow(5), Color(BRASS, 0.25), false)
	var title_line := chart_title()
	var danger := title_line != "ARCHIPELAGO CHART"
	draw_string(font, Vector2(0, margin * 0.5 + 7), title_line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 21 if size.y < 540 else 25, Color("ff906c") if danger else BRASS)
	var commands := tr(hint()).split("  •  ")
	if legend_visible and commands.size() >= 2:
		commands[1] += " / owners"
	draw_string(font, Vector2(0, size.y - margin * 0.5 + 5), "    •    ".join(commands.slice(0, 2)), HORIZONTAL_ALIGNMENT_CENTER, size.x, HINT_SIZE, IVORY)

	# Reserve names for islands and active courses before placing minor sites.
	var labels: Array[Rect2] = []
	var sites: Array[Dictionary] = []
	var tracked: Node3D = world.player_ship if world.player_aboard else world.player
	var nearby := ""
	var nearest := 10.0
	# Discovered minor sites only — never show fog-hidden texture.
	if world.minor_site_director and world.minor_site_director.has_method("get_discovered_ids"):
		for site_id in world.minor_site_director.get_discovered_ids():
			var site_pos: Vector3 = world.minor_site_director.get_site_position(site_id)
			var site_marker := _world_to_map_position(site_pos)
			draw_circle(site_marker, 5.0, Color(0.55, 0.72, 0.78))
			draw_circle(site_marker, 7.0, Color(0.75, 0.88, 0.92), false, 1.2)
			var site_title := String(site_id).replace("_", " ").capitalize()
			var gap := tracked.global_position.distance_to(site_pos) if is_instance_valid(tracked) else INF
			if gap <= nearest:
				nearest = gap
				nearby = site_title
			elif legend_visible:
				sites.append({"point": site_marker, "title": site_title})

	# Your goal shows through the cover, or nobody could find a place they have never been.
	var goal := world.get_guidance_waypoint()
	var marks: Array[Vector2] = []
	if goal != Vector3.ZERO:
		marks.append(_world_to_map_position(goal))
	if is_instance_valid(tracked):
		marks.append(_world_to_map_position(tracked.global_position))

	# At chart scale several islands can be closer together than a single name.
	var indexed := get_rendered_island_count() > 4
	var directory: Array[Dictionary] = []
	var demands: Array[String] = []
	for island_value in world.islands.values():
		var island := island_value as Island
		if not should_render_island(island.definition.island_id, GameState.discovered_islands, world.starting_island):
			continue
		var marker := _world_to_map_position(island.global_position)
		var owner_id := _live_island_owner(StringName(island.definition.island_id), island.definition.faction_owner)
		var island_color := GarrisonLoadout.owner_chart_color(owner_id)
		draw_circle(marker, 10.0, island_color)
		draw_circle(marker, 13.0, Color(0.05, 0.08, 0.07), false, 2.0)
		draw_circle(marker, RING_RADIUS, island_color, false, 2.0)
		var fishing := has_fishing_marker_for(island.definition.island_id)
		if indexed:
			var index := str(directory.size() + 1)
			directory.append({"title": island.definition.display_name, "fishing": fishing, "island": island,
					"owner": GarrisonLoadout.owner_chart_glyph(owner_id), "color": island_color.lightened(0.4)})
			if legend_visible:
				var cargo := MarketStallCatalog.Ledger.need(island.definition.island_id)
				if not cargo.is_empty():
					demands.append("%s needs %s" % [index, cargo])
			labels.append(Rect2(marker - Vector2.ONE * 17, Vector2.ONE * 34))
			var at := marker + Vector2(-12, 5)
			draw_string_outline(font, at, index, HORIZONTAL_ALIGNMENT_CENTER, 24, 13, 4, Color("071620"))
			draw_string(font, at, index, HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color.WHITE)
			continue
		var reach := RING_RADIUS
		for point: Vector3 in _shores[island.definition.island_id]:
			reach = maxf(reach, marker.distance_to(_world_to_map_position(point)))
		var name_size := font.get_string_size(island.definition.display_name, HORIZONTAL_ALIGNMENT_LEFT, 150.0, NAME_FONT_SIZE)
		var name_marks := marks.duplicate()
		if fishing and legend_visible:
			name_marks.append(marker + Vector2(4, -24))
		var name_at := place_name(marker, reach, name_size, name_marks, _map_rect) + Vector2(0.0, font.get_ascent(NAME_FONT_SIZE))
		labels.append(Rect2(name_at - Vector2(0, font.get_ascent(NAME_FONT_SIZE)), name_size))
		labels.append(Rect2(marker - Vector2(18, 32), Vector2(36, 54)))
		draw_string(font, name_at, island.definition.display_name, HORIZONTAL_ALIGNMENT_LEFT, 150.0, NAME_FONT_SIZE, Color(0.92, 0.9, 0.76))
		if legend_visible:
			var glyph := GarrisonLoadout.owner_chart_glyph(owner_id)
			if glyph != "":
				draw_string(font, marker + Vector2(15.0, 18.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, 40.0, 12, island_color.lightened(0.25))
			var need := MarketStallCatalog.Ledger.need(island.definition.island_id)
			if need != "":
				draw_string(font, marker + Vector2(15, -14), "Needs " + need, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.GOLD)
			if fishing:
				draw_string(font, marker + Vector2(-5.0, -17.0), "⚓", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.7, 0.2))

	var course = world.sandbox_toys_director.course if world.sandbox_toys_director else null
	if course and GameState.story_state.get_flag(&"opening_complete", false) and (course.mode != "" or Discovery.is_charted(course.ROUTE[course.next])):
		var flag := _world_to_map_position(course.ROUTE[course.next])
		draw_circle(flag, 6.0, Color.GOLD, false, 2)
		if legend_visible:
			draw_string(font, flag + Vector2(9, -6), "The Narrows", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.GOLD)
	if world.coastal_director:
		var coast: Dictionary = world.coastal_director.targets()
		for id in coast:
			var mark := _world_to_map_position(coast[id])
			var ink := Color("70ffe2")
			var on_course := goal.is_equal_approx(coast[id])
			draw_circle(mark, 14.0 if on_course else 9.0, ink, false, 2.0)
			draw_circle(mark, 2.5, ink)
			if legend_visible and not (indexed and on_course):
				var title: String = world.coastal_director.manager.get_quest_data(id).title
				var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				var left := mark.x + 16 if mark.x + width + 20 < _map_rect.end.x else mark.x - width - 16
				# The course title is already in the margin. Never cross the frame to repeat it.
				if on_course and left < _map_rect.position.x + 4:
					continue
				labels.append(Rect2(Vector2(left, mark.y - 26), Vector2(width, 21)))
				labels.append(Rect2(mark - Vector2.ONE * 10, Vector2.ONE * 20))
				draw_string(font, Vector2(left, mark.y - 10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	if goal != Vector3.ZERO:
		var goal_marker := _world_to_map_position(goal)
		var near := is_instance_valid(tracked) and goal_marker.distance_to(_world_to_map_position(tracked.global_position)) < 20
		if near:
			# At chart scale even two different docks can share one pixel.
			var from := _world_to_map_position(tracked.global_position)
			goal_marker = nearby_goal(from, goal - tracked.global_position, _map_rect)
			draw_line(from, goal_marker, BRASS, 1.5, true)
		marks.append(goal_marker)
		_draw_goal(goal_marker, 10.0)
	if is_instance_valid(tracked):
		_draw_position(_world_to_map_position(tracked.global_position))
	_draw_course(font, tracked, goal, directory, nearby)
	if world.treasure_director and world.treasure_director.is_active() and _position_is_discovered(world.treasure_director.get_target_position()):
		var treasure_marker := _world_to_map_position(world.treasure_director.get_target_position())
		draw_string(font, treasure_marker + Vector2(-8.0, 7.0), "X", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Color(1.0, 0.2, 0.15))
	if world.coldwater_curse_director and world.coldwater_curse_director.has_method("is_active") and world.coldwater_curse_director.is_active() and _position_is_discovered(world.coldwater_curse_director.get_cove_position()):
		var coldwater_marker := _world_to_map_position(world.coldwater_curse_director.get_cove_position())
		draw_circle(coldwater_marker, 9.0, Color(0.25, 0.85, 0.95), false, 2.5)
		draw_string(font, coldwater_marker + Vector2(-6.0, 6.0), "C", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(0.65, 0.95, 1.0))
	if legend_visible:
		for prize in world.legendary_prize_ships:
			if is_instance_valid(prize) and not prize.is_captured and Discovery.is_charted(prize.global_position):
				var prize_marker := _world_to_map_position(prize.global_position)
				draw_colored_polygon(PackedVector2Array([prize_marker + Vector2(0, -7), prize_marker + Vector2(7, 0), prize_marker + Vector2(0, 7), prize_marker + Vector2(-7, 0)]), Color(0.95, 0.28, 0.18))
	# Hidden cove only after discovery (Initiative 9).
	if world.hidden_cove_director and world.hidden_cove_director.has_method("is_discovered") \
			and world.hidden_cove_director.is_discovered():
		var cove_marker := _world_to_map_position(world.hidden_cove_director.get_cove_position())
		draw_circle(cove_marker, 5.0, Color(0.2, 0.65, 0.35))
		if legend_visible:
			draw_string(font, cove_marker + Vector2(8.0, 3.0), "cove", HORIZONTAL_ALIGNMENT_LEFT, 50.0, 12, Color(0.5, 0.85, 0.55))
	# Held fort banners (Initiative 4 territory).
	if world.fort_capture_director and world.fort_capture_director.has_method("get_held_fort_ids"):
		for fort_id in world.fort_capture_director.get_held_fort_ids():
			var fort_pos: Vector3 = world.fort_capture_director.get_fort_world_position(fort_id)
			if fort_pos == Vector3.ZERO:
				continue
			var fort_marker := _world_to_map_position(fort_pos)
			var half := 6.0
			draw_rect(Rect2(fort_marker - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), Color(0.2, 0.75, 0.35, 0.9), true)
			draw_rect(Rect2(fort_marker - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), Color(0.95, 0.9, 0.4), false, 1.5)
			if legend_visible:
				draw_string(font, fort_marker + Vector2(9.0, 3.0), "fort", HORIZONTAL_ALIGNMENT_LEFT, 60.0, 12, Color(0.55, 0.9, 0.6))
	if legend_visible:
		_draw_site_labels(font, sites, labels, marks)
		_draw_key(font, demands)
	else:
		_draw_owners(font)


## L, unless he gave L to a screen of his own choice.
func _legend_key_name() -> String:
	for action: StringName in [&"toggle_map", &"toggle_inventory", &"toggle_crew"]:
		if SettingsService.get_binding_text(action) == "L":
			return SettingsService.get_binding_text(&"switch_weapon")
	return "L"


func hint() -> String:
	var keys := "%s / ESC close  •  %s legend" % [SettingsService.get_binding_text(&"toggle_map"), _legend_key_name()]
	if not legend_visible:
		return keys
	var marks := "  •  you  •  gold diamond = your goal"
	if world and world.coastal_director and not world.coastal_director.targets().is_empty():
		marks += "  •  turquoise ring = sea lead"
	return keys + marks + "  •  ⚓ fish  •  ◦ minor  •  ▣ fort  •  island rings = owner  •  X treasure"


func _draw_land() -> void:
	for island_value in world.islands.values():
		var island := island_value as Island
		var id := island.definition.island_id
		if not _shores.has(id):
			_shores[id] = _shoreline(island)
		var land := PackedVector2Array()
		for point: Vector3 in _shores[id]:
			land.append(_world_to_map_position(point))
		draw_colored_polygon(land, Color(0.36, 0.42, 0.26))
		land.append(land[0])
		draw_polyline(land, Color(0.8, 0.7, 0.45), 1.5)


## Where the sand meets the water, looking out from the middle.
func _shoreline(island: Island) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var reach := island.definition.island_size * 0.5
	for step in 48:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 48.0)
		var out := reach
		while out > reach * 0.2 and Grounding.ground_world(island, island.global_position + way * out, 0.0).y < 0.0:
			out -= 2.0
		points.append(island.global_position + way * out)
	return points


## Everything you have not been near stays covered.
func _draw_cover() -> void:
	var side := _map_rect.size / float(Discovery.CHART_GRID)
	for y in Discovery.CHART_GRID:
		for x in Discovery.CHART_GRID:
			if not Discovery.is_tile_charted(Vector2i(x, y)):
				draw_rect(Rect2(_map_rect.position + Vector2(x, y) * side, side + Vector2.ONE), Color("0e2b3a"), true)


func _position_is_discovered(position: Vector3) -> bool:
	for island_value in world.islands.values():
		var island := island_value as Island
		if island.global_position.distance_to(position) <= island.definition.island_size * 0.8 + 45.0:
			return should_render_island(island.definition.island_id, GameState.discovered_islands, world.starting_island)
	return false


## Magnify a short course along the actual bearing. At the chart edge a
## combined marker is preferable to pointing the captain the wrong way.
static func nearby_goal(origin: Vector2, course: Vector3, chart: Rect2) -> Vector2:
	var ray := Vector2(course.x, course.z).normalized()
	for length in [35.0, 28.0, 22.0]:
		var end: Vector2 = origin + ray * length
		if chart.grow(-11).has_point(end):
			return end
	return origin


func _draw_goal(point: Vector2, r: float) -> void:
	var diamond := PackedVector2Array([point + Vector2.UP * r, point + Vector2.RIGHT * r, point + Vector2.DOWN * r, point + Vector2.LEFT * r, point + Vector2.UP * r])
	draw_colored_polygon(diamond, Color("47341c"))
	draw_polyline(diamond, Color.GOLD, 2.0, true)


func _draw_position(point: Vector2) -> void:
	draw_circle(point, 8.0, Color("092031"))
	draw_circle(point, 5.0, Color("28ceff"))
	draw_circle(point, 8.0, Color.WHITE, false, 1.5, true)


func _draw_rose(font: Font, span: float) -> float:
	var center := Vector2(span / 2, size.y / 2 - (70 if size.y < 540 else 94))
	var r := clampf(size.y * 0.09, 28, 62)
	draw_circle(center, r, Color(BRASS, 0.6), false, 1.0, true)
	draw_circle(center, r * 0.77, Color(BRASS, 0.32), false, 1.0, true)
	for i in 8:
		var ray := Vector2.UP.rotated(i * PI / 4)
		var tip := center + ray * r * (1.0 if i % 2 == 0 else 0.56)
		for sign: int in [-1, 1]:
			var edge := center + ray.orthogonal() * sign * r * 0.14
			draw_colored_polygon(PackedVector2Array([center, edge, tip]), BRASS if sign == 1 else Color("577b7d"))
	draw_circle(center, 3.0, IVORY)
	draw_string(font, Vector2(0, center.y - r - 7), "N", HORIZONTAL_ALIGNMENT_CENTER, span, 14, BRASS)
	return center.y + r + 28


func _draw_course(font: Font, tracked: Node3D, goal: Vector3, directory: Array[Dictionary], nearby: String) -> void:
	var span := _map_rect.position.x
	var line := _draw_rose(font, span) if directory.is_empty() else maxf(22, (size.y - 142 - directory.size() * 26) * 0.5)
	var fs := 14 if size.y < 540 else 17
	var heading_text := "COURSE" if nearby.is_empty() else "At " + nearby
	draw_string(font, Vector2(0, line), heading_text, HORIZONTAL_ALIGNMENT_CENTER, span, 14, AQUA)
	var name_text := "Free sailing"
	if goal != Vector3.ZERO and world.guidance:
		var mission := String(world.guidance.get_objective_bundle().objective)
		if world.campaign_director and goal.is_equal_approx(world.campaign_director.get_guidance_target()):
			mission = world.campaign_director.get_objective_text()
		name_text = mission.get_slice("  •  ", 0).split(" — ")[-1].capitalize().replace(" To ", " to ").replace(" The ", " the ")
	var title := Rect2(Vector2(12, line + 9), Vector2(span - 24, font.get_height(fs) * 2))
	draw_multiline_string(font, title.position + Vector2(0, font.get_ascent(fs)), name_text, HORIZONTAL_ALIGNMENT_CENTER, title.size.x, fs, 2, IVORY)
	if goal != Vector3.ZERO and is_instance_valid(tracked):
		var delta := goal - tracked.global_position
		draw_string(font, Vector2(0, title.end.y + 20), "%s   ·   %d m" % [CompassMath.heading_text(delta), roundi(delta.length())], HORIZONTAL_ALIGNMENT_CENTER, span, fs, BRASS)
	var heading := title.end.y + 46
	draw_string(font, Vector2(0, heading), "%d / %d islands" % [get_rendered_island_count(), world.islands.size()], HORIZONTAL_ALIGNMENT_CENTER, span, 14, AQUA)
	if directory.is_empty():
		return
	var row := minf(26, (size.y - heading - 12) / directory.size())
	var left := maxf(6, span * 0.5 - 104)
	var nearest := nearby_island(tracked)
	for i in directory.size():
		var entry := directory[i]
		var pos := Vector2(left, heading + (i + 1) * row)
		var here: bool = entry.island == nearest
		var label_size := mini(fs, 14) if span < 220 else fs
		draw_string(font, pos, str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, fs, AQUA if here else BRASS)
		draw_string(font, pos + Vector2(24, 0), entry.title, HORIZONTAL_ALIGNMENT_LEFT, span - 2 * left - 63, label_size, AQUA if here else IVORY)
		if not entry.owner.is_empty():
			draw_string(font, Vector2(span - left - 42, pos.y), entry.owner, HORIZONTAL_ALIGNMENT_LEFT, 22, 12, entry.color)
		if legend_visible and entry.fishing:
			draw_string(font, Vector2(span - left - 18, pos.y), "⚓", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, AQUA)


## Use the same nearest-island search as the compass. Screen zoom never changes proximity.
func nearby_island(tracked: Node3D) -> Island:
	if not is_instance_valid(tracked):
		return null
	var nearest := world.get_island_at_position(tracked.global_position)
	if nearest and tracked.global_position.distance_to(nearest.global_position) <= 120.0:
		return nearest
	return null


func _draw_site_labels(font: Font, sites: Array[Dictionary], labels: Array[Rect2], marks: Array[Vector2]) -> void:
	for mark in marks:
		labels.append(Rect2(mark - Vector2.ONE * MARK_RADIUS, Vector2.ONE * MARK_RADIUS * 2))
	for site in sites:
		var point: Vector2 = site.point
		var bounds := font.get_string_size(site.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		# A name belongs beside its dot, never across a neighboring island.
		for left: float in [point.x + 10, point.x - 10 - bounds.x]:
			var box := Rect2(Vector2(left, point.y - bounds.y / 2), bounds)
			if not _map_rect.grow(-3).encloses(box) or labels.any(func(other: Rect2) -> bool: return other.grow(3).intersects(box)):
				continue
			labels.append(box)
			draw_string(font, box.position + Vector2(0, font.get_ascent(13)), site.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("c8e2e9"))
			break


func _draw_owners(font: Font) -> void:
	var span := _map_rect.position.x
	var row := clampf(size.y * 0.08, 30, 46)
	var start := (size.y - row * TurfCatalog.GANGS.size()) * 0.5
	var x := _map_rect.end.x + maxf(8, (span - 176) / 2)
	draw_string(font, Vector2(_map_rect.end.x, start - 12), "ISLAND OWNERS", HORIZONTAL_ALIGNMENT_CENTER, span, 14, AQUA)
	var y := start
	for id: StringName in TurfCatalog.GANGS:
		var ink := GarrisonLoadout.owner_chart_color(id)
		draw_circle(Vector2(x + 6, y + 10), 6, ink, false, 2.0)
		draw_string(font, Vector2(x + 18, y + 15), GarrisonLoadout.owner_chart_glyph(id), HORIZONTAL_ALIGNMENT_LEFT, 32, 13, ink.lightened(0.4))
		draw_string(font, Vector2(x + 51, y + 15), TurfCatalog.GANGS[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, IVORY)
		y += row


func _draw_key(font: Font, demands: Array[String]) -> void:
	var labels := ["You", "Your goal", "Sea lead", "Fishing", "Minor site", "Held fort", "Treasure", "Prize ship"]
	var demand_height := demands.size() * 18
	var row := minf(clampf(size.y * 0.065, 24, 37), (size.y - 106 - demand_height) / labels.size())
	var x := _map_rect.end.x + _map_rect.position.x * 0.5 - 46
	var y := maxf(82, (size.y - row * labels.size() - demand_height) / 2)
	draw_string(font, Vector2(x, y - 14), "CHART KEY", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AQUA)
	for i in labels.size():
		var mark := Vector2(x, y + (i + 0.5) * row)
		match i:
			0: _draw_position(mark)
			1: _draw_goal(mark, 8)
			2:
				draw_circle(mark, 8, Color("70ffe2"), false, 2.0)
				draw_circle(mark, 2.5, Color("70ffe2"))
			3: draw_string(font, mark + Vector2(-10, 5), "⚓", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, BRASS)
			4: draw_circle(mark, 5, Color("91b8c7"))
			5: draw_rect(Rect2(mark - Vector2(6, 6), Vector2(12, 12)), Color("33bf59"))
			6: draw_string(font, mark + Vector2(-6, 6), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ff573d"))
			7: draw_string(font, mark + Vector2(-8, 5), "◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("fa5128"))
		draw_string(font, mark + Vector2(19, 5), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, IVORY)
	for i in demands.size():
		var line := y + row * labels.size() + 18 * (i + 1)
		draw_string(font, Vector2(x - 9, line), demands[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BRASS)


func _live_island_owner(island_id: StringName, fallback: String) -> StringName:
	if GameState.campaign_state != null and GameState.campaign_state.island_owners.has(String(island_id)):
		return GameState.campaign_state.get_island_owner(island_id)
	return StringName(fallback)


func _world_to_map_position(world_position: Vector3) -> Vector2:
	# Half-extent of the charted square. Tied to the island ring so widening the
	# archipelago cannot push an island off the map it is drawn on.
	var world_bounds := IslandLayout.CHART_BOUNDS
	# Whoever sails off the chart stays at its edge.
	return (_map_rect.position + Vector2(
		(world_position.x / world_bounds * 0.5 + 0.5) * _map_rect.size.x,
		(world_position.z / world_bounds * 0.5 + 0.5) * _map_rect.size.y
	)).clamp(_map_rect.position, _map_rect.end)
