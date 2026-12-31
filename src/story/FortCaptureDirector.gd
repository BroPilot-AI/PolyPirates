class_name FortCaptureDirector
extends Node

## Fortaleza citadel + Skull Cove battery: shore soften, garrison assault,
## commandant fork, flag raise, systemic aftermath, and recapture waves.

const Catalog := preload("res://src/story/FortCaptureCatalog.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")
const CharacterFactory := preload("res://src/story/StoryCharacterFactory.gd")
const GARRISON_SCENE := preload("res://src/enemies/CutlassPirate.tscn")
const FLAG_NAVY := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_British_01.tscn")
const FLAG_PIRATE := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Flag_Pirate_02.tscn")
const MAST_SCENE := preload("res://Assets/models/flags/flag_mast.tscn")
const MAST_HEIGHT := 5.57
const CANNON_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Cannon_01.tscn")
const GarrisonRules := preload("res://src/story/FortGarrisonRules.gd")
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")

const SHORE_RANGE := 95.0
const LAND_RANGE := 28.0
## Arm's reach at the gate. LAND_RANGE is how far away the fort is *noticed*;
## using it as the interaction reach let the fort claim [E] from 28 m, and this
## director sits at rung 3 of the interact ladder (World.gd:1100), so everything
## below it starved. The fort sits 17.2 m from its island origin, so that sphere
## covered the town.
const FORT_OFFER_RANGE := 6.0
const KEG_REACH := 2.2
const COMMANDANT_RANGE := 5.0
const SHORE_FIRE_INTERVAL := 4.5
const DUEL_HP := 165
const DUEL_DAMAGE := 18

var world: WorldGame
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _active_fort: StringName = &""

var fort_roots: Dictionary = {} ## fort_id -> Node3D
var fort_flags: Dictionary = {} ## fort_id -> Node3D
var fort_garrisons: Dictionary = {} ## fort_id -> Array of enemies
var fort_commandants: Dictionary = {} ## fort_id -> Node3D
var fort_cannons: Dictionary = {} ## fort_id -> Array of Node3D
var _offer_declined: Dictionary = {} ## fort_id -> true while a declined offer stays dismissed
var _shore_timers: Dictionary = {} ## fort_id -> float
var _recapture_timers: Dictionary = {} ## fort_id -> float remaining
var _last_garrison_cycle: int = 0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_last_garrison_cycle = world.day_night.completed_cycles if is_instance_valid(world.day_night) else 0
	_build_dialogue()
	for fort_id in Catalog.get_fort_ids():
		_spawn_fort(fort_id)
		_restore_stage(fort_id)
		_shore_timers[fort_id] = SHORE_FIRE_INTERVAL
		var recap_remaining := float(GameState.story_state.get_flag(Catalog.recapture_flag_key(fort_id), 0.0))
		if recap_remaining > 0.0 and Catalog.is_player_held(fort_id):
			_recapture_timers[fort_id] = recap_remaining


func try_interact() -> bool:
	if dialogue_open:
		return true
	for fort_id in Catalog.get_fort_ids():
		if _try_interact_fort(fort_id):
			return true
	return false


func is_active() -> bool:
	return dialogue_open or _any_assault_live()


func get_objective_text() -> String:
	for fort_id in Catalog.get_fort_ids():
		var stage := _get_stage(fort_id)
		var name := String(Catalog.get_fort(fort_id).get("display_name", fort_id))
		match stage:
			&"sea_soften":
				return "%s — SOFTEN SHORE GUNS" % name.to_upper()
			&"land_assault":
				return "%s — CLEAR THE GARRISON" % name.to_upper()
			&"commandant":
				return "%s — CONFRONT THE COMMANDANT" % name.to_upper()
			&"duel":
				return "%s — BEAT THE COMMANDANT" % name.to_upper()
			&"choose_banner":
				return "%s — RAISE YOUR FLAG" % name.to_upper()
	return ""


func get_held_fort_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for fort_id in Catalog.get_fort_ids():
		if Catalog.is_player_held(fort_id):
			result.append(fort_id)
	return result


