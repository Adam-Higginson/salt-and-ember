extends Node3D
## The bay's trees, cliffs, boulders and flowers, each stood where the painting has it (#1154).
## Every row reads: metres right of the painter, metres ahead, how big, and a turn in degrees from
## facing them.

const Wildlife = preload("res://scripts/first_voyage/bay_wildlife.gd")
## Our own oaks (tools/props/bay_oak.py) and where their roots stand: the giant one, the
## leaning pair at the head of the stair and the row behind the bridge.
const OAK_GIANT: PackedScene = preload("res://assets/placeholder/bay/oak.glb")
const OAK_ROOT: Vector2 = Vector2(-13.4, 27.2)
const OAK_PAIR: PackedScene = preload("res://assets/placeholder/bay/leaning_oaks.glb")
const PAIR_ROOT: Vector2 = Vector2(-12.2, 44.0)
const OAK_ROW: PackedScene = preload("res://assets/placeholder/bay/bridge_oaks.glb")
const ROW_ROOT: Vector2 = Vector2(-6.0, 50.0)
## Where the row's trunks meet the ground.
const ROW_FEET: Array[Vector2] = [
	Vector2(-15.0, 49), Vector2(-9.5, 48), Vector2(-8.2, 50), Vector2(-4.0, 50), Vector2(-2.7, 50.5),
	Vector2(-0.3, 50.5), Vector2(4.1, 52.5), Vector2(5.6, 53.5), Vector2(9.0, 62), Vector2(10.6, 66)]
## The oak that shelters the hut, and the one the sea wind has bent.
const OAK_HUT: PackedScene = preload("res://assets/placeholder/bay/hut_oak.glb")
const HUT_ROOT: Vector2 = Vector2(12.49, 61.62)
const OAK_BENT: PackedScene = preload("res://assets/placeholder/bay/wind_oak.glb")
const BENT_ROOT: Vector2 = Vector2(18.0, 48.4)
const OAK_WOOD: String = "res://assets/third_party/tripo/bay_oak_wood/model.glb"
const CLIFF: String = "res://assets/third_party/tripo/bay_cliff/model.glb"
## Sheer broken slabs, where the first cliff is rounder and turfed.
const CRAG: String = "res://assets/third_party/tripo/bay_crag/model.glb"
const DOME_ROCK: String = "res://assets/third_party/tripo/bay_dome_boulder/model.glb"
## Our own slate boulders (tools/props/bay_rock.py), one shape after another.
const BOULDERS: Array[String] = [
	"res://assets/placeholder/bay/boulder_0.glb", "res://assets/placeholder/bay/boulder_1.glb",
	"res://assets/placeholder/bay/boulder_2.glb", "res://assets/placeholder/bay/boulder_3.glb"]
const SHORE_ROCK: String = "res://assets/third_party/tripo/bay_shore_rock/model.glb"
const WEED_ROCK: String = "res://assets/third_party/tripo/bay_weed_rock/model.glb"
const MOSS_BOULDER: String = "res://assets/third_party/tripo/bay_moss_boulder/model.glb"
const FOXGLOVE: String = "res://assets/third_party/tripo/bay_foxglove/model.glb"
const COW_PARSLEY: String = "res://assets/third_party/tripo/bay_cow_parsley/model.glb"
const FERN_BANK: String = "res://assets/third_party/tripo/bay_fern_bank/model.glb"
## Our own broad-bladed grass and leafy clumps (tools/props/bay_grass.py).
const TUFTS: Array[String] = [
	"res://assets/placeholder/bay/tuft_0.glb", "res://assets/placeholder/bay/tuft_1.glb",
	"res://assets/placeholder/bay/tuft_2.glb"]
const CLUMPS: Array[String] = [
	"res://assets/placeholder/bay/leafy_0.glb", "res://assets/placeholder/bay/leafy_1.glb"]

## The wood behind the bridge: right, ahead, height, turn.
const WOOD: Array[Vector4] = [
	Vector4(8.2, 56, 10, 120), Vector4(-15.2, 37.6, 11.5, 250), Vector4(-2.4, 54.2, 12, 60),
	Vector4(-6.2, 55, 12, 220), Vector4(1.8, 57.4, 12, 330), Vector4(-11.8, 51.2, 12, 10),
	Vector4(-5.6, 59.5, 13, 45),
	Vector4(-13.5, 54.5, 13, 180), Vector4(-18, 48, 13, 90), Vector4(8.4, 63, 11, 300),
	Vector4(3.4, 60, 12, 210), Vector4(-9, 62, 12, 110), Vector4(-15.5, 60, 12, 260),
	Vector4(-21, 55, 12, 30), Vector4(-24, 43, 12, 170), Vector4(-0.6, 63, 12, 290), Vector4(-17, 53, 11, 330),
	Vector4(-12.5, 57.5, 12, 80), Vector4(-20.5, 41.5, 11, 220), Vector4(-20, 35, 12, 0), Vector4(-19, 28, 11, 130),
	Vector4(-17.6, 40, 12, 60), Vector4(-19.6, 44.6, 13, 200), Vector4(-16.4, 34.4, 11, 310),
	Vector4(-8.2, 53.5, 11, 75), Vector4(2.6, 54.6, 11, 200),
	Vector4(-10.2, 54.8, 12, 300), Vector4(6.4, 58.6, 11, 15), Vector4(-0.6, 56.4, 12, 250), Vector4(-16.2, 43.2, 11, 120),
	Vector4(-4.4, 57.2, 12, 350), Vector4(4.6, 64.4, 12, 95)]
## Cliffs: right, ahead, width, turn. They hide the cut faces of the ground.
const CLIFFS: Array[Vector4] = [
	Vector4(15, 48.8, 12.5, 0), Vector4(19.2, 51.6, 9, 24), Vector4(9.4, 48, 7, -18),
	Vector4(22.4, 58.5, 13, 66), Vector4(23.2, 68, 14, 95), Vector4(12.6, 40.6, 12, -6),
	Vector4(17.2, 42.4, 10.5, 18), Vector4(22, 45.6, 8, 40), Vector4(7.4, 41.2, 7.5, -16),
	Vector4(92, 200, 13, 0), Vector4(101, 203, 5, 40),
	Vector4(20.6, 51.0, 7.0, 12)]
