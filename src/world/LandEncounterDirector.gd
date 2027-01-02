class_name LandEncounterDirector
extends Node
## Runs street encounters ashore, one at a time: decides when, stages the people,
## holds the conversation and follows it into a fight, a chase or an errand.

enum Phase { IDLE, APPROACH, WAIT, RUN, TALK, FIGHT, ERRAND, TURN_BACK }

const Catalog := preload("res://src/world/LandEncounterCatalog.gd")
const Outcome := preload("res://src/world/LandEncounterOutcome.gd")
const Ground := preload("res://src/world/LandEncounterGround.gd")
const DialoguePanelScript := preload("res://src/ui/DialoguePanel.gd")

const FIRST_COOLDOWN := 45.0
const COOLDOWN := Vector2(95.0, 150.0)
const UNSPOKEN_COOLDOWN := 40.0
const NOBODY_ABOUT_RETRY := 18.0
const NO_ROOM_RETRY := 3.0
const TICK := 0.25

const MEN_NEAR := 18.0
const MEN_FAR := 32.0
const STRANGER_NEAR := 10.0
const STRANGER_FAR := 16.0
const THIEF_NEAR := 12.0
const THIEF_FAR := 18.0
const ERRAND_LEGS := 3
const ERRAND_NEAR := 20.0
const ERRAND_FAR := 32.0
const ERRAND_MIN := 25.0

const HAIL_RANGE := 12.0
const STRANGER_HAIL_RANGE := 16.0
const TALK_RANGE := 4.0
const LEAVE_RANGE := 7.0
const CATCH_RANGE := 2.2
const LOST_RANGE := 70.0
const BREAK_RANGE := 40.0
const TURN_BACK_RANGE := 25.0
const BLOW_RANGE := 25.0

const APPROACH_SECONDS := 45.0
const WAIT_SECONDS := 120.0
const RUN_SECONDS := 45.0
const RUN_HEAD_START := 1.5
const ERRAND_SECONDS := 180.0
const TURN_BACK_SECONDS := 20.0
const BREAK_SECONDS := 6.0
const TALK_GRACE := 0.4
const STUMBLE_SECONDS := 1.2
const PARTING := &"land_encounter_parting"
const LINE_SECONDS := 5.0
const YOURS_ODDS := 0.25

const SWALLOWED: Array[StringName] = [&"interact", &"sell_catch", &"shoot", &"melee_attack", &"reload", &"switch_weapon"]

var world: WorldGame
var watch: LandEncounterWatch
var cast: LandEncounterCast
var dialogue_panel: DialoguePanel
var dialogue_open := false
var dialogue_mode: StringName = &""
var phase := Phase.IDLE

var _rng := RandomNumberGenerator.new()
var _id: StringName = &""
var _context: Dictionary = {}
var _choices: Array[Dictionary] = []
var _scene: StringName = &""
var _spot := Vector3.ZERO
var _cooldown := FIRST_COOLDOWN
var _tick := 0.0
var _clock := 0.0
var _talk_age := 0.0
var _away_time := 0.0
var _hailed := false
var _running := false


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	_rng.randomize()
	watch = LandEncounterWatch.new(world, self)
	cast = LandEncounterCast.new(world, _rng)
	cast.struck.connect(_on_struck)
	var layer := CanvasLayer.new()
	layer.name = "LandEncounterDialogueLayer"
	layer.layer = 20
	add_child(layer)
	dialogue_panel = DialoguePanelScript.new() as DialoguePanel
	layer.add_child(dialogue_panel)
	dialogue_panel.choice_selected.connect(_choose)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(func() -> void: _cooldown = FIRST_COOLDOWN)


# --- What the rest of the game asks -------------------------------------------

func is_active() -> bool:
	return phase in [Phase.RUN, Phase.FIGHT, Phase.ERRAND, Phase.TURN_BACK]


func get_active_encounter_id() -> StringName:
	return _id


func get_objective_text() -> String:
	if phase == Phase.TURN_BACK:
		return "LEAVE THEIR STREET"
	return Catalog.ENCOUNTERS[_id].get("objective", "") if is_active() else ""


func get_status_text() -> String:
	match phase:
		Phase.FIGHT:
			return "%d still standing  •  get clear to break it off" % cast.living().size()
		Phase.RUN:
			return "%d seconds before he is gone" % ceili(_clock)
		Phase.ERRAND:
			var minutes := floori(_clock / 60.0)
			return "Ansel Reeve sails in %d:%02d" % [minutes, int(_clock) % 60]
		Phase.TURN_BACK:
			return "Get %d m away within %d seconds" % [int(TURN_BACK_RANGE), ceili(_clock)]
	return ""


