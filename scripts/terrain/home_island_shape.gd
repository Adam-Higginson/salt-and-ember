class_name HomeIslandShape
extends RefCounted
## The shape of the player's home island, as numbers: how high the ground is at
## any spot (x, z in metres), where the stone path runs and where the shingle
## coves are. [code]tools/terrain/build_home_island.gd[/code] samples it into the
## terrain's heightmap, so changing a number here and running the tool again
## re-sculpts the island. It's a plain class with no Terrain3D in it, so it
## can be tested and changed without the plugin.
##
## The island is a steep rocky core (a cone from the summit) with broad grassy
## shoulders laid over it: each is a gently domed, tilted oval of land whose
## edge drops away as a short cliff or bank. The highest surface wins (blended
## a little where two meet), so shoulders overlap irregularly instead of
## making rings, and the risers between them are where the rock shows. A
## coastal cap brings it down to the sea in a short cliff with a grassy apron
## above. Then, in this order, the beach and the shingle coves, flat shelves for
## the cottages, the winding path's cut, the footings of the pieces that never
## move (the summit under the mooring, the lamps' pads, the sea floor under the
## jetty) and the rocks at the waterline are laid on top. Every prop in
## [code]home_waters.tscn[/code] keeps its old position, so the shelves, the
## path and the footings are pinned to the heights those props stand at.

## The middle of the island, where the summit and the mooring are.
const CENTRE: Vector2 = Vector2(0.0, 70.0)
## The sea floor: deep enough that the sea surface hides the terrain's edge.
const SEA_FLOOR: float = -30.0
## The summit's height, which the mooring stands on.
const SUMMIT: float = 34.0
## Out to this radius the summit is a flat plateau: the mooring's stone ring
## is about 12 m across.
const PLATEAU_RADIUS: float = 7.0
## How steeply the rocky core falls away beyond the plateau (rise over run).
const CORE_SLOPE: float = 1.3
## Where the stone path starts to blend back into the hillside, in metres.
const PATH_HALF_WIDTH: float = 1.4
const PATH_FADE: float = 2.6
## The coast: whatever the shoulders do, the land comes down to the sea in a
## cliff by about this radius (wandering a little, and further out at the
## jetty's beach), so the island stays inside its wall.
const COAST_RADIUS: float = 39.0
const COAST_DROP: float = 2.8
## How tall the coastal cliff is (it wanders between the two), and how steeply
## the grass climbs from its top for how far (a broad grassy apron), before
## the land is free to rise as it likes: the cliff stays a short band, never a
## wall.
const COAST_CLIFF: Vector2 = Vector2(4.0, 7.5)
const COAST_GRASS: float = 0.45
const COAST_APRON: float = 7.0
## How far apart two surfaces' heights can be and still be blended where they
## meet, in metres: rounds the foot of every bank.
const BLEND: float = 1.6

