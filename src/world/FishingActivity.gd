class_name FishingActivity
extends Node3D

const LIVELIHOOD_CATALOG := preload("res://src/livelihoods/LivelihoodCatalog.gd")
const FishingGearScript := preload("res://src/world/FishingGear.gd")

signal state_changed(new_state: StringName)
signal fish_caught(item_id: String, display_name: String)

const DEFAULT_CATCH_TABLE: Array[Dictionary] = [
	{"id": "blue_tang", "weight": 5.0},
	{"id": "red_snapper", "weight": 3.0},
	{"id": "tuna", "weight": 1.0},
]
const CATCH_SCENES: Dictionary = {
	"blue_tang": preload("res://Assets/Quaternius/AnimatedFishBundle/Blue Tang.glb"),
	"clownfish": preload("res://Assets/Quaternius/AnimatedFishBundle/Clownfish.glb"),
	"red_snapper": preload("res://Assets/Quaternius/AnimatedFishBundle/Red Snapper.glb"),
	"parrot_fish": preload("res://Assets/Quaternius/AnimatedFishBundle/Parrot Fish.glb"),
	"coral_grouper": preload("res://Assets/Quaternius/AnimatedFishBundle/Coral Grouper.glb"),
	"puffer": preload("res://Assets/Quaternius/AnimatedFishBundle/Puffer.glb"),
	"tuna": preload("res://Assets/Quaternius/AnimatedFishBundle/Tuna.glb"),
	"black_lion_fish": preload("res://Assets/Quaternius/AnimatedFishBundle/Black Lion Fish.glb"),
	"anglerfish": preload("res://Assets/Quaternius/AnimatedFishBundle/Anglerfish.glb"),
	"swordfish": preload("res://Assets/Quaternius/AnimatedFishBundle/Swordfish.glb"),
	"goblin_shark": preload("res://Assets/Quaternius/AnimatedFishBundle/Goblin Shark.glb"),
}

## What the dock sells, in the order it is offered.
const SUPPLIES: Array[Dictionary] = [
	{"id": "bait_shrimp", "count": 3, "price": 12},
	{"id": "fishing_rod_ashwood", "count": 1, "price": 85},
	{"id": "bait_glow_worm", "count": 2, "price": 28},
	{"id": "fishing_rod_ivory", "count": 1, "price": 220},
]

const CAST_SPEED := 1.25
## Seconds into the cast when the bobber leaves the rod and when it lands.
const CAST_LEAVES := 1.1
const CAST_LANDS := 1.6
const CAST_ARC := 1.2

@export_range(1.5, 8.0, 0.25) var interaction_range: float = 3.5
@export_range(0.1, 12.0, 0.1) var bite_wait_minimum: float = 2.0
@export_range(0.1, 15.0, 0.1) var bite_wait_maximum: float = 4.5
@export_range(0.2, 3.0, 0.05) var hook_window_seconds: float = 1.15
@export_range(0.5, 6.0, 0.1) var result_display_seconds: float = 2.5
@export var random_seed: int = 4421

var player: Node3D
var fish_school: AmbientFishSchool
var last_catch_id: String = ""
var last_catch_name: String = ""
var last_sale_total: int = 0
var last_sale_count: int = 0
## The supply on show while the state is offer.
var _offer: Dictionary = {}
var spot_id: StringName = &"port_royal"
var spot_name: String = "Port Royal Inshore"
var catch_table: Array[Dictionary] = DEFAULT_CATCH_TABLE.duplicate(true)
var _state: StringName = &"idle"
var _state_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _elapsed: float = 0.0
## The captain's own rod is out, and how long ago he cast.
var _angling := false
var _cast_time: float = 0.0

@onready var bobber: MeshInstance3D = get_node_or_null("Bobber")
@onready var fishing_line: MeshInstance3D = get_node_or_null("FishingLine")
@onready var prompt: Label3D = get_node_or_null("Prompt")
@onready var spare_rod: Node3D = get_node_or_null("Rod")
@onready var bobber_rest: Vector3 = bobber.position if bobber else Vector3(7.0, -1.22, 0.0)
@onready var catch_preview: Node3D = get_node_or_null("CatchPreview")
@onready var fish_ripple: Node3D = get_node_or_null("FishRipple")