func get_guidance_target() -> Vector3:
	match phase:
		Phase.RUN, Phase.FIGHT:
			return cast.nearest_position(world.player.global_position)
		Phase.ERRAND:
			return cast.recipient.global_position if is_instance_valid(cast.recipient) else Vector3.ZERO
	return Vector3.ZERO


## Whoever E would speak to right now, or null.
func get_nearby_person() -> Node3D:
	var person: StoryNPC = null
	if phase == Phase.WAIT:
		person = cast.stranger
	elif phase == Phase.ERRAND:
		person = cast.recipient
	if not is_instance_valid(person) or world.player_aboard \
			or person.global_position.distance_to(world.player.global_position) > TALK_RANGE:
		return null
	return person


func try_interact() -> bool:
	if dialogue_open:
		return true
	if get_nearby_person() == null:
		return false
	_open_talk(&"open" if phase == Phase.WAIT else &"deliver")
	return true


# --- Pacing -------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	watch.tick(delta)
	if dialogue_open:
		_talk_age += delta
		_hold_talk()
	_tick += delta
	if _tick < TICK:
		return
	var step := _tick
	_tick = 0.0
	cast.sweep_leftovers(world.player.global_position)
	match phase:
		Phase.IDLE:
			_tick_idle(step)
		Phase.APPROACH:
			_tick_approach(step)
		Phase.WAIT:
			_tick_wait(step)
		Phase.RUN:
			_tick_run(step)
		Phase.FIGHT:
			_tick_fight(step)
		Phase.ERRAND:
			_tick_errand(step)
		Phase.TURN_BACK:
			_tick_turn_back(step)


func _tick_idle(step: float) -> void:
	if not watch.is_quiet():
		return
	_cooldown -= step
	if _cooldown <= 0.0:
		_cooldown = _roll()


## Tries to start something. Returns how long to wait before trying again.
func _roll() -> float:
	var island := watch.current_island()
	if island == null:
		return NOBODY_ABOUT_RETRY
	var context := watch.context(island)
	var ids := Catalog.eligible(context).filter(func(id: StringName) -> bool: return not _happened_today(id, context.island_id))
	var id := Catalog.pick(ids, _rng, GameState.story_state.get_flag(Catalog.LAST_FLAG, &""))
	if id == &"":
		return NOBODY_ABOUT_RETRY
	return _cooldown if _start(id, island, context) else NO_ROOM_RETRY


func _happened_today(id: StringName, island_id: StringName) -> bool:
	return int(GameState.story_state.get_flag(Catalog.day_flag(id, island_id), -99)) == watch.day_number()


func _start(id: StringName, island: Island, context: Dictionary) -> bool:
	if id == &"back_alley_toll" and GameState.story_state.get_flag(&"tib_owes_you", false):
		return _start_warning(context)
	var entry: Dictionary = Catalog.ENCOUNTERS[id]
	if not _stage(id, entry, island, context):
		return false
	_id = id
	_context = context
	_context["yours"] = _rng.randf() < YOURS_ODDS
	_context["day"] = watch.day_number()
	_hailed = false
	_running = false
	match entry.start:
		&"approach":
			_enter(Phase.APPROACH, APPROACH_SECONDS)
		&"wait":
			_enter(Phase.WAIT, WAIT_SECONDS)
		&"run":
			_enter(Phase.RUN, RUN_SECONDS)
			_away_time = 0.0
			_hail(entry.hail_by)
	return true


## Tib pays what he owes: the toll never happens.
func _start_warning(context: Dictionary) -> bool:
	GameState.story_state.set_flag(&"tib_owes_you", false)
	_mark_day(&"back_alley_toll", context.island_id, watch.day_number())
	_say("Tib Larkin", VoyageDialogue.line(&"land_tib_warning").text)
	_cooldown = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
	return true


func _mark_day(id: StringName, island_id: StringName, day: int) -> void:
	GameState.story_state.set_flag(Catalog.day_flag(id, island_id), day)


func _stage(id: StringName, entry: Dictionary, island: Island, context: Dictionary) -> bool:
	var here := world.player.global_position
	if entry.has("stranger"):
		return _stage_strangers(entry, island, here)
	var thief: bool = entry.start == &"run"
	var at := Ground.find_point(world, island, here, THIEF_NEAR if thief else MEN_NEAR,
			THIEF_FAR if thief else MEN_FAR, _rng)
	if at == Ground.NOWHERE or (thief and not cast.has_way_out(island, at, here)):
		return false
	return cast.spawn_men(id, context, island, at)


