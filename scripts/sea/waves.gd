class_name Waves
extends RefCounted
## The sea's wave maths, the same as the water shader's, so scripts can ask
## how high the sea is anywhere (under the ship, for instance).
##
## Each [WaveLayer] moves every point of the flat sea in a circle: up and down
## by its amplitude, and sideways along its direction. Because points move
## sideways, the point that ends up above a spot started somewhere else, so
## [method height_at] searches back for it.

## How many search steps [method height_at] takes. Three or four is plenty for
## gentle seas.
const HEIGHT_STEPS: int = 4
## How many search steps it takes when the waves are peaked (a sharper
## search, Newton's method, as they push the surface further sideways).
const PEAKED_HEIGHT_STEPS: int = 5
## How many numbers [method _trains] keeps for each layer.
const TRAIN: int = 8


## Where the still-water point [param still] (x and z) is moved to at
## [param time] seconds, as an offset: x and z sideways, y up.
static func offset(settings: WaveSettings, still: Vector2, time: float) -> Vector3:
	var moved: Vector3 = Vector3.ZERO
	var t: float = time * settings.time_scale
	for layer: WaveLayer in settings.used_layers():
		var dir: Vector2 = layer.direction()
		var k: float = layer.wave_number()
		var phase: float = k * (dir.dot(still) - layer.speed() * t)
		var side: float = layer.sideways() * layer.amplitude * cos(phase)
		moved += Vector3(dir.x * side, layer.amplitude * sin(phase), dir.y * side)
	return moved


## How pointed the crest is over the still-water point [param still] at
## [param time]: each layer's sharpness where it is in its roll, added up. 0
## is level water; the water's foam caps and the spray start at about 0.4.
## The same sum as [code]v_crest[/code] in the water shader.
static func crest_at(settings: WaveSettings, still: Vector2, time: float) -> float:
	var crest: float = 0.0
	var t: float = time * settings.time_scale
	for layer: WaveLayer in settings.used_layers():
		var dir: Vector2 = layer.direction()
		var phase: float = layer.wave_number() * (dir.dot(still) - layer.speed() * t)
		crest += layer.sharpness() * sin(phase)
	return crest


## How high the sea's surface is above the still-water level at the world
## spot [param spot] (x and z), at [param time] seconds.
static func height_at(settings: WaveSettings, spot: Vector2, time: float) -> float:
	var trains: PackedFloat64Array = _trains(settings, time)
	var still: Vector2 = _search(trains, settings.is_peaked(), spot)
	var height: float = 0.0
	for at: int in range(0, trains.size(), TRAIN):
		height += trains[at + 4] * sin(trains[at] * still.x + trains[at + 1] * still.y
				- trains[at + 2])
	return height


## The still-water point that the waves carry to the world spot
## [param spot] at [param time]: searched back, since points move sideways.
static func still_point(settings: WaveSettings, spot: Vector2, time: float) -> Vector2:
	return _search(_trains(settings, time), settings.is_peaked(), spot)


# What the search needs of each layer, one after another, worked out once and not at every step
# of it: a dozen things ask for the sea's height every frame. Each is the slope of its phase
# along x and z, its phase now, how far it pushes sideways, its amplitude, and how its push
# changes (xx, xz, zz).
static func _trains(settings: WaveSettings, time: float) -> PackedFloat64Array:
	var layers: Array[WaveLayer] = settings.layers
	var count: int = mini(layers.size(), WaveSettings.MAX_LAYERS)
	var t: float = time * settings.time_scale
	var trains: PackedFloat64Array = []
	trains.resize(count * TRAIN)
	for i: int in count:
		var layer: WaveLayer = layers[i]
		var dir: Vector2 = layer.direction()
		var k: float = layer.wave_number()
		var push: float = layer.sideways() * layer.amplitude
		var sharp: float = push * k
		var at: int = i * TRAIN
		trains[at] = k * dir.x
		trains[at + 1] = k * dir.y
		trains[at + 2] = k * layer.speed() * t
		trains[at + 3] = push / k
		trains[at + 4] = layer.amplitude
		trains[at + 5] = sharp * dir.x * dir.x
		trains[at + 6] = sharp * dir.x * dir.y
		trains[at + 7] = sharp * dir.y * dir.y
	return trains


# Peaked crests push points far sideways, where the plain search crawls. Newton's method also
# follows how the push changes from one point to the next (its slope, a 2x2 matrix) and lands
# in a few steps.
static func _search(trains: PackedFloat64Array, peaked: bool, spot: Vector2) -> Vector2:
	var x: float = spot.x
	var z: float = spot.y
	for step: int in PEAKED_HEIGHT_STEPS if peaked else HEIGHT_STEPS:
		var miss_x: float = x - spot.x
		var miss_z: float = z - spot.y
		# The slope of where a point lands, starting from "unmoved" (identity).
		var xx: float = 1.0
		var xz: float = 0.0
		var zz: float = 1.0
		for at: int in range(0, trains.size(), TRAIN):
			var phase: float = trains[at] * x + trains[at + 1] * z - trains[at + 2]
			var side: float = trains[at + 3] * cos(phase)
			miss_x += trains[at] * side
			miss_z += trains[at + 1] * side
			if peaked:
				var bend: float = -sin(phase)
				xx += bend * trains[at + 5]
				xz += bend * trains[at + 6]
				zz += bend * trains[at + 7]
		var det: float = xx * zz - xz * xz
		if absf(det) < 0.001:
			det = 1.0
			xx = 1.0
			xz = 0.0
			zz = 1.0
		x -= (zz * miss_x - xz * miss_z) / det
		z -= (xx * miss_z - xz * miss_x) / det
	return Vector2(x, z)
