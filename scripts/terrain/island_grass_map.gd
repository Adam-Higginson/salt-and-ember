class_name IslandGrassMap
extends Resource
## How thickly the near grass carpet ([IslandGrass], #281) grows over the home
## island, from 0 (none) to 1 (full), every half metre. The terrain's build
## tool bakes it from what it paints, so it follows the island: full on the
## grass, none on the rock, the shingle, the path's stones or ground steeper
## than about 34 degrees, and thinning out round the doors, the washing line,
## the lamps, the cottages and the waterline (see [method density_rule]).
## Baked rather than worked out when the island loads, because reading the
## path and the paint for every spot takes seconds.

## Where the build tool saves it.
const PATH: String = "res://data/terrain/home_island/grass_map.res"
## The area it covers (x, z, in metres: the island inside its wall) and how
## far apart its samples are (the terrain's own spacing).
const AREA: Rect2 = Rect2(-74.0, -6.0, 148.0, 152.0)
const STEP: float = 0.5

## Slopes in degrees: a full carpet up to the first, none from the second
## (#281: up to the painted grass's own edge, so no grassy ground is bare).
const SLOPE: Vector2 = Vector2(40.0, 56.0)
## Clear ground, as (none within, full from) in metres: from the path's middle
## (its stones are 0.95 m either side, then a worn edge), a door, the washing
## line, a lamp post, a cottage's footprint, and the sea (height above it).
const PATH_CLEAR: Vector2 = Vector2(1.0, 1.45)
const DOOR_CLEAR: Vector2 = Vector2(1.0, 1.9)
const WASHING_CLEAR: Vector2 = Vector2(0.6, 1.2)
const LAMP_CLEAR: Vector2 = Vector2(0.75, 1.1)
const SHELF_CLEAR: Vector2 = Vector2(0.0, 0.35)
const SEA_CLEAR: Vector2 = Vector2(1.0, 1.4)
## How much of a spot must be painted grass before any carpet grows on it,
## and from how much it is full.
const GRASS_SHARE: Vector2 = Vector2(0.35, 0.8)

## The map's first sample (x, z) and spacing.
@export var origin: Vector2 = AREA.position
@export var step: float = STEP
## Samples across (x) and down (z).
@export var width: int = 0
@export var height: int = 0
## The density at every sample, 0 to 255, row by row.
@export var values: PackedByteArray = PackedByteArray()


## How thick the carpet is at (x, z), from 0 to 1: the baked samples, blended
## between; 0 off the map.
func density(x: float, z: float) -> float:
	var gx: float = (x - origin.x) / step
	var gz: float = (z - origin.y) / step
	if gx < 0.0 or gz < 0.0 or gx >= width - 1 or gz >= height - 1:
		return 0.0
	var i: int = int(gx)
	var j: int = int(gz)
	var fx: float = gx - i
	var fz: float = gz - j
	var row: int = j * width + i
	var a: float = lerpf(values[row], values[row + 1], fx)
	var b: float = lerpf(values[row + width], values[row + width + 1], fx)
	return lerpf(a, b, fz) / 255.0


## The thickest the carpet gets anywhere in [param rect] (x, z), 0 to 1, read
## from the samples: 0 means nothing grows there at all.
func most_in(rect: Rect2) -> float:
	var i0: int = clampi(floori((rect.position.x - origin.x) / step), 0, width - 1)
	var j0: int = clampi(floori((rect.position.y - origin.y) / step), 0, height - 1)
	var i1: int = clampi(ceili((rect.end.x - origin.x) / step), 0, width - 1)
	var j1: int = clampi(ceili((rect.end.y - origin.y) / step), 0, height - 1)
	var most: int = 0
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			most = maxi(most, values[j * width + i])
	return most / 255.0


## How thick the carpet is at (x, z), from 0 to 1, given how much of the spot
## is painted grass ([param grass], 0 to 1), how steep it is in degrees, and
## the ground's height [param h]. The build tool asks this of every sample.
static func density_rule(grass: float, slope_deg: float, h: float, x: float, z: float,
		shape: HomeIslandShape) -> float:
	var thick: float = smoothstep(GRASS_SHARE.x, GRASS_SHARE.y, grass)
	thick *= 1.0 - smoothstep(SLOPE.x, SLOPE.y, slope_deg)
	thick *= smoothstep(SEA_CLEAR.x, SEA_CLEAR.y, h)
	if thick <= 0.0:
		return 0.0
	thick *= _clear(shape.path_at(x, z).x, PATH_CLEAR)
	var nearest_door: float = INF
	for door: Vector2 in IslandPlanner.doors():
		nearest_door = minf(nearest_door, door.distance_to(Vector2(x, z)))
	thick *= _clear(nearest_door, DOOR_CLEAR)
	thick *= _clear(IslandPlanner.washing_gap(x, z), WASHING_CLEAR)
	var nearest_lamp: float = INF
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		nearest_lamp = minf(nearest_lamp, Vector2(lamp.x, lamp.z).distance_to(Vector2(x, z)))
	thick *= _clear(nearest_lamp, LAMP_CLEAR)
	var nearest_shelf: float = INF
	for i: int in HomeIslandShape.SHELVES.size():
		nearest_shelf = minf(nearest_shelf, shape.outside_shelf(i, x, z))
	thick *= _clear(nearest_shelf, SHELF_CLEAR)
	return clampf(thick, 0.0, 1.0)


## A map baked from [param sample], a function (x, z) to the density there
## (the build tool passes one that reads its own paint and heights).
static func bake(sample: Callable) -> IslandGrassMap:
	var map: IslandGrassMap = IslandGrassMap.new()
	map.origin = AREA.position
	map.step = STEP
	map.width = int(AREA.size.x / STEP) + 1
	map.height = int(AREA.size.y / STEP) + 1
	# Each row is worked out on its own, shared out over the processor's cores
	# (#316), then the rows are joined in order.
	var width: int = map.width
	var rows: Array[PackedByteArray] = []
	rows.resize(map.height)
	var task: int = WorkerThreadPool.add_group_task(func(j: int) -> void:
		var row: PackedByteArray = PackedByteArray()
		row.resize(width)
		for i: int in width:
			var value: float = sample.call(AREA.position.x + i * STEP, AREA.position.y + j * STEP)
			row[i] = clampi(roundi(value * 255.0), 0, 255)
		rows[j] = row, map.height)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var joined: PackedByteArray = PackedByteArray()
	for row: PackedByteArray in rows:
		joined.append_array(row)
	map.values = joined
	return map


## The baked map, or null if there isn't one.
static func load_baked() -> IslandGrassMap:
	if not ResourceLoader.exists(PATH):
		return null
	return load(PATH) as IslandGrassMap


## 0 within the first of [param clear], 1 from the second, smooth between.
static func _clear(distance: float, clear: Vector2) -> float:
	return smoothstep(clear.x, clear.y, distance)