## The grassy shoulders: centre (x, z), half sizes of the oval (along its own
## turned axes), yaw (radians), the height at its middle ("top") and at its
## edge ("rim"), and how steeply its edge falls away below the rim ("drop",
## rise over run: 2.5 is a cliff, 1 a steep bank). Higher ones first.
const SHOULDERS: Array[Dictionary] = [
	# The rounded crown round the summit.
	{"centre": Vector2(0.5, 70.5), "half": Vector2(10.5, 9.5), "yaw": 0.3, "top": 35.0, "rim": 32.0,
		"drop": 1.6},
	# Upper shoulders: the sixth cottage at the back, the fifth at the front.
	{"centre": Vector2(11.0, 79.0), "half": Vector2(13.0, 8.5), "yaw": -0.7, "top": 27.0,
		"rim": 25.0, "drop": 3.0},
	{"centre": Vector2(-8.0, 59.0), "half": Vector2(11.0, 7.5), "yaw": 0.45, "top": 23.5,
		"rim": 21.5, "drop": 2.8},
	{"centre": Vector2(-17.0, 76.0), "half": Vector2(8.0, 12.0), "yaw": 0.2, "top": 22.0,
		"rim": 19.0, "drop": 3.0},
	# The middle meadow across the front, where the path runs level at 12.3 m.
	{"centre": Vector2(-3.0, 48.0), "half": Vector2(16.0, 7.5), "yaw": 0.12, "top": 13.0,
		"rim": 11.0, "drop": 1.5},
	# The fourth cottage's shoulder on the jetty side.
	{"centre": Vector2(22.0, 66.0), "half": Vector2(8.0, 10.0), "yaw": 0.1, "top": 15.5,
		"rim": 13.5, "drop": 1.5},
	# The back and the far side.
	{"centre": Vector2(-7.0, 88.0), "half": Vector2(10.0, 7.0), "yaw": -0.3, "top": 22.0,
		"rim": 19.5, "drop": 1.5},
	{"centre": Vector2(8.0, 93.0), "half": Vector2(16.0, 8.5), "yaw": -0.15, "top": 15.0,
		"rim": 12.0, "drop": 3.0},
	{"centre": Vector2(-24.0, 57.0), "half": Vector2(9.0, 10.0), "yaw": 0.4, "top": 13.0,
		"rim": 10.0, "drop": 1.5},
	# The second cottage's lower shoulder, over the cove.
	{"centre": Vector2(14.0, 47.0), "half": Vector2(8.0, 5.5), "yaw": -0.25, "top": 9.0,
		"rim": 6.5, "drop": 1.6},
	# More land behind the jetty cottage, rising towards the fourth cottage.
	{"centre": Vector2(32.0, 57.0), "half": Vector2(7.5, 8.5), "yaw": 0.0, "top": 6.0,
		"rim": 4.5, "drop": 1.5},
	# The coastal aprons and grassy headlands, 3 to 7 m above the sea.
	{"centre": Vector2(-20.0, 43.0), "half": Vector2(9.0, 6.5), "yaw": 0.6, "top": 6.5,
		"rim": 4.0, "drop": 3.0},
	{"centre": Vector2(-5.0, 38.0), "half": Vector2(7.5, 5.0), "yaw": -0.2, "top": 5.5,
		"rim": 3.5, "drop": 3.0},
	{"centre": Vector2(-31.0, 63.0), "half": Vector2(6.0, 11.0), "yaw": 0.1, "top": 7.0,
		"rim": 4.5, "drop": 3.0},
	{"centre": Vector2(-26.0, 90.0), "half": Vector2(11.0, 9.0), "yaw": -0.6, "top": 7.5,
		"rim": 5.0, "drop": 3.0},
	{"centre": Vector2(3.0, 103.0), "half": Vector2(14.0, 6.5), "yaw": 0.0, "top": 6.5,
		"rim": 4.0, "drop": 3.0},
	{"centre": Vector2(27.0, 93.0), "half": Vector2(10.0, 9.0), "yaw": 0.7, "top": 7.0,
		"rim": 4.0, "drop": 3.0},
	{"centre": Vector2(37.0, 72.0), "half": Vector2(6.5, 11.0), "yaw": 0.0, "top": 6.0,
		"rim": 3.5, "drop": 3.0},
]

