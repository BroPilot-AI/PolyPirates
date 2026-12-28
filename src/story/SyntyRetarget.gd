class_name SyntyRetarget
extends RefCounted
## Synty characters bind Synty bone names (Hips, UpperLeg_L…). Our animated rigs
## (player/NPC GLBs) have the same joints at the same mesh-space positions (measured
## 2026-12-20: 0.0000 m apart) under other names. Renaming each bind and taking the
## rig's bind pose puts any extracted Synty character on the animated skeleton.

const EXTRACTED := "res://Assets/PolygonPirates/Models/Characters/extracted/"
## Our own bodies (tools/art/people), skinned to the rig's bone names. They keep
## their own material, so whoever paints characters skips a body with this meta.
const OWN_BODIES := "res://Assets/models/characters/"
const OWN_MATERIAL := &"own_material"
## The rig's first skin, kept so a dressed body can change again: our skins bind fewer bones.
const RIG_SKIN := &"rig_skin"
## Matches the Synty prefabs. At the default bias, automatic mesh LOD on the rig
## deletes thin disconnected parts: a skeleton loses its skull, ribs and arms.
const SYNTY_LOD_BIAS := 128.0
const SYNTY_TO_RIG := {
	"Root": "Pelvis", "Hips": "Pelvis", "Spine_01": "spine_01", "Spine_02": "spine_02",
	"Spine_03": "spine_03", "Neck": "neck_01", "Head": "head", "Eyes": "eyes", "Eyebrows": "eyebrows",
	"Clavicle_L": "clavicle_l", "Shoulder_L": "UpperArm_L", "Elbow_L": "lowerarm_l", "Hand_L": "Hand_L",
	"Thumb_01_L": "thumb_01_l", "Thumb_02_L": "thumb_02_l", "Thumb_03_L": "thumb_03_l",
	"IndexFinger_01_L": "indexFinger_01_l", "IndexFinger_02_L": "indexFinger_02_l",
	"IndexFinger_03_L": "indexFinger_03_l", "IndexFinger_04_L": "indexFinger_04_l",
	"Finger_01_L": "finger_01_l", "Finger_02_L": "finger_02_l", "Finger_03_L": "finger_03_l",
	"Finger_04_L": "finger_04_l",
	"Clavicle_R": "clavicle_r", "Shoulder_R": "UpperArm_R", "Elbow_R": "lowerarm_r", "Hand_R": "Hand_R",
	"Thumb_01_R": "thumb_01_r", "Thumb_02_R": "thumb_02_r", "Thumb_03_R": "thumb_03_r",
	"IndexFinger_01_R": "indexFinger_01_r", "IndexFinger_02_R": "indexFinger_02_r",
	"IndexFinger_03_R": "indexFinger_03_r", "IndexFinger_04_R": "indexFinger_04_r",
	"Finger_01_R": "finger_01_r", "Finger_02_R": "finger_02_r", "Finger_03_R": "finger_03_r",
	"Finger_04_R": "finger_04_r",
	"UpperLeg_L": "Thigh_L", "LowerLeg_L": "calf_l", "Ankle_L": "Foot_L", "Ball_L": "ball_l", "Toes_L": "toes_l",
	"UpperLeg_R": "Thigh_R", "LowerLeg_R": "calf_r", "Ankle_R": "Foot_R", "Ball_R": "ball_r", "Toes_R": "toes_r",
}

static var _rig_skins := {}
static var _own_meshes := {}


static func has_character(character_name: String) -> bool:
	var base := character_name.get_file().get_basename()
	if is_own_body(base):
		return true
	return ResourceLoader.exists(EXTRACTED + base + ".mesh") and ResourceLoader.exists(EXTRACTED + base + "_skin.tres")


static func is_own_body(base: String) -> bool:
	return ResourceLoader.exists(OWN_BODIES + base + ".glb")


## Swaps a rig body (a skinned MeshInstance3D of an animated GLB) to the character's
## mesh. Leaves the body untouched and returns false if it can't.
static func dress(body: MeshInstance3D, character_name: String) -> bool:
	var base := character_name.get_file().get_basename()
	if body == null or body.skin == null or not has_character(base):
		return false
	if not body.has_meta(RIG_SKIN):
		body.set_meta(RIG_SKIN, body.skin)
	var skin := rig_skin_for(base, body.get_meta(RIG_SKIN) as Skin)
	if skin == null:
		return false
	if is_own_body(base):
		body.mesh = _own_meshes[base]
		body.material_override = null
		body.set_meta(OWN_MATERIAL, true)
	else:
		body.mesh = load(EXTRACTED + base + ".mesh") as Mesh
		body.remove_meta(OWN_MATERIAL)
	body.skin = skin
	body.lod_bias = SYNTY_LOD_BIAS
	body.name = base
	return true


## The character's Synty skin with each bind renamed to the rig bone and given the
## rig's bind pose. Bind order is kept, since the mesh weights index into it.
static func rig_skin_for(character_name: String, rig_skin: Skin) -> Skin:
	var base := character_name.get_file().get_basename()
	if _rig_skins.has(base):
		return _rig_skins[base]
	var rig_poses := {}
	for bind in rig_skin.get_bind_count():
		rig_poses[rig_skin.get_bind_name(bind)] = rig_skin.get_bind_pose(bind)
	var own := is_own_body(base)
	var source := _own_skin(base) if own else load(EXTRACTED + base + "_skin.tres") as Skin
	var skin := Skin.new()
	for bind in source.get_bind_count():
		var bone := source.get_bind_name(bind)
		var rig_bone := bone if own else StringName(SYNTY_TO_RIG.get(String(bone), ""))
		if not rig_poses.has(rig_bone):
			push_error("SyntyRetarget: %s bone %s has no rig bone" % [base, bone])
			return null
		skin.add_named_bind(rig_bone, rig_poses[rig_bone])
	_rig_skins[base] = skin
	return skin


## Reads one of our bodies out of its GLB, keeping the mesh for dress().
static func _own_skin(base: String) -> Skin:
	var scene := (load(OWN_BODIES + base + ".glb") as PackedScene).instantiate()
	var body := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var skin := body.skin
	_own_meshes[base] = body.mesh
	scene.free()
	return skin
