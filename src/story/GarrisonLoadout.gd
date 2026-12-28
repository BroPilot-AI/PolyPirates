class_name GarrisonLoadout
extends RefCounted

## Who a fort's guards are, decided by the flag flying over them. Pure rules —
## no scene-tree access — so the crown split stays unit-testable without a world.
##
## Two crowns share these islands. The English navy holds the citadels; the
## French colonial guard holds Kane's estates. They are not the same enemy and
## must not read as the same enemy: different blade, different tempo, different
## belt.

const WEAPON_DIR := "res://Assets/PolygonPirates/Prefabs/Weapons/"
const FRENCH_FLAG_SCENE := preload("res://Assets/models/flags/flag_french.tscn")
const PLAIN_FLAG_SCENE := preload("res://Assets/models/flags/flag_plain.tscn")

const FALLBACK_OWNER := &"pirates"

## At or below this standing a faction attacks the captain on sight.
const HOSTILE_STANDING := -30

const LOADOUTS: Dictionary = {
	&"navy": {
		"display_name": "English Marine",
		# Default; seeded variants pick other musket/rifle meshes (Initiative 14).
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_01.tscn",
		"max_hp": 95,
		"move_speed": 2.75,
		"attack_damage": 14,
		"attack_cooldown": 1.4,
		"attack_hit_delay": 0.36,
		"attack_range": 2.35,
		"shoot_range": 14.0,
		"preferred_range": 9.0,
		"shot_damage": 15,
		"shot_cooldown": 2.4,
	},
	&"french": {
		"display_name": "French Colonial Guard",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Rapier_01.tscn",
		"max_hp": 80,
		"move_speed": 3.3,
		"attack_damage": 10,
		"attack_cooldown": 0.95,
		"attack_hit_delay": 0.24,
		"attack_range": 1.95,
	},
	&"pirates": {
		"display_name": "Pirate Cutthroat",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Cutlass_01.tscn",
		"max_hp": 85,
		"move_speed": 3.0,
		"attack_damage": 12,
		"attack_cooldown": 1.25,
		"attack_hit_delay": 0.32,
		"attack_range": 1.9,
	},
	&"player": {
		"display_name": "Sworn Crew",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Shortsword_01.tscn",
		"max_hp": 90,
		"move_speed": 3.0,
		"attack_damage": 12,
		"attack_cooldown": 1.2,
		"attack_hit_delay": 0.3,
		"attack_range": 1.95,
	},
	&"merchants": {
		"display_name": "Company Hireling",
		# Short-range blunderbuss — brutal up close, useless past the patio.
		"weapon_scene": WEAPON_DIR + "SM_Wep_BlunderBuss_01.tscn",
		"max_hp": 70,
		"move_speed": 2.9,
		"attack_damage": 10,
		"attack_cooldown": 1.35,
		"attack_hit_delay": 0.3,
		"attack_range": 2.0,
		"shoot_range": 7.5,
		"preferred_range": 5.0,
		"shot_damage": 22,
		"shot_cooldown": 3.1,
	},
	&"islanders": {
		"display_name": "Clan Spearwarden",
		"weapon_scene": "res://Assets/models/weapons/clan_spear.tscn",
		"max_hp": 88,
		"move_speed": 3.15,
		"attack_damage": 13,
		"attack_cooldown": 1.1,
		"attack_hit_delay": 0.28,
		"attack_range": 2.5,
	},
}

