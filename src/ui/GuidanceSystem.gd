class_name GuidanceSystem
extends Node
## Single source of truth for beta focus: primary objective, interact prompt,
## and waypoint target. Keeps the opening spine from losing to sandbox noise.

const WorldLabels := preload("res://src/ui/WorldLabels.gd")
const BOARD_RANGE := 15.0
const INTERACT_RANGE := 4.0
## Main-line directors that know the next step, before their quest is accepted and after.
const MAIN_LINE_DIRECTORS: Array[String] = [
	"memory_quest_director", "kings_seal_director", "ledger_lost_director", "final_story_director",
]

var world: WorldGame
var interact_prompt: Label3D
var labels: WorldLabels
var last_prompt_text: String = ""
var offers_passer_by := false
var last_waypoint := Vector3.ZERO


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	interact_prompt = Label3D.new()
	interact_prompt.name = "WorldInteractPrompt"
	interact_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	interact_prompt.no_depth_test = true
	interact_prompt.font_size = 36
	interact_prompt.outline_size = 10
	interact_prompt.modulate = Color(1.0, 0.86, 0.35)
	interact_prompt.visible = false
	world.add_child(interact_prompt)
	labels = WorldLabels.new()
	world.add_child(labels)
	labels.setup(world)
	labels.hud.append(world.get_node("AlphaHUD/SafeArea/Panel"))
	labels.hud.append(world.get_node("NavigationHUD/NavStrip"))
	labels.hud.append(world.get_node("AlphaHUD/Toast"))
	labels.captain = world.player


func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world.player):
		return
	_update_interact_prompt()
	last_waypoint = get_waypoint_world()


