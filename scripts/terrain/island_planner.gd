class_name IslandPlanner
extends RefCounted
## Works out where the home island's plants and loose rocks go (#260): the
## same answer every time (it is seeded), from the ground's heights and the
## island's map ([HomeIslandShape]: the path, the cottages' shelves). It is
## plain numbers, so it is tested without drawing anything; [IslandPlants]
## draws what it plans.
##
## The rules, from the art direction for the island:
## - Slopes: trees stand on at most 25 degrees, shrubs 45, flowers 30, rocks 60.
## - Space is kept beside the path and the doors (a bit over half a metre of
##   clear ground past the path's edge, and a ring in front of each door).
## - Things come in clusters with open meadow between: trees in groups of two
##   or three, shrubs along the cliffs' feet and round the cottages, flowers
##   by the path and the doors, grass in patches.

enum Kind { TREE, SAPLING, SHRUB, SCRUB, FLOWER, GRASS, ROCK, CLIFF, BOULDER }

## One planned plant or rock.
class Spot extends RefCounted:
	## What it is (a [enum IslandPlanner.Kind]).
	var kind: int = 0
	## The model's path (one of the [IslandModels] lists).
	var model: String = ""
	## Where it stands: x and z, and the ground's height there.
	var position: Vector3 = Vector3.ZERO
	## Turned about the vertical, in radians.
	var yaw: float = 0.0
	## How tall it is, in metres.
	var size: float = 1.0
	## How much it leans, in radians, and which way.
	var lean: Vector2 = Vector2.ZERO
	## For a cliff piece or boulder: how much it is stretched on each axis,
	## on top of the size its model is fitted to (see [constant IslandModels.FIT]).
	var scale3: Vector3 = Vector3.ONE
	## For a cliff piece: turned this much about its facing axis (the strata of
	## the kit's cliff run along it), in radians.
	var roll: float = 0.0
	## Stands on a cliff piece's top, not on the ground (a ledge plant).
	var on_cliff: bool = false

const SEED: int = 260

## Steepest ground, in degrees, each kind is put on.
const TREE_SLOPE: float = 25.0
const SHRUB_SLOPE: float = 45.0
const FLOWER_SLOPE: float = 30.0
const GRASS_SLOPE: float = 30.0
const ROCK_SLOPE: float = 60.0

## Clear ground kept from the path's centre line: its half width (1.4 m) and
## a bit over half a metre more.
const PATH_CLEAR: float = 2.0
## Where the washing line's poles stand, in the jetty cottage's frame (the
## same numbers as [member SmallLife.washing_feet]), and the clear ground kept
## round the line.
const WASHING_FEET: Array[Vector3] = [Vector3(-5.6, 0.0, 2.2), Vector3(-5.6, 0.0, -2.8)]
const WASHING_CLEAR: float = 3.0
## Clear ground kept round each door.
const DOOR_CLEAR: float = 2.4

## How many of each, as (fewest, most).
const BIG_TREES: Vector2i = Vector2i(12, 18)
const SMALL_TREES: Vector2i = Vector2i(6, 10)
const BIG_SHRUBS: Vector2i = Vector2i(35, 60)
const SMALL_SHRUBS: Vector2i = Vector2i(80, 120)
const FLOWER_CLUSTERS: Vector2i = Vector2i(40, 70)
const GRASS_PATCHES: Vector2i = Vector2i(80, 150)
const ROCK_CLUSTERS: Vector2i = Vector2i(20, 35)
## Cliff pieces laid over the steep faces and the coast, and boulders at their feet.
const CLIFF_PIECES: Vector2i = Vector2i(60, 100)
const BOULDERS: Vector2i = Vector2i(8, 20)
## Ground steeper than this (degrees) gets cliff pieces; the coast band gets
## them from a lower slope.
const CLIFF_SLOPE: float = 48.0
const COAST_CLIFF_SLOPE: float = 36.0
## Whether the first cliff piece is turned on its side, so its strata run
## horizontally, as in the painting.
const ROLL_CLIFF_A: bool = true
## A piece's top is at most this far above the ground behind it, so nothing
## towers.
const CLIFF_TOP_ABOVE_BACK: float = 3.4
## No two cliff pieces' middles closer than this, in metres.
const CLIFF_APART: float = 4.4
## How far a piece's face stands out of the ground, in metres.
const CLIFF_PROUD: float = 0.5
## How deep a piece's base is sunk below the lowest ground under it.
const CLIFF_SINK: float = 1.2

## Where the island is seen from, for the skyline trees: out at sea in the
## boat's approach, and the jetty.
const SKY_CAMERAS: Array[Vector3] = [Vector3(10.0, 4.0, -40.0), Vector3(24.0, 2.6, 30.0)]

