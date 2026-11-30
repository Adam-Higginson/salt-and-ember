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
## [code]home_waters.tscn[/code] stands where this says, so the shelves, the
## path and the footings are pinned to the heights those props stand at
## (#270 grew the island and moved them out with it).

## The middle of the island, where the summit and the mooring are.
const CENTRE: Vector2 = Vector2(0.0, 70.0)
## The sea floor: deep enough that the sea surface hides the terrain's edge.
const SEA_FLOOR: float = -30.0
## The summit's height, which the mooring stands on.
const SUMMIT: float = 40.0
## Out to this radius the summit is a flat plateau: the mooring's stone ring
## is about 12 m across.
const PLATEAU_RADIUS: float = 7.0
## How steeply the rocky core falls away beyond the plateau (rise over run).
const CORE_SLOPE: float = 1.4
## The path's walkway (#306): this far either side of its line the ground
## is laid at the path's height, so about 1.7 m to walk on.
const PATH_HALF_WIDTH: float = 0.85
## How far from its line the path still shapes the ground: its banks and
## shoulders, fading out by here (in metres).
const PATH_REACH: float = 9.0
## The steepest a bank cut for the path rises on grassy ground (rise over
## run, between these two: 29 to 36 degrees, wandering with noise). Where the
## hillside itself is steeper the bank keeps the hillside's own slope (rock
## stays rock), up to [constant PATH_ROCK_STEEPEST].
const PATH_BANK: Vector2 = Vector2(0.55, 0.73)
const PATH_ROCK_STEEPEST: float = 2.7
## Below the path its edge rounds over as a shoulder (rise over run, about
## 23 degrees) for this many metres, then the ground falls as it likes.
const PATH_SHOULDER: float = 0.42
const PATH_SHOULDER_WIDTH: float = 1.2
## How softly the banks' top and foot are rounded, in metres.
const PATH_ROUND: float = 0.35
## The cells, in metres, that the path's pieces are sorted into for finding
## the nearest quickly.
const PATH_CELL: float = 3.0
## How far along a path two of its pieces must be to count as different
## stretches (as where a zig-zag doubles back), in metres.
const PATH_STRETCH: float = 4.0
## How much bigger the island is across than it first was (#270, pass 4: 130 m
## or so at the waterline, was 80): the shoulders' outlines wander, and the
## grass swells, over distances this much longer, so the land keeps its broad
## shapes rather than gaining fussy ones.
const GROWN: float = 65.0 / 39.0
## The coast: whatever the shoulders do, the land comes down to the sea in a
## cliff by about this radius (wandering a few metres, and further out at the
## jetty's beach), so the island stays inside its wall.
const COAST_RADIUS: float = 65.0
const COAST_DROP: float = 2.8
## How tall the coastal cliff is (it wanders between the two): the rocky base
## the island stands on, all the way round. Then how steeply the grass climbs
## from its top, and for how far (a broad grassy apron), before the land is
## free to rise as it likes.
const COAST_CLIFF: Vector2 = Vector2(6.0, 10.0)
const COAST_GRASS: float = 0.25
const COAST_APRON: float = 11.0
## How far apart two surfaces' heights can be and still be blended where they
## meet, in metres: rounds the foot of every bank.
const BLEND: float = 1.0
## How flat a shoulder's top stays before it rounds over at the rim: the
## higher, the broader its level middle.
const DOME: float = 2.4
## How much of the rise from a shoulder's rim to its top it keeps (unless it
## says otherwise, "dome"): a terrace is a broad, nearly flat shelf tilted
## towards the sea, not a dome whose sides steepen into the cliff below.
const DOME_KEEP: float = 0.35

## Round a shoulder's edge outside its cliff, it rolls down as a grassy bank
## this steep (rise over run: about 29 degrees) for this many metres of drop,
## then falls away as a cliff below that: grass spilling over a rock edge.
const ROLL_DROP: float = 0.55
const ROLL_DEPTH: float = 2.5
## Every shoulder's top tilts down towards the sea (away from the summit) by
## this much (rise over run: about 12 degrees), so from the water you see its
## grass, not just its edge.
const TILT: float = 0.22

## The cliffs are jointed into blocks (#270, pass 4): Voronoi cells this
## many metres across the face and down it (so a block is a tall column), each
## set back into the face by up to [constant FRACTURE_SHIFT] metres of height
## (never out of it, so no block pokes up past the grass above as a spire)
## and tilted by up to [constant FRACTURE_TILT] (rise over run), with a
## crevice [constant FRACTURE_CREVICE] deep along every joint. A smooth
## heightmap face reads as one melted skin; blocks catch the light as
## separate planes.
const FRACTURE_CELL: Vector2 = Vector2(4.5, 10.0)
const FRACTURE_SHIFT: float = 2.4
const FRACTURE_TILT: float = 0.45
const FRACTURE_CREVICE: float = 0.6
## The blocks fade out between these distances (metres) from a path or a
## fixed piece's footing.
const FRACTURE_CLEAR: Vector2 = Vector2(5.0, 11.0)

