class_name PlayerAppearanceCatalog
extends RefCounted

## Customization stock built from owned Synty assets.
## True modular body part swaps are not available on the Mixamo player rig;
## tailor dyes use pack texture palettes, barber tints shift weathering,
## jeweller/hat slots attach prop scenes to head/chest bones.

const TEXTURE_ROOT := "res://Assets/PolygonPirates/Textures/"
const MATERIAL_ROOT := "res://Assets/PolygonPirates/Materials/"

const DYES: Dictionary = {
	&"dye_01_a": {"name": "Harbor Canvas", "shop": &"tailor", "price": 0, "texture": "Texture_01_A.png", "desc": "Default sea-salt canvas and brass."},
	&"dye_01_b": {"name": "Sunset Canvas", "shop": &"tailor", "price": 40, "texture": "Texture_01_B.png", "desc": "Warmer sailcloth, copper accents."},
	&"dye_01_c": {"name": "Storm Canvas", "shop": &"tailor", "price": 40, "texture": "Texture_01_C.png", "desc": "Cooler night blues and steel."},
	&"dye_02_a": {"name": "Port Royal Red", "shop": &"tailor", "price": 75, "texture": "Texture_02_A.png", "desc": "Colonial reds and polished gold."},
	&"dye_02_b": {"name": "Coral Market", "shop": &"tailor", "price": 75, "texture": "Texture_02_B.png", "desc": "Bright dockside trade colors."},
	&"dye_02_c": {"name": "Indigo Run", "shop": &"tailor", "price": 75, "texture": "Texture_02_C.png", "desc": "Deep indigo smugglers favor."},
	&"dye_03_a": {"name": "Jungle Moss", "shop": &"tailor", "price": 90, "texture": "Texture_03_A.png", "desc": "Greens for Tidewatch trails."},
	&"dye_03_b": {"name": "Brass Locker", "shop": &"tailor", "price": 90, "texture": "Texture_03_B.png", "desc": "Brassy brown lockbox palette."},
	&"dye_03_c": {"name": "Night Watch", "shop": &"tailor", "price": 90, "texture": "Texture_03_C.png", "desc": "Low-contrast night colors."},
	&"dye_04_a": {"name": "Crown Parade", "shop": &"tailor", "price": 120, "texture": "Texture_04_A.png", "desc": "Crisp parade-ground tones."},
	&"dye_04_b": {"name": "Blood Tide", "shop": &"tailor", "price": 120, "texture": "Texture_04_B.png", "desc": "Dark reds favored by hard flags."},
	&"dye_04_c": {"name": "Ghostlight", "shop": &"tailor", "price": 120, "texture": "Texture_04_C.png", "desc": "Pale, almost spectral wash."},
}

const LOOKS: Dictionary = {
	&"look_fair": {"name": "Fair Castaway", "shop": &"barber", "price": 0, "modulate": Color(1.0, 1.0, 1.0), "desc": "Washed clean by the tide."},
	&"look_tanned": {"name": "Sun-Leathery", "shop": &"barber", "price": 35, "modulate": Color(1.08, 0.95, 0.82), "desc": "Deck sun and windburn."},
	&"look_deep": {"name": "Deep Water Tan", "shop": &"barber", "price": 45, "modulate": Color(0.92, 0.82, 0.72), "desc": "Long months under open sky."},
	&"look_salt": {"name": "Salt-Bleached", "shop": &"barber", "price": 55, "modulate": Color(1.05, 1.05, 1.12), "desc": "Hair and cloth whitened by spray."},
	&"look_soot": {"name": "Gunpowder Soot", "shop": &"barber", "price": 55, "modulate": Color(0.78, 0.78, 0.82), "desc": "Cannon smoke ground into skin."},
	&"look_fever": {"name": "Fever Flush", "shop": &"barber", "price": 40, "modulate": Color(1.12, 0.88, 0.88), "desc": "Heat and rum both leave marks."},
}

