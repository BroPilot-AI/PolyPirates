class_name TownPopulation
extends Node

const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const AMBIENT_DIALOGUE_UI := preload("res://src/ui/AmbientDialogueUI.gd")
const Catalog := preload("res://src/sandbox/StreetTalkCatalog.gd")
const Heat := preload("res://src/sandbox/HeatLedger.gd")
const Ground := preload("res://src/world/LandEncounterGround.gd")

## Generated residents' names per faction, keyed by whether the body is a woman's.
const FACTION_NAMES: Dictionary = {
	&"pirates": {
		true: ["Tamsin Pike", "Mae Rigger", "Iris Quill", "Bess Cutter", "Orla Vane", "Dell Harrow"],
		false: ["Barlow Reed", "Jory Flint", "Cobb Vane", "Davy Moss", "Rook Sayer", "Hob Latch", "Ned Scully", "Perrin Gale", "Gil Marrin", "Abel Stroud", "Fitch Lowe", "Cutter Boyle"],
	},
	&"navy": {
		true: ["Clara Bell", "Rose Mercer", "Alice Byrne", "Jane Ward", "Harriet Cole", "Lucy Fairfax"],
		false: ["Thomas Wren", "Edmund Shaw", "Hugh Talbot", "Samuel Crane", "Arthur Penn", "William Hart", "George Ashby", "Henry Locke", "Francis Dunn", "Oliver Webb"],
	},
	&"merchants": {
		true: ["Bea Hollow", "Mina Cross", "Cora Vale", "Ada North", "Lottie Penrose", "Sela Marsh"],
		false: ["Silas Gant", "Elias Ford", "Jonas Webb", "Peter Locke", "Matthias Reed", "Caleb Dray", "Rufus Tindall", "Simon Kettle", "Josiah Crabbe", "Amos Field"],
	},
}
const ROLE_SCHEDULES: Dictionary = {
	&"dockworker": [&"dock", &"work", &"tavern", &"home"],
	&"sailor": [&"dock", &"market", &"tavern", &"home"],
	&"quartermaster": [&"work", &"market", &"tavern", &"home"],
	&"free_captain": [&"dock", &"tavern", &"market", &"home"],
	&"merchant": [&"market", &"dock", &"home"],
	&"vendor": [&"market", &"tavern", &"home"],
	&"guard": [&"work", &"market", &"work", &"home"],
	&"officer": [&"work", &"dock", &"home"],
	&"civilian": [&"home", &"market", &"tavern"],
}
const ROLE_DIALOGUE: Dictionary = {
	&"dockworker": "Cargo comes in with the tide and leaves with our backs bent.",
	&"sailor": "Watch the clouds beyond the reef. Weather turns quickly here.",
	&"quartermaster": "A stocked hold and a loyal crew win fights before cannon smoke.",
	&"free_captain": "No king owns the horizon, whatever his admirals claim.",
	&"merchant": "Every island wants what another island has. That's where the gold lives.",
	&"vendor": "Fresh fruit, dry powder, clean bandages. Sensible captains buy all three.",
	&"guard": "Keep your steel sheathed and the harbor stays peaceful.",
	&"officer": "The Crown records every favor—and every offense.",
	&"civilian": "People remember what captains do when nobody can stop them.",
}

# Named residents make each port legible as a community. Every entry owns
# three character-specific lines plus a state-aware payoff/breadcrumb.
const AUTHORED_RESIDENTS: Dictionary = {
	&"port_royal": [
		{"name": "Bram Oswick", "character": "Character_Gentleman_01", "role": &"merchant", "lines": ["A ledger tells you what a captain bought. The dock tells you what they feared.", "I insure hulls, not consciences. Both spring leaks with age.", "Mara's foundling has become the harbor's favorite wager."], "state_line": "Your wake reaches Port Royal before your sails do, Captain."},
		{"name": "Dockhand Sallie Vurn", "character": "Character_Female_Wench_01", "role": &"dockworker", "lines": ["I can lift a crate again. That is victory enough for one tide.", "A dock remembers every ship by the scars it leaves in the pilings.", "Finn in Tortuga says fish bite best for captains who can sit still."], "state_line": "Medicine or no, I remember who chose while the rest only watched."},
		{"name": "Gaff Mercer", "character": "Character_Pirate_First_Mate_01", "role": &"sailor", "lines": ["I've swabbed this deck eleven years and still can't tell a nor'easter from a lie.", "Black sails west of Perdita. Too quick for a ghost, too quiet for Navy.", "The expensive ships always sink with the cheapest rope."], "state_line": "Even the gulls know whether your name means shelter or carrion."},
	],
	&"tortuga": [
		{"name": "Retired Privateer Hobb", "character": "Character_Pirate_First_Mate_01", "role": &"free_captain", "lines": ["A pardon is a wanted poster signed on the other side.", "Coldwater lanterns burn where no anchorage is charted.", "I retired when the Navy started missing on purpose."], "state_line": "The room changes its story when a captain of your reputation walks in."},
		{"name": "Quiet Grimsby", "character": "Character_Pirate_Seaman_01", "role": &"sailor", "lines": ["I don't drink. I only wait for sunrise.", "That coin? Old mint. Older debt.", "Some crews get one night forever. Best not ask which one."], "state_line": "If Kade's log found you, meet the cove after sundown."},
		{"name": "Dicehand Miri", "character": "Character_Female_Wench_01", "role": &"vendor", "lines": ["Dice don't lie. Players lie about what the dice meant.", "Pell calls every loss a grudge and every win a debt.", "Ten gold buys a high-card hand at the center table."], "state_line": "With that much Navy heat, even your dice are trying to hide."},
	],
	&"skull_cove": [
		{"name": "Gunner Ossery", "character": "Character_Pirate_First_Mate_01", "role": &"quartermaster", "lines": ["Dry powder has no politics. Wet powder has excuses.", "Vale's lieutenants are arguing over one wreck and two sets of salvage papers.", "Quince sells maps with honest ink and dishonest coastlines."], "state_line": "Free Captains count deeds, not flags; yours have been counted."},
		{"name": "Quince Crooked-Chart", "character": "Character_Gentleman_01", "role": &"merchant", "lines": ["My maps are accurate wherever the world cooperates.", "A sapphire mansion cache needs two older riddles solved first.", "Never trust an island that fits neatly on parchment."], "state_line": "Celeste's marks on your chart make my lies much harder to sell."},
		{"name": "Lieutenant Harker", "character": "Character_Pirate_Seaman_01", "role": &"sailor", "lines": ["Sable claimed the north half of a wreck that points south.", "Vale said settle it. She did not say how politely.", "Salvage law is whatever survives the argument."], "state_line": "A captain trusted here could settle our claim without blood."},
		{"name": "Lieutenant Sable", "character": "Character_Female_Wench_01", "role": &"sailor", "lines": ["Harker's papers name a ship that never existed.", "I found the wreck first; the tide can testify.", "Interrupt us if you brought judgment or better evidence."], "state_line": "Your standing with the Free Captains decides whether I hear counsel or insult."},
	],
	&"fortaleza": [
		{"name": "Corporal Ana Rook", "character": "Character_English_Soldier_01", "role": &"guard", "lines": ["Third drill before breakfast. The cannon still refuses to salute.", "Ashcroft calls patrol routes a net. Sailors know nets tear.", "A prisoner below knows who sold the Navy the Ring's routes."], "state_line": "Your Navy heat decides whether I see a visitor or a target."},
		{"name": "Voss's Aide Mercer", "character": "Character_English_Soldier_01", "role": &"officer", "lines": ["Orders travel down. Blame travels sideways.", "The admiral's patrol boats overlap at dusk—usually.", "A clean uniform hides the same salt as any pirate coat."], "state_line": "The Crown has a very specific file for captains of your standing."},
		{"name": "Prisoner Tom Coates", "character": "Character_Pirate_Seaman_01", "role": &"civilian", "lines": ["I deserted an empty galley, not a battle.", "My children ate the last biscuit before the warrant arrived.", "A bounty board tells the law's version. Mine costs only listening."], "state_line": "Merciful captains ask why a wanted man ran before asking where."},
		{"name": "Drummer Leo Shaw", "character": "Character_English_Soldier_01", "role": &"guard", "lines": ["Left boot, right boot, pretend the walls are listening.", "The fourth gun crew can load faster than the third can count.", "Patrol cutters change watch when the bell misses a beat."], "state_line": "When the Crown hunts you, every drumbeat sounds like footsteps."},
	],
	&"isla_perdita": [
		{"name": "Sister Perpetua", "character": "Character_Governors_Daughter_01", "role": &"civilian", "lines": ["The skeletons spare those who arrive without hunger.", "My reliquary waits deeper in the ruins, where faith becomes heavier.", "Coldwater Cove is not empty. It is merely waiting for night."], "state_line": "Kade's crew knows the difference between a pilgrim and a plunderer."},
		{"name": "Ezra Thorn", "character": "Character_Pirate_First_Mate_01", "role": &"sailor", "lines": ["Marrow's ghost ship throws a very living wake.", "Coldwater shows lanterns where no ship is logged—and no footprints past the tide.", "Every treasure hunter says the next hole is the honest one."], "state_line": "Your solved charts have turned my best rumors into old news."},
	],
	&"mansion_isle": [
		{"name": "Gardener Petrel", "character": "Character_Pirate_Seaman_01", "role": &"civilian", "lines": ["Rich soil and rich men both need turning.", "The west hedge hides more keys than flowers.", "Kane's nephew visits the servants when he wants honest news."], "state_line": "The house has heard whether you return what you find."},
		{"name": "Julian Kane", "character": "Character_Gentleman_01", "role": &"merchant", "lines": ["My uncle collects ships he never sails and maps he never reads.", "A sapphire vanished before the servants were searched. Convenient timing.", "Fortunes are family stories with the ugly verbs removed."], "state_line": "Your morality is discussed at dinner more than the weather."},
		{"name": "Housekeeper Corra Bell", "character": "Character_Female_Wench_01", "role": &"vendor", "lines": ["Silver counts itself. Staff count who touches it.", "The west rooms stay locked when Chief Factor Kane is ashore.", "A polite thief is still easier to clean after than a rich guest."], "state_line": "The household remembers captains who treat servants like witnesses, not furniture."},
	],
	&"cannibal_cay": [
		{"name": "Scout Nali", "character": "Islander_Scout", "role": &"guard", "lines": ["We watch the reef because outsiders only watch the shore.", "A nursery can be killed by one net and a patient liar.", "Ilo measures captains by what they leave untouched."], "state_line": "The Clan greets you according to the standing you earned, not the flag you wear."},
		{"name": "Storykeeper Tem", "character": "Islander_Storykeeper", "role": &"civilian", "lines": ["The sea remembers in circles. People insist on straight lines.", "A stolen shrine-hoard has been absent for seven generations.", "Coldwater's dead cannot rest until the reef receives what was taken."], "state_line": "Your choices have entered the story; the ending is still yours."},
		{"name": "Scout Oro", "character": "Islander_Spearwarden", "role": &"guard", "lines": ["Your wake crossed the nursery boundary. I was counting.", "Nali watches sails; I watch what comes over the side.", "Trust here is built in tides and lost in one net."], "state_line": "At your current Islander standing, my spear is greeting, warning, or promise."},
	],
}