## English line — musket variants + rifle marksman (Initiative 14 pack weapons).
const NAVY_VARIANTS: Array[Dictionary] = [
	{
		"display_name": "English Marine",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_01.tscn",
		"max_hp": 95, "move_speed": 2.75, "attack_damage": 14, "attack_cooldown": 1.4,
		"attack_hit_delay": 0.36, "attack_range": 2.35,
		"shoot_range": 14.0, "preferred_range": 9.0, "shot_damage": 15, "shot_cooldown": 2.4,
	},
	{
		"display_name": "English Marine",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_03.tscn",
		"max_hp": 95, "move_speed": 2.75, "attack_damage": 14, "attack_cooldown": 1.4,
		"attack_hit_delay": 0.36, "attack_range": 2.35,
		"shoot_range": 14.0, "preferred_range": 9.0, "shot_damage": 15, "shot_cooldown": 2.4,
	},
	{
		"display_name": "English Rifleman",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Rifle_01.tscn",
		"max_hp": 90, "move_speed": 2.6, "attack_damage": 12, "attack_cooldown": 1.5,
		"attack_hit_delay": 0.38, "attack_range": 2.2,
		"shoot_range": 18.0, "preferred_range": 12.0, "shot_damage": 18, "shot_cooldown": 2.8,
	},
	{
		"display_name": "English Marine",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_04.tscn",
		"max_hp": 95, "move_speed": 2.75, "attack_damage": 14, "attack_cooldown": 1.4,
		"attack_hit_delay": 0.36, "attack_range": 2.35,
		"shoot_range": 14.0, "preferred_range": 9.0, "shot_damage": 15, "shot_cooldown": 2.4,
	},
	{
		"display_name": "English Marine",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_05.tscn",
		"max_hp": 95, "move_speed": 2.75, "attack_damage": 14, "attack_cooldown": 1.4,
		"attack_hit_delay": 0.36, "attack_range": 2.35,
		"shoot_range": 14.0, "preferred_range": 9.0, "shot_damage": 15, "shot_cooldown": 2.4,
	},
]

## French colonial — rapier duelist + light carbine + sabre NCO.
const FRENCH_VARIANTS: Array[Dictionary] = [
	{
		"display_name": "French Colonial Guard",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Rapier_01.tscn",
		"max_hp": 80, "move_speed": 3.3, "attack_damage": 10, "attack_cooldown": 0.95,
		"attack_hit_delay": 0.24, "attack_range": 1.95,
	},
	{
		"display_name": "French Carbineer",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_02.tscn",
		"max_hp": 85, "move_speed": 3.0, "attack_damage": 11, "attack_cooldown": 1.2,
		"attack_hit_delay": 0.3, "attack_range": 2.2,
		"shoot_range": 11.0, "preferred_range": 7.0, "shot_damage": 13, "shot_cooldown": 2.2,
	},
	{
		"display_name": "French Sergeant",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Sabre_02.tscn",
		"max_hp": 95, "move_speed": 2.95, "attack_damage": 15, "attack_cooldown": 1.3,
		"attack_hit_delay": 0.34, "attack_range": 2.15,
	},
	{
		"display_name": "French Carbineer",
		"weapon_scene": WEAPON_DIR + "SM_Wep_MusketPistol_04.tscn",
		"max_hp": 85, "move_speed": 3.0, "attack_damage": 11, "attack_cooldown": 1.2,
		"attack_hit_delay": 0.3, "attack_range": 2.2,
		"shoot_range": 11.0, "preferred_range": 7.0, "shot_damage": 13, "shot_cooldown": 2.2,
	},
]

## Islander clan — spear line + short blade runners.
const ISLANDER_VARIANTS: Array[Dictionary] = [
	{
		"display_name": "Clan Spearwarden",
		"weapon_scene": "res://Assets/models/weapons/clan_spear.tscn",
		"max_hp": 88, "move_speed": 3.15, "attack_damage": 13, "attack_cooldown": 1.1,
		"attack_hit_delay": 0.28, "attack_range": 2.5,
	},
	{
		"display_name": "Clan Reefblade",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Shortsword_01.tscn",
		"max_hp": 82, "move_speed": 3.35, "attack_damage": 11, "attack_cooldown": 0.95,
		"attack_hit_delay": 0.22, "attack_range": 1.85,
	},
	{
		"display_name": "Clan Axeguard",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Axe_01.tscn",
		"max_hp": 100, "move_speed": 2.7, "attack_damage": 17, "attack_cooldown": 1.5,
		"attack_hit_delay": 0.4, "attack_range": 2.1,
	},
]

