class_name PirateLogbook
extends CanvasLayer

const PirateTheme := preload("res://src/ui/PirateUITheme.gd")
const LegendaryCatalog := preload("res://src/ship/LegendaryShipCatalog.gd")
const CaptainProgress := preload("res://src/player/CaptainProgress.gd")

const PAGES: Array[StringName] = [&"cargo", &"journal", &"standing", &"fleet"]
const PAGE_LABELS := {
	&"journal": "JOURNAL",
	&"cargo": "INVENTORY",
	&"standing": "STANDING",
	&"fleet": "FLEET",
}
const ITEM_HINTS := {
	"harvest": "Kept for a recipe.",
	"treasure": "Kept for a quest.",
	"fish": "Sells at marked fishing docks.",
	"fishing_gear": "Used when you fish.",
	"quest": "Kept for a quest.",
	"consumable": "Your cook serves these to the crew.",
}
const QUEST_NAMES := {
	&"under_the_third_rib": "Under the Third Rib",
	&"a_light_at_leeward_grave": "A Light at Leeward Grave",
	&"the_quiet_nursery": "The Quiet Nursery",
	&"wreckage_and_whispers": "Wreckage and Whispers",
	&"letters_of_marque": "Letters of Marque",
	&"shipwrights_debt": "The Shipwright's Debt",
	&"ashes_of_the_brig": "Ashes of the Brig",
	&"kanes_debt_enforcement": "What the Ledger Owes",
	&"the_kings_seal": "The King's Seal",
	&"the_ledger_of_the_lost": "The Ledger of the Lost",
	&"kin_beneath_the_waves": "Kin Beneath the Waves",
	&"the_smugglers_toll": "The Smuggler's Toll",
	&"coldwaters_curse": "Coldwater's Curse",
	&"the_mourning_star": "The Mourning Star",
	&"captains_return": "Captain's Return",
	&"voss_convoy_duty": "The Crown's Due",
	&"vales_salvage_judgment": "Law of the Wreck",
	&"kanes_price_of_order": "The Price of Order",
	&"clean_hands_dirty_books": "Clean Hands, Dirty Books",
	&"powder_for_freedom": "Powder for Freedom",
	&"the_drowned_manifest": "The Drowned Manifest",
	&"the_crowns_horizon": "The Crown's Horizon",
	&"articles_of_freedom": "Articles of Freedom",
	&"the_open_ledger": "The Open Ledger",
	&"reef_rights_mediation": "The Water Remembers",
	&"black_gull_bounty": "Black Gull, Black Mark",
	&"nells_debt": "Nell's Debt",
	&"a_cooks_share": "A Cook's Share",
	&"nyxs_captains_oath": "A Captain's Oath",
	&"sallies_dock_remembers": "The Dock Remembers",
	&"hobbs_last_pardon": "The Last Pardon",
	&"quinces_straight_favor": "Crooked Chart, Straight Favor",
	&"the_open_cage": "The Open Cage",
	&"the_lost_reliquary": "The Lost Reliquary",
	&"a_bad_loan": "A Bad Loan",
	&"the_name_they_gave_us": "The Name They Gave Us",
	&"appraiser_escort": "Frosty Trade",
	&"ashcroft_loyalty": "Dreaded Ashcroft",
	&"clan_rite": "What the Tide Keeps",
	&"coates_second_chance": "A Second Chance",
	&"counterfeit_scrip": "Crooked Coin",
	&"crew_loyalty_mediation": "Two Flags Aboard",
	&"fish_spoil_run": "Before the Heat Turns",
	&"hobbs_old_colors": "Old Colors",
	&"ironsides_letter": "A Letter Without a Name",
	&"julians_second_note": "The Second Note",
	&"ledger_dye_run": "Look Before You Deliver",
	&"ledger_medicine_echo": "Same Chest, Higher Stakes",
	&"ledger_real_identity": "The Name Behind the Book",
	&"nursery_reef_nets": "Leave the Small Ones",
	&"perpetuas_vigil": "The Vigil Oil",
	&"quinces_honest_chart": "An Honest Chart",
	&"rival_informant": "A Tongue for Sale",
	&"rooke_supply_run": "Seasoned Stock",
	&"sallies_second_watch": "Second Watch",
	&"tems_true_name": "The Shell Token",
	&"the_bell_below": "The Bell Below",
	&"the_widows_keel": "The Widow's Keel",
}
const QUEST_STAGE_TEXT := {
	&"recover_case": "Dive under the blue sleeve east of Glass Sandbar.",
	&"surface_case": "Surface to read the courier's list.",
	&"return_receipts": "Take the receipts to Jocelyn at King's Quays in Port Royal.",
	&"tow_sailor": "Row a dinghy or launch to the flashing lantern at Leeward Grave. Tow the sailor east through the gap.",
	&"hear_sailors": "Find the rescued sailor at Wreckers' Landing in Tortuga.",
	&"cut_nets": "Dive below the three cork floats east of Tidewatch. Cut all three nets.",
	&"face_poacher": "Speak to the netter on the raft near the floats.",
	&"report_nursery": "Return to Ilo at Tidewatch with the news.",
	&"choose_patron": "Choose whether to back the Free Captains or the Crown Navy.",
	&"speak_to_shipwright": "Speak with Master Shipwright Eliza Rooke at Port Royal.",
	&"defeat_raider": "Defeat the hardwood raider threatening Rooke's yard.",
	&"return_to_shipwright": "Return the recovered hardwood to Eliza Rooke.",
	&"wreck_log": "Dive to the scorched brig on Port Royal's outer reef.",
	&"mara_return": "Bring the waterlogged crew-oath page back to Mara Vane.",
	&"oath_choice": "Tell Mara what the broken oath means to you.",
	&"commission_offer": "Meet your patron's contact and examine the Navy commission.",
	&"commission_choice": "Choose whether to surrender, burn, or show the commission to Mara.",
	&"mara_review": "Bring the commission to Mara Vane at Port Royal.",
	&"celeste_relic": "Bring the Skull Cove relic or Mansion sapphire to Celeste.",
	&"nyx_stance": "Decide how you will approach Nyx and the Mourning Star.",
	&"ilo_intro": "Hear Matriarch Ilo Tanoa's reef-steward challenge.",
	&"reef_watch_start": "Find the marked Tidewatch nursery reef.",
	&"reef_watch_cycle": "Leave the nursery reef untouched until midnight has passed.",
	&"navy_cannonball": "Recover the old Navy signal shot lodged in coral.",
	&"smuggler_bribe": "Answer the poacher's bribe in Clan waters.",
	&"ledger_intro": "Meet the Ledger in the Tortuga tavern.",
	&"ring_crate": "Collect the sealed Ring crate at Tortuga dock.",
	&"inspect_crate": "Decide whether to look inside the crate. Its manifest says very little.",
	&"resolve_crate": "Deliver the ceremonial goods to the chosen recipient.",
	&"coldwater_rumor": "Follow the lantern rumor beyond Isla Perdita.",
	&"kades_log": "Read Captain Kade's salt-warped log aboard the Sable Requiem.",
	&"wick_parley": "Return to Coldwater Cove at night and hear Wick.",
	&"shrine_hoard_choice": "Return the stolen Shrine-Hoard through Ilo, or keep it.",
	&"disable_mourning_star": "Disable Nyx Marrow's Mourning Star without sinking her.",
	&"confront_nyx": "Board the Mourning Star and confront Nyx.",
	&"nyx_resolution": "Settle the truth of the wreck with Nyx.",
	&"return_to_wreck": "Return to the first wreck, where Mara is waiting.",
	&"choose_identity": "Choose the name and flag you will carry into the Caribbean.",
	&"nell_debt_writ": "Recover Nell's indenture from the Navy debt office at Fortaleza.",
	&"nell_return": "Return the cancelled debt writ to Nell in Tortuga.",
	&"find_coop": "Find Coop Barrett among Isla Perdita's ruins.",
	&"coop_rations": "Share ship's rations or a fresh catch with Coop.",
	&"nyx_oath_token": "Recover Nyx's old captain's token from the first wreck.",
	&"nyx_return": "Offer Nyx a captain's place beside you, not beneath you.",
	&"sallie_medicine": "Recover the dockworkers' medicine parcel.",
	&"sallie_choice": "Return the medicine or sell the scarce parcel.",
	&"hobb_pardon": "Recover Hobb's unused Crown pardon.",
	&"hobb_choice": "Return the pardon or post it publicly.",
	&"quince_rigging": "Recover Quince's marked rigging crate.",
	&"quince_choice": "Choose a repair favor or unique sail mark.",
	&"coates_cell_key": "Recover the spare key to Tom Coates's cell.",
	&"coates_choice": "Free Tom or leave him to the Crown.",
	&"perpetua_reliquary": "Recover Sister Perpetua's lost reliquary.",
	&"perpetua_choice": "Return the reliquary or fence it.",
	&"julian_accounts": "Read the accounts behind Julian Kane's request.",
	&"julian_choice": "Enable Julian's bad loan or refuse it.",
	&"tem_colonial_chart": "Recover the colonial chart that slandered Tidewatch.",
	&"tem_choice": "Restore Tidewatch's name or archive both histories.",
	&"voss_briefing": "Hear Voss's terms at Fortaleza headquarters.",
	&"convoy_muster": "Meet the Resolute Ledger outside Fortaleza harbor.",
	&"convoy_arrival": "Stay with the Crown levy ship through Port Royal arrival.",
	&"vale_briefing": "Hear Vale's terms at Skull Cove headquarters.",
	&"salvage_evidence": "Inspect all three clues at the disputed Skull Cove wreck.",
	&"salvage_verdict": "Return to Vale and settle the two crews' claim.",
	&"kane_briefing": "Hear Kane's case at Mansion Isle headquarters.",
	&"ring_price_ledgers": "Recover matching price ledgers from three ports.",
	&"pricing_verdict": "Return to Kane and decide who profits from the scheme.",
	&"voss_customs_briefing": "Hear Voss's accusation inside Fortaleza customs house.",
	&"corrupt_customs_records": "Recover three records proving corruption under the Crown seal.",
	&"customs_verdict": "Return to Voss and decide whether the scandal becomes public.",
	&"vale_supply_briefing": "Hear Vale's plan for the Crown powder convoy.",
	&"navy_powder_ship": "Disable the HMS Resolute Ember on the Fortaleza–Port Royal lane.",
	&"powder_ship_fate": "Board the disabled supply ship and decide its fate.",
	&"kane_manifest_briefing": "Hear Kane's terms for the drowned insurance manifest.",
	&"drowned_manifest": "Dive below Mansion Isle's western shelf and recover the manifest.",
	&"manifest_verdict": "Return to Kane and decide who receives the exposed routes.",
	&"voss_corridor_briefing": "Hear Voss's plan for the Crown shipping corridor.",
	&"crown_signal_beacons": "Inspect the three signal posts on Fortaleza, Port Royal and Mansion Isle.",
	&"corridor_verdict": "Return to Voss and declare protected passage or a martial cordon.",
	&"vale_articles_briefing": "Hear Vale's proposal for a Free Captain accord.",
	&"captains_articles": "Gather marked articles from Tortuga, Skull Cove and Isla Perdita.",
	&"articles_verdict": "Return to Vale and define what Free Captain unity protects.",
	&"kane_charter_briefing": "Hear Kane's proposal for an archipelago trade charter.",
	&"port_charter_seals": "Recover the Port Royal, Mansion Isle and Tortuga charter seals.",
	&"charter_verdict": "Return to Kane and open the charter or grant a monopoly.",
	&"ilo_reef_briefing": "Hear Ilo's account of Tidewatch's disputed reef boundary.",
	&"anchor_stone": "Recover the carved anchor stone below Tidewatch's outer shelf.",
	&"reef_rights_verdict": "Return to Ilo and mediate the nursery reef boundary.",
	&"bounty_board": "Take Black Gull Marlow's contract from the Tortuga board.",
	&"black_gull": "Defeat Black Gull Marlow outside Fortaleza.",
	&"claim_bounty": "Return to Tortuga and claim the posted bounty.",
}
const FACTION_NAMES := {
	&"navy": "Crown Navy",
	&"pirates": "Free Captains",
	&"merchants": "Merchant Compact",
	&"islanders": "Islander Clans",
	&"smugglers": "Smugglers",
}
const MEMORY_NAMES := {
	&"storm_brig": "A voice in the storm called you Captain.",
	&"crew_oath": "Hands on a blade. Three voices: We swore.",
	&"navy_seal": "A Crown commission and black-sail oath belong to the same life.",
	&"flagship_and_crew": "The Mourning Star survived, and part of your crew sails with Nyx.",
	&"the_true_wreck": "Voss's grapeshot broke the mooring. You entered the storm to save the crew.",
}

