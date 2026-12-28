class_name SailingSystem
extends Node


const HEADWIND_DRIVE := 0.45


static func get_wind_angle(ship_forward: Vector3, wind_direction: Vector3) -> float:
	var fwd: Vector3 = ship_forward.normalized()
	var wind: Vector3 = wind_direction.normalized()
	return fwd.angle_to(wind)


static func get_ship_speed_multiplier(wind_angle: float, sail_level: float) -> float:
	# Keep a drive floor so a headwind never forces the player to tack.
	return lerpf(HEADWIND_DRIVE, 1.0, (cos(wind_angle) + 1.0) * 0.5) * sail_level


static func wind_factor(strength: float, hull: StringName) -> float:
	var response := 0.16
	match hull:
		&"small": response = 0.22
		&"large": response = 0.12
		&"warship": response = 0.08
	return clampf(1.0 + (strength - 1.0) * response, 0.92, 1.12)


static func current_at(at: Vector3) -> Vector3:
	# A slow gyre. A moored boat or a resting rower never drifts.
	return Vector3(sin(at.z / 162.0), 0, -sin(at.x / 162.0)) * 0.075


static func current_text(at: Vector3) -> String:
	var flow := current_at(at)
	var bearing := fposmod(rad_to_deg(atan2(flow.x, -flow.z)), 360.0)
	return "Set %03d° %.2f m/s" % [int(bearing), flow.length()]


static func can_tack(wind_angle: float) -> bool:
	return wind_angle < deg_to_rad(120.0)


static func get_wind_name(angle_deg: float) -> String:
	if angle_deg < 45.0:
		return "Tailwind"
	elif angle_deg < 135.0:
		return "Reach"
	else:
		return "Headwind"
