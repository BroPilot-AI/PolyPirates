extends RefCounted
## Geometry for open-water interactions. All coordinates passed to group are
## world points, while timbers, tackle and cloth are local to their group.

const NET_DROP := preload("res://src/world/net_sink.tres")
const OAK := Color("563924")
const TAR := Color("30262a")
const BRASS := Color("efac42")
const CORK := Color("e36531")
const BLUE := Color("228ff5")
const ROPE := Color("ccb280")
const ROCK := preload("res://Assets/PolygonPirates/Prefabs/Environments/SM_Env_Rock_Large_01.tscn")
const BARREL := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Barrel_01.tscn")
const WRECK := preload("res://Assets/models/props/broken_shipwreck_ribs.glb")
const STRONGBOX := preload("res://Assets/models/props/brass_salvage_strongbox.glb")
const NET := preload("res://Assets/models/props/submerged_net_floats.glb")


## Use the visible mesh only. A swimmer can approach the knots from either side.
static func dressing(parent: Node3D, scene: PackedScene, at: Vector3, size: Vector3) -> MeshInstance3D:
	var part := scene.instantiate() as MeshInstance3D
	for child in part.get_children():
		part.remove_child(child)
		child.free()
	var box := part.mesh.get_aabb()
	part.scale = size / box.size
	part.position = at - part.scale * box.get_center()
	part.visibility_range_end = 95.0
	parent.add_child(part)
	return part


static func model(parent: Node3D, scene: PackedScene, at: Vector3, yaw := 0.0) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.rotation.y = yaw
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 150.0
	parent.add_child(prop)
	return prop


static func float_ring(parent: Node3D, at: Vector3, color: Color, glowing := false) -> MeshInstance3D:
	var part := plank(parent, at, Vector3.ONE, color, glowing)
	var ring := CylinderMesh.new()
	ring.radial_segments = 8
	ring.top_radius = 0.23
	ring.bottom_radius = 0.4
	ring.height = 0.38
	ring.material = part.mesh.material
	part.mesh = ring
	return part


