extends Node3D
## Only the current signal has geometry. The saved record holds its origin
## and which job the captain took. No extra traffic ships or physics hulls.
const Art := preload("res://src/world/CoastalScenery.gd")
const CRATE := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Crate_Covered_01.tscn")
const BOTTLE := preload("res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bottle_01.tscn")
const WRECK := preload("res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Shipwreck_01.tscn")
const KINDS := [&"cargo_field", &"drifting_survivor", &"message_bottle", &"burning_merchant"]
const START := -1
var kind: StringName
var choice := START
var contact: Node3D
var marker: Label3D
var wreck: Node3D


func setup(id: StringName, origin: Vector3, stage := START) -> void:
	kind = id
	global_position = origin
	if kind == &"burning_merchant":
		wreck = Art.dressing(self, WRECK, Vector3(0, -0.25, -7), Vector3(12, 5, 5))
		Art.plank(self, Vector3(0, 2.5, -7), Vector3(0.15, 6, 0.15), Art.OAK)
		Art.plank(self, Vector3(1, 5, -7), Vector3(2, 1, 0.1), Art.CORK, true)
	advance(stage)


func advance(stage: int) -> void:
	choice = stage
	if is_instance_valid(contact):
		contact.queue_free()
	var at := global_position
	if choice >= 0:
		at += Vector3(9, 0, -6)
	if diving():
		at.y = -3.4
	if kind == &"drifting_survivor" or (kind == &"burning_merchant" and choice == 0):
		contact = Art.raft(self, "Castaway", at, "Character_Pirate_Seaman_01")
	else:
		contact = Art.group(self, "Flotsam", at)
		if kind == &"message_bottle":
			Art.plank(contact, Vector3.ZERO, Vector3(1.1, 0.12, 0.55), Art.OAK)
			Art.dressing(contact, BOTTLE, Vector3(0, 0.45, 0), Vector3(0.3, 0.78, 0.3))
		else:
			Art.dressing(contact, CRATE, Vector3(0, 0.25, 0), Vector3(1.45, 1.1, 1.3))
			Art.plank(contact, Vector3(0, 0.84, 0), Vector3(1.48, 0.08, 0.22), Art.CORK, true)
	marker = Label3D.new()
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.font_size = 32
	marker.outline_size = 9
	marker.position.y = 2.8
	marker.modulate = Color(1, 0.86, 0.35)
	contact.add_child(marker)
	marker.add_to_group(&"far_label")


func diving() -> bool:
	return kind == &"burning_merchant" and choice == 1


func update_marker(tracker: Node3D, aboard: bool, swimming: bool) -> void:
	if not diving():
		contact.global_position.y = 0.16 + Ocean.surface_at(contact, contact.global_position)
	var gap := tracker.global_position.distance_to(contact.global_position)
	marker.text = hint(aboard, swimming, tracker.global_position)
	marker.visible = gap <= 75.0


func can_reach(aboard: bool, swimming: bool, position: Vector3) -> bool:
	if aboard or not is_instance_valid(contact):
		return false
	if diving() and (not swimming or position.y > -1.6):
		return false
	return position.distance_to(contact.global_position) <= (2.2 if diving() else 4.0)


func hint(aboard: bool, swimming: bool, at: Vector3) -> String:
	if aboard:
		return "Anchor and row or swim  •  %.0f m" % at.distance_to(contact.global_position)
	if not can_reach(aboard, swimming, at):
		return "Dive for the hold  •  C descend" if diving() else "Row or swim closer"
	if diving():
		return "E  RECOVER STRONGBOX"
	if kind == &"message_bottle":
		return "E  READ BOTTLE"
	if kind == &"drifting_survivor":
		return "E  REACH THE SAILOR"
	if kind == &"burning_merchant":
		return "E  HAUL ABOARD" if choice == 0 else "E  INSPECT WRECK"
	return "E  LASH SECOND CRATE" if choice == 0 else "E  INSPECT CARGO"
