class_name StoryCharacterFactory
extends RefCounted

const STORY_NPC_SCENE := preload("res://src/story/StoryNPC.tscn")
const MALE_NPC_ANIMATED := preload("res://Assets/animations/npcs/male_npc_animated.glb")
const FEMALE_NPC_ANIMATED := preload("res://Assets/animations/npcs/mara_animated.glb")
const SYNTY_CHARACTER_MATERIAL := preload("res://Assets/PolygonPirates/Materials/PolygonPirates_Characters_Material_01_A_mat.tres")
const COLOUR_SHEET := "res://Assets/PolygonPirates/Textures/Texture_%02d_%s.png"
const LOOK_COUNT := 12
const UNIFORMED: Array[String] = ["Character_English_Soldier_01"]

## Animated NPCs use the Mixamo GLB rigs; SyntyRetarget dresses the rig body in the
## character's own Synty mesh. These lists pick the male or female animation set.
const MALE_ANIMATED_CHARACTERS: Array[String] = [
	"Character_Pirate_Deckhand_01",
	"Character_Pirate_Seaman_01",
	"Character_Pirate_Captain_01",
	"Character_Pirate_First_Mate_01",
	"Character_English_Soldier_01",
	"Character_English_Captain_01",
	"Character_Gentleman_01",
	"Character_Pirate_blackbeard_01",
	"Character_English_Govenor_01",
]
const FEMALE_ANIMATED_CHARACTERS: Array[String] = [
	"Character_Female_Pirate_01",
	"Character_Female_Wench_01",
	"Character_Governors_Daughter_01",
	"Islander_Matriarch",
	"Islander_Scout",
	"Smuggler_Fixer",
]

## Skull trophy and sabre baked into the female rig. Only armed women wear them.
const FEMALE_SKULL := "SM_Item_Skull_Attachment_01"
const FEMALE_SABRE := "SM_Wep_Sabre_01"
const UNARMED_WOMEN: Array[String] = [
	"Character_Female_Wench_01", "Character_Governors_Daughter_01",
	"Islander_Matriarch", "Islander_Scout", "Smuggler_Fixer",
]

## What tells apart story characters who share a body. "at" is the prop's place
## in the rig's rest pose: centimetres, +X the character's left, +Y front, -Z up.
const LOOKS: Dictionary = {
	&"nyx": {"show": [FEMALE_SKULL, FEMALE_SABRE]},
	&"nell": {
		"hide": [FEMALE_SKULL],
		"prop": "res://Assets/PolygonPirates/Prefabs/Props/SM_Prop_Parrot_01.tscn",
		"bone": "clavicle_l",
		"at": Vector3(15.0, -2.0, -146.0),
	},
	&"pearl": {
		"hide": [FEMALE_SKULL, FEMALE_SABRE],
		"prop": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Rope_Attachment_01.tscn",
		"bone": "Pelvis",
		"at": Vector3(18.0, 0.0, -97.0),
	},
}
## Turns a metre-scaled, Y-up prop into the rig's centimetre, -Z-up space.
const PROP_TO_RIG := Basis(Vector3(100.0, 0.0, 0.0), Vector3(0.0, 0.0, -100.0), Vector3(0.0, 100.0, 0.0))

## Townsfolk builds: skin thickness of torso and limbs (average, stocky, lean).
const BODY_BUILDS: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(1.25, 1.15), Vector2(0.85, 0.88)]
const TORSO_BONES: Array[String] = ["Pelvis", "spine_01", "spine_02", "spine_03"]
const LIMB_BONES: Array[String] = [
	"UpperArm_L", "UpperArm_R", "lowerarm_l", "lowerarm_r", "Thigh_L", "Thigh_R", "calf_l", "calf_r",
]


static func spawn(world: Node, node_name: String, character_name: String, position: Vector3, prompt_text: String) -> StoryNPC:
	var npc := STORY_NPC_SCENE.instantiate() as StoryNPC
	npc.name = node_name
	var old_model := npc.get_node_or_null("Model")
	if old_model:
		npc.remove_child(old_model)
		old_model.free()
	var model := _build_model_for_character(character_name)
	if model == null:
		npc.queue_free()
		return null
	model.name = "Model"
	npc.add_child(model)
	npc.character_source = StringName(character_name)
	var prompt := npc.get_node("Prompt") as Label3D
	prompt.text = prompt_text
	prompt.visible = false
	world.add_child(npc)
	npc.global_position = position
	return npc


static func build_model_for_character(character_name: String) -> Node3D:
	return _build_model_for_character(character_name)


static func uses_animated_library(character_name: String) -> bool:
	return animated_library_for(character_name) != null