func get_fort_world_position(fort_id: StringName) -> Vector3:
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if is_instance_valid(root):
		return root.global_position
	return Vector3.ZERO


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	if is_instance_valid(world.day_night) and world.day_night.completed_cycles > _last_garrison_cycle:
		while _last_garrison_cycle < world.day_night.completed_cycles:
			_last_garrison_cycle += 1
			charge_garrison_wages()
	for fort_id in Catalog.get_fort_ids():
		_tick_shore_fire(fort_id, delta)
		_tick_garrison(fort_id)
		_tick_recapture(fort_id, delta)
		_update_prompts(fort_id)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
		return
	match dialogue_mode:
		&"offer_assault":
			if key in [KEY_ENTER, KEY_SPACE]:
				_begin_assault(_active_fort)
				get_viewport().set_input_as_handled()
		&"commandant":
			if key == KEY_1:
				_accept_surrender(_active_fort)
				get_viewport().set_input_as_handled()
			elif key == KEY_2:
				_close()
				_spawn_duellist(_active_fort, DUEL_HP)
				get_viewport().set_input_as_handled()
		&"choose_banner":
			if key == KEY_1:
				_raise_flag(_active_fort, &"pirates")
				get_viewport().set_input_as_handled()
			elif key == KEY_2:
				_raise_flag(_active_fort, &"navy")
				get_viewport().set_input_as_handled()
			elif key == KEY_3:
				_raise_flag(_active_fort, &"player")
				get_viewport().set_input_as_handled()
		&"message":
			if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
				_close()
				get_viewport().set_input_as_handled()
		&"fort_garrison_staff":
			if key == KEY_1:
				staff_fort(_active_fort, 1)
				_open_garrison_management(_active_fort)
				get_viewport().set_input_as_handled()
			elif key == KEY_2:
				staff_fort(_active_fort, -1)
				_open_garrison_management(_active_fort)
				get_viewport().set_input_as_handled()


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "FortCaptureDialogue"
	world.add_child(dialogue_panel)


func _spawn_fort(fort_id: StringName) -> void:
	var def := Catalog.get_fort(fort_id)
	var island_id := StringName(def.get("island_id", &""))
	var island = world.islands.get(String(island_id)) as Island
	if island == null:
		return
	var root := Node3D.new()
	root.name = "Fort_%s" % String(fort_id)
	world.add_child(root)
	var offset: Vector3 = def.get("offset", Vector3.ZERO) as Vector3
	root.global_position = Grounding.ground_island_offset(island, offset, 0.0)
	fort_roots[fort_id] = root

	# Powder keg breach alternative (Initiative 9).
	var KegScript := load("res://src/combat/PowderKeg.gd")
	if KegScript and not bool(GameState.story_state.get_flag(StringName("fort_keg_breach_%s" % String(fort_id)), false)):
		var keg = KegScript.new()
		keg.name = "FortPowderKeg"
		keg.fort_id = fort_id
		root.add_child(keg)
		keg.global_position = Grounding.ground_island_offset(island, offset + Vector3(4.0, 0.0, 2.0), 0.0)
		if keg.has_signal("detonated"):
			keg.detonated.connect(func(_k): _on_keg_breach(fort_id))

	# Shore cannons facing seaward.
	var cannons: Array = []
	for i in 2:
		var gun: Node3D = null
		if CANNON_SCENE:
			gun = CANNON_SCENE.instantiate() as Node3D
		if gun == null:
			var mesh := MeshInstance3D.new()
			mesh.mesh = preload("res://Assets/PolygonPirates/Models/extracted/SM_Prop_Cannon_02.res")
			mesh.material_override = preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Material_01_A_mat.tres")
			gun = mesh
		gun.name = "ShoreCannon%d" % i
		root.add_child(gun)
		gun.global_position = Grounding.ground_island_offset(island, offset + Vector3(-3.0 + float(i) * 6.0, 0.0, 8.0), 0.0)
		cannons.append(gun)
	fort_cannons[fort_id] = cannons

	# Flag staff.
	var staff := MAST_SCENE.instantiate() as Node3D
	var flag_offset := def.get("flag_offset", Vector3(0.0, 6.0, 0.0)) as Vector3
	staff.position = Vector3(flag_offset.x, 0.0, flag_offset.z)
	staff.scale = Vector3.ONE * ((flag_offset.y + 1.0) / MAST_HEIGHT)
	root.add_child(staff)
	_apply_flag_mesh(fort_id, Catalog.resolve_owner_from_state(fort_id))

	# Commandant marker (interactive when stage allows).
	var cmd_name := String(def.get("commandant", "Commandant"))
	var cmd_char := String(def.get("commandant_character", "Character_English_Captain_01"))
	var commandant: Node3D = CharacterFactory.spawn(
		world,
		"Commandant_%s" % String(fort_id),
		cmd_char,
		Grounding.ground_island_offset(island, offset + Vector3(2.0, 0.0, -2.0), 0.0),
		"%s\n[E] CONFRONT" % cmd_name.to_upper(),
	)
	if is_instance_valid(commandant):
		commandant.visible = false
		fort_commandants[fort_id] = commandant

	var prompt := Label3D.new()
	prompt.name = "FortPrompt"
	prompt.add_to_group(&"far_label")
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 18
	prompt.outline_size = 6
	prompt.no_depth_test = true
	prompt.position = Vector3(0.0, 4.5, 0.0)
	prompt.visible = false
	root.add_child(prompt)
	root.set_meta("prompt", prompt)


