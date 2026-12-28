class_name PistolAmmo
extends RefCounted

signal state_changed(ammo: int, reloading: bool)

var ammo: int = 1
var max_ammo: int = 1
var reloading: bool = false


func configure(capacity: int) -> void:
	max_ammo = maxi(capacity, 1)
	ammo = max_ammo
	reloading = false
	state_changed.emit(ammo, reloading)


func try_fire() -> bool:
	if ammo <= 0 or reloading:
		return false
	ammo -= 1
	state_changed.emit(ammo, reloading)
	return true


func begin_reload() -> bool:
	if ammo >= max_ammo or reloading:
		return false
	reloading = true
	state_changed.emit(ammo, reloading)
	return true


func finish_reload() -> void:
	ammo = max_ammo
	reloading = false
	state_changed.emit(ammo, reloading)