func _stage_strangers(entry: Dictionary, island: Island, here: Vector3) -> bool:
	var at := Ground.find_point(world, island, here, STRANGER_NEAR, STRANGER_FAR, _rng)
	if at == Ground.NOWHERE:
		return false
	var meeting := Ground.NOWHERE
	if entry.has("recipient"):
		meeting = _find_meeting_place(island, at)
		if meeting == Ground.NOWHERE:
			return false
	cast.island = island
	cast.stranger = cast.spawn_stranger(entry.stranger, at)
	if entry.has("recipient"):
		cast.recipient = cast.spawn_stranger(entry.recipient, meeting)
	return cast.stranger != null


## Somewhere a few streets off that can be reached on foot.
func _find_meeting_place(island: Island, from: Vector3) -> Vector3:
	var place := from
	for leg in ERRAND_LEGS:
		var next := Ground.find_point(world, island, place, ERRAND_NEAR, ERRAND_FAR, _rng)
		if next != Ground.NOWHERE:
			place = next
	return place if place.distance_to(from) >= ERRAND_MIN else Ground.NOWHERE


func _enter(next: Phase, seconds: float = 0.0) -> void:
	phase = next
	_clock = seconds
	_away_time = 0.0


# --- Phases -------------------------------------------------------------------

func _tick_approach(step: float) -> void:
	var player := world.player
	var distance := cast.nearest_distance(player.global_position)
	if distance > LOST_RANGE:
		_finish(UNSPOKEN_COOLDOWN)
		return
	if not watch.is_quiet():
		_wait_out_the_noise(step)
		return
	_away_time = 0.0
	_clock -= step
	if _clock <= 0.0:
		_finish(UNSPOKEN_COOLDOWN)
		return
	cast.approach(player)
	if distance <= HAIL_RANGE and not _hailed:
		_hail()
	if distance <= TALK_RANGE and not cast.is_mid_swing() and not player.animation_controller.is_sword_hit_pending():
		cast.halt()
		_open_talk(&"open")


## Other trouble has the captain's attention. Stand back, and give up if it goes on.
func _wait_out_the_noise(step: float) -> void:
	cast.halt()
	_away_time += step
	if _away_time > APPROACH_SECONDS:
		_finish(UNSPOKEN_COOLDOWN)


func _tick_wait(step: float) -> void:
	if not is_instance_valid(cast.stranger):
		_finish(UNSPOKEN_COOLDOWN)
		return
	_clock -= step
	var distance := cast.stranger.global_position.distance_to(world.player.global_position)
	if _clock <= 0.0 or distance > LOST_RANGE:
		_finish(UNSPOKEN_COOLDOWN)
	elif distance <= STRANGER_HAIL_RANGE and not _hailed and watch.is_quiet():
		_hail()


func _tick_run(step: float) -> void:
	var player := world.player
	var distance := cast.nearest_distance(player.global_position)
	if not _running:
		_away_time += step
		_running = _away_time >= RUN_HEAD_START or Ground.is_in_view(world, cast.nearest_position(player.global_position))
		return
	if distance <= CATCH_RANGE and not watch.is_ui_open():
		_catch_thief()
		return
	_clock -= step
	if _clock <= 0.0 or distance > LOST_RANGE:
		var ending := "escaped_yours" if _context.yours else "escaped"
		Outcome.apply(Catalog.ENCOUNTERS[_id][ending], _id, _context)
		_finish()
		return
	cast.flee(player)


func _catch_thief() -> void:
	cast.halt()
	_open_talk(&"caught")


func _tick_fight(step: float) -> void:
	if cast.living().is_empty():
		Outcome.apply(Catalog.ENCOUNTERS[_id].get("won", {}), _id, _context, _rng)
		_finish()
		return
	var player := world.player
	var clear := cast.nearest_distance(player.global_position) > BREAK_RANGE or world.player_aboard or not player.is_on_land()
	_away_time = _away_time + step if clear else 0.0
	if _away_time >= BREAK_SECONDS:
		_finish()


func _tick_errand(step: float) -> void:
	_clock -= step
	if _clock <= 0.0 or not is_instance_valid(cast.recipient):
		Outcome.apply(Catalog.ENCOUNTERS[_id].late, _id, _context)
		_finish()