func _ready() -> void:
	_rng.seed = random_seed
	# Keep authored dock mesh colliders walkable so the player does not fall
	# through the planks when casting.
	for visual_name in ["DockVisualA", "DockVisualB"]:
		var visual := get_node_or_null(visual_name)
		if visual:
			_configure_walkable_collisions(visual)
	add_to_group("climb_surface")
	_build_fish_ripple()
	_update_visuals()


func get_climb_point(from_world: Vector3) -> Vector3:
	# Edge of the pier closest to the swimmer, on the walk surface.
	var local := to_local(from_world)
	local.y = 0.0
	local.x = clampf(local.x, -3.5, 3.5)
	local.z = clampf(local.z, -1.6, 1.6)
	return to_global(local)


func _configure_walkable_collisions(node: Node) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		body.collision_layer = 1
		body.collision_mask = 0
	for child in node.get_children():
		_configure_walkable_collisions(child)


func setup(target_player: Node3D, target_fish_school: AmbientFishSchool) -> void:
	player = target_player
	fish_school = target_fish_school


func configure_spot(new_spot_id: StringName, new_spot_name: String, new_catch_table: Array) -> void:
	spot_id = new_spot_id
	spot_name = new_spot_name
	catch_table.clear()
	for catch_data in new_catch_table:
		if catch_data is Dictionary:
			catch_table.append((catch_data as Dictionary).duplicate(true))
	if catch_table.is_empty():
		catch_table = DEFAULT_CATCH_TABLE.duplicate(true)
	# Island-specific seeds keep catches reproducible in automation while each
	# fishing ground still produces a different sequence.
	random_seed = abs(String(spot_id).hash()) + 4421
	_rng.seed = random_seed


func get_spot_id() -> StringName:
	return spot_id


func get_spot_name() -> String:
	return spot_name


func get_available_catch_ids() -> Array[String]:
	var ids: Array[String] = []
	for catch_data in catch_table:
		ids.append(String(catch_data.get("id", "")))
	return ids


func _process(delta: float) -> void:
	_elapsed += delta
	_cast_time += delta
	if _angling and _motion().activity.is_empty():
		reset_activity()
	advance_activity(delta)
	_update_prompt()
	_animate_bobber()
	_animate_fish_ripple()


func get_state() -> StringName:
	return _state


func is_active() -> bool:
	return _state != &"idle"


func can_interact() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.global_position.distance_to(global_position) > interaction_range:
		return false
	if player.has_method("is_in_water") and player.is_in_water():
		return false
	return fish_school == null or fish_school.get_fish_count() > 0


## True where E does something here: the lesser prompts then stay silent.
func takes_interact() -> bool:
	return can_interact() and _state != &"sold"


func try_interact() -> bool:
	if not can_interact():
		return false
	match _state:
		&"idle":
			return start_cast()
		&"waiting", &"bite":
			try_hook()
			return true
		&"caught", &"missed":
			reset_activity()
			return start_cast()
		&"offer":
			return try_restock_supplies()
	return false


func start_cast() -> bool:
	if _state != &"idle":
		return false
	_ensure_starter_rod()
	last_catch_id = ""
	last_catch_name = ""
	var mods := get_cast_modifiers()
	var wait_min := bite_wait_minimum * float(mods.bite_wait_mult)
	var wait_max := maxf(bite_wait_minimum, bite_wait_maximum) * float(mods.bite_wait_mult)
	_state_timer = _rng.randf_range(wait_min, maxf(wait_min, wait_max))
	if _motion():
		_state_timer += CAST_LANDS
	_set_state(&"waiting")
	return true


