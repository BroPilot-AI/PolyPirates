extends SceneTree
## Refresh after editing a .dialogue book or updating Dialogue Manager.
## Only compiler output is stored. Live replies, variables and state stay in game.


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var voyage := root.get_node("VoyageDialogue")
	var compiler := root.get_node("DialogueManager")
	var cache := Resource.new()
	var total := 0
	for book_name: String in voyage.BOOKS:
		var source := FileAccess.get_file_as_string("res://src/story/%s.dialogue" % book_name)
		var book: DialogueResource = compiler.create_resource_from_text(source)
		if book.cues.is_empty():
			push_error("Empty dialogue book " + book_name)
			preload("res://src/audio/GameExit.gd").request(self, 1)
			return
		total += book.cues.size()
		book.set_meta(&"source_hash", source.sha256_text())
		cache.set_meta(book_name, book)
	var result := ResourceSaver.save(cache, "res://src/story/compiled_dialogue.res", ResourceSaver.FLAG_COMPRESS)
	print("BOOKS ", total, " result=", result)
	preload("res://src/audio/GameExit.gd").request(self, int(result != OK))
