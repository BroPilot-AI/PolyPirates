class_name LandEncounterCatalog
extends RefCounted
## Street encounters as data. Each one is a small conversation: `enter` picks the
## first scene whose `when` holds, and a choice leads to another scene or one of
## the endings end, fight, errand, read or turn_back.
##
## `when` tests a context from LandEncounterWatch: "is" equals, "in" is one of,
## "min" and "max" are inclusive. All parts must hold.
##
## Choices and results may carry: cost, share, gold (number or [low, high]), takes,
## items, morality, rep, heat, crime, xp, count, flags, score, line, note.

const LAST_FLAG := &"land_encounter_last"
const MET_FLAG := &"land_encounter_met"
const COUNT_FLAG := &"land_encounter_count"
const CHOICE_FLAG := &"land_encounter_last_choice"
const DAY_FLAG := "land_encounter_day_%s"
const LETTERS: Array[String] = ["love", "ambush", "debt"]
const PORTS: Array[StringName] = [&"port_royal", &"tortuga", &"skull_cove", &"fortaleza", &"mansion_isle"]
## The dead walk here after dark. The living stay in.
const QUIET_AT_NIGHT := &"isla_perdita"

const ENCOUNTERS: Dictionary = {
	&"back_alley_toll": {
		"title": "Back Alley Toll", "speaker": "Knife Man", "weight": 4, "start": &"approach",
		"hail": "You. Stand where you are.",
		"objective": "PUT DOWN THE KNIFE MEN",
		"when": {"is": {"night": true}, "in": {"island_id": [&"port_royal", &"tortuga", &"skull_cove", &"cannibal_cay"]}},
		"cast": [
			{"name": "LandEncounterThugLeader", "mesh": "Character_Pirate_First_Mate_01"},
			{"name": "LandEncounterThugLeft", "mesh": "Character_Pirate_Seaman_01"},
			{"name": "LandEncounterThugRight", "mesh": "Character_Pirate_First_Mate_01"},
		],
		"enter": {"open": [{"scene": &"open_broke", "when": {"max": {"gold": 9}}}, {"scene": &"open"}]},
		"scenes": {
			&"open": {
				"body": "Three men, three knives, and no lamp. \"There's a toll on this street after dark. It goes up when people argue.\"",
				"leave": &"fight",
				"choices": [
					{"id": &"pay", "label": "PAY THE TOLL  ({cost}G)", "share": {"of": 0.1, "low": 10, "high": 60}, "next": &"end", "line": "Pleasure. Mind the step."},
					{"id": &"fight", "label": "DRAW STEEL", "next": &"fight", "line": "Cheaper to pay. Always was."},
					{"id": &"stare", "label": "STARE THEM DOWN", "when": {"is": {"feared": true}}, "xp": 15, "next": &"end", "line": "Wrong captain, lads. Walk. Don't run."},
				],
			},
			&"open_broke": {
				"body": "The tall one weighs your purse and hands it back. \"I've robbed beggars who were better set. Here. Get something hot.\"",
				"choices": [
					{"id": &"pity", "label": "TAKE THE COIN", "gold": 5, "next": &"end", "line": "Tell nobody."},
					{"id": &"fight", "label": "DRAW STEEL", "next": &"fight", "line": "For five coins? Fine."},
				],
			},
		},
		"won": {"gold": [25, 45], "note": "Their toll box pays you {gold}G."},
	},
	&"cutpurse_run": {
		"title": "Cutpurse", "speaker": "Tib Larkin", "weight": 4, "start": &"run", "world_wide": true,
		"hail_by": "Shopkeeper", "hail": "Thief! The thin one! Stop that man!",
		"objective": "CATCH THE CUTPURSE",
		"when": {"min": {"hour": 6}, "max": {"hour": 17}, "in": {"island_id": [&"port_royal", &"tortuga", &"mansion_isle", &"cannibal_cay"]}},
		"cast": [{"name": "LandEncounterCutpurse", "mesh": "Character_Pirate_Seaman_01"}],
		"enter": {"caught": [{"scene": &"caught_yours", "when": {"is": {"yours": true}}}, {"scene": &"caught"}]},
		"scenes": {
			&"caught": {
				"body": "Tib Larkin folds over his knees and holds the purse out at arm's length. \"It's heavier than it looked. So are you.\"",
				"choices": [
					{"id": &"return", "label": "RETURN THE PURSE", "gold": 25, "morality": 5, "rep": {"merchants": 4}, "xp": 20, "next": &"end", "line": "Honest. I'll warn the others.", "note": "The shopkeeper pays you {gold}G."},
					{"id": &"keep", "label": "KEEP IT", "gold": 70, "morality": -5, "heat": 6, "crime": "Kept a stolen purse", "next": &"end", "line": "And they call me the thief.", "note": "{gold}G, and somebody saw."},
					{"id": &"let_go", "label": "LET HIM GO", "morality": 3, "flags": {&"tib_owes_you": true}, "xp": 10, "next": &"end", "line": "I pay what I owe. Ask anyone I haven't robbed."},
				],
			},
			&"caught_yours": {
				"body": "The purse in Tib Larkin's hand has your knot in the string. \"Ah,\" he says. \"I wondered whose that was.\"",
				"choices": [
					{"id": &"take_back", "label": "TAKE IT BACK", "xp": 20, "next": &"end", "line": "All there. I only counted it."},
					{"id": &"let_go", "label": "TAKE IT BACK AND LET HIM GO", "morality": 3, "flags": {&"tib_owes_you": true}, "xp": 10, "next": &"end", "line": "I pay what I owe. Ask anyone I haven't robbed."},
				],
			},
		},
		"escaped": {"note": "He knows these lanes better than you."},
		"escaped_yours": {"loses": {"of": 0.08, "low": 0, "high": 40}, "note": "That was your purse. {lost}G gone."},
	},
	&"colors_check": {
		"title": "Colors Check", "speaker": "", "weight": 4, "start": &"approach",
		"hail": "Hold there. Whose colors?",
		"hails": [
			{"line": "Captain! A word, if you've time.", "when": {"is": {"holder": &"player"}}},
			{"line": "There. That's the one off the bill.", "when": {"is": {"owner_hostile": true}}},
			{"line": "Captain! A word, if you've time.", "when": {"min": {"owner_rep": 30}}},
		],
		"objective": "DRIVE THEM OFF THE STREET",
		"when": {"is": {"turf": true, "patrol_waiting": false}},
		"turf": true,
		"cast": [{"name": "LandEncounterTurfLeader"}, {"name": "LandEncounterTurfSecond"}],
		"enter": {"open": [
			{"scene": &"open_own", "when": {"is": {"holder": &"player"}}},
			{"scene": &"open_hostile", "when": {"is": {"owner_hostile": true}}},
			{"scene": &"open_friend", "when": {"min": {"owner_rep": 30}}},
			{"scene": &"open"},
		]},
		"scenes": {
			&"open": {
				"body": "Two of them step off the wall. \"{island_name} answers to {faction}. We like to know who's walking on it.\"",
				"choices": [
					{"id": &"praise", "label": "SPEAK WELL OF THEM", "rep": {"owner": 2}, "next": &"end", "line": "Good answer. Even if you practiced it."},
					{"id": &"own_flag", "label": "I SAIL FOR MYSELF", "xp": 10, "next": &"end", "line": "Everyone does. Until the bill comes."},
					{"id": &"fight", "label": "TELL THEM TO MOVE", "rep": {"owner": -6}, "next": &"fight", "line": "Wrong street to say that on."},
				],
			},
			&"open_hostile": {
				"body": "They know your face, and not from church. \"{faction_cap} have a price for you walking here. It's forty, today.\"",
				"leave": &"turn_back",
				"choices": [
					{"id": &"pay", "label": "PAY  ({cost}G)", "cost": 40, "next": &"end", "line": "Until tomorrow, then."},
					{"id": &"fight", "label": "FIGHT", "rep": {"owner": -4}, "next": &"fight", "line": "Hoped you'd say that."},
					{"id": &"turn_back", "label": "TURN BACK", "next": &"turn_back", "line": "Clever. Keep walking till I can't see you."},
				],
			},
			&"open_friend": {
				"body": "\"Captain.\" The older one straightens. \"{island_name} is quiet, and {faction} would like it known you had a hand in that.\"",
				"choices": [
					{"id": &"drink", "label": "TAKE THE BOTTLE", "items": {"rum": 1}, "next": &"end", "line": "It fell off a ledger."},
					{"id": &"tip", "label": "ASK WHO IS LOOKING FOR YOU", "heat": -5, "next": &"end", "line": "Fewer than yesterday. We had a word."},
				],
			},
			&"open_own": {
				"body": "They touch their hats before you reach them. \"Your street, Captain. The stalls paid up. Here's what's yours.\"",
				"choices": [
					{"id": &"collect", "label": "COLLECT YOUR SHARE", "gold": 15, "next": &"end", "line": "Same again tomorrow."},
					{"id": &"leave_it", "label": "BUY THE WATCH A DRINK", "morality": 2, "xp": 10, "next": &"end", "line": "To the captain. The living one."},
				],
			},
		},
		"struck": {"rep": {"owner": -6}},
		"struck_own": "Easy, Captain! Easy. It's us.",
		"won": {"gold": [15, 30], "note": "The street is yours, for tonight. {gold}G."},
	},
	&"sealed_letter": {
		"title": "Sealed Letter", "speaker": "Jocelyn Marsh", "weight": 3, "start": &"wait", "world_wide": true,
		"hail": "Captain? You look like someone who can walk quickly.",
		"objective": "TAKE THE LETTER TO ANSEL REEVE",
		"when": {"min": {"hour": 6}, "max": {"hour": 20}, "in": {"island_id": PORTS}},
		"stranger": {"name": "LandEncounterJocelyn", "mesh": "Character_Female_Wench_01"},
		"recipient": {"name": "LandEncounterAnsel", "mesh": "Character_Gentleman_01", "speaker": "Ansel Reeve"},
		"enter": {
			"open": [{"scene": &"open"}],
			"read": [
				{"scene": &"read_love", "when": {"is": {"letter": "love"}}},
				{"scene": &"read_ambush", "when": {"is": {"letter": "ambush"}}},
				{"scene": &"read_debt"},
			],
			"deliver": [
				{"scene": &"deliver_love", "when": {"is": {"letter": "love"}}},
				{"scene": &"deliver_ambush", "when": {"is": {"letter": "ambush"}}},
				{"scene": &"deliver_debt", "when": {"is": {"letter": "debt"}}},
				{"scene": &"deliver"},
			],
		},
		"scenes": {
			&"open": {
				"body": "\"This has to reach Ansel Reeve before he sails. He pays on delivery. The seal is not a suggestion.\"",
				"choices": [
					{"id": &"take", "label": "TAKE THE LETTER", "next": &"errand", "line": "Three minutes, Captain. The tide won't wait and nor will he."},
					{"id": &"read", "label": "TAKE IT, THEN BREAK THE SEAL", "morality": -1, "next": &"read"},
					{"id": &"refuse", "label": "NOT TODAY", "next": &"end", "line": "Then I'll find someone with shorter excuses."},
				],
			},
			&"read_love": {
				"body": "It is four pages long and mentions his hands twice. You fold it back along the same lines.",
				"leave": &"errand",
				"choices": [{"id": &"go", "label": "FIND ANSEL REEVE", "next": &"errand"}],
			},
			&"read_ambush": {
				"body": "\"He'll come alone if you ask him kindly. Bring four men and no lamps.\" It is not signed.",
				"leave": &"errand",
				"choices": [{"id": &"go", "label": "FIND ANSEL REEVE", "next": &"errand"}],
			},
			&"read_debt": {
				"body": "He owes ninety, and has until Friday. The last line describes his front door very exactly.",
				"leave": &"errand",
				"choices": [{"id": &"go", "label": "FIND ANSEL REEVE", "next": &"errand"}],
			},
			&"deliver": {
				"body": "Ansel Reeve checks the seal before he checks your face. \"Unbroken. You'd be surprised how rare that is.\"",
				"leave": &"errand",
				"choices": [{"id": &"deliver", "label": "HAND IT OVER", "gold": 45, "xp": 25, "next": &"end", "line": "Paid as promised.", "note": "Letter delivered. {gold}G."}],
			},
			&"deliver_love": {
				"body": "Ansel Reeve sees the broken seal and goes the color of brick. \"You read it.\" A pause. \"Was it kind?\"",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "label": "HAND IT OVER", "gold": 30, "xp": 25, "next": &"end", "line": "Less the price of the wax.", "note": "Letter delivered. {gold}G."},
					{"id": &"kind", "label": "TELL HIM TO GO BACK TO HER", "morality": 4, "xp": 25, "next": &"end", "line": "The ship can sail without me. Ships do."},
				],
			},
			&"deliver_ambush": {
				"body": "Ansel Reeve holds out his hand. \"An invitation, is it? I've been hoping they'd come round.\"",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "label": "HAND IT OVER", "gold": 45, "morality": -5, "next": &"end", "line": "Tonight, then. How civil of them.", "note": "Letter delivered. {gold}G."},
					{"id": &"warn", "label": "WARN HIM", "gold": 20, "morality": 4, "xp": 25, "next": &"end", "line": "Four men? I'm almost flattered. Take this, and I was never here.", "note": "He pays {gold}G for the warning."},
				],
			},
			&"deliver_debt": {
				"body": "Ansel Reeve looks at the paper, not at you. \"Whatever that says, I can explain it.\"",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "label": "HAND IT OVER", "gold": 30, "xp": 25, "next": &"end", "line": "Friday. Of course it's Friday.", "note": "Letter delivered. {gold}G."},
					{"id": &"sell", "label": "SELL HIM YOUR SILENCE", "gold": 60, "morality": -5, "next": &"end", "line": "You and she would get along.", "note": "He pays {gold}G for nobody to know."},
				],
			},
		},
		"late": {"note": "Ansel Reeve sailed without it."},
	},
	&"old_tam": {
		"title": "Old Tam Sorrel", "speaker": "Old Tam Sorrel", "weight": 2, "start": &"wait",
		"hail": "Spare a coin for a man the sea sent back?",
		"when": {"is": {"tam_here": true}},
		"stranger": {"name": "LandEncounterOldTam", "mesh": "Character_Pirate_Seaman_01"},
		"enter": {"open": [
			{"scene": &"open_sour", "when": {"is": {"tam_kicked": true}}},
			{"scene": &"open_repaid", "when": {"min": {"tam_kindness": 3}, "is": {"tam_paid": false}}},
			{"scene": &"open_known", "when": {"min": {"tam_kindness": 1}}},
			{"scene": &"open"},
		]},
		"scenes": {
			&"open": {
				"body": "An old sailor stops beside you, palm up. \"Nineteen ships. Only one of them sank. Guess which one they remember.\"",
				"choices": [
					{"id": &"give", "label": "GIVE HIM {cost}G", "cost": 5, "morality": 2, "xp": 5, "count": &"tam_kindness", "next": &"end", "line": "I don't forget a face. It's most of what I've got."},
					{"id": &"food", "label": "SHARE YOUR FOOD", "takes": "food", "when": {"is": {"has_food": true}}, "morality": 3, "xp": 10, "count": &"tam_kindness", "next": &"end", "line": "Still warm. You're either kind or lost."},
					{"id": &"kick", "label": "KNOCK HIS HAND AWAY", "morality": -3, "heat": 5, "crime": "Named by a beggar", "flags": {&"tam_kicked": true}, "next": &"end", "line": "I know people who'd pay to hear where you walk."},
					{"id": &"pass", "label": "WALK ON", "next": &"end"},
				],
			},
			&"open_known": {
				"body": "\"You again.\" Old Tam shuffles over to make room beside him. \"Most only stop the once.\"",
				"choices": [
					{"id": &"give", "label": "GIVE HIM {cost}G", "cost": 5, "morality": 2, "xp": 5, "count": &"tam_kindness", "next": &"end", "line": "I'm keeping count, you know."},
					{"id": &"food", "label": "SHARE YOUR FOOD", "takes": "food", "when": {"is": {"has_food": true}}, "morality": 3, "xp": 10, "count": &"tam_kindness", "next": &"end", "line": "Sit. It's bad manners to eat standing."},
					{"id": &"pass", "label": "WALK ON", "next": &"end", "line": "Tomorrow, then."},
				],
			},
			&"open_repaid": {
				"body": "Old Tam picks at the lining of his coat until something heavy drops out. \"From the ship that sank. I was saving it for somebody who stopped three times.\"",
				"choices": [{"id": &"cache", "label": "TAKE IT", "gold": 60, "xp": 25, "flags": {&"tam_paid": true}, "next": &"end", "line": "Now we're both square with the sea.", "note": "Old Tam gives you {gold}G."}],
			},
			&"open_sour": {
				"body": "Old Tam puts his hands in his pockets. \"I told them which street. I'd do it again.\"",
				"choices": [
					{"id": &"amends", "label": "MAKE IT RIGHT  ({cost}G)", "cost": 15, "morality": 2, "xp": 10, "flags": {&"tam_kicked": false}, "next": &"end", "line": "Then I never saw you. Either time."},
					{"id": &"pass", "label": "WALK ON", "next": &"end"},
				],
			},
		},
	},
	&"poster_amateur": {
		"title": "Dead Or Alive", "speaker": "Rafe Cully", "weight": 5, "start": &"approach",
		"hail": "Don't move! I have, I have a warrant!",
		"objective": "SETTLE IT WITH RAFE CULLY",
		"when": {"min": {"stars": 3}},
		"turf": true,
		"cast": [{"name": "LandEncounterRafe", "mesh": "Character_Pirate_Seaman_01"}],
		"enter": {"open": [{"scene": &"open"}]},
		"scenes": {
			&"open": {
				"body": "Rafe Cully is holding your poster upside down and his sword by nearly the right end. \"It says you're dangerous. It doesn't say how dangerous.\"",
				"choices": [
					{"id": &"laugh", "label": "LAUGH HIM OFF", "morality": 2, "xp": 15, "next": &"end", "line": "I'll just. I'll put it back on the wall."},
					{"id": &"passage", "label": "BUY HIM A PASSAGE HOME  ({cost}G)", "cost": 25, "morality": 4, "xp": 20, "next": &"end", "line": "My mother will want your name. For the right reasons."},
					{"id": &"sign", "label": "SIGN IT", "xp": 15, "score": "A wanted captain signed their own poster in {island_name}.", "next": &"end", "line": "It's worth more now. Isn't it?"},
					{"id": &"fight", "label": "DRAW", "heat": 4, "crime": "Drew on a warrant man", "next": &"fight", "line": "Oh. Oh no."},
				],
			},
		},
		"won": {"gold": 20, "note": "{gold}G, and a poster of yourself."},
	},
	&"bad_coat": {
		"title": "A Coat Too Blue", "speaker": "Corwin Stroud", "weight": 4, "start": &"wait", "world_wide": true,
		"hail": "Please. Keep your voice down.",
		"when": {"is": {"night": true, "navy_or_minor": true}},
		"stranger": {"name": "LandEncounterCorwin", "mesh": "Character_English_Soldier_01"},
		"enter": {"open": [{"scene": &"open"}]},
		"scenes": {
			&"open": {
				"body": "A marine without a musket. \"Corwin Stroud. I walked away from a firing party. I was meant to be firing. They'll know the coat before they know me.\"",
				"choices": [
					{"id": &"cloth", "label": "GIVE HIM CLOTH TO COVER IT", "takes": "cloth", "when": {"is": {"has_cloth": true}}, "morality": 5, "rep": {"pirates": 3, "navy": -3}, "xp": 25, "next": &"end", "line": "It's a sail. It's a very good sail. Thank you."},
					{"id": &"passage", "label": "PAY HIS PASSAGE  ({cost}G)", "cost": 20, "morality": 4, "xp": 20, "next": &"end", "line": "Any boat. I'm not particular about the direction."},
					{"id": &"turn_in", "label": "TURN HIM IN", "gold": 50, "rep": {"navy": 4}, "morality": -5, "next": &"end", "line": "I should have fired. That's what I'll be thinking.", "note": "The Crown pays {gold}G."},
					{"id": &"pass", "label": "YOU NEVER SAW HIM", "next": &"end", "line": "That's more than most would do."},
				],
			},
		},
	},
}