func _tick_turn_back(step: float) -> void:
	if world.player.global_position.distance_to(_spot) > TURN_BACK_RANGE:
		_finish()
		return
	_clock -= step
	if _clock <= 0.0:
		_start_fight(Catalog.fight_cost(_id, _context))


# --- Conversation -------------------------------------------------------------

func _hail(speaker: String = "") -> void:
	_hailed = true
	_say(speaker if speaker else _speaker(), Catalog.hail(_id, _context))


func _say(speaker: String, line: String) -> void:
	if world.town_population and line != "":
		world.town_population.dialogue_ui.show_line(speaker, line, LINE_SECONDS)


func _speaker() -> String:
	var entry: Dictionary = Catalog.ENCOUNTERS[_id]
	if _id == &"colors_check":
		return GarrisonLoadout.display_name_for(_context.holder, LandEncounterCast.TURF_VARIANTS[_context.holder][0])
	if String(_scene).begins_with("deliver"):
		return entry.recipient.speaker
	return entry.speaker


func _open_talk(event: StringName) -> void:
	phase = Phase.TALK
	_spot = world.player.global_position
	_context.merge(_fresh_purse(), true)
	_open_scene(Catalog.enter_scene(_id, event, _context))


## Money and goods can change between the hail and the talk.
func _fresh_purse() -> Dictionary:
	return {"gold": GameState.gold, "has_cloth": GameState.has_item("cloth"), "has_food": GameState.has_item("food")}


func _open_scene(scene: StringName) -> void:
	_scene = scene
	_talk_age = 0.0
	dialogue_open = true
	dialogue_mode = scene
	if world.town_population:
		world.town_population.dialogue_ui.hide()
	_choices = Catalog.visible_choices(_id, scene, _context)
	var labels: Array[String] = []
	for index in _choices.size():
		labels.append("%d. %s" % [index + 1, _choices[index].label])
	dialogue_panel.present(VoyageDialogue.render(Catalog.ENCOUNTERS[_id].scenes[scene].cue, {
		"speaker": _speaker().to_upper(), "body": Catalog.scene_body(_id, scene, _context), "choices": labels,
	}), "[1-%d] Choose  •  [Esc] %s" % [labels.size(), _leave_text(scene)])


func _leave_text(scene: StringName) -> String:
	match Catalog.ENCOUNTERS[_id].scenes[scene].get("leave", &"end"):
		&"fight":
			return "Refuse"
		&"turn_back":
			return "Turn back"
		&"errand":
			return "Not yet"
	return "Walk away"


func _hold_talk() -> void:
	if _id == &"" or watch.is_ui_open():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if world.player.global_position.distance_to(_spot) > LEAVE_RANGE:
		_leave_talk()


func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_open:
		return
	var handled := event is InputEventMouseButton
	for action in SWALLOWED:
		handled = handled or event.is_action(action)
	if not handled and event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
		var index := int(key) - int(KEY_1)
		if key == KEY_ESCAPE:
			_leave_talk()
			handled = true
		elif index >= 0 and index < _choices.size():
			_choose(index)
			handled = true
	if handled:
		get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if not dialogue_open or _talk_age < TALK_GRACE or index >= _choices.size():
		return
	var choice := _choices[index]
	if not Outcome.apply(choice, _id, _context, _rng):
		_context.merge(_fresh_purse(), true)
		_open_scene(_scene)
		return
	GameState.story_state.set_flag(Catalog.CHOICE_FLAG, "%s:%s" % [_id, choice.id])
	_say(_speaker(), choice.get("line", ""))
	_follow(choice.next)


func _leave_talk() -> void:
	if _id == &"":
		_close_dialogue()
		return
	if _talk_age < TALK_GRACE:
		return
	var leave: StringName = Catalog.ENCOUNTERS[_id].scenes[_scene].get("leave", &"end")
	if leave == &"fight":
		_start_fight(Catalog.fight_cost(_id, _context))
	else:
		_follow(leave)


## Where a choice, or walking away, leads.
func _follow(next: StringName) -> void:
	match next:
		&"end":
			_finish()
		&"fight":
			_start_fight({})
		&"turn_back":
			_close_dialogue()
			_enter(Phase.TURN_BACK, TURN_BACK_SECONDS)
		&"errand":
			var left := _clock if String(_scene).begins_with("deliver") else ERRAND_SECONDS
			_close_dialogue()
			_enter(Phase.ERRAND, left)
		&"read":
			_context["letter"] = Catalog.LETTERS[_rng.randi() % Catalog.LETTERS.size()]
			_open_scene(Catalog.enter_scene(_id, &"read", _context))
		_:
			_open_scene(next)


