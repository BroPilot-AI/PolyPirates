class_name StateMachine extends Node

@export var initial_state: State
var current_state: State


func _ready() -> void:
	for child in get_children():
		if child is State:
			child.state_machine = self
	if initial_state:
		_enter(initial_state)


func transition(to: State) -> void:
	if current_state:
		current_state.exit()
	_enter(to)


func _enter(s: State) -> void:
	current_state = s
	s.enter()


func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)


func _input(event: InputEvent) -> void:
	if current_state:
		current_state.handle_input(event)
