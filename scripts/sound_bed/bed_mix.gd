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