## The grassy shoulders: centre (x, z), half sizes of the oval (along its own
## turned axes), yaw (radians), the height at its middle ("top") and at its
## edge ("rim"), and how steeply its edge falls away as a cliff ("drop", rise
## over run: 2.5 is a cliff). The cliff faces the way "face" points (x, z),
## round "spread" radians either side of it (with no "face", it is cliff all
## round); round the rest of the edge the shoulder rolls down as a grassy bank
## first ([constant ROLL_DROP], [constant ROLL_DEPTH]). Higher ones first.
const SHOULDERS: Array[Dictionary] = [
	# The rounded crown round the summit.
	{"centre": Vector2(0.8, 70.8), "half": Vector2(14.5, 13.5), "yaw": 0.3, "top": 41.2, "rim": 38.6,
		"dome": 1.0, "roll": 3.5, "drop": 3.4, "face": Vector2(-1.0, -0.15), "spread": 0.7},
	# Upper shoulders: the sixth cottage at the back, the fifth at the front.
	{"centre": Vector2(18.3, 85.0), "half": Vector2(26.0, 17.0), "yaw": -0.7, "top": 31.7,
		"rim": 29.3, "drop": 3.8, "face": Vector2(0.2, -1.0), "spread": 0.8},
	{"centre": Vector2(-13.3, 51.7), "half": Vector2(22.0, 15.0), "yaw": 0.45, "top": 27.6,
		"rim": 25.2, "drop": 3.6, "face": Vector2(-0.6, -0.8), "spread": 0.7},
	{"centre": Vector2(-28.3, 80.0), "half": Vector2(16.0, 24.0), "yaw": 0.2, "top": 25.8,
		"rim": 22.2, "drop": 3.8, "face": Vector2(-1.0, -0.2), "spread": 1.2},
	# The hero shoulder on the upper left seen from the sea, where the landmark
	# tree stands against the sky, falling to the fourth cottage's terrace in a
	# big cliff.
	{"centre": Vector2(35.0, 80.0), "half": Vector2(12.0, 8.5), "yaw": 0.35, "top": 29.5,
		"rim": 27.8, "drop": 3.8, "face": Vector2(0.75, -0.65), "spread": 1.0},
	# The middle meadow across the front, where the path runs level at 14.3 m.
	{"centre": Vector2(-5.0, 33.3), "half": Vector2(32.0, 15.0), "yaw": 0.12, "top": 15.1,
		"rim": 12.7, "drop": 3.5, "face": Vector2(-0.8, -0.6), "spread": 0.5},
	# The fourth cottage's shoulder on the jetty side.
	{"centre": Vector2(36.7, 63.3), "half": Vector2(16.0, 20.0), "yaw": 0.1, "top": 18.1,
		"rim": 15.7, "drop": 3.5, "face": Vector2(0.5, -0.85), "spread": 0.8},
	# The back and the far side.
	{"centre": Vector2(-11.7, 100.0), "half": Vector2(20.0, 14.0), "yaw": -0.3, "top": 25.8,
		"rim": 22.8, "drop": 3.5, "face": Vector2(0.0, 1.0), "spread": 1.0},
	{"centre": Vector2(13.3, 108.3), "half": Vector2(32.0, 17.0), "yaw": -0.15, "top": 17.5,
		"rim": 13.9, "drop": 3.8, "face": Vector2(0.0, 1.0), "spread": 1.2},
	{"centre": Vector2(-40.0, 48.3), "half": Vector2(18.0, 20.0), "yaw": 0.4, "top": 15.1,
		"rim": 11.6, "drop": 3.5, "face": Vector2(-0.7, -0.7), "spread": 1.0},
	# The second cottage's lower shoulder, over the cove.
	{"centre": Vector2(23.3, 31.7), "half": Vector2(16.0, 11.0), "yaw": -0.25, "top": 10.4,
		"rim": 7.4, "drop": 3.4, "face": Vector2(0.0, -1.0), "spread": 0.5},
	# More land behind the jetty cottage, rising towards the fourth cottage.
	{"centre": Vector2(53.3, 48.3), "half": Vector2(15.0, 17.0), "yaw": 0.0, "top": 6.8,
		"rim": 5.0, "drop": 3.5, "face": Vector2(1.0, 0.0), "spread": 0.6},
	# The coastal aprons and grassy headlands, 4 to 9 m above the sea.
	{"centre": Vector2(-33.3, 25.0), "half": Vector2(18.0, 13.0), "yaw": 0.6, "top": 7.4,
		"rim": 4.4, "drop": 3.0},
	{"centre": Vector2(-8.3, 16.7), "half": Vector2(15.0, 10.0), "yaw": -0.2, "top": 6.2,
		"rim": 3.9, "drop": 3.0},
	{"centre": Vector2(-51.7, 58.3), "half": Vector2(12.0, 22.0), "yaw": 0.1, "top": 8.0,
		"rim": 5.0, "drop": 3.0},
	{"centre": Vector2(-43.3, 103.3), "half": Vector2(22.0, 18.0), "yaw": -0.6, "top": 8.6,
		"rim": 5.6, "drop": 3.0},
	{"centre": Vector2(5.0, 125.0), "half": Vector2(28.0, 13.0), "yaw": 0.0, "top": 7.4,
		"rim": 4.4, "drop": 3.0},
	{"centre": Vector2(45.0, 108.3), "half": Vector2(20.0, 18.0), "yaw": 0.7, "top": 8.0,
		"rim": 4.4, "drop": 3.0},
	{"centre": Vector2(61.7, 73.3), "half": Vector2(13.0, 22.0), "yaw": 0.0, "top": 6.8,
		"rim": 3.9, "drop": 3.0},
]