## Flat shelves for the buildings: x, z, ground height, half width, half depth,
## yaw (radians). The size is the building's footprint, a little over.
const SHELVES: Array[Dictionary] = [
	{"name": "JettyCottage", "pos": Vector3(29, 1.6, 45), "half": Vector2(4.6, 3.8), "yaw": 3.14159},
	{"name": "Cottage2", "pos": Vector3(14, 8.5438, 46), "half": Vector2(4.0, 3.4), "yaw": 2.6337},
	{"name": "Cottage3", "pos": Vector3(-14, 12.3109, 50), "half": Vector2(4.0, 3.4), "yaw": -2.54},
	{"name": "Cottage4", "pos": Vector3(22, 14.1092, 64), "half": Vector2(4.0, 3.4), "yaw": 1.8386},
	{"name": "Cottage5", "pos": Vector3(-6, 22.5689, 56), "half": Vector2(4.0, 3.4), "yaw": -2.7314},
	{"name": "Cottage6", "pos": Vector3(10, 26.557, 76), "half": Vector2(4.0, 3.4), "yaw": 1.0306},
]
## How far a shelf's edge takes to blend into the hillside: several metres, so
## each cottage stands on a gentle swell of ground, not a cut-out step.
const SHELF_FADE: float = 4.0
## How much flat ground each cottage gets round its footprint before that.
const SHELF_MARGIN: float = 1.5
## The lamp posts on land: each stands on a little flat pad at its height
## (x, height, z), so its foot doesn't hang over the path's slope.
const LAMPS: Array[Vector3] = [
	Vector3(21.5, 1.6, 38.5), Vector3(17.0, 4.8797, 44.0), Vector3(8.0, 12.3796, 47.0),
	Vector3(-3.0, 19.1985, 52.0),
]
const LAMP_PAD: float = 1.35
## The jetty (x, z of its middle): the sea floor under it comes up to meet
## its piles, which reach this far down.
const JETTY: Vector2 = Vector2(24.0, 31.5)
const JETTY_BED: float = -3.2

## The winding path, as polylines of (x, height, z) points: the lamp posts'
## positions and heights are on it, the cottages' doors are at its ends. The
## first is the main way up from the jetty to the mooring; the rest branch off.
static var paths: Array[PackedVector3Array] = [
	# From the jetty to the summit.
	PackedVector3Array([Vector3(25.5, 1.6, 37.0), Vector3(21.5, 1.6, 38.5), Vector3(19.0, 3.2, 41.5),
	Vector3(17.0, 4.88, 44.0), Vector3(14.5, 6.2, 41.5), Vector3(10.5, 8.8, 42.0),
	Vector3(8.0, 12.38, 47.0),
	Vector3(2.5, 16.0, 49.5), Vector3(-3.0, 19.2, 52.0), Vector3(-3.5, 22.57, 55.2),
	Vector3(0.0, 26.0, 58.0), Vector3(-3.5, 30.0, 61.5), Vector3(-4.0, 34.0, 65.0)]),
	# Along the hillside to the third cottage.
	PackedVector3Array([Vector3(8.0, 12.38, 47.0), Vector3(3.0, 12.31, 46.2), Vector3(-4.0, 12.31, 47.0),
	Vector3(-10.0, 12.31, 48.0), Vector3(-11.5, 12.31, 50.0)]),
	# From the second cottage up to the fourth.
	PackedVector3Array([Vector3(16.5, 8.55, 46.3), Vector3(18.0, 9.2, 50.0), Vector3(20.5, 11.2, 55.0),
	Vector3(21.5, 13.4, 60.0), Vector3(21.0, 14.11, 62.0)]),
	# From the fourth cottage to the sixth, and on to the summit.
	PackedVector3Array([Vector3(21.0, 14.11, 65.5), Vector3(19.5, 16.8, 68.0), Vector3(16.5, 20.5, 71.0),
	Vector3(14.5, 24.0, 70.8), Vector3(11.0, 26.56, 69.5), Vector3(8.5, 30.0, 70.5),
	Vector3(5.5, 34.0, 71.5)]),
]

## Sea stacks and boulders at the waterline: x, z, radius, height above the
## sea. The old greybox's four rocks come first, then the rock spurs that
## break up the shore.
const ROCKS: Array[Vector4] = [
	Vector4(-30, 40, 5.5, 4.5), Vector4(-38, 62, 5.5, 5.0), Vector4(36, 78, 5.5, 4.2),
	Vector4(6, 30, 4.5, 3.0),
	Vector4(-14, 30, 3.5, 3.6), Vector4(-36, 78, 4.0, 4.0), Vector4(40, 62, 3.2, 3.0),
]
## How many more boulders to scatter round the shore, and the seed that places them.
const SCATTER_COUNT: int = 26
const SCATTER_SEED: int = 7