const CLIFF_FOOT: Array[float] = [4.6, 4.2, 5.2, 0.6, 0.1, -0.2, -0.6, -1.0, 0.2, -1.6, -1.4, -0.4]
const CLIFF_TALL: Array[float] = [7.6, 8.4, 3.6, 12.9, 13.4, 6.9, 6.7, 3.6, 5.4, 8.6, 3.4, 10.4]
## The headland itself, shaped from the painting.
const HEADLAND: String = "res://assets/third_party/tripo/bay_headland/model.glb"
## Which of the cliffs are the sheer kind.
const SHEER: Array[int] = []
## Which stand full in the low sun, and would go white in it.
const SUNLIT: Array[int] = [3, 4, 11]
## Rocks along the tide and up the brook: right, ahead, width, turn. Those on the left stand where
## a line from the painter through each painted rock meets the ground.
const ROCKS: Array[Vector4] = [
	Vector4(8.4, 36.6, 3, 0), Vector4(11.6, 35.2, 3.4, 172), Vector4(16.2, 36.2, 3.8, 14),
	Vector4(20.4, 37.8, 4, 190), Vector4(24.8, 41, 4.4, 30), Vector4(28.2, 45.2, 3.6, 215),
	Vector4(12.9, 31.8, 3.2, 0), Vector4(30, 51, 3.4, 60), Vector4(9.6, 35.4, 4.4, 20),
	Vector4(12.9, 36, 5, 190), Vector4(15.4, 38.4, 5.4, 8), Vector4(18.8, 40.2, 5.4, 205),
	Vector4(22.4, 42.4, 5.4, 26), Vector4(25.8, 45.6, 4.6, 200), Vector4(11.2, 37.6, 4, 100),
	Vector4(13.4, 34.4, 2, 60), Vector4(6.4, 37.4, 3.2, -10), Vector4(2.6, 35.8, 2.2, 160),
	Vector4(-2.4, 34.6, 2, 30), Vector4(3.4, 38.6, 2.6, 200), Vector4(-5.2, 39.2, 2.2, 0),
	Vector4(-0.4, 39.4, 2.4, 180), Vector4(-6.4, 42.9, 2.2, 20), Vector4(-0.4, 44.6, 2, 200),
	Vector4(3.6, 42.6, 3.2, 20), Vector4(6.3, 43.4, 2.8, 190), Vector4(2, 41.8, 2.2, 90),
	Vector4(-1.4, 35.2, 2.2, 0), Vector4(1.7, 35.4, 2.3, 170), Vector4(-2.2, 36.6, 1.9, 60),
	Vector4(-10.6, 20.74, 2.28, 0), Vector4(-10.2, 22.86, 1.1, 67),
	Vector4(-11.3, 28.88, 2.7, 134), Vector4(-7.6, 26.73, 1.02, 201),
	Vector4(-6.9, 25.16, 1.12, 268), Vector4(-7.2, 27.99, 1.21, 335),
	Vector4(-3.8, 30.83, 1.95, 42), Vector4(-3.3, 30.89, 1.19, 109),
	Vector4(-1.9, 31.34, 1.35, 176), Vector4(-1.6, 33.01, 1.27, 243),
	Vector4(-0.7, 34.77, 1.77, 310), Vector4(-3.1, 33.94, 1.36, 17),
	Vector4(2.5, 33.85, 0.77, 84), Vector4(-4.3, 29.31, 0.66, 151),
	Vector4(3.1, 37.83, 2.87, 218), Vector4(3.1, 35.91, 1.58, 285),
	Vector4(4.6, 36.25, 2.02, 352), Vector4(-6.5, 42, 1.22, 59), Vector4(-6, 40.54, 1.05, 126),
	Vector4(-2.7, 20.08, 0.86, 193), Vector4(-3.8, 17.05, 0.77, 260),
	Vector4(-4.5, 15.58, 0.56, 327), Vector4(-4.3, 18.03, 0.72, 34),
	Vector4(-5, 17.27, 0.83, 101), Vector4(-3.8, 17.89, 0.29, 168),
	Vector4(-8.1, 14.98, 0.54, 235), Vector4(-7.4, 14.53, 0.41, 302),
	Vector4(-8, 14.11, 0.35, 9), Vector4(-3.6, 11.38, 0.55, 76),
	Vector4(-2.5, 10.49, 0.91, 143), Vector4(-1.9, 10.52, 0.38, 210),
	Vector4(-1.9, 9.9, 0.3, 277)]
## Rocks the falls come down between, a pair to each: right, ahead, width, turn.
const FALLS: Array[Vector4] = [
	Vector4(-5.4, 39.5, 2.7, -36), Vector4(-2.6, 41.5, 2.9, 139), Vector4(-4.2, 37.1, 2.7, -25),
	Vector4(-1.4, 39.2, 2.9, 150), Vector4(-2.7, 35.4, 2.7, -11), Vector4(0.2, 37.4, 2.9, 164),
	Vector4(-1.5, 33.6, 2.7, 0), Vector4(1.4, 35.7, 2.9, 175)]
## The wet, weeded boulders at the painter's feet.
const WEEDED: Array[Vector4] = [
	Vector4(-4.5, 9.1, 2.0, 0), Vector4(-3.1, 8.0, 1.7, 30), Vector4(-5.6, 10.4, 1.8, 160),
	Vector4(-4.1, 7.0, 1.8, 80), Vector4(-6.4, 8.6, 2.2, 230)]
## Mossy domes in the shallows: right, ahead, width, how far the top stands from the surface.
const DOMES: Array[Vector4] = [
	Vector4(3.6, 16.2, 2.2, 0.02), Vector4(3.9, 13.9, 2.3, 0.04), Vector4(1.5, 12.3, 1.9, 0.05),
	Vector4(4.0, 10.6, 2.5, 0.06), Vector4(0.7, 11.1, 0.9, -0.05), Vector4(-0.9, 13.9, 0.8, -0.04),
	Vector4(2.2, 10.7, 1.0, -0.1), Vector4(6.6, 13.2, 1.9, -0.14), Vector4(1.7, 18.4, 1.3, -0.16),
	Vector4(6.4, 18.4, 2.0, -0.2), Vector4(5.9, 9.2, 1.7, -0.12), Vector4(0.9, 15.6, 0.7, -0.08),
	# The frog's.
	Vector4(2.9, 29.6, 1.25, 0.74)]
## The mossy boulders on the bank beside the brook: right, ahead, width, turn.
const BANK: Array[Vector4] = [
	Vector4(0.8, 36.6, 3.4, 10), Vector4(3.0, 38.4, 3.6, 120), Vector4(5.2, 39.6, 3.2, 230),
	Vector4(1.6, 40.6, 3.0, 60), Vector4(-7.0, 38.6, 2.2, 20)]
## Flowers: right, ahead, height, how far a clump spreads.
const FOXGLOVES: Array[Vector4] = [
	Vector4(-12.4, 22.2, 3.1, 0.25), Vector4(-11.7, 21.8, 2.8, 0.25), Vector4(-14.7, 38.4, 2.1, 0.5),
	Vector4(-14.2, 39.2, 1.8, 0.4), Vector4(-15.1, 38.2, 1.5, 0.4), Vector4(2.7, 43.4, 1.8, 0.5),
	Vector4(4.6, 41.4, 2.1, 0.3), Vector4(5.4, 41.6, 2.1, 0.3), Vector4(11.2, 56.4, 1.4, 0.5)]
const PARSLEY: Array[Vector4] = [
	Vector4(-11.3, 22.8, 1.5, 0.3), Vector4(-10.8, 23.4, 1.3, 0.3), Vector4(-10.3, 23.8, 1.4, 0.3),
	Vector4(-14.8, 35.4, 1.2, 0.4), Vector4(-14.2, 35.4, 1.0, 0.4)]