## Flat shelves for the buildings: x, z, ground height, half width, half depth,
## yaw (radians). The size is the building's footprint, a little over.
const SHELVES: Array[Dictionary] = [
	{"name": "JettyCottage", "pos": Vector3(42.8, 1.6, 23.0), "half": Vector2(4.6, 3.8), "yaw": 3.14159},
	{"name": "Cottage2", "pos": Vector3(23.3, 9.83, 30.0), "half": Vector2(4.0, 3.4), "yaw": 2.6337},
	{"name": "Cottage3", "pos": Vector3(-23.3, 14.29, 36.7), "half": Vector2(4.0, 3.4), "yaw": -2.54},
	{"name": "Cottage4", "pos": Vector3(36.7, 16.42, 60.0), "half": Vector2(4.0, 3.4), "yaw": 1.8386},
	{"name": "Cottage5", "pos": Vector3(-10.0, 26.45, 46.7), "half": Vector2(4.0, 3.4), "yaw": -2.7314},
	{"name": "Cottage6", "pos": Vector3(16.7, 31.17, 80.0), "half": Vector2(4.0, 3.4), "yaw": 1.0306},
]
## How far a shelf's edge takes to blend into the hillside: several metres, so
## each cottage stands on a gentle swell of ground, not a cut-out step.
const SHELF_FADE: float = 5.0
## How much flat ground (a garden) each cottage gets round its footprint
## before that.
const SHELF_MARGIN: float = 2.5
## The lamp posts on land (#273): beside the stair path (on its uphill side,
## clear of the way), about every 13 m up the main path from the jetty to the
## summit and up the branch from the fourth cottage, so at dusk the path reads
## from the sea as a lit thread. Each stands on a little flat pad at the
## path's height there (x, height, z), so its foot doesn't hang over a slope.
const LAMPS: Array[Vector3] = [
	Vector3(34.9, 1.60, 14.8), Vector3(29.8, 5.49, 27.7), Vector3(17.6, 10.13, 21.5),
	Vector3(14.8, 14.37, 33.1), Vector3(0.3, 22.08, 39.8), Vector3(-9.5, 26.33, 40.2),
	Vector3(9.8, 26.80, 50.0), Vector3(0.3, 38.60, 59.7), Vector3(48.0, 19.50, 68.4),
	Vector3(22.85, 29.40, 70.15), Vector3(10.3, 35.60, 92.95), Vector3(-6.8, 32.30, 53.2),
	Vector3(-14.5, 34.50, 57.5), Vector3(9.1, 25.80, 42.0),
]
const LAMP_PAD: float = 1.8
## Where the bell tower stands (#301), on its terrace above the fifth
## cottage, and how much ground round it is kept as it is (x, height, z).
const BELL_TOWER: Vector3 = Vector3(4.0, 26.61, 46.0)
const BELL_TOWER_PAD: float = 3.0
## How far from the path's middle its stairs run on untouched by a lamp's pad.
const LAMP_CLEAR: float = 1.0
## Walled patches of level ground (#316), each held up on its downhill sides
## by a drystone wall ([DrystoneWalls]): centre (x, z), half sizes (metres)
## and yaw (radians, as the shelves'). The crop plots ("crop") are small
## level patches cut into gentle slopes near the cottages, tilled earth, each
## level at the ground's height at its centre: plots, not fields, to show how
## the island's people feed themselves.
const PLOTS: Array[Dictionary] = [
	{"name": "PlotWest", "centre": Vector2(-25.0, 53.0), "half": Vector2(4.0, 3.0), "yaw": 0.0,
		"crop": true},
	{"name": "PlotEast", "centre": Vector2(26.0, 53.0), "half": Vector2(4.0, 3.0), "yaw": 0.0,
		"crop": true},
	{"name": "PlotHigh", "centre": Vector2(30.0, 83.0), "half": Vector2(4.0, 3.0), "yaw": 0.0,
		"crop": true},
]
## The stream's course (#316), from its spring at the foot of the summit's
## rock band down past the fifth and third cottages to the sea on the jetty
## side (x, z). It crosses the third cottage's path, where the walkway is
## kept (a trough and stepping stones go there). [constant STREAM_BED] is
## half the width of its flat bed, [constant STREAM_BANK] how far its banks
## reach beyond that, and [constant STREAM_DEEP] how far the bed lies below
## the ground it runs through, in metres.
const STREAM: PackedVector2Array = [
	Vector2(-17.5, 62.0), Vector2(-18.4, 58.5), Vector2(-16.8, 55.0), Vector2(-18.2, 51.5),
	Vector2(-17.2, 47.5), Vector2(-17.6, 43.5), Vector2(-15.2, 40.6), Vector2(-13.4, 38.2),
	Vector2(-12.6, 35.0), Vector2(-11.0, 31.9),
	# Below the third cottage's path (#316), as the painting has it: down the
	# bank onto the grassy terrace that faces the sea and west along it, over
	# its edge in one tall fall to the low terrace above the shore, back east
	# across that, and over the sea cliff into the sea. From a boat it is one
	# stream crossing two terraces between two falls.
	Vector2(-12.8, 28.6), Vector2(-15.5, 26.2), Vector2(-18.5, 25.0), Vector2(-21.0, 23.2),
	Vector2(-21.6, 20.4), Vector2(-22.0, 17.8), Vector2(-19.5, 15.8), Vector2(-16.5, 14.6),
	Vector2(-14.0, 12.6), Vector2(-12.8, 10.2), Vector2(-12.4, 6.0),
]
const STREAM_BED: float = 1.0
const STREAM_BANK: float = 1.5
const STREAM_DEEP: float = 0.55
## Beyond this many metres from the stream nothing asks about it.
const STREAM_FAR: float = 6.0
## The bed is long, nearly level pools with a ledge between each and the
## next, which the water spills over (#316): from the sea it has to read as
## one stream gathering and falling, not a run of rapids. Where the ground
## falls steeper than the first of [constant STREAM_STEEP] (rise over run) a
## pool is cut level into it, between [constant STREAM_POOL] metres long,
## with a fall at its head between [constant STREAM_FALL] metres tall (each
## ledge its own height). Where the ground is steeper than
## [constant STREAM_SHEER] it is a cliff, and the stream goes over it in one
## fall, down a face no steeper than [constant STREAM_CHUTE].
const STREAM_STEEP: float = 0.06
const STREAM_SHEER: float = 0.85
const STREAM_CHUTE: float = 3.0
const STREAM_FALL: Vector2 = Vector2(0.7, 1.9)
const STREAM_POOL: Vector2 = Vector2(3.5, 11.0)
## At the foot of a fall taller than [constant STREAM_PLUNGE_FROM] metres
## there is a plunge pool: the bed is [constant STREAM_PLUNGE_WIDER] wider
## (as a share of its width), narrowing back over
## [constant STREAM_PLUNGE_REACH] metres downstream.
const STREAM_PLUNGE_FROM: float = 0.3
const STREAM_PLUNGE_WIDER: float = 0.45
const STREAM_PLUNGE_REACH: float = 2.5
## Where it crosses a path it is a ford: the walkway dips this far, and
## stepping stones stand in it.
const STREAM_FORD: float = 0.22
## The jetty (x, z of its middle): the sea floor under it comes up to meet
## its piles, which reach this far down.
const JETTY: Vector2 = Vector2(37.8, 9.5)
const JETTY_BED: float = -3.2