## Merchant company — blunderbuss + shortsword escorts.
const MERCHANT_VARIANTS: Array[Dictionary] = [
	{
		"display_name": "Company Hireling",
		"weapon_scene": WEAPON_DIR + "SM_Wep_BlunderBuss_01.tscn",
		"max_hp": 70, "move_speed": 2.9, "attack_damage": 10, "attack_cooldown": 1.35,
		"attack_hit_delay": 0.3, "attack_range": 2.0,
		"shoot_range": 7.5, "preferred_range": 5.0, "shot_damage": 22, "shot_cooldown": 3.1,
	},
	{
		"display_name": "Company Escort",
		"weapon_scene": WEAPON_DIR + "SM_Wep_BlunderBuss_02.tscn",
		"max_hp": 72, "move_speed": 2.85, "attack_damage": 10, "attack_cooldown": 1.4,
		"attack_hit_delay": 0.3, "attack_range": 2.0,
		"shoot_range": 7.0, "preferred_range": 4.5, "shot_damage": 24, "shot_cooldown": 3.3,
	},
	{
		"display_name": "Company Blade",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Shortsword_01.tscn",
		"max_hp": 75, "move_speed": 3.1, "attack_damage": 12, "attack_cooldown": 1.15,
		"attack_hit_delay": 0.28, "attack_range": 1.95,
	},
]

## Pirate boarding party variants (Initiative 14) — seeded per spawn index so a
## fort is not four identical cutlasses.
const PIRATE_VARIANTS: Array[Dictionary] = [
	{
		"display_name": "Pirate Cutthroat",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Cutlass_01.tscn",
		"max_hp": 85,
		"move_speed": 3.0,
		"attack_damage": 12,
		"attack_cooldown": 1.25,
		"attack_hit_delay": 0.32,
		"attack_range": 1.9,
	},
	{
		"display_name": "Boarding Axeman",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Axe_01.tscn",
		"max_hp": 95,
		"move_speed": 2.7,
		"attack_damage": 18,
		"attack_cooldown": 1.55,
		"attack_hit_delay": 0.4,
		"attack_range": 2.05,
	},
	{
		"display_name": "Spear Boarder",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Boarding_Spear_01.tscn",
		"max_hp": 80,
		"move_speed": 3.15,
		"attack_damage": 13,
		"attack_cooldown": 1.15,
		"attack_hit_delay": 0.28,
		"attack_range": 2.55,
	},
	{
		"display_name": "Corsair Blade",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Cutlass_03.tscn",
		"max_hp": 85,
		"move_speed": 3.05,
		"attack_damage": 13,
		"attack_cooldown": 1.15,
		"attack_hit_delay": 0.3,
		"attack_range": 1.95,
	},
	{
		"display_name": "Knife Man",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Dagger_01.tscn",
		"max_hp": 70,
		"move_speed": 3.45,
		"attack_damage": 9,
		"attack_cooldown": 0.75,
		"attack_hit_delay": 0.18,
		"attack_range": 1.55,
	},
	{
		"display_name": "Heavy Cutlass",
		"weapon_scene": WEAPON_DIR + "SM_Wep_Cutlass_05.tscn",
		"max_hp": 100,
		"move_speed": 2.65,
		"attack_damage": 16,
		"attack_cooldown": 1.45,
		"attack_hit_delay": 0.38,
		"attack_range": 2.15,
	},
]

## Crowns recognise each other as rivals; pirates and merchants sit outside the
## quarrel and will happily sell to both.
const CROWNS: Dictionary = {
	&"navy": &"french",
	&"french": &"navy",
}


static func for_owner(owner: StringName, variant_seed: int = 0) -> Dictionary:
	if owner == &"pirates":
		var index := posmod(variant_seed, PIRATE_VARIANTS.size())
		return (PIRATE_VARIANTS[index] as Dictionary).duplicate()
	if owner == &"navy":
		var n := posmod(variant_seed, NAVY_VARIANTS.size())
		return (NAVY_VARIANTS[n] as Dictionary).duplicate()
	if owner == &"french":
		var f := posmod(variant_seed, FRENCH_VARIANTS.size())
		return (FRENCH_VARIANTS[f] as Dictionary).duplicate()
	if owner == &"islanders":
		var i := posmod(variant_seed, ISLANDER_VARIANTS.size())
		return (ISLANDER_VARIANTS[i] as Dictionary).duplicate()
	if owner == &"merchants":
		var m := posmod(variant_seed, MERCHANT_VARIANTS.size())
		return (MERCHANT_VARIANTS[m] as Dictionary).duplicate()
	return (LOADOUTS.get(owner, LOADOUTS[FALLBACK_OWNER]) as Dictionary).duplicate()