## The shingle coves: centre, half sizes, and the height at their top (back)
## edge. The first is the cove beside the path's foot. Each slopes from under
## the sea up to that height, away from the island's middle.
const COVES: Array[Dictionary] = [
	{"centre": Vector2(12.0, 36.5), "half": Vector2(6.5, 4.5), "top": 1.3},
	{"centre": Vector2(-31.5, 46.5), "half": Vector2(4.5, 4.0), "top": 1.0},
	{"centre": Vector2(-19.5, 104.0), "half": Vector2(5.0, 4.0), "top": 1.0},
	{"centre": Vector2(38.0, 86.0), "half": Vector2(4.0, 4.5), "top": 1.0},
]
## The first cove, kept by name for the boulders to keep clear of.
const COVE_CENTRE: Vector2 = Vector2(12.0, 36.5)
const COVE_HALF: Vector2 = Vector2(6.5, 4.5)
## The beach by the jetty: centre, half sizes.
const BEACH_CENTRE: Vector2 = Vector2(28.0, 41.5)
const BEACH_HALF: Vector2 = Vector2(10.0, 8.5)
## Where the boat and the jetty are: no boulders within this of it.
const JETTY_LANE: Vector2 = Vector2(26.0, 32.0)
const JETTY_LANE_RADIUS: float = 16.0
## The island's wall (Island/Wall in home waters) keeps the boat this far
## from the middle, so land stays inside it.
const WALL_RADIUS: float = 44.0

var _warp_x: FastNoiseLite = FastNoiseLite.new()
var _warp_z: FastNoiseLite = FastNoiseLite.new()
var _swell: FastNoiseLite = FastNoiseLite.new()
var _ridges: FastNoiseLite = FastNoiseLite.new()
var _coast: FastNoiseLite = FastNoiseLite.new()
var _rocks: Array[Vector4] = []
## Each path segment as (x1, z1, x2, z2) and its heights (y1, y2).
var _segments: Array[Vector4] = []
var _segment_heights: Array[Vector2] = []


func _init() -> void:
	# Broad, slow noise only: it bends the shoulders' outlines, and swells
	# their grass gently. Fine detail goes on the cliffs alone.
	_warp_x.seed = 11
	_warp_x.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_x.fractal_octaves = 2
	_warp_x.frequency = 0.035
	_warp_z.seed = 12
	_warp_z.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_z.fractal_octaves = 2
	_warp_z.frequency = 0.035
	_swell.seed = 23
	_swell.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_swell.fractal_octaves = 2
	_swell.frequency = 0.06
	_ridges.seed = 5
	_ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridges.fractal_octaves = 3
	_ridges.frequency = 0.1
	_coast.seed = 3
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 0.9
	_rocks.assign(ROCKS)
	_scatter_rocks()
	for path: PackedVector3Array in paths:
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			_segments.append(Vector4(a.x, a.z, b.x, b.z))
			_segment_heights.append(Vector2(a.y, b.y))


## The ground's height at (x, z): above 0 is land, below is the sea floor.
func height_at(x: float, z: float) -> float:
	var h: float = _land(x, z).x
	h = _lay_beach_and_coves(x, z, h)
	h = _lay_shelves(x, z, h)
	h = _lay_path(x, z, h)
	# The fixed pieces last, so nothing laid before can cut under them.
	h = _lay_footings(x, z, h)
	h = maxf(h, _rock_height(x, z))
	return maxf(h, SEA_FLOOR)


## How far (x, z) is from the nearest bit of path, in metres, and the path's
## height there: x is the distance, y the height.
func path_at(x: float, z: float) -> Vector2:
	var best: float = INF
	var best_h: float = 0.0
	var p: Vector2 = Vector2(x, z)
	for i: int in _segments.size():
		var s: Vector4 = _segments[i]
		var a: Vector2 = Vector2(s.x, s.y)
		var ab: Vector2 = Vector2(s.z, s.w) - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best:
			best = d
			var heights: Vector2 = _segment_heights[i]
			best_h = lerpf(heights.x, heights.y, t)
	return Vector2(best, best_h)


