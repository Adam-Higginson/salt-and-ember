class_name IslandPlanner
extends RefCounted
## Works out where the home island's rock, trees and plants go (#260): the
## same answer every time (it is seeded), from the ground's heights and the
## island's map ([HomeIslandShape]: the path, the cottages' shelves). It is
## plain numbers, so it is tested without drawing anything; [IslandPlants]
## draws what it plans.
##
## The rules, from the art direction for the island:
## - The island is rock with grass growing over it. The Meshy cliff pieces are
##   grouped into a dozen or so big fractured formations, each reading as one
##   mass from the sea: tall pieces sunk into the steep ground, overlapping
##   into one face and all tilted the same way, with the odd horizontal ledge
##   across them. No piece stands on its own on the grass.
## - Three or four big windswept trees, wider than tall, break the island's
##   outline; the one on the upper-left ridge (seen from the sea) is the
##   landmark.
## - Slopes: trees stand on at most 25 degrees, shrubs 45, flowers 30, rocks 60.
## - Space is kept beside the path and the doors (a bit over half a metre of
##   clear ground past the path's edge, and a ring in front of each door).
## - Things come in clusters with open meadow between: trees in groups of two
##   or three, shrubs in irregular colonies at the cliffs' feet, along the
##   walls and on the terraces' edges, flowers by the path and the doors,
##   grass in patches.

## PEBBLE, TUFT and PROP are the clutter where you'd walk (#281): pebbles and
## grass tufts lining the paths and at the cliffs' feet, and props (crates,
## barrels, rope, driftwood) by the doors, the jetty and on the coves. A PROP's
## model is a scene, which [IslandDressing] stands on the ground with
## [GroundSnap]; the rest are drawn by [IslandPlants].
enum Kind { TREE, SAPLING, SHRUB, SCRUB, FLOWER, GRASS, ROCK, CLIFF, BOULDER, LANDMARK,
		PEBBLE, TUFT, PROP }

## One planned plant or rock.
class Spot extends RefCounted:
	## What it is (a [enum IslandPlanner.Kind]).
	var kind: int = 0
	## The model's path (one of the [IslandModels] lists).
	var model: String = ""
	## Where it stands: x and z, and the ground's height there (for a cliff
	## piece or boulder, the height of its lowest point).
	var position: Vector3 = Vector3.ZERO
	## Turned about the vertical, in radians.
	var yaw: float = 0.0
	## How tall it is, in metres.
	var size: float = 1.0
	## How much it leans, in radians: about its own sideways axis (x; for a
	## cliff piece, negative leans its top back into the slope) and about its
	## facing axis (y).
	var lean: Vector2 = Vector2.ZERO
	## How much it is stretched on each of its model's axes: for a cliff piece
	## or boulder on top of the size its model is fitted to (see
	## [constant IslandModels.FIT]), for a plant on top of its height.
	var scale3: Vector3 = Vector3.ONE
	## For a cliff piece: turned this much about its facing axis, in radians
	## (a quarter turn lays the kit's face on its side, for a ledge).
	var roll: float = 0.0
	## For a cliff piece: tilted this much more about its facing axis, the dip
	## its formation shares, so its fractures run diagonally.
	var dip: float = 0.0
	## For a cliff piece: the formation it is part of (an index into
	## [member IslandPlanner.formations]).
	var formation: int = -1
	## For a cliff piece: a horizontal ledge across its formation's face.
	var ledge: bool = false
	## For a cliff piece or boulder: the ground's height at its foot (it is
	## sunk below it).
	var ground: float = 0.0
	## Stands on a cliff piece's top, not on the ground (a ledge plant).
	var on_cliff: bool = false
	## For a cliff piece: rock holding up a bank beside a path (#306), at the
	## walkway's edge, rather than part of a formation seen from the sea.
	var bank: bool = false


## A group of cliff pieces that reads as one rock mass from the sea.
class Formation extends RefCounted:
	## A major formation (5 to 10 m wide, 4 to 8 m tall) or a secondary one
	## (2 to 5 m by 2 to 4 m).
	var major: bool = true
	## The middle of its foot (x, z), and which way it faces (downhill).
	var centre: Vector2 = Vector2.ZERO
	var facing: Vector2 = Vector2.ZERO
	## The ground's (or the sea's) height at its foot.
	var foot: float = 0.0
	## The tilt its pieces share about their facing axes, in radians.
	var dip: float = 0.0
	## Its pieces.
	var pieces: Array[Spot] = []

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
## Rock in the paths' banks (#306): every so many metres along a path, on
## each side, where the ground rises at least [constant BANK_RISE] metres
## above the path within [constant BANK_LOOK] metres of its edge and steeper
## than [constant BANK_STEEP] degrees, a cliff piece stands with its face to
## the path, its front this far from the path's middle, as tall as the bank
## plus a little (between [constant BANK_TALL]) and sunk this share of its
## height.
const BANK_EVERY: float = 2.2
const BANK_RISE: float = 1.1
const BANK_LOOK: float = 2.4
const BANK_STEEP: float = 34.0
const BANK_FRONT: float = 1.3
const BANK_TALL: Vector2 = Vector2(1.4, 4.5)
const BANK_SINK: float = 0.3
## Where the washing line's poles stand, in the jetty cottage's frame (the
## same numbers as [member SmallLife.washing_feet]), and the clear ground kept
## round the line.
const WASHING_FEET: Array[Vector3] = [Vector3(-5.6, 0.0, 2.2), Vector3(-5.6, 0.0, -2.8)]
const WASHING_CLEAR: float = 3.0
## Clear ground kept round each door.
const DOOR_CLEAR: float = 2.4
## Clear ground kept round each lamp post.
const LAMP_CLEAR: float = 1.3

## How many of each, as (fewest, most).
const LANDMARKS: Vector2i = Vector2i(5, 7)
const BIG_TREES: Vector2i = Vector2i(22, 34)
const SMALL_TREES: Vector2i = Vector2i(8, 14)
const BIG_SHRUBS: Vector2i = Vector2i(50, 90)
const SMALL_SHRUBS: Vector2i = Vector2i(110, 170)
const FLOWER_CLUSTERS: Vector2i = Vector2i(55, 95)
const GRASS_PATCHES: Vector2i = Vector2i(120, 220)
const ROCK_CLUSTERS: Vector2i = Vector2i(28, 48)
## The rock formations, and the cliff pieces they're made of in all.
const MAJOR_FORMATIONS: Vector2i = Vector2i(10, 15)
const SECONDARY_FORMATIONS: Vector2i = Vector2i(6, 14)
const CLIFF_PIECES: Vector2i = Vector2i(60, 110)
const BOULDERS: Vector2i = Vector2i(8, 20)
## The clutter (#281): pebble clusters and grass tufts along the paths' edges,
## pebbles at the cliffs' feet and on the coves, and props.
const PATH_PEBBLES: Vector2i = Vector2i(20, 170)
const PATH_TUFTS: Vector2i = Vector2i(70, 220)
const FOOT_PEBBLES: Vector2i = Vector2i(20, 70)
const COVE_PEBBLES: Vector2i = Vector2i(16, 60)
const PROPS: Vector2i = Vector2i(6, 40)
## Pebbles and tufts line a path from where its stones end (0.95 m from its
## middle) out to here, inside the low walls (about 1.7 m out).
const PATH_EDGE: Vector2 = Vector2(1.05, 1.6)
## Steepest ground, in degrees, the clutter is put on: pebbles and tufts, and
## a prop (crates and barrels stand upright). Pebbles only on ground a stone
## would rest on (#316): laid on a steep bank a cluster stretched down it
## like scales, or hung over its edge.
const PEBBLE_SLOPE: float = 18.0
const TUFT_SLOPE: float = 42.0
const PROP_SLOPE: float = 14.0
## Driftwood lies along the slope (the coves are steep above the tide).
const DRIFTWOOD_SLOPE: float = 30.0
## Clutter keeps a little clear of the doorsteps, lamps and the washing line.
const CLUTTER_DOOR_CLEAR: float = 1.3
const CLUTTER_LAMP_CLEAR: float = 0.6
const CLUTTER_WASHING_CLEAR: float = 1.3

