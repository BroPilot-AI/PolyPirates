class_name MuzzleFlash
extends Node3D

@export var lifetime: float = 0.09
@export var light_energy: float = 3.5

var size: float = 1.0


func _ready() -> void:
	add_to_group("muzzle_flashes")

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.48, 0.08, 1.0)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.22, 0.015)
	material.emission_energy_multiplier = 5.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.11
	flash_mesh.height = 0.34

	var flash := MeshInstance3D.new()
	flash.mesh = flash_mesh
	flash.material_override = material
	flash.scale = Vector3(0.65, 0.65, 1.6)
	add_child(flash)

	var flash_light := OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.45, 0.1)
	flash_light.light_energy = light_energy
	flash_light.omni_range = 3.0
	flash_light.shadow_enabled = false
	add_child(flash_light)

	scale = Vector3(0.45, 0.45, 0.45) * size
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ONE * size, lifetime * 0.35)
	tween.chain().tween_property(self, "scale", Vector3(0.05, 0.05, 0.05) * size, lifetime * 0.65)
	tween.tween_property(flash_light, "light_energy", 0.0, lifetime)

	await get_tree().create_timer(lifetime).timeout
	queue_free()
