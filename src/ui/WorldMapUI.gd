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
	hide()


func _process(_delta: float) -> void:
	# A talk can also start by itself, and must be seen.
	if is_open and someone_talks(self):
		close()
	if is_open:
		queue_redraw()


## Handle the open chart before its full-screen Control stops mouse clicks.
func _input(event: InputEvent) -> void:
	if not is_open:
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
	for place: Vector2 in [right, middle - Vector2(beside.x, 0.0), middle + Vector2(0.0, beside.y), middle - Vector2(0.0, beside.y)]:
		var name_rect := Rect2(place, name_size)
		if area.encloses(name_rect) and not marks.any(func(mark: Vector2) -> bool: return name_rect.grow(MARK_RADIUS).has_point(mark)):
			return place
	return right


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


func _draw() -> void:
	if world == null:
		return
	# One dark backdrop + one gold hairline. No stacked Kenney panel/inset frames.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.035, 0.055, 0.94))
	# Square, like the sea it shows.
	var side := minf(size.x - MAP_MARGIN.x * 2.0, size.y - MAP_MARGIN.y * 2.0)
	_map_rect = Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	draw_rect(_map_rect, Color(0.03, 0.14, 0.2, 0.96), true)
	var chart_rect := _map_rect.grow(-10.0)
	draw_rect(chart_rect, Color(0.035, 0.17, 0.24, 0.5), true)
	_draw_land()
	_draw_cover()
	draw_rect(_map_rect, Color(0.86, 0.7, 0.32, 0.9), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, _map_rect.position.y - 18), "ARCHIPELAGO CHART", HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Color(1.0, 0.79, 0.3))
	draw_multiline_string(font, Vector2(24, _map_rect.end.y + 24.0), tr(hint()), HORIZONTAL_ALIGNMENT_CENTER, size.x - 48, HINT_SIZE, -1, Color(0.78, 0.86, 0.88))

	# Discovered minor sites only — never show fog-hidden texture.
	if world.minor_site_director and world.minor_site_director.has_method("get_discovered_ids"):
		for site_id in world.minor_site_director.get_discovered_ids():
			var site_pos: Vector3 = world.minor_site_director.get_site_position(site_id)
			var site_marker := _world_to_map_position(site_pos)
			draw_circle(site_marker, 5.0, Color(0.55, 0.72, 0.78))
			draw_circle(site_marker, 7.0, Color(0.75, 0.88, 0.92), false, 1.2)
			if legend_visible:
				draw_string(font, site_marker + Vector2(8.0, 3.0), String(site_id).replace("_", " ").capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 120.0, 12, Color(0.78, 0.88, 0.9))

	# Your goal shows through the cover, or nobody could find a place they have never been.
	var goal := world.get_guidance_waypoint()
	var tracked: Node3D = world.player_ship if world.player_aboard else world.player
	var marks: Array[Vector2] = []
	if goal != Vector3.ZERO:
		marks.append(_world_to_map_position(goal))
	if is_instance_valid(tracked):
		marks.append(_world_to_map_position(tracked.global_position))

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
		var reach := RING_RADIUS
		for point: Vector3 in _shores[island.definition.island_id]:
			reach = maxf(reach, marker.distance_to(_world_to_map_position(point)))
		var name_size := font.get_string_size(island.definition.display_name, HORIZONTAL_ALIGNMENT_LEFT, 150.0, NAME_FONT_SIZE)
		var name_at := place_name(marker, reach, name_size, marks, _map_rect) + Vector2(0.0, font.get_ascent(NAME_FONT_SIZE))
		draw_string(font, name_at, island.definition.display_name, HORIZONTAL_ALIGNMENT_LEFT, 150.0, NAME_FONT_SIZE, Color(0.92, 0.9, 0.76))
		if legend_visible:
			var glyph := GarrisonLoadout.owner_chart_glyph(owner_id)
			if glyph != "":
				draw_string(font, marker + Vector2(15.0, 18.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, 40.0, 12, island_color.lightened(0.25))
			var need := MarketStallCatalog.Ledger.need(island.definition.island_id)
			if need != "":
				draw_string(font, marker + Vector2(15, -14), "Needs " + need, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.GOLD)
			if has_fishing_marker_for(island.definition.island_id):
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
			draw_circle(mark, 9.0, ink, false, 2.0)
			draw_circle(mark, 2.5, ink)
			if legend_visible:
				var title: String = world.coastal_director.QUESTS[id].title
				var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				var left := mark.x + 11 if mark.x + width + 15 < _map_rect.end.x else mark.x - width - 11
				draw_string(font, Vector2(left, mark.y - 10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	if goal != Vector3.ZERO:
		var goal_marker := _world_to_map_position(goal)
		draw_polyline(PackedVector2Array([goal_marker + Vector2(0, -11), goal_marker + Vector2(11, 0), goal_marker + Vector2(0, 11), goal_marker + Vector2(-11, 0), goal_marker + Vector2(0, -11)]), Color.GOLD, 2.5)
	if is_instance_valid(tracked):
		var player_marker := _world_to_map_position(tracked.global_position)
		draw_circle(player_marker, 6.0, Color(0.15, 0.8, 1.0))
		draw_circle(player_marker, 9.0, Color.WHITE, false, 2.0)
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
	_draw_compass_rose(font)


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
				draw_rect(Rect2(_map_rect.position + Vector2(x, y) * side, side + Vector2.ONE), Color(0.045, 0.06, 0.07), true)


func _position_is_discovered(position: Vector3) -> bool:
	for island_value in world.islands.values():
		var island := island_value as Island
		if island.global_position.distance_to(position) <= island.definition.island_size * 0.8 + 45.0:
			return should_render_island(island.definition.island_id, GameState.discovered_islands, world.starting_island)
	return false


func _draw_compass_rose(font: Font) -> void:
	var center := _map_rect.position + Vector2(58.0, 92.0)
	if _map_rect.size.x < 350 and _map_rect.position.x >= 110:
		center = Vector2(_map_rect.position.x - 68, _map_rect.get_center().y)
	draw_circle(center, 36.0, Color(0.02, 0.08, 0.1, 0.7))
	draw_circle(center, 36.0, Color(0.8, 0.67, 0.38), false, 2.0)
	draw_line(center + Vector2(0.0, 24.0), center + Vector2(0.0, -25.0), Color.WHITE, 2.0)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -31.0), center + Vector2(-6.0, -20.0), center + Vector2(6.0, -20.0)]), Color(1.0, 0.5, 0.2))
	draw_string(font, center + Vector2(-6.0, -40.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)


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
