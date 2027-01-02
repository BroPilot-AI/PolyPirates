extends CanvasLayer

## Live vitals + objective strip. Single glass panel, no multi-border chrome.

@onready var objective: Label = $SafeArea/Panel/Margin/VBox/Objective
@onready var status: Label = $SafeArea/Panel/Margin/VBox/Status
@onready var panel: PanelContainer = $SafeArea/Panel
@onready var crosshair: Label = $Crosshair
@onready var vbox: VBoxContainer = $SafeArea/Panel/Margin/VBox

var world: WorldGame
@onready var blade := preload("res://src/ui/BladeWarning.gd").new()
var _queued_toast := ""
var _danger_text := ""
var _yielded_to_dialogue := false
var _hp_caption: Label
var _stamina_caption: Label
var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var gold_label: Label
var heat_label: Label
var ammo_label: Label
var hurt_flash: ColorRect
var _last_obj := ""
var _last_status := ""
var _last_hp := -1
var _last_stam := -1
var _last_gold := -1
var _last_heat_stars := -1
var _last_ammo := ""
var _hurt_timer: float = 0.0
var toast_label: Label
var _toast_timer: float = 0.0
var reward_label: Label
var _reward_timer: float = 0.0
var _reward_queue: Array[Dictionary] = []
var _gold_pulse: Tween
var _last_morality: int = 0
var _last_morality_tier: StringName = &"uncharted"
var _last_reputation: Dictionary = {}


static func format_sailing_status(hp: int, max_hp: int, breaches: int, flood_percent: int, anchored: bool, broadside: String, crew: String, action: String, morality: String, sail_text: String = "", wind_text: String = "") -> String:
	return GuidanceSystem._format_sailing(hp, max_hp, breaches, flood_percent, anchored, broadside, crew, action, morality, sail_text, wind_text)


func _ready() -> void:
	world = get_parent() as WorldGame
	_skin_panel()
	_build_vitals()
	_build_reward_delta()
	_build_hurt_flash()
	_build_toast()
	add_child(blade)
	get_viewport().size_changed.connect(_fit_hud)
	panel.resized.connect(_place_notice)
	_fit_hud()
	if not Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.connect(_on_player_damaged)
	if not Events.toast_requested.is_connected(_on_toast):
		Events.toast_requested.connect(_on_toast)
	if not Events.contract_completed.is_connected(_on_contract_completed):
		Events.contract_completed.connect(_on_contract_completed)
	if not Events.gold_changed.is_connected(_on_gold_changed):
		Events.gold_changed.connect(_on_gold_changed)
	if not Events.item_collected.is_connected(_on_item_collected):
		Events.item_collected.connect(_on_item_collected)
	_last_morality = GameState.story_state.morality
	_last_morality_tier = GameState.story_state.get_morality_tier()
	if not GameState.story_state.morality_changed.is_connected(_on_morality_changed):
		GameState.story_state.morality_changed.connect(_on_morality_changed)
	if not Events.quest_accepted.is_connected(_on_quest_accepted):
		Events.quest_accepted.connect(_on_quest_accepted)
	if not Events.memory_unlocked.is_connected(_on_memory_unlocked):
		Events.memory_unlocked.connect(_on_memory_unlocked)
	if not Events.reputation_changed.is_connected(_on_reputation_changed):
		Events.reputation_changed.connect(_on_reputation_changed)
	if not Events.ship_breach_planked.is_connected(_on_ship_breach_planked):
		Events.ship_breach_planked.connect(_on_ship_breach_planked)
	if not Events.ship_bailed.is_connected(_on_ship_bailed):
		Events.ship_bailed.connect(_on_ship_bailed)
	Events.xp_gained.connect(_on_xp_gained)
	Events.player_level_up.connect(_on_player_level_up)
	_seed_reputation_cache()
	if objective:
		objective.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
		objective.add_theme_constant_override("outline_size", 3)
	if status:
		status.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
		status.add_theme_constant_override("outline_size", 3)


