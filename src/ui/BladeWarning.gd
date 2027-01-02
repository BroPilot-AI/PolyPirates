extends Control
## One warning for the earliest committed strike. No target search on idle frames.
const GOLD := Color("f4d594")
const CORAL := Color("ff947a")
const FOAM := Color("78ead9")
@onready var _caption := Label.new()
var _captain: Player
var _response := ""
var _remaining := 0.0
var _tint := GOLD
var _progress := 0.0
var _bearing := 0.0
var _pointing := false


func _ready() -> void:
	name = "BladeWarning"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(210, 40)
	_caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_font_size_override("font_size", 15)
	_caption.position = Vector2(6, 0)
	_caption.size = Vector2(198, 34)
	add_child(_caption)
	Events.player_blocked.connect(_on_guard)
	hide()


func _on_guard(parried: bool) -> void:
	_response = "COUNTER" if parried else "BLOCKED"
	_remaining = Player.COUNTER_WINDOW if parried else 0.38


func _on_strike(target: Node, _damage: int) -> void:
	if target is CutlassPirate or target is CombatPirate:
		_response = "DEFEATED" if target.is_defeated else "HIT"
		_remaining = 0.35


func update_warning(world: WorldGame, delta: float) -> void:
	if world.player != _captain:
		if is_instance_valid(_captain):
			_captain.weapon_hit.disconnect(_on_strike)
		_captain = world.player
		_captain.weapon_hit.connect(_on_strike)
	_remaining = maxf(0.0, _remaining - delta)
	if not _captain.is_physics_processing() or world.captain_down() or world.player_aboard \
			or world.prize_confrontation_open or _captain.is_swimming:
		clear()
		return
	var threat: CutlassPirate
	var soonest := INF
	if get_tree().has_group(CutlassPirate.WARNING_GROUP):
		for enemy: CutlassPirate in get_tree().get_nodes_in_group(CutlassPirate.WARNING_GROUP):
			var seconds := enemy.incoming_time(_captain)
			if seconds < soonest and enemy.covers_target(_captain):
				threat = enemy
				soonest = seconds
	if not threat and _remaining <= 0.0:
		hide()
		return
	if world.talking() or _captain.is_reading():
		clear()
		return
	_pointing = threat != null
	var text := _response
	_tint = FOAM
	_progress = 0.0
	if threat:
		var toward := (threat.global_position - _captain.global_position).slide(Vector3.UP).normalized()
		var facing := _captain.get_facing().normalized()
		# Direction follows the screen while guarding follows the model's chest.
		var camera := get_viewport().get_camera_3d()
		var forward := -camera.global_basis.z.slide(Vector3.UP) if camera else facing
		_bearing = -forward.signed_angle_to(toward, Vector3.UP)
		_progress = 1.0 - clampf(soonest / maxf(threat.attack_hit_delay, 0.001), 0.0, 1.0)
		var can_guard := _captain.has_guard_weapon()
		if facing.dot(toward) < Player.BLOCK_FRONT_DOT:
			text = "TURN TO FACE"
			_tint = CORAL
		elif not can_guard or _captain.animation_controller.is_sword_hit_pending():
			text = "EXPOSED"
			_tint = CORAL
		else:
			_tint = CORAL if soonest <= Player.PARRY_WINDOW else GOLD
			if _captain.is_blocking():
				text = "GUARD UP" if _captain.can_stop_blade(soonest) else "LOW STAMINA"
			elif soonest <= Player.PARRY_WINDOW and not _captain.can_parry_on_press():
				text = "%s   BLOCK" % KeyNames.combat_key(&"block") if _captain.stats.can_spend_stamina(Player.BLOCK_STAMINA_COST) else "LOW STAMINA"
			elif soonest <= Player.PARRY_WINDOW:
				text = "%s   PARRY" % KeyNames.combat_key(&"block")
			else:
				text = "INCOMING"
	elif text == "COUNTER":
		text = "%s   COUNTER" % KeyNames.combat_key(&"melee_attack") if _captain.can_counter() else "PARRIED"
	var screen := get_viewport_rect().size
	position = (screen - size) * 0.5 + Vector2.DOWN * clampf(screen.y * 0.14, 68.0, 88.0)
	if _caption.text != text:
		_caption.text = text
		var font := _caption.get_theme_font("font")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_caption.add_theme_font_size_override("font_size", clampi(floori(15.0 * 176.0 / maxf(width, 1)), 11, 15))
	if not visible or _caption.get_theme_color("font_color") != _tint:
		_caption.add_theme_color_override("font_color", _tint)
	show()
	queue_redraw()


func clear() -> void:
	hide()
	_remaining = 0.0


func _draw() -> void:
	var w := size.x
	draw_colored_polygon(PackedVector2Array([Vector2(0, 17), Vector2(13, 0), Vector2(w-13, 0),
		Vector2(w, 17), Vector2(w-13, 35), Vector2(13, 35)]), Color("061824ec"))
	draw_line(Vector2(13, 0), Vector2(w-13, 0), GOLD, 1.5)
	draw_line(Vector2(13, 34), Vector2(w-13, 34), Color("796645"), 2)
	if not _pointing:
		return
	# Split the fill so the two ends meet on contact.
	var inset := (w * 0.5 - 13.0) * _progress
	for side in [-1, 1]:
		var x := 13.0 if side == 1 else w-13.0
		draw_line(Vector2(x, 34), Vector2(x + inset * side, 34), _tint, 3)
	var center := get_viewport_rect().size * 0.5 - position
	var head := _bearing - PI * 0.5
	draw_arc(center, 33, head-0.42, head+0.42, 16, Color("051520"), 7, true)
	draw_arc(center, 33, head-0.42, head+0.42, 16, _tint, 3, true)
	var ray := Vector2.from_angle(head)
	draw_colored_polygon(PackedVector2Array([center + ray * 42, center + ray * 30 + ray.orthogonal() * 6,
		center + ray * 30 - ray.orthogonal() * 6]), _tint)
