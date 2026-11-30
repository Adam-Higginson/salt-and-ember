class_name HomeIslandPaint
extends RefCounted
## Which texture goes where on the home island, and the colour tint laid over
## it: grass by default, rock on steep faces (and poking through the grass
## here and there), wet rock low on the coast, shingle in the coves, the path's
## flagstones, and a warm olive tint that varies over the island.
## [code]tools/terrain/build_home_island.gd[/code] asks it about every spot of
## the heightmap; the tests ask it how much of the island is grass.

## The texture list, in the order the terrain numbers them.
const GRASS: int = 0
const ROCK: int = 1
const WET_ROCK: int = 2
const SHINGLE: int = 3
const FLAGSTONE: int = 4
## The paths' worn earth, and soil on the steep banks beside them (#306).
const EARTH: int = 5
## The stream's bed (#316): the shingle's picture again, but with no relief
## (see the build tool's LAYERS). The terrain pushes each texture's bumps out
## near the camera, and on the bed's steep stretches the rock's and the
## shingle's stood half a metre proud of the ground the water was laid on.
const STREAM_BED: int = 6

## Slopes (rise over run) between which grass gives way to rock, before the
## noise moves them: rock starts to show at about 42 degrees and has taken
## over by about 52, so grass grows where you could stand and a little past
## it, on the terraces and the ledges, and every steep face is rock (#260,
## pass 4; a little more grass in #281, so the terraces read green).
const ROCK_FROM: float = 0.9
const ROCK_TO: float = 1.3
## Grassy ledges across the steeper faces (#281), so from the sea the island
## reads as green bands over grey rock, like the painting: a band of grass
## every [constant LEDGE_EVERY] metres of height (wandering up and down with
## broad noise), [constant LEDGE_SHARE] of each band grass, on faces up to
## [constant LEDGE_STEEPEST] (rise over run, about 69 degrees).
const LEDGE_EVERY: float = 6.5
const LEDGE_SHARE: float = 0.4
const LEDGE_STEEPEST: float = 2.6
## How far from the path's middle (none within, full from, metres) the ledges
## start: you only see them from the sea.
const LEDGE_PATH_CLEAR: Vector2 = Vector2(12.0, 22.0)
## How far broad, slow noise moves those slopes either way (about 6 degrees),
## so grass spills over some ledges and down some cracks, and the edge
## between them wanders in big shapes, not fine ones.
const ROCK_WANDER: float = 0.14
## A finer noise (a metre or two across) that roughens every edge between
## rock and grass a little, so none is a straight line.
const EDGE_WANDER: float = 0.08
## How much grass spills over the lip of a terrace onto the rock below it
## (0 is none, 1 grass wherever the lip reaches).
const SPILL: float = 1.0
## On its way from grass to rock (about 30 to 44 degrees) the ground is worn
## to dry earth.
const EARTH_FROM: float = 0.58
const EARTH_TO: float = 0.95
## The coast is a rocky base all the way round (but for the coves, the beach
## and the jetty cottage's garden): rock from the sea up to this far above the
## coastal cliff's top, wandering by [constant COAST_WANDER] either way, so
## grass sits on top of it rather than running down to the water.
const COAST_ABOVE: float = 0.3
const COAST_WANDER: float = 1.0

## Half the width of the path's worn earth, in metres (#306): the ground is
## laid level a little narrower ([constant HomeIslandShape.PATH_HALF_WIDTH]),
## and grass worn ochre lines it.
const PATH_STONES: float = 0.95
## Near the paths, where you see the ground from a metre away (#306), turf
## only grows where you could stand: within [constant NEAR_PATH] metres
## (fading out by the second) the slope is read this much steeper (rise over
## run) for rock, so rock starts at about 31 degrees and has taken over by
## about 45, and soil shows in pockets from about [constant SOIL_FROM] (24
## degrees) on the way. Further off the island keeps its green bands for the
## view from the sea.
const NEAR_PATH: Vector2 = Vector2(9.0, 15.0)
const NEAR_PATH_STEEPEN: float = 0.3
## A bank of the stream steeper than this (rise over run) is painted rock.
const STREAM_BANK_ROCK: float = 0.6
## The stream's own texture reaches this far past its bed's edge, metres:
## short of it, so every pebble lies under the water, which is wider.
const STREAM_BED_PAST: float = -0.2
## Damp earth lines the stream out to this far past its bed's edge, metres.
const STREAM_DAMP: float = 0.9
const SOIL_FROM: float = 0.45
const SOIL_TO: float = 0.75

