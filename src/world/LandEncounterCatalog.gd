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
		"hail": &"land_back_alley_toll_hail",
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
				"cue": &"land_back_alley_toll_open",
				"leave": &"fight",
				"choices": [
					{"id": &"pay", "share": {"of": 0.1, "low": 10, "high": 60}, "next": &"end", "reply": &"land_back_alley_toll_open_pay"},
					{"id": &"fight", "next": &"fight", "reply": &"land_back_alley_toll_open_fight"},
					{"id": &"stare", "when": {"is": {"feared": true}}, "xp": 15, "next": &"end", "reply": &"land_back_alley_toll_open_stare"},
				],
			},
			&"open_broke": {
				"cue": &"land_back_alley_toll_open_broke",
				"choices": [
					{"id": &"pity", "gold": 5, "next": &"end", "reply": &"land_back_alley_toll_open_broke_pity"},
					{"id": &"fight", "next": &"fight", "reply": &"land_back_alley_toll_open_broke_fight"},
				],
			},
		},
		"won": {"gold": [25, 45], "note": "Their toll box pays you {gold}G."},
	},
	&"cutpurse_run": {
		"title": "Cutpurse", "speaker": "Tib Larkin", "weight": 4, "start": &"run", "world_wide": true,
		"hail_by": "Shopkeeper", "hail": &"land_cutpurse_run_hail",
		"objective": "CATCH THE CUTPURSE",
		"when": {"min": {"hour": 6}, "max": {"hour": 17}, "in": {"island_id": [&"port_royal", &"tortuga", &"mansion_isle", &"cannibal_cay"]}},
		"cast": [{"name": "LandEncounterCutpurse", "mesh": "Character_Pirate_Seaman_01"}],
		"enter": {"caught": [{"scene": &"caught_yours", "when": {"is": {"yours": true}}}, {"scene": &"caught"}]},
		"scenes": {
			&"caught": {
				"cue": &"land_cutpurse_run_caught",
				"choices": [
					{"id": &"return", "gold": 25, "morality": 5, "rep": {"merchants": 4}, "xp": 20, "next": &"end", "reply": &"land_cutpurse_run_caught_return", "note": "The shopkeeper pays you {gold}G."},
					{"id": &"keep", "gold": 70, "morality": -5, "heat": 6, "crime": "Kept a stolen purse", "next": &"end", "reply": &"land_cutpurse_run_caught_keep", "note": "{gold}G, and somebody saw."},
					{"id": &"let_go", "morality": 3, "flags": {&"tib_owes_you": true}, "xp": 10, "next": &"end", "reply": &"land_cutpurse_run_caught_let_go"},
				],
			},
			&"caught_yours": {
				"cue": &"land_cutpurse_run_caught_yours",
				"choices": [
					{"id": &"take_back", "xp": 20, "next": &"end", "reply": &"land_cutpurse_run_caught_yours_take_back"},
					{"id": &"let_go", "morality": 3, "flags": {&"tib_owes_you": true}, "xp": 10, "next": &"end", "reply": &"land_cutpurse_run_caught_yours_let_go"},
				],
			},
		},
		"escaped": {"note": "He knows these lanes better than you."},
		"escaped_yours": {"loses": {"of": 0.08, "low": 0, "high": 40}, "note": "That was your purse. {lost}G gone."},
	},
	&"colors_check": {
		"title": "Colors Check", "speaker": "", "weight": 4, "start": &"approach",
		"hail": &"land_colors_check_hail",
		"hails": [
			{"line": &"land_colors_check_line", "when": {"is": {"holder": &"player"}}},
			{"line": &"land_colors_check_line_2", "when": {"is": {"owner_hostile": true}}},
			{"line": &"land_colors_check_line_3", "when": {"min": {"owner_rep": 30}}},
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
				"cue": &"land_colors_check_open",
				"choices": [
					{"id": &"praise", "rep": {"owner": 2}, "next": &"end", "reply": &"land_colors_check_open_praise"},
					{"id": &"own_flag", "xp": 10, "next": &"end", "reply": &"land_colors_check_open_own_flag"},
					{"id": &"fight", "rep": {"owner": -6}, "next": &"fight", "reply": &"land_colors_check_open_fight"},
				],
			},
			&"open_hostile": {
				"cue": &"land_colors_check_open_hostile",
				"leave": &"turn_back",
				"choices": [
					{"id": &"pay", "cost": 40, "next": &"end", "reply": &"land_colors_check_open_hostile_pay"},
					{"id": &"fight", "rep": {"owner": -4}, "next": &"fight", "reply": &"land_colors_check_open_hostile_fight"},
					{"id": &"turn_back", "next": &"turn_back", "reply": &"land_colors_check_open_hostile_turn_back"},
				],
			},
			&"open_friend": {
				"cue": &"land_colors_check_open_friend",
				"choices": [
					{"id": &"drink", "items": {"rum": 1}, "next": &"end", "reply": &"land_colors_check_open_friend_drink"},
					{"id": &"tip", "heat": -5, "next": &"end", "reply": &"land_colors_check_open_friend_tip"},
				],
			},
			&"open_own": {
				"cue": &"land_colors_check_open_own",
				"choices": [
					{"id": &"collect", "gold": 15, "next": &"end", "reply": &"land_colors_check_open_own_collect"},
					{"id": &"leave_it", "morality": 2, "xp": 10, "next": &"end", "reply": &"land_colors_check_open_own_leave_it"},
				],
			},
		},
		"struck": {"rep": {"owner": -6}},
		"struck_own": &"land_colors_check_struck_own",
		"won": {"gold": [15, 30], "note": "The street is yours, for tonight. {gold}G."},
	},
	&"sealed_letter": {
		"title": "Sealed Letter", "speaker": "Jocelyn Marsh", "weight": 3, "start": &"wait", "world_wide": true,
		"hail": &"land_sealed_letter_hail",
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
				"cue": &"land_sealed_letter_open",
				"choices": [
					{"id": &"take", "next": &"errand", "reply": &"land_sealed_letter_open_take"},
					{"id": &"read", "morality": -1, "next": &"read"},
					{"id": &"refuse", "next": &"end", "reply": &"land_sealed_letter_open_refuse"},
				],
			},
			&"read_love": {
				"cue": &"land_sealed_letter_read_love",
				"leave": &"errand",
				"choices": [{"id": &"go", "next": &"errand"}],
			},
			&"read_ambush": {
				"cue": &"land_sealed_letter_read_ambush",
				"leave": &"errand",
				"choices": [{"id": &"go", "next": &"errand"}],
			},
			&"read_debt": {
				"cue": &"land_sealed_letter_read_debt",
				"leave": &"errand",
				"choices": [{"id": &"go", "next": &"errand"}],
			},
			&"deliver": {
				"cue": &"land_sealed_letter_deliver",
				"leave": &"errand",
				"choices": [{"id": &"deliver", "gold": 45, "xp": 25, "next": &"end", "reply": &"land_sealed_letter_deliver_deliver", "note": "Letter delivered. {gold}G."}],
			},
			&"deliver_love": {
				"cue": &"land_sealed_letter_deliver_love",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "gold": 30, "xp": 25, "next": &"end", "reply": &"land_sealed_letter_deliver_love_deliver", "note": "Letter delivered. {gold}G."},
					{"id": &"kind", "morality": 4, "xp": 25, "next": &"end", "reply": &"land_sealed_letter_deliver_love_kind"},
				],
			},
			&"deliver_ambush": {
				"cue": &"land_sealed_letter_deliver_ambush",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "gold": 45, "morality": -5, "next": &"end", "reply": &"land_sealed_letter_deliver_ambush_deliver", "note": "Letter delivered. {gold}G."},
					{"id": &"warn", "gold": 20, "morality": 4, "xp": 25, "next": &"end", "reply": &"land_sealed_letter_deliver_ambush_warn", "note": "He pays {gold}G for the warning."},
				],
			},
			&"deliver_debt": {
				"cue": &"land_sealed_letter_deliver_debt",
				"leave": &"errand",
				"choices": [
					{"id": &"deliver", "gold": 30, "xp": 25, "next": &"end", "reply": &"land_sealed_letter_deliver_debt_deliver", "note": "Letter delivered. {gold}G."},
					{"id": &"sell", "gold": 60, "morality": -5, "next": &"end", "reply": &"land_sealed_letter_deliver_debt_sell", "note": "He pays {gold}G for nobody to know."},
				],
			},
		},
		"late": {"note": "Ansel Reeve sailed without it."},
	},
	&"old_tam": {
		"title": "Old Tam Sorrel", "speaker": "Old Tam Sorrel", "weight": 2, "start": &"wait",
		"hail": &"land_old_tam_hail",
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
				"cue": &"land_old_tam_open",
				"choices": [
					{"id": &"give", "cost": 5, "morality": 2, "xp": 5, "count": &"tam_kindness", "next": &"end", "reply": &"land_old_tam_open_give"},
					{"id": &"food", "takes": "food", "when": {"is": {"has_food": true}}, "morality": 3, "xp": 10, "count": &"tam_kindness", "next": &"end", "reply": &"land_old_tam_open_food"},
					{"id": &"kick", "morality": -3, "heat": 5, "crime": "Named by a beggar", "flags": {&"tam_kicked": true}, "next": &"end", "reply": &"land_old_tam_open_kick"},
					{"id": &"pass", "next": &"end"},
				],
			},
			&"open_known": {
				"cue": &"land_old_tam_open_known",
				"choices": [
					{"id": &"give", "cost": 5, "morality": 2, "xp": 5, "count": &"tam_kindness", "next": &"end", "reply": &"land_old_tam_open_known_give"},
					{"id": &"food", "takes": "food", "when": {"is": {"has_food": true}}, "morality": 3, "xp": 10, "count": &"tam_kindness", "next": &"end", "reply": &"land_old_tam_open_known_food"},
					{"id": &"pass", "next": &"end", "reply": &"land_old_tam_open_known_pass"},
				],
			},
			&"open_repaid": {
				"cue": &"land_old_tam_open_repaid",
				"choices": [{"id": &"cache", "gold": 60, "xp": 25, "flags": {&"tam_paid": true}, "next": &"end", "reply": &"land_old_tam_open_repaid_cache", "note": "Old Tam gives you {gold}G."}],
			},
			&"open_sour": {
				"cue": &"land_old_tam_open_sour",
				"choices": [
					{"id": &"amends", "cost": 15, "morality": 2, "xp": 10, "flags": {&"tam_kicked": false}, "next": &"end", "reply": &"land_old_tam_open_sour_amends"},
					{"id": &"pass", "next": &"end"},
				],
			},
		},
	},
	&"poster_amateur": {
		"title": "Dead Or Alive", "speaker": "Rafe Cully", "weight": 5, "start": &"approach",
		"hail": &"land_poster_amateur_hail",
		"objective": "SETTLE IT WITH RAFE CULLY",
		"when": {"min": {"stars": 3}},
		"turf": true,
		"cast": [{"name": "LandEncounterRafe", "mesh": "Character_Pirate_Seaman_01"}],
		"enter": {"open": [{"scene": &"open"}]},
		"scenes": {
			&"open": {
				"cue": &"land_poster_amateur_open",
				"choices": [
					{"id": &"laugh", "morality": 2, "xp": 15, "next": &"end", "reply": &"land_poster_amateur_open_laugh"},
					{"id": &"passage", "cost": 25, "morality": 4, "xp": 20, "next": &"end", "reply": &"land_poster_amateur_open_passage"},
					{"id": &"sign", "xp": 15, "score": "A wanted captain signed their own poster in {island_name}.", "next": &"end", "reply": &"land_poster_amateur_open_sign"},
					{"id": &"fight", "heat": 4, "crime": "Drew on a warrant man", "next": &"fight", "reply": &"land_poster_amateur_open_fight"},
				],
			},
		},
		"won": {"gold": 20, "note": "{gold}G, and a poster of yourself."},
	},
	&"bad_coat": {
		"title": "A Coat Too Blue", "speaker": "Corwin Stroud", "weight": 4, "start": &"wait", "world_wide": true,
		"hail": &"land_bad_coat_hail",
		"when": {"is": {"night": true, "navy_or_minor": true}},
		"stranger": {"name": "LandEncounterCorwin", "mesh": "Character_English_Soldier_01"},
		"enter": {"open": [{"scene": &"open"}]},
		"scenes": {
			&"open": {
				"cue": &"land_bad_coat_open",
				"choices": [
					{"id": &"cloth", "takes": "cloth", "when": {"is": {"has_cloth": true}}, "morality": 5, "rep": {"pirates": 3, "navy": -3}, "xp": 25, "next": &"end", "reply": &"land_bad_coat_open_cloth"},
					{"id": &"passage", "cost": 20, "morality": 4, "xp": 20, "next": &"end", "reply": &"land_bad_coat_open_passage"},
					{"id": &"turn_in", "gold": 50, "rep": {"navy": 4}, "morality": -5, "next": &"end", "reply": &"land_bad_coat_open_turn_in", "note": "The Crown pays {gold}G."},
					{"id": &"pass", "next": &"end", "reply": &"land_bad_coat_open_pass"},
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
			return VoyageDialogue.line(option.line).text
	return VoyageDialogue.line(ENCOUNTERS[id].hail).text


## What starting a fight costs here, whether by word or by blow.
static func fight_cost(id: StringName, context: Dictionary) -> Dictionary:
	for choice in ENCOUNTERS[id].scenes[enter_scene(id, &"open", context)].choices:
		if choice.next == &"fight":
			return choice
	return ENCOUNTERS[id].get("struck", {})


static func scene_body(id: StringName, scene: StringName, context: Dictionary) -> String:
	return fill(VoyageDialogue.line(ENCOUNTERS[id].scenes[scene].cue).text, context)


## The choices a captain can actually take, with prices fixed and labels filled.
static func visible_choices(id: StringName, scene: StringName, context: Dictionary) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	var page: Dictionary = ENCOUNTERS[id].scenes[scene]
	for choice: Dictionary in page.choices:
		var cost := share_of(choice.share, context.gold) if choice.has("share") else int(choice.get("cost", 0))
		if cost > int(context.gold) or not matches(choice.get("when", {}), context):
			continue
		var label := VoyageDialogue.choice_label(page.cue, choice.id)
		var shown_choice := choice.merged({"cost": cost, "label": label.format({"cost": cost})}, true)
		if choice.has("reply"):
			shown_choice.line = VoyageDialogue.line(choice.reply).text
		shown.append(shown_choice)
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