## How far apart the height grid's samples are (the terrain's own spacing).
const GRID_STEP: float = 0.25

## The area looked over: x and z, in metres.
const AREA: Rect2 = Rect2(-44.0, 26.0, 88.0, 88.0)
## How far apart the slope is measured, in metres.
const SLOPE_STEP: float = 0.75

var _shape: HomeIslandShape = HomeIslandShape.new()
var _height: Callable
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spots: Array[Spot] = []
# Everything placed so far: x, z, how much room it takes.
var _taken: Array[Vector3] = []
var _doors: Array[Vector2] = []
# Which way each door faces (a unit vector), in the same order.
var _door_dirs: Array[Vector2] = []
# The ground's heights over the area, every [constant GRID_STEP] metres.
var _grid: PackedFloat32Array = PackedFloat32Array()
var _grid_w: int = 0
var _grid_h: int = 0


## [param height] is a function (x, z) to the ground's height, from the
## terrain or from the shape.
func _init(height: Callable) -> void:
	_height = height
	_doors = doors()
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var yaw: float = shelf["yaw"]
		_door_dirs.append(Vector2(sin(yaw), cos(yaw)))


## Every door: where each cottage's front door is, outside its footprint.
static func doors() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var pos: Vector3 = shelf["pos"]
		var half: Vector2 = shelf["half"]
		var yaw: float = shelf["yaw"]
		found.append(Vector2(pos.x, pos.z) + Vector2(sin(yaw), cos(yaw)) * (half.y + 0.5))
	return found


## The plan: every plant and rock, in a fixed order.
func plan() -> Array[Spot]:
	_rng.seed = SEED
	_build_grid()
	_spots = []
	_taken = []
	_place_cliffs()
	_place_trees()
	_place_shrubs()
	_place_flowers()
	_place_grass()
	_place_rocks()
	return _spots


## How steep the ground is at (x, z), in degrees.
func slope_deg(x: float, z: float) -> float:
	var e: float = SLOPE_STEP
	var dx: float = (_h(x + e, z) - _h(x - e, z)) / (2.0 * e)
	var dz: float = (_h(x, z + e) - _h(x, z - e)) / (2.0 * e)
	return rad_to_deg(atan(sqrt(dx * dx + dz * dz)))


## The steepest ground within [param radius] of (x, z), in degrees.
func slope_around(x: float, z: float, radius: float) -> float:
	var steepest: float = slope_deg(x, z)
	for i: int in 4:
		var at: Vector2 = Vector2(x, z) + Vector2.from_angle(PI * 0.5 * i + 0.4) * radius
		steepest = maxf(steepest, slope_deg(at.x, at.y))
	return steepest


## How far (x, z) is from the nearest door.
func door_distance(x: float, z: float) -> float:
	var nearest: float = INF
	for door: Vector2 in _doors:
		nearest = minf(nearest, door.distance_to(Vector2(x, z)))
	return nearest


## How far (x, z) is from the washing line by the jetty cottage (#258): its
## two poles are at [constant WASHING_FEET] in that cottage's own frame.
func washing_distance(x: float, z: float) -> float:
	var shelf: Dictionary = HomeIslandShape.SHELVES[0]
	var pos: Vector3 = shelf["pos"]
	var yaw: float = shelf["yaw"]
	var a: Vector3 = pos + WASHING_FEET[0].rotated(Vector3.UP, yaw)
	var b: Vector3 = pos + WASHING_FEET[1].rotated(Vector3.UP, yaw)
	var from: Vector2 = Vector2(a.x, a.z)
	var along: Vector2 = Vector2(b.x, b.z) - from
	var t: float = clampf((Vector2(x, z) - from).dot(along) / maxf(along.length_squared(), 0.0001), 0.0, 1.0)
	return Vector2(x, z).distance_to(from + along * t)


## How far (x, z) is outside every cottage's footprint (0 or less is on one).
func shelf_distance(x: float, z: float) -> float:
	var nearest: float = INF
	for i: int in HomeIslandShape.SHELVES.size():
		nearest = minf(nearest, _shape.outside_shelf(i, x, z))
	return nearest


func _h(x: float, z: float) -> float:
	var gx: float = (x - AREA.position.x) / GRID_STEP
	var gz: float = (z - AREA.position.y) / GRID_STEP
	if gx < 0.0 or gz < 0.0 or gx >= _grid_w - 1 or gz >= _grid_h - 1:
		var value: float = _height.call(x, z)
		return value
	var i: int = int(gx)
	var j: int = int(gz)
	var fx: float = gx - i
	var fz: float = gz - j
	var a: float = lerpf(_grid[j * _grid_w + i], _grid[j * _grid_w + i + 1], fx)
	var b: float = lerpf(_grid[(j + 1) * _grid_w + i], _grid[(j + 1) * _grid_w + i + 1], fx)
	return lerpf(a, b, fz)