## How far up the great oaks the camera is kept out of the wood.
const ROOTS_REACH: float = 5.0
## The light that comes through leaves with the sun behind them.
const LEAF_GLOW: Color = Color(0.4, 0.42, 0.13)
## The painting's rock is a warm grey.
const ROCK_TINT: Color = Color(0.92, 0.97, 0.97)
## The rocks at the painter's feet are a browner grey.
const WET_TINT: Color = Color(0.88, 0.86, 0.74)
const SPRAY: Shader = preload("res://shaders/oak_spray.gdshader")
const SPRAY_ART: Texture2D = preload("res://assets/placeholder/shrine_wood/oak_spray.png")
## Where each tree's leaves grow (tools/terrain/bay/leaf_spots.py).
const LEAVES: Dictionary[String, String] = {
	OAK_WOOD: "res://assets/third_party/tripo/bay_oak_wood/leaves.res",
}
const HUT_PATH: Array[Vector2] = [
	Vector2(-0.6, 42), Vector2(3.1, 45.2), Vector2(6.6, 50.2), Vector2(8.6, 53.6), Vector2(12.2, 54.2),
	Vector2(15.2, 54.8), Vector2(17.2, 55.8)]
## The stone stair and its landing, up to the bridge.
const STAIR_PATH: Array[Vector2] = [
	Vector2(-9.0, 31.5), Vector2(-9.6, 33.5), Vector2(-11.1, 36), Vector2(-12.1, 38.5),
	Vector2(-12.1, 40.6), Vector2(-10.8, 41.9), Vector2(-8.9, 42)]
## Up from there through the trees to the shrine wood.
const CLEARING_TURN: Array[Vector2] = [
	Vector2(-30.2, 82.9), Vector2(-29.1, 86), Vector2(-29.37, 90.48),
	Vector2(-28, 90.35), Vector2(-26.45, 90.78), Vector2(-24.26, 91.6)]
const WOOD_PATH: Array[Vector2] = [
	Vector2(8.6, 53.6), Vector2(5.4, 58.6), Vector2(0.4, 61.4), Vector2(-6, 62), Vector2(-12.6, 60.9),
	Vector2(-18, 59.6), Vector2(-22.4, 54), Vector2(-24, 48.4), Vector2(-22.6, 43)]

## Running through leaves.
const LEAFY: Array[String] = [
	"res://assets/third_party/elevenlabs/woodland_bay/brush_1.ogg",
	"res://assets/third_party/elevenlabs/woodland_bay/brush_2.ogg",
	"res://assets/third_party/elevenlabs/woodland_bay/brush_3.ogg"]

## How the bay's own plants ride the wind, and thin out in front of the lens.
const ALIVE: Dictionary[StringName, Variant] = {
	&"bend": 0.08, &"gust_bend": 0.1, &"swing": 0.07, &"flutter": 0.09, &"sweep": 0.2,
	&"fades": true, &"fades_whole": true, &"fade_near": 2.2, &"fade_clear": 0.6,
}

## The old oaks' bark, inked and mossy.
const BARK: Shader = preload("res://shaders/oak_bark.gdshader")
const PAINTED_SLATE: Shader = preload("res://shaders/painted_slate.gdshader")
## Where the wood is dim: right, ahead, height. And the light that is missing there.
const SHADES: Array[Vector3] = [
	Vector3(-11.5, 54, 13), Vector3(-4.0, 55, 13), Vector3(3.0, 59, 14), Vector3(-17, 46, 12)]
const SUN_TAKEN: Color = Color(1.0, 0.62, 0.4)
## The painter's slate, for the round boulders.
const SLATE: Color = Color(0.8, 0.76, 0.86)
## Right of this the rocks are the headland's broken ones. Left of it they are worn round.
const WORN_ROUND: float = 8.0

## How far each plant spreads from its middle, for every metre it is tall.
const SPREADS: Dictionary[String, float] = {
	FERN_BANK: 2.3, FOXGLOVE: 0.32, COW_PARSLEY: 0.4,
	"res://assets/placeholder/bay/tuft_0.glb": 0.22, "res://assets/placeholder/bay/tuft_1.glb": 0.22,
	"res://assets/placeholder/bay/tuft_2.glb": 0.22, "res://assets/placeholder/bay/leafy_0.glb": 0.36,
	"res://assets/placeholder/bay/leafy_1.glb": 0.36}
## Steeper than this a plant is not laid along the ground any further: it is sunk instead.
const STEEPEST: float = 1.3
const STEEPEST_GRASS: float = 2.4
const STEEPEST_FLOWER: float = 0.45
## The bay's green is a deep one, with the light only on its tips.
const DEEP_GREEN: Color = Color(0.74, 0.82, 0.4)
## The most a plant is sunk to meet uneven ground, as a share of its height. Past that it is
## left out, or grass grows there and not a fern.
const DEEPEST: float = 0.3
## How many plants side by side cross the bay, from the giant oak to beyond the hut.
const ACROSS: int = 74
## Where the hut stands, in metres right and ahead: nothing grows up through its floor.
const HUT: Rect2 = Rect2(14.7, 57.2, 7.6, 5.6)

## The most a tree or rock is let down to reach the ground on its downhill side.
const LET_DOWN: float = 4.0

