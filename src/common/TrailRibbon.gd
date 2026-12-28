extends RefCounted

const WAKE_FOAM := preload("res://src/common/wake_foam.gdshader")
const WAKE_SPREAD := 2.2

## Builds a Trail3D ribbon that fades out toward its tail.


static func build(width: float, lifetime: float, color: Color) -> Trail3D:
	var trail := Trail3D.new()
	trail.width = width
	trail.lifetime = lifetime
	trail.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	trail.color_gradient = fade
	return trail


## Foam wake that lies flat on the water. Place it at a hull's stern waterline.
static func build_wake(width: float, lifetime: float) -> Trail3D:
	var wake := build(width, lifetime, Color(0.82, 0.9, 0.95, 0.8))
	wake.name = "WakeRibbon"
	wake.mesh_alignment = Trail3D.MESH_ALIGNMENT_LOCAL
	wake.tiling_mode = Trail3D.TILING_MODE_STRETCH
	wake.material_mode = Trail3D.MATERIAL_MODE_CUSTOM
	var foam := ShaderMaterial.new()
	foam.shader = WAKE_FOAM
	wake.material = foam
	var spread := Curve.new()
	spread.max_value = WAKE_SPREAD
	spread.add_point(Vector2(0.0, 1.0))
	spread.add_point(Vector2(1.0, WAKE_SPREAD))
	wake.width_curve = spread
	wake.emitting = false
	return wake
