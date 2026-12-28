class_name WildlifeDirector
extends Node

const AnimalScript := preload("res://src/wildlife/WildlifeAnimal.gd")

const ISLAND_ROSTERS: Dictionary = {
	&"port_royal": [&"cow", &"cow", &"bull", &"donkey", &"horse"],
	&"tortuga": [&"donkey", &"fox", &"shiba"],
	&"skull_cove": [&"fox", &"wolf"],
	&"fortaleza": [&"cow", &"donkey", &"horse", &"horse_white"],
	&"isla_perdita": [&"deer", &"stag", &"fox", &"wolf"],
	&"mansion_isle": [&"cow", &"deer", &"stag", &"horse", &"horse_white"],
	&"cannibal_cay": [&"deer", &"fox", &"wolf"],
}

var world: Node3D
var animals: Array[Node] = []
var _rng := RandomNumberGenerator.new()


func setup(owner_world: Node3D) -> void:
	world = owner_world
	_rng.seed = 981723
	_spawn_island_animals()


static func is_valid_spawn_site(height: float, settlement_distance: float, livestock: bool) -> bool:
	if height < 0.75 or height > 12.0:
		return false
	return settlement_distance <= 18.0 if livestock else settlement_distance >= 18.0


func get_live_animal_count() -> int:
	var total := 0
	for animal in animals:
		if is_instance_valid(animal) and not animal.is_dead:
			total += 1
	return total


func get_species_count(species_id: StringName) -> int:
	var total := 0
	for animal in animals:
		if is_instance_valid(animal) and animal.species_id == species_id:
			total += 1
	return total


func all_animals_use_authored_models() -> bool:
	for animal in animals:
		if not is_instance_valid(animal) or not is_instance_valid(animal.authored_model) or not is_instance_valid(animal.animation_player):
			return false
	return not animals.is_empty()


func all_animals_are_above_water() -> bool:
	for animal in animals:
		if not is_instance_valid(animal) or animal.global_position.y < 0.5:
			return false
	return not animals.is_empty()


func _spawn_island_animals() -> void:
	for island_id in ISLAND_ROSTERS:
		var island := world.islands.get(island_id) as Island
		if island == null or island.builder == null or island.builder.terrain_generator == null:
			continue
		var roster: Array = ISLAND_ROSTERS[island_id]
		for index in roster.size():
			var species_id := StringName(roster[index])
			_spawn_animal(island, species_id, index)


func _spawn_animal(island: Island, species_id: StringName, index: int) -> void:
	var livestock := species_id in [&"cow", &"bull", &"donkey", &"horse", &"horse_white", &"husky", &"shiba"]
	var spawn_position := _find_spawn_position(island, livestock, index)
	if spawn_position == Vector3.INF:
		push_warning("No safe wildlife spawn found for %s on %s" % [species_id, island.definition.island_id])
		return
	var animal: Node = AnimalScript.new()
	animal.configure(species_id, spawn_position, island.builder.terrain_generator, island.global_position)
	world.add_child(animal)
	animal.global_position = spawn_position
	animal._snap_to_terrain()
	animals.append(animal)


func _find_spawn_position(island: Island, livestock: bool, index: int) -> Vector3:
	var terrain: TerrainGenerator = island.builder.terrain_generator
	var settlement := island.get_settlement_center_world()
	var island_size := island.definition.island_size
	for attempt in range(50):
		var candidate: Vector3
		if livestock:
			var angle := float(index) * 1.7 + _rng.randf_range(-0.35, 0.35)
			var radius := _rng.randf_range(6.0, 14.0)
			candidate = settlement + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		else:
			var angle := _rng.randf_range(-PI, PI)
			var radius := _rng.randf_range(island_size * 0.16, island_size * 0.38)
			candidate = island.global_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var local := candidate - island.global_position
		var height := Grounding.mesh_height(terrain, local.x, local.z)
		var settlement_distance := Vector2(candidate.x, candidate.z).distance_to(Vector2(settlement.x, settlement.z))
		if is_valid_spawn_site(height, settlement_distance, livestock):
			candidate.y = island.global_position.y + height + 0.04
			return candidate
	return Vector3.INF