const PAD_SCROLL := 120.0

var is_open := false
var current_page: StringName = &"journal"
var world: WorldGame
var root_control: Control
var page_title: Label
var body: RichTextLabel
var morality_gauge: ProgressBar
var tab_buttons: Dictionary = {}
var cargo_controls: HBoxContainer
var cargo_list: VBoxContainer
var cargo_detail: Label
var cargo_action: Button
var cargo_buttons: Dictionary = {}
var selected_cargo_item_id: String = ""
var _shown_goods: Array = []
var captain_panel: VBoxContainer
var captain_label: Label
var stat_buttons: Dictionary = {}
var _footer: Label
var _close_hint := ""
var _previous_mouse_mode := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	world = get_parent() as WorldGame
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("kenney_rpg_ui", true)
	_build_interface()
	hide()


## A talk can also start by itself, and must be seen.
func _process(_delta: float) -> void:
	if is_open and WorldMapUI.someone_talks(self):
		close()
	elif is_open:
		_follow_world()
		_update_footer()


## A payday, a catch or a finished errand changes the open page.
func _follow_world() -> void:
	var text := _build_page_text(current_page)
	if body.text != text:
		body.text = text
		morality_gauge.value = GameState.story_state.morality
		_refresh_captain_panel()
	if current_page != &"cargo" or _shown_goods == _get_goods():
		return
	var held := get_viewport().gui_get_focus_owner()
	var held_item: Variant = cargo_buttons.find_key(held)
	_refresh_cargo_controls()
	if held_item != null and cargo_buttons.has(held_item):
		(cargo_buttons[held_item] as Button).grab_focus()
	elif held_item != null or (held == cargo_action and not cargo_action.visible):
		(tab_buttons[current_page] as Button).grab_focus()