func _apply_flag_mesh(fort_id: StringName, owner: StringName) -> void:
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if not is_instance_valid(root):
		return
	var existing: Node = fort_flags.get(fort_id)
	if is_instance_valid(existing):
		existing.queue_free()
	var flag: Node3D = null
	# French never borrows British colors; procedural pennant matches war banners.
	if owner == &"french":
		flag = GarrisonLoadout.make_french_banner()
	elif owner in [&"pirates", &"player"]:
		flag = FLAG_PIRATE.instantiate() as Node3D
	elif owner == &"navy":
		flag = FLAG_NAVY.instantiate() as Node3D
	else:
		flag = FLAG_NAVY.instantiate() as Node3D
	if flag == null:
		flag = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.6, 1.0)
		(flag as MeshInstance3D).mesh = plane
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Catalog.owner_color(owner)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		(flag as MeshInstance3D).material_override = mat
	flag.name = "FortFlag"
	root.add_child(flag)
	var def := Catalog.get_fort(fort_id)
	flag.position = def.get("flag_offset", Vector3(0.0, 6.0, 0.0)) as Vector3
	fort_flags[fort_id] = flag


func _restore_stage(fort_id: StringName) -> void:
	var stage := _get_stage(fort_id)
	# Saves from before 1.2 do not know their guards: those assaults start afresh.
	var hit_points: Array = GameState.story_state.get_flag(Catalog.guards_flag_key(fort_id), [])
	var held := Catalog.is_player_held(fort_id)
	if held:
		_apply_flag_mesh(fort_id, StringName(String(GameState.story_state.get_flag(StringName("fort_banner_%s" % String(fort_id)), "player"))))
	else:
		_apply_flag_mesh(fort_id, Catalog.resolve_owner_from_state(fort_id))
	if stage == &"land_assault" and not hit_points.is_empty():
		_spawn_garrison(fort_id, hit_points)
	elif held:
		_set_stage(fort_id, &"held")
	elif stage == &"duel" and not hit_points.is_empty():
		_spawn_duellist(fort_id, int(hit_points[0]))
	elif stage == &"commandant":
		(fort_commandants[fort_id] as Node3D).visible = true
	elif stage in [&"land_assault", &"duel", &"sea_soften"]:
		_set_stage(fort_id, &"idle")


## The keg within the captain's reach, while blowing it still opens the fort.
func _keg_in_reach(fort_id: StringName) -> PowderKeg:
	if Catalog.is_player_held(fort_id) or not _get_stage(fort_id) in [&"idle", &"sea_soften", &"land_assault"]:
		return null
	var keg := (fort_roots[fort_id] as Node3D).get_node_or_null("FortPowderKeg") as PowderKeg
	if keg == null or not keg.armed or world.player.global_position.distance_to(keg.global_position) > KEG_REACH:
		return null
	return keg


func _try_interact_fort(fort_id: StringName) -> bool:
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if not is_instance_valid(root) or not is_instance_valid(world.player):
		return false
	var stage := _get_stage(fort_id)
	var dist := world.player.global_position.distance_to(root.global_position)
	var keg := _keg_in_reach(fort_id)
	if keg != null:
		return keg.try_detonate(world.player)
	if stage == &"idle" and dist <= FORT_OFFER_RANGE and not Catalog.is_player_held(fort_id) \
			and not bool(_offer_declined.get(fort_id, false)):
		_active_fort = fort_id
		_offer_assault(fort_id)
		return true
	if stage == &"commandant":
		var cmd: Node3D = fort_commandants.get(fort_id) as Node3D
		if is_instance_valid(cmd) and world.player.global_position.distance_to(cmd.global_position) <= COMMANDANT_RANGE:
			_active_fort = fort_id
			_open_commandant(fort_id)
			return true
	if stage == &"choose_banner" and dist <= FORT_OFFER_RANGE:
		_active_fort = fort_id
		_open_banner_choice(fort_id)
		return true
	if stage == &"held" and dist <= FORT_OFFER_RANGE:
		_active_fort = fort_id
		_open_garrison_management(fort_id)
		return true
	return false


func get_garrison_staff(fort_id: StringName) -> int:
	return clampi(int(GameState.story_state.get_flag(StringName("fort_garrison_staff_%s" % String(fort_id)), 0)), 0, GarrisonRules.MAX_STAFF)


func staff_fort(fort_id: StringName, delta: int) -> bool:
	if not Catalog.is_player_held(fort_id) or delta == 0:
		return false
	var current := get_garrison_staff(fort_id)
	var next := clampi(current + delta, 0, GarrisonRules.MAX_STAFF)
	if next == current:
		return false
	if next > current:
		var hire_cost := (next - current) * 25
		if GameState.gold < hire_cost:
			Events.toast_requested.emit("GARRISON", "Need %dG to sign another guard." % hire_cost)
			return false
		GameState.gold -= hire_cost
		Events.gold_changed.emit(-hire_cost)
	_set_staff(fort_id, next)
	return true