## The grass's tint is kept under white, so warmer and lighter patches have
## room to go up (the colour map can't go past 1).
const GRASS_TINT: Color = Color(0.86, 0.98, 0.72)
## Golden olive, high on the island.
const HIGH_TINT: Color = Color(0.96, 1.0, 0.7)
## Warmer and lighter, round the cottages.
const HOME_TINT: Color = Color(0.96, 1.0, 0.78)
## Dry and yellow, on the low headlands facing the sea.
const DRY_TINT: Color = Color(1.0, 0.96, 0.66)
## Cooler and deeper green, in patches.
const COOL_TINT: Color = Color(0.72, 0.92, 0.66)
## Ochre, worn along the path's edges.
const OCHRE_TINT: Color = Color(1.0, 0.84, 0.6)
## The path's worn earth (#306) keeps the texture's own warm colour (#AB7759
## on screen), so from the sea the path reads as a ribbon zig-zagging up (#273).
const PATH_TINT: Color = Color(1.0, 0.97, 0.92)
## Dry earth, where grass is giving way to rock on a steepening slope.
const EARTH_TINT: Color = Color(1.0, 0.86, 0.72)
## Heather, here and there on the higher grass.
const HEATHER_TINT: Color = Color(0.78, 0.6, 0.86)
## Moss on rock that faces up.
const MOSS_TINT: Color = Color(0.74, 0.82, 0.52)


## What one spot of the island is painted with: a base texture, an overlay
## texture blended over it, and a tint (alpha is roughness, 0.5 unchanged).
class Spot:
	var base: int = 0
	var overlay: int = 0
	var blend: float = 0.0
	var tint: Color = Color(1, 1, 1, 0.5)


	## How much of this spot shows [param texture], 0 to 1.
	func share(texture: int) -> float:
		var amount: float = 0.0
		if base == texture:
			amount += 1.0 - blend
		if overlay == texture:
			amount += blend
		return amount


var _shape: HomeIslandShape = null
var _threshold: FastNoiseLite = FastNoiseLite.new()
var _outcrops: FastNoiseLite = FastNoiseLite.new()
var _patches: FastNoiseLite = FastNoiseLite.new()
var _cool: FastNoiseLite = FastNoiseLite.new()
var _heather: FastNoiseLite = FastNoiseLite.new()
var _wet_edge: FastNoiseLite = FastNoiseLite.new()
var _edge: FastNoiseLite = FastNoiseLite.new()


func _init(shape: HomeIslandShape) -> void:
	_shape = shape
	_threshold.seed = 44
	_threshold.frequency = 0.05
	_outcrops.seed = 45
	_outcrops.frequency = 0.07
	_patches.seed = 42
	_patches.frequency = 0.05
	_cool.seed = 46
	_cool.frequency = 0.035
	_heather.seed = 41
	_heather.frequency = 0.09
	_wet_edge.seed = 43
	_wet_edge.frequency = 0.25
	_edge.seed = 47
	_edge.fractal_octaves = 2
	_edge.frequency = 0.45