const ROSTERS: Dictionary = {
	&"pirates": [
		{"character": "Townsfolk_Shipwright", "role": &"dockworker"},
		{"character": "Character_Pirate_Seaman_01", "role": &"sailor"},
		{"character": "Character_Pirate_First_Mate_01", "role": &"quartermaster"},
		{"character": "Character_Female_Wench_01", "role": &"merchant"},
	],
	&"navy": [
		{"character": "Character_English_Soldier_01", "role": &"guard"},
		{"character": "Character_Gentleman_01", "role": &"merchant"},
		{"character": "Character_Governors_Daughter_01", "role": &"civilian"},
		{"character": "Character_Pirate_Seaman_01", "role": &"sailor"},
	],
	&"merchants": [
		{"character": "Character_Gentleman_01", "role": &"merchant"},
		{"character": "Character_Female_Wench_01", "role": &"vendor"},
		{"character": "Character_Governors_Daughter_01", "role": &"civilian"},
		{"character": "Character_Pirate_Seaman_01", "role": &"sailor"},
		{"character": "Townsfolk_Shipwright", "role": &"dockworker"},
	],
}

var world: Node3D
var _name_ordinals: Dictionary = {}
var _look_ordinals: Dictionary = {}
var people: Array[Node3D] = []
var _records: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var dialogue_ui: AmbientDialogueUI
var _nearby_person: Node3D
var _bark_timer: float = 3.0
var _street_bark: Label3D
var _street_bark_timer: float = 0.0
var _recoil_timer: float = 0.0

const Solids := preload("res://src/world/VisibleSolids.gd")
const PATH_STEP := 0.2
## Looked at besides: a corner right beside someone lies between two samples.
const FIRST_STEPS := [0.02, 0.05, 0.1]
## A walker can stop and gesture anywhere along the route. Keep swinging
## hands clear of posts and tall hats below the eaves.
const WALK_RADIUS := 0.50
const WALK_HEIGHT := 1.90
## Keep the original clearance for passing through a door without stopping.
const DOOR_RADIUS := 0.43
## Boots step over a low rock, but a long hem beside it would hang into it.
const HEM_RADIUS := 0.45
const HEM_LIFT := 0.08
## The corners of this gown sink through raised shop decks.
const LONG_GOWN := "Character_Governors_Daughter_01"
const PASS_DISTANCE := 0.72
const CROWD_CELL := 2.0
## A leg that gets no nearer for this long is blocked, even if every sidestep fits.
const STALL_SECONDS := 2.0
const PASS_TURNS := [45.0, 90.0, -45.0, -90.0]
var _crowd := {}
## How high a walker steps up onto something.
const WALK_STEP := Grounding.WALK_STEP
## How fast a walker's feet close on the ground below; slower trails it on a slope.
const FEET_FOLLOW := 15.0
const CLEARANCE_SAMPLES: Array[float] = [0.15, 0.9, 1.6]
## Closer than this in XZ, on the same floor, two characters merge into one body.
const CHARACTER_SPACING := 1.0
const SAME_FLOOR := 1.5
const FLEE_SPEED := 3.4
const FLEE_DISTANCE := 8.0
const FLEE_TURNS: Array[float] = [0.0, 60.0, -60.0]
var _spawn_positions_validated: bool = false

## A rejected destination may cost hundreds of rays. Only one resident plans
## at a time, and a long search continues on the next unpaused town update.
signal _continue_route
## Charge one unit per path sample. Destination probes also test a ring
## around the body and check other walkers' reserved spots.
const ROUTE_BUDGET := 96
const EXTRA_PER_WAITER := 10
const MAX_EXTRA_WAITERS := 8
var _route_limit := ROUTE_BUDGET
const DESTINATION_COST := 16
const ESCAPE_COST := 12
var _route_work := 0
var _planning: Node3D
var _route_queue: Array[Dictionary] = []


func setup(owner_world: Node3D) -> void:
	world = owner_world
	_rng.seed = 72641
	dialogue_ui = AMBIENT_DIALOGUE_UI.new() as AmbientDialogueUI
	dialogue_ui.name = "AmbientDialogueUI"
	add_child(dialogue_ui)
	_spawn_port_populations()


func _process(delta: float) -> void:
	if not _spawn_positions_validated:
		_spawn_positions_validated = true
		_validate_after_physics()
		return
	_index_walkers()
	_route_work = 0
	# Spend extra samples only when earlier requests are still queued.
	# Keep a ceiling even when the whole town changes shifts at once.
	_route_limit = ROUTE_BUDGET + mini(_route_queue.size(), MAX_EXTRA_WAITERS) * EXTRA_PER_WAITER
	_continue_route.emit()
	for record in _records:
		var person := record.get("person") as Node3D
		if not is_instance_valid(person) or record.get("waiting_for_route", false):
			continue
		var wait: float = float(record.get("wait", 0.0))
		if wait > 0.0:
			person.set_walking(false)
			if wait > delta:
				record["wait"] = wait - delta
			else:
				record["wait"] = 0.0
				record["waiting_for_route"] = true
				_route_queue.append(record)
			continue
		var target: Vector3 = record.get("target", person.global_position)
		var offset := target - person.global_position
		offset.y = 0.0
		# Reach the actual door before turning or a diagonal cuts the doorpost.
		var arrival := 0.03 if record.get("inside", false) or not record.get("route", []).is_empty() else 0.10
		if offset.length() < arrival:
			var route: Array = record.get("route", [])
			if not route.is_empty():
				var leg: Dictionary = route.pop_front()
				record["target"] = leg["pos"]
				record["inside"] = bool(leg["inside"])
				if leg.has("door"):
					record["interior_door"] = leg.door
				continue
			# The final stride already passed the mesh and crowd checks.
			# A coarse collision box can enclose a clear spot on a porch.
			# Never respawn an arriving resident across town.
			record["wait"] = Catalog.idle_seconds(
				StringName(record.get("destination_type", &"home")),
				_current_hour(),
				_rng,
			)
			record["recoiling"] = false
			record["running"] = false
			person.set_walking(false)
			continue
		var direction := offset.normalized()
		var speed: float = FLEE_SPEED if record.get("running", false) else float(record.get("speed", 1.15))
		var before := person.global_position
		var step := direction * minf(speed * delta, offset.length())
		if target != record.get("leg") or offset.length() < float(record["leg_left"]) - 0.05:
			record.merge({"leg": target, "leg_left": offset.length(), "leg_time": 0.0}, true)
		# One long frame is not a stall.
		record["leg_time"] += minf(delta, 0.1)
		if record["leg_time"] > STALL_SECONDS or not _advance(record, person, step, delta):
			record["leg"] = null
			person.set_walking(false)
			# A keeper may have moved into the way. Try a new destination
			# after a pause, keeping the exit door if already inside.
			record["target"] = before
			record["route"] = []
			record["running"] = false
			record["recoiling"] = false
			record["wait"] = _rng.randf_range(0.5, 1.2)
			continue
		direction = person.global_position - before
		direction.y = 0.0
		direction = direction.normalized()
		person.rotation.y = lerp_angle(person.rotation.y, _yaw_toward(person, direction), minf(delta * 5.0, 1.0))
		person.set_walking(true, speed)
	# Oldest request first, even when the same residents retry frequently.
	while _planning == null and _route_work < _route_limit and not _route_queue.is_empty():
		var pending: Dictionary = _route_queue.pop_front()
		if is_instance_valid(pending.person) and pending.get("waiting_for_route", false):
			_plan_walk(pending, pending.person)
	_recoil_timer -= delta
	if _recoil_timer <= 0.0:
		_recoil_timer = 0.4
		_apply_heat_recoil()
	_try_street_talk(delta)
	_update_interaction_target()