var _leafy: Array[OptionalSound3D] = []
var _terrain: Terrain3D
var _player: Player3D
# Where each model meets the ground, as shares of its size: eight spots round its foot.
var _feet: Dictionary[String, PackedVector3Array] = {}
var _oaks: Array[Vector3] = []
var _by_an_oak: bool = false
var _growth: Array[ShaderMaterial] = []
var _world: HomeWaters
var _parting: PlantParting
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(world: HomeWaters, terrain: Terrain3D, spring: bool = false) -> void:
	name = "BayPlanting"
	_terrain = terrain
	_world = world
	_random.seed = 1154
	var giant: Node3D = _traced(OAK_GIANT, OAK_ROOT, 1.05, 0.55, _bark(Color.WHITE, 0.92, 0.6))
	_let_the_sun_through(giant)
	_trunk(-13.0, 27.0, 1.5)
	_trunk(-15.2, 28.6, 1.5)
	var pair_root: Vector2 = PAIR_ROOT + Vector2(-1, 2.6) if spring else PAIR_ROOT
	_traced(OAK_PAIR, pair_root, 1.0, 0.3, _bark(Color(0.86, 0.88, 0.88), 0.78, 0.5))
	_trunk(pair_root.x - 0.5, pair_root.y, 0.8)
	_trunk(pair_root.x + 0.9, pair_root.y - 0.2, 0.5)
	var bark: Color = Color("958374") if spring else Color(0.95, 1.08, 1.1)
	# Give the follow camera room to turn behind the log without crossing a trunk.
	var inland: float = 1.65 if spring else 0.0
	var root: Vector2 = ROW_ROOT + Vector2(0, inland)
	var row: Node3D = _traced(OAK_ROW, root, 1.0, 0.4, _bark(bark, 0.62, 0.45))
	if spring:
		row.position.y -= 1.7
		_keep_the_camera_out(row, BayFrame.point(root.x, root.y, 8.2))
	for foot: Vector2 in ROW_FEET:
		_trunk(foot.x, foot.y + inland, 0.45)
	var old: Node3D = _traced(OAK_HUT, HUT_ROOT, 0.63, 0.45, _bark(Color.WHITE, 0.74, 0.5))
	# Lean the crown inland about the roots to frame the lookout against open water.
	var roots: Vector3 = old.position + Vector3.UP * 13.6
	old.basis = old.basis * Basis(Vector3.BACK, 0.18) * Basis(Vector3.UP, 1.24)
	old.scale = Vector3(1.03, 1.68, 1.0)
	old.position = roots - old.basis.y * 13.6
	_trunk(HUT_ROOT.x, HUT_ROOT.y, 1.75)
	_traced(OAK_BENT, BENT_ROOT, 0.8, 0.45, _bark(Color(0.9, 0.92, 0.95), 0.5, 0.5))
	_shade_the_wood()
	_keep_the_camera_out(giant, BayFrame.point(OAK_ROOT.x, OAK_ROOT.y, 2.4))
	_keep_the_camera_out(old, BayFrame.point(HUT_ROOT.x, HUT_ROOT.y, 13.6))
	_player = world.walk.player
	for tree: Vector4 in WOOD:
		# Room to walk, and for the camera that follows.
		var stands: Vector2 = Vector2(tree.x, tree.y)
		if _off(HUT_PATH, stands) < 2.8 or _off(WOOD_PATH, stands) < 4.0:
			continue
		_slender(tree)
		_trunk(tree.x, tree.y, 0.45)
	_make_solid(_stand(HEADLAND, BayFrame.point(16.6, 45.2, -0.5), Vector3(16, 12.9, 19.5), 0))
	for i: int in CLIFFS.size():
		if i in [0, 1, 5, 6, 7]:
			continue
		var cliff: Vector4 = CLIFFS[i]
		var face: ThirdPartyModel = _stand(CRAG if i in SHEER else CLIFF,
				BayFrame.point(cliff.x, cliff.y, CLIFF_FOOT[i]),
				Vector3(cliff.z * 0.62, CLIFF_TALL[i], cliff.z), cliff.w,
				ROCK_TINT * (Color(0.5, 0.46, 0.46) if i in SUNLIT else Color.WHITE))
		_make_solid(face)
	for rock: Vector4 in ROCKS:
		# Leave the approach from the hut open onto the new sand shelf.
		if spring and Vector2(rock.x, rock.y).distance_to(Vector2(-0.4, 44.6)) < 0.5:
			continue
		if rock.x < WORN_ROUND:
			_rock(BOULDERS[roundi(rock.w) % BOULDERS.size()], rock, 0.68, 0.22)
		else:
			_rock(SHORE_ROCK, rock, 0.42, 0.24)
	for rock: Vector4 in FALLS:
		_rock(DOME_ROCK, rock, 0.8, 0.36)
	for rock: Vector4 in BANK:
		_rock(MOSS_BOULDER, rock, 0.55, 0.3)
	for rock: Vector4 in WEEDED:
		_rock(WEED_ROCK, rock, 0.8, 0.2)
	for dome: Vector4 in DOMES:
		var broad: float = dome.z * 1.45
		var ground: float = _height(dome.x, dome.y)
		for i: int in 8:
			var rim: Vector2 = Vector2.from_angle(i * TAU / 8.0) * broad * 0.5
			ground = minf(ground, _height(dome.x + rim.x, dome.y + rim.y))
		var tall: float = maxf(dome.w - 0.32 - ground + 0.16, dome.z * 0.3)
		_stand(MOSS_BOULDER, BayFrame.point(dome.x, dome.y, dome.w - 0.32 - tall),
				Vector3(broad * 0.86, tall, broad), dome.x * 71.0)
	_flowers()


## How far a spot is from the nearer of the two paths.
static func off_paths(at: Vector2) -> float:
	return minf(_off(HUT_PATH, at), _off(WOOD_PATH, at))


func _height(right: float, ahead: float) -> float:
	var at: Vector2 = BayFrame.spot(right, ahead)
	return GroundSnap.height_at(_terrain, at.x, at.y)


# The models are made facing +X, so a turn of nothing faces the painter.
func _stand(path: String, at: Vector3, extent: Vector3, turn: float,
		tint: Color = Color.WHITE) -> ThirdPartyModel:
	var made: ThirdPartyModel = ThirdPartyModel.new()
	made.path = path
	made.stretch = true
	made.fit_size = extent
	made.tint = tint
	made.position = at
	made.rotation.y = BayFrame.FACING - PI / 2 + deg_to_rad(turn)
	add_child(made)
	return made


func crown_spring(oak: Node3D, trunk: Node3D) -> void:
	_keep_the_camera_out(trunk, oak.to_global(Vector3(0.32, 8.1, -4.55)))
	# A broken canopy catches the sun above the tie and leaves the swing itself clear.
	var places := PackedVector3Array()
	var ways := PackedVector3Array()
	var random := RandomNumberGenerator.new()
	random.seed = 1154
	for tip: Vector3 in [Vector3(0, 12.36, 2.68), Vector3(-1.1, 12.62, 3.87),
			Vector3(-2.42, 12.4, 3.54), Vector3(0.62, 12.6, -1.18),
			Vector3(0.56, 12.36, -3.02), Vector3(-2.5, 11.84, -2.84)]:
		for i: int in 64:
			var angle: float = random.randf() * TAU
			var tilt: float = random.randf_range(-0.9, 0.95)
			var ray := Vector3(cos(angle), tilt, sin(angle)).normalized()
			places.append(tip + ray * Vector3(1.4, 0.73, 1.15) * random.randf_range(0.42, 1.0))
			ways.append(ray)
	_spray(oak, places, ways, Vector3(4, 15, 5), 0.7, 0.74)


# Takes the sun's warmth out from under the trees, so the wood is as dim and blue-green as the
# painting's.
func _shade_the_wood() -> void:
	for spot: Vector3 in SHADES:
		var shade: OmniLight3D = OmniLight3D.new()
		shade.light_negative = true
		shade.light_color = SUN_TAKEN
		shade.light_energy = 1.12 if spot.y > 54 else 1.9
		shade.light_specular = 0.0
		shade.omni_range = 13.0
		shade.omni_attenuation = 0.8
		shade.position = BayFrame.point(spot.x, spot.y, spot.z)
		add_child(shade)