## What (x, z) is painted with, given its height [param h] and [param slope]
## (rise over run). [param lip] (0 to 1) says how close it is below the edge
## of gentler ground (see [code]build_home_island.gd[/code]): there grass
## spills a metre or two down over the rock, in ragged tongues, so every
## terrace's grass reads as a cap over its cliff (#270).
func spot_at(x: float, z: float, h: float, slope: float, lip: float = 0.0) -> Spot:
	var spot: Spot = Spot.new()
	if h <= -1.0:
		# Under the sea: nobody sees it, so it's plain wet rock.
		spot.base = WET_ROCK
		spot.overlay = WET_ROCK
		return spot
	var path: Vector2 = _shape.path_at(x, z)
	var path_weight: float = 1.0 - smoothstep(PATH_STONES - 0.3, PATH_STONES + 0.3, path.x)
	var home: float = _home(x, z)
	var near: float = 1.0 - smoothstep(NEAR_PATH.x, NEAR_PATH.y, path.x)
	# Round a cottage the ground stays grass, but not a steep bank a path cuts
	# beside it.
	var steep: float = maxf(rock_at(x, z, slope + NEAR_PATH_STEEPEN * near),
			coast_rock(x, z, h)) * (1.0 - home * (1.0 - near * smoothstep(0.7, 1.0, slope)))
	if lip > 0.0:
		var tongues: float = smoothstep(-0.35, 0.25, _edge.get_noise_2d(x * 0.6, z * 0.6))
		steep *= 1.0 - lip * tongues * SPILL
	steep *= 1.0 - ledge_at(x, z, h, slope) * (1.0 - coast_rock(x, z, h))

	# Rock where it's steep, grass where it isn't.
	spot.base = ROCK if steep > 0.5 else GRASS
	spot.overlay = GRASS if spot.base == ROCK else ROCK
	spot.blend = 1.0 - steep if spot.base == ROCK else steep
	# Wet, dark rock and weed at the waterline.
	var wet: float = smoothstep(1.7, 0.4, h + _wet_edge.get_noise_2d(x, z) * 0.7)
	if wet > 0.02:
		spot.overlay = WET_ROCK
		spot.blend = wet
	# Soil breaking through the turf on the steeper banks beside the paths,
	# in pockets, on the way from grass to rock.
	var soil: float = smoothstep(SOIL_FROM, SOIL_TO, slope) * near \
			* smoothstep(-0.25, 0.25, _edge.get_noise_2d(x * 1.3 + 17.0, z * 1.3))
	if spot.base == GRASS and soil > spot.blend and soil > 0.05:
		spot.overlay = EARTH
		spot.blend = soil
	# Shingle in the coves and on the beach (but not on a cliff).
	var shingle: float = _shape.shingle_at(x, z) * (1.0 - steep)
	if shingle > 0.02:
		spot.overlay = SHINGLE
		spot.blend = shingle
	# Worn earth round the mooring's plinth, where everyone walks (#306).
	var ring: float = Vector2(x, z).distance_to(HomeIslandShape.CENTRE)
	var worn_ring: float = smoothstep(HomeIslandShape.PLATEAU_RADIUS + 1.6,
			HomeIslandShape.PLATEAU_RADIUS - 0.4, ring + _edge.get_noise_2d(x * 1.5, z * 1.5) * 1.2)
	if worn_ring > 0.02 and h > HomeIslandShape.SUMMIT - 1.0:
		spot.overlay = EARTH
		spot.blend = worn_ring
	# Tilled earth on the crop plots, and wet stones in the stream's bed
	# with shingle along its edges (#316).
	var plot: float = 1.0 - smoothstep(0.0, 0.5, _shape.plot_distance(x, z, true))
	if plot > 0.02:
		spot.base = GRASS
		spot.overlay = EARTH
		spot.blend = plot
	var stream_spot: Vector2 = _shape.stream_at(x, z)
	var stream: float = stream_spot.x
	if stream < HomeIslandShape.STREAM_FAR and h > 0.3:
		var bed_half: float = HomeIslandShape.STREAM_BED * HomeIslandShape.stream_width(
				stream_spot.y * HomeIslandShape.stream_length())
		if stream < bed_half + HomeIslandShape.STREAM_BANK:
			if stream < bed_half + STREAM_BED_PAST:
				# The bed, short of its edge: pebbles with no relief, all of
				# them under the water, whatever the slope would have painted.
				spot.base = STREAM_BED
				spot.overlay = STREAM_BED
				spot.blend = 0.0
			elif slope > STREAM_BANK_ROCK:
				# A steep bank cut by the stream is bare rock, not pebbles
				# smeared down a wall.
				spot.base = ROCK
				spot.overlay = ROCK
				spot.blend = 0.0
			elif stream < bed_half + STREAM_DAMP:
				# The water's edge and a little past it: damp earth. No
				# pebbles show beside the water, and earth has almost no
				# relief to stand up through its shallow edge.
				spot.overlay = EARTH
				spot.blend = 1.0 - smoothstep(bed_half + STREAM_DAMP * 0.55, bed_half + STREAM_DAMP,
						stream + _edge.get_noise_2d(x * 1.7, z * 1.7) * 0.25)
	# The path's worn earth (#306), on top of everything.
	if path_weight > 0.02:
		spot.overlay = EARTH
		spot.blend = path_weight
	spot.tint = _tint(x, z, h, slope, spot, steep, path.x, home)
	return spot