## What the list of goods shows of each one.
func _get_goods() -> Array:
	return GameState.get_inventory().items.map(func(stack) -> Array: return [stack.item_id, stack.quantity, _is_in_hand(stack.item_id)])


func _update_footer() -> void:
	var warning := GuidanceSystem.reading_warning(world)
	_footer.text = "%s close  •  %s" % [_close_hint, warning if warning else "Your log updates as the world changes"]
	_footer.modulate = Color("ff9271") if warning else Color.WHITE


func _close_keys() -> String:
	for event in InputMap.action_get_events(&"toggle_inventory"):
		if not (event is InputEventKey or event is InputEventMouseButton):
			continue
		# Settings stores physical keys. Built-in UI actions use logical keycodes.
		if event is InputEventKey and event.keycode == KEY_NONE:
			event = event.duplicate()
			event.keycode = event.physical_keycode
		if not InputBindings.is_panel_control(event):
			return "%s / ESC" % SettingsService.get_binding_text(&"toggle_inventory")
		break
	return "ESC"


func _input(event: InputEvent) -> void:
	# Use _input (not _unhandled_input): when the logbook is open its Controls
	# eat key events, so Esc/I never reach unhandled and the book could not close.
	if event is InputEventKey and event.echo:
		return
	# A ship is being named: its letters belong to the name.
	if not is_open and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if InputBindings.pressed_once(event, &"toggle_inventory") and (is_open or not (get_tree().paused or WorldMapUI.someone_talks(self))):
		# A remapped shortcut must not steal the active panel's own controls.
		var crew := get_node_or_null("../CrewDutySystem") as CrewDutySystem
		var crew_open := crew != null and crew.is_management_open()
		if (is_open or crew_open) and InputBindings.is_panel_control(event):
			return
		var chart := get_node_or_null("../WorldMap") as WorldMapUI
		if chart and chart.owns_click(event):
			return
		if event.is_action_pressed("ui_cancel") and (crew_open or (chart and chart.is_open)):
			return
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_pause")):
		close()
		get_viewport().set_input_as_handled()
	elif is_open and event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		get_viewport().set_input_as_handled()


