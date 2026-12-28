class_name InteriorCatalog
extends RefCounted

## Synty Polygon Pirates interiors. Shops / most shanties / House 02–03 already
## ship ConcavePolygon collision (hollow). The tavern bar and House 01 wrap a
## convex hull — convert those to trimesh so the player can walk in.

const P := "res://Assets/PolygonPirates/Prefabs/Props/"

const ROLE_BY_PREFIX: Array[Array] = [
	["SM_Bld_Shop_", &"shop"],
	["SM_Bld_Shanty_Preset_Bar", &"tavern"],
	["SM_Bld_Rickety_House_", &"home"],
	["SM_Bld_Shanty_Preset_", &"home"],
	["SM_Bld_Cuba_Hall_Front", &"tavern"],
	["SM_Bld_Cuba_Room_", &"home"],
	["SM_Bld_Shanty_Room_", &"home"],
	["SM_Bld_Fort_Room_", &"work"],
]

const TRIMESH_NAMES: Array[String] = [
	"SM_Bld_Rickety_House_01",
	"SM_Bld_Shanty_Preset_Bar_01",
	"SM_Bld_Shanty_Room_01",
	"SM_Bld_Shanty_Room_02",
	"SM_Bld_Shanty_Room_03",
	"SM_Bld_Cuba_Room_01",
	"SM_Bld_Cuba_Hall_Room_01",
	"SM_Bld_Cuba_Hall_Front_01",
	"SM_Bld_Fort_Room_01",
]

const FURNITURE: Dictionary = {
	&"shop": [
		{"scene": P + "SM_Prop_Table_01.tscn", "local": Vector3(0.0, 0.0, 0.55), "yaw": 0.0},
		{"scene": P + "SM_Prop_Crate_01.tscn", "local": Vector3(1.35, 0.0, 0.4), "yaw": 20.0},
		{"scene": P + "SM_Prop_Sack_01.tscn", "local": Vector3(-1.25, 0.0, 0.35), "yaw": -15.0},
		{"scene": P + "SM_Prop_Barrel_01.tscn", "local": Vector3(1.5, 0.0, -0.7), "yaw": 40.0},
		{"scene": P + "SM_Prop_Lantern_01.tscn", "local": Vector3(0.0, 1.65, 0.1), "yaw": 0.0},
	],
	&"tavern": [
		{"scene": P + "SM_Prop_Table_02.tscn", "local": Vector3(-1.1, 0.0, 0.35), "yaw": 8.0},
		{"scene": P + "SM_Prop_Stool_01.tscn", "local": Vector3(-1.1, 0.0, 1.05), "yaw": 0.0},
		{"scene": P + "SM_Prop_Stool_02.tscn", "local": Vector3(-0.45, 0.0, 0.35), "yaw": 90.0},
		{"scene": P + "SM_Prop_Barrel_03.tscn", "local": Vector3(1.4, 0.0, -0.55), "yaw": -25.0},
		{"scene": P + "SM_Prop_Barrel_05.tscn", "local": Vector3(1.7, 0.0, 0.15), "yaw": 10.0},
		{"scene": P + "SM_Prop_Lantern_02.tscn", "local": Vector3(0.2, 1.55, 0.0), "yaw": 0.0},
	],
}


static func scene_key(node: Node) -> String:
	var n := String(node.name)
	if n.contains("SM_Bld_"):
		var idx := n.find("SM_Bld_")
		return n.substr(idx)
	var path := String(node.scene_file_path)
	if path.contains("SM_Bld_"):
		return path.get_file().get_basename()
	if bool(node.get_meta("synty_tavern", false)):
		return "SM_Bld_Shanty_Preset_Bar_01"
	return n


static func role_for_scene(scene_name: String) -> StringName:
	for pair in ROLE_BY_PREFIX:
		if scene_name.begins_with(String(pair[0])):
			return pair[1]
	return &""


static func role_for_node(node: Node) -> StringName:
	return role_for_scene(scene_key(node))


static func needs_trimesh(scene_name: String) -> bool:
	for key in TRIMESH_NAMES:
		if scene_name.begins_with(key):
			return true
	return false


## Furniture the captain cannot walk through; small things on it stay loose.
const SOLID_FURNITURE: Array[String] = ["Table", "Counter", "Bench", "Barrel", "Crate", "Chest", "Stool", "Bed"]


static func is_solid_furniture(scene_path: String) -> bool:
	var file := scene_path.get_file()
	return SOLID_FURNITURE.any(func(token: String) -> bool: return file.contains(token))


static func furniture_for(role: StringName) -> Array:
	return FURNITURE.get(role, [])


static func tavern_drink_price() -> int:
	return 5


static func sip_rum() -> Dictionary:
	var price := tavern_drink_price()
	if GameState.gold < price:
		return {"ok": false, "reason": "gold", "price": price}
	GameState.gold -= price
	Events.gold_changed.emit(-price)
	return {"ok": true, "price": price, "heal": 15}