func get_objective_bundle() -> Dictionary:
	## Priority: urgent sailing overlays (prize delivery, kraken, nearby legend,
	## sea encounter) > opening story > campaign spine > side directors >
	## generic sail > swimming > board ship.
	if world == null:
		return {"objective": "", "status": "", "tier": &"none"}

	# A paid offer can own Interact even with the pier behind the camera.
	var rod := world.get_nearby_fishing_activity()
	if rod and rod.get_state() == &"offer" and rod.can_interact():
		return {"objective": rod.get_objective_text(), "status": rod.get_status_text(), "tier": &"fishing"}
	var overlay := _urgent_sailing_overlay()
	if not overlay.is_empty():
		return overlay
	if world.player_aboard and world.can_land_at_port_royal():
		return _sail_bundle("PORT ROYAL", "E moor and take launch to pier", "", &"sailing")
	if world.player_aboard and world.haven_launch_dock():
		return _sail_bundle("SKULL COVE", "E moor and take launch to pier", "", &"sailing")
	var course := _course_guidance()
	if not course.is_empty():
		return course

	# A lesson the player actively opened outranks the opening objective —
	# "mentors don't steal the opening" is about passive proximity, not a
	# dialogue the player chose to start.
	if world.mentor_director and bool(world.mentor_director.get("dialogue_open")) \
			and world.mentor_director.has_method("get_objective_text"):
		return {
			"objective": world.mentor_director.get_objective_text(),
			"status": world.mentor_director.get_status_text(),
			"tier": &"mentor",
		}

	if world.land_encounter_director and world.land_encounter_director.is_active():
		return {
			"objective": world.land_encounter_director.get_objective_text(),
			"status": world.land_encounter_director.get_status_text(),
			"tier": &"side",
		}

	if world.turf_director and world.turf_director.is_fighting():
		return {
			"objective": world.turf_director.fight.objective_text(),
			"status": world.turf_director.fight.status_text(),
			"tier": &"side",
		}

	var story := world.story_director
	if story and story.has_method("is_story_active") and story.is_story_active():
		return {
			"objective": story.get_objective_text(),
			"status": story.get_status_text(),
			"tier": &"story",
		}

	var water := _water_guidance()
	if not water.is_empty():
		return water
	if world.dinghy_director and world.dinghy_director.aboard_dinghy:
		return {"objective": "ROW THE DINGHY", "status": world.dinghy_director.get_status_text(), "tier": &"side"}
	if world.player_aboard and world.player_ship.is_anchored:
		var ship := world.player_ship
		if ship.breach_count > 0 or ship.flood_level > 0 or ship.get_fire_intensity() > 0:
			return {"objective": "DAMAGE CONTROL", "status": "At anchor  •  Hull %d/%d" % [ship.stats.current_hp, ship.stats.max_hp], "tier": &"sailing"}
		return {"objective": "AT ANCHOR", "status": "Hull %d/%d  •  E launch dinghy  •  X weigh anchor" % [ship.stats.current_hp, ship.stats.max_hp], "tier": &"sailing"}
	var campaign := world.campaign_director
	if campaign and campaign.has_method("is_campaign_active") and campaign.is_campaign_active():
		return {
			"objective": campaign.get_objective_text(),
			"status": _campaign_status(campaign),
			"tier": &"campaign",
		}

	if _crew_at_ship():
		return {"objective": "TWO FLAGS ABOARD", "status": "E hear Nell and Coop  •  [Esc] to put it off", "tier": &"side"}
	if not world.player_aboard and world.player.has_method("is_in_water") and world.player.is_in_water():
		return {
			"objective": "SWIM TO SHORE OR YOUR SHIP",
			"status": _swim_controls(),
			"tier": &"swim",
		}

	# Post-spine optional content only after opening is complete.
	if GameState.story_state.get_flag(&"opening_complete", false):
		for director_name in [
			"memory_quest_director", "kings_seal_director", "ledger_lost_director",
			"faction_work_director", "side_story_director", "long_vision_director", "faction_quest_director", "faction_chain_director",
			"faction_territory_director", "faction_leader_director", "crew_recruitment_director",
			"resident_quest_director", "tortuga_hub_director", "final_story_director",
			"coldwater_curse_director", "treasure_director", "safehouse_director",
			"fort_capture_director", "pirate_hunter_director", "pirate_haven_director", "myth_director",
			"justice_director", "perdita_skeleton_director",
		]:
			var director = world.get(director_name)
			if director == null:
				continue
			var active := false
			if director.has_method("is_active"):
				active = director.is_active()
			elif director.has_method("is_memory_quest_active"):
				active = director.is_memory_quest_active()
			elif director.has_method("is_kings_seal_active"):
				active = director.is_kings_seal_active()
			elif director.has_method("is_ledger_lost_active"):
				active = director.is_ledger_lost_active()
			elif director.has_method("is_faction_story_active"):
				active = director.is_faction_story_active()
			if not active:
				continue
			var objective := ""
			if director.has_method("get_objective_text"):
				objective = String(director.get_objective_text())
			if objective.is_empty():
				continue
			var status := ""
			if director.has_method("get_status_text"):
				status = String(director.get_status_text())
			return {
				"objective": objective,
				"status": status,
				"tier": &"side",
			}
		if world.mentor_director and world.mentor_director.has_method("is_tutorial_active") and world.mentor_director.is_tutorial_active():
			return {
				"objective": world.mentor_director.get_objective_text(),
				"status": world.mentor_director.get_status_text(),
				"tier": &"mentor",
			}
		var fishing = world.get_active_fishing_activity()
		if fishing and fishing.is_active():
			return {
				"objective": fishing.get_objective_text(),
				"status": fishing.get_status_text(),
				"tier": &"fishing",
			}
		var posting := _active_contract_bundle()
		if not posting.is_empty():
			return posting

	if world.player_aboard and is_instance_valid(world.player_ship):
		var wanted: Dictionary = load("res://src/sandbox/WantedHourCatalog.gd").next_move()
		if not wanted.is_empty():
			return _sail_bundle(String(wanted.objective), "E leave", String(wanted.status), &"wanted")
		var haul: Dictionary = load("res://src/economy/MarketStallCatalog.gd").sail_objective()
		if not haul.is_empty() and GameState.story_state.get_flag(&"opening_complete", false):
			return _sail_bundle(String(haul.objective), "E leave", String(haul.status), &"trade")
		var heading := _main_quest_pointer()
		if heading:
			return _sail_bundle(heading.get_offer_objective(), "E leave", heading.get_status_text(), &"side")
		return _generic_sail_bundle()

	var next_step := _main_quest_pointer()
	if next_step:
		return {"objective": next_step.get_offer_objective(), "status": next_step.get_status_text(), "tier": &"side"}

	var nearby_prize = world.get_nearest_legendary_prize(95.0)
	if nearby_prize and not world.player_aboard and not bool(nearby_prize.is_captured):
		var dist := world.player.global_position.distance_to(nearby_prize.global_position)
		return {
			"objective": "LEGENDARY PRIZE — %s" % String(nearby_prize.ship_name).to_upper(),
			"status": "%s  •  %.0f m" % [nearby_prize.get_capture_status_text(), dist],
			"tier": &"prize",
		}

	if not world.player_aboard and is_instance_valid(world.player_ship):
		var distance := world.player.global_position.distance_to(world.player_ship.global_position)
		if distance <= BOARD_RANGE:
			var boat := world.get_boat_taking_interact()
			if boat:
				return {
					"objective": "BOARD YOUR SHIP",
					"status": "Leave the %s behind, then E board" % boat.to_lower(),
					"tier": &"board",
				}
			return {
				"objective": "BOARD YOUR SHIP",
				"status": "E board now (%.0f m)  •  W raise sail once aboard" % distance,
				"tier": &"board",
			}
		return {
			"objective": "REACH YOUR SHIP",
			"status": "Take a boat or swim to the compass marker  •  E board within %.0f m" % BOARD_RANGE,
			"tier": &"travel",
		}

	return {"objective": "", "status": "", "tier": &"none"}