## Keep references so later walkers see the steps already taken this frame.
func _index_walkers() -> void:
	_crowd.clear()
	if not is_instance_valid(world):
		return
	for child in world.get_children():
		# Street masts stream in after placement and are replaced on capture.
		# Index the live post with the walkers so no stale collider remains.
		if child is StoryNPC or child is CutlassPirate or child is CombatPirate or child.has_meta(&"turf_holder"):
			if child.is_visible_in_tree():
				var cell := _cell(child.global_position)
				_crowd.get_or_add(cell, []).append(child)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CROWD_CELL), floori(at.z / CROWD_CELL))


func _can_pass(person: Node3D, at: Vector3) -> bool:
	var cell := _cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for other: Node3D in _crowd.get(cell + Vector2i(x, z), []):
				if other == person or not is_instance_valid(other):
					continue
				var pos := other.global_position
				if absf(pos.y - at.y) >= SAME_FLOOR:
					continue
				var gap := Vector2(at.x - pos.x, at.z - pos.z).length_squared()
				if gap < PASS_DISTANCE * PASS_DISTANCE:
					# Someone else can step into us. Allow a step away.
					var old := person.global_position - pos
					if gap <= old.x * old.x + old.z * old.z:
						return false
	return true


## Short steps cannot skip a post or another walker, even on a slow frame.
func _advance(record: Dictionary, person: Node3D, step: Vector3, delta: float) -> bool:
	var count := maxi(1, ceili(step.length() / PATH_STEP))
	var stride := step / count
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	var solids = placement.solids if placement != null and placement.done else null
	var through_door: bool = record.get("inside", false) or not record.get("route", []).is_empty()
	for i in count:
		var at := person.global_position + stride
		var detour := not _can_pass(person, at)
		if detour:
			var passed := false
			# Both walkers prefer the same turn relative to their own heading.
			# Whoever had to change sides stays there, or he steps to and fro.
			var side: float = record.get("side", 1.0)
			for angle: float in PASS_TURNS:
				at = person.global_position + stride.rotated(Vector3.UP, deg_to_rad(angle * side))
				if _can_pass(person, at) and (solids == null or has_walking_room(solids, at, through_door)):
					passed = true
					record["side"] = side * signf(angle)
					break
			if not passed:
				return i > 0
		else:
			record["side"] = 1.0
		var y := _surface_y(record, at)
		if absf(y - at.y) > WALK_STEP + 0.025:
			return i > 0
		var remaining: Vector3 = record.target - at
		var landing := remaining.x * remaining.x + remaining.z * remaining.z < 0.01
		at.y = y if landing else lerpf(at.y, y, minf(delta * FEET_FOLLOW / count, 1.0))
		if solids != null and (not _may_step(solids, person.global_position, at, through_door)
				or (_wears_long_gown(person) and _drags_hem(solids, record, person.global_position, at))):
			return i > 0
		person.global_position = at
		if detour:
			break
	return true


## Allow a resident placed next to a wall to walk out of the extra margin. The
## body itself must always fit. Both are measured at the new height, or a low
## rock behind stops every step downhill.
func _may_step(solids, from: Vector3, to: Vector3, through_door := false) -> bool:
	if has_walking_room(solids, to, through_door):
		return true
	var here := Vector3(from.x, to.y, from.z)
	if solids.can_stand(to):
		return not has_walking_room(solids, here, through_door)
	# Whoever stands over a low rock may step off it, but never into a wall.
	return not solids.can_stand(here) and solids.blocker_at(to, Solids.PERSON_RADIUS,
			Solids.PERSON_HEIGHT, Solids.STEP_HEIGHT * 2.0, Solids.LAYER | Solids.TRUNK_LAYER) == null


func has_walking_room(solids, at: Vector3, through_door := false) -> bool:
	var radius := DOOR_RADIUS if through_door else WALK_RADIUS
	var height := Solids.PERSON_HEIGHT if through_door else WALK_HEIGHT
	return solids.blocker_at(at, radius, height, Solids.STEP_HEIGHT,
			Solids.LAYER | Solids.TRUNK_LAYER) == null


func has_hem_room(solids, at: Vector3) -> bool:
	return solids.blocker_at(at, HEM_RADIUS, Solids.STEP_HEIGHT, HEM_LIFT, Solids.LAYER) == null


## A long gown goes round low rocks. Whoever already stands by one may leave.
func _drags_hem(solids, record: Dictionary, from: Vector3, to: Vector3) -> bool:
	return not _clears_low_rocks(solids, record, to) and _clears_low_rocks(solids, record, from)