func _set_staff(fort_id: StringName, count: int) -> void:
	# Preserve the fraction left. Hiring and dismissing a guard must never reset the clock.
	var previous := get_garrison_staff(fort_id)
	if previous != count and _recapture_timers.has(fort_id):
		var remaining := float(_recapture_timers[fort_id])
		remaining *= GarrisonRules.recapture_delay_multiplier(count) / GarrisonRules.recapture_delay_multiplier(previous)
		_recapture_timers[fort_id] = remaining
		GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), remaining)
	GameState.story_state.set_flag(StringName("fort_garrison_staff_%s" % String(fort_id)), count)
	GameState.story_state.set_flag(StringName("fort_garrison_staffed_%s" % String(fort_id)), count > 0)


func _garrison_debt() -> int:
	return maxi(0, int(GameState.story_state.get_flag(&"fort_garrison_arrears", 0)))


func charge_garrison_wages() -> int:
	var wages := 0
	var staffed: Array[StringName] = []
	for fort_id in Catalog.get_fort_ids():
		var staff := get_garrison_staff(fort_id)
		if staff > 0 and Catalog.is_player_held(fort_id):
			wages += GarrisonRules.daily_wage(staff)
			staffed.append(fort_id)
	# A missed payroll is still owed after the last guard deserts.
	var due := _garrison_debt() + wages
	if due == 0:
		return 0
	var paid := GameState.gold >= due
	if paid:
		GameState.gold -= due
		GameState.story_state.set_flag(&"fort_garrison_arrears", 0)
		Events.gold_changed.emit(-due)
		Events.toast_requested.emit("FORT PAYROLL", "%dG paid to the island garrisons." % due)
	elif wages > 0:
		GameState.story_state.set_flag(&"fort_garrison_arrears", due)
		for fort_id in staffed:
			_set_staff(fort_id, get_garrison_staff(fort_id) - 1)
		Events.toast_requested.emit("GARRISON ARREARS", "Unpaid guards desert the walls. %dG owed." % due)
	if dialogue_open and dialogue_mode == &"fort_garrison_staff":
		# Preserve the buttons and the current controller selection.
		dialogue_panel.body.text = _garrison_text(_active_fort)
	return due if paid else 0


func _garrison_text(fort_id: StringName) -> String:
	var staff := get_garrison_staff(fort_id)
	var wage := GarrisonRules.daily_wage(staff)
	var text := "%d/%d guards hold these walls. Payroll: %dG a day." % [staff, GarrisonRules.MAX_STAFF, wage]
	if _garrison_debt() > 0:
		text += " Unpaid across all forts: %dG." % _garrison_debt()
	return text + " Staffed forts delay and absorb recapture waves."


func _open_garrison_management(fort_id: StringName) -> void:
	dialogue_mode = &"fort_garrison_staff"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(
		"FORT GARRISON",
		_garrison_text(fort_id),
		"Signing a new guard costs 25G. [Esc] closes.",
		["1  HIRE ONE GUARD", "2  RELEASE ONE GUARD"],
	)


func _offer_assault(fort_id: StringName) -> void:
	var def := Catalog.get_fort(fort_id)
	var owner := Catalog.resolve_owner_from_state(fort_id)
	dialogue_mode = &"offer_assault"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_active_fort = fort_id
	dialogue_panel.show_message(
		String(def.get("display_name", "FORT")).to_upper(),
		"The %s still flies over %s. Its guns fire on your ship. Cut through the garrison, then face %s." % [
			String(owner),
			String(def.get("display_name", "this fort")),
			String(def.get("commandant", "the commandant")),
		],
		"[Enter] Begin the assault  •  [Esc] Leave",
	)


func _on_keg_breach(fort_id: StringName) -> void:
	# Detonating a keg softens garrison / advances assault without full siege.
	if _get_stage(fort_id) in [&"idle", &"sea_soften"]:
		_spawn_garrison(fort_id)
		_set_stage(fort_id, &"land_assault")
	# Damage remaining garrison heavily
	for unit in fort_garrisons.get(fort_id, []):
		if is_instance_valid(unit) and unit.has_method("take_damage"):
			unit.take_damage(60, self)
	Events.toast_requested.emit("BREACH", "Powder keg opens the courtyard!")


func _begin_assault(fort_id: StringName) -> void:
	_set_stage(fort_id, &"sea_soften")
	GameState.story_state.set_flag(&"fort_assault_active", String(fort_id))
	_spawn_garrison(fort_id)
	var cmd: Node3D = fort_commandants.get(fort_id) as Node3D
	if is_instance_valid(cmd):
		cmd.visible = false
	_close()
	var defenders := GarrisonLoadout.display_name_for(Catalog.resolve_owner_from_state(fort_id))
	Events.toast_requested.emit(
		"FORT ASSAULT",
		"Shore guns will answer. Cut through the %s garrison, then the commandant." % defenders
	)


