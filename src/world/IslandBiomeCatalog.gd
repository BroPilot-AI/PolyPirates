class_name IslandBiomeCatalog
extends RefCounted

## Per-island flora recipes for Initiative 10 world beauty. Deterministic paths only.

const E := "res://Assets/PolygonPirates/Prefabs/Environments/"
const J := "res://Assets/models/jungle/Environments/"

const BIOMES: Dictionary = {
	&"port_royal": {
		"trees": ["SM_Env_PalmTree_01.tscn", "SM_Env_PalmTree_Tall_01.tscn", "SM_Env_PalmTree_02.tscn", "SM_Env_Tree_Large_01.tscn"],
		"rocks": ["SM_Env_Rock_Large_01.tscn", "SM_Env_Rocks_01.tscn", "SM_Env_Rocks_02.tscn", "SM_Env_SmallRock_01.tscn"],
		"bushes": ["SM_Env_Bush_01.tscn", "SM_Env_Bush_02.tscn", "SM_Env_Plants_01.tscn", "SM_Env_Flowers_01.tscn", "SM_Env_Sunflower_01.tscn"],
		"grass": ["SM_Env_Grass_01.tscn", "SM_Env_Grass_02.tscn", "SM_Env_GrassPatch_01.tscn", "SM_Env_GrassPatch_02.tscn", "SM_Env_Flowers_02.tscn"],
		"understory": ["SM_Env_Fern_01.tscn", "SM_Env_GroundLeaves_01.tscn", "SM_Env_SmallRock_01.tscn", "SM_Env_GroundLeaves_02.tscn"],
		"beach": ["SM_Env_Beach_01.tscn", "SM_Env_Beach_Pile_01.tscn", "SM_Env_Seaweed_01.tscn", "SM_Env_Flat_Sand_01.tscn"],
		"tree_mult": 1.0, "rock_mult": 0.8, "bush_mult": 1.1, "grass_mult": 1.4, "understory_mult": 1.2, "beach_mult": 1.0,
	},
	&"tortuga": {
		"trees": ["SM_Env_PalmTree_01.tscn", "SM_Env_PalmTree_Tall_02.tscn", "SM_Env_PalmTree_03.tscn", "SM_Env_Mangrove_Tree_01.tscn"],
		"rocks": ["SM_Env_Rocks_01.tscn", "SM_Env_Rocks_03.tscn", "SM_Env_Rock_Large_02.tscn", "SM_Env_SmallRock_02.tscn"],
		"bushes": ["SM_Env_PalmBush_03.tscn", "SM_Env_Bush_02.tscn", "SM_Env_Plants_02.tscn", "SM_Env_Fern_01.tscn"],
		"grass": ["SM_Env_Grass_02.tscn", "SM_Env_Grass_03.tscn", "SM_Env_GrassPatch_02.tscn", "SM_Env_GrassPatch_03.tscn"],
		"understory": ["SM_Env_Fern_01.tscn", "SM_Env_GroundLeaves_02.tscn", "SM_Env_GroundLeaves_03.tscn", "SM_Env_Seaweed_01.tscn"],
		"beach": ["SM_Env_Beach_02.tscn", "SM_Env_Beach_Pile_02.tscn", "SM_Env_Beach_Piles_01.tscn", "SM_Env_Seaweed_01.tscn"],
		"tree_mult": 0.9, "rock_mult": 0.9, "bush_mult": 1.3, "grass_mult": 1.6, "understory_mult": 1.5, "beach_mult": 1.2,
	},
	&"fortaleza": {
		"trees": ["SM_Env_Tree_Dead_01.tscn", "SM_Env_PalmTree_04.tscn", "SM_Env_Tree_Large_02.tscn"],
		"rocks": ["SM_Env_Rock_Large_01.tscn", "SM_Env_Rock_Huge_01.tscn", "SM_Env_Rock_Huge_02.tscn", "SM_Env_Rock_Large_03.tscn", "SM_Env_Rocks_02.tscn"],
		"bushes": ["SM_Env_Bush_01.tscn", "SM_Env_Plants_03.tscn"],
		"grass": ["SM_Env_Grass_03.tscn", "SM_Env_GrassPatch_03.tscn"],
		"understory": ["SM_Env_SmallRock_01.tscn", "SM_Env_SmallRock_02.tscn", "SM_Env_GroundLeaves_01.tscn"],
		"beach": ["SM_Env_Beach_03.tscn", "SM_Env_Beach_Pile_03.tscn", "SM_Env_Rock_02.tscn"],
		"tree_mult": 0.55, "rock_mult": 1.6, "bush_mult": 0.5, "grass_mult": 0.7, "understory_mult": 0.6, "beach_mult": 0.8,
	},
	&"isla_perdita": {
		"trees": ["SM_Env_Tree_Vines_01.tscn", "SM_Env_Tree_Vines_02.tscn", "SM_Env_Tree_Vines_03.tscn", "SM_Env_Tree_Large_01.tscn", "SM_Env_Tree_Large_02.tscn", "SM_Env_Tree_Dead_01.tscn",
			J + "Jungle_Env_Tree_Large.tscn", J + "Jungle_Env_Tree_Small.tscn", J + "Jungle_Env_Tree_Hanging.tscn", J + "Jungle_Env_Tree_Blossom.tscn", J + "Jungle_Env_PalmTree_Bent.tscn"],
		"rocks": ["SM_Env_Rock_Large_01.tscn", "SM_Env_Rocks_01.tscn", "SM_Env_Rock_Arch_01.tscn",
			J + "Jungle_Env_Rock_Large.tscn", J + "Jungle_Env_Rock_Mossy.tscn", J + "Jungle_Env_Rock_Medium.tscn"],
		"bushes": ["SM_Env_Fern_01.tscn", "SM_Env_Plants_01.tscn", "SM_Env_Bush_02.tscn", "SM_Env_Vines_Wall_01.tscn",
			J + "Jungle_Env_Bush_Large.tscn", J + "Jungle_Env_Bush_Flowering.tscn", J + "Jungle_Env_Plants_Banana.tscn", J + "Jungle_Env_Plants_Broadleaf.tscn", J + "Jungle_Env_Fern_Large.tscn",
			J + "Jungle_Env_Plant_Mushrooms.tscn"],
		"grass": ["SM_Env_Grass_02.tscn", "SM_Env_GrassPatch_02.tscn", "SM_Env_GroundLeaves_01.tscn",
			J + "Jungle_Env_Grass_Tuft.tscn", J + "Jungle_Env_Grass_Tall.tscn"],
		"understory": ["SM_Env_GroundLeaves_01.tscn", "SM_Env_GroundLeaves_02.tscn", "SM_Env_GroundLeaves_03.tscn", "SM_Env_Fern_01.tscn", "SM_Env_SmallRock_01.tscn",
			J + "Jungle_Env_Fern_Small.tscn", J + "Jungle_Env_Flowers_Red.tscn"],
		"beach": ["SM_Env_Beach_04.tscn", "SM_Env_Beach_Pile_01.tscn", "SM_Env_Mangrove_Roots_01.tscn",
			J + "Jungle_Env_Driftwood.tscn"],
		"tree_mult": 1.5, "rock_mult": 1.0, "bush_mult": 1.4, "grass_mult": 1.3, "understory_mult": 2.0, "beach_mult": 0.7,
	},
	&"mansion_isle": {
		"trees": ["SM_Env_PalmTree_Tall_01.tscn", "SM_Env_Tree_Large_01.tscn", "SM_Env_PalmTree_01.tscn"],
		"rocks": ["SM_Env_SmallRock_01.tscn", "SM_Env_Rocks_01.tscn"],
		"bushes": ["SM_Env_Flowers_01.tscn", "SM_Env_Flowers_02.tscn", "SM_Env_Sunflower_01.tscn", "SM_Env_Sunflower_02.tscn", "SM_Env_SugarCane_01.tscn", "SM_Env_SugarCane_02.tscn"],
		"grass": ["SM_Env_Grass_01.tscn", "SM_Env_GrassPatch_01.tscn", "SM_Env_GrassPatch_03.tscn"],
		"understory": ["SM_Env_Flowers_01.tscn", "SM_Env_SmallRock_01.tscn", "SM_Env_Plants_01.tscn"],
		"beach": ["SM_Env_Beach_05.tscn", "SM_Env_Flat_Sand_02.tscn", "SM_Env_Beach_Pile_02.tscn"],
		"tree_mult": 0.85, "rock_mult": 0.5, "bush_mult": 1.5, "grass_mult": 1.5, "understory_mult": 1.1, "beach_mult": 0.9,
	},
	&"cannibal_cay": {
		"trees": ["SM_Env_Mangrove_Tree_01.tscn", "SM_Env_Mangrove_Tree_02.tscn", "SM_Env_Tree_Vines_04.tscn", "SM_Env_Tree_Vines_05.tscn", "SM_Env_PalmTree_Tall_02.tscn", "SM_Env_Tree_Large_02.tscn"],
		"rocks": ["SM_Env_Rock_Large_01.tscn", "SM_Env_Rocks_03.tscn", "SM_Env_Mangrove_Roots_01.tscn"],
		"bushes": ["SM_Env_Fern_01.tscn", "SM_Env_Plants_02.tscn", "SM_Env_Vines_Wall_02.tscn", "SM_Env_PalmBush_03.tscn"],
		"grass": ["SM_Env_Grass_03.tscn", "SM_Env_GrassPatch_02.tscn", "SM_Env_GroundLeaves_03.tscn"],
		"understory": ["SM_Env_Fern_01.tscn", "SM_Env_GroundLeaves_01.tscn", "SM_Env_GroundLeaves_02.tscn", "SM_Env_GroundLeaves_03.tscn"],
		"beach": ["SM_Env_Beach_06.tscn", "SM_Env_Mangrove_Roots_01.tscn", "SM_Env_Seaweed_01.tscn", "SM_Env_Beach_Pile_03.tscn"],
		"tree_mult": 1.6, "rock_mult": 0.9, "bush_mult": 1.5, "grass_mult": 1.2, "understory_mult": 2.2, "beach_mult": 1.0,
	},
	&"skull_cove": {
		"trees": ["SM_Env_Tree_Dead_01.tscn", "SM_Env_PalmTree_04.tscn"],
		"rocks": ["SM_Env_Rock_Skull_01.tscn", "SM_Env_Rock_Arch_01.tscn", "SM_Env_Rock_Huge_01.tscn", "SM_Env_Rock_Huge_03.tscn", "SM_Env_Rock_Large_01.tscn", "SM_Env_Rocks_02.tscn"],
		"bushes": ["SM_Env_Bush_01.tscn", "SM_Env_Plants_03.tscn"],
		"grass": ["SM_Env_Grass_03.tscn", "SM_Env_GrassPatch_03.tscn"],
		"understory": ["SM_Env_SmallRock_01.tscn", "SM_Env_SmallRock_02.tscn", "SM_Env_Rocks_01.tscn"],
		"beach": ["SM_Env_Beach_01.tscn", "SM_Env_Rock_02.tscn", "SM_Env_Beach_Pile_01.tscn"],
		"tree_mult": 0.45, "rock_mult": 2.0, "bush_mult": 0.4, "grass_mult": 0.5, "understory_mult": 0.7, "beach_mult": 0.9,
	},
}


