class_name HorizonSkyDirector
extends Node

## Distant Background_Island silhouettes + low-poly Cloud meshes at the world rim.
## Pure composition beauty — no collision, no FEEL-PASS rendering hacks.

const E := "res://Assets/PolygonPirates/Prefabs/Environments/"
const HORIZON_RADIUS := 1500.0
const ISLAND_SCENES: Array[String] = [
	"SM_Env_Background_Island_01.tscn",
	"SM_Env_Background_Island_02.tscn",
	"SM_Env_Background_Island_03.tscn",
	"SM_Env_Background_Island_04.tscn",
	"SM_Env_Background_Island_05.tscn",
	"SM_Env_Background_Island_06.tscn",
	"SM_Env_Background_Hills_01.tscn",
]
const CLOUD_SCENES: Array[String] = [
	"SM_Env_Cloud_01.tscn",
	"SM_Env_Cloud_02.tscn",
	"SM_Env_Cloud_03.tscn",
]

var world: WorldGame
var horizon_root: Node3D
var cloud_root: Node3D
var _cloud_bases: Array[Vector3] = []
var _elapsed: float = 0.0


func setup(owner_world: WorldGame) -> void:
	world = owner_world
	horizon_root = Node3D.new()
	horizon_root.name = "HorizonDressing"
	world.add_child(horizon_root)
	cloud_root = Node3D.new()
	cloud_root.name = "SkyClouds"
	world.add_child(cloud_root)
	_spawn_horizon_islands()
	_spawn_clouds()


func get_horizon_count() -> int:
	return horizon_root.get_child_count() if is_instance_valid(horizon_root) else 0


func get_cloud_count() -> int:
	return cloud_root.get_child_count() if is_instance_valid(cloud_root) else 0


func _process(delta: float) -> void:
	_elapsed += delta
	# Slow cloud drift — composition only.
	for i in mini(_cloud_bases.size(), cloud_root.get_child_count() if is_instance_valid(cloud_root) else 0):
		var cloud := cloud_root.get_child(i) as Node3D
		if not is_instance_valid(cloud):
			continue
		var base: Vector3 = _cloud_bases[i]
		cloud.global_position = base + Vector3(sin(_elapsed * 0.03 + float(i)) * 12.0, 0.0, cos(_elapsed * 0.02 + float(i) * 0.7) * 8.0)


func _spawn_horizon_islands() -> void:
	for i in ISLAND_SCENES.size():
		var path := E + ISLAND_SCENES[i]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var node := packed.instantiate() as Node3D
		if node == null:
			continue
		horizon_root.add_child(node)
		var angle := TAU * float(i) / float(ISLAND_SCENES.size()) + 0.35
		node.global_position = Vector3(cos(angle) * HORIZON_RADIUS, -2.0, sin(angle) * HORIZON_RADIUS)
		node.scale = Vector3.ONE * (18.0 + float(i % 3) * 4.0)
		node.rotation.y = -angle + PI
		_strip_collision(node)


func _spawn_clouds() -> void:
	var radius := 280.0
	for i in 9:
		var path := E + CLOUD_SCENES[i % CLOUD_SCENES.size()]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var node := packed.instantiate() as Node3D
		if node == null:
			continue
		cloud_root.add_child(node)
		var angle := TAU * float(i) / 9.0
		var base := Vector3(cos(angle) * radius, 55.0 + float(i % 3) * 8.0, sin(angle) * radius)
		node.global_position = base
		node.scale = Vector3.ONE * (6.0 + float(i % 4))
		_cloud_bases.append(base)
		_strip_collision(node)


func _strip_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_strip_collision(child)
