@tool
class_name IslandSpot
extends RefCounted
## One plant, rock or cliff piece of the home island (#260, #330): what
## [IslandPlants] draws and [SeaStacks] lays. It is plain numbers. (The planner
## that once worked these out from formulas is gone: the island's rock is
## placed by hand and its plants grow from the painted meadow.)

## PEBBLE, TUFT and PROP are the clutter where you'd walk (#281): pebbles and
## grass tufts lining the paths and at the cliffs' feet, and props (crates,
## barrels, rope, driftwood) by the doors, the jetty and on the coves. A PROP's
## model is a scene, which the island stands on the ground with
## [GroundSnap]; the rest are drawn by [IslandPlants].
enum Kind { TREE, SAPLING, SHRUB, SCRUB, FLOWER, GRASS, ROCK, CLIFF, BOULDER, LANDMARK,
		PEBBLE, TUFT, PROP }

## What it is (a [enum IslandSpot.Kind]).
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
## [member IslandSpot.formations]).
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

## The tilt a formation's pieces share (radians, about 10 to 25 degrees).
const DIP: Vector2 = Vector2(0.175, 0.436)
## Which way the island's rock beds dip (x, z): every formation's pieces tilt
## down towards it, so neighbours share one geological direction.
const STRATA: Vector2 = Vector2(0.94, 0.34)
## How much of each piece's height is sunk below the ground at its foot.
## How much more a piece is stretched up than across (some pieces 1.5 to 2.5
## times, none more).
const MAX_STRETCH: float = 2.5


## A cliff piece's or boulder's turn: about the vertical, its lean, and its
## roll and dip about its facing axis. [IslandPlants] draws it with this.
static func piece_turn(spot: IslandSpot) -> Basis:
	return Basis.from_euler(Vector3(spot.lean.x, spot.yaw, spot.lean.y)) \
			* Basis(Vector3.BACK, spot.roll + spot.dip)


## The size of a cliff piece's or boulder's box on its model's own axes, in
## metres.
static func box_size(spot: IslandSpot) -> Vector3:
	return IslandModels.FIT[spot.model] * spot.scale3


## The eight corners of a cliff piece's or boulder's box, in the world: the
## middle of its footprint at its spot, its lowest corner at the spot's height.
static func piece_corners(spot: IslandSpot) -> PackedVector3Array:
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
static func spot_size(spot: IslandSpot) -> Vector3:
	var size: Vector3 = box_size(spot)
	if absf(spot.roll) > 0.1:
		return Vector3(size.y, size.x, size.z)
	return size