## Reads the ground's height once over the whole area, so the many lookups
## the planning makes are cheap array reads.
func _build_grid() -> void:
	_grid_w = int(AREA.size.x / GRID_STEP) + 1
	_grid_h = int(AREA.size.y / GRID_STEP) + 1
	_grid = PackedFloat32Array()
	_grid.resize(_grid_w * _grid_h)
	for j: int in _grid_h:
		for i: int in _grid_w:
			var value: float = _height.call(AREA.position.x + i * GRID_STEP, AREA.position.y + j * GRID_STEP)
			_grid[j * _grid_w + i] = value


# --- Cliffs ---------------------------------------------------------------

## The cliff pieces laid over the steep ground: each stands with its back in
## the slope and its face a little proud of it, facing downhill, its base
## sunk below the lowest ground under it. Overlapping, turned and stretched
## differently, they stack into ledges; the grassy shoulders stay clear and
## cap them. Some carry a plant on their top, and boulders lie at the feet.
func _place_cliffs() -> void:
	var want: int = _rng.randi_range(CLIFF_PIECES.y - 15, CLIFF_PIECES.y - 2)
	var placed: Array[Vector2] = []
	var feet: Array[Vector3] = []
	var tries: int = 0
	while placed.size() < want and tries < 14000:
		tries += 1
		var at: Vector2 = Vector2(_rng.randf_range(AREA.position.x, AREA.end.x),
				_rng.randf_range(AREA.position.y, AREA.end.y))
		var ground: float = _h(at.x, at.y)
		if is_nan(ground) or ground < -0.5:
			continue
		var slope: float = slope_deg(at.x, at.y)
		if slope < CLIFF_SLOPE and not (ground < 8.0 and slope >= COAST_CLIFF_SLOPE):
			continue
		if at.distance_to(HomeIslandShape.CENTRE) < HomeIslandShape.PLATEAU_RADIUS + 5.0:
			continue
		var apart: bool = true
		for other: Vector2 in placed:
			if other.distance_to(at) < CLIFF_APART:
				apart = false
				break
		var up: Vector2 = _uphill(at)
		if not apart or up == Vector2.ZERO:
			continue
		var model: String = IslandModels.CLIFFS[0] if _rng.randf() < 0.7 else IslandModels.CLIFFS[1]
		var fit: Vector3 = IslandModels.FIT[model]
		# Wide shelves, not columns: stretched along the contour, low.
		var width_s: float = _rng.randf_range(1.15, 1.65)
		var height_s: float = _rng.randf_range(0.55, 0.9)
		var depth_s: float = _rng.randf_range(0.9, 1.25)
		var roll: float = PI * 0.5 if (ROLL_CLIFF_A and model == IslandModels.CLIFFS[0]) else 0.0
		var out: Vector2 = -up
		var size: Vector3 = piece_size(model, roll, Vector3(width_s, height_s, depth_s))
		var yaw: float = atan2(out.x, out.y)
		var centre: Vector2 = at + up * (size.z * 0.5 - CLIFF_PROUD)
		var base: float = _footprint_low(centre, yaw, size)
		if is_nan(base) or base < -1.5 or not _cliff_clear(centre, yaw, size):
			continue
		# It must have slope behind it to hold it (no free-standing stacks), and
		# its top comes no higher than a little above that ground.
		var back: float = _h(centre.x + up.x * size.z * 0.5, centre.y + up.y * size.z * 0.5)
		if back - (base - CLIFF_SINK) < 2.4:
			continue
		var most: float = back + CLIFF_TOP_ABOVE_BACK - (base - CLIFF_SINK)
		if size.y > most:
			if most < size.y * 0.5:
				continue
			height_s *= most / size.y
			size = piece_size(model, roll, Vector3(width_s, height_s, depth_s))
		# Its face must really look downhill.
		if _h(centre.x + out.x * 3.0, centre.y + out.y * 3.0) > _h(centre.x - out.x * 3.0, centre.y - out.y * 3.0) - 0.5:
			continue
		var spot: Spot = Spot.new()
		spot.kind = Kind.CLIFF
		spot.model = model
		spot.yaw = yaw
		spot.size = size.y
		spot.roll = roll
		spot.scale3 = Vector3(height_s, width_s, depth_s) if roll != 0.0 \
				else Vector3(width_s, height_s, depth_s)
		spot.position = Vector3(centre.x, base - CLIFF_SINK, centre.y)
		_spots.append(spot)
		placed.append(at)
		_taken.append(Vector3(centre.x, centre.y, 1.5))
		feet.append(Vector3(at.x + out.x * (size.z + 0.6), at.y + out.y * (size.z + 0.6), yaw))
		# A plant on the top of some, near its front edge.
		if _rng.randf() < 0.5:
			_add_ledge_plant(spot, out, size)
	# Boulders at the feet of some.
	var boulders: int = 0
	var want_boulders: int = _rng.randi_range(BOULDERS.x + 2, BOULDERS.y - 2)
	for foot: Vector3 in feet:
		if boulders >= want_boulders:
			break
		if _rng.randf() > 0.35:
			continue
		var spot_at: Vector2 = Vector2(foot.x, foot.y)
		var scale: float = _rng.randf_range(0.6, 1.1)
		var size3: Vector3 = IslandModels.FIT[IslandModels.BOULDER_MODEL] * scale
		# Its own turn first, so the ground is read under the boulder as it lies.
		var turn: float = _rng.randf() * TAU
		var low: float = _footprint_low(spot_at, turn, size3)
		var ground: float = _h(spot_at.x, spot_at.y)
		if is_nan(low) or low < -1.0 or is_nan(ground) or ground < 0.2 or slope_deg(spot_at.x, spot_at.y) > ROCK_SLOPE:
			continue
		if _shape.path_at(spot_at.x, spot_at.y).x < PATH_CLEAR + 1.5 or door_distance(spot_at.x, spot_at.y) < 6.0 \
				or shelf_distance(spot_at.x, spot_at.y) < 1.5:
			continue
		var boulder: Spot = Spot.new()
		boulder.kind = Kind.BOULDER
		boulder.model = IslandModels.BOULDER_MODEL
		boulder.yaw = turn
		boulder.size = size3.y
		boulder.scale3 = Vector3.ONE * scale
		boulder.position = Vector3(spot_at.x, low - 0.25, spot_at.y)
		_spots.append(boulder)
		_taken.append(Vector3(spot_at.x, spot_at.y, 2.0))
		boulders += 1