static func matches(when: Dictionary, context: Dictionary) -> bool:
	for key in when.get("is", {}):
		if context.get(key) != when["is"][key]:
			return false
	for key in when.get("in", {}):
		if not (when["in"][key] as Array).has(context.get(key)):
			return false
	for key in when.get("min", {}):
		if context.get(key, 0) < when["min"][key]:
			return false
	for key in when.get("max", {}):
		if context.get(key, 0) > when["max"][key]:
			return false
	return true


static func eligible(context: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	if context.get("night", false) and context.get("island_id") == QUIET_AT_NIGHT:
		return ids
	for id: StringName in ENCOUNTERS:
		if matches(ENCOUNTERS[id].when, context):
			ids.append(id)
	return ids


## Weighted choice that avoids `last` whenever anything else is possible.
static func pick(ids: Array[StringName], rng: RandomNumberGenerator, last: StringName) -> StringName:
	var pool := ids.filter(func(id: StringName) -> bool: return id != last)
	if pool.is_empty():
		pool = ids
	var total := 0
	for id in pool:
		total += int(ENCOUNTERS[id].weight)
	if total == 0:
		return &""
	var roll := rng.randi_range(1, total)
	for id in pool:
		roll -= int(ENCOUNTERS[id].weight)
		if roll <= 0:
			return id
	return &""


static func enter_scene(id: StringName, event: StringName, context: Dictionary) -> StringName:
	for opening in ENCOUNTERS[id].enter[String(event)]:
		if matches(opening.get("when", {}), context):
			return opening.scene
	return &""


static func hail(id: StringName, context: Dictionary) -> String:
	for option in ENCOUNTERS[id].get("hails", []):
		if matches(option.when, context):
			return option.line
	return ENCOUNTERS[id].hail


## What starting a fight costs here, whether by word or by blow.
static func fight_cost(id: StringName, context: Dictionary) -> Dictionary:
	for choice in ENCOUNTERS[id].scenes[enter_scene(id, &"open", context)].choices:
		if choice.next == &"fight":
			return choice
	return ENCOUNTERS[id].get("struck", {})


static func scene_body(id: StringName, scene: StringName, context: Dictionary) -> String:
	return fill(ENCOUNTERS[id].scenes[scene].body, context)


## The choices a captain can actually take, with prices fixed and labels filled.
static func visible_choices(id: StringName, scene: StringName, context: Dictionary) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	for choice: Dictionary in ENCOUNTERS[id].scenes[scene].choices:
		var cost := share_of(choice.share, context.gold) if choice.has("share") else int(choice.get("cost", 0))
		if cost > int(context.gold) or not matches(choice.get("when", {}), context):
			continue
		shown.append(choice.merged({"cost": cost, "label": String(choice.label).format({"cost": cost})}, true))
	return shown


static func share_of(share: Dictionary, purse: int) -> int:
	return clampi(roundi(purse * float(share.of)), int(share.low), int(share.high))


static func fill(text: String, context: Dictionary) -> String:
	var faction := String(context.get("faction", ""))
	return text.format(context).format({"faction_cap": faction.left(1).to_upper() + faction.substr(1)})


## Remembers the day an encounter last happened, per island unless the person
## in it can only be in one place.
static func day_flag(id: StringName, island_id: StringName) -> StringName:
	var where := String(id) if ENCOUNTERS[id].get("world_wide", false) else "%s_%s" % [id, island_id]
	return StringName(DAY_FLAG % where)