## 1 inside a shingle cove or the beach, fading to 0 at their edges, for
## painting them shingle.
func shingle_at(x: float, z: float) -> float:
	var shingle: float = 0.0
	for cove: Dictionary in COVES:
		var centre: Vector2 = cove["centre"]
		var half: Vector2 = cove["half"]
		shingle = maxf(shingle, 1.0 - _ellipse(x, z, centre, half))
	# The beach is shingle only down by the water: grass grows up to the cottage.
	var beach: float = (1.0 - _ellipse(x, z, BEACH_CENTRE, BEACH_HALF)) * smoothstep(45.0, 40.0, z)
	return clampf(maxf(shingle, beach) * 2.2, 0.0, 1.0)


## The scattered boulders and the old rocks: x, z, radius, height.
func rocks() -> Array[Vector4]:
	return _rocks


## A shelf's yaw and half size in its own turned frame, for tests and for
## painting: how far (x, z) is outside the shelf's edge (0 or less is on it).
func outside_shelf(index: int, x: float, z: float) -> float:
	var shelf: Dictionary = SHELVES[index]
	var pos: Vector3 = shelf["pos"]
	var half: Vector2 = shelf["half"]
	var yaw: float = shelf["yaw"]
	var local: Vector2 = Vector2(x - pos.x, z - pos.z).rotated(yaw)
	var out: Vector2 = Vector2(absf(local.x) - half.x, absf(local.y) - half.y)
	return Vector2(maxf(out.x, 0.0), maxf(out.y, 0.0)).length()


## The land before the coves, shelves and path: x is the height, y how much
## of a cliff it is, 0 to 1 (1 on the rocky core and a shoulder's falling
## edge, 0 on a shoulder's grassy top), which says where the rough detail goes.
func _land(x: float, z: float) -> Vector2:
	var radius: float = Vector2(x, z).distance_to(CENTRE)
	# The rocky core: steep everywhere, so wherever it shows it's a cliff.
	var h: float = SUMMIT - maxf(radius - PLATEAU_RADIUS, 0.0) * CORE_SLOPE
	var cliff: float = 1.0
	# The outlines wander, so no shoulder is a clean oval.
	var warped: Vector2 = Vector2(x + _warp_x.get_noise_2d(x, z) * 4.0,
			z + _warp_z.get_noise_2d(x, z) * 4.0)
	for shoulder: Dictionary in SHOULDERS:
		var surface: Vector2 = _shoulder(shoulder, warped)
		if surface.x < h - BLEND:
			continue
		var raised: float = _smooth_max(h, surface.x)
		# Whichever is higher says how much of a cliff this is.
		var share: float = smoothstep(-BLEND, BLEND, surface.x - h)
		cliff = lerpf(cliff, surface.y, share)
		h = raised
	# The coastal cliff.
	var away: Vector2 = Vector2(x, z) - CENTRE
	var cliff_height: float = lerpf(COAST_CLIFF.x, COAST_CLIFF.y,
			_coast.get_noise_2d(away.angle() * 4.0, 7.0) * 0.5 + 0.5)
	var shore: float = _coast_radius(away.angle())
	var cliff_top: float = shore - cliff_height / COAST_DROP
	var coast: float = (shore - radius) * COAST_DROP
	if radius < cliff_top:
		coast = cliff_height + (cliff_top - radius) * COAST_GRASS \
				+ maxf(cliff_top - COAST_APRON - radius, 0.0) * 3.0
	if coast < h:
		cliff = lerpf(cliff, 1.0, smoothstep(0.0, BLEND, h - coast))
		h = coast
	# Broad swells on the grass, and rough, ridged rock on the cliffs only.
	h += _swell.get_noise_2d(x, z) * 0.45 * (1.0 - cliff)
	h += (_ridges.get_noise_2d(x, z) + 0.3) * 0.45 * cliff * clampf(h / 3.0, 0.0, 1.0)
	if h < 0.0:
		# Below the sea the ground keeps falling, a little less steeply.
		h *= 0.8
	return Vector2(h, cliff)