## A formation's size seen from the front, (width, height) in metres: the
## smallest and largest for a major one and a secondary one.
const MAJOR_MIN: Vector2 = Vector2(5.0, 4.0)
const MAJOR_MAX: Vector2 = Vector2(10.0, 8.0)
const SECONDARY_MIN: Vector2 = Vector2(2.0, 2.0)
const SECONDARY_MAX: Vector2 = Vector2(5.0, 4.0)
## How likely a major formation is to get a ledge. None do (#316): the kit's
## face laid on its side read up close as a slab hanging in the air.
const LEDGE_CHANCE: float = 0.0
## A ledge across a formation: (width, height), smallest and largest.
const LEDGE_MIN: Vector2 = Vector2(3.0, 0.5)
const LEDGE_MAX: Vector2 = Vector2(7.0, 1.5)
## The tilt a formation's pieces share (radians, about 10 to 25 degrees).
const DIP: Vector2 = Vector2(0.175, 0.436)
## Which way the island's rock beds dip (x, z): every formation's pieces tilt
## down towards it, so neighbours share one geological direction.
const STRATA: Vector2 = Vector2(0.94, 0.34)
## How much of each piece's height is sunk below the ground at its foot.
const SINK: Vector2 = Vector2(0.25, 0.4)
## How much more a piece is stretched up than across (some pieces 1.5 to 2.5
## times, none more).
const MAX_STRETCH: float = 2.5
## Ground at least this steep (degrees) is a face a formation can stand on.
const FACE_SLOPE: float = 50.0
## How far apart formations' middles are, at least, in metres.
const FORMATION_APART: float = 9.0
## How far a piece's face stands proud of the ground at its foot, in metres.
const CLIFF_PROUD: float = 0.4

## The camera out at sea the island is judged from (the boat's approach), and
## where it looks.
const SEA_CAMERA: Vector3 = Vector3(12.0, 5.0, -48.0)
const SEA_LOOK: Vector3 = Vector3(2.0, 15.0, 66.0)
## Which way the windswept trees lean (x, z): downwind, with the shared wind
## ([constant WindModel.DEFAULT_ANGLE]).
const DOWNWIND: Vector2 = Vector2(0.9, 0.43)

## How far apart the height grid's samples are (the terrain's own spacing).
const GRID_STEP: float = 0.25

## The area looked over: x and z, in metres.
const AREA: Rect2 = Rect2(-74.0, -6.0, 148.0, 152.0)
## How far apart the slope is measured, in metres.
const SLOPE_STEP: float = 0.75

## The formations, once planned.
var formations: Array[Formation] = []

var _shape: HomeIslandShape = HomeIslandShape.shared()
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
# The cliffs' feet, for the boulders and shrubs: x, z, and the formation's yaw.
var _feet: Array[Vector3] = []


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
	_feet = []
	formations = []
	_place_cliffs()
	_place_bank_rocks()
	_place_landmarks()
	_place_trees()
	_place_shrubs()
	_place_flowers()
	_place_grass()
	_place_rocks()
	_place_clutter()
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
	return washing_gap(x, z)


## [method washing_distance], for code with no planner (the grass carpet's
## map, #281).
static func washing_gap(x: float, z: float) -> float:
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


## Whether [param point] is seen against the sky from the sea camera
## ([constant SEA_CAMERA]): the sight line through it never meets the ground
## beyond it.
func sky_behind(point: Vector3) -> bool:
	var ray: Vector3 = (point - SEA_CAMERA).normalized()
	var travelled: float = 0.5
	while travelled < 90.0:
		var at: Vector3 = point + ray * travelled
		if _h(at.x, at.z) > at.y:
			return false
		travelled += 0.5
	return true


## Whether [param point] can be seen from the sea camera: no ground in the
## way between them.
func seen_from_sea(point: Vector3) -> bool:
	var towards: Vector3 = SEA_CAMERA - point
	var reach: float = towards.length()
	var ray: Vector3 = towards / reach
	var travelled: float = 1.0
	while travelled < reach:
		var at: Vector3 = point + ray * travelled
		if not AREA.has_point(Vector2(at.x, at.z)):
			return true
		if _h(at.x, at.z) > at.y:
			return false
		travelled += 0.5
	return true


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

## The rock formations laid over the steep ground. The steepest, tallest,
## widest faces (those facing the sea first) get the major formations, the
## next ones the secondary; each is a few tall pieces of the Meshy cliff kit
## standing side by side, sunk into the ground at the face's foot and reaching
## up to the terrace above, overlapping and all tilted the same way. Some
## carry grass or a shrub on top, and boulders lie at the feet.
func _place_cliffs() -> void:
	var sites: Array[Vector4] = _face_sites()
	var majors: int = 0
	var want_major: int = MAJOR_FORMATIONS.y
	for site: Vector4 in sites:
		if majors >= want_major:
			break
		if _formation_near(Vector2(site.x, site.y), FORMATION_APART):
			continue
		if _build_formation(site, true):
			majors += 1
	var seconds: int = 0
	var want_second: int = SECONDARY_FORMATIONS.y
	for site: Vector4 in sites:
		if seconds >= want_second:
			break
		if _formation_near(Vector2(site.x, site.y), FORMATION_APART * 0.75):
			continue
		if _build_formation(site, false):
			seconds += 1
	_place_boulders()


## Every spot on a face a formation could cover, best first: x, z, a score
## (how tall and wide the face is, more for one facing the sea) and the face's
## height.
func _face_sites() -> Array[Vector4]:
	var sites: Array[Vector4] = []
	var x: float = AREA.position.x
	while x <= AREA.end.x:
		var z: float = AREA.position.y
		while z <= AREA.end.y:
			var at: Vector2 = Vector2(x, z)
			z += 1.5
			if _h(at.x, at.y) < -0.3 or slope_deg(at.x, at.y) < FACE_SLOPE:
				continue
			if at.distance_to(HomeIslandShape.CENTRE) < HomeIslandShape.PLATEAU_RADIUS + 1.5:
				continue
			var up: Vector2 = _uphill_wide(at)
			if up == Vector2.ZERO:
				continue
			var face: Vector3 = _walk_face(at, up)
			var tall: float = face.y - maxf(face.x, 0.0)
			if tall < SECONDARY_MIN.y:
				continue
			var wide: float = _face_width(at, up)
			# Faces seen from the sea come first: that's where the island is
			# looked at from.
			var seen: float = 6.0 if seen_from_sea(Vector3(at.x, _h(at.x, at.y) + 0.5, at.y)) else 1.0
			var score: float = minf(tall, MAJOR_MAX.y + 1.0) * minf(wide, MAJOR_MAX.x) \
					* (1.0 + 0.8 * maxf(up.y, 0.0)) * seen
			sites.append(Vector4(at.x, at.y, score, tall))
		x += 1.5
	sites.sort_custom(func(a: Vector4, b: Vector4) -> bool:
		return a.z > b.z if a.z != b.z else (a.x < b.x if a.x != b.x else a.y < b.y))
	return sites


## Up and down the face from [param at] (uphill [param up]) while it stays
## steep: x is the ground's height at its foot, y at its top, z how far
## below [param at] (along the slope, in metres) the foot is.
func _walk_face(at: Vector2, up: Vector2) -> Vector3:
	var top: Vector2 = at
	for i: int in 30:
		var next: Vector2 = top + up * 0.5
		if slope_deg(next.x, next.y) < 38.0:
			break
		top = next
	var foot: Vector2 = at
	var below: float = 0.0
	for i: int in 30:
		var next: Vector2 = foot - up * 0.5
		if slope_deg(next.x, next.y) < 38.0 or _h(next.x, next.y) < -1.5:
			break
		foot = next
		below += 0.5
	return Vector3(_h(foot.x, foot.y), _h(top.x + up.x * 0.5, top.y + up.y * 0.5), below)


## How wide the face through [param at] is, along the contour: as far as it
## stays steep and faces the same way, each side (at most 7 m each).
func _face_width(at: Vector2, up: Vector2) -> float:
	var across: Vector2 = Vector2(up.y, -up.x)
	var total: float = 0.0
	for side: float in [1.0, -1.0]:
		var reach: float = 0.0
		while reach < 7.0:
			var p: Vector2 = at + across * side * (reach + 0.5)
			if slope_deg(p.x, p.y) < FACE_SLOPE - 8.0:
				break
			var here: Vector2 = _uphill_wide(p)
			if here == Vector2.ZERO or here.dot(up) < 0.75:
				break
			reach += 0.5
		total += reach
	return total


func _formation_near(at: Vector2, apart: float) -> bool:
	for formation: Formation in formations:
		if formation.centre.distance_to(at) < apart:
			return true
	return false


