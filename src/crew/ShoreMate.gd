extends StreetCutlassPirate
## A named crew member on foot with the captain. The director says where to walk
## and whom to fight; the captain's blows pass him by and he is only ever knocked out.

signal knocked_out(mate: Node)

const FIRST_SWING := 0.4

## Untyped: the foe may be freed while he is still set.
var foe = null
## Bookkeeping for the director: where he last made headway and how long ago.
var mark := Vector3.INF
var held := 0.0
var running := false
## The director's clock time before which nowhere hidden is looked for again.
var retry_at := 0.0


func _ready() -> void:
	super()
	remove_from_group("enemies")
	add_to_group(CREW_GROUP)
	cutlass.visible = false


func engage(target: Node3D) -> void:
	foe = target
	if not combat_enabled:
		turn_hostile(FIRST_SWING)
		$EnemyMarker.visible = false


func ease_off() -> void:
	foe = null
	if combat_enabled:
		stand_down()
		cutlass.visible = false


func take_damage(amount: int, attacker: Node) -> void:
	if attacker is Player:
		return
	super(amount, attacker)


func _pick_target() -> Node3D:
	if is_instance_valid(foe) and not foe.get("is_defeated"):
		return foe
	return null


func _wants_player_fight() -> bool:
	return false


func _is_captains_business(_attacker: Node) -> bool:
	return false


func _on_died() -> void:
	if is_defeated:
		return
	is_defeated = true
	_attack_in_progress = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_play(&"pistol_death", 0.1)
	knocked_out.emit(self)
