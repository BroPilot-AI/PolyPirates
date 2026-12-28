class_name IslandData extends Resource
@export var island_definitions: Array[IslandDefinition] = []

func get_definition(id: String) -> IslandDefinition:
	for d in island_definitions:
		if d.island_id == id:
			return d
	return null

func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for d in island_definitions:
		ids.append(d.island_id)
	return ids
