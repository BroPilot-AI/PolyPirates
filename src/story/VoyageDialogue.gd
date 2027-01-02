extends Node
## Resolve fixed, side-effect-free cues once on first use. Directors own
## timing, transactions and save flags. Never compile player-supplied text.
const BOOKS := ["voyage", "stories", "encounters", "people", "streets", "crew", "ashore", "offshore", "outcomes", "voices"]
var _lines: Dictionary[StringName, DialogueLine] = {}
var _books: Dictionary[StringName, DialogueResource] = {}
var _by_id: Dictionary[String, DialogueLine] = {}


func _ready() -> void:
	# Load compiled Dialogue Manager resources only during setup. Edited books
	# remain playable immediately, even before the next offline bake.
	var cache := load("res://src/story/compiled_dialogue.res") as Resource
	for book_name in BOOKS:
		await _read_book(book_name, cache)


func _read_book(book_name: String, cache: Resource) -> void:
	var path := "res://src/story/%s.dialogue" % book_name
	var source := FileAccess.get_file_as_string(path)
	var book := cache.get_meta(book_name, null) as DialogueResource if cache and cache.has_meta(book_name) else null
	if not book or book.get_meta(&"source_hash", "") != source.sha256_text():
		book = DialogueManager.create_resource_from_text(source)
	for cue in book.get_cues():
		if _lines.has(cue):
			push_error("Duplicate dialogue cue " + cue)
			continue
		# Only the opening voyage needs its jump destinations at setup.
		if book_name != "voyage":
			_books[cue] = book
			_lines[cue] = null
			continue
		var entry := await book.get_next_dialogue_line(cue)
		if not entry:
			push_error("Missing dialogue line for " + cue)
			continue
		_lines[cue] = entry
		_by_id[entry.id] = entry
		# A jump after a spoken line has its own ID. Resolve it through DM.
		if entry.responses.is_empty():
			_by_id[entry.next_id] = await book.get_next_dialogue_line(entry.next_id)


func line(cue: StringName) -> DialogueLine:
	if not _lines[cue]:
		_resolve(cue)
	return _lines[cue]


## Fixed books have no asynchronous mutations, so Dialogue Manager returns
## within this call. The catalog test visits every cue to enforce that contract.
func _resolve(cue: StringName) -> void:
	var entry := await _books[cue].get_next_dialogue_line(cue)
	_lines[cue] = entry
	_books.erase(cue)


## Dynamic offers bind after parsing. A renamed ship can contain arbitrary
## punctuation, including Dialogue Manager expressions and response tags.
func render(cue: StringName, bindings: Dictionary) -> DialogueLine:
	var template := line(cue)
	var entry := DialogueLine.new()
	entry.id = template.id
	entry.static_id = template.static_id
	entry.next_id = template.next_id
	entry.character = bindings.get("speaker", template.character)
	entry.text = bindings.get("body", template.text)
	if bindings.has("values"):
		entry.text = template.text % bindings["values"]
	entry.tags = template.tags
	if bindings.has("choices"):
		_fill_choices(entry, bindings.choices)
	else:
		entry.responses = template.responses
	return entry


## Inventory, changing prices and generated encounter choices have no fixed
## response count. Keep them as data, with the same numbered slots as the books.
func live(speaker: String, text: String, answers: Array = []) -> DialogueLine:
	var entry := DialogueLine.new()
	entry.character = speaker
	entry.text = text
	_fill_choices(entry, answers)
	return entry


func _fill_choices(entry: DialogueLine, answers: Array) -> void:
	for index in answers.size():
		var reply := DialogueResponse.new()
		reply.text = answers[index]
		reply.tags = PackedStringArray(["slot=%d" % (index + 1)])
		entry.responses.append(reply)


## Look up by outcome ID, so a hidden or reordered choice never changes
## the transaction associated with the remaining text.
func choice_label(cue: StringName, outcome: StringName) -> String:
	for response in line(cue).responses:
		if response.has_tag(outcome):
			return response.text
	push_error("Missing %s choice in %s" % [outcome, cue])
	return ""


func labels(cue: StringName) -> Array[String]:
	var result: Array[String] = []
	for reply in line(cue).responses:
		result.append(reply.text)
	return result


func action(cue: StringName, index: int) -> StringName:
	var replies := line(cue).responses
	if index < 0 or index >= replies.size() or replies[index].tags.is_empty():
		return &""
	return StringName(replies[index].tags[0])


func follow(cue: StringName, index := -1) -> DialogueLine:
	var entry := line(cue)
	var next: String = entry.next_id if index < 0 else entry.responses[index].next_id
	return _by_id.get(next)
