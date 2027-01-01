extends Node3D
## Persistent objectives live in QuestManager. Story flags remember choices and
## which individual nets were cut. The boat, lights and crowds are rebuilt.

const Scenery := preload("res://src/world/CoastalScenery.gd")
const Cave := preload("res://src/world/SeaCave.gd")
var caves := {}
const Rescue := preload("res://src/world/LeewardRescue.gd")
const Ground := preload("res://src/world/LandEncounterGround.gd")
const RIB := &"under_the_third_rib"
const LIGHT := &"a_light_at_leeward_grave"
const REEF := &"the_quiet_nursery"
const QUESTS := {
	Cave.KEEL: preload("res://src/quests/data/the_widows_keel.tres"),
	Cave.BELL: preload("res://src/quests/data/the_bell_below.tres"),
	RIB: preload("res://src/quests/data/under_the_third_rib.tres"),
	LIGHT: preload("res://src/quests/data/a_light_at_leeward_grave.tres"),
	REEF: preload("res://src/quests/data/the_quiet_nursery.tres"),
}
const QUAYS := &"port_royal/quays"
const LANDING := &"tortuga/harbour"
const CUT := &"nursery_nets_cut"
const RESULT := &"quays_receipts"
const NETTER := &"nursery_netters_fate"

var world: WorldGame
var manager: QuestManager
var dialogue_open := false
var dialogue_mode: StringName
var panel: DialoguePanel
var chest: Node3D
var rescue: Rescue
var nets: Array[Node3D] = []
var netter: Node3D
var marker: Node3D
var jocelyn: StoryNPC
var collector: StoryNPC
var sailor: StoryNPC
var witness: StoryNPC
var pilot: Node3D
var _rng := RandomNumberGenerator.new()
var _check_in := 0.0
var _owner := &""
var _guard: LandEncounterCast
var _patrol_in := 0.0
var _previous_mouse: int


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	manager = world.get_node("QuestManager")
	for quest in QUESTS.values():
		manager.register_quest(quest)
	_rng.seed = 73841
	panel = DialoguePanel.new()
	add_child(panel)
	panel.choice_selected.connect(_choose)
	panel.continued.connect(_close)
	var sites := world.minor_site_director as MinorSiteDirector
	for id in Cave.SITES:
		var cave := Cave.new()
		sites.sites[Cave.SITES[id]].add_child(cave)
		cave.build(id)
		caves[id] = cave
	var glass := sites.get_site_position(&"glass_sandbar")
	chest = Scenery.wreck(self, Vector3(glass.x + 32.0, -3.6, glass.z))
	chest.visible = not _done(RIB) and _stage(RIB) in [&"", &"recover_case"]
	if not _done(LIGHT) and _stage(LIGHT) != &"hear_sailors":
		rescue = Rescue.new()
		add_child(rescue)
		var grave := sites.get_site_position(&"leeward_grave")
		rescue.setup(Vector3(grave.x + 16, 0.14, grave.z))
		rescue.rescued.connect(_save_sailor)
	var isle := world.islands["cannibal_cay"] as Island
	var nursery := isle.global_position + Vector3.RIGHT * (IslandLayout.shore_radius(isle.definition.island_size) + 30.0)
	nursery.y = 0
	for i in 3:
		var net := Scenery.net(self, nursery + Vector3(i * 7, -2.8 - i * 0.55, 22 + (i - 1) * 11), i)
		nets.append(net)
		if _cut(i):
			_clear_net(i)
	netter = Scenery.raft(self, "Netter", nursery + Vector3(10, 0.14, 42), "Smuggler_Runner")
	netter.visible = not _done(REEF) and _stage(REEF) != &"report_nursery"
	marker = Scenery.plank(self, Vector3.ZERO, Vector3(0.22, 2.7, 0.22), Scenery.BLUE, true)
	marker.hide()
	# Delay ground queries until the world has set up its collision map.
	call_deferred("_restore")


func _restore() -> void:
	sync_leads()
	_update_town()
	if _stage(LIGHT) == &"hear_sailors" or _done(LIGHT):
		_meet_sailors()
	if _done(RIB):
		_show_outcome()


func _stage(id: StringName) -> StringName:
	return GameState.campaign_state.get_quest_stage(id)