## The D-pad presses that found no button to go to. They scroll the page, and must not
## open the chart or the crew over it.
func _shortcut_input(event: InputEvent) -> void:
	if not is_open or not event is InputEventJoypadButton:
		return
	if event.is_action_pressed("ui_down"):
		body.get_v_scroll_bar().value += PAD_SCROLL
	elif event.is_action_pressed("ui_up"):
		body.get_v_scroll_bar().value -= PAD_SCROLL
	get_viewport().set_input_as_handled()


func open() -> void:
	PolishAudio.play_page_turn()
	var crew := get_node_or_null("../CrewDutySystem") as CrewDutySystem
	if crew:
		crew.close_management()
	var chart := get_node_or_null("../WorldMap") as WorldMapUI
	if chart != null and chart.is_open:
		chart.close()
	_previous_mouse_mode = Input.MOUSE_MODE_CAPTURED if WorldMapUI.someone_talks(self) else Input.mouse_mode
	is_open = true
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	select_page(&"cargo")
	_close_hint = _close_keys()
	_update_footer()
	(tab_buttons[current_page] as Button).grab_focus()


func close() -> void:
	PolishAudio.play_page_turn()
	is_open = false
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if WorldMapUI.someone_talks(self) else _previous_mouse_mode


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func select_page(page_id: StringName) -> void:
	if page_id not in PAGES:
		return
	current_page = page_id
	page_title.text = PAGE_LABELS[page_id]
	body.text = _build_page_text(page_id)
	# The inventory page is all list, under a line or two of text.
	body.fit_content = page_id == &"cargo"
	body.size_flags_vertical = Control.SIZE_FILL if page_id == &"cargo" else Control.SIZE_EXPAND_FILL
	morality_gauge.visible = page_id == &"standing"
	cargo_controls.visible = page_id == &"cargo"
	captain_panel.visible = page_id == &"standing"
	_refresh_captain_panel()
	if morality_gauge.visible:
		morality_gauge.value = GameState.story_state.morality
	if cargo_controls.visible:
		_refresh_cargo_controls()
	for tab_id in tab_buttons:
		(tab_buttons[tab_id] as Button).set_pressed_no_signal(tab_id == page_id)
	if is_open:
		(tab_buttons[page_id] as Button).grab_focus()


func get_tab_count() -> int:
	return PAGES.size()


func get_page_text() -> String:
	return body.text if body else ""


func get_morality_value() -> int:
	return roundi(morality_gauge.value) if morality_gauge else 0


func get_cargo_entry_count() -> int:
	return cargo_buttons.size()


func get_cargo_action_label() -> String:
	return cargo_action.text if cargo_action else ""


func select_cargo_item(item_id: String) -> void:
	if not GameState.has_item(item_id):
		return
	selected_cargo_item_id = item_id
	var data := ItemDatabase.get_item(item_id)
	var item_name := String(data.get("name", item_id.capitalize()))
	var item_type := String(data.get("type", "unknown"))
	var details: Array[String] = [item_name, String(item_type).capitalize()]
	if data.has("heal"):
		details.append("Restores %d health" % int(data["heal"]))
	if data.has("damage"):
		details.append("Damage: %d" % int(data["damage"]))
	var value := int(data.get("base_price", data.get("value", 0)))
	if value > 0:
		details.append("Base value: %dg" % value)
	cargo_action.show()
	cargo_action.disabled = false
	if item_type == "weapon":
		cargo_action.disabled = _is_in_hand(item_id)
		cargo_action.text = "EQUIPPED" if cargo_action.disabled else "EQUIP"
	elif item_type == "consumable" and data.has("heal"):
		cargo_action.text = "USE"
	else:
		cargo_action.hide()
		details.append("Sells at market stalls." if MarketStallCatalog._may_sell(item_id) else String(ITEM_HINTS.get(item_type, "")))
	cargo_detail.text = "\n".join(details)
	# The detail button can sit below the selected row. Geometry alone leads to the tabs.
	cargo_action.focus_neighbor_left = NodePath()
	for cargo_id in cargo_buttons:
		var button := cargo_buttons[cargo_id] as Button
		button.set_pressed_no_signal(cargo_id == item_id)
		button.focus_neighbor_right = NodePath()
		if cargo_id == item_id and cargo_action.visible and not cargo_action.disabled:
			button.focus_neighbor_right = button.get_path_to(cargo_action)
			cargo_action.focus_neighbor_left = cargo_action.get_path_to(button)