## hit_points: what a save says each guard had left, 0 for a beaten one. Empty for a fresh garrison.
func _spawn_garrison(fort_id: StringName, hit_points: Array = []) -> void:
	_clear_garrison(fort_id)
	var def := Catalog.get_fort(fort_id)
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if not is_instance_valid(root):
		return
	var count := int(def.get("garrison_count", 3))
	# Forts are held by whoever flies the flag, so the guards must match it —
	# a navy citadel defended by cutlass pirates read as a bug. Those who come to
	# take it back from the captain are the old owners.
	var owner := Catalog.resolve_owner_from_state(fort_id)
	if Catalog.is_player_held(fort_id):
		owner = StringName(def.get("default_owner", &"navy"))
	var units: Array = []
	for i in count:
		if i < hit_points.size() and int(hit_points[i]) <= 0:
			units.append(null)
			continue
		var enemy := GARRISON_SCENE.instantiate() as Node
		if enemy == null:
			continue
		if enemy.has_method("apply_loadout"):
			# Seed diversifies pirate boarding kits (cutlass / axe / spear).
			enemy.apply_loadout(owner, i)
		LandEncounterCast.dress_by_owner(enemy, owner, i)
		# Assault always draws steel — crown standing does not make a siege polite.
		if enemy.has_method("force_hostile"):
			enemy.force_hostile()
		world.add_child(enemy)
		if enemy is Node3D:
			(enemy as Node3D).global_position = root.global_position + Vector3(
				float(i % 2) * 3.0 - 1.5,
				0.1,
				float(i / 2) * -2.5 - 1.0,
			)
		if i < hit_points.size():
			enemy.health.set_hp(int(hit_points[i]))
		units.append(enemy)
	fort_garrisons[fort_id] = units
	_set_stage(fort_id, &"land_assault")
	_record_guards(fort_id)


## The commandant himself, blade in hand, where he stood waiting.
func _spawn_duellist(fort_id: StringName, hit_points: int) -> void:
	_clear_garrison(fort_id)
	var commandant := fort_commandants[fort_id] as Node3D
	commandant.visible = false
	var duellist := GARRISON_SCENE.instantiate() as CutlassPirate
	duellist.garrison_owner = Catalog.resolve_owner_from_state(fort_id)
	duellist.equipped_weapon_path = GarrisonLoadout.weapon_scene_for(&"pirates")
	duellist.max_hp = DUEL_HP
	duellist.attack_damage = DUEL_DAMAGE
	CharacterFactory.dress_combat_body(duellist, String(Catalog.get_fort(fort_id).get("commandant_character", "")))
	duellist.force_hostile()
	world.add_child(duellist)
	duellist.add_to_group("bosses")
	duellist.global_position = commandant.global_position + Vector3.UP * 0.1
	duellist.health.set_hp(hit_points)
	fort_garrisons[fort_id] = [duellist]
	_set_stage(fort_id, &"duel")
	_record_guards(fort_id)


## Kept in the save, so that a load neither revives the beaten nor heals the rest.
func _record_guards(fort_id: StringName) -> void:
	GameState.story_state.set_flag(Catalog.guards_flag_key(fort_id), _guard_hit_points(fort_id))


func _guard_hit_points(fort_id: StringName) -> Array:
	return (fort_garrisons.get(fort_id, []) as Array).map(func(unit: Variant) -> int:
		return unit.health.current_hp if is_instance_valid(unit) else 0)


## The dead lie about for a while; they no longer count.
func _count_guards(fort_id: StringName) -> int:
	return _guard_hit_points(fort_id).filter(func(left: int) -> bool: return left > 0).size()


func _tick_garrison(fort_id: StringName) -> void:
	if _get_stage(fort_id) not in [&"land_assault", &"duel"]:
		return
	_record_guards(fort_id)
	if _count_guards(fort_id) > 0:
		return
	if _get_stage(fort_id) == &"duel":
		_win_duel(fort_id)
		return
	# Recapture defense: already player-held, re-secure without commandant.
	if Catalog.is_player_held(fort_id) and bool(GameState.story_state.get_flag(StringName("fort_captured_%s" % String(fort_id)), false)):
		_set_stage(fort_id, &"held")
		Events.toast_requested.emit("WALLS HELD", "The recovery party is broken.")
		return
	_set_stage(fort_id, &"commandant")
	var cmd: Node3D = fort_commandants.get(fort_id) as Node3D
	if is_instance_valid(cmd):
		cmd.visible = true
	Events.toast_requested.emit("GARRISON FALLEN", "The commandant waits under the flag.")