## The winding stair path (#273), as polylines of (x, height, z) points: the
## cottages' doors are at its ends, and the lamp posts stand beside it. The
## first is the main way up from the jetty to the mooring, zig-zagging up the
## terraces facing the sea; the rest branch off. No stretch is steeper than
## [constant PATH_STEEPEST]: where the hill is steeper the path switches back.
static var paths: Array[PackedVector3Array] = [
	# From the jetty to the summit.
	PackedVector3Array([Vector3(39.3, 1.6, 15.0), Vector3(35.3, 1.6, 16.5), Vector3(31.7, 3.5, 22.5),
	Vector3(28.3, 5.49, 26.7), Vector3(24.2, 7.05, 22.5), Vector3(17.5, 10.13, 23.3),
	Vector3(13.3, 14.37, 31.7),
	# Up to the fifth cottage's terrace in two long legs and a turn onto it
	# (#316): the path used to climb to the cottage's door and double back
	# under itself, and where the two crossed a walker stuck. The door has its
	# own short path now (below).
	Vector3(4.2, 19.2, 35.8), Vector3(-3.0, 23.3, 39.0), Vector3(0.5, 25.3, 43.4),
	# Up the rock band below the summit (#306): east across the terrace (round
	# the south of the bell tower's spot, #301), north to the band, back west
	# on a ledge climbing along it, a flat landing to turn on (#316: the turn
	# was a point, its two legs on top of each other), then east again over
	# the summit's grassy cap.
	Vector3(8.0, 25.8, 43.0), Vector3(8.5, 26.8, 49.0),
	Vector3(0.5, 29.9, 50.4),
	Vector3(-6.0, 32.3, 54.5), Vector3(-11.5, 34.5, 57.2), Vector3(-13.8, 34.5, 59.6),
	Vector3(-1.0, 38.6, 60.2),
	Vector3(-4.2, 40.0, 64.6)]),
	# Along the hillside to the third cottage, and round its corner to its
	# door (#316: every path used to stop at a cottage's side wall).
	PackedVector3Array([Vector3(13.3, 14.37, 31.7), Vector3(5.0, 14.29, 30.3), Vector3(-6.7, 14.29, 31.7),
	Vector3(-16.7, 14.29, 33.3), Vector3(-21.6, 14.29, 29.8), Vector3(-26.0, 14.29, 32.8)]),
	# From beside the second cottage up to the fourth, and round to its door.
	PackedVector3Array([Vector3(28.4, 9.84, 31.4), Vector3(30.0, 10.6, 36.7), Vector3(34.2, 12.98, 45.0),
	Vector3(35.8, 15.58, 53.3), Vector3(39.8, 16.42, 53.6), Vector3(41.2, 16.42, 58.75)]),
	# From the jetty's land end up the front garden to the jetty cottage's
	# door (#281).
	PackedVector3Array([Vector3(39.3, 1.6, 15.0), Vector3(41.6, 1.6, 16.4), Vector3(42.8, 1.6, 18.2)]),
	# From the fourth cottage's door to the sixth's, and on to the summit
	# (#316; it used to zig-zag straight up both rock bands in legs a few
	# metres long, too tight to walk). Up to a landing at the first band's
	# foot, one long ramp west across the band's face to the terrace above,
	# north past the sixth cottage's door, then round the north end of the
	# summit's band where it is lowest and back south over the grassy cap.
	PackedVector3Array([Vector3(41.2, 16.42, 58.75), Vector3(44.5, 17.6, 62.5), Vector3(46.5, 19.5, 66.6),
	Vector3(45.6, 19.5, 69.6), Vector3(24.0, 29.4, 71.3),
	Vector3(21.6, 31.17, 81.0), Vector3(22.5, 30.5, 89.0), Vector3(11.0, 35.6, 91.5),
	Vector3(7.0, 39.6, 83.0), Vector3(6.0, 40.0, 71.5)]),
	# From the main path's turn onto the fifth cottage's terrace to its door
	# (#316).
	PackedVector3Array([Vector3(0.5, 25.3, 43.4), Vector3(-6.8, 26.3, 41.6), Vector3(-11.9, 26.45, 42.4)]),
]

## The steepest a stretch of path climbs (degrees): stairs, not a ladder.
const PATH_STEEPEST: float = 34.0

## Sea stacks and boulders at the waterline: x, z, radius, height above the
## sea. The old greybox's four rocks come first, then the rock spurs that
## break up the shore.
const ROCKS: Array[Vector4] = [
	Vector4(-50.0, 20.0, 6.5, 5.4), Vector4(-63.3, 56.7, 6.5, 6.0), Vector4(60.0, 83.3, 6.5, 5.0),
	Vector4(10.0, 3.3, 5.4, 3.6),
	Vector4(-23.3, 3.3, 4.2, 4.3), Vector4(-60.0, 83.3, 4.8, 4.8), Vector4(66.7, 56.7, 3.8, 3.6),
]
## How many more boulders to scatter round the shore, and the seed that places them.
const SCATTER_COUNT: int = 42
const SCATTER_SEED: int = 7

## The shingle coves: centre, half sizes, and the height at their top (back)
## edge. The first is the cove beside the path's foot. Each slopes from under
## the sea up to that height, away from the island's middle.
const COVES: Array[Dictionary] = [
	{"centre": Vector2(20.0, 14.2), "half": Vector2(9.0, 6.3), "top": 1.3},
	{"centre": Vector2(-52.5, 30.8), "half": Vector2(6.3, 5.6), "top": 1.0},
	{"centre": Vector2(-32.5, 126.7), "half": Vector2(7.0, 5.6), "top": 1.0},
	{"centre": Vector2(63.3, 96.7), "half": Vector2(5.6, 6.3), "top": 1.0},
]
## The first cove, kept by name for the boulders to keep clear of.
const COVE_CENTRE: Vector2 = Vector2(20.0, 14.2)
const COVE_HALF: Vector2 = Vector2(9.0, 6.3)
## The beach by the jetty: centre, half sizes; it runs down into the sea
## between these two z (south of the first it's under water).
const BEACH_CENTRE: Vector2 = Vector2(41.8, 19.5)
const BEACH_HALF: Vector2 = Vector2(10.0, 8.5)
const BEACH_SLOPE: Vector2 = Vector2(8.0, 16.5)
## Which way (radians, from the middle) the coast bulges out to make room for
## the beach, by how much and over how wide an angle.
const BEACH_ANGLE: float = -0.88
const BEACH_BULGE: float = 4.5
const BEACH_SPREAD: float = 0.2
## Where the boat and the jetty are: no boulders within this of it.
const JETTY_LANE: Vector2 = Vector2(39.8, 10.0)
const JETTY_LANE_RADIUS: float = 18.0
## The island's wall (Island/Wall in home waters) keeps the boat this far
## from the middle, so land stays inside it.
const WALL_RADIUS: float = 70.0

var _warp_x: FastNoiseLite = FastNoiseLite.new()
var _warp_z: FastNoiseLite = FastNoiseLite.new()
var _swell: FastNoiseLite = FastNoiseLite.new()
var _ridges: FastNoiseLite = FastNoiseLite.new()
var _coast: FastNoiseLite = FastNoiseLite.new()
# Round each shoulder's edge: which parts are cliff and which a grassy bank.
var _sectors: FastNoiseLite = FastNoiseLite.new()
var _rocks: Array[Vector4] = []
## The paths as walked ([PathLine]), built once from [member paths].
static var _lines: Array[PathLine] = []
## Each piece of the walked paths, start and end (x, height, z), and the
## pieces in each [constant PATH_CELL] cell (by the cell of their middle).
static var _piece_from: PackedVector3Array = PackedVector3Array()
static var _piece_to: PackedVector3Array = PackedVector3Array()
## Which path each piece belongs to, and how far along it it starts (metres).
static var _piece_line: PackedInt32Array = PackedInt32Array()
static var _piece_along: PackedFloat32Array = PackedFloat32Array()
static var _cells: Dictionary = {}
## The stream's rounded course, the box it lies in and how far along it each
## of its points is (see [method stream_course]).
static var _stream: PackedVector2Array = PackedVector2Array()
static var _stream_box: Rect2 = Rect2()
static var _stream_along: PackedFloat32Array = PackedFloat32Array()
## The one shape most callers share (see [method shared]).
static var _shared: HomeIslandShape = null