static func group(parent: Node, title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	parent.add_child(node)
	node.global_position = at
	return node


static func plank(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color == BRASS:
		material.metallic = 0.86
		material.roughness = 0.28
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.2
	shape.material = material
	part.mesh = shape
	part.position = at
	part.visibility_range_end = 150.0
	parent.add_child(part)
	return part


static func wreck(parent: Node, case_at: Vector3) -> Node3D:
	var ribs := group(parent, "CourierWreck", case_at)
	# The model has three frames. This stump makes the one with the blue sleeve the third.
	var post := plank(ribs, Vector3(-1.4, 1.2, -3.06), Vector3(0.46, 3.4, 0.5), TAR)
	post.rotation.z = 0.24
	plank(ribs, Vector3(0.2, -0.4, -3.06), Vector3(4.6, 0.32, 0.5), OAK)
	model(ribs, WRECK, Vector3.DOWN * 0.5, -PI / 2)
	# The model's sleeve does not glow, and the quest has to work after dark.
	plank(ribs, Vector3(-2.425, 5.27, 0), Vector3(0.66, 0.46, 0.51), BLUE, true).name = "BlueSleeve"
	dressing(ribs, ROCK, Vector3(0, -3.5, -3), Vector3(11, 6.5, 17))
	dressing(ribs, BARREL, Vector3(0.33, 0.35, -2.3), Vector3(0.75, 1.0, 0.75))
	for i in 4:
		plank(ribs, Vector3(i * 0.64 - 0.85, -0.28, -3), Vector3(0.6, 0.18, 8.0 - absf(i-1.5)), OAK)
	var chest := group(ribs, "BrassCase", case_at)
	model(chest, STRONGBOX, Vector3.UP * 0.12)
	# Brass studs and a sheltered sea-glass lens give the case a readable
	# silhouette after dark. Keep one short-range light with no shadows.
	plank(chest, Vector3(0, 0.37, 0.32), Vector3(0.18, 0.19, 0.05), BRASS)
	var lens := plank(chest, Vector3(0, 0.37, 0.355), Vector3(0.095, 0.105, 0.03), Color("6be6d7"), true)
	var glass := lens.mesh.material as StandardMaterial3D
	glass.roughness = 0.12
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.9
	var beacon := OmniLight3D.new()
	beacon.name = "CaseLantern"
	beacon.position = Vector3(0.0, 0.6, 0.54)
	beacon.light_color = Color("72eddb")
	beacon.light_energy = 0.72
	beacon.omni_range = 2.6
	beacon.distance_fade_enabled = true
	beacon.distance_fade_begin = 12
	beacon.distance_fade_length = 5
	chest.add_child(beacon)
	return chest


static func raft(parent: Node, title: String, at: Vector3, body: String) -> RigidBody3D:
	# The placement pass leaves actors on boat decks in their local pose.
	var platform := RigidBody3D.new()
	platform.freeze = true
	platform.collision_layer = 0
	platform.collision_mask = 0
	platform.name = title
	parent.add_child(platform)
	platform.global_position = at
	for i in range(-2, 3):
		plank(platform, Vector3(i * 0.31, 0, 0), Vector3(0.29, 0.23, 2.6 - absf(i) * 0.16), OAK)
	for z in [-0.8, 0.8]:
		plank(platform, Vector3(0, 0.1, z), Vector3(1.6, 0.11, 0.15), TAR)
	var actor := StoryCharacterFactory.spawn(platform, title + "Crew", body, at + Vector3.UP * 0.12, "")
	actor.rotation.y = PI / 2
	return platform


static func channel(parent: Node, start: Vector3) -> Node3D:
	var channel_root := group(parent, "LeewardPass", start)
	for side in [-1, 1]:
		var flank := group(channel_root, "PortRibs" if side < 0 else "StarboardRibs", start + Vector3(7, -0.7, side * 5.0))
		for i in 3:
			var post := plank(flank, Vector3(-3 + 3 * i, 0, 0), Vector3(0.55, 6.0 - i * 0.38, 0.55), TAR)
			post.rotation.z = 0.15 * (i - 1)
		for i in 5:
			plank(flank, Vector3(0, 0.45 * i - 0.5, side * 0.29), Vector3(9.0 - i * 0.45, 0.42, 0.17), OAK if i % 2 else TAR)
		var buoy := Vector3(28, 0.23, side * 5)
		dressing(channel_root, BARREL, buoy, Vector3(0.86, 1.1, 0.86))
		float_ring(channel_root, buoy + Vector3.UP * 0.68, Color("47e6a6"), true)
		dressing(flank, BARREL, Vector3(-3.3, 0.75, side * 1.0), Vector3(0.81, 1.16, 0.81)).rotation.z = 0.8
	return channel_root


static func net(parent: Node, at: Vector3, index: int) -> Node3D:
	var root := group(parent, "Net%d" % index, at)
	var depth := -at.y
	float_ring(root, Vector3.UP * (depth + 0.33), CORK)
	float_ring(root, Vector3.UP * (depth - 0.08), CORK).rotation.x = PI
	var stripe := float_ring(root, Vector3.UP * (depth + 0.13), Color.WHITE)
	var band := stripe.mesh as CylinderMesh
	band.top_radius = 0.406
	band.bottom_radius = 0.406
	band.height = 0.13
	# The natural reef stays after the net is cut.
	dressing(parent, ROCK, at + Vector3(0, -4.0, 0), Vector3(9, 5.6, 12))
	# From the top beam up to the floats.
	plank(root, Vector3.UP * (depth + 1.5) * 0.5, Vector3(0.05, depth - 1.5, 0.05), ROPE)
	model(root, NET, Vector3.DOWN * 1.41, PI / 2).name = "WeightedNet"
	return root


## The quest marker and the usable object vanish immediately. Only the
## released mesh falls away. Loading a saved cut never replays the drop.
static func release_net(root: Node3D) -> void:
	var mesh := root.get_node_or_null("WeightedNet") as Node3D
	if not mesh:
		return
	mesh.reparent(root.get_parent(), true)
	var origin := mesh.position
	var fall := mesh.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_method(func(t: float) -> void:
		mesh.position = origin + Vector3.DOWN * NET_DROP.sample(t)
	, 0.0, 1.0, 1.0)
	fall.tween_callback(mesh.queue_free)


static func school(parent: Node, at: Vector3, index: int) -> AmbientFishSchool:
	var fish := AmbientFishSchool.new()
	fish.fish_count = 6
	fish.random_seed += index
	fish.patrol_radius = 4.0
	fish.position = Vector3(at.x, 0, at.z)
	parent.add_child(fish)
	return fish