## Measured from the sand on every side of the skirt: a rock she stands on, or one
## just downhill, is no higher than her feet and would not count.
func _clears_low_rocks(solids, record: Dictionary, at: Vector3) -> bool:
	var island := record.get("island") as Island
	if island == null or island.builder == null:
		return has_hem_room(solids, at)
	# One wide look spares the five close ones almost everywhere.
	if solids.blocker_at(at + Vector3.DOWN * Solids.STEP_HEIGHT, HEM_RADIUS * 1.4,
			Solids.STEP_HEIGHT * 3.0, HEM_LIFT, Solids.LAYER) == null:
		return true
	for side: Vector3 in [Vector3.ZERO, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var foot := at + side * HEM_RADIUS * 0.5
		var sand := Grounding.ground_world(island, foot).y
		if foot.y - sand < Solids.STEP_HEIGHT:
			foot.y = sand
		if solids.blocker_at(foot, HEM_RADIUS * 0.9, Solids.STEP_HEIGHT, HEM_LIFT, Solids.LAYER) != null:
			return false
	return true


func _wears_long_gown(person: Node3D) -> bool:
	return is_instance_valid(person) and person.get_meta("character_source", "") == LONG_GOWN


func _surface_y(record: Dictionary, at: Vector3) -> float:
	var island := record.get("island") as Island
	var sand := -INF
	if island != null and island.builder != null:
		sand = Grounding.ground_world(island, at).y
	var deck := _deck_under(at)
	if deck > -INF:
		return maxf(deck + 0.02, sand)
	# A stand across an open gap cannot support a walker on this step.
	return sand if sand > -INF else at.y


## Top of a porch, footing or deck a walker is crossing: the sand alone lies under it.
func _deck_under(at: Vector3) -> float:
	var placement = world.get("placement_pass") if world else null
	if placement == null or not placement.done:
		return -INF
	return placement.solids.floor_under(at + Vector3.UP * WALK_STEP, WALK_STEP * 2.0)


func get_nearby_person() -> Node3D:
	return _nearby_person if is_instance_valid(_nearby_person) else null


func try_interact() -> bool:
	if not is_instance_valid(_nearby_person):
		return false
	dialogue_ui.show_line(get_person_display_name(_nearby_person), get_ambient_dialogue(_nearby_person))
	_nearby_person.play_dialogue_gesture(&"Talk")
	return true


func _spawn_port_populations() -> void:
	var population_targets: Dictionary = {
		&"port_royal": 20,
		&"tortuga": 18,
		&"fortaleza": 14,
		&"mansion_isle": 12,
		&"skull_cove": 10,
		&"cannibal_cay": 9,
		&"isla_perdita": 8,
	}
	for island_value in world.islands.values():
		var island := island_value as Island
		if island == null or island.definition == null:
			continue
		var island_id := StringName(island.definition.island_id)
		var authored: Array = AUTHORED_RESIDENTS.get(island_id, [])
		if authored.is_empty():
			continue
		var count := int(population_targets.get(island_id, 6))
		var faction := StringName(island.definition.faction_owner)
		# Initiative 12: live ownership overrides the authored starting owner.
		var island_key := String(island.definition.island_id)
		if GameState.campaign_state != null and GameState.campaign_state.island_owners.has(island_key):
			faction = GameState.campaign_state.get_island_owner(StringName(island_key))
		if island_id == &"tortuga":
			faction = &"pirates"
		elif faction not in ROSTERS:
			faction = &"merchants"
		var roster: Array = ROSTERS[faction]
		for index in range(count):
			var entry: Dictionary = authored[index] if index < authored.size() else roster[index % roster.size()]
			_spawn_person(island, island_id, faction, entry, index)


static func is_female(character_name: String) -> bool:
	return character_name in StoryCharacterFactory.FEMALE_ANIMATED_CHARACTERS


static func resident_name(faction: StringName, female: bool, ordinal: int) -> String:
	var names: Array = FACTION_NAMES.get(faction, FACTION_NAMES[&"merchants"])[female]
	return names[ordinal % names.size()]


## Counts per island and sex, so neighbours differ and a reload repeats them.
func _next_name(island_id: StringName, faction: StringName, female: bool) -> String:
	var key := "%s/%s" % [island_id, female]
	var ordinal: int = _name_ordinals.get(key, 0)
	_name_ordinals[key] = ordinal + 1
	return resident_name(faction, female, ordinal)


func _next_look(island_id: StringName, character_name: String) -> int:
	var key := "%s/%s" % [island_id, character_name]
	var ordinal: int = _look_ordinals.get(key, 0)
	_look_ordinals[key] = ordinal + 1
	return posmod(hash(key) + 5 * ordinal, StoryCharacterFactory.LOOK_COUNT)


func _spawn_person(island: Island, island_id: StringName, faction: StringName, entry: Dictionary, index: int) -> void:
	var character_name := String(entry.get("character", "Character_Pirate_First_Mate_01"))
	var model := StoryCharacterFactory.build_model_for_character(character_name)
	if model == null:
		return
	var person := STORY_NPC_SCENE.instantiate() as Node3D
	person.name = "%s_%s_%02d" % [String(island_id).to_pascal_case(), character_name.trim_prefix("Character_"), index]
	var old_model := person.get_node_or_null("Model")
	if old_model:
		person.remove_child(old_model)
		old_model.free()
	model.name = "Model"
	person.add_child(model)
	StoryCharacterFactory.apply_body_build(model, hash(String(person.name)))
	if person is StoryNPC:
		(person as StoryNPC).character_source = StringName(character_name)
	var prompt := person.get_node_or_null("Prompt") as Label3D
	if prompt:
		prompt.visible = false
	var home := _choose_spawn_point(island)
	person.position = world.to_local(home)
	person.rotation.y = _rng.randf_range(-PI, PI)
	person.set_meta("island_id", island_id)
	person.set_meta("faction", faction)
	person.set_meta("character_source", character_name)
	var role := StringName(entry.get("role", &"civilian"))
	person.set_meta("role", role)
	var display_name := String(entry.get("name", ""))
	if display_name.is_empty():
		display_name = _next_name(island_id, faction, is_female(character_name))
	person.set_meta("display_name", display_name)
	person.set_meta("ambient_lines", entry.get("lines", []))
	person.set_meta("state_line", String(entry.get("state_line", "")))
	person.set_meta("dialogue_index", 0)
	# Initiative 9: seed-stable variant index + live material tint by island palette.
	var SyntyCat = load("res://src/world/SyntySandboxCatalog.gd")
	if SyntyCat and SyntyCat.has_method("variant_index"):
		var is_named := not String(entry.get("name", "")).is_empty()
		var v_idx: int
		if not is_named:
			v_idx = _next_look(island_id, character_name)
		else:
			v_idx = SyntyCat.variant_index(island_id, role, index)
		person.set_meta("variant_index", v_idx)
		if SyntyCat.has_method("get_variant_descriptor"):
			var descriptor: Dictionary = SyntyCat.get_variant_descriptor(v_idx)
			person.set_meta("color_variant", int(descriptor.color_variant))
			person.set_meta("skin_variant", int(descriptor.skin_variant))
			person.set_meta("variant_descriptor", descriptor)
		var palette: Dictionary = SyntyCat.get_island_palette(island_id)
		person.set_meta("island_palette", palette)
		if not is_named:
			StoryCharacterFactory.wear_look(model, character_name, v_idx)
		else:
			_apply_variant_tint(person, v_idx, palette)
	if prompt:
		prompt.text = "%s\n[E] TALK" % display_name.to_upper()
	world.add_child(person)
	people.append(person)
	var schedule: Array = ROLE_SCHEDULES.get(role, [&"home", &"market"])
	var record := {
		"person": person,
		"island": island,
		"home": home,
		"target": home,
		"wait": _rng.randf_range(0.0, 2.5),
		"speed": _rng.randf_range(0.9, 1.45),
		"schedule": schedule,
		"schedule_step": index % schedule.size(),
		"destination_type": schedule[index % schedule.size()],
	}
	_records.append(record)


## New orders take effect immediately, even in the middle of a search.
func _cancel_walk(record: Dictionary) -> void:
	if not record.erase("waiting_for_route"):
		return
	if _planning == record.person:
		_planning = null
	else:
		_route_queue.erase(record)


func _plan_walk(record: Dictionary, person: Node3D) -> void:
	_planning = person
	# A reaction to danger can supersede a walk while the search is suspended.
	var plan := record.duplicate()
	var target := await _choose_target(plan)
	_planning = null
	if not record.erase("waiting_for_route") or not is_instance_valid(person) or record.target != plan.target:
		return
	for key in ["schedule_step", "destination_type", "home", "route", "inside"]:
		if plan.has(key):
			record[key] = plan[key]
	record["target"] = target
	if record.get("route", []).is_empty() and person.global_position.distance_to(target) < 0.3:
		record["wait"] = _rng.randf_range(0.5, 1.2)


func _choose_target(record: Dictionary) -> Vector3:
	var island := record.get("island") as Island
	var terrain: TerrainGenerator = island.builder.terrain_generator
	var schedule: Array = record.get("schedule", [&"home"])
	var next_step := (int(record.get("schedule_step", 0)) + 1) % maxi(schedule.size(), 1)
	record["schedule_step"] = next_step
	var person := record.get("person") as Node3D
	var role := StringName("")
	var long_gown := false
	if is_instance_valid(person):
		role = StringName(person.get_meta("role", &""))
		long_gown = _wears_long_gown(person)
	var destination_type: StringName
	if role != &"":
		destination_type = Catalog.destination_for_hour(role, _current_hour())
	else:
		destination_type = StringName(schedule[next_step])
	record["destination_type"] = destination_type
	var town_center := island.get_settlement_center_world()
	var island_id := StringName("")
	if island.definition != null:
		island_id = StringName(island.definition.island_id)
	var destination_offset: Vector3 = Catalog.destination_offset(
		island_id,
		destination_type,
		next_step,
	)
	var street_anchor := town_center + island.global_basis * destination_offset
	# Going home ends before a house: none of those doors opens.
	var houses = world.get("interior_director") if is_instance_valid(world) else null
	if destination_type == &"home" and houses != null and houses.has_method("house_front"):
		var front: Vector3 = houses.house_front(island)
		if front != Vector3.ZERO:
			street_anchor = front
	var anchor := street_anchor
	var use_interior := false
	var door := Vector3.ZERO
	var interiors = world.get("interior_director") if is_instance_valid(world) else null
	if interiors and interiors.has_method("pick_interior") and interiors.has_method("has_interiors_on"):
		if not long_gown and interiors.has_interiors_on(island_id):
			var picked: Dictionary = interiors.pick_interior(island, destination_type)
			var stand: Vector3 = picked.get("stand", Vector3.ZERO)
			door = picked.get("door", Vector3.ZERO)
			if stand != Vector3.ZERO and door != Vector3.ZERO:
				anchor = stand
				use_interior = true
	var current_position := person.global_position if is_instance_valid(person) else Vector3.ZERO
	# Residents walk every leg: out through the door they came in by, along the
	# street, in through the next door. Placing them directly was a teleport.
	var legs: Array[Dictionary] = []
	if bool(record.get("inside", false)):
		var old_door: Vector3 = record.get("interior_door", Vector3.ZERO)
		if old_door != Vector3.ZERO:
			if is_instance_valid(person) and not _has_clear_path_to(current_position, old_door, person, true):
				var aside := await _way_round_to(old_door, record, person)
				if not is_instance_valid(person) or not is_instance_valid(island):
					return current_position
				if record.get("waiting_for_route", false) and _planning != person:
					return current_position
				if aside != current_position:
					legs.append({"pos": aside, "inside": true})
			legs.append({"pos": old_door, "inside": true})
			current_position = old_door
	if use_interior and is_instance_valid(person) and not _has_clear_path_to(current_position, door, person, true):
		anchor = street_anchor
		use_interior = false
	# A new fallback starts here, or at the exit for someone indoors.
	record["home"] = current_position
	var jitter := 3.0
	for attempt in range(20):
		if _planning != null and _route_work >= _route_limit:
			await _continue_route
			if _planning != person or not is_instance_valid(person) or not is_instance_valid(island):
				return current_position
		_route_work += DESTINATION_COST
		var candidate := anchor
		if use_interior:
			if attempt > 0:
				# A ring around the stand: its keeper or vendor may be working on it.
				var angle := _rng.randf_range(0.0, TAU)
				candidate += Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.8, 1.3)
			candidate.y = anchor.y
			# A point just outside a stall can be clear but past the edge
			# of its raised boards. Leave room for both feet.
			if not _on_shop_floor(candidate):
				continue
			if _is_interior_stand_clear(candidate, person) and not _is_spot_occupied(candidate, person) \
					and _has_clear_interior_path(anchor, candidate, person) \
					and _has_clear_interior_path(door, candidate, person):
				legs.append({"pos": door, "inside": false})
				legs.append({"pos": candidate, "inside": true, "door": door})
				return _begin_route(record, legs)
			continue
		candidate += Vector3(_rng.randf_range(-jitter, jitter), 0.0, _rng.randf_range(-jitter, jitter))
		var local := candidate - island.global_position
		var height := Grounding.mesh_height(terrain, local.x, local.z)
		if height >= 1.0 and height <= 7.5:
			candidate.y = island.global_position.y + height + 0.02
			if not _is_under_roof(candidate) and _has_clear_space_around(candidate, 0.35, person) \
					and not _is_spot_occupied(candidate, person):
				if not is_instance_valid(person) or _has_clear_path_to(current_position, candidate, person):
					legs.append({"pos": candidate, "inside": false})
					return _begin_route(record, legs)
	# Destination clearance is what stops residents from standing inside walls.
	# When every candidate around the anchor fails, fall back toward home; if the
	# resident is already standing at home, pick a nearby clear point instead so
	# the loop cannot strand the resident forever.
	var fallback: Vector3 = record.get("home") as Vector3
	if is_instance_valid(person):
		for ring in 8:
			if _planning != null and _route_work >= _route_limit:
				await _continue_route
				if _planning != person or not is_instance_valid(person) or not is_instance_valid(island):
					return current_position
			fallback = _find_clear_escape_point(current_position, island, terrain, person, ring, ring + 1)
			if fallback != current_position:
				break
	legs.append({"pos": fallback, "inside": false})
	return _begin_route(record, legs)