func try_hook() -> bool:
	if _state == &"waiting":
		_state_timer = result_display_seconds
		_set_state(&"missed")
		return false
	if _state != &"bite":
		return false
	var catch_data := _choose_weighted_catch()
	last_catch_id = String(catch_data.get("id", "blue_tang"))
	last_catch_name = String(ItemDatabase.get_item(last_catch_id).get("name", last_catch_id.capitalize()))
	GameState.add_item(last_catch_id, 1)
	_consume_active_bait()
	GameState.campaign_state.record_livelihood_yield(
		&"fishing", last_catch_id, LIVELIHOOD_CATALOG.get_catch_xp(last_catch_id)
	)
	Events.item_collected.emit(last_catch_id, 1)
	Events.fish_caught.emit(last_catch_id, last_catch_name)
	fish_caught.emit(last_catch_id, last_catch_name)
	_show_catch_preview()
	_state_timer = result_display_seconds
	_set_state(&"caught")
	return true


func advance_activity(delta: float) -> void:
	if _state == &"idle":
		return
	_state_timer -= delta
	if _state == &"waiting" and _state_timer <= 0.0:
		_state_timer = get_effective_hook_window()
		_set_state(&"bite")
	elif _state == &"bite" and _state_timer <= 0.0:
		_state_timer = result_display_seconds
		_set_state(&"missed")
	elif (_state == &"caught" or _state == &"missed" or _state == &"sold" or _state == &"offer") and _state_timer <= 0.0:
		reset_activity()


func reset_activity() -> void:
	_state_timer = 0.0
	_set_state(&"idle")


func sell_all_catches() -> int:
	var sale_total := 0
	var sold_count := 0
	var stacks: Array = GameState.get_inventory().items.duplicate()
	for stack in stacks:
		var item_data: Dictionary = ItemDatabase.get_item(stack.item_id)
		if item_data.get("type", "") != "fish":
			continue
		var quantity: int = stack.quantity
		var unit_value: int = maxi(int(item_data.get("base_price", 0)), 0)
		sale_total += unit_value * quantity
		sold_count += quantity
		GameState.remove_item(stack.item_id, quantity)
	if sale_total <= 0:
		return 0
	GameState.gold += sale_total
	last_sale_total = sale_total
	last_sale_count = sold_count
	Events.gold_changed.emit(sale_total)
	Events.fish_sold.emit(sale_total, sold_count)
	_state_timer = result_display_seconds
	_set_state(&"sold")
	return sale_total


func try_sell_catches() -> bool:
	if not can_interact():
		return false
	if sell_all_catches() > 0:
		return true
	# With the line out the next E belongs to the fish.
	if _state in [&"waiting", &"bite"]:
		return true
	_offer = _next_supply()
	if _offer.is_empty():
		return false
	_state_timer = result_display_seconds
	_set_state(&"offer")
	return true


## The first of the supplies he lacks and can pay for, or empty.
func _next_supply() -> Dictionary:
	for supply in SUPPLIES:
		if not GameState.has_item(supply.id) and GameState.gold >= int(supply.price):
			return supply
	return {}


func _offer_text() -> String:
	return "%d × %s" % [_offer.count, ItemDatabase.get_item(_offer.id).get("name", _offer.id)]


func try_restock_supplies() -> bool:
	_ensure_starter_rod()
	var supply := _offer
	if supply.is_empty():
		return false
	# Wages may go out while he reads: he buys what is on show, or sees the next offer.
	if GameState.gold < int(supply.price) or GameState.has_item(supply.id):
		_offer = _next_supply()
		if _offer.is_empty():
			reset_activity()
		else:
			_state_timer = result_display_seconds
			_set_state(&"offer")
		return true
	GameState.gold -= int(supply.price)
	GameState.add_item(supply.id, supply.count)
	Events.gold_changed.emit(-int(supply.price))
	Events.item_collected.emit(supply.id, supply.count)
	last_sale_total = -int(supply.price)
	last_sale_count = supply.count
	_state_timer = result_display_seconds
	_set_state(&"sold")
	return true


