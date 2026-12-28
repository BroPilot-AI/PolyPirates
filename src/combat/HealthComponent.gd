class_name HealthComponent
extends Node

@export var max_hp: int = 100
@export var current_hp: int = 100
@export var invulnerable: bool = false

signal hp_changed(new_hp: int, max_hp: int)
signal died()


func damage(amount: int) -> void:
	if invulnerable:
		return
	set_hp(current_hp - amount)
	hp_changed.emit(current_hp, max_hp)
	if is_dead():
		died.emit()


func heal(amount: int) -> void:
	set_hp(current_hp + amount)
	hp_changed.emit(current_hp, max_hp)


func set_hp(value: int) -> void:
	current_hp = clampi(value, 0, max_hp)


func is_dead() -> bool:
	return current_hp <= 0


func reset() -> void:
	current_hp = max_hp
	invulnerable = false