func _done(id: StringName) -> bool:
	return GameState.campaign_state.is_quest_complete(id)


func _flag(key: StringName) -> bool:
	return bool(GameState.story_state.get_flag(key, false))


func _accept(id: StringName) -> void:
	if manager.accept_quest(QUESTS[id]):
		Events.toast_requested.emit(QUESTS[id].title.to_upper(), manager.get_current_objective(id).description)


func sync_leads() -> void:
	for id in caves:
		if _flag(Cave.LEADS[id]) and _flag(&"opening_complete"):
			_accept(id)
	if _flag(&"bottle_reef_chart_lead") or _flag(&"encounter_bottle_chart"):
		_accept(RIB)
	if _flag(&"encounter_survivor_saved"):
		_accept(LIGHT)


func _advance(id: StringName, target: StringName, kind := "interact") -> bool:
	return manager.progress_objective(String(id), kind, String(target))


func _craft() -> Node3D:
	if world.dinghy_director.aboard_dinghy:
		return world.dinghy_director.dinghy_body
	return world.harbor_craft_director.aboard


func _process(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player) or not _flag(&"opening_complete"):
		return
	var here := world.player.global_position
	if _stage(RIB) == &"surface_case" and here.y >= -0.65:
		if _advance(RIB, &"surface_case"):
			_update_town()
			var course := chart_course(here, jocelyn.global_position) if is_instance_valid(jocelyn) else "M chart  •  turquoise ring"
			Events.toast_requested.emit("DOUBLE TOLLS  •  JOCELYN AT KING'S QUAYS", course)
	if is_instance_valid(rescue) and (rescue.remaining > 0 or here.distance_to(rescue.start) < 80):
		if _stage(LIGHT) == &"" and here.distance_to(rescue.start) < 36:
			_accept(LIGHT)
		if _stage(LIGHT) == &"tow_sailor":
			rescue.tick(delta, _craft())
	if netter.visible and here.distance_to(netter.global_position) < 100:
		netter.global_position.y = 0.14 + Ocean.surface_at(netter, netter.global_position)
	if is_instance_valid(pilot) and here.distance_to(pilot.global_position) < 100:
		pilot.global_position.y = 0.14 + Ocean.surface_at(pilot, pilot.global_position)
	if _stage(REEF) == &"" and not _done(REEF) and here.distance_to(nets[0].global_position) < 32:
		_accept(REEF)
	_check_in -= delta
	if _check_in <= 0:
		_check_in = 0.5
		_update_town()
		if _stage(LIGHT) == &"hear_sailors" and not is_instance_valid(sailor):
			_meet_sailors()
		_mark_net()
	_tick_patrol(delta)


func _cut(index: int) -> bool:
	return (int(GameState.story_state.get_flag(CUT, 0)) & (1 << index)) != 0


func _clear_net(index: int) -> void:
	var net := nets[index]
	net.hide()
	Scenery.school(self, net.global_position, index)


func _nearest_net() -> int:
	var best := -1
	var distance := INF
	for i in nets.size():
		if _cut(i):
			continue
		var next := nets[i].global_position.distance_squared_to(world.player.global_position)
		if next < distance:
			distance = next
			best = i
	return best


func _mark_net() -> void:
	marker.hide()
	if _stage(REEF) != &"cut_nets":
		return
	var i := _nearest_net()
	if i < 0 or world.player.global_position.distance_to(nets[i].global_position) > 85:
		return
	for mate in world.crew_duty_system.get_recruited_ids():
		if not world.crew_duty_system.is_injured(mate):
			marker.position = nets[i].position
			marker.position.y = 1.6
			marker.show()
			return


func _save_sailor() -> void:
	if not _advance(LIGHT, &"tow_sailor"):
		return
	rescue.hide()
	rescue.queue_free()
	rescue = null
	_meet_sailors()
	Events.toast_requested.emit("EDDA IS CLEAR", "Meet her at Wreckers' Landing in Tortuga.")
	Events.checkpoint_requested.emit("Leeward rescue")


func _street(id: StringName) -> Vector3:
	for street in world.turf_director.streets:
		if street.id == id:
			return street.at
	var island := world.islands[String(id).get_slice("/", 0)] as Island
	return island.get_settlement_center_world() + TurfCatalog.DISTRICTS[id].at