func _is_in_hand(item_id: String) -> bool:
	var player := GameState.player_ref as Player
	return player != null and player.animation_controller.weapon_mode != &"unarmed" \
		and String(player.get_equipped_weapon_id()) == item_id


func activate_selected_cargo_item() -> bool:
	if selected_cargo_item_id.is_empty() or not GameState.has_item(selected_cargo_item_id):
		return false
	var data := ItemDatabase.get_item(selected_cargo_item_id)
	var player := GameState.player_ref as Player
	if player == null:
		return false
	var result := ""
	match String(data.get("type", "")):
		"consumable":
			var heal_amount := int(data.get("heal", 0))
			if heal_amount <= 0:
				return false
			if player.stats.current_hp >= player.stats.max_hp:
				select_cargo_item(selected_cargo_item_id)
				cargo_detail.text += "\nYou are already at full health."
				return false
			player.heal(heal_amount)
			GameState.remove_item(selected_cargo_item_id, 1)
			result = "\nHealth %d / %d" % [player.stats.current_hp, player.stats.max_hp]
		"weapon":
			if not player.equip_weapon(selected_cargo_item_id):
				select_cargo_item(selected_cargo_item_id)
				cargo_detail.text += "\nYou can't hold this one."
				return false
		_:
			return false
	body.text = _cargo_text()
	_refresh_cargo_controls()
	cargo_detail.text += result
	# The last one is used up, and its button with it.
	if not cargo_action.visible:
		(tab_buttons[current_page] as Button).grab_focus()
	return true


func _build_interface() -> void:
	root_control = Control.new()
	root_control.name = "LogbookRoot"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PirateTheme.apply(root_control)
	add_child(root_control)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.008, 0.02, 0.03, 0.89)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.name = "LogbookPanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.add_child(panel)

	var margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		margin.add_theme_constant_override("margin_%s" % _side_name(side), 26)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := Label.new()
	title.text = "CAPTAIN'S LOG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 31)
	title.add_theme_color_override("font_color", PirateTheme.GOLD)
	column.add_child(title)
	var dismiss := Button.new()
	dismiss.name = "CloseLog"
	dismiss.text = "Close"
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.pressed.connect(close)
	root_control.add_child(dismiss)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for page_id in PAGES:
		var button := Button.new()
		button.text = PAGE_LABELS[page_id]
		button.toggle_mode = true
		button.add_theme_color_override("font_pressed_color", PirateTheme.INK)
		button.add_theme_color_override("font_hover_pressed_color", PirateTheme.INK)
		button.custom_minimum_size = Vector2(170.0, 44.0)
		button.pressed.connect(select_page.bind(page_id))
		tabs.add_child(button)
		tab_buttons[page_id] = button

	page_title = Label.new()
	page_title.add_theme_font_size_override("font_size", 23)
	page_title.add_theme_color_override("font_color", PirateTheme.GOLD)
	column.add_child(page_title)

	column.add_child(_build_captain_panel())

	morality_gauge = ProgressBar.new()
	morality_gauge.name = "MoralityGauge"
	morality_gauge.min_value = -100.0
	morality_gauge.max_value = 100.0
	morality_gauge.custom_minimum_size = Vector2(0.0, 30.0)
	morality_gauge.show_percentage = false
	# Blue bar art: this is the DREADED-to-VIRTUOUS slider, not a health bar.
	morality_gauge.add_theme_stylebox_override("fill", PirateTheme.bar_fill_style(PirateTheme.BREATH_BAR_TEXTURE))
	column.add_child(morality_gauge)

	body = RichTextLabel.new()
	body.name = "PageBody"
	body.fit_content = false
	body.scroll_active = true
	body.bbcode_enabled = false
	body.add_theme_font_size_override("normal_font_size", 18)
	body.add_theme_color_override("default_color", PirateTheme.PARCHMENT)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	cargo_controls = HBoxContainer.new()
	cargo_controls.name = "CargoControls"
	cargo_controls.custom_minimum_size = Vector2(0.0, 150.0)
	cargo_controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cargo_controls.add_theme_constant_override("separation", 14)
	column.add_child(cargo_controls)
	var cargo_scroll := ScrollContainer.new()
	cargo_scroll.custom_minimum_size = Vector2(440.0, 150.0)
	cargo_scroll.follow_focus = true
	cargo_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cargo_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cargo_controls.add_child(cargo_scroll)
	cargo_list = VBoxContainer.new()
	cargo_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cargo_list.add_theme_constant_override("separation", 5)
	cargo_list.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cargo_scroll.add_child(cargo_list)
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(310.0, 150.0)
	detail_panel.add_theme_stylebox_override("panel", PirateTheme.inset_style())
	cargo_controls.add_child(detail_panel)
	var detail_column := VBoxContainer.new()
	detail_panel.add_child(detail_column)
	cargo_detail = Label.new()
	cargo_detail.text = "Pick an item to see what it does."
	cargo_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cargo_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_column.add_child(cargo_detail)
	cargo_action = Button.new()
	cargo_action.hide()
	cargo_action.pressed.connect(activate_selected_cargo_item)
	detail_column.add_child(cargo_action)

	_footer = Label.new()
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.add_theme_font_size_override("font_size", 15)
	column.add_child(_footer)
	cargo_controls.hide()
	# Keep item and action side by side so controller navigation stays consistent.
	var fit := func() -> void:
		var compact := root_control.size.x < 1080 or root_control.size.y < 610
		var inset := Vector2(10, 8) if compact else Vector2(120, 48)
		dismiss.add_theme_font_size_override("font_size", 14 if compact else 16)
		dismiss.position = Vector2(root_control.size.x - inset.x - 108, inset.y + (6 if compact else 24))
		dismiss.size = Vector2(92, 36)
		panel.offset_left = inset.x
		panel.offset_right = -inset.x
		panel.offset_top = inset.y
		panel.offset_bottom = -inset.y
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			margin.add_theme_constant_override("margin_%s" % _side_name(side), 4 if compact else 26)
		column.add_theme_constant_override("separation", 4 if compact else 12)
		title.add_theme_font_size_override("font_size", 20 if compact else 31)
		page_title.visible = not compact
		tabs.add_theme_constant_override("separation", 5 if compact else 10)
		for button: Button in tab_buttons.values():
			button.custom_minimum_size = Vector2.ZERO if compact else Vector2(170, 44)
			button.add_theme_font_size_override("font_size", 14 if compact else 16)
		for stat: Button in stat_buttons.values():
			stat.add_theme_font_size_override("font_size", 12 if compact else 15)
		cargo_scroll.custom_minimum_size = Vector2(0, 130) if compact else Vector2(440, 150)
		detail_panel.custom_minimum_size = Vector2(216, 130) if compact else Vector2(310, 150)
		cargo_detail.add_theme_font_size_override("font_size", 14 if compact else 16)
	root_control.resized.connect(fit)
	fit.call()