func get_inventory_fish_value() -> int:
	var total := 0
	for stack in GameState.get_inventory().items:
		var item_data: Dictionary = ItemDatabase.get_item(stack.item_id)
		if item_data.get("type", "") == "fish":
			total += int(item_data.get("base_price", 0)) * stack.quantity
	return total


func get_objective_text() -> String:
	match _state:
		&"waiting": return "FISHING — WATCH THE BOBBER"
		&"bite": return "FISHING — HOOK IT NOW!"
		&"caught": return "CAUGHT: %s" % last_catch_name.to_upper()
		&"missed": return "THE FISH GOT AWAY"
		&"offer": return "%s — %d GOLD" % [_offer_text().to_upper(), _offer.price]
		&"sold": return "SUPPLIES BOUGHT — %d GOLD" % -last_sale_total if last_sale_total < 0 else "FISH SOLD — +%d GOLD" % last_sale_total
	return spot_name.to_upper()


func get_status_text() -> String:
	match _state:
		&"waiting": return "Wait for the splash  •  E too early loses the cast  •  %s" % String(get_cast_modifiers().time_label)
		&"bite": return "Press E to hook  •  %.1f seconds" % maxf(_state_timer, 0.0)
		&"caught": return "%s worth %dG  •  F sell fish  •  E cast again" % [last_catch_name, int(ItemDatabase.get_item(last_catch_id).get("base_price", 0))]
		&"missed": return "Missed  •  E cast again"
		&"offer": return "No fish to sell  •  E buy %s for %dG  •  You have %dG" % [_offer_text(), _offer.price, GameState.gold]
		&"sold":
			if last_sale_total < 0:
				return "Supplies bought  •  %dG spent  •  Total %dG" % [-last_sale_total, GameState.gold]
			return "%d fish sold for %dG  •  Total %dG" % [last_sale_count, last_sale_total, GameState.gold]
	var inventory_value := get_inventory_fish_value()
	var mods := get_cast_modifiers()
	var gear := String(mods.rod_id).replace("fishing_rod_", "").replace("_", " ")
	if String(mods.bait_id) != "":
		gear += " + bait"
	return "E cast  •  F sell fish / see supplies  •  %s  •  Fishing %d%s" % [
		gear,
		GameState.campaign_state.get_livelihood_level(&"fishing"),
		" (%dG ready)" % inventory_value if inventory_value > 0 else "",
	]


func get_effective_hook_window() -> float:
	return hook_window_seconds * float(get_cast_modifiers().hook_window_mult)


func get_cast_modifiers() -> Dictionary:
	var owned := _owned_item_ids()
	var rod_id := FishingGearScript.select_best_rod(owned)
	var bait_id := FishingGearScript.select_best_bait(owned, _is_night())
	var mastery := GameState.campaign_state.get_livelihood_bonus(&"fishing")
	return FishingGearScript.combine_modifiers(rod_id, bait_id, _time_of_day(), mastery)


func _ensure_starter_rod() -> void:
	if not GameState.has_item("fishing_rod_basic") \
			and not GameState.has_item("fishing_rod_ashwood") \
			and not GameState.has_item("fishing_rod_ivory"):
		GameState.add_item("fishing_rod_basic", 1)


func _consume_active_bait() -> void:
	var bait_id := String(get_cast_modifiers().bait_id)
	if bait_id.is_empty():
		return
	GameState.remove_item(bait_id, 1)


func _owned_item_ids() -> Array:
	var ids: Array = []
	for stack in GameState.get_inventory().items:
		ids.append(String(stack.item_id))
	return ids


func _time_of_day() -> float:
	var world := _find_world()
	if world and world.get("day_night") != null:
		return float(world.day_night.time_of_day)
	return 0.4


func _find_world() -> Node:
	var node: Node = self
	while node:
		if node.get("day_night") != null:
			return node
		node = node.get_parent()
	if is_inside_tree():
		return get_tree().current_scene
	return null