## Builds one formation on the face through [param site]; false if it doesn't
## fit there (too small, or in the way of the path, a door or a cottage).
func _build_formation(site: Vector4, major: bool) -> bool:
	var smallest: Vector2 = MAJOR_MIN if major else SECONDARY_MIN
	var largest: Vector2 = MAJOR_MAX if major else SECONDARY_MAX
	var at: Vector2 = Vector2(site.x, site.y)
	var up: Vector2 = _uphill_wide(at)
	var face: Vector3 = _walk_face(at, up)
	var foot_h: float = maxf(face.x, 0.0)
	var tall: float = face.y - foot_h
	if tall < smallest.y - 0.3 or (not major and tall > largest.y + 6.0):
		return false
	var wide: float = _face_width(at, up)
	if wide < smallest.x * 0.8:
		return false
	var facing: Vector2 = -up
	var across: Vector2 = Vector2(facing.y, -facing.x)
	var foot: Vector2 = at - up * face.z
	var formation: Formation = Formation.new()
	formation.major = major
	formation.centre = foot
	formation.facing = facing
	formation.foot = foot_h
	var dip_sign: float = 1.0 if across.dot(STRATA) >= 0.0 else -1.0
	formation.dip = _rng.randf_range(DIP.x, DIP.y) * dip_sign
	var lean: float = -_rng.randf_range(0.06, 0.18)
	# Its size from the front, inside the range for its kind.
	var width: float = clampf(_rng.randf_range(smallest.x + 0.6, largest.x - 1.0), smallest.x + 0.3,
			maxf(wide * 1.1, smallest.x + 0.3))
	var height: float = clampf(minf(tall + 0.4, _rng.randf_range(lerpf(smallest.y, largest.y, 0.4),
			largest.y - 0.3)), smallest.y + 0.2, largest.y - 0.3)
	var count: int = clampi(roundi(width / 2.3), 3, 5) if major else clampi(roundi(width / 1.6), 2, 3)
	# The pieces: a recipe, realised at a scale until the whole fits its range.
	var recipe: Array[Dictionary] = []
	var spacing: float = width / count
	var tallest: int = _rng.randi() % count
	for i: int in count:
		var model: String = IslandModels.CLIFFS[0]
		if major and (i == 0 or i == count - 1) and _rng.randf() < 0.45:
			model = IslandModels.CLIFFS[1]
		elif not major and _rng.randf() < 0.3:
			model = IslandModels.CLIFFS[1]
		recipe.append({
			"model": model,
			"along": (i + 0.5) * spacing - width * 0.5 + _rng.randf_range(-0.2, 0.2) * spacing,
			"wide": spacing * _rng.randf_range(1.35, 1.8),
			"tall": height * (1.0 if i == tallest else _rng.randf_range(0.72, 0.97)),
			"sink": _rng.randf_range(SINK.x, SINK.y),
			"deep": _rng.randf_range(2.4, 3.6),
			"proud": _rng.randf_range(-0.25, 0.45),
			"turn": _rng.randf_range(-0.14, 0.14),
			"dip": _rng.randf_range(-0.04, 0.04),
			"lean": lean + _rng.randf_range(-0.03, 0.03),
		})
	var ledge: Dictionary = {}
	if major and _rng.randf() < LEDGE_CHANCE:
		ledge = {
			"wide": _rng.randf_range(LEDGE_MIN.x + 0.3, minf(LEDGE_MAX.x - 0.3, width)),
			"tall": _rng.randf_range(LEDGE_MIN.y + 0.1, LEDGE_MAX.y - 0.2),
			"deep": _rng.randf_range(1.8, 2.6),
			"along": _rng.randf_range(-0.25, 0.25) * width,
			"up": _rng.randf_range(0.35, 0.6),
		}
	# Realise it, then shrink or grow it until it is the size meant (its tilt
	# and overlaps make it wider than its pieces' spacing).
	var scale: Vector2 = Vector2.ONE
	var pieces: Array[Spot] = []
	for attempt: int in 6:
		pieces = _realise(formation, recipe, ledge, scale, across, height)
		var size: Vector2 = formation_size_of(pieces, formation)
		var fix: Vector2 = Vector2.ONE
		if absf(size.x - width) > 0.25:
			fix.x = width / size.x
		if absf(size.y - height) > 0.2:
			fix.y = height / size.y
		if fix == Vector2.ONE:
			break
		scale *= fix
	var size_now: Vector2 = formation_size_of(pieces, formation)
	if size_now.x < smallest.x or size_now.x > largest.x or size_now.y < smallest.y \
			or size_now.y > largest.y:
		return false
	# Every piece clear of the path, doors, cottages, lamps, jetty and washing,
	# and every face looking downhill, not into a slope (#306).
	for piece: Spot in pieces:
		if not _cliff_clear(piece) or (not piece.ledge and _faces_uphill(piece)):
			return false
	var index: int = formations.size()
	for piece: Spot in pieces:
		piece.formation = index
		formation.pieces.append(piece)
		_spots.append(piece)
		_taken.append(Vector3(piece.position.x, piece.position.z, 1.6))
		if not piece.ledge and _rng.randf() < 0.45:
			_add_ledge_plant(piece)
	formations.append(formation)
	_feet.append(Vector3(foot.x + facing.x * 1.6, foot.y + facing.y * 1.6, atan2(facing.x, facing.y)))
	return true


## The pieces of [param formation] from [param recipe] (and a ledge across
## them, if [param ledge] has one), at [param scale] (width, height).
func _realise(formation: Formation, recipe: Array[Dictionary], ledge: Dictionary, scale: Vector2,
		across: Vector2, height: float) -> Array[Spot]:
	var pieces: Array[Spot] = []
	var yaw: float = atan2(formation.facing.x, formation.facing.y)
	for step: Dictionary in recipe:
		var model: String = step["model"]
		var fit: Vector3 = IslandModels.FIT[model]
		var sink: float = step["sink"]
		var tall: float = step["tall"]
		var wide: float = step["wide"]
		var deep: float = step["deep"]
		var turn: float = step["turn"]
		var dip: float = step["dip"]
		var lean: float = step["lean"]
		var along: float = step["along"]
		var proud: float = step["proud"]
		var piece_tall: float = tall * scale.y / (1.0 - sink)
		var stretch: Vector3 = Vector3(wide * scale.x / fit.x, piece_tall / fit.y, deep / fit.z)
		# Taller than wide, but never stretched up more than so much.
		stretch.x = clampf(stretch.x, stretch.y / MAX_STRETCH, stretch.y)
		var spot: Spot = Spot.new()
		spot.kind = Kind.CLIFF
		spot.model = model
		spot.yaw = yaw + turn
		spot.dip = formation.dip + dip
		spot.lean = Vector2(lean, 0.0)
		spot.scale3 = stretch
		var size: Vector3 = fit * stretch
		spot.size = size.y
		# Its front just proud of the face's foot, its back in the slope.
		var front: Vector2 = formation.centre + across * along * scale.x + formation.facing * proud
		var middle: Vector2 = front - formation.facing * size.z * 0.5
		var low: float = _footprint_low(middle, spot.yaw, size)
		if is_nan(low):
			low = formation.foot
		spot.ground = maxf(low, formation.foot - 1.0)
		spot.position = Vector3(middle.x, spot.ground - piece_tall * sink, middle.y)
		# Where the ground falls away under a corner (the face's foot drops to
		# the sea or a lower terrace), it goes deeper, so no edge hangs.
		var under: float = _corners_low(spot)
		if spot.position.y > under - 0.1:
			spot.position.y = under - 0.1
		pieces.append(spot)
	if not ledge.is_empty():
		var spot: Spot = Spot.new()
		spot.kind = Kind.CLIFF
		spot.ledge = true
		spot.model = IslandModels.CLIFFS[0]
		spot.roll = PI * 0.5
		spot.yaw = yaw
		# Nearly level: a ledge interrupts the face, it doesn't follow its dip.
		spot.dip = formation.dip * 0.2
		var fit: Vector3 = IslandModels.FIT[spot.model]
		var ledge_wide: float = ledge["wide"]
		var ledge_along: float = ledge["along"]
		var ledge_up: float = ledge["up"]
		var wide: float = clampf(ledge_wide * scale.x, LEDGE_MIN.x + 0.1, LEDGE_MAX.x - 0.2)
		var tall: float = ledge["tall"]
		var deep: float = ledge["deep"]
		# On its side, the model's width is the ledge's height and its height
		# the ledge's width.
		spot.scale3 = Vector3(tall / fit.x, wide / fit.y, deep / fit.z)
		spot.size = tall
		var at: Vector2 = formation.centre + across * ledge_along * scale.x \
				- formation.facing * (deep * 0.5 - 0.7)
		spot.position = Vector3(at.x, formation.foot + height * scale.y * ledge_up, at.y)
		pieces.append(spot)
	return pieces


## A formation's size seen from the front (width along its face, height from
## its foot to its highest point), in metres.
static func formation_size(formation: Formation) -> Vector2:
	return formation_size_of(formation.pieces, formation)


