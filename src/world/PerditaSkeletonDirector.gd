class_name PerditaSkeletonDirector
extends Node

## Night-gated skeleton ambushes on Isla Perdita + Skeleton Lord vault.
## Daytime stays calm for fishing/treasure. Initiative 9 slice 1.

const COMBAT_SCENE := preload("res://src/enemies/CutlassPirate.tscn")
const BOSS_SCENE := preload("res://src/enemies/SkeletonLord.tscn")
const CHEST_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Skeleton_Chest_01.tscn")
const CANDLE_SCENE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_SkullCandle_01.tscn")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

const NIGHT_COUNT := 4
const VAULT_GOLD := 220

var world: WorldGame
var skeletons: Array = []
var boss: Node
var vault_chest: Node3D
var vault_marker: Node3D
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var _was_night: bool = false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_build_dialogue()
	_spawn_vault()
	_apply_night_state(_is_night())


func get_skeleton_count() -> int:
	var n := 0
	for s in skeletons:
		if is_instance_valid(s):
			n += 1
	if is_instance_valid(boss):
		n += 1
	return n


func is_active() -> bool:
	if dialogue_open:
		return true
	if bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
		return false
	if not _is_night():
		return false
	return _player_on_perdita()


func _player_on_perdita() -> bool:
	if world == null or not is_instance_valid(world.player):
		return false
	var island = world.islands.get("isla_perdita") as Island
	if island == null:
		return false
	var radius := 80.0
	if island.definition:
		radius = island.definition.island_size * 0.7
	return world.player.global_position.distance_to(island.global_position) <= radius


func try_interact() -> bool:
	if dialogue_open:
		return true
	if not is_instance_valid(vault_chest) or not is_instance_valid(world.player):
		return false
	if world.player.global_position.distance_to(vault_chest.global_position) > 4.0:
		return false
	if bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		dialogue_mode = &"message"
		dialogue_panel.show_message("SKELETON VAULT", "The chest is empty bone-dust and silence.", "[Enter] Leave")
		return true
	if not bool(GameState.story_state.get_flag(&"skeleton_lord_defeated", false)):
		dialogue_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		dialogue_mode = &"message"
		dialogue_panel.show_message("SKELETON VAULT", "The Skeleton Lord holds this vault. He walks at night, and it stays shut until he falls.", "[Enter] Leave")
		return true
	_loot_vault()
	return true


func get_objective_text() -> String:
	if bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
		return ""
	if _is_night() and is_instance_valid(boss):
		return "ISLA PERDITA — DEFEAT THE SKELETON LORD"
	if _is_night() and not bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
		return "ISLA PERDITA — SKELETON VAULT AT NIGHT"
	return ""


func _process(_delta: float) -> void:
	var night := _is_night()
	if night != _was_night:
		_apply_night_state(night)
		_was_night = night
	_cull_dead()


func _exit_tree() -> void:
	# The active flag mirrors a live boss node; never let it outlive this scene.
	GameState.story_state.set_flag(&"skeleton_lord_active", false)


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
		dialogue_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		dialogue_mode = &""
		if dialogue_panel:
			dialogue_panel.close_panel()
		get_viewport().set_input_as_handled()


func _apply_night_state(night: bool) -> void:
	if night:
		if skeletons.is_empty() and not bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
			_spawn_night_patrol()
		GameState.story_state.set_flag(&"skeleton_lord_active", is_instance_valid(boss))
	else:
		_despawn_combatants()
		GameState.story_state.set_flag(&"skeleton_lord_active", false)


func _spawn_vault() -> void:
	var island = world.islands.get("isla_perdita") as Island
	if island == null:
		return
	var center: Vector3 = island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
	vault_marker = Node3D.new()
	vault_marker.name = "SkeletonVault"
	world.add_child(vault_marker)
	vault_marker.global_position = Grounding.ground_island_offset(island, Vector3(-14.0, 0.0, -16.0))
	if CHEST_SCENE:
		vault_chest = CHEST_SCENE.instantiate() as Node3D
		if vault_chest:
			vault_marker.add_child(vault_chest)
			vault_chest.position.y = -0.06  # its downhill edge meets the slope
	if CANDLE_SCENE:
		var candle := CANDLE_SCENE.instantiate() as Node3D
		if candle:
			vault_marker.add_child(candle)
			candle.position = Vector3(1.2, 0.2, 0.5)
	var prompt := Label3D.new()
	prompt.name = "VaultPrompt"
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 16
	prompt.outline_size = 5
	prompt.no_depth_test = true
	prompt.text = "SKELETON VAULT\n[E] OPEN"
	prompt.position = Vector3(0, 1.8, 0)
	vault_marker.add_child(prompt)