## A spot nearby from which the door can be reached, for someone who stepped
## aside and now has a doorpost in the straight line. Where they stand if none.
func _way_round_to(door: Vector3, record: Dictionary, person: Node3D) -> Vector3:
	var at := person.global_position
	for ring: float in [0.3, 0.6, 0.9, 1.2, 1.8]:
		for turn in 16:
			if _planning != null and _route_work >= _route_limit:
				await _continue_route
				if _planning != person or not is_instance_valid(person):
					return at
			var aside := at + Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 16.0) * ring
			aside.y = _surface_y(record, aside)
			if _has_clear_path_to(at, aside, person, true) and _has_clear_path_to(aside, door, person, true):
				return aside
	return at


## Sets the first leg walking and queues the rest; only the last arrival idles.
func _begin_route(record: Dictionary, legs: Array[Dictionary]) -> Vector3:
	record["route"] = legs.slice(1)
	record["inside"] = bool(legs[0]["inside"])
	return legs[0]["pos"]


func _choose_spawn_point(island: Island) -> Vector3:
	var terrain: TerrainGenerator = island.builder.terrain_generator
	var town_center := Vector2(island.definition.island_size * 0.24, 0.0)
	var radius: float = island.definition.island_size * 0.095
	for attempt in range(40):
		var local_x := town_center.x + _rng.randf_range(-radius, radius)
		var local_z := town_center.y + _rng.randf_range(-radius, radius)
		var height := Grounding.mesh_height(terrain, local_x, local_z)
		if height >= 1.1 and height <= 7.0:
			var candidate := island.global_position + Vector3(local_x, height + 0.02, local_z)
			if _is_position_clear_of_geometry(candidate) and not _is_spot_occupied(candidate):
				return candidate
	return island.global_position + Vector3(0.0, Grounding.mesh_height(terrain, 0.0, 0.0) + 0.02, 0.0)


func _on_shop_floor(at: Vector3) -> bool:
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	if placement == null or not placement.done:
		return true
	for direction: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var floor_y := _deck_under(at + direction * 0.31)
		if absf(floor_y - at.y) > 0.08:
			return false
	return true


func _is_interior_stand_clear(position: Vector3, exclude_body: Node3D = null, through_door := false) -> bool:
	if not is_instance_valid(world) or world.get_world_3d() == null:
		return true
	var placement = world.get("placement_pass")
	if placement != null and placement.done:
		return has_walking_room(placement.solids, position, through_door)
	# Before the mesh map is ready, check the same body on the walkable layer.
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = DOOR_RADIUS if through_door else WALK_RADIUS
	body.height = (Solids.PERSON_HEIGHT if through_door else WALK_HEIGHT) - Solids.STEP_HEIGHT
	query.shape = body
	query.collision_mask = 1
	query.transform.origin = position + Vector3.UP * (Solids.STEP_HEIGHT + body.height * 0.5)
	if exclude_body is CollisionObject3D:
		query.exclude = [exclude_body.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Stays inside the room: no wall between the stand and the spot beside it.
func _has_clear_interior_path(from: Vector3, to: Vector3, exclude_body: Node3D = null) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / PATH_STEP))
	for step in range(steps + 1):
		var at := from.lerp(to, float(step) / steps)
		var deck := _deck_under(at)
		if deck > -INF:
			at.y = deck + 0.02
		if not _is_interior_stand_clear(at, exclude_body, true):
			return false
	return true


func _near_spot(position: Vector3, other: Vector3) -> bool:
	return absf(other.y - position.y) < SAME_FLOOR \
		and Vector2(other.x - position.x, other.z - position.z).length_squared() < CHARACTER_SPACING * CHARACTER_SPACING


func _is_spot_occupied(position: Vector3, exclude: Node3D = null) -> bool:
	if not is_instance_valid(world):
		return false
	for child in world.get_children():
		if child == exclude or not (child is StoryNPC or child is CutlassPirate or child is CombatPirate or child.has_meta(&"turf_holder")):
			continue
		if child.is_visible_in_tree() and _near_spot(position, child.global_position):
			return true
	# A doorway is shared, only the last leg claims a standing spot.
	for record in _records:
		if not is_instance_valid(record.person) or record.person == exclude:
			continue
		var route: Array = record.get("route", [])
		var goal: Vector3 = record.target if route.is_empty() else route.back().pos
		if _near_spot(position, goal):
			return true
	return false


func _is_position_clear_of_geometry(position: Vector3, exclude_body: Node3D = null) -> bool:
	if not is_instance_valid(world) or world.get_world_3d() == null:
		return true
	var space := world.get_world_3d().direct_space_state
	if space == null:
		return true
	var exclude: Array[RID] = []
	if exclude_body is CollisionObject3D:
		exclude.append((exclude_body as CollisionObject3D).get_rid())
	for sample_height in CLEARANCE_SAMPLES:
		var params := PhysicsPointQueryParameters3D.new()
		params.position = position + Vector3.UP * sample_height
		params.collision_mask = 1
		params.exclude = exclude
		var hits: Array[Dictionary] = space.intersect_point(params, 8)
		if not hits.is_empty():
			return false
	# Many visible things carry no collision; the placement pass knows their shapes.
	var placement = world.get("placement_pass")
	return placement == null or placement.solids == null or placement.solids.can_stand(position)


