class_name IslandLayout extends RefCounted

## Ring placement for the archipelago, kept out of World.gd so the spacing
## guarantee is unit-testable without booting a world.
##
## The old layout put seven islands on a 300 m ring with +/-0.3 rad of angular
## jitter. The step on a seven-island ring is only 0.898 rad, so two neighbours
## could land 0.298 rad apart and their shores would overlap outright — safe
## only by luck. At the shipped seed the tightest pair (Port Royal and Tortuga)
## had 44 m of water between shores, roughly nine seconds of sailing, so the
## islands read as neighbours instead of destinations.
##
## Now: a wider ring, jitter small enough that no pair can touch at any seed,
## and a second inner ring of small islands sitting on the bisector of each leg
## so a crossing has something to pass rather than being empty water.

## Named islands sit on the outer ring.
const NAMED_RING_RADIUS := 600.0
const NAMED_RING_JITTER := 40.0
const NAMED_ANGLE_JITTER := 0.05

## Minor islands sit inboard, on the bisector between two named islands, so they
## break up a crossing as a passed landmark rather than blocking the rhumb line.
const MINOR_RING_RADIUS := 420.0
const MINOR_RING_JITTER := 35.0
const MINOR_ANGLE_JITTER := 0.05

## Minor islands get their own stream so adding them cannot shift the world's
## shared _rng sequence, which downstream placement (fishing spots, reefs) rides.
const MINOR_RING_SEED := 4242

## Open water every pair of shores must keep between them, in metres.
const MIN_SHORE_GAP := 90.0

## IslandBuilder lays the shoreline at this fraction of island_size; World.gd
## uses the same figure for docks and reef gardens.
const SHORE_FRACTION := 0.42

## Half-width of the square the chart projects. Must clear the outer ring plus
## the largest island's shore, or an island falls off the map it is drawn on,
## and the fleet's berths off Port Royal, where the captain's own ship waits.
const CHART_BOUNDS := 1200.0


static func shore_radius(island_size: float) -> float:
	return island_size * SHORE_FRACTION


static func named_position(index: int, count: int, rng: RandomNumberGenerator) -> Vector3:
	var step := TAU / float(maxi(count, 1))
	var angle := step * index + rng.randf_range(-NAMED_ANGLE_JITTER, NAMED_ANGLE_JITTER)
	var dist := NAMED_RING_RADIUS + rng.randf_range(-NAMED_RING_JITTER, NAMED_RING_JITTER)
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


## `named_count` drives the angle so minor islands stay interleaved with the
## named ring even when their own count differs from it.
static func minor_position(index: int, named_count: int, rng: RandomNumberGenerator) -> Vector3:
	var step := TAU / float(maxi(named_count, 1))
	var angle := step * (float(index) + 0.5) + rng.randf_range(-MINOR_ANGLE_JITTER, MINOR_ANGLE_JITTER)
	var dist := MINOR_RING_RADIUS + rng.randf_range(-MINOR_RING_JITTER, MINOR_RING_JITTER)
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