static func formation_size_of(pieces: Array[Spot], formation: Formation) -> Vector2:
	var across: Vector2 = Vector2(formation.facing.y, -formation.facing.x)
	var left: float = INF
	var right: float = -INF
	var top: float = -INF
	for piece: Spot in pieces:
		for corner: Vector3 in piece_corners(piece):
			var along: float = (Vector2(corner.x, corner.z) - formation.centre).dot(across)
			left = minf(left, along)
			right = maxf(right, along)
			top = maxf(top, corner.y)
	return Vector2(right - left, top - formation.foot)


## A cliff piece's or boulder's turn: about the vertical, its lean, and its
## roll and dip about its facing axis. [IslandPlants] draws it with this.
static func piece_turn(spot: Spot) -> Basis:
	return Basis.from_euler(Vector3(spot.lean.x, spot.yaw, spot.lean.y)) \
			* Basis(Vector3.BACK, spot.roll + spot.dip)


## The size of a cliff piece's or boulder's box on its model's own axes, in
## metres.
static func box_size(spot: Spot) -> Vector3:
	return IslandModels.FIT[spot.model] * spot.scale3


## The eight corners of a cliff piece's or boulder's box, in the world: the
## middle of its footprint at its spot, its lowest corner at the spot's height.
static func piece_corners(spot: Spot) -> PackedVector3Array:
	var turn: Basis = piece_turn(spot)
	var half: Vector3 = box_size(spot) * 0.5
	var corners: PackedVector3Array = PackedVector3Array()
	var low: float = INF
	for i: int in 8:
		var local: Vector3 = Vector3(half.x * (1.0 if i & 1 else -1.0), half.y * (1.0 if i & 2 else -1.0),
				half.z * (1.0 if i & 4 else -1.0))
		var world: Vector3 = turn * local
		corners.append(world)
		low = minf(low, world.y)
	for i: int in 8:
		corners[i] = spot.position + corners[i] - Vector3(0.0, low, 0.0)
	return corners


## The size a cliff piece ends up, in metres (width, height, depth), once
## turned on its side or not (its dip aside).
static func spot_size(spot: Spot) -> Vector3:
	var size: Vector3 = box_size(spot)
	if absf(spot.roll) > 0.1:
		return Vector3(size.y, size.x, size.z)
	return size


## The lowest ground (read from the terrain itself, not the grid: a jointed
## face's steps fall between the grid's samples) under every corner of a
## cliff piece's box and its middle.
func _corners_low(spot: Spot) -> float:
	var low: float = _ground(spot.position.x, spot.position.z)
	for corner: Vector3 in piece_corners(spot):
		low = minf(low, _ground(corner.x, corner.z))
	return low


## The ground's height at (x, z), read from the terrain (or shape) itself.
func _ground(x: float, z: float) -> float:
	var value: float = _height.call(x, z)
	return value


## The lowest ground under a piece of [param size] standing at [param centre]
## turned by [param yaw], on a grid over its footprint.
func _footprint_low(centre: Vector2, yaw: float, size: Vector3) -> float:
	var low: float = INF
	var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var forward: Vector2 = Vector2(sin(yaw), cos(yaw))
	for i: int in 3:
		for j: int in 3:
			var p: Vector2 = centre + right * (i - 1) * size.x * 0.45 + forward * (j - 1) * size.z * 0.45
			var h: float = _ground(p.x, p.y)
			if is_nan(h):
				return NAN
			low = minf(low, h)
	return low


## Whether a piece's footprint keeps off the path, the doors, the cottages,
## the lamps, the jetty and the washing line.
func _cliff_clear(piece: Spot) -> bool:
	var corners: PackedVector3Array = piece_corners(piece)
	var points: Array[Vector2] = [Vector2(piece.position.x, piece.position.z)]
	for corner: Vector3 in corners:
		points.append(Vector2(corner.x, corner.z))
	for p: Vector2 in points:
		if _shape.path_at(p.x, p.y).x < PATH_CLEAR + 0.4 or door_distance(p.x, p.y) < 5.0:
			return false
		if shelf_distance(p.x, p.y) < 1.0 or p.distance_to(HomeIslandShape.JETTY) < 6.0 \
				or washing_distance(p.x, p.y) < WASHING_CLEAR \
				or p.distance_to(HomeIslandShape.CENTRE) < HomeIslandShape.PLATEAU_RADIUS + 0.5:
			return false
		for lamp: Vector3 in HomeIslandShape.LAMPS:
			if Vector2(lamp.x, lamp.z).distance_to(p) < 2.5:
				return false
	return true


## Grass or a shrub on top of a piece, near its front edge.
func _add_ledge_plant(cliff: Spot) -> void:
	var plant: Spot = Spot.new()
	var grass: bool = _rng.randf() < 0.45
	plant.kind = Kind.GRASS if grass else Kind.SCRUB
	plant.model = _choose(IslandModels.GRASS if grass else IslandModels.SCRUB)
	plant.size = _rng.randf_range(0.8, 1.3) if grass else _rng.randf_range(0.5, 1.0)
	plant.yaw = _rng.randf() * TAU
	plant.on_cliff = true
	# The middle of its top face, a little towards the front.
	var turn: Basis = piece_turn(cliff)
	var half: Vector3 = box_size(cliff) * 0.5
	var corners: PackedVector3Array = piece_corners(cliff)
	var middle: Vector3 = Vector3.ZERO
	for corner: Vector3 in corners:
		middle += corner / 8.0
	var top: Vector3 = middle + turn * Vector3(0.0, half.y, half.z * 0.3)
	plant.position = top - Vector3(0.0, 0.08, 0.0)
	_spots.append(plant)


## Boulders at the feet of some formations, and a few at the waterline.
func _place_boulders() -> void:
	var boulders: int = 0
	var want: int = _rng.randi_range(BOULDERS.x + 2, BOULDERS.y - 2)
	for pass_index: int in 4:
		for foot: Vector3 in _feet:
			if boulders >= want:
				return
			var facing: Vector2 = Vector2(sin(foot.z), cos(foot.z))
			var along: Vector2 = Vector2(cos(foot.z), -sin(foot.z)) * _rng.randf_range(-4.0, 4.0)
			var at: Vector2 = Vector2(foot.x, foot.y) + along + facing * _rng.randf_range(-0.5, 2.5)
			if _add_boulder(at, _rng.randf_range(0.4, 0.8)):
				boulders += 1


func _add_boulder(at: Vector2, scale: float) -> bool:
	var size3: Vector3 = IslandModels.FIT[IslandModels.BOULDER_MODEL] * scale
	# Its own turn first, so the ground is read under the boulder as it lies.
	var turn: float = _rng.randf() * TAU
	var low: float = _footprint_low(at, turn, size3)
	var ground: float = _h(at.x, at.y)
	if is_nan(low) or low < -1.0 or is_nan(ground) or ground < 0.2 or slope_deg(at.x, at.y) > ROCK_SLOPE:
		return false
	if _shape.path_at(at.x, at.y).x < PATH_CLEAR + 1.5 or door_distance(at.x, at.y) < 6.0 \
			or shelf_distance(at.x, at.y) < 1.5 or washing_distance(at.x, at.y) < WASHING_CLEAR \
			or at.distance_to(HomeIslandShape.JETTY) < 6.0 or not _free(at, 1.2):
		return false
	var boulder: Spot = Spot.new()
	boulder.kind = Kind.BOULDER
	boulder.model = IslandModels.BOULDER_MODEL
	boulder.yaw = turn
	boulder.size = size3.y
	boulder.scale3 = Vector3.ONE * scale
	boulder.ground = low
	boulder.position = Vector3(at.x, low - 0.25, at.y)
	_spots.append(boulder)
	_taken.append(Vector3(at.x, at.y, 2.0))
	return true


## Whether a cliff piece's face looks into a slope: the ground three metres
## in front of it is 0.4 m or more above the ground three metres behind
## (#306).
func _faces_uphill(piece: Spot) -> bool:
	var forward: Vector2 = Vector2(sin(piece.yaw), cos(piece.yaw))
	var here: Vector2 = Vector2(piece.position.x, piece.position.z)
	return _h(here.x + forward.x * 3.0, here.y + forward.y * 3.0) \
			>= _h(here.x - forward.x * 3.0, here.y - forward.y * 3.0) + 0.4


# --- Rock in the paths' banks (#306) ----------------------------------------

