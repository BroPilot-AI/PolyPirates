class_name PlayerAppearance
extends RefCounted

## Applies dye/look materials and bone-attached cosmetics to the live player Model.

const Catalog := preload("res://src/player/PlayerAppearanceCatalog.gd")


static func get_appearance() -> Dictionary:
	var defaults: Dictionary = Catalog.get_default_appearance()
	var raw = GameState.story_state.get_flag(&"player_appearance", {})
	if not (raw is Dictionary) or (raw as Dictionary).is_empty():
		return defaults
	var appearance: Dictionary = (raw as Dictionary).duplicate(true)
	for key in defaults.keys():
		if not appearance.has(key):
			appearance[key] = defaults[key]
	if not appearance.has("owned") or not (appearance.owned is Array):
		appearance.owned = defaults.owned
	if not appearance.has("marks") or not (appearance.marks is Array):
		appearance.marks = []
	return appearance


static func set_appearance(appearance: Dictionary) -> void:
	GameState.story_state.set_flag(&"player_appearance", appearance.duplicate(true))


static func owns(item_id: StringName) -> bool:
	var appearance: Dictionary = get_appearance()
	var owned: Array = appearance.get("owned", [])
	return owned.has(String(item_id)) or owned.has(item_id)


static func grant(item_id: StringName) -> void:
	var appearance: Dictionary = get_appearance()
	var owned: Array = appearance.get("owned", []).duplicate()
	if not owned.has(String(item_id)) and not owned.has(item_id):
		owned.append(String(item_id))
	appearance.owned = owned
	set_appearance(appearance)


static func equip_slot(slot: String, item_id: StringName) -> bool:
	var entry: Dictionary = Catalog.get_entry(item_id)
	if entry.is_empty() and String(item_id) != "":
		return false
	if not owns(item_id) and int(entry.get("price", 0)) > 0:
		return false
	var appearance: Dictionary = get_appearance()
	match slot:
		"dye":
			appearance.dye = item_id
		"look":
			appearance.look = item_id
		"hat":
			appearance.hat = item_id
		"jewel":
			appearance.jewel = item_id
		_:
			return false
	set_appearance(appearance)
	return true


static func apply_to_player(player: Player) -> void:
	if not is_instance_valid(player):
		return
	var model := player.get_node_or_null("Model") as Node3D
	if model == null:
		return
	var appearance: Dictionary = get_appearance()
	var dye := StringName(appearance.get("dye", &"dye_01_a"))
	var look := StringName(appearance.get("look", &"look_fair"))
	var mat: StandardMaterial3D = Catalog.make_body_material(dye, look)
	_hide_broken_attachments(model)
	_apply_material(model, mat)
	_clear_cosmetics(model)
	_attach_cosmetic(model, StringName(appearance.get("hat", &"hat_none")))
	_attach_cosmetic(model, StringName(appearance.get("jewel", &"jewel_none")))
	# Mirror into inventory equipment slots for logbook/UI.
	if player.inventory:
		player.inventory.equip("coat", String(dye))
		player.inventory.equip("hat", String(appearance.get("hat", &"hat_none")))
		player.inventory.equip("trinket", String(appearance.get("jewel", &"jewel_none")))


const HIDDEN_ATTACHMENT_PROPS: Array[String] = ["SM_Item_Bag_Attachment_01", "SM_Item_Potion_Attachment_01"]


static func _hide_broken_attachments(model: Node3D) -> void:
	## The player_animated.glb export baked 100x-scaled bag/potion attachment
	## meshes (cm→m unit bug in the Blender export chain). They render as huge,
	## untextured white blobs around the pelvis. Hide them so appearance code
	## can attach properly scaled cosmetics instead. The baked nodes sit under
	## Pelvis descendants, not directly on the skeleton — walk everything.
	var to_hide: Array[Node] = []
	_collect_broken_attachments(model, to_hide)
	for node in to_hide:
		node.visible = false


static func _collect_broken_attachments(node: Node, out: Array[Node]) -> void:
	if node is MeshInstance3D and String(node.name) in HIDDEN_ATTACHMENT_PROPS:
		out.append(node)
	for child in node.get_children():
		_collect_broken_attachments(child, out)


static func _apply_material(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		# Keep weapon meshes alone — only body-ish meshes under Model.
		if not String(mesh.name).begins_with("Equipped"):
			mesh.material_override = material
	for child in node.get_children():
		if child.name in ["PistolAttachment", "LeftPistolAttachment", "SwordAttachment", "RifleAttachment", "AppearanceCosmetics"]:
			continue
		_apply_material(child, material)


static func _clear_cosmetics(model: Node3D) -> void:
	var skeleton := _find_skeleton(model)
	if skeleton == null:
		return
	var to_free: Array[Node] = []
	for child in skeleton.get_children():
		if String(child.name).begins_with("Cosmetic_"):
			to_free.append(child)
	for node in to_free:
		node.free()


static func _attach_cosmetic(model: Node3D, item_id: StringName) -> void:
	var entry: Dictionary = Catalog.get_entry(item_id)
	if entry.is_empty():
		return
	var scene_path := String(entry.get("scene", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	var skeleton := _find_skeleton(model)
	if skeleton == null:
		return
	var bone_name := String(entry.get("bone", "Head"))
	if skeleton.find_bone(bone_name) < 0:
		for candidate in ["Head", "mixamorig:Head", "head", "Spine2", "mixamorig:Spine2", "mixamorig_Spine2", "Hips", "mixamorig:Hips", "mixamorig_Hips", "mixamorig_Head"]:
			if skeleton.find_bone(candidate) >= 0:
				bone_name = candidate
				break
	if skeleton.find_bone(bone_name) < 0:
		return
	# BoneAttachment3D must be a child of Skeleton3D to track bones.
	var attachment := BoneAttachment3D.new()
	attachment.name = "Cosmetic_%s" % String(item_id)
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	var prop_scene := load(scene_path) as PackedScene
	if prop_scene == null:
		return
	var prop := prop_scene.instantiate() as Node3D
	if prop == null:
		return
	_disable_collision(prop)
	# Synty props are authored for cm-scale skeletons under Mixamo.
	var scale_factor := float(entry.get("scale", 0.7))
	prop.scale = Vector3.ONE * scale_factor * 100.0
	prop.position = entry.get("offset", Vector3.ZERO) as Vector3
	prop.rotation_degrees = entry.get("rotation_degrees", Vector3.ZERO) as Vector3
	attachment.add_child(prop)


static func _disable_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_collision(child)


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null