func _street_spot(id: StringName, near: float, far: float) -> Vector3:
	var island := world.islands[String(id).get_slice("/", 0)] as Island
	var at := _street(id)
	var spot := Ground.find_point(world, island, at, near, far, _rng, false)
	return spot if spot != Ground.NOWHERE else Grounding.ground_world(island, at + Vector3.RIGHT * near)


func _resident(id: StringName, title: String, body: String, near := 4.0) -> StoryNPC:
	return StoryCharacterFactory.spawn(world, title, body, _street_spot(id, near, near + 3), "")


func _meet_sailors() -> void:
	sailor = _resident(LANDING, "Edda", "Smuggler_Fixer")
	if is_instance_valid(witness):
		witness.global_position = sailor.global_position + Vector3.RIGHT * 1.8
		world.placement_pass.settle_person(witness)
	elif _flag(&"encounter_survivor_saved"):
		witness = StoryCharacterFactory.spawn(world, "Finn", "Character_Pirate_Seaman_01", sailor.global_position + Vector3.RIGHT * 1.8, "")


## When the crew does not hold the quays, meet the courier on the pier side of customs.
## A clear line to the district center can still put her behind a market stall.
func _courier_spot(ours: bool, returning := false) -> Vector3:
	if ours:
		return _street_spot(QUAYS, 2.5, 4.0 if returning else 5.5)
	var post := world.get_node_or_null("PortRoyalCustomsPost") as Node3D
	if post:
		var island := world.islands["port_royal"] as Island
		var beach := Ground.standing_point(island, post.to_global(Vector3(2.8, 0, -1.3)), 0.6)
		if beach != Ground.NOWHERE:
			return beach
	return _street_spot(QUAYS, 7.0, 10.0)


func _update_town() -> void:
	if _stage(RIB) != &"return_receipts" and not _done(RIB):
		return
	var holder := TurfLedger.holder(QUAYS)
	var ours := holder == TurfLedger.PLAYER
	if not is_instance_valid(jocelyn):
		jocelyn = StoryCharacterFactory.spawn(world, "QuaysJocelyn", "Character_Female_Wench_01", _courier_spot(ours), "")
		if GameState.story_state.get_flag(RESULT, "") != "posted" and not is_instance_valid(collector):
			collector = _resident(QUAYS, "TollCollector", "Character_Gentleman_01")
	elif holder != _owner and not dialogue_open:
		jocelyn.global_position = _courier_spot(ours, true)
		world.placement_pass.settle_person(jocelyn)
	else:
		return
	_owner = holder
	if ours and not _done(RIB):
		Events.toast_requested.emit("QUAYS LOOKOUT", "I've brought Jocelyn to our colors. She has the workers with her.")


func _show_outcome() -> void:
	if GameState.story_state.get_flag(RESULT, "") == "posted":
		if is_instance_valid(collector):
			collector.queue_free()
		_guard = LandEncounterCast.new(world, _rng)
		_guard.spawn_gang(&"navy", 2, world.islands["port_royal"], _street(QUAYS))
		return
	var glass: Vector3 = world.minor_site_director.get_site_position(&"glass_sandbar")
	pilot = Scenery.raft(self, "Pilot", glass + Vector3(0, 0.1, 11), "Islander_Storykeeper")


func _tick_patrol(delta: float) -> void:
	if _guard == null or world.player.global_position.distance_to(jocelyn.global_position) > 90:
		return
	_patrol_in -= delta
	if _patrol_in > 0:
		return
	_patrol_in = 7
	for guard in _guard.living():
		var to := _street_spot(QUAYS, 3.0, 10.0)
		if Ground.path_clear(world.islands["port_royal"], guard.global_position, to):
			guard.walk_to(to, 1.15, world.islands["port_royal"])


func _near(node: Node3D, reach: float) -> bool:
	return is_instance_valid(node) and world.player.global_position.distance_to(node.global_position) <= reach


func _prompt(action: StringName, text: String, node: Node3D, height := 2.95) -> Dictionary:
	return {"action": action, "priority": 97, "text": "E  " + text, "position": node.global_position + Vector3.UP * height}


