class_name PlayerStats extends Node

signal stats_changed

@export var max_hp: int = 100
@export var current_hp: int = 100
@export var max_stamina: int = 100
@export var current_stamina: int = 100
@export var base_melee_damage: int = 10
@export var base_reload_speed: float = 1.0
@export var sprint_drain_per_sec: float = 22.0
@export var stamina_regen_per_sec: float = 16.0
@export var stamina_regen_delay: float = 0.55

var _regen_cooldown: float = 0.0
var _stamina_f: float = 100.0


func _ready() -> void:
	_stamina_f = float(current_stamina)


func take_damage(amount: int) -> void:
	current_hp = maxi(current_hp - amount, 0)
	stats_changed.emit()


func heal(amount: int) -> void:
	current_hp = mini(current_hp + amount, max_hp)
	stats_changed.emit()


func can_sprint() -> bool:
	return _stamina_f > 1.0


func can_spend_stamina(amount: float) -> bool:
	return amount <= _stamina_f


func try_spend_stamina(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if not can_spend_stamina(amount):
		return false
	_stamina_f = maxf(_stamina_f - amount, 0.0)
	current_stamina = int(round(_stamina_f))
	_regen_cooldown = stamina_regen_delay
	stats_changed.emit()
	return true


func advance_stamina(delta: float, is_sprinting: bool, is_moving: bool) -> void:
	if is_sprinting and is_moving and can_sprint():
		_stamina_f = maxf(_stamina_f - sprint_drain_per_sec * delta, 0.0)
		_regen_cooldown = stamina_regen_delay
	else:
		_regen_cooldown = maxf(_regen_cooldown - delta, 0.0)
		if _regen_cooldown <= 0.0 and _stamina_f < float(max_stamina):
			_stamina_f = minf(_stamina_f + stamina_regen_per_sec * delta, float(max_stamina))
	var next := int(round(_stamina_f))
	if next != current_stamina:
		current_stamina = next
		stats_changed.emit()


func restore_stamina_full() -> void:
	restore_stamina(max_stamina)


func restore_stamina(amount: int) -> void:
	current_stamina = clampi(amount, 0, max_stamina)
	_stamina_f = float(current_stamina)
	_regen_cooldown = 0.0
	stats_changed.emit()