func _close_dialogue() -> void:
	if not dialogue_open:
		return
	dialogue_open = false
	dialogue_mode = &""
	_choices = []
	dialogue_panel.close_panel()
	if is_instance_valid(world.player) and not world.player._is_dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Trouble ------------------------------------------------------------------

func _start_fight(cost: Dictionary) -> void:
	Outcome.apply(cost, _id, _context, _rng)
	_close_dialogue()
	_enter(Phase.FIGHT)
	cast.turn_hostile()


func _on_struck(body: StreetCutlassPirate) -> void:
	if cast.is_leftover(body):
		_on_parted_struck(body.get_meta(PARTING))
		return
	if phase == Phase.IDLE or phase == Phase.FIGHT or (dialogue_open and _talk_age < TALK_GRACE):
		return
	if _id == &"cutpurse_run":
		if phase == Phase.RUN and body.global_position.distance_to(world.player.global_position) > TALK_RANGE:
			body.apply_stun(STUMBLE_SECONDS, world.player)
		elif phase == Phase.RUN:
			_catch_thief()
	elif _is_own_crew(_id, _context):
		_say(_speaker(), VoyageDialogue.line(Catalog.ENCOUNTERS[_id].struck_own).text)
		_finish()
	else:
		_start_fight(Catalog.fight_cost(_id, _context))


## A blow at men who were already walking away brings them all back, at the usual price.
func _on_parted_struck(parting: Dictionary) -> void:
	if _is_own_crew(parting.id, parting.context):
		return
	if parting.id == &"cutpurse_run":
		GameState.story_state.set_flag(&"tib_owes_you", false)
	Outcome.apply(parting.cost, parting.id, parting.context, _rng)
	for man in parting.men:
		if is_instance_valid(man) and not man.is_defeated:
			man.turn_hostile()


func _is_own_crew(id: StringName, context: Dictionary) -> bool:
	return id == &"colors_check" and context.holder == &"player"


func _on_player_damaged(_amount: int, attacker: Node) -> void:
	watch.note_hurt()
	if phase != Phase.TALK:
		return
	var theirs: bool = _id == &"colors_check" and is_instance_valid(attacker) \
			and attacker.get("garrison_owner") == _context.holder \
			and attacker.global_position.distance_to(_spot) <= BLOW_RANGE
	if theirs:
		_start_fight({})
	elif Catalog.ENCOUNTERS[_id].scenes[_scene].get("leave", &"end") == &"errand":
		_follow(&"errand")
	else:
		_finish(UNSPOKEN_COOLDOWN)


func _on_player_died() -> void:
	_close_dialogue()
	cast.drop()
	_reset(FIRST_COOLDOWN)


func _finish(cooldown: float = -1.0) -> void:
	var spoken := cooldown < 0.0
	_close_dialogue()
	_part_ways()
	var id := _id
	_reset(_rng.randf_range(COOLDOWN.x, COOLDOWN.y) if spoken else cooldown)
	var story = GameState.story_state
	story.set_flag(Catalog.LAST_FLAG, id)
	if spoken:
		story.set_flag(Catalog.MET_FLAG, id)
		story.set_flag(Catalog.COUNT_FLAG, int(story.get_flag(Catalog.COUNT_FLAG, 0)) + 1)
		Events.checkpoint_requested.emit("Land encounter")


## Sends everyone off, and notes on the men what a blow would still cost.
func _part_ways() -> void:
	var paid := phase == Phase.FIGHT or _id == &"cutpurse_run"
	var parting := {"id": _id, "context": _context, "men": cast.living(),
			"cost": {} if paid else Catalog.fight_cost(_id, _context)}
	for man in parting.men:
		man.set_meta(PARTING, parting)
	cast.dismiss()


func _reset(cooldown: float) -> void:
	if _id != &"":
		# Not before: a save on the way would use up the day.
		_mark_day(_id, _context.island_id, _context.day)
	phase = Phase.IDLE
	_id = &""
	_scene = &""
	_context = {}
	_cooldown = cooldown


# --- For tests ----------------------------------------------------------------

## Rolls now, as if the pause were over. Returns what started, or &"".
func force_roll_for_tests(seed_value: int) -> StringName:
	_rng.seed = seed_value
	_roll()
	return _id


## Stages `id` around the player whatever the hour or the odds.
func force_encounter_for_tests(id: StringName) -> bool:
	var island := watch.current_island()
	return island != null and _start(id, island, watch.context(island))