func interaction() -> Dictionary:
	if world.player_aboard or dialogue_open or not _flag(&"opening_complete") or _craft() != null:
		return {}
	var diver := world.player.is_swimming and world.player.global_position.y < -1.5
	for id in caves:
		if _done(id):
			continue
		var cave: Cave = caves[id]
		if _near(cave.plate, 3.0) and not diver and not String(_stage(id)).ends_with("_wreck"):
			var prompt := _prompt(&"plate", "READ THE BRASS PLATE", cave.plate, 2.5)
			prompt.id = id
			return prompt
		if diver and _near(cave.cache, 2.1) and String(_stage(id)).ends_with("_wreck"):
			var prompt := _prompt(&"cache", "SALVAGE KEEL CLAMPS" if id == Cave.KEEL else "RAISE THE BELL", cave.cache, 0.85)
			prompt.id = id
			return prompt
	if diver and chest.visible and _near(chest, 2.8):
		return _prompt(&"case", "FREE THE BRASS CASE", chest, 0.65)
	if diver and not _done(REEF):
		for i in nets.size():
			if not _cut(i) and _near(nets[i], 1.9):
				var prompt := _prompt(&"net", "CUT NET", nets[i], 0.7)
				prompt.index = i
				return prompt
	if _near(jocelyn, 3.0):
		if _stage(RIB) == &"return_receipts":
			return _prompt(&"receipts", "SHOW JOCELYN THE LIST", jocelyn)
		if is_instance_valid(pilot):
			return _prompt(&"passage", "PILOT TO GLASS SANDBAR", jocelyn)
		return _prompt(&"posted", "ASK ABOUT THE TOLLS", jocelyn)
	if _near(pilot, 3.8) and not diver:
		return _prompt(&"return", "PILOT TO KING'S QUAYS", pilot)
	if is_instance_valid(sailor) and (_near(sailor, 3.0) or _near(witness, 3.0)):
		return _prompt(&"sailors", "TALK TO EDDA", sailor)
	if _stage(REEF) == &"face_poacher" and _near(netter, 3.7) and not diver:
		return _prompt(&"netter", "CONFRONT THE NETTER", netter)
	var ilo := world.faction_quest_director.ilo as StoryNPC
	if _near(ilo, 2.6):
		if _stage(REEF) == &"report_nursery":
			return _prompt(&"report", "TELL ILO ABOUT THE NETS", ilo)
		# Keep Ilo's first trial and the crate delivery available.
		if not world.faction_quest_director._can_offer_kin() and _stage(&"the_smugglers_toll") != &"resolve_crate":
			if _done(REEF):
				return _prompt(&"report", "TALK TO ILO", ilo)
			if _stage(REEF) == &"":
				if _done(&"kin_beneath_the_waves") and not _done(&"nursery_reef_nets"):
					return _prompt(&"offer", "TALK TO ILO", ilo)
				return _prompt(&"offer", "ASK ILO ABOUT THE FLOATS", ilo)
	return {}


