extends Node3D
## Local +Z faces the entry. The passage stays open behind the wreck,
## so a diver can surface in the chamber or swim through to daylight.
const Art := preload("res://src/world/CoastalScenery.gd")
const CHEST := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Chest_01.tscn")
const KEEL := &"the_widows_keel"
const BELL := &"the_bell_below"
const SITES := {KEEL: &"widow_cave", BELL: &"fog_ladder"}
const LEADS := {KEEL: &"minor_hook_done_broken_keel_yard", BELL: &"minor_hook_done_salt_mirror"}
var plate: Node3D
var cache: Node3D


func build(id: StringName) -> void:
	var amber := id == BELL
	var light := Color("ffac34") if amber else Color("49ffc0")
	if amber:
		rotation.y = PI
	var side := -1.0 if amber else 1.0
	# Broken ribs, a flooded sill, then a pocket of air above the cargo.
	for i in 4:
		var z := 7.5 - 5.0 * i
		for sign_x in [-1, 1]:
			_rock(Vector3(sign_x * (7.2 + 0.4 * (i % 2)), -1, z), Vector3(9, 16, 10))
		_rock(Vector3(0, 5.6 + (i % 2), z), Vector3(18, 6, 11))
		Art.plank(self, Vector3(-2.35 * side, -3.2, z), Vector3(0.22, 0.5, 0.22), light, true)
	_rock(Vector3(0, 2.2, 8), Vector3(13, 7, 6))
	_rock(Vector3(0, -9, 0), Vector3(19, 4, 29))
	plate = Art.group(self, "Mooring", to_global(Vector3(-1.8 * side, 0, 14)))
	Art.plank(plate, Vector3.DOWN * 3.0, Vector3(0.22, 9.6, 0.22), Art.TAR)
	Art.plank(plate, Vector3.UP * 0.7, Vector3(1.25, 0.62, 0.28), Art.BRASS)
	Art.float_ring(plate, Vector3.UP * 1.8, light, true)
	cache = Art.group(self, "WreckCache", to_global(Vector3(side, -3.8, -4)))
	Art.dressing(cache, CHEST, Vector3.ZERO, Vector3(1.3, 0.9, 0.84))
	Art.plank(cache, Vector3.UP * 0.48, Vector3(0.75, 0.1, 0.24), light, true)
	for i in range(-2, 3):
		Art.plank(self, Vector3(side + 0.49 * i, -4.25, -4), Vector3(0.45, 0.2, 4.7 - abs(i) * 0.65), Art.OAK)
	for x in [-1, 1]:
		Art.plank(self, Vector3(side + x, -5.9, -4), Vector3(0.32, 4, 0.36), Art.TAR).rotation.z = x * 0.22
	cache.visible = not GameState.campaign_state.is_quest_complete(id)


func _rock(at: Vector3, size: Vector3) -> void:
	var rock := Art.dressing(self, Art.ROCK, at, size)
	rock.visibility_range_end = 380.0
	rock.create_trimesh_collision()