## The size a cliff piece ends up, in metres (width, height, depth) once turned
## by [param roll]: its model's fitted size, turned on its side if rolled,
## stretched by [param stretch] along those final axes.
static func piece_size(model: String, roll: float, stretch: Vector3) -> Vector3:
	var fit: Vector3 = IslandModels.FIT[model]
	if roll != 0.0:
		fit = Vector3(fit.y, fit.x, fit.z)
	return fit * stretch


## The size of the cliff piece [param spot], in metres (width, height, depth).
static func spot_size(spot: Spot) -> Vector3:
	var stretch: Vector3 = spot.scale3
	if spot.roll != 0.0:
		stretch = Vector3(spot.scale3.y, spot.scale3.x, spot.scale3.z)
	return piece_size(spot.model, spot.roll, stretch)


## The lowest ground under a piece of [param size] standing at [param centre]
## turned by [param yaw], on a grid over its footprint.
func _footprint_low(centre: Vector2, yaw: float, size: Vector3) -> float:
	var low: float = INF
	var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var forward: Vector2 = Vector2(sin(yaw), cos(yaw))
	for i: int in 3:
		for j: int in 3:
			var p: Vector2 = centre + right * (i - 1) * size.x * 0.45 + forward * (j - 1) * size.z * 0.45
			var h: float = _h(p.x, p.y)
			if is_nan(h):
				return NAN
			low = minf(low, h)
	return low


## Whether a piece's footprint keeps off the path, the doors, the cottages,
## the lamps and the jetty.
func _cliff_clear(centre: Vector2, yaw: float, size: Vector3) -> bool:
	var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var forward: Vector2 = Vector2(sin(yaw), cos(yaw))
	for i: int in 3:
		for j: int in 3:
			var p: Vector2 = centre + right * (i - 1) * size.x * 0.5 + forward * (j - 1) * size.z * 0.5
			if _shape.path_at(p.x, p.y).x < PATH_CLEAR + 0.4 or door_distance(p.x, p.y) < 5.0:
				return false
			if shelf_distance(p.x, p.y) < 1.0 or p.distance_to(HomeIslandShape.JETTY) < 6.0 \
					or washing_distance(p.x, p.y) < WASHING_CLEAR:
				return false
			for lamp: Vector3 in HomeIslandShape.LAMPS:
				if Vector2(lamp.x, lamp.z).distance_to(p) < 2.5:
					return false
	return true


