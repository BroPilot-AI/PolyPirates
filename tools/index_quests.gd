extends SceneTree
## Run after a headless import. The registry keys belong to saves.
const QUESTS := "res://src/quests"
const ITEMS := "res://src/items"


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var quests := _scan(QUESTS, &"QuestData", &"quest_id", &"title")
	var items := _scan(ITEMS, &"InventoryItem", &"item_id", &"item_type")
	var ok := quests != null and items != null
	if ok:
		ok = ResourceSaver.save(quests, QUESTS + "/catalog.tres") == OK \
			and ResourceSaver.save(items, ITEMS + "/catalog.tres") == OK
	if ok:
		print("Indexed ", quests.size(), " quests and ", items.size(), " items")
	else:
		push_error("Could not index the game catalogs")
	preload("res://src/audio/GameExit.gd").request(self, int(not ok))


func _scan(folder: String, kind: StringName, id_field: StringName, index: StringName) -> Registry:
	var registry := Registry.new()
	var keys: Dictionary[StringName, StringName] = {}
	var ids: Dictionary[StringName, StringName] = {}
	registry._version = 2
	registry._class_restriction = kind
	registry._scan_directory = folder.path_join("data")
	registry._scan_auto = false
	var values := {}
	registry._property_index[index] = values
	for file in DirAccess.get_files_at(registry._scan_directory):
		if file.get_extension() != "tres":
			continue
		var path := registry._scan_directory.path_join(file)
		var data := load(path) as Resource
		var uid := ResourceLoader.get_resource_uid(path)
		if not data or not data.get_script() or data.get_script().get_global_name() != kind or uid == ResourceUID.INVALID_ID:
			push_error("Wrong type or missing UID in " + path)
			return null
		var key := StringName(data.get(id_field))
		var text := StringName(ResourceUID.id_to_text(uid))
		if key == &"" or keys.has(key) or ids.has(text) or ResourceUID.get_id_path(uid) != path:
			push_error("Missing or duplicate key or conflicting UID in " + path)
			return null
		keys[key] = text
		ids[text] = key
		var value: Variant = data.get(index)
		if not values.has(value):
			values[value] = {}
		values[value][key] = true
	registry._string_ids_to_uids = keys
	registry._uids_to_string_ids = ids
	return null if registry.is_empty() else registry