## Where a path cuts into a steep bank, the heightmap (a point every half
## metre) can only make a smooth, flat-faced slope; seen from the path a
## metre away that reads as painted plaster, not rock. So rock pieces stand
## in those banks, faces to the path, as in the painted reference: the path
## runs between real rock.
func _place_bank_rocks() -> void:
	var placed: Array[Vector2] = []
	for path: PackedVector3Array in HomeIslandShape.walked(BANK_EVERY):
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var along: Vector2 = Vector2(b.x - a.x, b.z - a.z)
			if along.length() < 0.5:
				continue
			along = along.normalized()
			var mid: Vector2 = Vector2(a.x + b.x, a.z + b.z) * 0.5
			var path_height: float = (a.y + b.y) * 0.5
			for side: float in [1.0, -1.0]:
				var out: Vector2 = along.orthogonal() * side
				var edge: Vector2 = mid + out * (HomeIslandShape.PATH_HALF_WIDTH + 0.4)
				var far: Vector2 = edge + out * BANK_LOOK
				var rise: float = _h(far.x, far.y) - path_height
				if is_nan(rise) or rise < BANK_RISE:
					continue
				if _h(far.x, far.y) - _h(edge.x, edge.y) < tan(deg_to_rad(BANK_STEEP)) * BANK_LOOK * 0.6:
					continue
				_add_bank_rock(mid, out, path_height, rise, placed)


func _add_bank_rock(mid: Vector2, out: Vector2, path_height: float, rise: float,
		placed: Array[Vector2]) -> void:
	var model: String = IslandModels.CLIFFS[0] if _rng.randf() < 0.75 else IslandModels.CLIFFS[1]
	var fit: Vector3 = IslandModels.FIT[model]
	var tall: float = clampf(rise + _rng.randf_range(0.2, 0.8), BANK_TALL.x, BANK_TALL.y) \
			/ (1.0 - BANK_SINK)
	var wide: float = _rng.randf_range(1.8, 3.0)
	var deep: float = _rng.randf_range(1.8, 2.6)
	var stretch: Vector3 = Vector3(wide / fit.x, tall / fit.y, deep / fit.z)
	stretch.x = clampf(stretch.x, stretch.y / MAX_STRETCH, stretch.y)
	var size: Vector3 = fit * stretch
	var centre: Vector2 = mid + out * (BANK_FRONT + size.z * 0.5) \
			+ out.orthogonal() * _rng.randf_range(-0.4, 0.4)
	for other: Vector2 in placed:
		if other.distance_to(centre) < size.x * 0.55:
			return
	var spot: Spot = Spot.new()
	spot.kind = Kind.CLIFF
	spot.bank = true
	spot.model = model
	# Its face (+Z) towards the path.
	spot.yaw = atan2(-out.x, -out.y) + _rng.randf_range(-0.12, 0.12)
	spot.dip = _rng.randf_range(-0.12, 0.12)
	spot.lean = Vector2(_rng.randf_range(-0.12, 0.0), 0.0)
	spot.scale3 = stretch
	spot.size = size.y
	# Nothing of it may reach another walkway (a zig-zag's next stretch), a
	# door, a cottage or a lamp.
	spot.position = Vector3(centre.x, path_height - tall * BANK_SINK, centre.y)
	for corner: Vector3 in piece_corners(spot):
		if _shape.path_at(corner.x, corner.z).x < HomeIslandShape.PATH_HALF_WIDTH + 0.25 \
				or door_distance(corner.x, corner.z) < DOOR_CLEAR \
				or shelf_distance(corner.x, corner.z) < 0.5:
			return
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		if Vector2(lamp.x, lamp.z).distance_to(centre) < 2.5:
			return
	# Like every cliff piece, it faces downhill (where two stretches of a
	# zig-zag pass, it may not).
	if _faces_uphill(spot):
		return
	spot.ground = path_height
	_spots.append(spot)
	_taken.append(Vector3(centre.x, centre.y, 1.2))
	placed.append(centre)


# --- Landmark trees -------------------------------------------------------

## The big windswept trees that break the island's outline and make it read
## as wooded from the sea, each the Meshy wind-bent tree leaning downwind,
## wider than tall: the landmark on the upper-left ridge (as seen from the
## sea), spread extra wide; two on the upper terraces, two on the middle
## shoulders and two by cottages (#281: bigger and more of them, so their
## canopies still read in a thumbnail).
func _place_landmarks() -> void:
	# (height, the least and most ground height, how near a cottage, and how
	# much wider than the model grows it the crown spreads).
	var wanted: Array[Dictionary] = [
		{"tall": 9.4, "low": 20.0, "high": 45.0, "left": true, "spread": 1.4},
		{"tall": 7.6, "low": 20.0, "high": 45.0, "spread": 1.2},
		{"tall": 7.0, "low": 14.0, "high": 40.0, "spread": 1.2},
		{"tall": 6.4, "low": 8.0, "high": 22.0, "spread": 1.15},
		{"tall": 5.8, "low": 6.0, "high": 22.0, "spread": 1.15},
		{"tall": 5.0, "low": 2.0, "high": 30.0, "cottage": true, "spread": 1.1},
		{"tall": 4.6, "low": 2.0, "high": 34.0, "cottage": true, "spread": 1.1},
	]
	var placed: Array[Vector2] = []
	for want: Dictionary in wanted:
		var best: Vector2 = Vector2.INF
		var best_score: float = -INF
		var tall: float = want["tall"]
		var lowest: float = want["low"]
		var highest: float = want["high"]
		var spread: float = want["spread"]
		var wide: float = tall * spread * IslandModels.LANDMARK_FIT.x / IslandModels.LANDMARK_FIT.y
		var x: float = AREA.position.x
		while x <= AREA.end.x:
			var z: float = AREA.position.y
			while z <= AREA.end.y:
				var at: Vector2 = Vector2(x, z)
				z += 1.0
				var ground: float = _h(at.x, at.y)
				if ground < lowest or ground > highest:
					continue
				if not _landmark_ok(at, wide, placed):
					continue
				if want.get("cottage", false) and shelf_distance(at.x, at.y) > 8.0:
					continue
				var score: float = _landmark_score(at, ground, tall, wide, want)
				if score > best_score:
					best_score = score
					best = at
			x += 1.0
		if best == Vector2.INF:
			continue
		placed.append(best)
		var spot: Spot = Spot.new()
		spot.kind = Kind.LANDMARK
		spot.model = IslandModels.LANDMARK
		spot.size = tall
		# Spread wider (across and deep) than the model grows it.
		spot.scale3 = Vector3(spread, 1.0, spread)
		# The model's crown leans along its own -X: turned so that is downwind.
		spot.yaw = landmark_yaw() + _rng.randf_range(-0.15, 0.15)
		spot.position = Vector3(best.x, _ring_low(best, 2.0), best.y)
		_spots.append(spot)
		_taken.append(Vector3(best.x, best.y, 2.5))


## The turn about the vertical that leans the wind-bent tree's crown (along
## its model's -X) downwind ([constant DOWNWIND]).
static func landmark_yaw() -> float:
	return atan2(DOWNWIND.y, -DOWNWIND.x)


## How [param at] suits a landmark tree: high, and seen against the sky from
## the sea; the first one as far left (seen from the sea) as it can be; the
## one by a cottage as near one as it can be without crowding it.
func _landmark_score(at: Vector2, ground: float, tall: float, wide: float, want: Dictionary) -> float:
	var crown: Vector3 = Vector3(at.x, ground + tall * 0.85, at.y)
	var reach: Vector3 = crown + Vector3(DOWNWIND.x, 0.0, DOWNWIND.y) * wide * 0.4 - Vector3(0.0, tall * 0.15, 0.0)
	var score: float = ground * 0.2
	if seen_from_sea(crown):
		score += 10.0
	if sky_behind(crown):
		score += 6.0
	if sky_behind(reach):
		score += 4.0
	if want.get("left", false):
		# Left of the sea camera's view is +x, seen from the south.
		var look: Vector3 = (SEA_LOOK - SEA_CAMERA).normalized()
		var to: Vector3 = (crown - SEA_CAMERA).normalized()
		score += Vector3.UP.cross(look).normalized().dot(to) * 60.0
	if want.get("cottage", false):
		score -= absf(shelf_distance(at.x, at.y) - 5.0) * 2.0
	return score


func _landmark_ok(at: Vector2, wide: float, placed: Array[Vector2]) -> bool:
	if slope_around(at.x, at.y, 1.2) > TREE_SLOPE - 1.0:
		return false
	if at.distance_to(HomeIslandShape.CENTRE) < HomeIslandShape.PLATEAU_RADIUS + 4.0:
		return false
	for other: Vector2 in placed:
		if other.distance_to(at) < 12.0:
			return false
	if _shape.path_at(at.x, at.y).x < PATH_CLEAR + 1.0 or door_distance(at.x, at.y) < DOOR_CLEAR + 3.0:
		return false
	if shelf_distance(at.x, at.y) < maxf(wide * 0.3, 2.0) or washing_distance(at.x, at.y) < WASHING_CLEAR + 1.0:
		return false
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		if Vector2(lamp.x, lamp.z).distance_to(at) < 3.0:
			return false
	return _free(at, 2.0)