func _tick_shore_fire(fort_id: StringName, delta: float) -> void:
	var stage := _get_stage(fort_id)
	if stage not in [&"sea_soften", &"land_assault", &"idle"] and not stage.is_empty():
		if stage in [&"held", &"commandant", &"duel", &"choose_banner"]:
			return
	if Catalog.is_player_held(fort_id):
		return
	# Hostile shore fire while player ship is in range during assault or always lightly when near hostile fort.
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if not is_instance_valid(root) or not is_instance_valid(world.player_ship):
		return
	if not world.player_aboard:
		return
	var dist := world.player_ship.global_position.distance_to(root.global_position)
	if dist > SHORE_RANGE:
		return
	# Only fire aggressively once assault started or if player is very close under sail.
	if stage == &"idle" and dist > 55.0:
		return
	if stage == &"idle" and dist > 40.0:
		return
	_shore_timers[fort_id] = float(_shore_timers.get(fort_id, SHORE_FIRE_INTERVAL)) - delta
	if float(_shore_timers[fort_id]) > 0.0:
		return
	_shore_timers[fort_id] = SHORE_FIRE_INTERVAL
	var def := Catalog.get_fort(fort_id)
	var dmg := int(def.get("shore_cannon_damage", 12))
	if world.player_ship.has_method("take_damage"):
		world.player_ship.take_damage(dmg, root)
	if stage == &"sea_soften":
		# After first meaningful exchange, push to land assault if garrison already spawned.
		var units: Array = fort_garrisons.get(fort_id, []) as Array
		if units.is_empty():
			_spawn_garrison(fort_id)
		else:
			_set_stage(fort_id, &"land_assault")


func _open_commandant(fort_id: StringName) -> void:
	var def := Catalog.get_fort(fort_id)
	dialogue_mode = &"commandant"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_active_fort = fort_id
	dialogue_panel.show_message(
		String(def.get("commandant", "COMMANDANT")).to_upper(),
		"Steel rings on the courtyard stones. ‘Take the fort if you can hold it. Surrender costs less blood than a duel — for both of us.’",
		"Choose the ending this stronghold remembers.",
		["1  DEMAND SURRENDER", "2  DUEL TO THE YARDARM"],
	)


func _win_duel(fort_id: StringName) -> void:
	GameState.story_state.adjust_morality(-3, "fort_commandant_duel")
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "fort_commandant_duel")
	GameState.gold += 40
	Events.gold_changed.emit(40)
	GameState.story_state.set_flag(StringName("fort_commandant_%s" % String(fort_id)), "duel")
	_set_stage(fort_id, &"choose_banner")
	Events.toast_requested.emit("COMMANDANT BEATEN", "His purse holds 40G. Raise your flag at the gate.")


func _accept_surrender(fort_id: StringName) -> void:
	GameState.story_state.adjust_morality(5, "fort_commandant_surrender")
	Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "fort_commandant_surrender")
	GameState.campaign_state.reduce_navy_heat(5)
	GameState.story_state.set_flag(StringName("fort_commandant_%s" % String(fort_id)), "surrender")
	var cmd: Node3D = fort_commandants.get(fort_id) as Node3D
	if is_instance_valid(cmd):
		cmd.visible = false
	_set_stage(fort_id, &"choose_banner")
	_open_banner_choice(fort_id)


func _open_banner_choice(fort_id: StringName) -> void:
	var def := Catalog.get_fort(fort_id)
	dialogue_mode = &"choose_banner"
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_active_fort = fort_id
	dialogue_panel.show_message(
		"RAISE THE FLAG — %s" % String(def.get("display_name", "")).to_upper(),
		"The courtyard is yours. Which colors climb the staff?",
		"Territory flips traffic, heat, and prices.",
		["1  FREE CAPTAINS (PIRATE)", "2  CROWN COLORS (NAVY LEAN)", "3  YOUR OWN BANNER"],
	)


func _raise_flag(fort_id: StringName, banner: StringName) -> void:
	Catalog.capture_sets_owner(fort_id, banner)
	GameState.story_state.set_flag(Catalog.owner_flag_key(fort_id), "player")
	GameState.story_state.set_flag(StringName("fort_banner_%s" % String(fort_id)), String(banner))
	_set_stage(fort_id, &"held")
	_apply_flag_mesh(fort_id, &"player" if banner == &"player" else banner)
	_apply_capture_aftermath(fort_id)
	var delay := float(Catalog.get_fort(fort_id).get("recapture_delay_sec", 180.0))
	delay *= GarrisonRules.recapture_delay_multiplier(get_garrison_staff(fort_id))
	_recapture_timers[fort_id] = delay
	GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), delay)
	GameState.story_state.set_flag(&"fort_assault_active", "")
	if is_instance_valid(world.sea_traffic) and world.sea_traffic.has_method("refresh_campaign_outcomes"):
		world.sea_traffic.refresh_campaign_outcomes()
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"FORT TAKEN",
		"%s flies new colors. Lanes and ledgers will notice.\n\nHold the fort — the old owners will try the walls again." % String(Catalog.get_fort(fort_id).get("display_name", "The fort")),
		"[Enter] Continue",
	)
	Events.toast_requested.emit("TERRITORY FLIPPED", String(Catalog.get_fort(fort_id).get("display_name", "Fort")))
	Events.checkpoint_requested.emit("Took %s" % String(Catalog.get_fort(fort_id).get("display_name", "a fort")))
	var Heat = load("res://src/sandbox/HeatLedger.gd")
	if Heat:
		Heat.push_score_event(&"fort", "%s flies new colors" % String(Catalog.get_fort(fort_id).get("display_name", "A fort")))


