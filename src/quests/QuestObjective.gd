class_name QuestObjective extends Resource

@export var objective_type: String = "goto"
@export var target_id: String = ""
@export var target_count: int = 1
@export var current_count: int = 0
@export var description: String = ""


func is_complete() -> bool:
	return current_count >= target_count


func progress(amount: int = 1) -> void:
	current_count += amount