func _course_guidance() -> Dictionary:
	if world.player_aboard and world.sandbox_toys_director and world.sandbox_toys_director.course and not world.player_ship.is_anchored:
		return world.sandbox_toys_director.course.guidance()
	return {}


## A dive and a drifting signal can overlap. Both the compass and the
## instruction strip must follow the same objective while off the ship.
func _water_guidance() -> Dictionary:
	if world.coastal_director:
		var coastal: Dictionary = world.coastal_director.guidance()
		if not coastal.is_empty():
			match world.voyage_chart.sync(world):
				&"Anchor": coastal.status += "  •  E launch dinghy  •  X weigh anchor"
				&"Helm": coastal.status += "  •  E leave ship"
			return coastal
	if not world.player_aboard and world.sea_encounter_director:
		return world.sea_encounter_director.guidance()
	return {}


func get_waypoint_world() -> Vector3:
	if world == null or not is_instance_valid(world.player):
		return Vector3.ZERO
	if world.land_encounter_director and world.land_encounter_director.is_active() and _urgent_sailing_overlay().is_empty():
		return world.land_encounter_director.get_guidance_target()
	if world.turf_director and world.turf_director.is_fighting():
		return world.turf_director.fight.target_position()
	if world.kraken_sight_director and world.kraken_sight_director.has_method("is_active") \
			and world.kraken_sight_director.is_active() \
			and world.kraken_sight_director.has_method("get_guidance_target"):
		return world.kraken_sight_director.get_guidance_target()
	if world.player_aboard and world.sea_encounter_director and world.sea_encounter_director.get_active_encounter_id() != &"":
		if world.get_prize_delivery_status().is_empty() and not world.get_nearest_legendary_prize(140.0):
			if _passing_signal() and world.sea_encounter_director.guidance().is_empty():
				return _water_guidance().get("position", world.sea_encounter_director.target())
			return world.sea_encounter_director.target()
	var course := _course_guidance()
	if not course.is_empty():
		return course.position
	var story := world.story_director
	if story and story.has_method("is_story_active") and story.is_story_active() and story.has_method("get_guidance_target"):
		var target: Vector3 = story.get_guidance_target()
		if target != Vector3.ZERO:
			return target
	var water := _water_guidance()
	if not water.is_empty():
		return water.position
	if not world.player_aboard and world.sea_encounter_director and world.sea_encounter_director.get_active_encounter_id() != &"":
		# Other encounters have a world prop but no recovery instructions.
		return world.sea_encounter_director.target()
	var campaign := world.campaign_director
	if campaign and campaign.has_method("is_campaign_active") and campaign.is_campaign_active() and campaign.has_method("get_guidance_target"):
		var camp_target: Vector3 = campaign.get_guidance_target()
		if camp_target != Vector3.ZERO:
			return camp_target
	var nearby_prize = world.get_nearest_legendary_prize(140.0)
	if nearby_prize and not bool(nearby_prize.get("is_captured")):
		var origin := world.player_ship.global_position if world.player_aboard else world.player.global_position
		if origin.distance_to(nearby_prize.global_position) <= 140.0:
			return nearby_prize.global_position + Vector3.UP * 3.0
	if GameState.story_state.get_flag(&"opening_complete", false):
		for director_name in MAIN_LINE_DIRECTORS:
			var director = world.get(director_name)
			var step_target: Vector3 = director.get_guidance_target() if director != null else Vector3.ZERO
			if step_target != Vector3.ZERO:
				return step_target
	if not world.player_aboard and is_instance_valid(world.player_ship):
		return world.player_ship.global_position + Vector3.UP * 2.0
	return Vector3.ZERO