func _is_night() -> bool:
	var time := _time_of_day()
	return time >= 0.75 or time < 0.22


func _motion() -> PlayerAnimationController:
	return player.get("animation_controller") if is_instance_valid(player) else null


## He casts, waits with the rod, and winds the line in.
func _update_angler() -> void:
	var motion := _motion()
	if motion == null:
		return
	match _state:
		&"waiting":
			_cast_time = 0.0
			_angling = true
			motion.play_activity("fish_cast", to_global(bobber_rest), CAST_SPEED)
		&"caught", &"missed":
			motion.play_activity("fish_reel", to_global(bobber_rest))
		&"idle", &"sold", &"offer":
			if _angling:
				_angling = false
				motion.stop_activity()
	if spare_rod:
		spare_rod.visible = not _angling


func _set_state(new_state: StringName) -> void:
	_state = new_state
	_update_angler()
	_update_visuals()
	Events.fishing_state_changed.emit(_state)
	state_changed.emit(_state)


func _update_visuals() -> void:
	if bobber:
		bobber.visible = _state == &"waiting" or _state == &"bite"
	if fishing_line:
		fishing_line.visible = _state == &"waiting" or _state == &"bite"
		if fishing_line.visible:
			_rebuild_line()
	if catch_preview:
		catch_preview.visible = _state == &"caught"
	if prompt:
		prompt.modulate = Color(1.0, 0.72, 0.2) if _state == &"bite" else Color.WHITE


func _update_prompt() -> void:
	if not prompt:
		return
	prompt.visible = can_interact()
	if not prompt.visible:
		return
	match _state:
		&"idle":
			var world := _find_world()
			var key := "" if world and world.has_method("is_key_taken_before") and world.is_key_taken_before(self) else "E CAST  •  "
			prompt.text = "%s\n%sF SELL / SUPPLIES" % [spot_name.to_upper(), key]
		&"waiting": prompt.text = "WAIT FOR THE BITE..."
		&"bite": prompt.text = "E  HOOK NOW!"
		&"caught": prompt.text = "CAUGHT %s — %dG\nE AGAIN  •  F SELL" % [last_catch_name.to_upper(), int(ItemDatabase.get_item(last_catch_id).get("base_price", 0))]
		&"missed": prompt.text = "MISSED  •  E TRY AGAIN"
		&"offer": prompt.text = "%s\nE BUY — %dG" % [_offer_text().to_upper(), _offer.price]
		&"sold": prompt.text = "SUPPLIES BOUGHT — %dG" % -last_sale_total if last_sale_total < 0 else "SOLD %d FISH — +%dG" % [last_sale_count, last_sale_total]


func _animate_bobber() -> void:
	if not bobber or not bobber.visible:
		return
	var base_height := -1.22
	if _angling and _cast_time < CAST_LANDS:
		var flown := clampf(inverse_lerp(CAST_LEAVES, CAST_LANDS, _cast_time), 0.0, 1.0)
		bobber.position = _rod_tip().lerp(bobber_rest, flown) + Vector3.UP * sin(flown * PI) * CAST_ARC
		_rebuild_line()
		return
	bobber.position = bobber_rest
	if _state == &"bite":
		bobber.position.y = base_height - 0.12 + sin(_elapsed * 18.0) * 0.13
	else:
		bobber.position.y = base_height + sin(_elapsed * 2.2) * 0.025
	_rebuild_line()


func _choose_weighted_catch() -> Dictionary:
	var total_weight := 0.0
	for catch_data in catch_table:
		total_weight += _progression_weight(catch_data)
	if total_weight <= 0.0:
		return DEFAULT_CATCH_TABLE[0]
	var roll := _rng.randf_range(0.0, total_weight)
	for catch_data in catch_table:
		roll -= _progression_weight(catch_data)
		if roll <= 0.0:
			return catch_data
	return catch_table.back()


