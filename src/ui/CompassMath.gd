class_name CompassMath extends RefCounted

## Shared heading math for the minimap disc and the nav strip.
##
## Minimap._relative_marker projects world +Z onto screen +Y, so screen-up is
## world -Z. The cardinal readout and the heading arrow both derive from this one
## angle so they cannot drift apart again — they used to disagree by 180 degrees.

const CARDINALS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]


## Screen-space rotation, in radians, for a world-space forward vector.
static func heading_radians(forward: Vector3) -> float:
	return atan2(forward.x, -forward.z)


## Compass label ("NE 045°") for a world-space forward vector.
static func heading_text(forward: Vector3) -> String:
	var degrees := fposmod(rad_to_deg(heading_radians(forward)), 360.0)
	return "%s %03d°" % [CARDINALS[int(round(degrees / 45.0)) % 8], roundi(degrees) % 360]


## World-space forward for whichever body the HUD is tracking. The player root
## never yaws (Player.get_facing owns on-foot facing), so reading its basis
## pinned the whole on-foot compass to due north.
static func tracked_forward(player: Player, ship: Ship, aboard: bool) -> Vector3:
	if aboard and is_instance_valid(ship):
		return ship.get_forward_direction()
	if is_instance_valid(player):
		return player.get_facing()
	return Vector3.FORWARD