func try_interact(after_story := false) -> bool:
	if dialogue_open:
		return true
	var prompt := interaction()
	if prompt.is_empty() or DialoguePanel.is_any_open(get_tree()):
		return false
	# A new diving offer or repeat conversation must not monopolize Ilo.
	# Deliveries stay available immediately, even if another offer is open.
	var optional: bool = prompt.action == &"offer" or (prompt.action == &"report" and _done(REEF))
	if optional != after_story:
		return false
	match prompt.action:
		&"plate":
			var id: StringName = prompt.id
			_accept(id)
			if _advance(id, _stage(id)):
				var inscription := "My last keel will outlast me. Dive under green lights for the clamps." if id == Cave.KEEL else "No bell tolled for the lost crew. Dive beneath amber lights to bring it home."
				Events.toast_requested.emit(QUESTS[id].title, inscription)
				Events.checkpoint_requested.emit("Read the wreck plate")
		&"cache":
			var id: StringName = prompt.id
			if _advance(id, _stage(id)):
				caves[id].cache.hide()
				var part := "Keel clamps" if id == Cave.KEEL else "Bronze bell"
				Events.toast_requested.emit(part.to_upper(), "+%dG • Take it to the workbench at your Skull Cove haven." % QUESTS[id].reward_gold)
				Events.checkpoint_requested.emit(part)
		&"case":
			_accept(RIB)
			if _advance(RIB, &"recover_case"):
				chest.hide()
				Events.toast_requested.emit("BRASS CASE", "Swim up to read the list.")
		&"net":
			_accept(REEF)
			var i: int = prompt.index
			var bits := int(GameState.story_state.get_flag(CUT, 0))
			GameState.story_state.set_flag(CUT, bits | (1 << i))
			if not _advance(REEF, &"cut_nets"):
				GameState.story_state.set_flag(CUT, bits)
				return false
			_clear_net(i)
			_mark_net()
			var count := GameState.campaign_state.get_quest_objective_progress(REEF, 0)
			Events.toast_requested.emit("NETS CUT  %d / 3" % count, "Surface by the raft." if count == 3 else "Fish are moving back in. Take a breath.")
		&"receipts":
			var opening := "Your lookout got me past the collector." if _owner == TurfLedger.PLAYER else "Keep your voice down. The collector's here."
			_show(&"receipts", "JOCELYN MARSH", opening + " Two tolls for one crossing. Post the names and we'll drive him off, but the Navy will patrol the quays. Give the receipts back quietly and our pilot will take you through the shallows.", ["Post the list", "Return it quietly"])
		&"posted":
			_show(&"news", "JOCELYN MARSH", "The workers pinned up the list. The collector fled before sundown. Now the Navy counts every boat that leaves.")
		&"passage", &"return":
			var outbound: bool = prompt.action == &"passage"
			_show(prompt.action, "THE PILOT", "The families sent me. I can take you to %s. Your ship stays here. You can ride back for free." % ("Glass Sandbar" if outbound else "King's Quays"), ["Take passage", "Stay here"])
		&"sailors":
			var tale := "I cut the line myself. A second longer and the hull would have dragged us both under. Take my share."
			if is_instance_valid(witness):
				tale = "Finn says I cut him loose. Ask him who kept that lamp burning after he took the dinghy. He remembers you hauling him in. I remember the green lights."
			if _done(LIGHT):
				tale = "The lamp's in the window now. Come back any time, captain."
			else:
				_advance(LIGHT, &"hear_sailors")
			if not _done(REEF) and _stage(REEF) == &"":
				tale += " If you're heading east of Tidewatch, look for three orange corks. Ilo needs a diver."
			_show(&"news", "EDDA  •  WRECKERS' LANDING", tale)
		&"offer":
			_show(&"offer", "MATRIARCH ILO", "Three orange corks beyond the east beach. The small fish can't get through the mesh. Cut the knots below each cork, then find the netter's raft. Bring a hand to mark the next float if you can.", ["I'll go", "Another day"])
		&"netter":
			_show(&"netter", "THE NETTER", "Those nets cost me a season. Leave me the boat and I'll tell you who paid for them.", ["Let him go", "Seize the gear"])
		&"report":
			var line := "You listened. The Ring's factor paid for the nets. Now we know which boats to watch." if GameState.story_state.get_flag(NETTER, "") == "spared" else "We have his gear. Whoever paid for it is still out there."
			if not _done(REEF):
				_advance(REEF, &"report_nursery")
			_show(&"news", "MATRIARCH ILO", line + " Look below the corks. The silver shoals have come home.")
	return true


func _show(mode: StringName, title: String, body: String, choices: Array[String] = []) -> void:
	dialogue_mode = mode
	dialogue_open = true
	_previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show_message(title, body, "1 / 2 choose   •   Esc leave" if choices else "Enter to continue", choices)