func _progression_weight(catch_data: Dictionary) -> float:
	if not _is_catch_available(catch_data):
		return 0.0
	var base_weight := maxf(float(catch_data.get("weight", 1.0)), 0.0)
	var item_id := String(catch_data.get("id", ""))
	var rarity := String(ItemDatabase.get_item(item_id).get("rarity", "common"))
	var mods := get_cast_modifiers()
	if rarity == "rare" or rarity == "legendary":
		return base_weight * (1.0 + GameState.campaign_state.get_livelihood_bonus(&"fishing") + float(mods.rare_bonus))
	if rarity == "uncommon":
		return base_weight * (1.0 + float(mods.rare_bonus) * 0.5)
	return base_weight


func _is_catch_available(catch_data: Dictionary) -> bool:
	var time_gate := StringName(catch_data.get("time_gate", &"any"))
	if time_gate == &"deep_night" and not _is_night():
		return false
	if time_gate == &"day" and _is_night():
		return false
	var weather_gate := StringName(catch_data.get("weather_gate", &"any"))
	if weather_gate == &"storm_only":
		var world := _find_world()
		var weather := world.get_node_or_null("Weather") as Weather if is_instance_valid(world) else null
		if not is_instance_valid(weather) or weather.current_weather != Weather.WeatherType.STORM:
			return false
	return true


func _build_fish_ripple() -> void:
	if not fish_ripple or fish_ripple.get_child_count() > 0:
		return
	for index in 3:
		var ring := MeshInstance3D.new()
		ring.name = "FoamRing_%d" % index
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72 + index * 0.42
		torus.outer_radius = torus.inner_radius + 0.055
		torus.rings = 32
		torus.ring_segments = 6
		ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.58, 0.88, 0.96, 0.3 - index * 0.045)
		material.emission_enabled = true
		material.emission = Color(0.12, 0.38, 0.48)
		material.emission_energy_multiplier = 0.24
		ring.material_override = material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.set_meta("phase", float(index) * 0.8)
		ring.set_meta("ring_index", index)
		fish_ripple.add_child(ring)


func _animate_fish_ripple() -> void:
	if not fish_ripple:
		return
	for ring in fish_ripple.get_children():
		var phase: float = ring.get_meta("phase", 0.0)
		var ring_index: int = ring.get_meta("ring_index", 0)
		var pulse := 1.0 + sin(_elapsed * 1.7 + phase) * 0.09
		var width := pulse * (1.0 + ring_index * 0.035)
		var depth := pulse * (0.72 + ring_index * 0.055)
		ring.scale = Vector3(width, 1.0, depth)
		ring.position = Vector3(cos(_elapsed * 0.55 + phase) * 0.12, sin(_elapsed * 1.2 + phase) * 0.012, sin(_elapsed * 0.55 + phase) * 0.08)


func _rod_tip() -> Vector3:
	return to_local(_motion().held_tool.tip()) if _angling else Vector3(0.1, 1.9, 0.0)


func _rebuild_line() -> void:
	if not fishing_line:
		return
	var line_mesh := fishing_line.mesh as ImmediateMesh
	if line_mesh == null:
		line_mesh = ImmediateMesh.new()
		fishing_line.mesh = line_mesh
	line_mesh.clear_surfaces()
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	line_mesh.surface_add_vertex(_rod_tip())
	line_mesh.surface_add_vertex(bobber.position if bobber else Vector3(7.0, -1.22, 0.0))
	line_mesh.surface_end()


func _show_catch_preview() -> void:
	if not catch_preview:
		return
	for child in catch_preview.get_children():
		child.queue_free()
	var catch_scene: PackedScene = CATCH_SCENES.get(last_catch_id)
	if catch_scene == null:
		return
	var model := catch_scene.instantiate() as Node3D
	model.scale = Vector3.ONE * 0.16
	model.rotation.z = PI * 0.5
	catch_preview.add_child(model)
	var animation_player := _find_animation_player(model)
	if animation_player and not animation_player.get_animation_list().is_empty():
		var animation_name := animation_player.get_animation_list()[0]
		animation_player.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(animation_name)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null