func _add_ledge_plant(cliff: Spot, out: Vector2, size: Vector3) -> void:
	var plant: Spot = Spot.new()
	var grass: bool = _rng.randf() < 0.4
	plant.kind = Kind.GRASS if grass else Kind.SCRUB
	plant.model = _choose(IslandModels.GRASS if grass else IslandModels.SCRUB)
	plant.size = _rng.randf_range(0.8, 1.3) if grass else _rng.randf_range(0.7, 1.2)
	plant.yaw = _rng.randf() * TAU
	plant.on_cliff = true
	var at: Vector2 = Vector2(cliff.position.x, cliff.position.z) + out * size.z * _rng.randf_range(0.1, 0.35)
	plant.position = Vector3(at.x, cliff.position.y + size.y * 0.97, at.y)
	_spots.append(plant)


# --- Trees ---------------------------------------------------------------

func _place_trees() -> void:
	var big: int = 0
	var tries: int = 0
	var want: int = _rng.randi_range(BIG_TREES.x + 2, BIG_TREES.y - 1)
	# First the windswept ones that break the skyline, seen from the sea and
	# the jetty: groups of two or three twisted trees on the ridges and the
	# shoulders' lips.
	var skyline: int = 0
	while skyline < 12 and tries < 14000:
		tries += 1
		var centre: Vector2 = _pick()
		if not _tree_ok(centre, 4.0, false) or not on_skyline(centre):
			continue
		for i: int in _rng.randi_range(2, 3):
			var at: Vector2 = centre
			if i > 0:
				var found: bool = false
				for attempt: int in 10:
					at = centre + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3.2, 4.8)
					if _tree_ok(at, 4.0, false):
						found = true
						break
				if not found:
					continue
			_add(Kind.TREE, _choose(IslandModels.TWISTED), at, _rng.randf_range(5.5, 7.5), 3.0, 0.5)
			big += 1
			skyline += 1
	tries = 0
	while big < want and tries < 6000:
		tries += 1
		var centre: Vector2 = _pick()
		if not _tree_ok(centre, 4.0, false):
			continue
		# Mostly on the outer shoulders, away from the summit's bare rock.
		var far: float = centre.distance_to(HomeIslandShape.CENTRE)
		if far < 12.0 or _rng.randf() > clampf((far - 10.0) / 20.0 + 0.3, 0.0, 1.0):
			continue
		var members: int = _rng.randi_range(2, 3)
		for i: int in members:
			if big >= want:
				break
			var at: Vector2 = centre
			if i > 0:
				var found: bool = false
				for attempt: int in 10:
					at = centre + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3.2, 4.8)
					if _tree_ok(at, 4.0, false):
						found = true
						break
				if not found:
					continue
			_add(Kind.TREE, _choose(IslandModels.TREES), at, _rng.randf_range(5.0, 8.5), 3.0, 0.4)
			big += 1
	var small: int = 0
	var want_small: int = _rng.randi_range(SMALL_TREES.x + 1, SMALL_TREES.y - 1)
	tries = 0
	while small < want_small and tries < 4000:
		tries += 1
		var at: Vector2 = _pick()
		if _tree_ok(at, 2.6, true):
			_add(Kind.SAPLING, _choose(IslandModels.SAPLINGS), at, _rng.randf_range(2.8, 4.2), 2.0, 0.3)
			small += 1


## Whether a tree standing at (x, z) would be seen against the sky from the
## sea or from the jetty: the sight line over its top reaches the sea cameras
## without the land behind it rising into the way.
func on_skyline(at: Vector2) -> bool:
	var top: float = _h(at.x, at.y) + 6.0
	for cam: Vector3 in SKY_CAMERAS:
		var dir: Vector3 = Vector3(at.x - cam.x, top - cam.y, at.y - cam.z)
		if dir.z <= 1.0:
			continue
		var clear: bool = true
		for step: int in range(1, 15):
			var z: float = at.y + 3.0 * step
			var k: float = (z - cam.z) / dir.z
			if _h(cam.x + dir.x * k, z) > cam.y + dir.y * k - 1.2:
				clear = false
				break
		if clear:
			return true
	return false


func _tree_ok(at: Vector2, path_clear: float, sapling: bool) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < (3.0 if not sapling else 2.0):
		return false
	if at.distance_to(HomeIslandShape.CENTRE) < HomeIslandShape.PLATEAU_RADIUS + 5.0:
		return false
	if slope_around(at.x, at.y, 1.2) > TREE_SLOPE:
		return false
	return _clear(at, path_clear, 3.0 if not sapling else 1.5, 3.1 if not sapling else 1.1) \
			and _free(at, 1.7 if not sapling else 1.0)


