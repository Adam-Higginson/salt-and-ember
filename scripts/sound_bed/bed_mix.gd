class_name BedMix
extends RefCounted
## The sums behind the home waters' sound bed (#256), with no nodes so they
## can be tested alone: how loud a layer is by how far you are from its
## source, how much of the open sea you're in, and when a one-shot may play.

## The volume, in decibels, that counts as silent.
const SILENT_DB: float = -80.0


## How loud a sound is, 0 to 1, by [param distance] from its source: full
## inside [param near], gone beyond [param far], easing smoothly between.
static func proximity(distance: float, near: float, far: float) -> float:
	if far <= near:
		return 1.0 if distance <= near else 0.0
	return 1.0 - smoothstep(near, far, distance)


## How far out to sea you are, 0 to 1: nothing within [param start] of the
## island, everything beyond [param full]. The swell and the wind use it.
static func offshore(distance: float, start: float, full: float) -> float:
	if full <= start:
		return 1.0 if distance >= full else 0.0
	return smoothstep(start, full, distance)


## The wind's effect on a layer, from [param floor_level] when it's calm to 1
## in a full gale. [param wind] is clamped to 0 to 1.
static func wind_gain(wind: float, floor_level: float) -> float:
	return lerpf(floor_level, 1.0, clampf(wind, 0.0, 1.0))


## The distance from [param from] to the nearest of [param spots], or INF
## if there are none.
static func nearest_distance(from: Vector3, spots: Array[Vector3]) -> float:
	var best: float = INF
	for spot: Vector3 in spots:
		best = minf(best, from.distance_to(spot))
	return best


## The spots within [param reach] of [param from].
static func within(from: Vector3, spots: Array[Vector3], reach: float) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for spot: Vector3 in spots:
		if from.distance_to(spot) <= reach:
			found.append(spot)
	return found


## A layer's volume in decibels: [param max_db] at full level, and falling
## away as the level does, to silence at nothing.
static func to_db(level: float, max_db: float) -> float:
	if level <= 0.001:
		return SILENT_DB
	return maxf(max_db + linear_to_db(level), SILENT_DB)


## How far inside an ellipse with half-sizes [param half] (centred on the
## origin) [param point] is, in metres: positive inside, negative outside. Close
## to the true distance; exact for a circle.
static func ellipse_depth(point: Vector2, half: Vector2) -> float:
	if half.x <= 0.0 or half.y <= 0.0:
		return -INF
	var unit: float = Vector2(point.x / half.x, point.y / half.y).length()
	return (1.0 - unit) * minf(half.x, half.y)


## How much a zone counts for when the listener is [param depth] metres inside
## its edge: 0 on or outside the edge, easing to 1 at [param blend] metres in.
static func blend_weight(depth: float, blend: float) -> float:
	if depth <= 0.0:
		return 0.0
	if blend <= 0.0:
		return 1.0
	return smoothstep(0.0, blend, depth)


## Whether something is on, with a gap so it doesn't flicker at its edge: it
## turns on when [param value] reaches [param on_at] and off only when it falls
## below [param off_at] (which should be lower). Between them it stays as it was.
static func latch(was_on: bool, value: float, on_at: float, off_at: float) -> bool:
	if was_on:
		return value >= off_at
	return value >= on_at


## [param current] moved towards [param target] by [param amount] of the way
## (1 or more arrives at once).
static func approach(current: float, target: float, amount: float) -> float:
	return lerpf(current, target, clampf(amount, 0.0, 1.0))