func _build_captain_panel() -> VBoxContainer:
	captain_panel = VBoxContainer.new()
	captain_panel.name = "CaptainPanel"
	captain_label = Label.new()
	captain_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	captain_panel.add_child(captain_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	captain_panel.add_child(row)
	for stat: StringName in CaptainProgress.STATS:
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 15)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_spend_point.bind(stat))
		row.add_child(button)
		stat_buttons[stat] = button
	return captain_panel


func _spend_point(stat: StringName) -> void:
	if CaptainProgress.spend_point(stat):
		PolishAudio.play_ui_click()
	_refresh_captain_panel()


func _refresh_captain_panel() -> void:
	var points := CaptainProgress.points_left()
	captain_label.text = "CAPTAIN LEVEL %d  •  %d / %d XP  •  POINTS TO SPEND: %d" % [GameState.player_level, GameState.player_xp, CaptainProgress.xp_for_level(GameState.player_level + 1), points]
	for stat: StringName in stat_buttons:
		var info: Dictionary = CaptainProgress.STATS[stat]
		var rank := CaptainProgress.get_rank(stat)
		var button := stat_buttons[stat] as Button
		button.text = "%s  %d/%d\n%s" % [info.name, rank, CaptainProgress.MAX_RANK, info.effect]
		button.disabled = points <= 0 or rank >= CaptainProgress.MAX_RANK


func _build_page_text(page_id: StringName) -> String:
	match page_id:
		&"journal": return _journal_text()
		&"cargo": return _cargo_text()
		&"standing": return _standing_text()
		&"fleet": return _fleet_text()
	return ""


func _quest_title(id: StringName) -> String:
	if QUEST_NAMES.has(id):
		return QUEST_NAMES[id]
	var manager := world.get_node_or_null("QuestManager") as QuestManager if world else null
	var quest := manager.get_quest_data(id) if manager else null
	return quest.title if quest and not quest.title.is_empty() else String(id).capitalize()


func _stage_description(quest_id: StringName, stage: StringName) -> String:
	if stage == &"nursery_nets":
		return "Cut the three shore stakes southeast of Ilo (%d/3)." % int(GameState.story_state.get_flag(&"nursery_nets_destroyed", 0))
	if stage == &"resolve_crate" and world and world.faction_quest_director:
		return world.faction_quest_director.get_crate_task()
	if QUEST_STAGE_TEXT.has(stage):
		return QUEST_STAGE_TEXT[stage]
	if LongVisionDirector.STAGE_HINTS.has(stage):
		return LongVisionDirector.STAGE_HINTS[stage]
	var manager := world.get_node_or_null("QuestManager") as QuestManager if world else null
	var data := manager.get_quest_data(quest_id) if manager else null
	if data:
		for objective in data.objectives:
			if objective.target_id == String(stage) and not objective.description.is_empty():
				return objective.description
		for catalogue in [ResidentQuestDirector.RESIDENT_QUESTS, ResidentQuestDirector.GRADUATION_QUESTS]:
			for island in catalogue:
				var job: Dictionary = catalogue[island]
				if job.quest_id != quest_id:
					continue
				var place := IslandBiomeCatalog.shown_name(island)
				if stage == job.target:
					return "%s Find the %s on %s." % [data.description, String(job.target).split("_", true, 1)[1].replace("_", " "), place]
				return "Speak to %s on %s." % [job.resident, place]
		if not data.description.is_empty():
			return data.description
	return String(stage).capitalize()