# --- Shrubs ---------------------------------------------------------------

func _place_shrubs() -> void:
	var want_big: int = _rng.randi_range(BIG_SHRUBS.y - 6, BIG_SHRUBS.y - 1)
	var bigs: Array[Vector2] = []
	# At the edges of each door's terrace, either side, a shrub.
	for d: int in _doors.size():
		var right: Vector2 = Vector2(_door_dirs[d].y, -_door_dirs[d].x)
		for side: float in [1.0, -1.0]:
			for attempt: int in 8:
				var at: Vector2 = _doors[d] + right * side * _rng.randf_range(4.2, 5.6) \
						- _door_dirs[d] * _rng.randf_range(-1.0, 2.0)
				if _shrub_ok(at, 1.0, 1.9):
					_add(Kind.SHRUB, _choose(IslandModels.SHRUBS), at, _rng.randf_range(1.5, 2.2), 1.4, 0.1)
					bigs.append(at)
					break
	# Round the cottages first, a few each, but never in front of a door.
	for i: int in HomeIslandShape.SHELVES.size():
		var shelf: Dictionary = HomeIslandShape.SHELVES[i]
		var pos: Vector3 = shelf["pos"]
		var got: int = 0
		var tries: int = 0
		while got < 4 and tries < 120:
			tries += 1
			var at: Vector2 = Vector2(pos.x, pos.z) + Vector2(_rng.randf_range(-9.0, 9.0),
					_rng.randf_range(-9.0, 9.0))
			var out: float = _shape.outside_shelf(i, at.x, at.y)
			if out < 1.0 or out > 3.2:
				continue
			if _shrub_ok(at, 1.0, 1.9):
				_add(Kind.SHRUB, _choose(IslandModels.SHRUBS), at, _rng.randf_range(2.0, 3.4), 1.4, 0.1)
				bigs.append(at)
				got += 1
	# Then at the cliffs' feet.
	var tries_foot: int = 0
	while bigs.size() < want_big and tries_foot < 8000:
		tries_foot += 1
		var at: Vector2 = _pick()
		if _rng.randf() < 0.3:
			at = _below_path()
		if (_is_foot(at) or _is_rim(at) or _shape.path_at(at.x, at.y).x < 4.6) \
				and _shrub_ok(at, 1.0, 1.9):
			_add(Kind.SHRUB, _choose(IslandModels.SHRUBS), at, _rng.randf_range(2.0, 3.4), 1.4, 0.1)
			bigs.append(at)
	# Small ones gather round the big ones, then fill the cliffs' feet.
	var want_small: int = _rng.randi_range(SMALL_SHRUBS.y - 8, SMALL_SHRUBS.y - 1)
	var small: int = 0
	var rounds: int = 0
	while small < want_small and rounds < 12000:
		rounds += 1
		var at: Vector2
		if rounds % 3 != 0 and not bigs.is_empty():
			at = bigs[_rng.randi() % bigs.size()] \
					+ Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.1, 2.6)
		else:
			at = _pick()
			if not (_is_foot(at) or _is_rim(at)):
				continue
		if _shrub_ok(at, 0.5, 0.9):
			_add(Kind.SCRUB, _choose(IslandModels.SCRUB), at, _rng.randf_range(0.9, 1.5), 0.6, 0.1)
			small += 1


func _shrub_ok(at: Vector2, radius: float, room: float) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 1.5:
		return false
	if _shape.shingle_at(at.x, at.y) > 0.2 or slope_around(at.x, at.y, radius) > SHRUB_SLOPE:
		return false
	return _clear(at, PATH_CLEAR, 1.0, 0.0) and _free(at, room * 0.55)


## Whether (x, z) is on the lip of a grassy shoulder: gently sloping itself,
## with much steeper ground close downhill.
func _is_rim(at: Vector2) -> bool:
	if slope_deg(at.x, at.y) > 32.0:
		return false
	var uphill: Vector2 = _uphill(at)
	if uphill == Vector2.ZERO:
		return false
	var down: Vector2 = at - uphill * 2.4
	return slope_deg(down.x, down.y) >= 45.0


## Whether (x, z) is at the foot of a cliff: gently sloping itself, with much
## steeper ground close uphill.
func _is_foot(at: Vector2) -> bool:
	if slope_deg(at.x, at.y) > 38.0:
		return false
	var uphill: Vector2 = _uphill(at)
	if uphill == Vector2.ZERO:
		return false
	var up: Vector2 = at + uphill * 2.6
	return slope_deg(up.x, up.y) >= 50.0