# An oak traced from the painting, its bark and leaves drawn here. Its heights are above the sea.
func _traced(model: PackedScene, root: Vector2, size: float, gold: float,
		paint: ShaderMaterial) -> Node3D:
	var oak: Node3D = model.instantiate() as Node3D
	oak.position = BayFrame.point(root.x, root.y, 0.0)
	oak.rotation.y = BayFrame.FACING
	add_child(oak)
	var marks: MeshInstance3D = oak.get_node("Leaves") as MeshInstance3D
	var corners: PackedVector3Array = marks.mesh.get_faces()
	var middle: Vector3 = marks.get_aabb().get_center() * Vector3(1.0, 0.0, 1.0)
	var places: PackedVector3Array = PackedVector3Array()
	var ways: PackedVector3Array = PackedVector3Array()
	for i: int in range(0, corners.size(), 3):
		places.append((corners[i] + corners[i + 1] + corners[i + 2]) / 3.0)
		ways.append(Plane(corners[i], corners[i + 1], corners[i + 2]).normal)
	var box: Vector3 = marks.get_aabb().size + middle
	marks.free()
	_spray(oak, places, ways, box, size, gold)
	paint.set_shader_parameter(&"drawn", true)
	(oak.get_node("Wood") as MeshInstance3D).material_override = paint
	return oak


# The two great oaks' trunks and roots, on the layer a camera can be told to stop at.
func _keep_the_camera_out(oak: Node3D, foot: Vector3) -> void:
	var faces: PackedVector3Array = PackedVector3Array()
	for part: Node in oak.find_children("*", "MeshInstance3D", true, false):
		var wood: MeshInstance3D = part as MeshInstance3D
		var stood: Transform3D = global_transform.affine_inverse() * wood.global_transform
		var all: PackedVector3Array = stood * wood.mesh.get_faces()
		for i: int in range(0, all.size(), 3):
			if all[i].y < foot.y + ROOTS_REACH:
				faces.append_array(all.slice(i, i + 3))
	if faces.is_empty():
		return
	var shell: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = shell
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = TreePlanter.LENS_LAYER
	body.collision_mask = 0
	body.add_child(shape)
	add_child(body)
	_oaks.append(foot)


func _process(_delta: float) -> void:
	if _player == null or _player.camera_rig == null:
		return
	var lens: Camera3D = _player.camera_rig.camera
	for paint: ShaderMaterial in _growth:
		paint.set_shader_parameter(&"fade_tube", 0.7 if lens.current else 0.0)
		paint.set_shader_parameter(&"fade_camera", lens.global_position)
		paint.set_shader_parameter(&"fade_focus", _player.global_position + Vector3.UP)


# Elsewhere the camera passes through trunks by day, so only near the oaks is it stopped.
func _physics_process(_delta: float) -> void:
	if _player == null or _player.camera_rig == null:
		return
	var at: Vector3 = _player.global_position
	var near: bool = _oaks.any(func(oak: Vector3) -> bool: return oak.distance_to(at) < 14.0)
	if near != _by_an_oak:
		_by_an_oak = near
		_player.camera_rig.stop_at_trunks(near)


# The wood's oaks drawn up tall and narrow by their neighbours, no two leaning alike.
func _slender(tree: Vector4) -> void:
	var tall: float = tree.z * _random.randf_range(1.1, 1.35)
	var made: ThirdPartyModel = _stand(OAK_WOOD,
			BayFrame.point(tree.x, tree.y, _height(tree.x, tree.y) - 0.5),
			Vector3(tree.z * 0.44, tall, tree.z * 0.5), tree.w,
			Color(0.84, 0.95, 0.88).lerp(Color(0.76, 0.97, 0.98), smoothstep(48.0, 60.0, tree.y)))
	made.rotation.x = deg_to_rad(_random.randf_range(-11.0, 11.0))
	made.rotation.z = deg_to_rad(_random.randf_range(-11.0, 11.0))
	# Its trunk is not in the middle of its box, and has to stand where you bump into it.
	var foot: Vector3 = Vector3.ZERO
	for spot: Vector3 in _foot_of(made, 0.03):
		foot += made.basis * spot / 8.0
	made.position -= foot.slide(Vector3.UP)
	_bed(made, 0.03)
	_leaf(made, LEAF_GLOW, 0.95, 0.2)
	_haze(made, smoothstep(40.0, 62.0, tree.y))


# The air between the trees, which goes blue-green the deeper you look.
func _haze(made: ThirdPartyModel, deep: float) -> void:
	if made.model == null:
		return
	for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
		var trunk: MeshInstance3D = part as MeshInstance3D
		var paint: StandardMaterial3D = trunk.get_active_material(0) as StandardMaterial3D
		if paint == null:
			continue
		paint = paint.duplicate() as StandardMaterial3D
		paint.emission_enabled = true
		paint.emission = Color(0.02, 0.045, 0.045) * deep
		trunk.material_override = paint


# Leaves with the sun behind them glow green-gold instead of going black, and finer sprays of
# them stand off the model's own broad ones. [param size] is how wide a spray is, in metres.
func _leaf(made: ThirdPartyModel, glow: Color, size: float, gold: float) -> void:
	if made.model == null:
		return
	for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
		var paint: StandardMaterial3D = \
				(part as MeshInstance3D).get_active_material(0) as StandardMaterial3D
		if paint != null:
			paint.backlight_enabled = true
			paint.backlight = glow
	var file: String = LEAVES.get(made.path, "")
	if not ResourceLoader.exists(file):
		return
	var spots: Image = load(file) as Image
	var box: Vector3 = _extent(made)
	var places: PackedVector3Array = PackedVector3Array()
	var ways: PackedVector3Array = PackedVector3Array()
	for i: int in spots.get_width():
		var share: Color = spots.get_pixel(i, 0)
		var out: Color = spots.get_pixel(i, 1)
		places.append(Vector3(share.r, share.g, share.b) * box)
		ways.append((Vector3(out.r, out.g, out.b) / box).normalized())
	_spray(made, places, ways, box, size, gold)


# Hangs a spray of leaves at each of a tree's [param places], facing its own of [param ways].
func _spray(made: Node3D, places: PackedVector3Array, ways: PackedVector3Array, box: Vector3,
		size: float, gold: float) -> void:
	var card: QuadMesh = QuadMesh.new()
	card.size = Vector2.ONE * size
	var leaves: MultiMesh = MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.use_custom_data = true
	leaves.mesh = card
	leaves.instance_count = places.size()
	var planted := 0
	var bridge_oaks := made.scene_file_path == OAK_ROW.resource_path
	for i: int in leaves.instance_count:
		var share: Vector3 = places[i] / box
		var way: Vector3 = ways[i]
		# Round the whole crown off, so the light falls across it in one sweep.
		var crown: Vector3 = way.lerp((share - Vector3.UP * 0.55).normalized(), 0.45)
		way = (way + Vector3(_random.randf() - 0.5, _random.randf() - 0.2, _random.randf() - 0.5) \
				* 1.3).normalized()
		var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var stood: Basis = Basis(side, way.cross(side), way) \
				* Basis(Vector3.BACK, _random.randf() * TAU)
		var span := _random.randf_range(.7, 1.25)
		# The rising path crosses the lowest crown. Leave a window for the
		# follow camera on both sides of the bend, keeping the sprays overhead.
		if bridge_oaks and places[i].x > 4.0:
			var mark := BayFrame.seen(made.to_global(places[i]))
			if _off(WOOD_PATH, mark) < 3.2 and places[i].y < _height(mark.x, mark.y) + 4.9:
				continue
		leaves.set_instance_transform(planted, Transform3D(
				stood.scaled(Vector3.ONE * span), places[i] + way * size * 0.12))
		crown = made.basis.orthonormalized() * crown.normalized()
		leaves.set_instance_custom_data(planted, Color(crown.x * 0.5 + 0.5, crown.y * 0.5 + 0.5,
				crown.z * 0.5 + 0.5))
		planted += 1
	leaves.visible_instance_count = planted
	var paint_leaf: ShaderMaterial = ShaderMaterial.new()
	paint_leaf.shader = SPRAY
	paint_leaf.set_shader_parameter(&"spray", SPRAY_ART)
	paint_leaf.set_shader_parameter(&"gold", gold)
	paint_leaf.set_shader_parameter(&"shine", gold)
	var sprays: MultiMeshInstance3D = MultiMeshInstance3D.new()
	sprays.name = "Sprays"
	sprays.multimesh = leaves
	sprays.material_override = paint_leaf
	sprays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.add_child(sprays)


