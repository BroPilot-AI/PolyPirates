extends StaticBody3D
## Deck of a haven dock: origin at the landward end on plank height, +Z out to sea.

const EDGE := 0.3
## Posts and bollards stand along both sides, so nobody lands closer to them than this.
const SIDE_ROOM := 0.9
const RAMP := 0.9
const THICKNESS := 0.5

var _half_width := 1.0
var _length := 1.0


func setup(width: float, length: float) -> void:
	_half_width = width * 0.5
	_length = length
	var corners := PackedVector3Array()
	for x in [-_half_width, _half_width]:
		corners.append_array([
			Vector3(x, 0.0, 0.0), Vector3(x, 0.0, length),
			Vector3(x, -THICKNESS, -RAMP), Vector3(x, -THICKNESS, length),
		])
	var slab := ConvexPolygonShape3D.new()
	slab.points = corners
	var collision := CollisionShape3D.new()
	collision.shape = slab
	add_child(collision)
	add_to_group("climb_surface")
	add_to_group("haven_dock")


func launch_head() -> Vector3:
	return to_global(Vector3(0, 0, _length - EDGE))


func serves(ship_position: Vector3, reach: float) -> bool:
	var local := to_local(ship_position)
	return local.z >= 0.0 and absf(local.x) <= 18.0 and ship_position.distance_to(launch_head()) <= reach


func on_planks(at: Vector3) -> bool:
	var local := to_local(at)
	return absf(local.x) <= _half_width and local.z >= 0.0 and local.z <= _length and absf(local.y) <= 0.5


## Spot on the planks closest to a swimmer or a ship alongside.
func get_climb_point(from_world: Vector3) -> Vector3:
	var local := to_local(from_world)
	var side := maxf(_half_width - SIDE_ROOM, 0.0)
	return to_global(Vector3(clampf(local.x, -side, side), 0.0, clampf(local.z, EDGE, _length - EDGE)))