func _spawn_night_patrol() -> void:
	var island = world.islands.get("isla_perdita") as Island
	if island == null:
		return
	var center: Vector3 = island.get_settlement_center_world() if island.has_method("get_settlement_center_world") else island.global_position
	var offsets: Array[Vector3] = [
		Vector3(8, 0, 6), Vector3(-10, 0, 4), Vector3(4, 0, -12), Vector3(-6, 0, -8),
	]
	for i in mini(NIGHT_COUNT, offsets.size()):
		var body := _spawn_combatant(Grounding.ground_island_offset(island, offsets[i]), 40, 10, false)
		if body:
			skeletons.append(body)
	# Real two-phase BossEnemy scene: phase two gains grave-fire speed, damage,
	# and a telegraphed bone-storm circle while preserving the vault contract.
	# A defeated lord stays down; only the common bones keep rising.
	if is_instance_valid(vault_marker) and not bool(GameState.story_state.get_flag(&"skeleton_lord_defeated", false)):
		boss = _spawn_boss(vault_marker.global_position + Vector3(2.0, 0.0, 1.5), island)
		if is_instance_valid(boss) and boss.has_signal("defeated"):
			boss.defeated.connect(_on_boss_defeated)
		GameState.story_state.set_flag(&"skeleton_lord_active", is_instance_valid(boss))
		Events.toast_requested.emit("NIGHT ON PERDITA", "Bones rise among the graves.")


func _spawn_combatant(pos: Vector3, hp: int, dmg: int, is_boss: bool) -> Node:
	if not COMBAT_SCENE:
		return null
	var body := COMBAT_SCENE.instantiate()
	if body == null:
		return null
	body.name = "SkeletonLord" if is_boss else "PerditaSkeleton"
	if "max_hp" in body:
		body.max_hp = hp
	if "attack_damage" in body:
		body.attack_damage = dmg
	world.add_child(body)
	if body is Node3D:
		(body as Node3D).global_position = pos
		if is_boss:
			(body as Node3D).scale = Vector3.ONE * 1.25
	_try_reskin(body)
	return body


func _spawn_boss(pos: Vector3, island: Island) -> BossEnemy:
	if not BOSS_SCENE:
		return null
	var body := BOSS_SCENE.instantiate() as BossEnemy
	if body == null:
		return null
	world.add_child(body)
	var target := Grounding.ground_world(island, pos, 0.02)
	target.y = maxf(target.y, 1.2)
	body.global_position = target
	body.scale = Vector3.ONE * 1.25
	_try_reskin(body)
	return body


func _try_reskin(body: Node) -> void:
	# Dress the animated body itself; a static Synty prefab here slid unanimated.
	StoryCharacterFactory.dress_combat_body(body, "Character_Skeleton_01")


func _on_boss_defeated(_enemy: Node = null) -> void:
	boss = null
	GameState.story_state.set_flag(&"skeleton_lord_active", false)
	GameState.story_state.set_flag(&"skeleton_lord_defeated", true)
	Events.toast_requested.emit("SKELETON LORD FALLEN", "The vault may open.")


func _loot_vault() -> void:
	if bool(GameState.story_state.get_flag(&"skeleton_vault_looted", false)):
		return
	PolishAudio.play_effect(&"chest", vault_chest.global_position, -4.0)
	GameState.story_state.set_flag(&"skeleton_vault_looted", true)
	GameState.gold += VAULT_GOLD
	Events.gold_changed.emit(VAULT_GOLD)
	GameState.add_item("relic", 1)
	Events.item_collected.emit("relic", 1)
	dialogue_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_mode = &"message"
	dialogue_panel.show_message(
		"SKELETON VAULT",
		"Bone dust and old gold. +%dG, and a relic wrapped in sailcloth." % VAULT_GOLD,
		"[Enter] Leave",
	)


func _despawn_combatants() -> void:
	for s in skeletons:
		if is_instance_valid(s):
			s.queue_free()
	skeletons.clear()
	if is_instance_valid(boss):
		boss.queue_free()
	boss = null


func _cull_dead() -> void:
	var alive: Array = []
	for s in skeletons:
		if is_instance_valid(s):
			alive.append(s)
	skeletons = alive
	if boss != null and not is_instance_valid(boss):
		boss = null
		if not bool(GameState.story_state.get_flag(&"skeleton_lord_defeated", false)):
			GameState.story_state.set_flag(&"skeleton_lord_defeated", true)


func _is_night() -> bool:
	if not is_instance_valid(world) or world.day_night == null:
		return false
	var t: float = world.day_night.time_of_day
	return t >= 0.72 or t < 0.22


func _build_dialogue() -> void:
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	dialogue_panel.name = "SkeletonVaultDialogue"
	world.add_child(dialogue_panel)