static func animated_library_for(character_name: String) -> PackedScene:
	var base := character_name.get_file().get_basename()
	if base in MALE_ANIMATED_CHARACTERS:
		return MALE_NPC_ANIMATED
	if base in FEMALE_ANIMATED_CHARACTERS:
		return FEMALE_NPC_ANIMATED
	if SyntyRetarget.has_character(base):
		return MALE_NPC_ANIMATED
	return null


## Skin scale moves no joints, so animation and held props are unaffected. X runs
## along these bones, so scaling Y and Z changes thickness, not height.
static func apply_body_build(model: Node3D, build: int) -> void:
	var thickness := BODY_BUILDS[build % BODY_BUILDS.size()]
	for skeleton: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		for bone_name in TORSO_BONES + LIMB_BONES:
			var bone := skeleton.find_bone(bone_name)
			if bone >= 0:
				var width := thickness.x if bone_name in TORSO_BONES else thickness.y
				skeleton.set_bone_skin_scale(bone, Vector3(1.0, width, width))


static var _look_materials := {}

const SHIPWRIGHT_SKIN := ["#d9a079", "#b9814f", "#7a4b32"]
const SHIPWRIGHT_SCARF := ["#9c4a3c", "#c9962f", "#5b3f78", "#2f6f52"]
const SHIPWRIGHT_TROUSERS := ["#4f5f6d", "#6e3b38", "#3f5570", "#5a5338"]
const SHIPWRIGHT_HAIR := ["#8a4a2b", "#4a2f22", "#1f1a19"]

static func wear_look(model: Node3D, character_name: String, look: int) -> void:
	look = posmod(look, LOOK_COUNT)
	var clothes := look % 4
	var skin := floori(look / 4.0)
	if character_name in UNIFORMED:
		clothes = 0
	for mesh_instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh_instance.has_meta(SyntyRetarget.OWN_MATERIAL):
			mesh_instance.material_override = _own_look(mesh_instance, character_name, clothes, skin)
		else:
			mesh_instance.material_override = _sheet_material(clothes, skin)

static func _sheet_material(clothes: int, skin: int) -> Material:
	var path := COLOUR_SHEET % [clothes + 1, "ABC"[skin]]
	if _look_materials.has(path):
		return _look_materials[path]
	var material := SYNTY_CHARACTER_MATERIAL.duplicate() as BaseMaterial3D
	material.albedo_texture = load(path)
	_look_materials[path] = material
	return material

static func _own_look(mesh: MeshInstance3D, character_name: String, clothes: int, skin: int) -> Material:
	if character_name != "Townsfolk_Shipwright":
		return null
	var key := "ship_%d_%d" % [clothes, skin]
	if _look_materials.has(key):
		return _look_materials[key]
	var original_material := mesh.mesh.surface_get_material(0) as BaseMaterial3D
	if original_material == null or original_material.albedo_texture == null:
		return null
	var image := original_material.albedo_texture.get_image()
	if image == null:
		return null
	image = image.duplicate() # headless hands out the stored image itself
	image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			var swapped := false
			if _colour_matches(pixel, "#d9a079"):
				pixel = Color(SHIPWRIGHT_SKIN[skin])
				swapped = true
			elif _colour_matches(pixel, "#9c4a3c"):
				pixel = Color(SHIPWRIGHT_SCARF[clothes % SHIPWRIGHT_SCARF.size()])
				swapped = true
			elif _colour_matches(pixel, "#4f5f6d"):
				pixel = Color(SHIPWRIGHT_TROUSERS[clothes % SHIPWRIGHT_TROUSERS.size()])
				swapped = true
			elif _colour_matches(pixel, "#8a4a2b"):
				pixel = Color(SHIPWRIGHT_HAIR[skin % SHIPWRIGHT_HAIR.size()])
				swapped = true
			if swapped:
				image.set_pixel(x, y, pixel)
	var material := original_material.duplicate() as BaseMaterial3D
	material.albedo_texture = ImageTexture.create_from_image(image)
	_look_materials[key] = material
	return material

static func _colour_matches(pixel: Color, hex: String) -> bool:
	var target := Color(hex)
	return absf(pixel.r - target.r) <= 0.02 and absf(pixel.g - target.g) <= 0.02 and absf(pixel.b - target.b) <= 0.02


## Gives a factory-built character (model or NPC) its own silhouette.
static func apply_look(character: Node, look: StringName) -> void:
	if character == null or not LOOKS.has(look):
		return
	var entry: Dictionary = LOOKS[look]
	for prop_name: String in entry.get("show", []):
		_set_prop_visible(character, prop_name, true)
	for prop_name: String in entry.get("hide", []):
		_set_prop_visible(character, prop_name, false)
	if entry.has("prop"):
		_attach_look_prop(character, look, entry)