static func weapon_scene_for(owner: StringName, variant_seed: int = 0) -> String:
	return String(for_owner(owner, variant_seed).get("weapon_scene", ""))


static func display_name_for(owner: StringName, variant_seed: int = 0) -> String:
	return String(for_owner(owner, variant_seed).get("display_name", ""))


static func is_crown(owner: StringName) -> bool:
	return CROWNS.has(owner)


## The other crown, or &"" for factions with no dog in the fight.
static func rival_crown(owner: StringName) -> StringName:
	return CROWNS.get(owner, &"") as StringName


## Patrols walk towns where captains trade and drink, so a patrol that serves no
## crown only attacks a captain its own faction hates. Crown patrols keep the crown rule.
static func patrol_is_hostile_to_player(owner: StringName) -> bool:
	if is_crown(owner) or GameState.campaign_state == null:
		return crown_is_hostile_to_player(owner)
	return GameState.campaign_state.get_reputation(owner) <= HOSTILE_STANDING


## Crown ground is not always a free-fire zone. French colonial guards challenge
## a captain favored by the English (and the reverse). Direct hostility and
## Crown heat also open fire. Pirates / merchants always treat combat as live
## when combat_enabled is on.
static func crown_is_hostile_to_player(owner: StringName) -> bool:
	if not is_crown(owner):
		return true
	if GameState.campaign_state == null:
		return true
	var standing := GameState.campaign_state.get_reputation(owner)
	if standing <= HOSTILE_STANDING:
		return true
	var rival: StringName = rival_crown(owner)
	if rival != &"" and GameState.campaign_state.get_reputation(rival) >= 30:
		return true
	# English heat makes Navy marines treat you as a fugitive anywhere.
	if owner == &"navy" and GameState.campaign_state.navy_heat >= 40:
		return true
	return false


## Chart ink for territory ownership (Initiative 12 — readable without opening the crier).
static func owner_chart_color(owner: StringName) -> Color:
	match owner:
		&"navy":
			return Color(0.22, 0.38, 0.72)
		&"french":
			return Color(0.35, 0.55, 0.92)
		&"pirates":
			return Color(0.55, 0.18, 0.18)
		&"merchants":
			return Color(0.72, 0.58, 0.22)
		&"islanders":
			return Color(0.28, 0.62, 0.38)
		&"player":
			return Color(0.25, 0.78, 0.42)
		&"smugglers":
			return Color(0.42, 0.32, 0.48)
		_:
			return Color(0.75, 0.68, 0.39)


static func owner_chart_glyph(owner: StringName) -> String:
	match owner:
		&"navy":
			return "EN"
		&"french":
			return "FR"
		&"pirates":
			return "FC"
		&"merchants":
			return "MC"
		&"islanders":
			return "IC"
		&"player":
			return "YOU"
		_:
			return ""


## French colonial flag on a short hoist spar. Flown from the Kane estate mast,
## war island masts, and fort poles that flip to French ownership.
static func make_french_banner() -> Node3D:
	var holder := Node3D.new()
	var spar := MeshInstance3D.new()
	var spar_mesh := CylinderMesh.new()
	spar_mesh.top_radius = 0.04
	spar_mesh.bottom_radius = 0.05
	spar_mesh.height = 1.7
	spar.mesh = spar_mesh
	var spar_mat := StandardMaterial3D.new()
	spar_mat.albedo_color = Color(0.28, 0.2, 0.12)
	spar.material_override = spar_mat
	holder.add_child(spar)
	holder.add_child(FRENCH_FLAG_SCENE.instantiate())
	holder.set_meta("french_colonial_pennant", true)
	return holder


## Plain cloth dyed to an owner's color, for owners the pack has no flag for.
static func make_colored_flag(color: Color) -> Node3D:
	var flag := PLAIN_FLAG_SCENE.instantiate() as Node3D
	for mesh: MeshInstance3D in flag.find_children("*", "MeshInstance3D", true, false):
		var dyed := mesh.get_active_material(0).duplicate() as BaseMaterial3D
		dyed.albedo_color = color
		mesh.material_override = dyed
	return flag
