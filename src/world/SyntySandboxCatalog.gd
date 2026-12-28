class_name SyntySandboxCatalog
extends RefCounted

const P := "res://Assets/PolygonPirates/Prefabs/Props/"
const E := "res://Assets/PolygonPirates/Prefabs/Environments/"
const V := "res://Assets/PolygonPirates/Prefabs/Vehicles/"
const B := "res://Assets/PolygonPirates/Prefabs/Buildings/"
const J := "res://Assets/models/jungle/Environments/"
const F := "res://Assets/models/flags/"

# Offsets deliberately form readable work areas around each settlement instead
# of indiscriminate scatter. "dock" entries are moored relative to that
# island's fishing pier; all other entries are grounded against its terrain.
# Entries sharing a "group" are one structure and only ever move together.
# "exact" entries start on the very spot written here, even on low ground.
const RECIPES: Dictionary = {
	&"port_royal": [
		{"scene": P + "SM_Prop_Fountain_01.tscn", "offset": Vector3(-10, 0, 10)},
		{"scene": P + "SM_Prop_Bench_01.tscn", "offset": Vector3(-14, 0, 8), "yaw": 25.0},
		{"scene": P + "SM_Prop_Planter_01.tscn", "offset": Vector3(-7, 0, 14)},
		{"scene": P + "SM_Prop_Planter_02.tscn", "offset": Vector3(-13, 0, 14)},
		{"scene": P + "SM_Prop_Stall_Cloth_01.tscn", "offset": Vector3(10, 0, -13)},
		{"scene": P + "SM_Prop_Stall_Cloth_02.tscn", "offset": Vector3(14, 0, -11)},
		{"scene": P + "SM_Prop_Stall_Cloth_03.tscn", "offset": Vector3(8, 0, -16)},
		{"scene": P + "SM_Prop_StallCover_01.tscn", "offset": Vector3(12, 0, -15)},
		{"scene": P + "SM_Prop_Cart_01.tscn", "offset": Vector3(17, 0, 8), "yaw": -35.0},
		{"scene": P + "SM_Prop_ClothesLine_01.tscn", "offset": Vector3(-18, 0, -10)},
		{"scene": P + "SM_Prop_Stack_01.tscn", "offset": Vector3(15, 0, -13)},
		{"scene": P + "SM_Prop_Stack_02.tscn", "offset": Vector3(18, 0, -10)},
		{"scene": P + "SM_Prop_Gallows_02.tscn", "offset": Vector3(20, 0, 6)},
		{"scene": P + "SM_Prop_Rope_Hanging_01.tscn", "offset": Vector3(22, 0, 8)},
		# Harbor ring — store-page colonial silhouette
		{"scene": B + "SM_Bld_Stone_Wall_01.tscn", "offset": Vector3(-22, 0, 0), "yaw": 90.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_Large_01.tscn", "offset": Vector3(-22, 0, 8), "yaw": 90.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_End_01.tscn", "offset": Vector3(-22, 0, 16), "yaw": 90.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_01.tscn", "offset": Vector3(-14, 0, 22), "yaw": 0.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_Large_01.tscn", "offset": Vector3(-6, 0, 22), "yaw": 0.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_End_01.tscn", "offset": Vector3(2, 0, 22), "yaw": 0.0, "group": "wall"},
		{"scene": B + "SM_Bld_Stone_Wall_01.tscn", "offset": Vector3(10, 0, 16), "yaw": -90.0, "group": "wall"},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-20, 0, 4)},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-20, 0, 12)},
		{"scene": P + "SM_Prop_Lantern_01.tscn", "offset": Vector3(0, 0, 0)},
		{"scene": P + "SM_Prop_Lantern_01.tscn", "offset": Vector3(12, 0, 8)},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-8, 0, -12)},
		{"scene": V + "SM_Veh_Boat_Rowing_01_Hull.tscn", "anchor": &"dock", "offset": Vector3(7, 0, 3), "yaw": 90.0},
	],
	&"tortuga": [
		{"scene": P + "SM_Prop_Campfire_01.tscn", "offset": Vector3(-14, 0, 13)},
		{"scene": P + "SM_Prop_Barrel_01.tscn", "offset": Vector3(13, 0, 13)},
		{"scene": P + "SM_Prop_Barrel_03.tscn", "offset": Vector3(15, 0, 12)},
		{"scene": P + "SM_Prop_Barrel_05.tscn", "offset": Vector3(14, 0, 10)},
		{"scene": P + "SM_Prop_Cage_01.tscn", "offset": Vector3(-18, 0, -10)},
		{"scene": P + "SM_Prop_Parrot_01.tscn", "offset": Vector3(-11, 0, -15)},
		{"scene": P + "SM_Prop_Stall_Cloth_01.tscn", "offset": Vector3(16, 0, -10)},
		{"scene": P + "SM_Prop_Stall_Cloth_04.tscn", "offset": Vector3(18, 0, -12)},
		{"scene": P + "SM_Prop_StallCover_01.tscn", "offset": Vector3(15, 0, -14)},
		{"scene": P + "SM_Prop_Lantern_01.tscn", "offset": Vector3(4, 0, 2)},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-12, 0, 8)},
		{"scene": P + "SM_Prop_Stool_02.tscn", "offset": Vector3(-10, 0, 15)},
		{"scene": P + "SM_Prop_ClothesLine_01.tscn", "offset": Vector3(-8, 0, -12)},
		{"scene": F + "pirate_flag_on_mast.tscn", "offset": Vector3(11, 0, 17)},
		# Over-water stilts, bridges, watchtowers — Screenshot_C silhouette
		{"scene": B + "SM_Bld_Shanty_Base_Stilts_01.tscn", "offset": Vector3(22, -0.4, 4), "yaw": 15.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Shanty_Base_Stilts_02.tscn", "offset": Vector3(26, -0.4, 8), "yaw": -10.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Shanty_Base_Stilts_01.tscn", "offset": Vector3(24, -0.4, 14), "yaw": 40.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Dock_Bridge_01.tscn", "offset": Vector3(20, -0.2, 6), "yaw": 20.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Dock_Bridge_01.tscn", "offset": Vector3(24, -0.2, 11), "yaw": 55.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Rickety_Tower_03.tscn", "offset": Vector3(28, 0, 2), "group": "stilts"},
		{"scene": B + "SM_Bld_Rickety_Tower_03.tscn", "offset": Vector3(30, 0, 16), "yaw": 90.0, "group": "stilts"},
		{"scene": B + "SM_Bld_Rickety_Dock_Platform_01.tscn", "offset": Vector3(18, -0.3, 10), "group": "stilts", "foot_spread": 1.5},
		{"scene": P + "SM_Prop_Rope_Fence_01.tscn", "offset": Vector3(21, 0, 9), "yaw": 25.0, "group": "stilts"},
		{"scene": V + "SM_Veh_Boat_Rowing_01_Hull_Pirate.tscn", "anchor": &"dock", "offset": Vector3(-7, 0, 3), "yaw": -90.0},
	],
	&"fortaleza": [
		{"scene": P + "SM_Prop_Cannon_01.tscn", "offset": Vector3(-18, 0, 12), "yaw": -25.0},
		{"scene": P + "SM_Prop_Cannon_02.tscn", "offset": Vector3(-15, 0, 5), "yaw": -15.0},
		{"scene": P + "SM_Prop_Cannon_03.tscn", "offset": Vector3(-18, 0, -3), "yaw": -5.0},
		{"scene": P + "SM_Prop_CannonBalls_01.tscn", "offset": Vector3(-19.5, 0, 10)},
		{"scene": P + "SM_Prop_CannonBalls_02.tscn", "offset": Vector3(-15, 0, 3)},
		{"scene": P + "SM_Prop_Crate_05.tscn", "offset": Vector3(16, 0, -12)},
		{"scene": P + "SM_Prop_Ladder_01.tscn", "offset": Vector3(18, 0, 12)},
		{"scene": P + "SM_Prop_Cage_02.tscn", "offset": Vector3(12, 0, 10)},
		{"scene": P + "SM_Prop_Cage_01.tscn", "offset": Vector3(14, 0, 12)},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-10, 0, 0)},
		{"scene": P + "SM_Prop_Gallows_01.tscn", "offset": Vector3(8, 0, 14)},
		{"scene": F + "spanish_flag_on_mast.tscn", "offset": Vector3(13, 0, 18)},
		{"scene": V + "SM_Veh_Boat_Rowing_01_Hull.tscn", "anchor": &"dock", "offset": Vector3(7, 0, 3), "yaw": 90.0},
	],
	&"skull_cove": [
		{"scene": P + "SM_Prop_Gallows_01.tscn", "offset": Vector3(-17, 0, -9)},
		{"scene": P + "SM_Prop_Cage_02.tscn", "offset": Vector3(-13, 0, -12)},
		{"scene": P + "SM_Prop_Campfire_Pot_01.tscn", "offset": Vector3(13, 0, 12)},
		{"scene": P + "SM_Prop_TreasurePile_01.tscn", "offset": Vector3(17, 0, -10)},
		{"scene": P + "SM_Prop_TreasurePile_01.tscn", "offset": Vector3(14, 0, -12), "scale": 0.8},
		{"scene": P + "SM_Prop_Shipwreck_03.tscn", "offset": Vector3(-22, 0, 15), "yaw": 30.0, "scale": 0.8},
		{"scene": P + "SM_Prop_Skeleton_Ground_01.tscn", "offset": Vector3(-9, 0, 16)},
		{"scene": P + "SM_Prop_Crane_Shark_01.tscn", "offset": Vector3(20, 0, 5), "scale": 0.75},
		{"scene": E + "SM_Env_Rock_Skull_01.tscn", "offset": Vector3(-24, 0, -18), "scale": 0.65},
	],
	&"mansion_isle": [
		{"scene": P + "SM_Prop_Fountain_01.tscn", "offset": Vector3(-12, 0, 12)},
		{"scene": P + "SM_Prop_Bench_01.tscn", "offset": Vector3(-16, 0, 9), "yaw": 30.0},
		{"scene": P + "SM_Prop_Planter_01.tscn", "offset": Vector3(-8, 0, 16)},
		{"scene": P + "SM_Prop_Planter_02.tscn", "offset": Vector3(-16, 0, 16)},
		{"scene": P + "SM_Prop_SugarCane_Holder_01.tscn", "offset": Vector3(19, 0, -12)},
		{"scene": P + "SM_Prop_SugarCane_Pile_01.tscn", "offset": Vector3(16, 0, -15)},
		{"scene": P + "SM_Prop_Cart_01.tscn", "offset": Vector3(20, 0, 10), "yaw": -40.0},
		{"scene": E + "SM_Env_Flowers_01.tscn", "offset": Vector3(-10, 0, 17), "scale": 1.2},
		{"scene": V + "SM_Veh_Boat_Rowing_01_Hull.tscn", "anchor": &"dock", "offset": Vector3(-7, 0, 3), "yaw": -90.0},
	],
	&"isla_perdita": [
		{"scene": P + "SM_Prop_Grave_01.tscn", "offset": Vector3(-14, 0, 10)},
		{"scene": P + "SM_Prop_Grave_02.tscn", "offset": Vector3(-10, 0, 13), "yaw": 18.0},
		{"scene": P + "SM_Prop_Grave_03.tscn", "offset": Vector3(-9, 0, 9.5), "yaw": -12.0},
		{"scene": P + "SM_Prop_Grave_04.tscn", "offset": Vector3(-8, 0, 17)},
		{"scene": P + "SM_Prop_Grave_05.tscn", "offset": Vector3(-2, 0, 14)},
		{"scene": P + "SM_Prop_Skeleton_Chest_01.tscn", "offset": Vector3(16, 0, -13)},
		{"scene": P + "SM_Prop_Skeleton_Ground_02.tscn", "offset": Vector3(12, 0, -16)},
		{"scene": P + "SM_Prop_Debris_02.tscn", "offset": Vector3(19, 0, -9)},
		{"scene": E + "SM_Env_Tree_Dead_01.tscn", "offset": Vector3(-22, 0, -17), "scale": 0.85},
		{"scene": E + "SM_Env_Tree_Vines_01.tscn", "offset": Vector3(-12, 0, -10)},
		{"scene": E + "SM_Env_Tree_Vines_02.tscn", "offset": Vector3(8, 0, -14)},
		{"scene": E + "SM_Env_Tree_Vines_04.tscn", "offset": Vector3(0, 0, -18)},
		{"scene": E + "SM_Env_Vines_Wall_02.tscn", "offset": Vector3(-6, 0, -8)},
		{"scene": P + "SM_Prop_Skeleton_Cage_01.tscn", "offset": Vector3(6, 0, 12)},
		{"scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_SkullCandle_01.tscn", "offset": Vector3(-14, 0, -15)},
		# The ruined court Sister Perpetua speaks of. The stair climbs the mound to
		# her reliquary; the idol looks over the graves.
		{"scene": J + "Jungle_Env_Temple_Stairs.tscn", "offset": Vector3(-10.5, 0, 7.4), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Arch.tscn", "offset": Vector3(-12.5, 0, 11), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Wall_Plain.tscn", "offset": Vector3(-8.3, 0, 11), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Pillar.tscn", "offset": Vector3(-4.8, 0, 11.4), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Wall.tscn", "offset": Vector3(-4.4, 0, 14.6), "yaw": -90.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Wall_Broken.tscn", "offset": Vector3(-4.4, 0, 19), "yaw": -90.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Wall_Plain.tscn", "offset": Vector3(-15.1, 0, 24.4), "yaw": 180.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Pillar.tscn", "offset": Vector3(-12.3, 0, 23.7), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Idol.tscn", "offset": Vector3(-10.3, 0, 23.6), "yaw": 180.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Pillar.tscn", "offset": Vector3(-8.3, 0, 23.7), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Wall.tscn", "offset": Vector3(-5.6, 0, 24.4), "yaw": 180.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Pillar_Broken.tscn", "offset": Vector3(-15.6, 0, 20.2), "yaw": 60.0, "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Floor.tscn", "offset": Vector3(-10.3, 0, 20.8), "group": "ruins", "exact": true},
		{"scene": J + "Jungle_Env_Temple_Floor.tscn", "offset": Vector3(-11.5, 0, 16.8), "group": "ruins", "exact": true},
	],
	&"cannibal_cay": [
		{"scene": B + "SM_Bld_Tent_01.tscn", "offset": Vector3(-15, 0, 11)},
		{"scene": B + "SM_Bld_Tent_03.tscn", "offset": Vector3(-10, 0, 15), "yaw": 35.0},
		{"scene": P + "SM_Prop_LobsterPot_01.tscn", "offset": Vector3(15, 0, 10)},
		{"scene": P + "SM_Prop_Raft_01.tscn", "offset": Vector3(20, 0, 3), "yaw": 60.0},
		{"scene": P + "SM_Prop_Oar_01.tscn", "offset": Vector3(17, 0, 7), "yaw": -20.0},
		{"scene": P + "SM_Prop_FishRack_01.tscn", "offset": Vector3(11, 0, 14)},
		{"scene": E + "SM_Env_Tree_Vines_03.tscn", "offset": Vector3(-18, 0, -8)},
		{"scene": E + "SM_Env_Tree_Vines_05.tscn", "offset": Vector3(-14, 0, -14)},
		{"scene": E + "SM_Env_Vines_Wall_01.tscn", "offset": Vector3(14, 0, -12)},
		{"scene": E + "SM_Env_Vines_Wall_02.tscn", "offset": Vector3(10, 0, -16)},
		{"scene": P + "SM_Prop_Campfire_01.tscn", "offset": Vector3(-5, 0, 18)},
		{"scene": E + "SM_Env_Mangrove_Roots_01.tscn", "offset": Vector3(-22, 0, -12), "scale": 0.9},
		# Hidden river-cove anchorage (PP_SS_01 composition)
		{"scene": B + "SM_Bld_Shanty_Base_Stilts_01.tscn", "offset": Vector3(-28, -0.5, -20), "yaw": 30.0, "group": "anchorage"},
		{"scene": B + "SM_Bld_Shanty_Base_Stilts_02.tscn", "offset": Vector3(-32, -0.5, -16), "yaw": -20.0, "group": "anchorage"},
		{"scene": B + "SM_Bld_Dock_Bridge_01.tscn", "offset": Vector3(-30, -0.3, -18), "yaw": 40.0, "group": "anchorage"},
		{"scene": V + "SM_Veh_Boat_Rowing_01_Hull_Pirate.tscn", "offset": Vector3(-34, -0.2, -22), "yaw": 70.0},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(-29, 0.5, -19), "group": "anchorage"},
	],
	# Initiative 11 minor ring — bare rock reads wrong once you land. Sparse
	# prop/env kits only; no settlement density (these are waypoints, not towns).
	&"gull_rock": [
		{"scene": E + "SM_Env_Rock_Large_01.tscn", "offset": Vector3(-8, 0, 4), "scale": 0.55},
		{"scene": E + "SM_Env_Rock_Large_03.tscn", "offset": Vector3(6, 0, -5), "scale": 0.5, "yaw": 40.0},
		{"scene": E + "SM_Env_PalmTree_02.tscn", "offset": Vector3(2, 0, 7), "scale": 0.7},
		{"scene": P + "SM_Prop_Barrel_01.tscn", "offset": Vector3(-1.8, 0, 2)},
		{"scene": P + "SM_Prop_Crate_02.tscn", "offset": Vector3(-1, 0, 3), "yaw": 15.0},
		{"scene": P + "SM_Prop_Campfire_01.tscn", "offset": Vector3(1, 0, 1)},
	],
	&"mercy_bar": [
		{"scene": E + "SM_Env_Rock_01.tscn", "offset": Vector3(-5, 0, 2), "scale": 0.8},
		{"scene": E + "SM_Env_Rock_02.tscn", "offset": Vector3(4, 0, -3), "scale": 0.7, "yaw": 25.0},
		{"scene": P + "SM_Prop_Raft_01.tscn", "offset": Vector3(6, 0, 1), "yaw": 50.0, "foot_spread": 1.0},
		{"scene": P + "SM_Prop_Barrel_Half_01.tscn", "offset": Vector3(-2, 0, 0)},
		{"scene": P + "SM_Prop_Oar_01.tscn", "offset": Vector3(-1, 0, 1), "yaw": -30.0},
		{"scene": E + "SM_Env_PalmBush_03.tscn", "offset": Vector3(3, 0, 4), "scale": 0.9},
	],
	&"tinder_key": [
		{"scene": E + "SM_Env_PalmTree_01.tscn", "offset": Vector3(-6, 0, 3), "scale": 0.75},
		{"scene": E + "SM_Env_PalmTree_03.tscn", "offset": Vector3(5, 0, -4), "scale": 0.7, "yaw": -20.0},
		{"scene": P + "SM_Prop_Campfire_01.tscn", "offset": Vector3(0, 0, 2)},
		{"scene": P + "SM_Prop_Crate_04.tscn", "offset": Vector3(2, 0, 3)},
		{"scene": P + "SM_Prop_Barrel_03.tscn", "offset": Vector3(-3, 0, 1)},
		{"scene": B + "SM_Bld_Tent_01.tscn", "offset": Vector3(-4, 0, -2), "scale": 0.85},
		{"scene": F + "pirate_flag_on_mast.tscn", "offset": Vector3(1, 0, -3)},
	],
	&"the_anvil": [
		{"scene": E + "SM_Env_Rock_Huge_01.tscn", "offset": Vector3(-8, 0, 0), "scale": 0.35, "exact": true, "foot_spread": 2.0},
		{"scene": E + "SM_Env_Rock_Large_05.tscn", "offset": Vector3(5, 0, 3), "scale": 0.45, "yaw": 60.0},
		{"scene": E + "SM_Env_Rock_03.tscn", "offset": Vector3(2, 0, -5), "scale": 0.7},
		{"scene": P + "SM_Prop_Debris_02.tscn", "offset": Vector3(-1, 0, 2)},
		{"scene": P + "SM_Prop_Skeleton_Ground_01.tscn", "offset": Vector3(3, 0, -1)},
	],
	&"saltspit": [
		{"scene": P + "SM_Prop_Barrel_05.tscn", "offset": Vector3(-3, 0, 2)},
		{"scene": P + "SM_Prop_Barrel_02.tscn", "offset": Vector3(-1, 0, 3)},
		{"scene": P + "SM_Prop_Crate_05.tscn", "offset": Vector3(2, 0, 1), "yaw": 10.0},
		{"scene": P + "SM_Prop_Cart_01.tscn", "offset": Vector3(4, 0, -2), "yaw": -35.0},
		{"scene": E + "SM_Env_PalmTree_04.tscn", "offset": Vector3(-5, 0, -3), "scale": 0.65},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "offset": Vector3(0, 0, 0)},
	],
	&"coral_ribs": [
		{"scene": E + "SM_Env_Rock_Large_02.tscn", "offset": Vector3(-6, 0, 2), "scale": 0.5},
		{"scene": E + "SM_Env_Rock_Large_04.tscn", "offset": Vector3(2, 0, -5), "scale": 0.45, "yaw": 30.0},
		{"scene": E + "SM_Env_Rock_Arch_01.tscn", "offset": Vector3(0, 0, 4), "scale": 0.4},
		{"scene": P + "SM_Prop_Shipwreck_03.tscn", "offset": Vector3(7, 0, 1), "yaw": 20.0, "scale": 0.55},
		{"scene": P + "SM_Prop_Barrel_01.tscn", "offset": Vector3(-2, 0, -1)},
	],
}


