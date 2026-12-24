extends RefCounted
## Share this instance between surfaces to carry tool condition and bucket contents.
enum Tool { SPONGE, CLOTH }
const CAPACITY: float = .325
const RINSE_AT: float = .9

## Dirt in the sponge and moisture in the cloth.
var used: Array[float] = [0.0, 0.0]
## Fraction of a load already left on the surface. The tool stays clogged
## until rinsed, but the same dirt cannot be deposited over and over.
var deposited: float = 0.0
var dirt: float = 0.0
var water: float = 1.0
## How much a load clouds the water. A bucket kept for several jobs clouds slowly.
var clouding: float = 1.0


## Transfer what actually came off the surface, even for a partial squeeze.
func squeeze(tool: Tool, amount: float) -> float:
	var drained: float = minf(used[tool], maxf(amount, 0.0))
	used[tool] -= drained
	if tool == Tool.SPONGE:
		var returned: float = deposited * drained / maxf(used[tool] + drained, .00001)
		deposited = maxf(0., deposited - returned)
		dirt = minf(1.0, dirt + (drained - returned) * CAPACITY * clouding)
	return drained


## Integrate the depth across a circular base. Heights measured from the base
## are capped at the rim on the low side and at zero on the high side.
const RADIUS_INNER: float = .937
const DEPTH: float = 1.44
const FULL_DEPTH: float = 1.18


func volume(slope: float, centre_depth: float) -> float:
	if slope < .0001:
		return clampf(centre_depth, 0., DEPTH) / FULL_DEPTH
	return (_wedge(slope, centre_depth) - _wedge(slope, centre_depth - DEPTH)) / FULL_DEPTH


func _wedge(slope: float, height: float) -> float:
	var z: float = clampf(-height / (RADIUS_INNER * slope), -1., 1.)
	var chord: float = sqrt(maxf(0., 1. - z*z))
	return (height * (acos(z) - z*chord) + 2./3. * slope * RADIUS_INNER * chord**3) / PI


func level(slope: float) -> float:
	var low: float = -slope * RADIUS_INNER
	var high: float = DEPTH + slope * RADIUS_INNER
	for i: int in 16:
		var middle: float = (high + low) * .5
		if volume(slope, middle) < water:
			low = middle
		else:
			high = middle
	return (high + low) * .5


func pour(tilt: float, delta: float) -> float:
	var slope: float = tan(tilt * 1.565)
	var capacity: float = volume(slope, DEPTH - RADIUS_INNER*slope) if tilt < .999 else 0.
	var excess: float = maxf(water - capacity, 0.)
	var rate: float = minf(.78, 1.55 * sqrt(excess) + .045 * tilt)
	var drained: float = minf(excess, delta * rate)
	water -= drained
	return drained


func refill() -> void:
	if water <= 0.0:
		water = 1.0
		dirt = 0.0