## One shoulder's height at [param at] (already warped), and how much of a
## cliff it is there.
func _shoulder(shoulder: Dictionary, at: Vector2) -> Vector2:
	var centre: Vector2 = shoulder["centre"]
	var half: Vector2 = shoulder["half"]
	var yaw: float = shoulder["yaw"]
	var top: float = shoulder["top"]
	var rim: float = shoulder["rim"]
	var drop: float = shoulder["drop"]
	var local: Vector2 = (at - centre).rotated(yaw)
	var d: float = Vector2(local.x / half.x, local.y / half.y).length()
	if d <= 1.0:
		# Domed: nearly level in the middle, rounding over towards the rim.
		return Vector2(lerpf(rim, top, 1.0 - pow(d, 1.7)), 0.0)
	# Beyond the rim it falls away as a cliff, measured in metres.
	var outside: float = (d - 1.0) * minf(half.x, half.y)
	var cliff: float = smoothstep(0.0, 1.2, outside)
	return Vector2(rim - outside * drop, cliff)


## The higher of [param a] and [param b], rounded where they are close, so
## the foot of a bank has a fillet rather than a sharp crease.
func _smooth_max(a: float, b: float) -> float:
	var k: float = maxf(BLEND - absf(a - b), 0.0) / BLEND
	return maxf(a, b) + k * k * BLEND * 0.25


func _lay_beach_and_coves(x: float, z: float, h: float) -> float:
	# The beach: flat above the tide, running down into the sea.
	var beach: float = 1.0 - smoothstep(0.55, 1.0, _ellipse(x, z, BEACH_CENTRE, BEACH_HALF))
	var beach_h: float = lerpf(-4.0, 1.6, smoothstep(30.0, 38.5, z))
	h = lerpf(h, beach_h, beach)
	# The coves: gently sloping banks of shingle between cliffs, rising
	# towards the island's middle.
	for cove: Dictionary in COVES:
		var centre: Vector2 = cove["centre"]
		var half: Vector2 = cove["half"]
		var top: float = cove["top"]
		# A wide blend, so the cove's back is a steep grassy bank, not a wall.
		var weight: float = 1.0 - smoothstep(0.3, 1.25, _ellipse(x, z, centre, half))
		if weight <= 0.0:
			continue
		var inward: Vector2 = (CENTRE - centre).normalized()
		var along: float = (Vector2(x, z) - centre).dot(inward) / maxf(half.x, half.y)
		var cove_h: float = lerpf(-2.5, top, smoothstep(-0.8, 0.8, along))
		h = lerpf(h, minf(h, cove_h), weight)
	return h


func _lay_shelves(x: float, z: float, h: float) -> float:
	# Where two shelves' blends overlap, the nearer one wins almost entirely
	# (weights to the fourth power), so neither lifts the other's cottage.
	var strongest: float = 0.0
	var total: float = 0.0
	var height: float = 0.0
	for i: int in SHELVES.size():
		var shelf: Dictionary = SHELVES[i]
		var pos: Vector3 = shelf["pos"]
		# The edge of the flat ground wanders by up to a metre, so a shelf's
		# bank isn't a straight line; the footprint itself stays flat.
		var out: float = outside_shelf(i, x, z) + _swell.get_noise_2d(x * 3.0, z * 3.0)
		var weight: float = 1.0 - smoothstep(SHELF_MARGIN, SHELF_MARGIN + SHELF_FADE, out)
		if weight <= 0.0:
			continue
		var share: float = pow(weight, 4.0)
		strongest = maxf(strongest, weight)
		total += share
		height += pos.y * share
	return lerpf(h, height / total, strongest) if strongest > 0.0 else h