## Reconstruct the two branches from saved decisions. Old saves without a
## recorded choice keep their plain quest title.
func _coastal_outcome(id: StringName) -> String:
	match id:
		&"under_the_third_rib":
			match GameState.story_state.get_flag(&"quays_receipts", ""):
				"posted": return "I posted the list. The Navy now patrols King's Quays."
				"quiet": return "I kept the list quiet. Jocelyn's pilot offers free passage to Glass Sandbar."
		&"the_quiet_nursery":
			match GameState.story_state.get_flag(&"nursery_netters_fate", ""):
				"spared": return "I let the netter go. He named the Ring's factor."
				"seized": return "I seized the nets. The buyer is still unknown."
	return ""


func _journal_text() -> String:
	var lines: Array[String] = []
	var warning := preload("res://src/turf/DistrictWatch.gd").warning()
	var missing := String(GameState.story_state.get_flag(&"haven_rescue_lead", ""))
	if not missing.is_empty():
		lines.append("BRING THEM HOME • %s crew. Sail within 70 m of a trading brig for 20 seconds and escort it into Port Royal or Mansion Isle." % missing.capitalize())
	if warning != &"":
		lines.append("DEFEND %s • E at your mast before midnight. A fit first captain covers for you. Only income is at risk." % String(TurfCatalog.DISTRICTS[warning].name).to_upper())
	var earned_title := String(GameState.story_state.get_flag(&"captains_log_title", ""))
	if not earned_title.is_empty():
		lines.append("TITLE — %s" % earned_title.to_upper())
		lines.append("")
	lines.append("ACTIVE WORK")
	if GameState.campaign_state.quest_stages.is_empty():
		lines.append("No faction contract is active. Follow Mara's lead or speak with a mentor.")
	else:
		for quest_value in GameState.campaign_state.quest_stages.keys():
			var quest_id := StringName(quest_value)
			var stage := GameState.campaign_state.get_quest_stage(quest_id)
			lines.append("• %s" % _quest_title(quest_id))
			lines.append("  %s" % _stage_description(quest_id, stage))
			if stage == &"cut_nets":
				lines.append("  %d of 3 nets cut" % GameState.campaign_state.get_quest_objective_progress(quest_id, 0))
	if not GameState.campaign_state.completed_quests.is_empty():
		lines.append("")
		lines.append("COMPLETED WORK")
		for completed_value in GameState.campaign_state.completed_quests:
			var completed_id := StringName(completed_value)
			lines.append("• %s" % _quest_title(completed_id))
			var outcome := _coastal_outcome(completed_id)
			if not outcome.is_empty():
				lines.append("  " + outcome)
	var captains := preload("res://src/ship/CaptainLedger.gd").journal()
	lines.append_array(preload("res://src/ship/VoyageJournal.gd").current())
	if not captains.is_empty():
		lines.append("CAPTAINS AT SEA")
		lines.append_array(captains)
	var contract_id := String(GameState.story_state.get_flag(&"rotating_contract_active", ""))
	if not contract_id.is_empty():
		var posting := RotatingContractSystem.Catalog.get_contract(StringName(contract_id))
		lines.append("")
		lines.append("HARBOR POSTING")
		lines.append("• %s — %d/%d" % [posting.get("title", contract_id), RotatingContractSystem.get_progress(), int(posting.get("amount", 1))])
	var met := int(GameState.story_state.get_flag(LandEncounterCatalog.COUNT_FLAG, 0))
	if met > 0:
		var last_met := StringName(GameState.story_state.get_flag(LandEncounterCatalog.MET_FLAG, &""))
		lines.append("")
		lines.append("ON THE STREET")
		lines.append("• %d met ashore — last: %s" % [met, LandEncounterCatalog.ENCOUNTERS.get(last_met, {}).get("title", "nobody you'd name")])
	var has_pr := bool(GameState.story_state.get_flag(&"safehouse_port_royal", false)) or GameState.campaign_state.is_quest_complete(&"shipwrights_debt")
	var has_tg := bool(GameState.story_state.get_flag(&"safehouse_tortuga", false)) or GameState.campaign_state.is_quest_complete(&"the_smugglers_toll")
	if has_pr or has_tg:
		lines.append("")
		lines.append("PROPERTY")
		if has_pr:
			lines.append("• Port Royal loft  •  stash %dG" % int(GameState.story_state.get_flag(&"safehouse_stash_gold", 0)))
		if has_tg:
			lines.append("• Tortuga loft  •  stash %dG" % int(GameState.story_state.get_flag(&"safehouse_tortuga_stash", 0)))
	lines.append("")
	lines.append("MEMORIES RECOVERED")
	if GameState.story_state.unlocked_memories.is_empty():
		lines.append("The wreck left only salt, splinters, and silence.")
	else:
		for memory_id in GameState.story_state.unlocked_memories:
			lines.append("• %s" % MEMORY_NAMES.get(memory_id, String(memory_id).capitalize()))
	lines.append("")
	lines.append("LESSONS: %d complete%s" % [GameState.campaign_state.completed_lessons.size(), " — onboarding complete" if GameState.campaign_state.onboarding_complete else ""])
	return "\n".join(lines)