## One shape for everyone to read (#333). A shape never changes once built,
## and building one takes about 60 ms, so code that only reads heights and
## paths uses this rather than making its own.
static func shared() -> HomeIslandShape:
	if _shared == null:
		_shared = HomeIslandShape.new()
	return _shared


func _init() -> void:
	# Broad, slow noise only: it bends the shoulders' outlines, and swells
	# their grass gently. Fine detail goes on the cliffs alone.
	_warp_x.seed = 11
	_warp_x.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_x.fractal_octaves = 2
	_warp_x.frequency = 0.035 / GROWN
	_warp_z.seed = 12
	_warp_z.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_z.fractal_octaves = 2
	_warp_z.frequency = 0.035 / GROWN
	_swell.seed = 23
	_swell.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_swell.fractal_octaves = 2
	_swell.frequency = 0.06 / GROWN
	_ridges.seed = 5
	_ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridges.fractal_octaves = 3
	_ridges.frequency = 0.1
	_coast.seed = 3
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 0.9
	# Two octaves: the coast wanders in big bays and headlands; finer ones
	# rippled the grassy apron above the cliff (#270).
	_coast.fractal_octaves = 2
	_sectors.seed = 31
	_sectors.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_sectors.fractal_octaves = 1
	_sectors.frequency = 0.06 / GROWN
	_rocks.assign(ROCKS)
	_scatter_rocks()
	_lay_out_paths()


## The ground's height at (x, z): above 0 is land, below is the sea floor.
func height_at(x: float, z: float) -> float:
	# Far out, past the wall and the rocks round it, it is only sea floor.
	if Vector2(x, z).distance_to(CENTRE) > WALL_RADIUS + 18.0:
		return SEA_FLOOR
	var h: float = _rough(x, z)
	# Jointed blocks wherever the ground is steep (from about 37 degrees, fully
	# by 54), read from the slope a little to each side: on the cliffs and on
	# every steep bank, not on the grass or under the sea. The cottages'
	# shelves, the path and the footings are laid over them afterwards.
	var e: float = 0.6
	var slope: float = Vector2(_rough(x + e, z) - _rough(x - e, z),
			_rough(x, z + e) - _rough(x, z - e)).length() / (2.0 * e)
	var steep: float = smoothstep(0.75, 1.4, slope)
	if steep > 0.0 and h > 0.0:
		# Not beside a path or a cottage (#316): seen from a metre away the
		# blocks' steps and crevices read as gaps and teeth in the ground.
		var near: Vector2 = _nearest_piece(x, z, ceili(FRACTURE_CLEAR.y / PATH_CELL))
		var clear: float = 1.0 if near.x == INF else smoothstep(FRACTURE_CLEAR.x, FRACTURE_CLEAR.y, near.x)
		clear *= smoothstep(FRACTURE_CLEAR.x, FRACTURE_CLEAR.y, footing_distance(x, z))
		if clear > 0.0:
			h += _fracture(x, z) * steep * clampf(h / 2.0, 0.0, 1.0) * clear
	h = _lay_shelves(x, z, h)
	h = _lay_path(x, z, h, slope)
	h = _keep_shelves(x, z, h)
	# The fixed pieces last, so nothing laid before can cut under them.
	h = _lay_footings(x, z, h)
	h = maxf(h, _rock_height(x, z))
	return maxf(h, SEA_FLOOR)


## How far (x, z) is from the nearest bit of path, in metres, and the path's
## height there: x is the distance, y the height.
func path_at(x: float, z: float) -> Vector2:
	var near: Vector2 = _nearest_piece(x, z, 2)
	if near.x < INF:
		return near
	# Far from every path: look at them all.
	return _nearest_piece(x, z, -1)


## [method path_at], looking no further than [param within] metres: x is INF
## when no path is that near. Quick, for code that asks about every spot.
func path_within(x: float, z: float, within: float) -> Vector2:
	return _nearest_piece(x, z, ceili(within / PATH_CELL))


## How far (x, z) is outside the nearest footing of a fixed piece, in metres
## (0 or less on one): a cottage's shelf, a lamp's pad, the bell tower's
## terrace or the summit's plateau.
func footing_distance(x: float, z: float) -> float:
	var nearest: float = Vector2(x, z).distance_to(CENTRE) - PLATEAU_RADIUS
	nearest = minf(nearest, Vector2(x - BELL_TOWER.x, z - BELL_TOWER.z).length() - BELL_TOWER_PAD)
	for lamp: Vector3 in LAMPS:
		nearest = minf(nearest, Vector2(x - lamp.x, z - lamp.z).length() - LAMP_PAD)
	for i: int in SHELVES.size():
		nearest = minf(nearest, outside_shelf(i, x, z))
	return minf(nearest, plot_distance(x, z))


## How far (x, z) is outside the nearest walled patch ([constant PLOTS]), in
## metres: 0 on one. With [param crops_only], only the crop plots count.
func plot_distance(x: float, z: float, crops_only: bool = false) -> float:
	var nearest: float = INF
	for plot: Dictionary in PLOTS:
		var crop: bool = plot["crop"]
		if crops_only and not crop:
			continue
		nearest = minf(nearest, outside_patch(plot, x, z))
	return nearest


## How far (x, z) is outside [param patch] (one of [constant PLOTS]).
static func outside_patch(patch: Dictionary, x: float, z: float) -> float:
	var centre: Vector2 = patch["centre"]
	var half: Vector2 = patch["half"]
	var yaw: float = patch["yaw"]
	var local: Vector2 = Vector2(x - centre.x, z - centre.y).rotated(yaw)
	var out: Vector2 = Vector2(absf(local.x) - half.x, absf(local.y) - half.y)
	return Vector2(maxf(out.x, 0.0), maxf(out.y, 0.0)).length()


## The stream's course as it runs: [constant STREAM] with its corners
## rounded, so the bed and the water bend rather than kink.
static func stream_course() -> PackedVector2Array:
	if not _stream.is_empty():
		return _stream
	var course: PackedVector2Array = STREAM
	for pass_index: int in 2:
		var rounded: PackedVector2Array = PackedVector2Array([course[0]])
		for i: int in course.size() - 1:
			rounded.append(course[i].lerp(course[i + 1], 0.25))
			rounded.append(course[i].lerp(course[i + 1], 0.75))
		rounded.append(course[course.size() - 1])
		course = rounded
	var low: Vector2 = course[0]
	var high: Vector2 = course[0]
	var along: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in range(1, course.size()):
		low = low.min(course[i])
		high = high.max(course[i])
		along.append(along[i - 1] + course[i - 1].distance_to(course[i]))
	_stream_box = Rect2(low, high - low)
	_stream_along = along
	_stream = course
	return _stream