## The summit's plateau under the mooring, the lamps' pads and the bed under
## the jetty: the pieces that never move, met by the ground.
func _lay_footings(x: float, z: float, h: float) -> float:
	var plateau: float = 1.0 - smoothstep(PLATEAU_RADIUS, PLATEAU_RADIUS + 1.5,
			Vector2(x, z).distance_to(CENTRE))
	h = lerpf(h, SUMMIT, plateau)
	for lamp: Vector3 in LAMPS:
		var pad: float = 1.0 - smoothstep(LAMP_PAD, LAMP_PAD + 0.95,
				Vector2(x - lamp.x, z - lamp.z).length())
		if pad > 0.0:
			h = lerpf(h, lamp.y, pad)
	var bed: float = (1.0 - smoothstep(2.5, 6.0, absf(x - JETTY.x))) \
			* (1.0 - smoothstep(7.0, 11.0, absf(z - JETTY.y)))
	if bed > 0.0 and h < JETTY_BED:
		h = lerpf(h, JETTY_BED, bed)
	return h


func _lay_path(x: float, z: float, h: float) -> float:
	var near: Vector2 = path_at(x, z)
	var weight: float = 1.0 - smoothstep(PATH_HALF_WIDTH, PATH_HALF_WIDTH + PATH_FADE, near.x)
	return lerpf(h, near.y, weight) if weight > 0.0 else h


func _rock_height(x: float, z: float) -> float:
	var best: float = SEA_FLOOR
	for rock: Vector4 in _rocks:
		var d: float = Vector2(x - rock.x, z - rock.y).length() / rock.z
		if d >= 1.0:
			continue
		# A rounded stack with a rough, ridged top.
		var bump: float = pow(1.0 - d * d, 0.6) * rock.w
		bump += _ridges.get_noise_2d(x * 2.0, z * 2.0) * 0.25 * rock.w * (1.0 - d)
		best = maxf(best, bump - 1.2)
	return best


func _scatter_rocks() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SCATTER_SEED
	var placed: int = 0
	var tries: int = 0
	while placed < SCATTER_COUNT and tries < 4000:
		tries += 1
		var angle: float = rng.randf_range(-PI, PI)
		var direction: Vector2 = Vector2(cos(angle), sin(angle))
		var radius: float = _shore_radius(direction) + rng.randf_range(-1.0, 5.0)
		var at: Vector2 = CENTRE + direction * radius
		var size: float = rng.randf_range(1.4, 3.6)
		if at.distance_to(JETTY_LANE) < JETTY_LANE_RADIUS:
			continue
		if _ellipse(at.x, at.y, COVE_CENTRE, COVE_HALF * 1.5) < 1.0:
			continue
		if radius + size > WALL_RADIUS + 3.0:
			continue
		_rocks.append(Vector4(at.x, at.y, size, size * rng.randf_range(0.7, 1.3) + 0.8))
		placed += 1


## Where the coastal cliff meets the sea, heading [param angle] (radians, from
## the middle): wandering by a couple of metres, and further out by the
## jetty's beach.
func _coast_radius(angle: float) -> float:
	var wander: float = _coast.get_noise_2d(cos(angle) * 3.0, sin(angle) * 3.0) * 2.5
	var to_beach: float = angle_difference(angle, -0.75)
	return COAST_RADIUS + wander + 4.0 * exp(-to_beach * to_beach / (2.0 * 0.3 * 0.3))


## How far from the middle the land meets the sea, heading [param direction].
func _shore_radius(direction: Vector2) -> float:
	var radius: float = 10.0
	while radius < WALL_RADIUS and _land(CENTRE.x + direction.x * radius,
			CENTRE.y + direction.y * radius).x > 0.0:
		radius += 1.0
	return radius


## Distance from [param centre] in units of [param half], so 1 is the edge of
## the ellipse.
func _ellipse(x: float, z: float, centre: Vector2, half: Vector2) -> float:
	return Vector2((x - centre.x) / half.x, (z - centre.y) / half.y).length()