## The direction the ground rises in (a unit vector), or zero on the flat.
func _uphill(at: Vector2) -> Vector2:
	var e: float = SLOPE_STEP
	var rise: Vector2 = Vector2(_h(at.x + e, at.y) - _h(at.x - e, at.y),
			_h(at.x, at.y + e) - _h(at.x, at.y - e))
	return rise.normalized() if rise.length() > 0.05 else Vector2.ZERO


# --- Flowers --------------------------------------------------------------

func _place_flowers() -> void:
	var want: int = _rng.randi_range(FLOWER_CLUSTERS.x + 12, FLOWER_CLUSTERS.y - 3)
	var got: int = 0
	var tries: int = 0
	# A few on each side of every door, just outside its clear ring.
	for d: int in _doors.size():
		var placed: int = 0
		var attempts: int = 0
		while placed < 9 and attempts < 300:
			attempts += 1
			var turn: float = deg_to_rad(_rng.randf_range(35.0, 100.0)) \
					* (1.0 if attempts % 2 == 0 else -1.0)
			var at: Vector2 = _doors[d] + _door_dirs[d].rotated(turn) * _rng.randf_range(2.5, 3.6)
			if _flower_ok(at):
				_add(Kind.FLOWER, _choose(IslandModels.FLOWERS), at, _rng.randf_range(1.0, 1.5), 0.5, 0.1)
				placed += 1
				got += 1
	while got < want and tries < 24000:
		tries += 1
		var at: Vector2
		var roll: float = _rng.randf()
		if roll < 0.55:
			at = _beside_path()
		elif roll < 0.85:
			var door: Vector2 = _doors[_rng.randi() % _doors.size()]
			at = door + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(2.6, 4.6)
		else:
			at = _pick()
		if _flower_ok(at):
			_add(Kind.FLOWER, _choose(IslandModels.FLOWERS), at, _rng.randf_range(0.7, 1.1), 0.7, 0.1)
			got += 1


func _flower_ok(at: Vector2) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 1.5:
		return false
	if _shape.shingle_at(at.x, at.y) > 0.2 or slope_around(at.x, at.y, 0.5) > FLOWER_SLOPE:
		return false
	return _clear(at, PATH_CLEAR, 0.6, 0.0) and _free(at, 0.9)


## A random spot on the downhill side of the path, past its retaining wall.
func _below_path() -> Vector2:
	var path: PackedVector3Array = HomeIslandShape.paths[_rng.randi() % HomeIslandShape.paths.size()]
	var i: int = _rng.randi() % (path.size() - 1)
	var a: Vector3 = path[i]
	var b: Vector3 = path[i + 1]
	var along: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var on: Vector2 = Vector2(a.x, a.z) + along * _rng.randf()
	var side: Vector2 = along.normalized().orthogonal()
	if _h(on.x + side.x * 2.0, on.y + side.y * 2.0) > _h(on.x - side.x * 2.0, on.y - side.y * 2.0):
		side = -side
	return on + side * _rng.randf_range(2.7, 4.2)


## A random spot a little off the path's edge, either side.
func _beside_path() -> Vector2:
	var path: PackedVector3Array = HomeIslandShape.paths[_rng.randi() % HomeIslandShape.paths.size()]
	var i: int = _rng.randi() % (path.size() - 1)
	var a: Vector3 = path[i]
	var b: Vector3 = path[i + 1]
	var along: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var on: Vector2 = Vector2(a.x, a.z) + along * _rng.randf()
	var side: Vector2 = along.normalized().orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
	return on + side * _rng.randf_range(PATH_CLEAR + 0.1, PATH_CLEAR + 1.3)


# --- Grass ----------------------------------------------------------------

func _place_grass() -> void:
	var want: int = _rng.randi_range(GRASS_PATCHES.x + 30, GRASS_PATCHES.y - 5)
	var got: int = 0
	var centres: Array[Vector2] = []
	var tries: int = 0
	while got < want and tries < 30000:
		tries += 1
		var centre: Vector2 = _pick()
		if not _grass_ok(centre, 0.7):
			continue
		var apart: bool = true
		for other: Vector2 in centres:
			if other.distance_to(centre) < 4.2:
				apart = false
				break
		if not apart:
			continue
		centres.append(centre)
		for i: int in _rng.randi_range(3, 6):
			if got >= want:
				break
			var at: Vector2 = centre + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 2.6)
			if i == 0:
				at = centre
			if _grass_ok(at, 0.7):
				var model: String = _choose(IslandModels.GRASS)
				var tall: bool = model.contains("Tall")
				_add(Kind.GRASS, model, at,
						_rng.randf_range(1.0, 1.5) if tall else _rng.randf_range(0.6, 0.9), 0.6, 0.06)
				got += 1
	# Short of the amount: thicken the patches that are there.
	var extra: int = 0
	while got < want and extra < 6000 and not centres.is_empty():
		extra += 1
		var at: Vector2 = centres[_rng.randi() % centres.size()] \
				+ Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.0, 3.6)
		if _grass_ok(at, 0.7):
			var model: String = _choose(IslandModels.GRASS)
			_add(Kind.GRASS, model, at, _rng.randf_range(1.0, 1.5) if model.contains("Tall")
					else _rng.randf_range(0.6, 0.9), 0.6, 0.06)
			got += 1