func _cargo_text() -> String:
	var text := "GOLD: %d   •   %s" % [GameState.gold, ShipStats.hold_label()]
	return text + "\nYou are carrying nothing yet." if GameState.get_inventory().items.is_empty() else text


func _refresh_cargo_controls() -> void:
	cargo_action.focus_neighbor_left = NodePath()
	for child in cargo_list.get_children():
		child.queue_free()
	cargo_buttons.clear()
	_shown_goods = _get_goods()
	var stacks: Array = GameState.get_inventory().items
	for stack in stacks:
		var data := ItemDatabase.get_item(stack.item_id)
		var button := Button.new()
		var value := int(data.get("base_price", data.get("value", 0)))
		button.text = "%s  x%d%s%s" % [String(data.get("name", stack.item_id.capitalize())), stack.quantity,
			"  •  %dg each" % value if value > 0 else "", "  •  EQUIPPED" if _is_in_hand(stack.item_id) else ""]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		button.icon = ItemDatabase.get_item_icon(stack.item_id)
		button.add_theme_constant_override("icon_max_width", 36)
		button.pressed.connect(select_cargo_item.bind(stack.item_id))
		cargo_list.add_child(button)
		cargo_buttons[stack.item_id] = button
	if not cargo_buttons.has(selected_cargo_item_id):
		selected_cargo_item_id = "" if stacks.is_empty() else stacks[0].item_id
	if selected_cargo_item_id.is_empty():
		cargo_detail.text = "Your hold is empty."
		cargo_action.hide()
	else:
		select_cargo_item(selected_cargo_item_id)


func _standing_text() -> String:
	var morality: int = GameState.story_state.morality
	var lines: Array[String] = [
		"MORALITY: %+d  •  %s" % [morality, String(GameState.story_state.get_morality_tier()).to_upper()],
		"CROWN HEAT: %d/100  •  %s" % [GameState.campaign_state.navy_heat, String(GameState.campaign_state.get_navy_heat_tier()).to_upper()],
		"DREADED  <--------------------|-------------------->  VIRTUOUS",
		"",
		"FACTION REPUTATION",
	]
	for faction_id in GameState.campaign_state.FACTION_IDS:
		var value := GameState.campaign_state.get_reputation(faction_id)
		var tier := GameState.campaign_state.get_reputation_tier(faction_id)
		lines.append("• %-18s  %+d  [%s]" % [FACTION_NAMES.get(faction_id, String(faction_id).capitalize()), value, String(tier).to_upper()])
	lines.append("")
	lines.append("Morality describes who you are. Reputation describes what each faction thinks of you.")
	return "\n".join(lines)


func _fleet_text() -> String:
	var lines: Array[String] = []
	var temporary: bool = world and is_instance_valid(world.commandeered_prize) and world.player_ship == world.commandeered_prize
	if temporary:
		lines.append("• %s  [ACTIVE]" % world.commandeered_prize.ship_name)
		lines.append("  Hull: %d  •  Deliver to Rooke to register" % world.commandeered_prize.stats.current_hp)
		lines.append("")
	lines.append("OWNED VESSELS")
	for ship_id in GameState.campaign_state.get_owned_fleet_ship_ids():
		var label := "Starter Sloop"
		if ship_id != &"starter_sloop":
			var definition := LegendaryCatalog.get_ship(ship_id)
			label = String(definition.get("ship_name", String(ship_id).capitalize()))
		var record := GameState.campaign_state.get_fleet_ship_record(ship_id)
		var custom_name := String(record.get("custom_name", ""))
		if not custom_name.is_empty():
			label = "%s — %s" % [custom_name, label]
		var active: bool = GameState.campaign_state.active_prize_ship == ship_id or (ship_id == &"starter_sloop" and GameState.campaign_state.active_prize_ship == &"")
		var hull := int(record.get("current_hp", -1))
		active = active and not temporary
		if world:
			hull = world.fleet_hull(ship_id, hull)
		lines.append("• %s%s" % [label, "  [ACTIVE]" if active else ""])
		lines.append("  Hull: %s  •  Modules: %d" % ["uninspected" if hull < 0 else str(hull), GameState.campaign_state.get_fleet_ship_modules(ship_id).size()])
	lines.append("")
	if world and world.crew_duty_system and world.crew_duty_system.has_method("get_roster_text"):
		lines.append(world.crew_duty_system.get_roster_text())
		lines.append("")
	lines.append("Store, retrieve, repair, rename, and upgrade vessels at Rooke's Fleet Anchorage in Port Royal.")
	return "\n".join(lines)


func _side_name(side: Side) -> String:
	match side:
		SIDE_LEFT: return "left"
		SIDE_TOP: return "top"
		SIDE_RIGHT: return "right"
	return "bottom"