func _crew_at_ship() -> bool:
	return world.long_vision_director and world.long_vision_director.can_hear_crew() and not world.is_key_taken_before(world.long_vision_director)


func get_best_interact() -> Dictionary:
	## Returns {text, position} for the single world prompt, or empty.
	if world == null or world.voyage_chart.sync(world) not in [&"Shore", &"Swim", &"Dive"]:
		return {}
	var player_pos := world.player.global_position
	var candidates: Array[Dictionary] = []
	if _crew_at_ship():
		candidates.append({"priority": 90, "text": "E  HEAR NELL AND COOP", "position": player_pos + Vector3.UP * 2.0})
	if world.can_board_at_haven():
		candidates.append({"priority": 60, "text": "E  TAKE LAUNCH TO SHIP", "position": player_pos + Vector3.UP * 2.0})
	if world.dinghy_director and world.dinghy_director.can_board():
		candidates.append({"priority": 96, "text": "E  BOARD DINGHY", "position": world.dinghy_director.dinghy.global_position + Vector3.UP * 1.8})
	for director in [world.coastal_director, world.minor_site_director]:
		if director:
			var prompt: Dictionary = director.interaction()
			if not prompt.is_empty():
				candidates.append(prompt)

	var story := world.story_director
	if story and story.has_method("is_story_active") and story.is_story_active() and is_instance_valid(story.mara):
		var mara_dist := player_pos.distance_to(story.mara.global_position)
		if mara_dist <= INTERACT_RANGE and String(story.mission_stage) in ["wash_ashore", "meet_mara", "return_to_mara"]:
			candidates.append({"priority": 100, "text": "E  TALK TO MARA", "position": story.mara.global_position + Vector3.UP * 2.2})
	if world.kings_seal_director and world.kings_seal_director.can_show_mara():
		candidates.append({"priority": 99, "text": "E  SHOW MARA THE COMMISSION", "position": story.mara.global_position + Vector3.UP * 2.2})
	elif world.side_story_director and world.side_story_director.has_letter_for_mara():
		candidates.append({"priority": 99, "text": "E  TALK TO MARA ABOUT THE LETTER", "position": story.mara.global_position + Vector3.UP * 2.2})

	var campaign := world.campaign_director
	if campaign and campaign.has_method("is_campaign_active") and campaign.is_campaign_active():
		if String(GameState.campaign_state.get_quest_stage(&"letters_of_marque")) == "choose_patron" and story and is_instance_valid(story.mara):
			var d := player_pos.distance_to(story.mara.global_position)
			if d <= INTERACT_RANGE:
				candidates.append({"priority": 95, "text": "E  CHOOSE A PATRON", "position": story.mara.global_position + Vector3.UP * 2.2})
		if is_instance_valid(campaign.shipyard) and campaign.shipyard.has_method("get_interact_position"):
			pass
		if is_instance_valid(campaign.shipyard):
			var yard_pos: Vector3 = campaign.shipyard.global_position
			if player_pos.distance_to(yard_pos) <= 6.0:
				candidates.append({"priority": 90, "text": "E  ROOKE'S YARD", "position": yard_pos + Vector3.UP * 2.4})

	if world.interior_director and world.interior_director.has_method("get_service_interior"):
		var room: Dictionary = world.interior_director.get_service_interior()
		if not room.is_empty():
			var role := StringName(room.get("role", &""))
			if role == &"shop" or role == &"tavern":
				var stand: Vector3 = room.get("stand", player_pos)
				candidates.append({
					"priority": 86,
					"text": "E  BAR" if role == &"tavern" else "E  SHOP COUNTER",
					"position": stand + Vector3.UP * 2.0,
				})

	if world.market_stall_director and world.market_stall_director.has_method("get_nearby_stall"):
		var stall: Node3D = world.market_stall_director.get_nearby_stall()
		if is_instance_valid(stall):
			candidates.append({
				"priority": 88,
				"text": "E  MARKET STALL",
				"position": stall.global_position + Vector3.UP * 2.2,
			})

	if world.harbor_craft_director and world.harbor_craft_director.has_method("get_nearby_boat"):
		var launch: Node3D = world.harbor_craft_director.get_nearby_boat()
		if is_instance_valid(launch):
			candidates.append({
				"priority": 89,
				"text": "E  TAKE HARBOR LAUNCH",
				"position": launch.global_position + Vector3.UP * 1.8,
			})

	if world.turf_director:
		var colours: Node3D = world.turf_director.get_nearby_colours()
		if is_instance_valid(colours):
			candidates.append({
				"priority": 83,
				"text": world.turf_director.prompt_text(),
				"position": colours.global_position + Vector3.UP * 2.0,
			})

	if world.land_encounter_director:
		var stranger: Node3D = world.land_encounter_director.get_nearby_person()
		if is_instance_valid(stranger):
			candidates.append({
				"priority": 84,
				"text": "E  TALK",
				"position": stranger.global_position + Vector3.UP * 2.2,
			})

	if world.town_population and world.town_population.has_method("get_nearby_person"):
		var resident: Node3D = world.town_population.get_nearby_person()
		if is_instance_valid(resident):
			candidates.append({
				"priority": 82,
				"text": "E  TALK",
				"position": resident.global_position + Vector3.UP * 2.1,
			})

	if is_instance_valid(world.player_ship):
		var ship_dist := player_pos.distance_to(world.player_ship.global_position)
		if ship_dist <= 5.5:
			candidates.append({
				"priority": 60,
				"text": "E  BOARD SHIP  (%.0fm)" % ship_dist,
				"position": world.player_ship.global_position + Vector3.UP * 4.0,
			})
		elif ship_dist <= BOARD_RANGE:
			candidates.append({
				"priority": 12,
				"text": "E  BOARD SHIP  (%.0fm)" % ship_dist,
				"position": world.player_ship.global_position + Vector3.UP * 4.0,
			})

	var left_prize = world.get_nearby_left_prize()
	if left_prize:
		candidates.append({
			"priority": 61,
			"text": "E  BOARD %s" % left_prize.ship_name.to_upper(),
			"position": left_prize.global_position + Vector3.UP * 4.0,
		})

	# Optional local actions only after opening (or never if story still owns E).
	if GameState.story_state.get_flag(&"opening_complete", false):
		var fishing = world.get_nearby_fishing_activity()
		if fishing and player_pos.distance_to(fishing.global_position) <= fishing.interaction_range:
			candidates.append({"priority": 87, "text": "E  FISHING DOCK", "position": fishing.global_position + Vector3.UP * 2.4})

	# The ranks follow the order in which World.gd answers E.
	var silent: int = world.get_silent_prompt_rank()
	candidates = candidates.filter(func(candidate: Dictionary) -> bool: return int(candidate.priority) > silent)
	if candidates.is_empty():
		return {}
	candidates.sort_custom(func(a, b): return int(a.priority) > int(b.priority))
	return candidates[0]