func _has_clear_space_around(position: Vector3, radius: float, exclude_body: Node3D = null) -> bool:
	## Verify the center point and a ring around it are clear of geometry so a
	## resident standing there does not clip nearby walls or props.
	if not _is_position_clear_of_geometry(position, exclude_body):
		return false
	for angle_idx in range(4):
		var angle := angle_idx * PI / 2.0
		var probe := position + Vector3(cos(angle), 0.0, sin(angle)) * radius
		if not _is_position_clear_of_geometry(probe, exclude_body):
			return false
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	if placement == null or placement.solids == null:
		return true
	var feet := maxf(position.y, _deck_under(position) + 0.02)
	return has_hem_room(placement.solids, Vector3(position.x, feet, position.z))


func _has_visible_space(at: Vector3) -> bool:
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	return placement != null and placement.done and has_walking_room(placement.solids, at) \
		and has_hem_room(placement.solids, at)


func _is_under_roof(at: Vector3) -> bool:
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	return placement != null and placement.done and placement.solids.is_covered(at + Vector3.UP * WALK_HEIGHT)


func _find_clear_escape_point(origin: Vector3, island: Island, terrain: TerrainGenerator, exclude_body: Node3D = null, first_ring := 0, end_ring := 8) -> Vector3:
	## Find a nearby point that is clear of geometry and not the origin itself.
	## Used as an exhausted-attempts fallback so residents never freeze at home.
	const SAFETY_RADIUS: float = 0.35
	# First out in the open. Someone inside a building's rough collision box or
	# under its floor has no such point near: what can be seen decides for him.
	for index in range(first_ring, end_ring):
		var by_sight := index >= 4
		var radius := float(index % 4 + 1) * 1.5
		for angle_idx in range(8):
			_route_work += ESCAPE_COST
			var angle := angle_idx * TAU / 8.0 + _rng.randf_range(-0.2, 0.2)
			var probe := origin + Vector3(cos(angle), 0.0, sin(angle)) * radius
			var local := probe - island.global_position
			var height := Grounding.mesh_height(terrain, local.x, local.z)
			if height < 1.0 or height > 7.5:
				continue
			probe.y = island.global_position.y + height + 0.02
			if by_sight:
				if not _has_visible_space(probe):
					continue
			elif _is_under_roof(probe) or not _has_clear_space_around(probe, SAFETY_RADIUS, exclude_body):
				continue
			if not _is_spot_occupied(probe, exclude_body) and _has_clear_path_to(origin, probe, exclude_body):
				return probe
	# Try again after idling instead of walking blindly through a wall.
	return origin


func _has_clear_path_to(from: Vector3, to: Vector3, exclude_body: Node3D = null, through_door := false) -> bool:
	## Sample the straight segment from `from` to `to` and reject it if any
	## sample is inside geometry. 40 samples catch thin walls
	## and short segments.
	## Reuses _is_position_clear_of_geometry for consistent clearance rules.
	## Once the visible shapes are known the walker's own rule decides, or a
	## resident picks a line past a corner that he then refuses to walk.
	const SEGMENT_STEPS: int = 40
	var placement = world.get("placement_pass") if is_instance_valid(world) else null
	var solids = placement.solids if placement != null and placement.done else null
	var record := _record_of(exclude_body)
	var long_gown := _wears_long_gown(exclude_body)
	var steps := maxi(SEGMENT_STEPS, ceili(from.distance_to(to) / PATH_STEP))
	var length := from.distance_to(to)
	var shares: Array[float] = [0.0]
	for near: float in FIRST_STEPS:
		if near < length / (steps - 1):
			shares.append(near / length)
	for i in range(1, steps):
		shares.append(float(i) / float(steps - 1))
	var before := from
	for share in shares:
		_route_work += 1
		var sample := from.lerp(to, share)
		if solids == null:
			if not _is_position_clear_of_geometry(sample, exclude_body):
				return false
		elif share > 0.0:
			sample.y = _surface_y(record, Vector3(sample.x, before.y, sample.z))
			if absf(sample.y - before.y) > WALK_STEP + 0.025 or not _may_step(solids, before, sample, through_door) \
					or (long_gown and _drags_hem(solids, record, before, sample)):
				return false
		before = sample
	# Whoever stands in the way right here would stop the first steps.
	return exclude_body == null or _nobody_between(exclude_body, from, from.move_toward(to, CROWD_CELL * 0.5))


## False if `person` would have to walk through somebody on the way.
func _nobody_between(person: Node3D, from: Vector3, to: Vector3) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / PATH_STEP))
	for step in range(1, steps + 1):
		if not _can_pass(person, from.lerp(to, float(step) / steps)):
			return false
	return true


## Moves a resident who starts in a closed-off corner or shut inside a house:
## a spot under the same roof is no way out. Only while the world loads: later
## nobody may jump across town. True if they were moved.
func free_if_walled_in(person: Node3D) -> bool:
	var record := _record_of(person)
	var island := record.get("island") as Island
	if island == null:
		return false
	_index_walkers()
	var start := person.global_position
	for attempt in 10:
		var at := person.global_position
		var way_out := _find_clear_escape_point(at, island, island.builder.terrain_generator, person)
		if way_out != at and not _is_under_roof(way_out):
			break
		person.global_position = _choose_spawn_point(island)
	if person.global_position == start:
		return false
	_cancel_walk(record)
	record.merge({"home": person.global_position, "target": person.global_position, "route": []}, true)
	return true


func _validate_after_physics() -> void:
	await get_tree().physics_frame
	_validate_spawn_positions()


func _validate_spawn_positions() -> void:
	if not is_instance_valid(world):
		return
	for record in _records:
		var person := record.get("person") as Node3D
		if not is_instance_valid(person):
			continue
		if _is_position_clear_of_geometry(person.global_position, person):
			continue
		var island := record.get("island") as Island
		if island == null:
			continue
		var new_home := _choose_spawn_point(island)
		_cancel_walk(record)
		person.global_position = new_home
		record["home"] = new_home
		record["target"] = new_home
		record["route"] = []


