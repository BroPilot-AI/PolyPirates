extends Node
## Resolve the fixed, side-effect-free lines once. The directors still own
## timing, transactions and save flags. Never compile player-supplied text.
const SOURCE := "res://src/story/voyage.dialogue"
var _lines: Dictionary[StringName, DialogueLine] = {}
var _by_id: Dictionary[String, DialogueLine] = {}


func _ready() -> void:
	var book: DialogueResource = DialogueManager.create_resource_from_text(FileAccess.get_file_as_string(SOURCE))
	for cue in book.get_cues():
		var entry := await book.get_next_dialogue_line(cue)
		_lines[cue] = entry
		_by_id[entry.id] = entry
		# A jump after a spoken line has its own ID. Resolve it through DM.
		if entry.responses.is_empty():
			_by_id[entry.next_id] = await book.get_next_dialogue_line(entry.next_id)


func line(cue: StringName) -> DialogueLine:
	return _lines[cue]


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