## How long the stream's course is, in metres.
static func stream_length() -> float:
	stream_course()
	return _stream_along[_stream_along.size() - 1]


## How wide the stream is [param far] metres along its course, as a multiple
## of [constant STREAM_BED]: it swells and narrows as it goes, and starts as
## a small pool at its spring.
static func stream_width(far: float) -> float:
	var swell: float = 0.5 + 0.5 * sin(far * 0.83 + 1.3) * sin(far * 0.31 + 0.4)
	var pool: float = 1.0 - smoothstep(0.0, 3.0, far)
	return 0.8 + 0.45 * swell + 0.6 * pool


## How far (x, z) is from the middle of the stream, in metres, and how far
## along its course the nearest point is (0 at the spring, 1 at the sea): x
## the distance, y the share. Further than [constant STREAM_FAR] from it, x is
## INF (it is asked about every spot, so it answers quickly far away).
func stream_at(x: float, z: float) -> Vector2:
	var course: PackedVector2Array = stream_course()
	if not _stream_box.grow(STREAM_FAR).has_point(Vector2(x, z)):
		return Vector2(INF, 0.0)
	var p: Vector2 = Vector2(x, z)
	var best: Vector2 = Vector2(INF, 0.0)
	var total: float = _stream_along[_stream_along.size() - 1]
	for i: int in course.size() - 1:
		var a: Vector2 = course[i]
		var ab: Vector2 = course[i + 1] - a
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, (_stream_along[i] + ab.length() * t) / total)
	return best


## The paths as you walk them (#306): smooth lines with their steps, worked
## out from [member paths].
static func lines() -> Array[PathLine]:
	_lay_out_paths()
	return _lines


## The walked paths' points (x, height, z), one array a path, about every
## [param spacing] metres along it (never closer than the line's own quarter
## metre): for laying things along the paths in even steps.
static func walked(spacing: float = PathLine.SPACING) -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	for line: PathLine in lines():
		var points: PackedVector3Array = PackedVector3Array([line.points[0]])
		var since: float = 0.0
		for i: int in range(1, line.points.size()):
			var a: Vector3 = line.points[i - 1]
			var b: Vector3 = line.points[i]
			since += Vector2(b.x - a.x, b.z - a.z).length()
			if since >= spacing or i == line.points.size() - 1:
				points.append(b)
				since = 0.0
		found.append(points)
	return found


## 1 inside a shingle cove or the beach, fading to 0 at their edges, for
## painting them shingle.
func shingle_at(x: float, z: float) -> float:
	var shingle: float = 0.0
	for cove: Dictionary in COVES:
		var centre: Vector2 = cove["centre"]
		var half: Vector2 = cove["half"]
		shingle = maxf(shingle, 1.0 - _ellipse(x, z, centre, half))
	# The beach is shingle only down by the water, where it slopes into the
	# sea: the jetty cottage's front garden above it is grass (#281).
	var beach: float = (1.0 - _ellipse(x, z, BEACH_CENTRE, BEACH_HALF)) * smoothstep(BEACH_SLOPE.y + 0.8, BEACH_SLOPE.y - 1.8, z)
	return clampf(maxf(shingle, beach) * 2.2, 0.0, 1.0)


## How much (x, z) is on the jetty's beach, 0 to 1 (its sloping shingle and
## the jetty cottage's garden above it): the beach runs out past the island's
## wall to the jetty.
func beach_at(x: float, z: float) -> float:
	return 1.0 - smoothstep(0.55, 1.0, _ellipse(x, z, BEACH_CENTRE, BEACH_HALF))


## The coastal cliff where (x, z) is: x is how tall the rock band is there (in
## metres above the sea), y how far (x, z) is inside the shore, in metres.
func coast_at(x: float, z: float) -> Vector2:
	var away: Vector2 = Vector2(x, z) - CENTRE
	return Vector2(_coast_cliff_height(away.angle()), _coast_radius(away.angle()) - away.length())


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


## The land with its beach and coves, before the rock is jointed and the
## shelves, path and footings are laid.
func _rough(x: float, z: float) -> float:
	return _lay_beach_and_coves(x, z, _land(x, z).x)


## The land before the coves, shelves and path: x is the height, y how much
## of a cliff it is, 0 to 1 (1 on the rocky core and a shoulder's falling
## edge, 0 on a shoulder's grassy top), which says where the rough detail goes.
func _land(x: float, z: float) -> Vector2:
	var radius: float = Vector2(x, z).distance_to(CENTRE)
	# The rocky core: steep everywhere, so wherever it shows it's a cliff.
	var h: float = SUMMIT - maxf(radius - PLATEAU_RADIUS, 0.0) * CORE_SLOPE
	var cliff: float = 1.0
	# The outlines wander, so no shoulder is a clean oval.
	var warped: Vector2 = Vector2(x + _warp_x.get_noise_2d(x, z) * 4.0 * GROWN,
			z + _warp_z.get_noise_2d(x, z) * 4.0 * GROWN)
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
	var cliff_height: float = _coast_cliff_height(away.angle())
	var shore: float = _coast_radius(away.angle())
	var cliff_top: float = shore - cliff_height / COAST_DROP
	var coast: float = (shore - radius) * COAST_DROP
	if radius < cliff_top:
		coast = cliff_height + (cliff_top - radius) * COAST_GRASS \
				+ maxf(cliff_top - COAST_APRON - radius, 0.0) * 3.0
	if coast < h:
		# Cut down by the cap: rock on the coastal cliff and where the cap
		# climbs steeply inland of the apron, grass on the apron between.
		var rocky: float = maxf(smoothstep(cliff_top - 1.0, cliff_top + 0.5, radius),
				smoothstep(cliff_top - COAST_APRON + 1.0, cliff_top - COAST_APRON - 1.0, radius))
		cliff = lerpf(cliff, rocky, smoothstep(0.0, BLEND, h - coast))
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
	# The whole shoulder leans down towards the sea.
	var seaward: Vector2 = (centre - CENTRE).normalized() if centre.distance_to(CENTRE) > 2.0 \
			else Vector2.ZERO
	var lean: float = clampf((at - centre).dot(seaward), -minf(half.x, half.y), maxf(half.x, half.y)) * TILT
	top = rim + (top - rim) * shoulder.get("dome", DOME_KEEP)
	top -= lean
	rim -= lean
	if d <= 1.0:
		# Domed: nearly level in the middle, rounding over towards the rim.
		return Vector2(lerpf(rim, top, 1.0 - pow(d, DOME)), 0.0)
	# Beyond the rim it falls away, measured in metres: as a cliff where it
	# faces its "face", and elsewhere as a grassy bank that then drops as a
	# cliff. The sector's edges wander with slow noise, so it isn't a wedge.
	var outside: float = (d - 1.0) * minf(half.x, half.y)
	var steep: float = 1.0
	var face: Vector2 = shoulder.get("face", Vector2.ZERO)
	if face != Vector2.ZERO:
		var spread: float = shoulder.get("spread", PI)
		var off: float = absf(angle_difference((at - centre).angle(), face.angle()))
		off += _sectors.get_noise_2d(at.x, at.y) * 0.4
		steep = smoothstep(spread + 0.12, spread - 0.12, off)
	var depth: float = shoulder.get("roll", ROLL_DEPTH)
	var roll_run: float = depth / ROLL_DROP
	var bank: float = rim - minf(outside * ROLL_DROP, depth) - maxf(outside - roll_run, 0.0) * drop
	var cliff: float = lerpf(smoothstep(roll_run, roll_run + 1.2, outside),
			smoothstep(0.0, 1.2, outside), steep)
	return Vector2(lerpf(bank, rim - outside * drop, steep), cliff)