static func _set_prop_visible(node: Node, prop_name: String, shown: bool) -> void:
	for prop: MeshInstance3D in node.find_children(prop_name, "MeshInstance3D", true, false):
		prop.visible = shown


static func _attach_look_prop(character: Node, look: StringName, entry: Dictionary) -> void:
	var skeletons := character.find_children("*", "Skeleton3D", true, false)
	var scene := load(String(entry.prop)) as PackedScene
	if skeletons.is_empty() or scene == null:
		push_warning("No prop for look '%s'" % look)
		return
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone(String(entry.bone))
	if bone < 0:
		push_warning("Look '%s' has no bone '%s'" % [look, entry.bone])
		return
	var holder := BoneAttachment3D.new()
	holder.name = "Look_%s" % look
	holder.bone_name = String(entry.bone)
	skeleton.add_child(holder)
	var prop := scene.instantiate() as Node3D
	_disable_collision(prop)
	prop.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * Transform3D(PROP_TO_RIG, entry.at)
	holder.add_child(prop)


static func uses_mesh(npc: StoryNPC, expected_character_name: String) -> bool:
	if npc == null:
		return false
	if String(npc.character_source) == expected_character_name:
		return true
	var mesh := _find_visible_character_mesh(npc)
	return mesh != null and mesh.mesh != null and mesh.mesh.resource_path.to_lower().contains(expected_character_name.to_lower())


## Dresses a combat body (CutlassPirate or a scene inheriting it) as a Synty
## character: duel captains, cursed crew, skeletons. Props are left alone.
static func dress_combat_body(combat_body: Node, character_name: String) -> bool:
	var bodies := _skinned_bodies(combat_body)
	if bodies.is_empty() or not SyntyRetarget.dress(bodies[0], character_name):
		return false
	_apply_material_override(bodies[0], SYNTY_CHARACTER_MATERIAL)
	return true


static func _skinned_bodies(node: Node) -> Array[MeshInstance3D]:
	var bodies: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and mesh.get_parent() is Skeleton3D:
			bodies.append(mesh)
	return bodies


static func _build_model_for_character(character_name: String) -> Node3D:
	var base := character_name.get_file().get_basename()
	var animated := animated_library_for(base)
	if animated != null:
		var model := animated.instantiate() as Node3D
		# Match Player/StoryNPC.tscn: Mixamo mesh faces +Z, Godot forward is -Z.
		if is_zero_approx(model.rotation.y):
			model.rotation.y = PI
		_disable_collision(model)
		_apply_character_identity(model, base)
		_hide_baked_attachment_props(model)
		if base in UNARMED_WOMEN:
			_set_prop_visible(model, FEMALE_SKULL, false)
			_set_prop_visible(model, FEMALE_SABRE, false)
		return model
	var character_scene := load("res://Assets/PolygonPirates/Prefabs/Characters/%s.tscn" % base) as PackedScene
	if character_scene == null:
		return null
	var static_model := character_scene.instantiate() as Node3D
	_select_character_mesh(static_model, base)
	_disable_collision(static_model)
	return static_model


static func _apply_character_identity(model: Node3D, character_name: String) -> void:
	# Synty characters differ by mesh, not material: all share one atlas.
	var bodies := _skinned_bodies(model)
	if not bodies.is_empty() and not SyntyRetarget.dress(bodies[0], character_name):
		bodies[0].name = character_name
	_apply_material_override(model, SYNTY_CHARACTER_MATERIAL)


## male_npc_animated.glb bakes the same broken bag/potion meshes as the player GLB.
static func _hide_baked_attachment_props(model: Node3D) -> void:
	for prop: Node in model.find_children("*", "MeshInstance3D", true, false):
		if String(prop.name) in PlayerAppearance.HIDDEN_ATTACHMENT_PROPS:
			(prop as MeshInstance3D).visible = false


static func _apply_material_override(node: Node, material: Material) -> void:
	if node is MeshInstance3D and not node.has_meta(SyntyRetarget.OWN_MATERIAL):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh:
			for surface_index in mesh_instance.mesh.get_surface_count():
				mesh_instance.set_surface_override_material(surface_index, material)
	for child in node.get_children():
		_apply_material_override(child, material)


static func _select_character_mesh(node: Node, selected_name: String) -> void:
	if node is MeshInstance3D and String(node.name).begins_with("Character_"):
		var mesh := node as MeshInstance3D
		mesh.visible = String(node.name) == selected_name
		if mesh.visible and mesh.get_parent() is Skeleton3D:
			mesh.skeleton = NodePath("..")
	for child in node.get_children():
		_select_character_mesh(child, selected_name)


static func _disable_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_disable_collision(child)


static func _find_visible_character_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.visible and String(node.name).begins_with("Character_"):
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_visible_character_mesh(child)
		if found:
			return found
	return null