func _update_interact_prompt() -> void:
	if not is_instance_valid(interact_prompt):
		return
	var best := get_best_interact()
	offers_passer_by = int(best.get("priority", 0)) == 82
	if best.is_empty():
		interact_prompt.visible = false
		last_prompt_text = ""
		return
	last_prompt_text = String(best.get("text", ""))
	interact_prompt.text = last_prompt_text
	interact_prompt.global_position = best.get("position", world.player.global_position + Vector3.UP * 2.0)
	interact_prompt.visible = true


func _main_quest_pointer() -> Node:
	if not GameState.story_state.get_flag(&"opening_complete", false):
		return null
	for director_name in MAIN_LINE_DIRECTORS:
		var director = world.get(director_name)
		if director != null and director.has_method("get_offer_objective") and not String(director.get_offer_objective()).is_empty():
			return director
	return null


## A distant invitation cannot claim Interact or replace the active wreck bearing.
## Combat, floating rescues and encounters in reach still have their own controls.
func _passing_signal() -> bool:
	return world.coastal_director != null and not world.sea_encounter_director.takes_interact() \
			and world.coastal_director.following_wreck()


func _urgent_sailing_overlay() -> Dictionary:
	if not world.player_aboard or not is_instance_valid(world.player_ship):
		return {}
	var delivery := world.get_prize_delivery_status()
	var action := "E leave"
	var objective := ""
	var prize_line := ""
	if not delivery.is_empty():
		objective = "DELIVER THE COMMANDEERED PRIZE TO ROOKE'S YARD"
		action = delivery
	elif world.kraken_sight_director and world.kraken_sight_director.has_method("is_active") \
			and world.kraken_sight_director.is_active():
		objective = world.kraken_sight_director.get_objective_text()
		prize_line = world.kraken_sight_director.get_status_text()
		action = "Q switch broadside  •  Space fire"
	else:
		var near_prize = world.get_nearest_legendary_prize(140.0)
		if near_prize and not bool(near_prize.is_captured):
			var pdist: float = world.player_ship.global_position.distance_to(near_prize.global_position)
			if pdist <= 140.0:
				objective = "LEGENDARY PRIZE — %s" % String(near_prize.ship_name).to_upper()
				prize_line = near_prize.get_capture_status_text() + "  •  %.0f m" % pdist
		if objective.is_empty() and world.sea_encounter_director \
				and world.sea_encounter_director.has_method("get_active_encounter_id"):
			var enc_id: StringName = world.sea_encounter_director.get_active_encounter_id()
			if enc_id != &"":
				var signal_info: Dictionary = world.sea_encounter_director.guidance()
				if not signal_info.is_empty():
					return signal_info
				if _passing_signal():
					return _water_guidance()
				var EncounterCatalog = load("res://src/world/SeaEncounterCatalog.gd")
				var enc: Dictionary = EncounterCatalog.get_encounter(enc_id)
				objective = "SEA ENCOUNTER — %s" % String(enc.get("title", enc_id)).to_upper()
				action = action if world.player_ship.is_anchored else "E approach when near"
				prize_line = String(enc.get("summary", ""))
	if objective.is_empty():
		return {}
	return _sail_bundle(objective, action, prize_line, &"sailing")