func _apply_capture_aftermath(fort_id: StringName) -> void:
	var delta := Catalog.get_capture_delta(fort_id)
	var morality := int(delta.get("morality", 0))
	if morality != 0:
		GameState.story_state.adjust_morality(morality, "fort_capture_%s" % String(fort_id))
		Events.morality_changed.emit(GameState.story_state.morality, GameState.story_state.get_morality_tier(), "fort_capture")
	for faction_id: StringName in [&"navy", &"pirates", &"merchants", &"smugglers"]:
		var amount := int(delta.get(String(faction_id), 0))
		if amount != 0:
			var value := GameState.campaign_state.modify_reputation(faction_id, amount)
			Events.reputation_changed.emit(String(faction_id), value)
	var heat := int(delta.get("heat", 0))
	if heat > 0:
		GameState.campaign_state.add_navy_heat(heat)
	var captured_flag := StringName("fort_captured_%s" % String(fort_id))
	# Losing a fort and taking it back must not pay again.
	if not bool(GameState.story_state.get_flag(captured_flag, false)):
		CaptainProgress.add_xp(CaptainProgress.FORT_XP)
		var gold := int(delta.get("gold", 0))
		if gold != 0:
			GameState.gold += gold
			Events.gold_changed.emit(gold)
	GameState.story_state.set_flag(captured_flag, true)
	GameState.story_state.set_flag(
		&"forts_held_count",
		get_held_fort_ids().size()
	)


func _tick_recapture(fort_id: StringName, delta: float) -> void:
	if not Catalog.is_player_held(fort_id):
		return
	if not _recapture_timers.has(fort_id):
		return
	var remaining := float(_recapture_timers[fort_id]) - delta
	if remaining > 0.0:
		_recapture_timers[fort_id] = remaining
		GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), remaining)
		return
	_recapture_timers.erase(fort_id)
	GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), 0.0)
	_launch_recapture_wave(fort_id)


func _launch_recapture_wave(fort_id: StringName) -> void:
	# Losing faction mounts a recovery: if player is far, fort flips back after wave "succeeds".
	# If player is present, spawn garrison as defenders they must clear again.
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	var near := false
	if is_instance_valid(root) and is_instance_valid(world.player):
		near = world.player.global_position.distance_to(root.global_position) < 80.0 \
			or (world.player_aboard and is_instance_valid(world.player_ship) \
				and world.player_ship.global_position.distance_to(root.global_position) < 110.0)
	GameState.story_state.set_flag(
		StringName("fort_recapture_waves_%s" % String(fort_id)),
		int(GameState.story_state.get_flag(StringName("fort_recapture_waves_%s" % String(fort_id)), 0)) + 1
	)
	if near:
		Events.toast_requested.emit("RECAPTURE WAVE", "Enemy colors on the horizon — hold the walls!")
		_set_stage(fort_id, &"land_assault")
		GameState.story_state.set_flag(Catalog.owner_flag_key(fort_id), "player") # still held during fight
		_spawn_garrison(fort_id)
		# After this garrison, commandant skip — clearing wave re-secures.
		# Hook: when garrison dies, stay held and schedule next wave.
		var delay := float(Catalog.get_fort(fort_id).get("recapture_delay_sec", 180.0)) * 1.25
		delay *= GarrisonRules.recapture_delay_multiplier(get_garrison_staff(fort_id))
		_recapture_timers[fort_id] = delay
		GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), delay)
		# Override garrison complete for recapture: stay held
		return
	var staff := get_garrison_staff(fort_id)
	if staff > 0:
		var wave_number := int(GameState.story_state.get_flag(StringName("fort_recapture_waves_%s" % String(fort_id)), 1))
		var survivors := GarrisonRules.survivors_after_wave(staff, wave_number)
		_set_staff(fort_id, survivors)
		if survivors > 0:
			var delay := float(Catalog.get_fort(fort_id).get("recapture_delay_sec", 180.0)) * GarrisonRules.recapture_delay_multiplier(survivors)
			_recapture_timers[fort_id] = delay
			GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), delay)
			# Any who still stood at the walls from the wave before are driven off with them.
			_clear_garrison(fort_id)
			_set_stage(fort_id, &"held")
			Events.toast_requested.emit("FORT HOLDS", "%d garrison guards survive the recovery wave." % survivors)
			return
	# Player absent: fort flips back to default owner.
	_flip_back(fort_id)


