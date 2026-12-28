class_name VisualBlend
extends RefCounted

## Harmonizes guest packs (Quaternius / Kenney / MiniPoly) toward Synty Polygon
## Pirates so the archipelago does not read as an asset mashup.

const SYNTY_PROP_MATERIAL := "res://Assets/PolygonPirates/Materials/PolygonPirates_Material_01_A_mat.tres"
const SYNTY_TEXTURE := "res://Assets/PolygonPirates/Textures/Texture_01_A.png"
const SYNTY_TEXTURE_STORM := "res://Assets/PolygonPirates/Textures/Texture_01_C.png"
const SYNTY_TEXTURE_DEEP := "res://Assets/PolygonPirates/Textures/Texture_03_C.png"


static func harmonize_to_synty(root: Node, palette: StringName = &"prop") -> void:
	var material := _make_palette_material(palette)
	_apply_material_recursive(root, material)
	_strip_collision_recursive(root)


static func harmonize_myth_silhouette(root: Node) -> void:
	## Darker, flatter materials for far-sea myth props (tentacles, ghost hulls).
	var material := _make_palette_material(&"myth")
	_apply_material_recursive(root, material)
	_strip_collision_recursive(root)
	_mute_emissives(root)


static func _make_palette_material(palette: StringName) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.82
	mat.metallic = 0.0
	match palette:
		&"myth":
			if ResourceLoader.exists(SYNTY_TEXTURE_DEEP):
				mat.albedo_texture = load(SYNTY_TEXTURE_DEEP) as Texture2D
			mat.albedo_color = Color(0.42, 0.48, 0.55)
			mat.roughness = 0.9
		&"reef":
			if ResourceLoader.exists(SYNTY_TEXTURE_STORM):
				mat.albedo_texture = load(SYNTY_TEXTURE_STORM) as Texture2D
			mat.albedo_color = Color(0.75, 0.88, 0.82)
		&"wildlife":
			if ResourceLoader.exists(SYNTY_TEXTURE):
				mat.albedo_texture = load(SYNTY_TEXTURE) as Texture2D
			mat.albedo_color = Color(0.92, 0.9, 0.82)
		_:
			if ResourceLoader.exists(SYNTY_PROP_MATERIAL):
				var base := load(SYNTY_PROP_MATERIAL) as Material
				if base is StandardMaterial3D:
					return (base as StandardMaterial3D).duplicate() as StandardMaterial3D
			if ResourceLoader.exists(SYNTY_TEXTURE):
				mat.albedo_texture = load(SYNTY_TEXTURE) as Texture2D
			mat.albedo_color = Color(0.95, 0.93, 0.88)
	return mat


static func _apply_material_recursive(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		mesh.material_override = material
		# Soften harsh imported shading.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_apply_material_recursive(child, material)


static func _strip_collision_recursive(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		_strip_collision_recursive(child)


static func _mute_emissives(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.material_override is StandardMaterial3D:
			var mat := mesh.material_override as StandardMaterial3D
			mat.emission_enabled = false
			mat.emission_energy_multiplier = 0.0
	for child in node.get_children():
		_mute_emissives(child)


static func is_synty_path(path: String) -> bool:
	return path.contains("PolygonPirates") or path.contains("Assets/synty") or path.contains("Assets/Synty")


static func is_guest_path(path: String) -> bool:
	return path.contains("Quaternius") or path.contains("PolyPizza") or path.contains("kenney") or path.contains("Kenney")


static func soft_harmonize_wildlife(root: Node) -> void:
	## Keep author textures (deer/fish look right), but kill shiny/plastic imports
	## and foreign collision so they sit next to Synty terrain without fighting it.
	_strip_collision_recursive(root)
	_soften_existing_materials(root)


static func _soften_existing_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.material_override is StandardMaterial3D:
			var mat := (mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.metallic = minf(mat.metallic, 0.05)
			mat.roughness = maxf(mat.roughness, 0.72)
			mat.emission_enabled = false
			mesh.material_override = mat
		elif mesh.mesh:
			for surface_index in mesh.mesh.get_surface_count():
				var surface_mat := mesh.get_active_material(surface_index)
				if surface_mat is StandardMaterial3D:
					var copy := (surface_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					copy.metallic = minf(copy.metallic, 0.05)
					copy.roughness = maxf(copy.roughness, 0.72)
					copy.emission_enabled = false
					mesh.set_surface_override_material(surface_index, copy)
	for child in node.get_children():
		_soften_existing_materials(child)