func _swim_controls() -> String:
	var climb := "Space climb onto pier" if world.player.can_climb_out_nearby() else "Space rise"
	return "WASD swim  •  %s  •  C dive  •  Depth %.1f m" % [climb, maxf(-world.player.global_position.y, 0.0)]


## Reading a chart or log blocks steering but the ship and sea keep moving.
static func reading_warning(game: WorldGame) -> String:
	if not is_instance_valid(game):
		return ""
	if game.player_aboard and is_instance_valid(game.player_ship):
		var ship := game.player_ship
		var left := ship.get_seconds_afloat()
		if is_finite(left):
			var hazard := "FIRE  •  " if ship.get_fire_intensity() > 0.0 else ""
			return "%sFLOOD %d%%  •  %ds afloat" % [hazard, ceili(ship.flood_level), ceili(left)]
	if is_instance_valid(game.player) and game.player.is_in_water() and game.player.get_breath_fraction() < 0.99:
		return "BREATH %d%%  •  Surface" % roundi(game.player.get_breath_fraction() * 100)
	return ""


func _campaign_status(campaign: CampaignDirector) -> String:
	if world.player_aboard and is_instance_valid(world.player_ship):
		var ship := world.player_ship
		# The lower-left instruments already show hull and trim.
		if ship.is_anchored:
			return "E launch dinghy  •  X weigh anchor"
		if ship.current_sail <= 0.0:
			return "W fill sails  •  X anchor"
		return ship.get_broadside_status_text()
	if world.player.is_in_water():
		return _swim_controls()
	if GameState.campaign_state.get_quest_stage(&"letters_of_marque") == &"choose_patron":
		return "Choose a patron at Port Royal."
	return campaign.get_status_text().get_slice("  •  Gold", 0)


