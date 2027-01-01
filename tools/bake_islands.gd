extends SceneTree
## Godot --headless --audio-driver Dummy --path . -s res://tools/bake_islands.gd

func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var cache = load("res://src/world/SceneryCache.gd")
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cache.FOLDER))
	var seen := {}
	var data = load("res://src/world/island_data.tres")
	for definition in data.island_definitions:
		if error != OK:
			break
		var id: String = definition.island_id
		if seen.has(id):
			error = ERR_ALREADY_EXISTS
			break
		var island = load("res://src/world/Island.gd").new()
		island.definition = definition
		island.configure_builder()
		error = cache.bake(id, island.builder.terrain_generator, island.builder.prop_scatter)
		island.free()
		if error == OK:
			seen[id] = true
	if error != OK:
		push_error("Scenery bake failed after %d islands. %s" % [seen.size(), error_string(error)])
	print("SCENERY_BAKE islands=", seen.size(), " status=", error_string(error))
	preload("res://src/audio/GameExit.gd").request(self, int(error != OK))