## How much of the land seen from out at sea, looking along
## [param looking] (x, z), each texture covers: one share per texture, adding
## up to 1. Each spot counts by how squarely it faces the viewer (a cliff
## facing the sea counts for more than a ledge), sampled every
## [param step] metres; it ignores what hides behind what.
func seen_shares(looking: Vector2, step: float = 1.0) -> PackedFloat32Array:
	var shares: PackedFloat32Array = PackedFloat32Array()
	shares.resize(7)
	var towards: Vector2 = -looking.normalized()
	var total: float = 0.0
	var reach: float = HomeIslandShape.WALL_RADIUS
	var x: float = HomeIslandShape.CENTRE.x - reach
	while x <= HomeIslandShape.CENTRE.x + reach:
		var z: float = HomeIslandShape.CENTRE.y - reach
		while z <= HomeIslandShape.CENTRE.y + reach:
			var h: float = _shape.height_at(x, z)
			# The half of the island facing the viewer, above the water.
			if h > 0.0 and Vector2(x, z).distance_to(HomeIslandShape.CENTRE) > 0.0 \
					and (Vector2(x, z) - HomeIslandShape.CENTRE).dot(towards) > 0.0:
				var gx: float = (_shape.height_at(x + 0.5, z) - _shape.height_at(x - 0.5, z))
				var gz: float = (_shape.height_at(x, z + 0.5) - _shape.height_at(x, z - 0.5))
				var gradient: Vector2 = Vector2(gx, gz)
				# Seen from a little above: faces count by their slope towards
				# the viewer, flat ground a little.
				var weight: float = maxf(-gradient.dot(towards), 0.0) + 0.25
				var spot: Spot = spot_at(x, z, h, gradient.length())
				for texture: int in shares.size():
					shares[texture] += spot.share(texture) * weight
				total += weight
			z += step
		x += step
	for texture: int in shares.size():
		shares[texture] /= maxf(total, 0.0001)
	return shares


## How much (x, z) is rock rather than grass, 0 to 1, from its [param slope]:
## the slope where rock starts wanders with broad noise, and outcrops poke
## through the grass on middling slopes.
func rock_at(x: float, z: float, slope: float) -> float:
	var shift: float = _threshold.get_noise_2d(x, z) * ROCK_WANDER \
			+ _edge.get_noise_2d(x, z) * EDGE_WANDER
	var steep: float = smoothstep(ROCK_FROM + shift, ROCK_TO + shift, slope)
	# Outcrops are rare on the gentler ground: grass caps the terraces (#270).
	var outcrop: float = smoothstep(0.52, 0.7, _outcrops.get_noise_2d(x, z)) \
			* smoothstep(0.45, 0.8, slope)
	return maxf(steep, outcrop)


## How much (x, z), at height [param h], is on one of the grassy ledges that
## band the steeper faces, 0 to 1 (see [constant LEDGE_EVERY]). Each band's
## lower edge is crisp and its upper one ragged, so it reads as grass on a
## ledge with rock rising behind it.
func ledge_at(x: float, z: float, h: float, slope: float) -> float:
	if h < 3.0:
		return 0.0
	var wobble: float = _threshold.get_noise_2d(x * 0.7 + 31.0, z * 0.7) * 2.6 \
			+ _edge.get_noise_2d(x * 0.8, z * 0.8) * 0.5
	var phase: float = fposmod((h + wobble) / LEDGE_EVERY, 1.0)
	var band: float = smoothstep(0.0, 0.04, phase) \
			* smoothstep(LEDGE_SHARE + 0.08, LEDGE_SHARE - 0.04, phase)
	# Only on the faces seen from the sea, not those you walk past: by the
	# path a painted ledge up a steep wall would read as carpet, not grass.
	var away: float = smoothstep(LEDGE_PATH_CLEAR.x, LEDGE_PATH_CLEAR.y, _shape.path_at(x, z).x) \
			* smoothstep(LEDGE_PATH_CLEAR.x, LEDGE_PATH_CLEAR.y, _home_distance(x, z) + 4.0)
	return band * smoothstep(LEDGE_STEEPEST, LEDGE_STEEPEST - 0.5, slope) * smoothstep(3.0, 6.0, h) * away


