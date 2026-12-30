class_name PowderKeg
extends StaticBody3D

## Placeable/interactive powder keg — detonates for fort breach alternative.

signal detonated(keg: PowderKeg)

const KEG_SCENE := "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Barrel_01.tscn"
const BLAST_RADIUS := 6.0
const BLAST_DAMAGE := 80

var armed: bool = true
var fort_id: StringName = &""


func _ready() -> void:
	if ResourceLoader.exists(KEG_SCENE):
		var prop := load(KEG_SCENE).instantiate() as Node3D
		if prop:
			prop.scale = Vector3.ONE * 0.85
			add_child(prop)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.0, 0.8)
	shape.shape = box
	shape.position = Vector3(0, 0.5, 0)
	add_child(shape)
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 14
	prompt.outline_size = 4
	prompt.text = "POWDER KEG\n[E] DETONATE"
	prompt.position = Vector3(0, 1.6, 0)
	prompt.visible = false
	add_child(prompt)


func offer(on: bool) -> void:
	($Prompt as Label3D).visible = on and armed


func try_detonate(user: Node) -> bool:
	if not armed:
		return false
	armed = false
	_blast(user)
	detonated.emit(self)
	queue_free()
	return true


func _blast(user: Node) -> void:
	var origin := global_position
	PolishAudio.play_explosion(origin, 1.0)
	FeelPass.pulse_explosion(1.0)
	var root := get_tree().current_scene
	if root:
		_damage_tree(root, origin, user)
	Events.toast_requested.emit("POWDER KEG", "The charge goes up!")
	if fort_id != &"":
		GameState.story_state.set_flag(StringName("fort_keg_breach_%s" % String(fort_id)), true)


func _damage_tree(node: Node, origin: Vector3, user: Node) -> void:
	if node is Node3D:
		var n3 := node as Node3D
		if n3.global_position.distance_to(origin) <= BLAST_RADIUS and node != user and node.has_method("take_damage"):
			node.take_damage(BLAST_DAMAGE, user)
	for child in node.get_children():
		_damage_tree(child, origin, user)