func _flip_back(fort_id: StringName) -> void:
	var def := Catalog.get_fort(fort_id)
	var default_owner := StringName(def.get("default_owner", &"navy"))
	GameState.story_state.set_flag(Catalog.owner_flag_key(fort_id), String(default_owner))
	GameState.story_state.set_flag(Catalog.recapture_flag_key(fort_id), 0.0)
	_set_stage(fort_id, &"idle")
	_apply_flag_mesh(fort_id, default_owner)
	_clear_garrison(fort_id)
	if is_instance_valid(world.sea_traffic) and world.sea_traffic.has_method("refresh_campaign_outcomes"):
		world.sea_traffic.refresh_campaign_outcomes()
	Events.toast_requested.emit("FORT LOST", "%s has been retaken." % String(def.get("display_name", "The fort")))


func _clear_garrison(fort_id: StringName) -> void:
	var units: Array = fort_garrisons.get(fort_id, []) as Array
	for unit in units:
		if is_instance_valid(unit):
			unit.queue_free()
	fort_garrisons[fort_id] = []


func _update_prompts(fort_id: StringName) -> void:
	var root: Node3D = fort_roots.get(fort_id) as Node3D
	if not is_instance_valid(root):
		return
	if not is_instance_valid(world.player):
		return
	var dist := world.player.global_position.distance_to(root.global_position)
	# Walking off the gate re-arms a declined offer. Done before the prompt-node
	# guard so the latch clears even on forts whose label failed to build.
	if dist > FORT_OFFER_RANGE and _offer_declined.has(fort_id):
		_offer_declined.erase(fort_id)
	var prompt: Label3D = root.get_meta("prompt") as Label3D if root.has_meta("prompt") else null
	if not is_instance_valid(prompt):
		return
	var stage := _get_stage(fort_id)
	var text := ""
	match stage:
		&"idle":
			# Gated on the reach, not LAND_RANGE: promising "[E] ASSAULT" from
			# 28 m when the key does nothing until 6 m is just a lie.
			if not Catalog.is_player_held(fort_id) and dist < FORT_OFFER_RANGE \
					and not bool(_offer_declined.get(fort_id, false)) and _keg_in_reach(fort_id) == null:
				text = "%s\n[E] ASSAULT" % String(Catalog.get_fort(fort_id).get("display_name", "Fort")).to_upper()
		&"land_assault":
			text = "GARRISON %d REMAINING" % _count_guards(fort_id)
		&"duel":
			text = "BEAT THE COMMANDANT"
		&"commandant":
			var cmd: Node3D = fort_commandants.get(fort_id) as Node3D
			var near := is_instance_valid(cmd) and world.player.global_position.distance_to(cmd.global_position) <= COMMANDANT_RANGE
			text = "COMMANDANT\n[E] CONFRONT" if near else "THE COMMANDANT WAITS"
		&"choose_banner":
			text = "[E] RAISE FLAG" if dist <= FORT_OFFER_RANGE else "NO FLAG FLIES HERE"
		&"held":
			if dist < FORT_OFFER_RANGE:
				text = "HELD TERRITORY  •  GARRISON %d/%d\n[E] MANAGE" % [get_garrison_staff(fort_id), GarrisonRules.MAX_STAFF]
	prompt.text = text
	prompt.visible = not text.is_empty() and not dialogue_open
	var keg := (fort_roots[fort_id] as Node3D).get_node_or_null("FortPowderKeg") as PowderKeg
	if keg != null:
		keg.offer(not dialogue_open and _keg_in_reach(fort_id) == keg)


func _get_stage(fort_id: StringName) -> StringName:
	return StringName(GameState.story_state.get_flag(Catalog.stage_flag_key(fort_id), "idle"))


func _set_stage(fort_id: StringName, stage: StringName) -> void:
	GameState.story_state.set_flag(Catalog.stage_flag_key(fort_id), String(stage))


func _any_assault_live() -> bool:
	for fort_id in Catalog.get_fort_ids():
		if _get_stage(fort_id) in [&"sea_soften", &"land_assault", &"commandant", &"duel", &"choose_banner"]:
			return true
	return false


func _close() -> void:
	# Remember a declined assault. Without this the stage stays "idle" and the
	# very next [E] re-offers the same fort — and because this director sits at
	# rung 3 of the interact ladder, that locked the player out of every other
	# interaction in range. _update_prompts re-arms it once they walk off.
	# Guarded on the stage so accepting (which advances the stage first) never
	# registers as a decline.
	if dialogue_mode == &"offer_assault" and _active_fort != &"" and _get_stage(_active_fort) == &"idle":
		_offer_declined[_active_fort] = true
	dialogue_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_mode = &""
	if dialogue_panel:
		dialogue_panel.close_panel()


func _show(title: String, body: String, help: String, choices: Array[String] = []) -> void:
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.show_message(title, body, help, choices)