## How much (x, z) is part of the rocky coastal base, 0 to 1: from the sea
## up to a little over the coastal cliff's top (wandering), but not in the
## coves or on the beach.
func coast_rock(x: float, z: float, h: float) -> float:
	var coast: Vector2 = _shape.coast_at(x, z)
	# Only the cliff band itself and a few metres inland of it.
	if coast.y > coast.x / HomeIslandShape.COAST_DROP + 4.0:
		return 0.0
	var top: float = coast.x + COAST_ABOVE + _threshold.get_noise_2d(x * 1.5, z * 1.5) * COAST_WANDER
	var rock: float = smoothstep(top + 0.3, top - 0.3, h)
	return rock * (1.0 - clampf(_shape.shingle_at(x, z) * 1.5, 0.0, 1.0))


## 1 on and round a cottage's shelf, fading out over a few metres along a
## ragged edge (not the shelf's straight one).
func _home(x: float, z: float) -> float:
	var ragged: float = _home_distance(x, z) + _edge.get_noise_2d(x * 0.7, z * 0.7) * 1.5
	return 1.0 - smoothstep(0.5, 3.5, ragged)


func _tint(x: float, z: float, h: float, slope: float, spot: Spot, steep: float,
		path_distance: float, home: float) -> Color:
	if spot.overlay == EARTH and spot.blend > 0.5:
		return Color(PATH_TINT, 0.5)
	if spot.base == GRASS:
		# Broad warm and cool patches, golden higher up.
		# Broad, calm patches only: from the sea they read as a few big areas
		# of tone, not mottling.
		var tint: Color = GRASS_TINT.lerp(HIGH_TINT, smoothstep(10.0, 30.0, h) * 0.8)
		tint = tint.lerp(HIGH_TINT, smoothstep(0.1, 0.6, _patches.get_noise_2d(x, z)) * 0.3)
		tint = tint.lerp(COOL_TINT, smoothstep(0.15, 0.55, _cool.get_noise_2d(x, z)) * 0.4)
		# Dry on the low headlands, out towards the sea.
		var out: float = smoothstep(26.0 * HomeIslandShape.GROWN, 34.0 * HomeIslandShape.GROWN,
				Vector2(x, z).distance_to(HomeIslandShape.CENTRE))
		tint = tint.lerp(DRY_TINT, out * smoothstep(1.5, 4.0, h) * 0.75)
		# Warm round the cottages, ochre where feet wear the path's edges.
		var near_home: float = 1.0 - smoothstep(0.0, 8.0, _home_distance(x, z))
		tint = tint.lerp(HOME_TINT, maxf(near_home, home) * 0.8)
		var worn: float = 1.0 - smoothstep(PATH_STONES, PATH_STONES + 1.8, path_distance)
		tint = tint.lerp(OCHRE_TINT, worn * 0.75)
		var heath: float = smoothstep(0.35, 0.55, _heather.get_noise_2d(x, z)) \
				* smoothstep(5.0, 8.0, h) * (1.0 - steep) * (1.0 - worn)
		tint = tint.lerp(HEATHER_TINT, heath * 0.35)
		# Worn to dry earth where the slope steepens towards rock, but only a
		# little: from the sea the grass should read green right up to the lip.
		tint = tint.lerp(EARTH_TINT, smoothstep(EARTH_FROM, EARTH_TO, slope) * 0.5)
		tint.a = 0.5
		return tint
	if spot.base == ROCK or spot.base == WET_ROCK:
		# Moss on the rock that faces up, patchy.
		var up: float = 1.0 / sqrt(1.0 + slope * slope)
		var moss: float = smoothstep(0.1, 0.5, _heather.get_noise_2d(x * 1.7 + 50.0, z * 1.7)) \
				* smoothstep(0.6, 0.85, up) * smoothstep(-1.0, 3.0, h)
		return Color(1, 1, 1, 0.5).lerp(Color(MOSS_TINT, 0.5), moss * 0.5)
	return Color(1, 1, 1, 0.5)


## How far (x, z) is from the nearest cottage's shelf, in metres.
func _home_distance(x: float, z: float) -> float:
	var near: float = INF
	for i: int in HomeIslandShape.SHELVES.size():
		near = minf(near, _shape.outside_shelf(i, x, z))
	return near
