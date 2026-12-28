extends MeshInstance3D

## Foam the bow pushes aside. It reads the ship's own speed, so it also dies
## down when a ship is frozen or stops running its physics.

const TRAIL_RIBBON := preload("res://src/common/TrailRibbon.gd")
const FULL_SPEED: float = 6.0
const STEPS: int = 12
const SPREAD: float = 0.5
const CLIMB: float = 0.35

var strength: float = 0.0


func _ready() -> void:
	var foam := ShaderMaterial.new()
	foam.shader = TRAIL_RIBBON.WAKE_FOAM
	material_override = foam
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Two strips that start at the stem (z = 0) and hug the hull sides aft.
func fit(half_width: float, length: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color(0.82, 0.9, 0.95, 0.9))
	for side: float in [-1.0, 1.0]:
		for step in STEPS:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
				var along := (step + corner.x) / STEPS
				var aft := along * length
				var hull_side := half_width * sqrt(minf(aft / (half_width * 1.5), 1.0))
				var out := hull_side + corner.y * (0.3 + aft * SPREAD)
				var climb := (1.0 - corner.y) * (1.0 - along) * CLIMB
				surface.set_uv(Vector2(along * along, 0.5 + corner.y * 0.5))
				surface.add_vertex(Vector3(side * out, climb, -aft))
	mesh = surface.commit()


func _physics_process(delta: float) -> void:
	var ship := get_parent() as RigidBody3D
	var headway := 0.0 if ship.freeze else ship.linear_velocity.dot(ship.global_basis.z)
	strength = move_toward(strength, sqrt(clampf(headway / FULL_SPEED, 0.0, 1.0)), delta)
	visible = strength > 0.05
	set_instance_shader_parameter(&"strength", strength)