# The painter looks up into the giant oak with the sun behind it, so even its shaded leaves glow.
func _let_the_sun_through(oak: Node3D) -> void:
	var sprays: MultiMeshInstance3D = oak.get_node_or_null("Sprays") as MultiMeshInstance3D
	if sprays == null:
		return
	var paint: ShaderMaterial = sprays.material_override as ShaderMaterial
	paint.set_shader_parameter(&"shade_color", Color(0.3, 0.36, 0.09))
	paint.set_shader_parameter(&"leaf_color", Color(0.44, 0.46, 0.07))
	paint.set_shader_parameter(&"gold_color", Color(0.74, 0.58, 0.05))


# Draws bark or stone by hand: dark cracks, sunlit ridges and moss.
func _ink(made: ThirdPartyModel, tint: Color, mossy: float, sunlit: float = 0.0) -> void:
	if made.model == null:
		return
	for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
		var part_drawn: MeshInstance3D = part as MeshInstance3D
		for surface: int in part_drawn.mesh.get_surface_count():
			var was: BaseMaterial3D = part_drawn.get_active_material(surface) as BaseMaterial3D
			if was == null:
				continue
			var paint: ShaderMaterial = _bark(tint, mossy, sunlit)
			paint.set_shader_parameter(&"albedo_texture", was.albedo_texture)
			part_drawn.set_surface_override_material(surface, paint)


# The low sun comes in from the sea, to the painter's right.
func _bark(tint: Color, mossy: float, sunlit: float) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = BARK
	paint.set_shader_parameter(&"tint", tint)
	paint.set_shader_parameter(&"mossy", mossy)
	paint.set_shader_parameter(&"sunward",
			BayFrame.point(1.0, -0.7, 0.35) - BayFrame.point(0.0, 0.0, 0.0))
	paint.set_shader_parameter(&"sunlit", sunlit)
	return paint


# How big a model came out once fitted.
func _extent(made: ThirdPartyModel) -> Vector3:
	var whole: AABB = AABB()
	for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = part as MeshInstance3D
		var box: AABB = made.global_transform.affine_inverse() * piece.global_transform \
				* piece.get_aabb()
		whole = box if whole.size == Vector3.ZERO else whole.merge(box)
	return whole.size


func _trunk(right: float, ahead: float, radius: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = IslandPiece.SOLID_LAYER
	var round_trunk: CylinderShape3D = CylinderShape3D.new()
	round_trunk.radius = radius
	round_trunk.height = 6.0
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = round_trunk
	body.add_child(shape)
	body.position = BayFrame.point(right, ahead, _height(right, ahead) + 2.4)
	add_child(body)


func _rock(path: String, rock: Vector4, tall: float, sink: float) -> void:
	# On a slope it is the downhill side that has to reach the ground.
	var ground: float = _height(rock.x, rock.y)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ground = minf(ground, _height(rock.x + way.x * rock.z * 0.4, rock.y + way.y * rock.z * 0.4))
	var foot: float = maxf(ground, -0.7) - rock.z * tall * sink
	var made: ThirdPartyModel = _stand(path, BayFrame.point(rock.x, rock.y, foot),
			Vector3(rock.z * 0.78, rock.z * tall, rock.z), rock.w,
			WET_TINT if path == WEED_ROCK else ROCK_TINT)
	_bed(made, 0.12)
	if path in BOULDERS and made.model != null:
		var slate: ShaderMaterial = ShaderMaterial.new()
		slate.shader = PAINTED_SLATE
		# Mossy up on the bank and bare down on the sand.
		slate.set_shader_parameter(&"mossy", 0.9 if ground > 1.6 else 0.0)
		for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = slate
	if path == DOME_ROCK:
		# The painter's slate, a little mossy up on the bank and bare down on the sand.
		_ink(made, SLATE, 0.42 if ground > 1.6 else 0.0)
	if rock.z > 1.4:
		_make_solid(made)


# Lets a model down until none of its foot stands clear of the ground.
func _bed(made: ThirdPartyModel, share: float) -> void:
	var gap: float = 0.0
	for spot: Vector3 in _foot_of(made, share):
		var at: Vector3 = to_global(made.transform * spot)
		gap = maxf(gap, at.y - GroundSnap.height_at(_terrain, at.x, at.z) + 0.04)
	made.position.y -= minf(gap, LET_DOWN)


# Eight spots round a model's foot in its own space: the furthest out each way of what lies in
# the lowest [param share] of it.
func _foot_of(made: ThirdPartyModel, share: float) -> PackedVector3Array:
	if made.model == null:
		return PackedVector3Array()
	var size: Vector3 = _extent(made)
	if not _feet.has(made.path):
		var low: PackedVector3Array = PackedVector3Array()
		var foot: float = INF
		var all: PackedVector3Array = PackedVector3Array()
		for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
			var piece: MeshInstance3D = part as MeshInstance3D
			all.append_array(made.global_transform.affine_inverse() * piece.global_transform \
					* piece.mesh.get_faces())
		for spot: Vector3 in all:
			foot = minf(foot, spot.y)
		for spot: Vector3 in all:
			if spot.y < foot + size.y * share:
				low.append(spot / size)
		var round_it: PackedVector3Array = PackedVector3Array()
		for i: int in 8:
			var way: Vector2 = Vector2.from_angle(i * TAU / 8.0)
			var best: Vector3 = low[0]
			for spot: Vector3 in low:
				if way.dot(Vector2(spot.x, spot.z)) > way.dot(Vector2(best.x, best.z)):
					best = spot
			round_it.append(best)
		_feet[made.path] = round_it
	var spots: PackedVector3Array = PackedVector3Array()
	for spot: Vector3 in _feet[made.path]:
		spots.append(spot * size)
	return spots


func _make_solid(made: ThirdPartyModel) -> void:
	if made.model == null:
		return
	for part: Node in made.model.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).create_trimesh_collision()