func _fit_hud() -> void:
	var screen := get_viewport().get_visible_rect().size
	var compact := screen.x < 1080 or screen.y < 600
	var edge := 12 if compact else 20
	var safe := $SafeArea as MarginContainer
	safe.offset_top = edge
	safe.offset_left = edge
	panel.custom_minimum_size.x = clampf(screen.x - 182.0, 240.0, 526.0)
	var margin := $SafeArea/Panel/Margin as MarginContainer
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 2 if compact else 6)
	vbox.add_theme_constant_override("separation", 3 if compact else 5)
	objective.add_theme_font_size_override("font_size", 15 if compact else 18)
	status.add_theme_font_size_override("font_size", 13 if compact else 15)
	var vitals := get_node("Vitals") as Control
	vitals.size.x = 152 if compact else 214
	vitals.position.x = edge
	hp_bar.custom_minimum_size.x = vitals.size.x
	stamina_bar.custom_minimum_size.x = vitals.size.x
	toast_label.add_theme_font_size_override("font_size", 14 if compact else 17)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.size = Vector2(clampf(screen.x - 308, 250, 600), 0)
	toast_label.position.x = floorf((screen.x - toast_label.size.x) / 2)
	_place_notice()


func _place_notice() -> void:
	if is_instance_valid(toast_label):
		toast_label.position.y = ceilf(panel.get_global_rect().end.y) + 10.0


const BRASS := Color("ae834d")
const AIR := Color("5fe2d3")
const DANGER := Color("ff835e")
const SAIL := Color("efc875")
const ENERGY := Color("338cd9")


func _glass(surface: Control, color: Color) -> StyleBoxFlat:
	var flat := StyleBoxFlat.new()
	flat.bg_color = color
	flat.set_border_width_all(1)
	flat.border_color = BRASS.darkened(0.32)
	flat.set_corner_radius_all(6)
	flat.shadow_color = Color("020a1280")
	flat.shadow_size = 4
	flat.shadow_offset = Vector2(0, 2)
	surface.add_theme_stylebox_override("panel", flat)
	surface.draw.connect(_draw_rim.bind(surface))
	return flat


func _draw_rim(surface: Control) -> void:
	var right := surface.size.x - 6.0
	if right <= 12:
		return
	surface.draw_line(Vector2(6, 1), Vector2(right, 1), Color("ffdf94aa"), 1)
	surface.draw_line(Vector2(7, 3), Vector2(right, 3), Color("95dcff33"), 2)
	surface.draw_line(Vector2(6, 1), Vector2(minf(58, right), 1), Color("ffe6ad"), 2)


func _skin_panel() -> void:
	var flat := _glass(panel, Color("081c2be6"))
	flat.content_margin_left = 14
	flat.content_margin_top = 10
	flat.content_margin_right = 14
	flat.content_margin_bottom = 10
	panel.set_meta("kenney_rpg_ui", true)


func _build_vitals() -> void:
	# Vitals live in their own flat bottom-left cluster — sharing the objective
	# panel made the health/stamina bars read as quest progress.
	var vitals_root := Control.new()
	vitals_root.name = "Vitals"
	vitals_root.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals_root.position = Vector2(24.0, -128.0)
	vitals_root.size = Vector2(240.0, 112.0)
	vitals_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vitals_root)

	var shade := Panel.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = -7
	shade.offset_right = 7
	shade.offset_top = 7
	shade.offset_bottom = 4
	_glass(shade, Color("041621d6"))
	vitals_root.add_child(shade)

	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_END
	stack.add_theme_constant_override("separation", 3)
	vitals_root.add_child(stack)

	_hp_caption = _make_bar_caption("HEALTH", Color("ffcdc0"))
	stack.add_child(_hp_caption)
	hp_bar = _make_bar(Color(0.75, 0.18, 0.16), Color(0.1, 0.04, 0.04, 0.72))
	hp_bar.name = "HPBar"
	hp_bar.custom_minimum_size = Vector2(190, 12)
	stack.add_child(hp_bar)

	_stamina_caption = _make_bar_caption("STAMINA", Color("b3eaff"))
	_stamina_caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	stack.add_child(_stamina_caption)
	stamina_bar = _make_bar(Color(0.2, 0.55, 0.85), Color(0.04, 0.07, 0.12, 0.72))
	stamina_bar.name = "StaminaBar"
	stamina_bar.custom_minimum_size = Vector2(150, 9)
	stack.add_child(stamina_bar)

	# Let ammunition wrap on a second line instead of pushing the bars
	# outside the panel when the purse and all five stars are visible.
	var coin_row := HFlowContainer.new()
	coin_row.name = "CoinRow"
	coin_row.add_theme_constant_override("h_separation", 8)
	coin_row.add_theme_constant_override("v_separation", 0)
	stack.add_child(coin_row)

	gold_label = Label.new()
	gold_label.name = "GoldLabel"
	gold_label.add_theme_font_size_override("font_size", 15)
	gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	gold_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	gold_label.add_theme_constant_override("outline_size", 3)
	coin_row.add_child(gold_label)

	heat_label = Label.new()
	heat_label.name = "HeatLabel"
	heat_label.add_theme_font_size_override("font_size", 15)
	heat_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22))
	heat_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	heat_label.add_theme_constant_override("outline_size", 3)
	heat_label.visible = false
	coin_row.add_child(heat_label)

	ammo_label = Label.new()
	ammo_label.name = "AmmoLabel"
	ammo_label.add_theme_font_size_override("font_size", 14)
	ammo_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	ammo_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	ammo_label.add_theme_constant_override("outline_size", 3)
	ammo_label.visible = false
	coin_row.add_child(ammo_label)