func _grass_ok(at: Vector2, radius: float) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 2.0:
		return false
	if _shape.shingle_at(at.x, at.y) > 0.2 or slope_around(at.x, at.y, radius) > GRASS_SLOPE:
		return false
	return _clear(at, PATH_CLEAR, 1.0, 0.0) and _free(at, 0.55)


# --- Rocks ----------------------------------------------------------------

func _place_rocks() -> void:
	var want: int = _rng.randi_range(ROCK_CLUSTERS.x + 3, ROCK_CLUSTERS.y - 5)
	var got: int = 0
	var tries: int = 0
	while got < want and tries < 9000:
		tries += 1
		var at: Vector2 = _pick()
		if not _is_foot(at) and (tries % 4 != 0 or slope_deg(at.x, at.y) > 35.0):
			continue
		var ground: float = _h(at.x, at.y)
		if is_nan(ground) or ground < 0.8 or slope_around(at.x, at.y, 0.6) > ROCK_SLOPE \
				or _shape.shingle_at(at.x, at.y) > 0.2:
			continue
		if not _clear(at, PATH_CLEAR, 1.0, 0.0) or not _free(at, 0.9):
			continue
		if got % 4 == 3:
			_add(Kind.ROCK, _choose(IslandModels.PEBBLES), at, _rng.randf_range(0.12, 0.22), 0.4, 0.15)
		else:
			_add(Kind.ROCK, _choose(IslandModels.ROCKS), at, _rng.randf_range(0.5, 1.2), 0.9, 0.2)
		got += 1


# --- Common ---------------------------------------------------------------

## A random spot in the area, more likely on ground that faces the sea (the
## way the island is seen from, to the south): the island should look lived
## in from the boat.
func _pick() -> Vector2:
	var at: Vector2 = Vector2.ZERO
	for tries: int in 6:
		at = Vector2(_rng.randf_range(AREA.position.x, AREA.end.x),
				_rng.randf_range(AREA.position.y, AREA.end.y))
		var facing: float = 0.5 + 0.5 * _uphill(at).y
		if _rng.randf() < 0.3 + facing * 0.6:
			break
	return at


func _choose(models: PackedStringArray) -> String:
	return models[_rng.randi() % models.size()]


## Clear of the path (by [param path_clear], from its centre line), the doors
## ([param door_clear] beyond the standard ring, 0 for just the ring), and
## outside the cottages' footprints by [param shelf_clear].
func _clear(at: Vector2, path_clear: float, shelf_clear: float, door_extra: float) -> bool:
	if _shape.path_at(at.x, at.y).x < path_clear:
		return false
	if door_distance(at.x, at.y) < DOOR_CLEAR + door_extra:
		return false
	if washing_distance(at.x, at.y) < WASHING_CLEAR:
		return false
	return shelf_distance(at.x, at.y) >= shelf_clear


## Whether there is room for something [param room] metres out from (x, z).
func _free(at: Vector2, room: float) -> bool:
	for taken: Vector3 in _taken:
		if Vector2(taken.x, taken.y).distance_to(at) < room + taken.z:
			return false
	return true


func _add(kind: int, model: String, at: Vector2, size: float, room: float, lean: float) -> void:
	var spot: Spot = Spot.new()
	spot.kind = kind
	spot.model = model
	spot.size = size
	spot.yaw = _rng.randf() * TAU
	spot.lean = Vector2(_rng.randf_range(-lean, lean), _rng.randf_range(-lean, lean)) * 0.4
	# On the lowest ground under it, so no edge hangs.
	var reach: float = clampf(size * 0.18, 0.15, 0.6)
	var ground: float = _h(at.x, at.y)
	for i: int in 4:
		var rim: Vector2 = at + Vector2.from_angle(PI * 0.5 * i) * reach
		ground = minf(ground, _h(rim.x, rim.y))
	spot.position = Vector3(at.x, ground, at.y)
	_spots.append(spot)
	_taken.append(Vector3(at.x, at.y, room * 0.5))