func _generic_sail_bundle() -> Dictionary:
	return _sail_bundle("SAIL THE ARCHIPELAGO", "E leave", "", &"sailing")


func _sail_bundle(objective: String, action: String, prize_line: String, tier: StringName) -> Dictionary:
	var ship: Ship = world.player_ship
	if action == "E leave" and ship.is_anchored:
		action = "E launch dinghy"
	var screen := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.INF
	var compact := screen.x < 1080 or screen.y < 600
	var intact := ship.stats.current_hp == ship.stats.max_hp and ship.breach_count == 0 \
			and ship.flood_level <= 0.0 and ship.get_fire_intensity() <= 0.0
	var wind := ship.get_wind_status_text()
	var guns := ship.get_broadside_status_text()
	var status: String
	# Put controls first on small screens. Gauges already carry hull and trim.
	# Damage always restores the full repair readout.
	if compact and intact:
		var controls := PackedStringArray()
		if not action.is_empty():
			controls.append(action)
		controls.append("X weigh anchor" if ship.is_anchored else "X anchor")
		if not ship.is_anchored and ship.current_sail < 0.05:
			controls.append("W fill sails")
		if not guns.is_empty():
			controls.append(_compact_broadside(guns))
		status = "  •  ".join(controls) + "\n" + wind
	else:
		var crew := "No named crew"
		if world.crew_duty_system and world.crew_duty_system.has_method("get_payroll_status_text"):
			crew = String(world.crew_duty_system.get_payroll_status_text())
		status = _format_sailing(
			ship.stats.current_hp, ship.stats.max_hp,
			ship.breach_count, roundi(ship.flood_level),
			ship.is_anchored, guns, crew, action, "", ship.get_sail_status_text(), wind
		)
	if not prize_line.is_empty():
		status = prize_line + "\n" + status
	return {"objective": objective, "status": status, "tier": tier}


func _active_contract_bundle() -> Dictionary:
	var contract_id := StringName(GameState.story_state.get_flag(&"rotating_contract_active", ""))
	if contract_id == &"":
		return {}
	var Catalog := preload("res://src/sandbox/RotatingContractCatalog.gd")
	var entry: Dictionary = Catalog.get_contract(contract_id)
	if entry.is_empty():
		return {}
	var progress := RotatingContractSystem.get_progress()
	var amount := int(entry.get("amount", 1))
	var reward := int(entry.get("reward", 0))
	return {
		"objective": "POSTING — %s" % String(entry.get("title", contract_id)).to_upper(),
		"status": "%s  •  %d/%d  •  %dG" % [
			String(entry.get("summary", "")),
			progress,
			amount,
			reward,
		],
		"tier": &"contract",
	}


static func _format_sailing(hp: int, max_hp: int, breaches: int, flood_percent: int, anchored: bool, broadside: String, crew: String, action: String, morality: String, sail_text: String, wind_text: String) -> String:
	var hull_line := "Hull %d/%d  •  Breaches %d  •  Flood %d%%  •  %s" % [
		hp, max_hp, breaches, flood_percent, "ANCHORED" if anchored else "X anchor",
	]
	var details: PackedStringArray = PackedStringArray()
	if not sail_text.is_empty():
		details.append(sail_text)
	if not wind_text.is_empty():
		details.append(wind_text)
	var guns := _compact_broadside(broadside)
	if not guns.is_empty():
		details.append(guns)
	if anchored and breaches > 0:
		details.append("R plank")
	if anchored and flood_percent > 0:
		details.append("C bail")
	if not action.is_empty():
		details.append(action)
	if details.is_empty() and not crew.is_empty():
		details.append(crew)
	if details.is_empty():
		return hull_line
	return "%s\n%s" % [hull_line, "  •  ".join(details)]


static func _compact_broadside(broadside: String) -> String:
	if broadside.is_empty():
		return ""
	if broadside.contains("BROADSIDE READY"):
		return "PORT READY" if broadside.begins_with("PORT") else "STARBOARD READY"
	return broadside.replace(" BROADSIDE", "")