func _flowers() -> void:
	var plants: Array[Dictionary] = []
	for clump: Vector4 in FOXGLOVES:
		_clump(plants, FOXGLOVE, clump, 2)
	for clump: Vector4 in PARSLEY:
		_clump(plants, COW_PARSLEY, clump, 3)
	# Ferns and long grass fill the banks, thickest beside the path, the stair and the brook.
	# One to a square, somewhere in it, so no bare patch is left by chance.
	for i: int in ACROSS * 124:
		var right: float = -17.0 + (i % ACROSS + _random.randf()) * 0.54
		var ahead: float = 9.5 + (floori(i / float(ACROSS)) + _random.randf()) * 0.54
		var at: Vector2 = BayFrame.spot(right, ahead)
		var height: float = _height(right, ahead)
		if height < 0.25 or not _grows_at(at, height) or _by_the_path(right, ahead) \
				or _under_a_rock(right, ahead) \
				or Wildlife.keeps_clear(right, ahead) \
				or HUT.has_point(Vector2(right, ahead)):
			continue
		var steep: float = absf(_height(right, ahead + 0.6) - height) \
				+ absf(_height(right + 0.6, ahead) - height)
		# Low beside a path, so nothing stands up into the camera that follows.
		var from_path: float = off_paths(Vector2(right, ahead))
		# In front of the great boulder it is all grass, so the boulder shows.
		var open: bool = ahead < 24.0
		var kind: String = FERN_BANK if from_path > 2.4 and not open \
				and _random.randf() < 0.07 + steep * 0.12 else _blades(right, ahead)
		var lush: float = 1.0 if ahead < 49.0 else lerpf(1.0, 1.9, smoothstep(3.0, 6.0, from_path))
		var tall: float = _random.randf_range(0.4, 0.75 if kind == FERN_BANK else 0.8) * lush
		if open:
			tall *= 0.75
		var turn: float = _random.randf() * 360.0
		if not _plant(plants, kind, at, tall, turn) and kind == FERN_BANK:
			kind = _blades(right, ahead)
			_plant(plants, kind, at, tall, turn)
		# The meadow's own carpet stops at the lip of a bank. Short tufts take over down its face.
		if (steep > 0.75 or open) and kind != FERN_BANK:
			for _tuft: int in 3:
				var beside: Vector2 = at + Vector2(_random.randf() - 0.5, _random.randf() - 0.5) * 0.6
				var stands: Vector2 = BayFrame.seen(Vector3(beside.x, 0.0, beside.y))
				if _grows_at(beside, height) and not HUT.has_point(stands):
					_plant(plants, _blades(right, ahead), beside, _random.randf_range(0.3, 0.55),
							_random.randf() * 360.0)
	_trail_banks(plants)
	var growth: UnderstoryPlanter = UnderstoryPlanter.new()
	growth.heroes = plants
	add_child(growth)
	_parting = PlantParting.new()
	_parting.walker = _world.walk.player
	add_child(_parting)
	_parting.brushed.connect(_rustle)
	for recording: String in LEAFY:
		var sound: OptionalSound3D = OptionalSound3D.new()
		sound.recording = recording
		sound.max_distance = 20.0
		add_child(sound)
		_leafy.append(sound)
	# The planters draw what they grow once this frame is done.
	_bring_to_life.call_deferred(growth)


# In the stair's shade and the last gap before the shrine, the tall grass
# breaks into banks of parsley and fern. Keep the walking line itself short.
func _trail_banks(plants: Array[Dictionary]) -> void:
	for pocket: Vector2 in [Vector2(-53.6, 75.0), Vector2(-55.6, 78.0),
			Vector2(-51.1, 76.0), Vector2(-52.05, 79.5), Vector2(-49.8, 81.3),
			Vector2(-48.5, 103.3), Vector2(-45.3, 107.1), Vector2(-42, 102.35),
			Vector2(-39.42, 104.92), Vector2(-37.49, 99.0), Vector2(-33.08, 98.71)]:
		_plant(plants, FERN_BANK, pocket, .44, pocket.x * 37.0)
		for i: int in 6:
			var at := pocket + Vector2.from_angle(i * 2.4) * (.24 + i * .095)
			var mark := BayFrame.seen(Vector3(at.x, 0, at.y))
			if off_paths(mark) > 1.4 and _off(STAIR_PATH, mark) > 1.5:
				var bloom := FOXGLOVE if i == 1 else COW_PARSLEY
				_plant(plants, bloom, at, 1.1 if i == 1 else .42, i * 67.0)
	# Fill in the banks behind the windfall. A low carpet runs into the
	# old trail from the village so the two walks still meet on open turf.
	for i: int in 230:
		var at := Vector2(-32.5 + (i % 23) * .38 + sin(i * 5.4) * .12,
				84.8 + floori(i / 23.0) * .44 + cos(i * 1.5) * .17)
		var lane := Geometry2D.get_closest_point_to_segment(at, Vector2(-27, 84), Vector2(-28, 87))
		var gap := minf(at.distance_to(lane), Geometry2D.get_closest_point_to_segment(
				at, Vector2(-28, 87), Vector2(-26.3, 89.6)).distance_to(at))
		var tall := lerpf(.21, .61, smoothstep(.35, 1.45, gap)) * (.86 + .16 * sin(i * 1.7))
		_plant(plants, TUFTS[i % 3], at, tall, i * 67.0)
	for bed: Vector3 in [Vector3(-28.5, 88.16, 2.1), Vector3(-26.55, 87.82, 1.85),
			Vector3(-25.14, 88.44, 1.26), Vector3(-23.4, 88.26, 1.25),
			Vector3(-25.7, 85.7, 1.36), Vector3(-23.5, 84.4, 2.2),
			Vector3(-31.45, 87.5, 1.84), Vector3(-33.48, 91.8, 1.22),
			Vector3(-19.2, 104.8, 1.43), Vector3(-9.36, 93.35, 1.69),
			Vector3(-27.1, 92.94, 1.19), Vector3(-29.1, 93.4, 1.26),
			Vector3(-14.7, 103.4, 2.1), Vector3(-22.7, 104.32, 2.44),
			Vector3(-28.5, 101.2, 1.63), Vector3(-6, 102.23, 2.1),
			Vector3(-8.45, 106.5, 2.2), Vector3(-3.2, 106.1, 2.05),
			Vector3(-5.32, 115.4, 1.85), Vector3(-12.3, 119.5, 2.34),
			Vector3(-15.1, 121.9, 1.9), Vector3(-9.8, 122.3, 1.67)]:
		for i: int in 38:
			var offset := Vector2.from_angle(i * 2.4 + bed.y) * sqrt(i / 38.0) * bed.z
			var at := Vector2(bed.x, bed.y) + offset
			var tuft := TUFTS[i % TUFTS.size()]
			if i % 13 == 0:
				tuft = FERN_BANK
			elif i % 5 == 1:
				tuft = COW_PARSLEY
			var height := lerpf(.65, .24, offset.length() / bed.z)
			_plant(plants, tuft, at, height, i * 73.0)


func _under_a_rock(right: float, ahead: float) -> bool:
	return ROCKS.any(func(rock: Vector4) -> bool:
		return Vector2(rock.x, rock.y).distance_to(Vector2(right, ahead)) < rock.z * 0.42)


