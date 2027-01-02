extends SceneTree
## Rebuild after importing new QuestData files. Stable quest IDs belong to saves.
const DIRECTORY := "res://src/quests/data"
const OUTPUT := "res://src/quests/catalog.tres"


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	for frame in 4:
		await process_frame
	var registry := Registry.new()
	var keys: Dictionary[StringName, StringName] = {}
	var ids: Dictionary[StringName, StringName] = {}
	registry._version = 2
	registry._class_restriction = &"QuestData"
	registry._scan_directory = DIRECTORY
	registry._scan_auto = false
	registry._property_index[&"title"] = {}
	var titles: Dictionary = registry._property_index[&"title"]
	for file in DirAccess.get_files_at(DIRECTORY):
		if file.get_extension() != "tres":
			continue
		var path := DIRECTORY.path_join(file)
		var quest := load(path) as QuestData
		var uid := ResourceLoader.get_resource_uid(path)
		if not quest or quest.quest_id.is_empty() or keys.has(quest.quest_id) or uid == ResourceUID.INVALID_ID:
			push_error("Missing UID or invalid quest ID in " + path)
			preload("res://src/audio/GameExit.gd").request(self, 1)
			return
		var key := StringName(quest.quest_id)
		var text := StringName(ResourceUID.id_to_text(uid))
		if ids.has(text) or ResourceUID.get_id_path(uid) != path:
			push_error("Conflicting UID in " + path)
			preload("res://src/audio/GameExit.gd").request(self, 1)
			return
		keys[key] = text
		ids[text] = key
		if not titles.has(quest.title):
			titles[quest.title] = {}
		titles[quest.title][key] = true
	registry._string_ids_to_uids = keys
	registry._uids_to_string_ids = ids
	if registry.is_empty() or ResourceSaver.save(registry, OUTPUT) != OK:
		push_error("Failed to write quest registry")
		preload("res://src/audio/GameExit.gd").request(self, 1)
		return
	print("Indexed ", registry.size(), " quests")
	preload("res://src/audio/GameExit.gd").request(self)
