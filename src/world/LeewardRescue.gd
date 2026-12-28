extends Node3D
## Only reaching open water is permanent. Reloading mid-tow puts the raft
## back at the lamp, even if the launch that was towing it is gone.
const Scenery := preload("res://src/world/CoastalScenery.gd")
const LIMIT := 22.0
const FINISH := 28.0
const ATTACH := 4.0
const ROPE_LENGTH := 3.6
signal rescued
var start: Vector3
var raft: RigidBody3D
var lamp: MeshInstance3D
var rope: MeshInstance3D
var boat: Node3D
var remaining := 0.0
var rearm := true
var elapsed := 0.0
var last_position: Vector3
var channel: Node3D


func setup(at: Vector3) -> void:
	start = at
	channel = Scenery.channel(self, start)
	raft = Scenery.raft(self, "Edda", start, "Smuggler_Fixer")
	Scenery.plank(raft, Vector3(0.55, 1.3, 0), Vector3(0.08, 2.6, 0.08), Scenery.TAR)
	lamp = Scenery.plank(raft, Vector3(0.55, 2.65, 0), Vector3(0.45, 0.62, 0.45), Scenery.BRASS, true)
	for y in [2.31, 2.99]:
		Scenery.plank(raft, Vector3(0.55, y, 0), Vector3(0.59, 0.10, 0.59), Scenery.TAR)
	for x in [-0.22, 0.22]:
		for z in [-0.22, 0.22]:
			Scenery.plank(raft, Vector3(0.55 + x, 2.65, z), Vector3(0.055, 0.62, 0.055), Scenery.TAR)
	rope = Scenery.plank(self, Vector3.ZERO, Vector3(0.045, 0.045, 1), Scenery.ROPE)
	rope.hide()


func target() -> Vector3:
	return start + Vector3.RIGHT * FINISH if remaining > 0 else start


func tick(delta: float, craft: Node3D) -> void:
	elapsed += delta
	# Both sides of the broken hull heel into the lane before it closes.
	var roll := 0.06 * sin(elapsed * 1.6) + 1.05 * smoothstep(0.5, 1.0, 1.0 - remaining / LIMIT) if remaining > 0 else 0.0
	channel.get_node("PortRibs").rotation.x = roll
	channel.get_node("StarboardRibs").rotation.x = -roll
	lamp.visible = remaining > 0 or fmod(elapsed, 1.4) < 0.72
	if remaining <= 0:
		raft.global_position.y = 0.14 + Ocean.surface_at(raft, start)
		if not is_instance_valid(craft) or craft.global_position.distance_to(start) > ATTACH:
			rearm = true
			return
		if not rearm:
			return
		boat = craft
		last_position = craft.global_position
		remaining = LIMIT
		Events.toast_requested.emit("LINE FAST", "Row east through the ribs. Pull the raft past the green buoys.")
	if not is_instance_valid(boat) or craft != boat:
		_release()
		return
	remaining -= delta
	var here := boat.global_position
	var local := here - start
	# Reject jumps and missed gates even when the boat crosses a post between ticks.
	var jump := here.distance_to(last_position) > maxf(3.0, 10.0 * delta)
	last_position = here
	if remaining <= 0 or jump or local.x < -8.0 or absf(local.z) > (3.5 - 1.8 * roll if local.x < 12 else 5.0):
		_release()
		return
	var offset := (here - raft.global_position).slide(Vector3.UP)
	if offset.length() > ROPE_LENGTH:
		raft.global_position += offset.normalized() * (offset.length() - ROPE_LENGTH)
	raft.global_position.y = 0.14 + Ocean.surface_at(raft, raft.global_position)
	var line := here - raft.global_position
	rope.visible = line.length() > 0.3
	if rope.visible:
		rope.global_position = raft.global_position + line * 0.5 + Vector3.UP * 0.4
		rope.look_at(here + Vector3.UP * 0.4)
		rope.scale.z = line.length()
	if raft.global_position.x >= start.x + FINISH and absf(raft.global_position.z - start.z) < 5.0:
		remaining = 0
		boat = null
		rescued.emit()


func _release() -> void:
	remaining = 0
	boat = null
	rearm = false
	rope.hide()
	raft.global_position = start
	Events.toast_requested.emit("LINE SLIPPED", "Circle back to the flashing lantern. Approach from the west.")