# Grass, but broad dark leaves on the damp bank beside the falls.
func _blades(right: float, ahead: float) -> String:
	if _random.randf() < _shade_of(right, ahead):
		return CLUMPS[_random.randi() % CLUMPS.size()]
	return TUFTS[_random.randi() % TUFTS.size()]


# How far a spot belongs to that bank.
func _shade_of(right: float, ahead: float) -> float:
	return 0.85 * smoothstep(-1.0, 1.0, right) * smoothstep(33.0, 35.0, ahead) \
			* (1.0 - smoothstep(43.0, 45.0, ahead))


# Leaves against your legs, louder the faster you go.
func _rustle(at: Vector3, speed: float) -> void:
	var sound: OptionalSound3D = _leafy[_random.randi() % _leafy.size()]
	if sound.stream == null:
		return
	sound.global_position = at + Vector3.UP * 0.4
	sound.volume_db = lerpf(-16.0, -5.0, clampf(speed / 6.0, 0.0, 1.0))
	sound.pitch_scale = _random.randf_range(0.9, 1.12)
	sound.play()


# Has everything growing here ride the wind, part round the player and thin out in front of
# the lens.
func _bring_to_life(growth: UnderstoryPlanter) -> void:
	var made: Dictionary[Mesh, Mesh] = {}
	var paints: Dictionary[Material, ShaderMaterial] = {}
	for part: Node in growth.find_children("*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = part as MultiMeshInstance3D
		var source: Mesh = drawn.multimesh.mesh
		if not made.has(source):
			made[source] = _alive(source, paints)
		drawn.multimesh.mesh = made[source]
		_parting.grow(drawn)
	for path: String in ["ShrineWood/Understory", "ShrineWood/DeepUnderstory"]:
		var wood: Node = _world.get_node_or_null(path)
		if wood == null:
			continue
		for part: Node in wood.find_children("*", "MultiMeshInstance3D", true, false):
			var mesh: Mesh = (part as MultiMeshInstance3D).multimesh.mesh
			_parting.grow(part as MultiMeshInstance3D)
			for surface: int in mesh.get_surface_count():
				var paint: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
				if paint != null and paint.shader == IslandLeaves.SHADER:
					_parting.tend(paint, 0.9)


# Petals keep their own colours.
static func _in_flower(paint: ShaderMaterial) -> bool:
	var art: Texture2D = paint.get_shader_parameter(&"albedo_texture")
	if art == null:
		return false
	return art.resource_path.begins_with(FOXGLOVE.get_base_dir()) \
			or art.resource_path.begins_with(COW_PARSLEY.get_base_dir())


func _alive(source: Mesh, paints: Dictionary[Material, ShaderMaterial]) -> Mesh:
	var mesh: Mesh = source.duplicate() as Mesh
	for surface: int in mesh.get_surface_count():
		var was: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
		if was == null:
			continue
		if not paints.has(was):
			var paint: ShaderMaterial = was.duplicate() as ShaderMaterial
			for setting: StringName in ALIVE:
				paint.set_shader_parameter(setting, ALIVE[setting])
			paint.set_shader_parameter(&"model_base", mesh.get_aabb().position.y)
			if not _in_flower(was):
				var tint: Color = was.get_shader_parameter(&"tint")
				paint.set_shader_parameter(&"tint", tint * DEEP_GREEN)
			paints[was] = paint
			_growth.append(paint)
			_parting.tend(paint, 1.15)
		mesh.surface_set_material(surface, paints[was])
	return mesh


func _clump(plants: Array[Dictionary], model: String, clump: Vector4, count: int) -> void:
	for i: int in count:
		var off: Vector2 = Vector2.from_angle(_random.randf() * TAU) * _random.randf() * clump.w
		var at: Vector2 = BayFrame.spot(clump.x + off.x, clump.y + off.y)
		_plant(plants, model, at, clump.z * _random.randf_range(0.75, 1.1),
				_random.randf() * 360.0)


# Beds a plant into the ground all the way round, and says whether the ground is even enough.
func _plant(plants: Array[Dictionary], model: String, at: Vector2, tall: float,
		turn: float) -> bool:
	if at.x > -34 and at.x < -22 and at.y > 81 and at.y < 94:
		var gap := _off(CLEARING_TURN, at)
		if model in TUFTS or model in CLUMPS:
			tall = lerpf(minf(.09, tall), tall, smoothstep(.8, 1.2, gap))
		elif gap < 1.2:
			return false
	var reach: float = SPREADS[model] * tall
	var most: float = STEEPEST_GRASS if model in TUFTS or model in CLUMPS else STEEPEST
	if model in [FOXGLOVE, COW_PARSLEY]:
		most = STEEPEST_FLOWER
	var lie: Vector3 = _lie(at, reach, most)
	if lie.z > tall * DEEPEST:
		return false
	plants.append({"model": model, "pos": Vector3(at.x, 0, at.y), "height": tall, "yaw": turn,
			"slope": Vector2(lie.x, lie.y), "sink": lie.z + tall * (0.1 if model == FOXGLOVE else 0.06)})
	return true


# A spot in three rings of eight, the widest first.
static func _round(i: int, reach: float) -> Vector2:
	return Vector2.from_angle(i * TAU / 8.0) * reach * (1.0 - floori(i / 8.0) * 0.3)


# The ground's slope along world x and z, and how far below that slope it falls within reach.
func _lie(at: Vector2, reach: float, steepest: float) -> Vector3:
	var middle: float = GroundSnap.height_at(_terrain, at.x, at.y)
	var heights: Array[float] = []
	var slope: Vector2 = Vector2.ZERO
	for i: int in 24:
		var way: Vector2 = _round(i, reach)
		heights.append(GroundSnap.height_at(_terrain, at.x + way.x, at.y + way.y) - middle)
		if i < 8:
			slope += way * heights[i] / (4.0 * reach * reach)
	slope = slope.limit_length(steepest)
	var drop: float = 0.0
	for i: int in 24:
		var way: Vector2 = _round(i, reach)
		drop = maxf(drop, slope.dot(way) - heights[i])
	return Vector3(slope.x, slope.y, drop)


# The way up to the hut stays in sight from the beach, and the one through the wood is clear.
func _by_the_path(right: float, ahead: float) -> bool:
	if _off(WOOD_PATH, Vector2(right, ahead)) < 1.4 \
			or _off(STAIR_PATH, Vector2(right, ahead)) < 1.3:
		return true
	return _off(HUT_PATH, Vector2(right, ahead)) < 1.5 \
			or (right < 13.0 and _off(HUT_PATH, Vector2(right, ahead + 1.0)) < 1.9 \
			and _height(right, ahead) > _height(right, ahead + 1.0) - 0.7)


# How far a spot is from the middle of a path.
static func _off(path: Array[Vector2], at: Vector2) -> float:
	var best: float = INF
	for i: int in range(1, path.size()):
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, path[i - 1], path[i]) \
				.distance_to(at))
	return best


# Only on turf, by what the ground is painted.
func _grows_at(at: Vector2, height: float) -> bool:
	return _terrain.data.get_control_base_id(Vector3(at.x, height, at.y)) == IslandGrass.GRASS