func _close() -> void:
	if not dialogue_open:
		return
	dialogue_open = false
	dialogue_mode = &""
	panel.close_panel()
	Input.mouse_mode = _previous_mouse as Input.MouseMode


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_ESCAPE: _close()
		KEY_ENTER, KEY_SPACE:
			if dialogue_mode == &"news":
				_close()
		KEY_1, KEY_2: _choose(event.keycode - KEY_1)
		_: return
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if not dialogue_open or index not in [0, 1]:
		return
	var mode := dialogue_mode
	_close()
	match mode:
		&"receipts":
			if _stage(RIB) != &"return_receipts":
				return
			GameState.story_state.set_flag(RESULT, "posted" if index == 0 else "quiet")
			if _advance(RIB, &"return_receipts", "choice"):
				_show_outcome()
				Events.toast_requested.emit("KING'S QUAYS", "The collector fled. A Navy patrol takes his place." if index == 0 else "Ask Jocelyn for passage to Glass Sandbar.")
		&"passage", &"return":
			if index != 0 or not is_instance_valid(pilot) or not is_instance_valid(jocelyn):
				return
			var target := pilot.global_position + Vector3.RIGHT * 2 if mode == &"passage" else jocelyn.global_position + Vector3.RIGHT * 1.4
			world.player.global_position = target
			world.player.velocity = Vector3.ZERO
		&"offer":
			if index == 0:
				_accept(REEF)
		&"netter":
			if _stage(REEF) != &"face_poacher":
				return
			GameState.story_state.set_flag(NETTER, "spared" if index == 0 else "seized")
			if _advance(REEF, &"face_poacher", "choice"):
				netter.hide()
				Events.toast_requested.emit("BACK TO ILO", "The Ring's factor paid him. Tell Ilo." if index == 0 else "The gear is safe. Return to Ilo.")


func targets() -> Dictionary:
	var result := {}
	for id in caves:
		if _stage(id) != &"" and not _done(id):
			var cave: Cave = caves[id]
			result[id] = cave.cache.global_position if String(_stage(id)).ends_with("_wreck") else cave.plate.global_position
	match _stage(RIB):
		&"recover_case": result[RIB] = chest.global_position
		&"surface_case":
			var surface := world.player.global_position
			surface.y = 0.0
			result[RIB] = surface
		&"return_receipts":
			if is_instance_valid(jocelyn):
				result[RIB] = jocelyn.global_position
	if _stage(LIGHT) == &"tow_sailor" and is_instance_valid(rescue):
		result[LIGHT] = rescue.target()
	elif _stage(LIGHT) == &"hear_sailors" and is_instance_valid(sailor):
		result[LIGHT] = sailor.global_position
	match _stage(REEF):
		&"cut_nets":
			var index := _nearest_net()
			if index >= 0:
				result[REEF] = nets[index].global_position
		&"face_poacher": result[REEF] = netter.global_position
		&"report_nursery":
			if is_instance_valid(world.faction_quest_director.ilo):
				result[REEF] = world.faction_quest_director.ilo.global_position
	return result


## Show local instructions without replacing a main quest on the far side of
## the map. The chart and journal always include every accepted trip.
## A chart lead need not replace an active mission on the compass.
static func chart_course(origin: Vector3, destination: Vector3) -> String:
	var delta := destination - origin
	var bearing := posmod(roundi(rad_to_deg(atan2(delta.x, -delta.z))), 360)
	return "%.0f m @ %03d°  •  M chart  •  turquoise ring" % [Vector2(delta.x, delta.z).length(), bearing]


func guidance() -> Dictionary:
	var points := targets()
	var best := &""
	var distance := 85.0
	for id: StringName in points:
		var gap := world.player.global_position.distance_to(points[id])
		if gap < distance:
			best = id
			distance = gap
	if best == &"":
		return {}
	var objective := manager.get_current_objective(best)
	if not objective:
		return {}
	var status := objective.description
	match _stage(best):
		&"cut_nets":
			status = "%d/3 cleared  •  C dive below orange corks  •  E cut" % GameState.campaign_state.get_quest_objective_progress(REEF, 0)
			if marker.visible:
				status += "  •  Crew marked the next cork in blue"
		&"recover_case": status = "Follow the blue sleeve  •  C dive  •  E take case"
		&"surface_case": status = "Hold Space to surface and read the list"
		&"tow_sailor":
			if rescue.remaining > 0:
				status = "Tow east through the gap until the raft clears green  •  %ds" % ceili(rescue.remaining)
			elif not rescue.rearm:
				status = "Back away from the lantern, then circle back"
			else:
				status = "Row to the lantern from the west  •  Dinghy or harbor launch"
	return {"objective": "%s  •  %d m" % [QUESTS[best].title, roundi(distance)], "status": status, "tier": &"side", "position": points[best]}