const HEADGEAR: Dictionary = {
	&"hat_none": {"name": "Bare Head", "shop": &"barber", "price": 0, "scene": "", "bone": "Head", "desc": "No hat, no nonsense."},
	&"hat_skull": {"name": "Skull Charm", "shop": &"barber", "price": 80, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Skull_01.tscn", "bone": "Head", "scale": 0.55, "offset": Vector3(0.0, 0.12, 0.02), "desc": "A small totem lashed above the brow."},
	&"hat_bag": {"name": "Coin Bag Cap", "shop": &"barber", "price": 60, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Bag_01.tscn", "bone": "Head", "scale": 0.45, "offset": Vector3(0.0, 0.14, 0.0), "desc": "A ridiculous but memorable pouch hat."},
	&"hat_spyglass": {"name": "Spyglass Band", "shop": &"barber", "price": 95, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Spyglass_01.tscn", "bone": "Head", "scale": 0.7, "offset": Vector3(0.08, 0.08, 0.02), "desc": "Tucked spyglass for the theatrical captain."},
}

const JEWELS: Dictionary = {
	&"jewel_none": {"name": "No Jewelry", "shop": &"jeweller", "price": 0, "scene": "", "bone": "Spine2", "desc": "Clean chest, cleaner conscience."},
	&"jewel_gem": {"name": "Reef Gem Pendant", "shop": &"jeweller", "price": 110, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Gem_01.tscn", "bone": "Spine2", "scale": 0.8, "offset": Vector3(0.0, 0.05, 0.08), "desc": "A gem on a cord over the sternum."},
	&"jewel_coins": {"name": "Lucky Coin String", "shop": &"jeweller", "price": 70, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Coins_01.tscn", "bone": "Spine2", "scale": 0.6, "offset": Vector3(0.05, 0.02, 0.07), "desc": "Coins that clink when you lie."},
	&"jewel_compass": {"name": "Broken Compass Brooch", "shop": &"jeweller", "price": 85, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Compass_01.tscn", "bone": "Spine2", "scale": 0.65, "offset": Vector3(-0.04, 0.04, 0.08), "desc": "The wreck's compass, worn open."},
	&"jewel_pouch": {"name": "Hip Pouch", "shop": &"jeweller", "price": 50, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Pouch.tscn", "bone": "Hips", "scale": 0.75, "offset": Vector3(0.12, 0.0, 0.02), "desc": "A soft pouch for soft coin."},
	&"jewel_chalice": {"name": "Thief's Chalice", "shop": &"jeweller", "price": 130, "scene": "res://Assets/PolygonPirates/Prefabs/Items/SM_Item_Chalice_01.tscn", "bone": "Spine2", "scale": 0.5, "offset": Vector3(0.0, 0.08, 0.09), "desc": "Ostentatious. Intentional."},
}


static func get_entry(item_id: StringName) -> Dictionary:
	if DYES.has(item_id):
		return (DYES[item_id] as Dictionary).duplicate(true)
	if LOOKS.has(item_id):
		return (LOOKS[item_id] as Dictionary).duplicate(true)
	if HEADGEAR.has(item_id):
		return (HEADGEAR[item_id] as Dictionary).duplicate(true)
	if JEWELS.has(item_id):
		return (JEWELS[item_id] as Dictionary).duplicate(true)
	return {}


static func get_shop_stock(shop: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for catalog in [DYES, LOOKS, HEADGEAR, JEWELS]:
		for key in catalog.keys():
			var entry: Dictionary = catalog[key]
			if StringName(entry.get("shop", &"")) == shop:
				result.append(StringName(key))
	return result


static func get_default_appearance() -> Dictionary:
	return {
		"dye": &"dye_01_a",
		"look": &"look_fair",
		"hat": &"hat_none",
		"jewel": &"jewel_none",
		"marks": [],
		"owned": [&"dye_01_a", &"look_fair", &"hat_none", &"jewel_none"],
	}


static func texture_path_for_dye(dye_id: StringName) -> String:
	var entry := get_entry(dye_id)
	if entry.is_empty():
		return TEXTURE_ROOT + "Texture_01_A.png"
	return TEXTURE_ROOT + String(entry.get("texture", "Texture_01_A.png"))


static func make_body_material(dye_id: StringName, look_id: StringName) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex_path := texture_path_for_dye(dye_id)
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path) as Texture2D
	var look := get_entry(look_id)
	var modulate: Color = look.get("modulate", Color.WHITE) if not look.is_empty() else Color.WHITE
	# Soft Fable-style standing cast — virtue cools/lightens, dread ashen-warms.
	mat.albedo_color = modulate * morality_body_tint()
	mat.roughness = 0.75
	return mat


static func morality_body_tint() -> Color:
	var morality := 0
	if GameState != null and GameState.story_state != null:
		morality = int(GameState.story_state.morality)
	if morality >= 60:
		return Color(1.06, 1.05, 1.12)
	if morality >= 20:
		return Color(1.03, 1.02, 1.05)
	if morality <= -60:
		return Color(0.9, 0.84, 0.84)
	if morality <= -20:
		return Color(0.95, 0.9, 0.9)
	return Color.WHITE