static func counter_goods(island_id: StringName) -> Array[String]:
	var StallCat = load("res://src/economy/MarketStallCatalog.gd")
	if StallCat:
		var goods: Array[String] = StallCat.goods_for(island_id, 0)
		if not goods.is_empty():
			return goods
	return ["rum", "cloth", "timber"]


static func make_walkable(building: Node3D) -> bool:
	if building == null:
		return false
	var mesh := _find_mesh(building)
	var col := _find_collision(building)
	if mesh == null or mesh.mesh == null or col == null:
		return false
	if col.shape is ConcavePolygonShape3D:
		return false
	var trimesh := mesh.mesh.create_trimesh_shape()
	if trimesh == null:
		return false
	if trimesh is ConcavePolygonShape3D:
		(trimesh as ConcavePolygonShape3D).backface_collision = true
	col.shape = trimesh
	return true


static func floor_local_y(building: Node3D) -> float:
	var mesh := _find_mesh(building)
	if mesh == null or mesh.mesh == null:
		return 0.04
	return mesh.mesh.get_aabb().position.y + 0.04


static func stand_local(building: Node3D) -> Vector3:
	var mesh := _find_mesh(building)
	var y := floor_local_y(building)
	var measured: Variant = STAND_BY_SCENE.get(scene_key(building))
	if measured is Vector3:
		return measured
	if mesh == null or mesh.mesh == null:
		return Vector3(0.0, y, 0.4)
	var aabb := mesh.mesh.get_aabb()
	return Vector3(aabb.get_center().x, y, aabb.get_center().z)


## Walk-in doorways measured on the bare prefabs (2026-12-20): from the stand, open at knee,
## chest and head height in both the collision shell and the visible mesh. The shops open
## on their +Z stall front and the tavern through its -X gable door, not the min-Z face.
## Other interior prefabs have no visible opening (closed plank doors), so they keep the
## min-Z default. Local XZ; the floor height comes from floor_local_y().
const DOOR_XZ_BY_SCENE := {
	"SM_Bld_Shop_01": Vector2(0.15, 1.71),
	"SM_Bld_Shop_02": Vector2(2.9, 1.42),
	"SM_Bld_Shop_03": Vector2(0.08, 1.84),
	"SM_Bld_Shanty_Preset_Bar_01": Vector2(-4.8, 0.66),
}

## Keepers stand on the deck boards, above the foot of the mesh that
## floor_local_y() reads.
const STAND_BY_SCENE := {
	"SM_Bld_Shop_01": Vector3(0.0, 0.17, 0.0),
	"SM_Bld_Shop_02": Vector3(0.8, 0.17, 0.0),
	"SM_Bld_Shop_03": Vector3(0.0, 0.2, 0.0),
	"SM_Bld_Shanty_Preset_Bar_01": Vector3(0.0, 0.43, 0.66),
}

## Floors too high above the street to walk onto get steps against this edge of the
## deck: its middle, at the height of the boards.
const DOORSTEP_BY_SCENE := {
	"SM_Bld_Shanty_Preset_Bar_01": Vector3(-3.35, 0.41, 0.7),
}


static func door_local(building: Node3D) -> Vector3:
	var mesh := _find_mesh(building)
	var y := floor_local_y(building)
	var measured: Variant = DOOR_XZ_BY_SCENE.get(scene_key(building))
	if measured is Vector2:
		return Vector3(measured.x, y, measured.y)
	if mesh == null or mesh.mesh == null:
		return Vector3(0.0, y, -1.6)
	var aabb := mesh.mesh.get_aabb()
	var depth := minf(0.55, aabb.size.z * 0.18)
	return Vector3(aabb.get_center().x, y, aabb.position.z + depth)


## A spot outside the +Z face, which a settlement turns to its square.
static func front_local(building: Node3D, distance: float) -> Vector3:
	var mesh := _find_mesh(building)
	if mesh == null or mesh.mesh == null:
		return Vector3(0.0, 0.0, distance)
	var box := mesh.mesh.get_aabb()
	return Vector3(box.get_center().x, floor_local_y(building), box.end.z + distance)


static func clamp_furniture_local(building: Node3D, local: Vector3) -> Vector3:
	var mesh := _find_mesh(building)
	if mesh == null or mesh.mesh == null:
		return local
	var aabb := mesh.mesh.get_aabb()
	var half_x := aabb.size.x * 0.5 - 0.35
	var half_z := aabb.size.z * 0.5 - 0.35
	var center := aabb.get_center()
	if half_x < 0.2:
		local.x = center.x
	else:
		local.x = clampf(local.x, center.x - half_x, center.x + half_x)
	if half_z < 0.2:
		local.z = center.z
	else:
		local.z = clampf(local.z, center.z - half_z, center.z + half_z)
	return local


static func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found:
			return found
	return null


static func _find_collision(node: Node) -> CollisionShape3D:
	if node is CollisionShape3D:
		return node as CollisionShape3D
	for child in node.get_children():
		var found := _find_collision(child)
		if found:
			return found
	return null
