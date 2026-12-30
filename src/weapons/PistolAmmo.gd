class_name PistolAmmo
extends RefCounted

signal state_changed(ammo: int, reloading: bool)

var ammo: int = 1
var max_ammo: int = 1
var reloading: bool = false
## Tells a reload from the one before it, which may have been broken off.
var reloads_begun: int = 0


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
	reloads_begun += 1
	state_changed.emit(ammo, reloading)
	return true


## Put away half loaded, so it has to be loaded from the start.
func cancel_reload() -> void:
	if reloading:
		reloading = false
		state_changed.emit(ammo, reloading)


func finish_reload() -> void:
	ammo = max_ammo
	reloading = false
	state_changed.emit(ammo, reloading)