## How far the rock at (x, z) is pushed up or down by its block (see
## [constant FRACTURE_CELL]): cells in a frame that runs round the island and
## out from its middle, so on most faces "down the slope" is outwards.
func _fracture(x: float, z: float) -> float:
	var away: Vector2 = Vector2(x, z) - CENTRE
	var r: float = away.length()
	# Round the island (arc length) and out from its middle, in cells.
	var at: Vector2 = Vector2(away.angle() * r / FRACTURE_CELL.x, r / FRACTURE_CELL.y)
	var cell: Vector2i = Vector2i(floori(at.x), floori(at.y))
	var best: float = INF
	var second: float = INF
	var nearest: Vector2 = Vector2.ZERO
	var nearest_id: Vector2i = cell
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			var id: Vector2i = cell + Vector2i(ox, oy)
			var point: Vector2 = Vector2(id) + Vector2(_hash(id, 1), _hash(id, 2)) * 0.85 + Vector2(0.075, 0.075)
			var d: float = at.distance_to(point)
			if d < best:
				second = best
				best = d
				nearest = point
				nearest_id = id
			elif d < second:
				second = d
	# In metres from the block's middle.
	var from_middle: Vector2 = (at - nearest) * FRACTURE_CELL
	var shift: float = -(0.1 + _hash(nearest_id, 3) * 0.9) * FRACTURE_SHIFT
	var tilt: Vector2 = Vector2(_hash(nearest_id, 4) * 2.0 - 1.0, _hash(nearest_id, 5) * 2.0 - 1.0) \
			* FRACTURE_TILT
	var joint: float = 1.0 - smoothstep(0.0, 0.12, second - best)
	return minf(shift + tilt.dot(from_middle), 0.0) - joint * FRACTURE_CREVICE


## A steady random number from 0 to 1 for a cell and a channel.
func _hash(id: Vector2i, channel: int) -> float:
	var n: int = (id.x * 73856093) ^ (id.y * 19349663) ^ (channel * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


## The higher of [param a] and [param b], rounded where they are close, so
## the foot of a bank has a fillet rather than a sharp crease.
func _smooth_max(a: float, b: float) -> float:
	var k: float = maxf(BLEND - absf(a - b), 0.0) / BLEND
	return maxf(a, b) + k * k * BLEND * 0.25


func _lay_beach_and_coves(x: float, z: float, h: float) -> float:
	# The beach: flat above the tide, running down into the sea.
	var beach: float = beach_at(x, z)
	var beach_h: float = lerpf(-4.0, 1.6, smoothstep(BEACH_SLOPE.x, BEACH_SLOPE.y, z))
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
		# A flat berm of shingle at the back, above the tide, where the sea
		# leaves its driftwood (#281).
		var cove_h: float = lerpf(-2.5, top, smoothstep(-0.8, 0.35, along))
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


## The cottages' footprints, and a metre round them, stay flat at their own
## height, whatever a path's banks would do to the ground there (#306).
func _keep_shelves(x: float, z: float, h: float) -> float:
	for i: int in SHELVES.size():
		var out: float = outside_shelf(i, x, z)
		var core: float = 1.0 - smoothstep(0.3, 1.0, out)
		# Not on a path's walkway climbing away from the door (no path runs
		# through a cottage itself, only over the edge of its garden).
		if core > 0.0:
			core *= _off_walkway(x, z)
		if core > 0.0:
			var pos: Vector3 = SHELVES[i]["pos"]
			h = lerpf(h, pos.y, core)
	return h


## 0 on a path's walkway, rising to 1 a metre beyond its edge.
func _off_walkway(x: float, z: float) -> float:
	return smoothstep(PATH_HALF_WIDTH, PATH_HALF_WIDTH + 1.0, path_at(x, z).x)


## The summit's plateau under the mooring, the lamps' pads and the bed under
## the jetty: the pieces that never move, met by the ground.
func _lay_footings(x: float, z: float, h: float) -> float:
	var from_centre: float = Vector2(x, z).distance_to(CENTRE)
	var plateau: float = 1.0 - smoothstep(PLATEAU_RADIUS, PLATEAU_RADIUS + 1.5, from_centre)
	# The path climbing onto it cuts through its rim rather than being lifted
	# by it (#306).
	if plateau > 0.0:
		plateau *= _off_walkway(x, z)
	h = lerpf(h, SUMMIT, plateau)
	for lamp: Vector3 in LAMPS:
		var pad: float = 1.0 - smoothstep(LAMP_PAD, LAMP_PAD + 0.95,
				Vector2(x - lamp.x, z - lamp.z).length())
		if pad > 0.0:
			# Not on the path itself beside it (#273): its stairs keep climbing.
			pad *= smoothstep(LAMP_CLEAR, LAMP_CLEAR + 0.35, path_at(x, z).x)
			h = lerpf(h, lamp.y, pad)
	var bed: float = (1.0 - smoothstep(2.5, 6.0, absf(x - JETTY.x))) \
			* (1.0 - smoothstep(7.0, 11.0, absf(z - JETTY.y)))
	if bed > 0.0 and h < JETTY_BED:
		h = lerpf(h, JETTY_BED, bed)
	return h


## Lays the path into the ground (#306): its walkway at the path's height,
## then banks either side no steeper than [constant PATH_BANK] on grass (or
## the hillside's own [param natural] slope where that is steeper, so rock
## faces stay rock), and a rounded shoulder below it. Each stretch of path
## within reach has its say through its nearest point only (a piece further
## along the same stretch would lift the walkway to its own height and bury
## the steps), so where two stretches of a zig-zag pass close the ground
## between holds the higher one up (a retaining wall is built there) rather
## than creasing.
func _lay_path(x: float, z: float, h: float, natural: float) -> float:
	var bank: float = lerpf(PATH_BANK.x, PATH_BANK.y,
			_swell.get_noise_2d(x * 4.0, z * 4.0) * 0.5 + 0.5)
	bank = clampf(maxf(bank, natural), bank, PATH_ROCK_STEEPEST)
	var lowest: float = -INF
	var highest: float = INF
	var nearest: float = INF
	var reach: int = ceili(PATH_REACH / PATH_CELL)
	var cell: Vector2i = _cell_of(x, z)
	var p: Vector2 = Vector2(x, z)
	# Every piece within reach, nearest first.
	var near: Array[Vector3] = []
	for cz: int in range(cell.y - reach, cell.y + reach + 1):
		for cx: int in range(cell.x - reach, cell.x + reach + 1):
			var pieces: PackedInt32Array = _cells.get(Vector2i(cx, cz), PackedInt32Array())
			for i: int in pieces:
				var found: Vector2 = _to_piece(p, i)
				if found.x <= PATH_REACH:
					near.append(Vector3(found.x, found.y, i))
	if near.is_empty():
		return h
	near.sort()
	# One say for each stretch: a piece counts only if no nearer one counted
	# lies within [constant PATH_STRETCH] metres along the same path.
	var counted: PackedInt32Array = PackedInt32Array()
	for found: Vector3 in near:
		var index: int = int(found.z)
		var mine: bool = true
		for other: int in counted:
			if _piece_line[other] == _piece_line[index] \
					and absf(_piece_along[other] - _piece_along[index]) < PATH_STRETCH:
				mine = false
				break
		if not mine:
			continue
		counted.append(index)
		nearest = minf(nearest, found.x)
		var out: float = maxf(found.x - PATH_HALF_WIDTH, 0.0)
		highest = minf(highest, found.y + bank * out)
		var drop: float = PATH_SHOULDER * minf(out, PATH_SHOULDER_WIDTH) \
				+ 3.0 * maxf(out - PATH_SHOULDER_WIDTH, 0.0)
		lowest = maxf(lowest, found.y - drop)
	if nearest == INF:
		return h
	var laid: float = lowest
	if lowest <= highest:
		laid = _smooth_min(_smooth_max(h, lowest), highest, PATH_ROUND)
		laid = clampf(laid, lowest, highest)
	elif nearest <= PATH_HALF_WIDTH + 0.1:
		# Two stretches disagree here, but this is a walkway: it wins, and the
		# other stretch's shoulder ends in a step (a wall is built there).
		laid = _nearest_piece(x, z, 1).y
	var weight: float = 1.0 - smoothstep(PATH_REACH - 2.5, PATH_REACH, nearest)
	return lerpf(h, laid, weight)


## Works out the walked paths and sorts their pieces into cells, once.
static func _lay_out_paths() -> void:
	if not _lines.is_empty():
		return
	for i: int in paths.size():
		var line: PathLine = PathLine.from_controls(paths[i], 306 + i)
		_lines.append(line)
		var along: float = 0.0
		for k: int in line.points.size() - 1:
			var a: Vector3 = line.points[k]
			var b: Vector3 = line.points[k + 1]
			var index: int = _piece_from.size()
			_piece_from.append(a)
			_piece_to.append(b)
			_piece_line.append(i)
			_piece_along.append(along)
			along += Vector2(b.x - a.x, b.z - a.z).length()
			var key: Vector2i = _cell_of((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)
			var bucket: PackedInt32Array = _cells.get(key, PackedInt32Array())
			bucket.append(index)
			_cells[key] = bucket


static func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / PATH_CELL), floori(z / PATH_CELL))