func _make_bar_caption(text: String, tint: Color) -> Label:
	var caption := Label.new()
	caption.text = text
	caption.add_theme_font_size_override("font_size", 11)
	caption.add_theme_color_override("font_color", tint)
	caption.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	caption.add_theme_constant_override("outline_size", 3)
	return caption


func _make_bar(fill: Color, back: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 100
	bar.value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = back
	bg.set_corner_radius_all(3)
	bg.set_content_margin_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _process(delta: float) -> void:
	_tick_hurt_flash(delta)
	if world and world.dialogue_covers_hud:
		blade.clear()
		if visible:
			hide()
			_yielded_to_dialogue = true
		return
	if _yielded_to_dialogue and not (world._death_panel and world._death_panel.visible):
		show()
		_yielded_to_dialogue = false
	_tick_reward_delta(delta)
	if not world or not is_instance_valid(world.player):
		if status and status.text != "Preparing Port Royal...":
			status.text = "Preparing Port Royal..."
		return
	blade.update_warning(world, delta)
	_tick_toast(delta)
	panel.visible = not (world.coastal_director and world.coastal_director.dialogue_open)
	if world.prize_confrontation_open:
		if crosshair:
			crosshair.visible = false
		return

	_update_vitals()
	_update_ammo()
	_update_crosshair()

	var guidance = world.get("guidance")
	if guidance and guidance.has_method("get_objective_bundle"):
		var bundle: Dictionary = guidance.get_objective_bundle()
		var obj := String(bundle.get("objective", ""))
		var st := String(bundle.get("status", ""))
		if obj != _last_obj:
			_last_obj = obj
			objective.text = obj
		if st != _last_status:
			_last_status = st
			status.text = st
		return
	if _last_obj != "SAIL THE ARCHIPELAGO":
		_last_obj = "SAIL THE ARCHIPELAGO"
		objective.text = _last_obj
	var moral := _morality_status()
	if moral != _last_status:
		_last_status = moral
		status.text = moral


func _update_vitals() -> void:
	var captain := world.player
	var aboard := world.player_aboard and is_instance_valid(world.player_ship)
	var stats = world.player_ship.stats if aboard else captain.stats
	if stats == null:
		return
	var title := "HULL" if aboard else "HEALTH"
	if int(stats.current_hp) != _last_hp or int(stats.max_hp) != hp_bar.max_value or not _hp_caption.text.begins_with(title):
		_last_hp = int(stats.current_hp)
		hp_bar.max_value = stats.max_hp
		hp_bar.value = stats.current_hp
		_hp_caption.text = "%s   %d / %d" % [title, _last_hp, stats.max_hp]
	if aboard:
		var ship := world.player_ship
		var trim := roundi(ship.current_sail * 100.0)
		var helm := "STEADY"
		if ship.is_anchored or ship.is_docked:
			helm = "ANCHORED" if ship.is_anchored else "DOCKED"
		elif ship.current_sail <= 0.0:
			helm = "FURLED"
		elif absf(ship.helm_input) > 0.01:
			helm = "TURN LEFT" if ship.helm_input > 0.0 else "TURN RIGHT"
		_set_gauge("SAIL %d%%   %s" % [trim, helm], trim, 100, SAIL)
	elif captain.is_submerged() or (captain.is_swimming and captain.current_breath < captain.max_breath):
		var depth := maxi(0, roundi(-captain.global_position.y))
		var state := "%d m" % depth
		var low_air := captain.should_surface()
		if low_air:
			var rise := KeyNames.pad_text([&"jump"]) if InputBindings.using_pad else SettingsService.get_binding_text(&"jump")
			# Long bindings remain spelled out in navigation above.
			state = "%s RISE NOW" % rise if rise.length() <= 6 else "RISE NOW"
		_set_gauge("AIR %ds   %s" % [ceili(captain.current_breath), state],
			roundi(captain.get_breath_fraction() * 100), 100, DANGER if low_air else AIR)
	else:
		if int(stats.current_stamina) != _last_stam or stats.max_stamina != stamina_bar.max_value:
			_set_gauge("STAMINA   %d / %d" % [stats.current_stamina, stats.max_stamina],
				stats.current_stamina, stats.max_stamina, ENERGY)
			_last_stam = int(stats.current_stamina)
	if GameState.gold != _last_gold:
		_last_gold = GameState.gold
		gold_label.text = "%dG" % GameState.gold
	var stars := 0
	if GameState.campaign_state != null:
		stars = HeatLedger.heat_stars(GameState.campaign_state.navy_heat)
	if stars != _last_heat_stars and is_instance_valid(heat_label):
		_last_heat_stars = stars
		heat_label.text = "★".repeat(stars)
		heat_label.visible = stars > 0


func _set_gauge(caption: String, amount: int, maximum: int, tint: Color) -> void:
	_last_stam = -1
	stamina_bar.max_value = maximum
	stamina_bar.value = amount
	if _stamina_caption.text != caption:
		_stamina_caption.text = caption
		_stamina_caption.add_theme_color_override("font_color", tint.lightened(0.48))
		(stamina_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = tint


func _update_ammo() -> void:
	if ammo_label == null or not is_instance_valid(world.player) or not is_instance_valid(world.player.animation_controller):
		return
	var ac = world.player.animation_controller
	var text := ""
	if bool(ac.rifle_equipped):
		var reloading := bool(ac.is_rifle_reloading()) if ac.has_method("is_rifle_reloading") else false
		text = "RIFLE %s" % ("…" if reloading else str(ac.get_rifle_ammo()))
	elif bool(ac.pistol_equipped):
		var reloading_p := bool(ac.is_pistol_reloading()) if ac.has_method("is_pistol_reloading") else false
		var cap := int(ac.pistol_ammo.max_ammo) if ac.pistol_ammo else 1
		var cur := int(ac.get_pistol_ammo()) if ac.has_method("get_pistol_ammo") else 0
		var dual := "DUAL " if bool(ac.dual_pistol_equipped) else ""
		text = "%s%d/%d%s" % [dual, cur, cap, " …" if reloading_p else ""]
	if text != _last_ammo:
		_last_ammo = text
		ammo_label.text = text
	ammo_label.visible = not text.is_empty() and not world.player_aboard


func _update_crosshair() -> void:
	if crosshair == null:
		return
	var armed := false
	if is_instance_valid(world.player) and is_instance_valid(world.player.animation_controller):
		var ac = world.player.animation_controller
		armed = bool(ac.pistol_equipped) or bool(ac.rifle_equipped) or bool(ac.sword_equipped)
	crosshair.visible = armed and not world.player_aboard and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED


func _morality_status() -> String:
	return "Morality %+d [%s]" % [GameState.story_state.morality, String(GameState.story_state.get_morality_tier()).to_upper()]


func _build_hurt_flash() -> void:
	hurt_flash = ColorRect.new()
	hurt_flash.name = "HurtFlash"
	hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_flash.color = Color(0.55, 0.05, 0.02, 0.0)
	hurt_flash.z_index = -1
	add_child(hurt_flash)


func _build_reward_delta() -> void:
	reward_label = Label.new()
	reward_label.name = "RewardDelta"
	reward_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	reward_label.position = Vector2(24.0, -162.0)
	reward_label.size = Vector2(310.0, 28.0)
	reward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward_label.pivot_offset = Vector2(0.0, 14.0)
	reward_label.add_theme_font_size_override("font_size", 17)
	reward_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
	reward_label.add_theme_constant_override("outline_size", 4)
	reward_label.visible = false
	add_child(reward_label)


func _on_gold_changed(amount: int) -> void:
	if amount == 0:
		return
	var tint := Color(1.0, 0.84, 0.3) if amount > 0 else Color(1.0, 0.42, 0.32)
	_enqueue_reward("%+dG" % amount, tint)
	if is_instance_valid(gold_label):
		if is_instance_valid(_gold_pulse):
			_gold_pulse.kill()
		gold_label.scale = Vector2.ONE
		_gold_pulse = create_tween()
		_gold_pulse.tween_property(gold_label, "scale", Vector2(1.18, 1.18), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_gold_pulse.tween_property(gold_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_item_collected(item_id: String, quantity: int) -> void:
	if quantity <= 0:
		return
	var display_name := item_id.replace("_", " ").capitalize()
	_enqueue_reward("+%d %s" % [quantity, display_name], Color(0.65, 0.9, 1.0))


func _on_quest_accepted(quest_id: String) -> void:
	var label := quest_id.replace("_", " ").capitalize()
	_on_toast("QUEST ACCEPTED", label)


func _on_memory_unlocked(memory_id: StringName) -> void:
	var label := String(memory_id).replace("_", " ").capitalize()
	_on_toast("MEMORY UNLOCKED", label)
	_enqueue_reward("MEMORY: %s" % label, Color(0.7, 0.85, 1.0))


func _seed_reputation_cache() -> void:
	_last_reputation.clear()
	if GameState.campaign_state == null:
		return
	for faction_id in GameState.campaign_state.FACTION_IDS:
		_last_reputation[String(faction_id)] = GameState.campaign_state.get_reputation(faction_id)


static func faction_display_name(faction_id: String) -> String:
	match faction_id:
		"navy":
			return "Crown Navy"
		"french":
			return "French Colonial"
		"pirates":
			return "Free Captains"
		"merchants":
			return "Merchant Compact"
		"islanders", "natives":
			return "Islander Clans"
		"smugglers":
			return "Smuggler's Ring"
		_:
			return faction_id.replace("_", " ").capitalize()


func _on_reputation_changed(faction_id: String, new_value: int) -> void:
	var previous := int(_last_reputation.get(faction_id, new_value))
	_last_reputation[faction_id] = new_value
	var delta := new_value - previous
	if delta == 0:
		return
	var faction_name := faction_display_name(faction_id)
	var tier := &"neutral"
	if GameState.campaign_state != null:
		tier = GameState.campaign_state.get_reputation_tier(StringName(faction_id))
	var tint := Color(0.55, 0.85, 1.0) if delta > 0 else Color(1.0, 0.5, 0.4)
	_enqueue_reward("%+d %s · %s" % [delta, faction_name.to_upper(), String(tier).to_upper()], tint)
	# Tier boundary toasts — only when the standing band actually flips.
	var prev_tier := _reputation_tier_for_value(previous)
	if tier != prev_tier:
		var title := "FACTION STANDING"
		if delta > 0:
			title = "FAVORED"
		elif delta < 0:
			title = "OUT OF FAVOR"
		_on_toast(title, "%s — now %s" % [faction_name, String(tier).to_upper()])


static func _reputation_tier_for_value(value: int) -> StringName:
	if value >= 75:
		return &"allied"
	if value >= 30:
		return &"trusted"
	if value > -30:
		return &"neutral"
	if value > -75:
		return &"hostile"
	return &"hunted"


func _on_ship_breach_planked(remaining: int, _ship: Node) -> void:
	if remaining <= 0:
		_enqueue_reward("HULL SEALED", Color(0.55, 0.9, 0.6))
	else:
		_enqueue_reward("PLANKED · %d left" % remaining, Color(0.75, 0.85, 0.55))


func _on_ship_bailed(flood_level: float, _ship: Node) -> void:
	if flood_level <= 0.5:
		_enqueue_reward("BILGE DRY", Color(0.55, 0.85, 1.0))
	else:
		_enqueue_reward("BAILED · %d%%" % roundi(flood_level), Color(0.55, 0.75, 0.95))


func _on_morality_changed(value: int, tier: StringName, reason: String) -> void:
	var delta := value - _last_morality
	_last_morality = value
	if delta == 0:
		return
	var tint := Color(0.55, 0.9, 0.55) if delta > 0 else Color(0.95, 0.4, 0.38)
	var label := "%+d %s" % [delta, String(tier).to_upper()]
	if not reason.is_empty() and get_viewport().get_visible_rect().size.x >= 1080:
		label = "%s  ·  %s" % [label, reason.replace("_", " ")]
	_enqueue_reward(label, tint)
	if tier != _last_morality_tier:
		_last_morality_tier = tier
		var title := "STANDING SHIFTS"
		var body := "You are now %s." % String(tier).to_upper()
		if delta > 0:
			title = "HONOR RISES"
		elif delta < 0:
			title = "INFAMY GROWS"
		_on_toast(title, body)
	# Soft body cast follows standing immediately (no orphaned signal wiring).
	if is_instance_valid(world) and is_instance_valid(world.player):
		var Appearance := load("res://src/player/PlayerAppearance.gd")
		if Appearance:
			Appearance.apply_to_player(world.player)


func _on_xp_gained(amount: int) -> void:
	_enqueue_reward("+%d XP" % amount, Color(0.8, 0.7, 1.0))


func _on_player_level_up(level: int) -> void:
	# Quests show their own notice right after, so the queued line repeats the level.
	_enqueue_reward("CAPTAIN LEVEL %d" % level, Color(1.0, 0.85, 0.4))
	Events.toast_requested.emit("CAPTAIN LEVEL %d" % level, "A point to spend: captain's log (I), STANDING")


func _enqueue_reward(text: String, tint: Color) -> void:
	var entry := {"text": text, "tint": tint}
	if _reward_timer > 0.0 and is_instance_valid(reward_label) and reward_label.visible:
		_reward_queue.append(entry)
		return
	_show_reward_entry(entry)


func _show_reward_entry(entry: Dictionary) -> void:
	if not is_instance_valid(reward_label):
		return
	reward_label.text = String(entry.get("text", ""))
	reward_label.modulate = entry.get("tint", Color.WHITE)
	reward_label.scale = Vector2(0.9, 0.9)
	reward_label.visible = true
	_reward_timer = 1.15
	create_tween().tween_property(reward_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tick_reward_delta(delta: float) -> void:
	if not is_instance_valid(reward_label) or _reward_timer <= 0.0:
		return
	_reward_timer = maxf(_reward_timer - delta, 0.0)
	if _reward_timer > 0.0:
		reward_label.modulate.a = clampf(_reward_timer / 0.22, 0.0, 1.0)
		return
	if not _reward_queue.is_empty():
		_show_reward_entry(_reward_queue.pop_front())
	else:
		reward_label.visible = false


func _on_player_damaged(_amount: int, _attacker: Node) -> void:
	_hurt_timer = 0.28
	if hurt_flash:
		hurt_flash.color = Color(0.55, 0.05, 0.02, 0.35)


func _tick_hurt_flash(delta: float) -> void:
	if hurt_flash == null or _hurt_timer <= 0.0:
		return
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	var alpha := 0.35 * (_hurt_timer / 0.28)
	hurt_flash.color = Color(0.55, 0.05, 0.02, alpha)


func _build_toast() -> void:
	toast_label = Label.new()
	toast_label.name = "Toast"
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-220, 0)
	toast_label.size = Vector2(440, 48)
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45))
	toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
	toast_label.add_theme_constant_override("outline_size", 5)
	toast_label.visible = false
	add_child(toast_label)


func _on_toast(title: String, body: String) -> void:
	if toast_label == null:
		return
	_queued_toast = "%s\n%s" % [title, body]
	_toast_timer = 3.2
	if _danger_text.is_empty():
		toast_label.text = _queued_toast
		toast_label.visible = not _hold_notice()
		_place_notice()


func _on_contract_completed(_id: StringName, title: String, reward_gold: int) -> void:
	_on_toast("POSTING COMPLETE", "%s  •  +%dG" % [title, reward_gold])


func _hold_notice() -> bool:
	return (blade and blade.visible) or (world and is_instance_valid(world.player) and world.player.should_surface())


func _tick_toast(delta: float) -> void:
	if toast_label == null:
		return
	var danger := ""
	if world and world.player_aboard and is_instance_valid(world.player_ship):
		var ship := world.player_ship
		if ship.breach_count > 0:
			danger = "HULL BREACHED\n" + ("R plank each leak" if ship.is_anchored else "X anchor to make repairs")
		elif ship.flood_level > 0 or ship.get_fire_intensity() > 0:
			danger = "DAMAGE CONTROL\n" + ("C bail" if ship.is_anchored else "X anchor to bail")
	elif world and world.story_director:
		danger = world.story_director.attack_warning
	if danger != _danger_text:
		_danger_text = danger
		toast_label.text = _queued_toast if danger.is_empty() else danger
		toast_label.modulate = Color.WHITE if danger.is_empty() else Color(1, 0.70, 0.58)
		toast_label.visible = not danger.is_empty() or _toast_timer > 0.0
		_place_notice()
	if not danger.is_empty() or _toast_timer <= 0.0:
		return
	toast_label.visible = not _hold_notice()
	if not toast_label.visible:
		return
	_toast_timer = maxf(_toast_timer - delta, 0.0)
	if _toast_timer <= 0.0:
		toast_label.visible = false