## The lowest ground in a ring of [param radius] round [param at] (and at it).
func _ring_low(at: Vector2, radius: float) -> float:
	var low: float = _h(at.x, at.y)
	for i: int in 8:
		var p: Vector2 = at + Vector2.from_angle(TAU * i / 8.0) * radius
		low = minf(low, _h(p.x, p.y))
	return low


# --- Trees ---------------------------------------------------------------

## Mature trees in groups of two or three on the outer shoulders, twisted and
## windswept, wider and flatter than the kit grows them; then saplings.
func _place_trees() -> void:
	var big: int = 0
	var tries: int = 0
	var want: int = _rng.randi_range(BIG_TREES.x + 1, BIG_TREES.y - 2)
	while big < want and tries < 6000:
		tries += 1
		var centre: Vector2 = _pick()
		if not _tree_ok(centre, 4.0, false):
			continue
		# Mostly on the outer shoulders, away from the summit's bare rock.
		var far: float = centre.distance_to(HomeIslandShape.CENTRE)
		if far < 20.0 or _rng.randf() > clampf((far - 16.0) / 33.0 + 0.3, 0.0, 1.0):
			continue
		# Mostly where they show from the sea (#281), so the island reads as
		# wooded from the boat; a few behind, for the walk round.
		var crown: Vector3 = Vector3(centre.x, _h(centre.x, centre.y) + 4.0, centre.y)
		if not seen_from_sea(crown) and _rng.randf() < 0.75:
			continue
		# Groves along the terraces' lips, where their crowns show over the
		# rock below; fewer out in the middle of a shoulder.
		if not _is_rim(centre) and _rng.randf() < 0.6:
			continue
		# A grove of three to five, each grown from the last along the
		# contour, so it reads as one long mass, not a scatter of singles.
		var members: int = _rng.randi_range(3, 5)
		var last: Vector2 = centre
		for i: int in members:
			if big >= want:
				break
			var at: Vector2 = centre
			if i > 0:
				var found: bool = false
				var along: Vector2 = _uphill(last).orthogonal()
				if along == Vector2.ZERO:
					along = Vector2.from_angle(_rng.randf() * TAU)
				for attempt: int in 12:
					var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
					at = last + along.rotated(_rng.randf_range(-0.6, 0.6)) * side \
							* _rng.randf_range(3.3, 4.6)
					if _tree_ok(at, 4.0, false):
						found = true
						break
				if not found:
					continue
			last = at
			_add(Kind.TREE, _choose(IslandModels.TWISTED), at, _rng.randf_range(5.6, 7.8), 3.0, 0.3)
			# Wider and flatter, windswept, so a group's crowns join into one
			# canopy seen from the sea (#281).
			var flat: float = _rng.randf_range(0.75, 0.85)
			_spots[-1].scale3 = Vector3(1.0 / flat, flat, 1.0 / flat) * Vector3(1.3, 1.0, 1.3)
			big += 1
	var groves: Array[Spot] = []
	for spot: Spot in _spots:
		if spot.kind == Kind.TREE:
			groves.append(spot)
	var small: int = 0
	var want_small: int = _rng.randi_range(SMALL_TREES.x + 1, SMALL_TREES.y - 1)
	tries = 0
	while small < want_small and tries < 4000:
		tries += 1
		var at: Vector2 = _pick()
		# Most saplings fringe the groves, so each reads as one mass.
		if not groves.is_empty() and _rng.randf() < 0.65:
			var host: Spot = groves[_rng.randi() % groves.size()]
			at = Vector2(host.position.x, host.position.z) \
					+ Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3.0, 5.5)
		if _tree_ok(at, 2.6, true):
			_add(Kind.SAPLING, _choose(IslandModels.SAPLINGS), at, _rng.randf_range(2.4, 3.6), 2.0, 0.3)
			small += 1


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

## Shrubs in irregular colonies, 0.3 to 1.5 m tall: a few big ones in the
## middle of each, smaller ones trailing off along the contour, at the
## cliffs' feet, along the path's walls, in the crevices between formations
## and on the terraces' edges. A colony either side of each door's terrace.
func _place_shrubs() -> void:
	var want_big: int = _rng.randi_range(BIG_SHRUBS.y - 8, BIG_SHRUBS.y - 2)
	var want_small: int = _rng.randi_range(SMALL_SHRUBS.y - 10, SMALL_SHRUBS.y - 2)
	var counts: Vector2i = Vector2i.ZERO
	# At the edges of each door's terrace, either side.
	for d: int in _doors.size():
		var right: Vector2 = Vector2(_door_dirs[d].y, -_door_dirs[d].x)
		for side: float in [1.0, -1.0]:
			for attempt: int in 8:
				var at: Vector2 = _doors[d] + right * side * _rng.randf_range(4.2, 5.6) \
						- _door_dirs[d] * _rng.randf_range(-1.0, 2.0)
				if _shrub_ok(at, 1.0, 0.8):
					counts += _colony(at, _rng.randi_range(3, 5), 2.0, want_big - counts.x,
							want_small - counts.y)
					break
	var tries: int = 0
	while (counts.x < want_big or counts.y < want_small) and tries < 9000:
		tries += 1
		var roll: float = _rng.randf()
		var at: Vector2
		if roll < 0.35 and not _feet.is_empty():
			var foot: Vector3 = _feet[_rng.randi() % _feet.size()]
			at = Vector2(foot.x, foot.y) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 3.5)
		elif roll < 0.55:
			at = _below_path()
		else:
			at = _pick()
			if not (_is_foot(at) or _is_rim(at)):
				continue
		if not _shrub_ok(at, 1.0, 0.8):
			continue
		counts += _colony(at, _rng.randi_range(5, 11), _rng.randf_range(2.5, 6.0),
				want_big - counts.x, want_small - counts.y)


## One colony round [param seed]: [param members] shrubs strung along the
## contour over about [param length] metres, the biggest in the middle. Adds
## at most [param big_left] big ones and [param small_left] small ones, and
## returns how many of each it added.
func _colony(seed: Vector2, members: int, length: float, big_left: int, small_left: int) -> Vector2i:
	var added: Vector2i = Vector2i.ZERO
	var along: Vector2 = _uphill(seed).orthogonal()
	if along == Vector2.ZERO:
		along = Vector2.from_angle(_rng.randf() * TAU)
	var thick: float = _rng.randf_range(0.7, 1.6)
	var bend: float = _rng.randf_range(-0.35, 0.35)
	for m: int in members:
		var t: float = _rng.randf_range(-1.0, 1.0)
		var off: float = _rng.randf_range(-1.0, 1.0) * thick * 0.5 * (1.0 - absf(t) * 0.5)
		var at: Vector2 = seed + along * t * length * 0.5 + along.orthogonal() * (off + bend * t * t * length * 0.3)
		var middle: float = 1.0 - absf(t)
		var size: float = lerpf(0.3, 1.5, clampf(middle * _rng.randf_range(0.55, 1.05) + 0.1, 0.0, 1.0))
		var big: bool = size > 0.85
		if big and added.x >= big_left:
			big = false
			size = _rng.randf_range(0.5, 0.85)
		if not big and added.y >= small_left:
			continue
		if not _shrub_ok(at, 0.6, size * 0.45):
			continue
		if big:
			_add(Kind.SHRUB, _choose(IslandModels.SHRUBS), at, size, size * 0.6, 0.1)
			added.x += 1
		else:
			_add(Kind.SCRUB, _choose(IslandModels.SCRUB), at, size, size * 0.5, 0.1)
			added.y += 1
	return added


func _shrub_ok(at: Vector2, radius: float, room: float) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 1.5:
		return false
	if _shape.shingle_at(at.x, at.y) > 0.2 or slope_around(at.x, at.y, radius) > SHRUB_SLOPE:
		return false
	return _clear(at, PATH_CLEAR, 1.0, 0.0) and _free(at, room)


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


## The direction the ground rises in, read over a couple of metres so a
## face's bumps don't turn it.
func _uphill_wide(at: Vector2) -> Vector2:
	var e: float = 2.0
	var rise: Vector2 = Vector2(_h(at.x + e, at.y) - _h(at.x - e, at.y),
			_h(at.x, at.y + e) - _h(at.x, at.y - e))
	return rise.normalized() if rise.length() > 0.2 else Vector2.ZERO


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
				_add(Kind.FLOWER, _choose(IslandModels.FLOWERS), at, _rng.randf_range(0.45, 0.7), 0.5, 0.1)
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
			_add(Kind.FLOWER, _choose(IslandModels.FLOWERS), at, _rng.randf_range(0.35, 0.6), 0.7, 0.1)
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
	var walked: Array[PackedVector3Array] = HomeIslandShape.walked(2.0)
	var path: PackedVector3Array = walked[_rng.randi() % walked.size()]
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
	var walked: Array[PackedVector3Array] = HomeIslandShape.walked(2.0)
	var path: PackedVector3Array = walked[_rng.randi() % walked.size()]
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

