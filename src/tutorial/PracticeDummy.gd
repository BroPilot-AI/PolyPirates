class_name PracticeDummy
extends StaticBody3D

## A stationary combat target for Sgt. "Ironsides" Vane's lesson. Built fully
## in code, mirroring World._spawn_starter_dock. On collision layer 2 so
## Player._resolve_cutlass_hit (mask 2) and PistolProjectile (mask 2) both
## register hits, exactly like CombatPirate/CutlassPirate.

const DUMMY_SCENE := preload("res://Assets/models/props/practice_dummy.glb")

var health: HealthComponent


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_build_visuals()
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = 100000
	health.current_hp = 100000
	add_child(health)


func take_damage(amount: int, _attacker: Node) -> void:
	health.damage(amount)
	Events.enemy_damaged.emit(self, amount)


func _build_visuals() -> void:
	add_child(DUMMY_SCENE.instantiate())

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	collision.shape = shape
	collision.position = Vector3.UP * 0.9
	add_child(collision)

	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.text = "PRACTICE DUMMY"
	prompt.position = Vector3.UP * 2.1
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 32
	prompt.outline_size = 8
	prompt.modulate = Color(0.9, 0.6, 0.3)
	prompt.no_depth_test = true
	add_child(prompt)