## Seed-stable palette bias per island for variant multiplication (slice 9).
const ISLAND_PALETTE: Dictionary = {
	&"port_royal": {"texture": "Texture_02_A", "skin": 0},
	&"tortuga": {"texture": "Texture_03_B", "skin": 1},
	&"fortaleza": {"texture": "Texture_01_C", "skin": 0},
	&"mansion_isle": {"texture": "Texture_04_A", "skin": 2},
	&"skull_cove": {"texture": "Texture_04_B", "skin": 1},
	&"isla_perdita": {"texture": "Texture_03_C", "skin": 2},
	&"cannibal_cay": {"texture": "Texture_03_A", "skin": 1},
}


static func get_island_palette(island_id: StringName) -> Dictionary:
	return (ISLAND_PALETTE.get(island_id, {"texture": "Texture_01_A", "skin": 0}) as Dictionary).duplicate(true)


static func variant_index(island_id: StringName, role: StringName, person_index: int) -> int:
	## Deterministic exhaustive 0–11 seed for four colors × three skin families.
	return int(absi(hash("%s:%s:%d" % [String(island_id), String(role), person_index])) % 12)


static func get_variant_descriptor(index: int) -> Dictionary:
	var normalized := posmod(index, 12)
	var skin_index := floori(float(normalized) / 4.0)
	return {
		"index": normalized,
		"color_variant": normalized % 4,
		"skin_variant": skin_index,
		"color_name": ["sun_bleached", "navy_cool", "rum_warm", "jungle_weathered"][normalized % 4],
		"skin_name": ["light", "medium", "deep"][skin_index],
	}


static func get_recipe(island_id: StringName) -> Array:
	var raw = RECIPES.get(island_id, [])
	if not (raw is Array):
		return []
	var result: Array = []
	for entry in raw:
		if entry is Dictionary:
			result.append((entry as Dictionary).duplicate(true))
	return result


static func get_unique_scene_count() -> int:
	var seen: Dictionary = {}
	for island_id in RECIPES.keys():
		for entry in get_recipe(StringName(island_id)):
			seen[String(entry.get("scene", ""))] = true
	seen.erase("")
	return seen.size()


static func all_scenes_exist() -> bool:
	for island_id in RECIPES.keys():
		for entry in get_recipe(StringName(island_id)):
			var path := String(entry.get("scene", ""))
			if path.is_empty() or not ResourceLoader.exists(path):
				return false
	return true


static func get_category_count(category: String) -> int:
	var seen: Dictionary = {}
	for island_id in RECIPES.keys():
		for entry in get_recipe(StringName(island_id)):
			var path := String(entry.get("scene", ""))
			if path.contains("/%s/" % category) or path.contains("\\%s\\" % category):
				seen[path] = true
	return seen.size()