## Loose rocks at the cliffs' feet and in the grass, and a few at the
## waterline round the coast.
func _place_rocks() -> void:
	var want: int = _rng.randi_range(ROCK_CLUSTERS.x + 3, ROCK_CLUSTERS.y - 5)
	var got: int = 0
	var tries: int = 0
	# The waterline first: a third of them.
	while got < want / 3 and tries < 4000:
		tries += 1
		var at: Vector2 = _pick()
		var ground: float = _h(at.x, at.y)
		if is_nan(ground) or ground < 0.4 or ground > 1.6 or slope_around(at.x, at.y, 0.6) > ROCK_SLOPE \
				or _shape.shingle_at(at.x, at.y) > 0.2:
			continue
		if not _clear(at, PATH_CLEAR, 1.0, 0.0) or not _free(at, 1.0) \
				or at.distance_to(HomeIslandShape.JETTY) < 8.0:
			continue
		var rock_size: float = _rng.randf_range(0.7, 1.4)
		if _low_under(at, rock_size) < 0.4:
			continue
		_add(Kind.ROCK, _choose(IslandModels.ROCKS), at, rock_size, 1.0, 0.2)
		got += 1
	tries = 0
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


# --- Clutter (#281) ---------------------------------------------------------

## The small things that make the island hold up close: pebbles and tufts of
## grass along both edges of every path, pebbles at the cliffs' feet and on
## the coves, driftwood and rope where the sea leaves them, and crates,
## barrels, rope and tools by the doors and the jetty.
func _place_clutter() -> void:
	_place_path_edges()
	_place_foot_pebbles()
	_place_cove_clutter()
	_place_door_props()
	_place_jetty_props()


## Along each stretch of path, every metre or two on one side or the other,
## a pebble cluster or a tuft of grass, between the stones' edge and the wall.
func _place_path_edges() -> void:
	var pebbles: int = 0
	var tufts: int = 0
	for path: PackedVector3Array in HomeIslandShape.walked(2.0):
		for i: int in path.size() - 1:
			var a: Vector2 = Vector2(path[i].x, path[i].z)
			var b: Vector2 = Vector2(path[i + 1].x, path[i + 1].z)
			var length: float = a.distance_to(b)
			if length < 0.01:
				continue
			var along: Vector2 = (b - a) / length
			var t: float = _rng.randf_range(0.0, 1.0)
			while t < length:
				var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
				var out: float = _rng.randf_range(PATH_EDGE.x, PATH_EDGE.y)
				var pebble: bool = _rng.randf() < 0.4
				var size: float = _rng.randf()
				var at: Vector2 = a + along * t + along.orthogonal() * side * out
				t += _rng.randf_range(0.5, 1.4)
				if not _edge_ok(at, PEBBLE_SLOPE if pebble else TUFT_SLOPE):
					continue
				if pebble and pebbles < PATH_PEBBLES.y:
					_add_clutter(Kind.PEBBLE, _choose(IslandModels.PATH_PEBBLES), at,
							lerpf(0.1, 0.2, size), 0.2)
					pebbles += 1
				elif not pebble and tufts < PATH_TUFTS.y:
					var model: String = _choose(IslandModels.TUFTS)
					var tall: float = lerpf(0.45, 0.8, size) if model.contains("Tall") \
							else lerpf(0.3, 0.55, size)
					_add_clutter(Kind.TUFT, model, at, tall, 0.25)
					tufts += 1


## Whether [param at], beside a path, is a spot for a pebble or a tuft: off
## the stones (of this stretch and any other), on dry ground no steeper than
## [param steepest] degrees,
## clear of the doorsteps, lamps, washing line and cottages.
func _edge_ok(at: Vector2, steepest: float) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 0.6 or slope_deg(at.x, at.y) > steepest:
		return false
	return _clutter_clear(at, PATH_EDGE.x) and _free(at, 0.1)


## Clear for clutter: at least [param path_clear] from the path's middle, and
## clear of the doorsteps, lamps, washing line and the cottages themselves.
func _clutter_clear(at: Vector2, path_clear: float) -> bool:
	if _shape.path_at(at.x, at.y).x < path_clear:
		return false
	if door_distance(at.x, at.y) < CLUTTER_DOOR_CLEAR \
			or washing_distance(at.x, at.y) < CLUTTER_WASHING_CLEAR:
		return false
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		if Vector2(lamp.x, lamp.z).distance_to(at) < CLUTTER_LAMP_CLEAR:
			return false
	return shelf_distance(at.x, at.y) > 0.3


## Pebbles at the foot of the rock formations, where stones would fall.
func _place_foot_pebbles() -> void:
	var placed: int = 0
	for pass_index: int in 3:
		for foot: Vector3 in _feet:
			if placed >= FOOT_PEBBLES.y:
				return
			var facing: Vector2 = Vector2(sin(foot.z), cos(foot.z))
			var across: Vector2 = Vector2(facing.y, -facing.x)
			var at: Vector2 = Vector2(foot.x, foot.y) + facing * _rng.randf_range(-0.6, 1.6) \
					+ across * _rng.randf_range(-3.5, 3.5)
			var size: float = _rng.randf_range(0.12, 0.26)
			var ground: float = _h(at.x, at.y)
			if is_nan(ground) or ground < 0.3 or slope_deg(at.x, at.y) > PEBBLE_SLOPE:
				continue
			if not _clutter_clear(at, PATH_CLEAR) or not _free(at, 0.2):
				continue
			_add_clutter(Kind.PEBBLE, _choose(IslandModels.PATH_PEBBLES), at, size, 0.3)
			placed += 1


## On each cove and the jetty's beach: a piece or two of driftwood thrown up
## on the flattest dry shingle, a coil of rope on the first cove and the
## beach, then pebbles.
func _place_cove_clutter() -> void:
	var placed: int = 0
	var coves: Array[Dictionary] = []
	coves.append_array(HomeIslandShape.COVES)
	coves.append({"centre": HomeIslandShape.BEACH_CENTRE, "half": HomeIslandShape.BEACH_HALF})
	for c: int in coves.size():
		var cove: Dictionary = coves[c]
		var centre: Vector2 = cove["centre"]
		var half: Vector2 = cove["half"]
		# The driftwood and rope first (they need the room), on the most even
		# dry spots: a log lies along the slope's contour (the model's length
		# is along its x), as the sea leaves it.
		var spots: Array[Vector4] = _cove_spots(centre, half)
		var wood: int = 0
		var rope: int = 0
		var used: Array[Vector2] = []
		for spot: Vector4 in spots:
			var at: Vector2 = Vector2(spot.x, spot.y)
			var apart: bool = true
			for other: Vector2 in used:
				if other.distance_to(at) < 2.5:
					apart = false
			if not apart or not _free(at, 0.6):
				continue
			if wood < 2 and spot.w < 0.2:
				var size: float = _rng.randf_range(0.22, 0.32)
				_add_prop(IslandModels.DRIFTWOOD, at, size, spot.z + _rng.randf_range(-0.2, 0.2), 1.0)
				wood += 1
				used.append(at)
			elif rope < 1 and (c == 0 or c == coves.size() - 1) and spot.w < 0.12:
				_add_prop(IslandModels.ROPE_COIL, at, 1.0, _rng.randf() * TAU, 0.6)
				rope += 1
				used.append(at)
		var pebbles: int = 0
		for attempt: int in 120:
			var at: Vector2 = centre + Vector2(_rng.randf_range(-1.0, 1.0) * half.x,
					_rng.randf_range(-1.0, 1.0) * half.y)
			var size: float = _rng.randf()
			var ground: float = _ground(at.x, at.y)
			if pebbles >= 10 or placed >= COVE_PEBBLES.y:
				break
			# On the shingle above the tide, or at its top edge.
			if is_nan(ground) or ground < 0.4 or ground > 2.4 or _shape.shingle_at(at.x, at.y) < 0.1:
				continue
			if at.distance_to(HomeIslandShape.JETTY) < 7.0 or not _clutter_clear(at, PATH_EDGE.y):
				continue
			if slope_deg(at.x, at.y) < PEBBLE_SLOPE and _free(at, 0.25):
				_add_clutter(Kind.PEBBLE, _choose(IslandModels.PATH_PEBBLES), at,
						lerpf(0.12, 0.24, size), 0.3)
				pebbles += 1
				placed += 1