## The nearest piece of path to (x, z) among the cells within [param reach]
## cells (all of them when it's negative): its distance and height there,
## or INF if none is that near.
func _nearest_piece(x: float, z: float, reach: int) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	var p: Vector2 = Vector2(x, z)
	if reach < 0:
		for i: int in _piece_from.size():
			var found: Vector2 = _to_piece(p, i)
			if found.x < best.x:
				best = found
		return best
	var cell: Vector2i = _cell_of(x, z)
	for cz: int in range(cell.y - reach, cell.y + reach + 1):
		for cx: int in range(cell.x - reach, cell.x + reach + 1):
			var pieces: PackedInt32Array = _cells.get(Vector2i(cx, cz), PackedInt32Array())
			for i: int in pieces:
				var found: Vector2 = _to_piece(p, i)
				if found.x < best.x:
					best = found
	# Only trust it if nothing outside the cells searched could be nearer.
	if best.x > reach * PATH_CELL:
		return Vector2(INF, 0.0)
	return best


## How far [param p] is from piece [param index], and the path's height at
## its nearest point.
func _to_piece(p: Vector2, index: int) -> Vector2:
	var a3: Vector3 = _piece_from[index]
	var b3: Vector3 = _piece_to[index]
	var a: Vector2 = Vector2(a3.x, a3.z)
	var ab: Vector2 = Vector2(b3.x, b3.z) - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t), lerpf(a3.y, b3.y, t))


## The smaller of [param a] and [param b], rounded over [param k] metres
## where they meet.
func _smooth_min(a: float, b: float, k: float) -> float:
	var t: float = clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, t) - k * t * (1.0 - t)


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
	var wander: float = _coast.get_noise_2d(cos(angle) * 3.0 * GROWN, sin(angle) * 3.0 * GROWN) * 3.5
	var to_beach: float = angle_difference(angle, BEACH_ANGLE)
	return COAST_RADIUS + wander + BEACH_BULGE * exp(-to_beach * to_beach / (2.0 * BEACH_SPREAD * BEACH_SPREAD))


## How tall the coastal cliff is, heading [param angle] (radians, from the
## middle): it wanders between the two heights in [constant COAST_CLIFF].
func _coast_cliff_height(angle: float) -> float:
	return lerpf(COAST_CLIFF.x, COAST_CLIFF.y, _coast.get_noise_2d(angle * 4.0 * GROWN, 7.0) * 0.5 + 0.5)


## How far from the middle the land meets the sea, heading [param direction].
func _shore_radius(direction: Vector2) -> float:
	var radius: float = 20.0
	while radius < WALL_RADIUS and _land(CENTRE.x + direction.x * radius,
			CENTRE.y + direction.y * radius).x > 0.0:
		radius += 1.0
	return radius


## Distance from [param centre] in units of [param half], so 1 is the edge of
## the ellipse.
func _ellipse(x: float, z: float, centre: Vector2, half: Vector2) -> float:
	return Vector2((x - centre.x) / half.x, (z - centre.y) / half.y).length()