func _update_interaction_target() -> void:
	var player := world.get("player") as Node3D if is_instance_valid(world) else null
	var nearest: Node3D
	var nearest_distance := 3.25
	if is_instance_valid(player):
		for person in people:
			# ResidentQuestDirector answers for its own people.
			if not is_instance_valid(person) or person.has_meta(&"has_own_key"):
				continue
			var distance := player.global_position.distance_to(person.global_position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = person
	if nearest != _nearby_person and is_instance_valid(_nearby_person):
		_nearby_person.set_interaction_available(false)
	_nearby_person = nearest
	if is_instance_valid(_nearby_person):
		_nearby_person.set_interaction_available(world.get("guidance") == null or world.guidance.offers_passer_by)


func _current_hour() -> int:
	if not is_instance_valid(world):
		return 12
	var day_night = world.get("day_night")
	if day_night != null and day_night.has_method("get_time_hour"):
		return int(day_night.get_time_hour())
	return 12


func _player_weapon_drawn() -> bool:
	if not is_instance_valid(world):
		return false
	var player = world.get("player")
	if player == null:
		return false
	var anim = player.get("animation_controller")
	if anim != null:
		return StringName(anim.get("weapon_mode")) != &"unarmed"
	if player.has_method("get_equipped_weapon_id"):
		return String(player.get_equipped_weapon_id()) != ""
	return false


## looking_at aligns StoryNPC -Z with movement. Animated Models carry
## Y=PI (Mixamo +Z mesh → Godot -Z); static Synty prefab Models do not,
## so compensate per-model or those residents walk backwards.
func _yaw_toward(person: Node3D, direction: Vector3) -> float:
	var yaw := Basis.looking_at(direction, Vector3.UP).get_euler().y
	var model := person.get_node_or_null("Model") as Node3D
	return yaw + PI if model != null and is_zero_approx(model.rotation.y) else yaw


func _record_of(person: Node3D) -> Dictionary:
	for record in _records:
		if is_same(record.get("person"), person):
			return record
	return {}


## The nearest resident out of doors and not already running, or null.
func resident_near(at: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	var nearest := reach
	for record in _records:
		var person := record.get("person") as Node3D
		if not is_instance_valid(person) or record.get("inside", false) or record.get("recoiling", false):
			continue
		var distance := person.global_position.distance_to(at)
		if distance < nearest:
			nearest = distance
			best = person
	return best


## Stops a resident where they stand, looking along `facing`.
func hold(person: Node3D, seconds: float, facing: Vector3) -> void:
	var record := _record_of(person)
	_cancel_walk(record)
	record["wait"] = seconds
	person.rotation.y = _yaw_toward(person, facing)


## Everyone in the open near `at` runs from it.
func scatter_from(at: Vector3, reach: float) -> void:
	for record in _records:
		var person := record.get("person") as Node3D
		if is_instance_valid(person) and not record.get("inside", false) and not record.get("recoiling", false) \
				and person.global_position.distance_to(at) < reach:
			send_away(person, at)


func send_away(person: Node3D, from: Vector3) -> void:
	var record := _record_of(person)
	var away := person.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else Vector3.RIGHT
	for turn in FLEE_TURNS:
		var goal: Vector3 = Ground.standing_point(record.island,
				person.global_position + away.rotated(Vector3.UP, deg_to_rad(turn)) * FLEE_DISTANCE)
		if goal != Ground.NOWHERE and _has_clear_path_to(person.global_position, goal, person):
			_cancel_walk(record)
			record.merge({"target": goal, "route": [], "wait": 0.0, "destination_type": &"home", "recoiling": true, "running": true}, true)
			return


func _apply_heat_recoil() -> void:
	if not is_instance_valid(world) or GameState.campaign_state == null:
		return
	if world.get("player_aboard") == true:
		return
	var stars := Heat.heat_stars(GameState.campaign_state.navy_heat)
	if stars < 3:
		return
	var player := world.get("player") as Node3D
	if not is_instance_valid(player):
		return
	for record in _records:
		var person := record.get("person") as Node3D
		if not is_instance_valid(person):
			continue
		if bool(record.get("recoiling", false)):
			continue
		var role := StringName(person.get_meta("role", &""))
		if not Catalog.should_recoil(stars, role):
			continue
		var away := person.global_position - player.global_position
		away.y = 0.0
		if away.length() >= Catalog.RECOIL_RANGE:
			continue
		if away.length_squared() < 0.04:
			away = Vector3(1.0, 0.0, 0.0)
		var flee := person.global_position + away.normalized() * 8.0
		if not _is_position_clear_of_geometry(flee, person):
			continue
		if not _has_clear_path_to(person.global_position, flee, person):
			continue
		_cancel_walk(record)
		record["target"] = flee
		record["route"] = []
		record["wait"] = 0.0
		record["destination_type"] = &"home"
		record["recoiling"] = true


func _try_street_talk(delta: float) -> void:
	if _street_bark_timer > 0.0:
		_street_bark_timer -= delta
		if _street_bark_timer <= 0.0 and is_instance_valid(_street_bark):
			_street_bark.visible = false
	_bark_timer -= delta
	if _bark_timer > 0.0:
		return
	_bark_timer = Catalog.BARK_INTERVAL
	if not is_instance_valid(world) or world.get("player_aboard") == true:
		return
	if is_instance_valid(dialogue_ui) and dialogue_ui.visible:
		return
	var player := world.get("player") as Node3D
	if not is_instance_valid(player):
		return
	var nearest: Node3D
	var nearest_distance := Catalog.BARK_RANGE
	for person in people:
		if not is_instance_valid(person):
			continue
		var distance := player.global_position.distance_to(person.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = person
	if nearest == null:
		return
	var line := Catalog.passerby_line({
		"heat_stars": Heat.heat_stars(GameState.campaign_state.navy_heat),
		"morality_tier": GameState.story_state.get_morality_tier(),
		"role": nearest.get_meta("role", &"civilian"),
		"hour": _current_hour(),
		"drawn_weapon": _player_weapon_drawn(),
		"seed": int(Time.get_ticks_msec()) + int(hash(nearest.name)),
	})
	_show_street_bark(nearest, line)


func _show_street_bark(person: Node3D, line: String) -> void:
	if not is_instance_valid(_street_bark):
		_street_bark = Label3D.new()
		_street_bark.name = "StreetBark"
		_street_bark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_street_bark.font_size = 18
		_street_bark.outline_size = 6
		_street_bark.no_depth_test = true
		_street_bark.modulate = Color(1.0, 0.94, 0.78)
		_street_bark.visible = false
	var parent := _street_bark.get_parent()
	if parent != person:
		if parent != null:
			parent.remove_child(_street_bark)
		person.add_child(_street_bark)
		_street_bark.position = Vector3(0.0, 2.35, 0.0)
	_street_bark.text = line
	_street_bark.visible = true
	_street_bark_timer = 4.2


func _apply_variant_tint(person: Node3D, variant_index: int, palette: Dictionary) -> void:
	## Live color diversity without new meshes: slight albedo shifts by seed + island.
	var hue_shift := float(variant_index % 4) * 0.04
	var skin_index := floori(float(variant_index) / 4.0) % 3
	var value_shift := 1.0 - float(skin_index) * 0.06
	var skin_tone: Color = [Color(1.04, 1.0, 0.96), Color(0.96, 0.89, 0.8), Color(0.82, 0.7, 0.6)][skin_index]
	var base := Color(1.0, 0.96 - hue_shift * 0.3, 0.9 - hue_shift)
	match String(palette.get("texture", "")):
		"Texture_02_A":
			base = Color(1.05, 0.95, 0.88) # colonial warm
		"Texture_03_B":
			base = Color(0.92, 0.95, 1.0) # tortuga cool driftwood
		"Texture_01_C":
			base = Color(0.9, 0.92, 0.95) # fort grey
		"Texture_04_A":
			base = Color(1.08, 1.05, 1.0) # mansion white
		"Texture_04_B":
			base = Color(1.0, 0.88, 0.85) # skull red-dark
		"Texture_03_C", "Texture_03_A":
			base = Color(0.9, 1.0, 0.9) # jungle green cast
	base = Color(base.r * value_shift * skin_tone.r, base.g * value_shift * skin_tone.g, base.b * value_shift * skin_tone.b)
	for mesh_node in person.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		if mesh == null or not mesh.visible:
			continue
		if mesh.material_override is StandardMaterial3D:
			var mat := (mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.albedo_color = mat.albedo_color * base
			mesh.material_override = mat
		elif mesh.get_active_material(0) is StandardMaterial3D:
			var src := mesh.get_active_material(0) as StandardMaterial3D
			var mat2 := src.duplicate() as StandardMaterial3D
			mat2.albedo_color = mat2.albedo_color * base
			mesh.material_override = mat2


func get_person_display_name(person: Node3D) -> String:
	return String(person.get_meta("display_name", "Unknown Sailor")) if is_instance_valid(person) else "Unknown Sailor"


func get_person_by_display_name(display_name: String) -> Node3D:
	for person in people:
		if is_instance_valid(person) and get_person_display_name(person) == display_name:
			return person
	return null


func get_ambient_dialogue(person: Node3D) -> String:
	if not is_instance_valid(person):
		return ""
	var port := StringName(person.get_meta("island_id", &""))
	var warning := preload("res://src/turf/DistrictWatch.gd").warning()
	if warning != &"" and TurfCatalog.town_of(warning) == port:
		return "They've been watching %s. Your people are waiting at the flag." % TurfCatalog.DISTRICTS[warning].name
	var need := MarketStallCatalog.Ledger.need(port)
	var relief := String(GameState.story_state.get_flag(StringName("relief_" + String(port)), ""))
	if relief != "" and MarketStallCatalog.Ledger.quote(port, relief).get("incident", "") == "Relief landed":
		return "Those crates of %s you brought kept the stalls open. Thank you, Captain." % relief
	if need != "":
		return "The market's short of %s. Bring some ashore and they'll pay well." % need
	var faction := StringName(person.get_meta("faction", &"merchants"))
	var role := StringName(person.get_meta("role", &"civilian"))
	var reputation := GameState.campaign_state.get_reputation(faction)
	var disposition := GameState.story_state.get_npc_disposition()
	if reputation <= -75 or disposition == &"hostile":
		return "I've heard what you do when no law is watching. Keep your distance."
	if reputation <= -30 or disposition == &"wary":
		return "Trouble follows your wake. Don't bring it to our door."
	if reputation >= 30 or disposition in [&"warm", &"devoted"]:
		return "Good to see you, Captain. Folk here remember the help you've given."
	var lines: Array = person.get_meta("ambient_lines", [])
	if not lines.is_empty():
		var line_index := int(person.get_meta("dialogue_index", 0))
		person.set_meta("dialogue_index", line_index + 1)
		var aftermath := get_contextual_aftermath(StringName(person.get_meta("island_id", &"")), GameState.story_state.story_flags)
		var cycle_size := lines.size() + (2 if not aftermath.is_empty() else 1)
		if not aftermath.is_empty() and line_index % cycle_size == lines.size():
			return aftermath
		if line_index % cycle_size == cycle_size - 1:
			return String(person.get_meta("state_line", lines[0]))
		return String(lines[line_index % lines.size()])
	return String(ROLE_DIALOGUE.get(role, "Fair winds, Captain."))


static func get_contextual_aftermath(island_id: StringName, flags: Dictionary) -> String:
	# Earned body marks (Initiative 5) surface as resident reactions.
	var Marks = load("res://src/player/EarnedMarksCatalog.gd")
	if Marks and Marks.has_method("get_owned_marks") and not Marks.get_owned_marks().is_empty():
		var seed_value := int(flags.get(&"crier_bark_count", 0)) * 13 + int(hash(String(island_id)))
		if seed_value % 3 == 0:
			var mark_line: String = Marks.reaction_for_marks(seed_value)
			if not mark_line.is_empty():
				return mark_line
	# Initiative 12 — live ownership is the news of the archipelago.
	var war_line := ownership_comment_for_island(island_id, flags)
	if not war_line.is_empty():
		var seed_value := int(flags.get(&"crier_bark_count", 0)) + int(hash(String(island_id)))
		if seed_value % 2 == 0:
			return war_line
	if island_id == &"port_royal":
		if int(flags.get(&"livestock_harmed", 0)) > 0:
			return "The herd still panics at a captain's footfall. Folk here know who bloodied the pasture."
		if int(flags.get(&"wolf_culls", 0)) > 0:
			return "The wolves have kept their distance since your hunts; lambs are reaching the market again."
		if int(flags.get(&"posters_torn", 0)) > 0:
			return "Someone's been tearing the Crown's posters. The ink still smells of rebellion."
	if island_id == &"fortaleza":
		if int(flags.get(&"navy_recovery_attempts", 0)) > 0:
			return "The recovery squadron returned with empty davits. The admiralty has doubled every watch."
		if bool(flags.get(&"crown_martial_corridor", false)):
			return "The Crown corridor is quiet, but every quiet deck now carries an inspection party."
		if String(flags.get(&"fort_owner_fortaleza_citadel", "")) == "player":
			return "The citadel flies strange colors. Drills continue — for whose admiral is another matter."
	if island_id == &"skull_cove" and bool(flags.get(&"free_captain_raider_accord", false)):
		return "The raider accord fills the tavern and empties merchant berths. Vale calls that prosperity."
	if island_id == &"mansion_isle":
		if bool(flags.get(&"merchant_open_charter", false)):
			return "Open-charter hulls crowd the roadstead, and ordinary prices are finally falling."
		if bool(flags.get(&"merchant_monopoly", false)):
			return "The Compact has the market by the throat; members feast while every other stall counts coppers."
	if island_id == &"cannibal_cay" and String(flags.get(&"coldwater_ending", "")) == "restitution":
		return "Since the hoard came home, the reef nursery has brightened and the old songs carry farther."
	if String(flags.get(&"pirate_hunter_stage", "")) in ["ambush", "showdown", "setback"]:
		return "They say Commodore Vane is measuring wakes again. Captains with heat should sleep light."
	return ""


## What the street says about who flies over this island right now.
static func ownership_comment_for_island(island_id: StringName, flags: Dictionary = {}) -> String:
	var owner := &"neutral"
	if GameState.campaign_state != null and GameState.campaign_state.island_owners.has(String(island_id)):
		owner = GameState.campaign_state.get_island_owner(island_id)
	# Recent flip ledger from war toasts.
	var events = flags.get(&"world_score_events", []) if flags is Dictionary else []
	if events is Array:
		for i in range((events as Array).size() - 1, -1, -1):
			var entry = (events as Array)[i]
			if entry is Dictionary and String(entry.get("kind", "")) == "territory" \
					and String(entry.get("island", "")) == String(island_id):
				var to_name := String(entry.get("to", owner))
				return "Did you hear? Colors changed overnight — %s claims this shore now." % _owner_street_name(StringName(to_name))
	if owner == &"player":
		return "These streets answer to your banner. Collectors smile; rivals watch the mast."
	if owner == &"navy":
		return "English colors still fly here. Mind your papers and your heat."
	if owner == &"french":
		return "French colonial blue over the roofs. Rival crowns make for careful markets."
	if owner == &"pirates":
		return "Free Captain colors. The taverns are louder and the watch is thinner."
	if owner == &"merchants":
		return "Merchant Compact ledgers run this quay — prices have opinions about you."
	if owner == &"islanders":
		return "Clan banners mark the reef-road. Leave the nets alone if you want a welcome."
	return ""


static func _owner_street_name(owner: StringName) -> String:
	match owner:
		&"navy":
			return "the Crown Navy"
		&"french":
			return "the French Colonial"
		&"pirates":
			return "the Free Captains"
		&"merchants":
			return "the Merchant Compact"
		&"islanders":
			return "the Islander Clans"
		&"player":
			return "your own colors"
		_:
			return "a new power"


func get_named_person_count() -> int:
	var count := 0
	for person in people:
		if is_instance_valid(person) and not get_person_display_name(person).is_empty():
			count += 1
	return count


func get_destination_type_count() -> int:
	var destinations: Dictionary = {}
	for record in _records:
		destinations[record.get("destination_type", &"home")] = true
	return destinations.size()


func get_first_person_for_faction(faction_id: StringName) -> Node3D:
	for person in people:
		if is_instance_valid(person) and person.get_meta("faction", &"") == faction_id:
			return person
	return null


func has_kenney_dialogue_ui() -> bool:
	return is_instance_valid(dialogue_ui) and dialogue_ui.uses_kenney_rpg_ui()


func get_island_population(island_id: StringName) -> int:
	var total := 0
	for person in people:
		if is_instance_valid(person) and person.get_meta("island_id", &"") == island_id:
			total += 1
	return total


func get_role_count() -> int:
	var roles: Dictionary = {}
	for person in people:
		if is_instance_valid(person):
			roles[person.get_meta("role", &"civilian")] = true
	return roles.size()


func get_character_variant_count() -> int:
	var variants: Dictionary = {}
	for person in people:
		if is_instance_valid(person):
			variants[String(person.character_source)] = true
	variants.erase("")
	return variants.size()


func all_port_populations_are_clustered(maximum_radius: float = 32.0) -> bool:
	for record in _records:
		var person := record.get("person") as Node3D
		var island := record.get("island") as Island
		if not is_instance_valid(person) or island == null:
			return false
		var center := island.get_settlement_center_world()
		if Vector2(person.global_position.x, person.global_position.z).distance_to(Vector2(center.x, center.z)) > maximum_radius:
			return false
	return not _records.is_empty()


func all_people_are_above_water() -> bool:
	for person in people:
		if not is_instance_valid(person) or person.global_position.y < 0.55:
			return false
	return not people.is_empty()


func all_people_use_distinct_rigged_synty_models() -> bool:
	## Townsfolk must not be frozen T-poses. Prefer Mixamo Idle/Walk libraries;
	## fall back to the old procedural relaxed pose for rare static prefabs.
	for person in people:
		if not is_instance_valid(person):
			return false
		var alive_pose := false
		if person is StoryNPC:
			var npc := person as StoryNPC
			if npc.animation_player != null and (
				npc.animation_player.has_animation(&"Idle")
				or npc.animation_player.has_animation(&"Walk")
				or npc.is_idle_animation_playing()
			):
				alive_pose = true
			elif npc.has_relaxed_idle_pose():
				alive_pose = true
		elif person.has_method("has_relaxed_idle_pose") and person.has_relaxed_idle_pose():
			alive_pose = true
		if not alive_pose:
			return false
		var visible_meshes := person.find_children("*", "MeshInstance3D", true, false)
		var rigged_visible := false
		for mesh_node in visible_meshes:
			var mesh := mesh_node as MeshInstance3D
			if not mesh.visible or mesh.mesh == null:
				continue
			var mesh_name := String(mesh.name)
			var looks_like_character := mesh_name.begins_with("Character_") \
				or mesh.has_meta(SyntyRetarget.OWN_MATERIAL) \
				or mesh_name.contains("Deckhand") \
				or mesh_name.contains("Pirate") \
				or mesh_name.contains("mixamorig")
			var has_skeleton := not mesh.skeleton.is_empty() or mesh.get_parent() is Skeleton3D
			if looks_like_character and has_skeleton:
				rigged_visible = true
				break
		if not rigged_visible:
			return false
	return not people.is_empty()


func get_population_positions() -> Dictionary:
	var result: Dictionary = {}
	for person in people:
		if is_instance_valid(person):
			result[person.name] = person.global_position
	return result


func count_people_moved_from(original_positions: Dictionary, minimum_distance: float) -> int:
	var total := 0
	for person in people:
		if is_instance_valid(person) and original_positions.has(person.name):
			var original: Vector3 = original_positions[person.name]
			if person.global_position.distance_to(original) >= minimum_distance:
				total += 1
	return total