## The dry spots on a cove (centre [param centre], half sizes [param half])
## where a log could lie, most even first: x, z, the turn that lays a log
## along the contour there, and how uneven the ground under such a log is (in
## metres, highest minus lowest).
func _cove_spots(centre: Vector2, half: Vector2) -> Array[Vector4]:
	var found: Array[Vector4] = []
	var x: float = -half.x
	while x <= half.x:
		var z: float = -half.y
		while z <= half.y:
			var at: Vector2 = centre + Vector2(x, z)
			z += 0.5
			var ground: float = _h(at.x, at.y)
			if is_nan(ground) or ground < 0.35 or ground > 2.4 or _shape.shingle_at(at.x, at.y) < 0.1:
				continue
			if at.distance_to(HomeIslandShape.JETTY) < 7.0 or not _clutter_clear(at, PATH_EDGE.y):
				continue
			if slope_deg(at.x, at.y) > DRIFTWOOD_SLOPE:
				continue
			var contour: Vector2 = _uphill(at).orthogonal()
			var turn: float = atan2(-contour.y, contour.x) if contour != Vector2.ZERO else 0.0
			found.append(Vector4(at.x, at.y, turn, _ground_spread(at, turn, Vector2(0.7, 0.2))))
		x += 0.5
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool:
		return a.w < b.w if a.w != b.w else (a.x < b.x if a.x != b.x else a.y < b.y))
	return found


## A little group against the front wall of each cottage, either side of its
## door past the flower pots: barrels, crates, rope.
func _place_door_props() -> void:
	# The pots either side of every door (IslandDressing's and the jetty
	# cottage's own) are there first.
	for d: int in HomeIslandShape.SHELVES.size():
		var shelf: Dictionary = HomeIslandShape.SHELVES[d]
		var pos: Vector3 = shelf["pos"]
		var half: Vector2 = shelf["half"]
		var right: Vector2 = Vector2(_door_dirs[d].y, -_door_dirs[d].x)
		for side: float in [1.0, -1.0]:
			var pots: Vector2 = Vector2(pos.x, pos.z) + _door_dirs[d] * half.y * 0.97 \
					+ right * side * IslandDressing.POT_SIDE
			_taken.append(Vector3(pots.x, pots.y, 0.75))
	for d: int in HomeIslandShape.SHELVES.size():
		var shelf: Dictionary = HomeIslandShape.SHELVES[d]
		var pos: Vector3 = shelf["pos"]
		var half: Vector2 = shelf["half"]
		var facing: Vector2 = _door_dirs[d]
		var right: Vector2 = Vector2(facing.y, -facing.x)
		var middle: Vector2 = Vector2(pos.x, pos.z)
		for side: float in [1.0, -1.0]:
			var along: float = _rng.randf_range(2.9, 3.4)
			# Two or three: the paths' banks leave less level ground by some
			# doors than there was (#306).
			var group: int = _rng.randi_range(2, 3)
			for _k: int in group:
				var model: String = _choose(IslandModels.DOOR_PROPS)
				# Not the same thing twice in a row.
				if not _spots.is_empty() and _spots[-1].model == model:
					model = IslandModels.DOOR_PROPS[(IslandModels.DOOR_PROPS.find(model) + 1) \
							% IslandModels.DOOR_PROPS.size()]
				var out: float = half.y + 0.45 + _rng.randf_range(0.0, 0.25)
				var yaw: float = atan2(facing.x, facing.y) + _rng.randf_range(-0.5, 0.5)
				var at: Vector2 = middle + facing * out + right * side * along
				along += _rng.randf_range(0.65, 0.85)
				if along > half.x + 1.6:
					break
				if absf(_h(at.x, at.y) - pos.y) > 0.25 or not _prop_ok(at, 0.4):
					continue
				_add_prop(model, at, 1.0, yaw, 0.4)


## By the jetty's land end, on the ground beside the path: the gear a
## chain-tender keeps by the water.
func _place_jetty_props() -> void:
	var end: Vector2 = Vector2(HomeIslandShape.JETTY.x, HomeIslandShape.JETTY.y + 6.5)
	var placed: int = 0
	for attempt: int in 200:
		if placed >= 3:
			return
		var at: Vector2 = end + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.5, 6.5)
		var model: String = _choose(IslandModels.JETTY_PROPS)
		var yaw: float = _rng.randf() * TAU
		var ground: float = _h(at.x, at.y)
		if is_nan(ground) or ground < 0.9 or not _prop_ok(at, 0.45):
			continue
		_add_prop(model, at, 1.0, yaw, 0.45)
		placed += 1


## How far the highest ground is above the lowest over a footprint
## [param half] metres either way (along its x, then its z) round [param at],
## turned by [param yaw].
func _ground_spread(at: Vector2, yaw: float, half: Vector2) -> float:
	var along: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var across: Vector2 = along.orthogonal()
	var low: float = INF
	var high: float = -INF
	for i: int in 5:
		for j: int in 3:
			var p: Vector2 = at + along * half.x * (i / 2.0 - 1.0) + across * half.y * (j - 1.0)
			var h: float = _ground(p.x, p.y)
			low = minf(low, h)
			high = maxf(high, h)
	return high - low


## Whether a prop can stand at [param at]: gentle dry ground, off the path's
## edge, clear of the doorstep, lamps, washing line and anything else.
func _prop_ok(at: Vector2, room: float) -> bool:
	var ground: float = _h(at.x, at.y)
	if is_nan(ground) or ground < 0.6 or slope_around(at.x, at.y, 0.4) > PROP_SLOPE:
		return false
	return _clutter_clear(at, PATH_EDGE.y) and door_distance(at.x, at.y) > DOOR_CLEAR - 0.6 \
			and _free(at, room)


## A pebble cluster or tuft at [param at], [param size] metres tall, taking
## [param room] metres round it.
func _add_clutter(kind: int, model: String, at: Vector2, size: float, room: float) -> void:
	var spot: Spot = Spot.new()
	spot.kind = kind
	spot.model = model
	spot.size = size
	spot.yaw = _rng.randf() * TAU
	spot.lean = Vector2(_rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.08, 0.08))
	# Halfway between the ground at its middle and the lowest under its rim:
	# small and low, it would sink out of sight on a bank's lip otherwise.
	var middle: float = _ground(at.x, at.y)
	spot.position = Vector3(at.x, (middle + minf(middle, _low_under(at, size))) * 0.5, at.y)
	_spots.append(spot)
	_taken.append(Vector3(at.x, at.y, room))


## A prop (a scene: [IslandDressing] stands it on the ground with
## [GroundSnap]) at [param at], scaled by [param scale] and turned by
## [param yaw], taking [param room] metres round it.
func _add_prop(model: String, at: Vector2, scale: float, yaw: float, room: float) -> void:
	var spot: Spot = Spot.new()
	spot.kind = Kind.PROP
	spot.model = model
	spot.size = scale
	spot.yaw = yaw
	spot.position = Vector3(at.x, _low_under(at, room), at.y)
	_spots.append(spot)
	_taken.append(Vector3(at.x, at.y, room))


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
	# The lamp posts beside the stair path (#273).
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		if Vector2(lamp.x, lamp.z).distance_to(at) < LAMP_CLEAR:
			return false
	return shelf_distance(at.x, at.y) >= shelf_clear


## Whether there is room for something [param room] metres out from (x, z).
func _free(at: Vector2, room: float) -> bool:
	# Nothing grows on a crop plot, on a garden's wall or in the stream (#316).
	if _shape.plot_distance(at.x, at.y, true) < room + 0.6:
		return false
	if _shape.stream_at(at.x, at.y).x < HomeIslandShape.STREAM_BED * 1.6 + room + 0.5:
		return false
	for taken: Vector3 in _taken:
		if Vector2(taken.x, taken.y).distance_to(at) < room + taken.z:
			return false
	return true


## The lowest ground under a plant or rock [param size] metres tall at
## [param at]: at it and round its rim.
func _low_under(at: Vector2, size: float) -> float:
	var reach: float = clampf(size * 0.18, 0.15, 0.6)
	var ground: float = _h(at.x, at.y)
	for i: int in 4:
		var rim: Vector2 = at + Vector2.from_angle(PI * 0.5 * i) * reach
		ground = minf(ground, _h(rim.x, rim.y))
	return ground


func _add(kind: int, model: String, at: Vector2, size: float, room: float, lean: float) -> void:
	var spot: Spot = Spot.new()
	spot.kind = kind
	spot.model = model
	spot.size = size
	spot.yaw = _rng.randf() * TAU
	spot.lean = Vector2(_rng.randf_range(-lean, lean), _rng.randf_range(-lean, lean)) * 0.4
	# On the lowest ground under it, so no edge hangs.
	spot.position = Vector3(at.x, _low_under(at, size), at.y)
	_spots.append(spot)
	_taken.append(Vector3(at.x, at.y, room * 0.5))