## The name on the chart. Cannibal Cay is only what outsiders once called Tidewatch.
static func shown_name(island_id: StringName) -> String:
	return "Tidewatch Isle" if island_id == &"cannibal_cay" else String(island_id).capitalize()


static func get_biome(island_id: StringName) -> Dictionary:
	return (BIOMES.get(island_id, BIOMES[&"port_royal"]) as Dictionary).duplicate(true)


static func load_scenes(filenames: Array) -> Array[PackedScene]:
	var result: Array[PackedScene] = []
	for name in filenames:
		var path := String(name) if String(name).begins_with("res://") else E + String(name)
		if ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed:
				result.append(packed)
	return result


static func apply_to_scatter(scatter: PropScatter, island_id: StringName, definition: IslandDefinition) -> void:
	var biome := get_biome(island_id)
	scatter.tree_scenes = load_scenes(biome.get("trees", []) as Array)
	scatter.rock_scenes = load_scenes(biome.get("rocks", []) as Array)
	scatter.bush_scenes = load_scenes(biome.get("bushes", []) as Array)
	scatter.grass_scenes = load_scenes(biome.get("grass", []) as Array)
	scatter.understory_scenes = load_scenes(biome.get("understory", []) as Array)
	scatter.beach_scenes = load_scenes(biome.get("beach", []) as Array)
	scatter.configure_for_definition(definition)
	scatter.tree_count = maxi(6, int(round(float(scatter.tree_count) * float(biome.get("tree_mult", 1.0)))))
	scatter.rock_count = maxi(4, int(round(float(scatter.rock_count) * float(biome.get("rock_mult", 1.0)))))
	scatter.bush_count = maxi(6, int(round(float(scatter.bush_count) * float(biome.get("bush_mult", 1.0)))))
	# Grass renders as a MultiMesh carpet (PropScatter._scatter_grass_layers),
	# so density scales with island area, biased by the biome multiplier.
	scatter.grass_count = clampi(int(round(definition.island_size * 34.0 * float(biome.get("grass_mult", 1.0)))), 800, 9000)
	scatter.understory_count = maxi(12, int(round(float(scatter.tree_count) * 1.8 * float(biome.get("understory_mult", 1.0)))))
	scatter.beach_count = maxi(6, int(round(definition.island_size * 0.12 * float(biome.get("beach_mult", 1.0)))))
